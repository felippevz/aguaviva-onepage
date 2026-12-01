#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Deploy da one-page ÁguaViva em uma instância EC2 (executado via SSH pelo pipeline).
# Variáveis:
#   IMAGE       imagem completa a implantar (ex.: ghcr.io/usuario/aguaviva-onepage:abc1234)  [obrigatória]
#   GHCR_USER   usuário para login no GitHub Container Registry                          [opcional]
#   GHCR_TOKEN  token para login no GHCR (o pipeline envia o GITHUB_TOKEN do job)          [opcional]
# Estratégia: sobe a nova versão, valida /health e, se falhar, volta para a versão anterior.
# ---------------------------------------------------------------------------
set -euo pipefail

IMAGE="${IMAGE:?defina a variável IMAGE}"
NAME="aguaviva"
HOST_PORT="${HOST_PORT:-80}"

# Rótulo da instância: ID + zona de disponibilidade via metadados (IMDSv2)
IMDS="http://169.254.169.254/latest"
TOKEN=$(curl -fsS -m 2 -X PUT "$IMDS/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 60" 2>/dev/null || true)
IID=$(curl -fsS -m 2 -H "X-aws-ec2-metadata-token: $TOKEN" "$IMDS/meta-data/instance-id" 2>/dev/null || hostname)
AZ=$(curl -fsS -m 2 -H "X-aws-ec2-metadata-token: $TOKEN" "$IMDS/meta-data/placement/availability-zone" 2>/dev/null || echo "local")
LABEL="${IID}-${AZ}"

echo ">> Implantando ${IMAGE} na instância ${LABEL}"

if [ -n "${GHCR_TOKEN:-}" ]; then
  echo "$GHCR_TOKEN" | docker login ghcr.io -u "${GHCR_USER:-github}" --password-stdin
fi

docker pull "$IMAGE" || docker image inspect "$IMAGE" >/dev/null

# Guarda a versão atual para rollback
docker rm -f "${NAME}-previous" >/dev/null 2>&1 || true
if docker ps -a --format '{{.Names}}' | grep -qx "$NAME"; then
  docker rename "$NAME" "${NAME}-previous"
  docker stop "${NAME}-previous" >/dev/null
fi

docker run -d \
  --name "$NAME" \
  --restart unless-stopped \
  -p "${HOST_PORT}:8080" \
  -e INSTANCE_LABEL="$LABEL" \
  --memory 256m --cpus 0.5 \
  --security-opt no-new-privileges \
  "$IMAGE" >/dev/null

# Valida a nova versão
OK=0
for _ in $(seq 1 20); do
  if curl -fs "http://127.0.0.1:${HOST_PORT}/health" >/dev/null; then OK=1; break; fi
  sleep 2
done

if [ "$OK" -eq 1 ]; then
  echo ">> Nova versão saudável. Removendo versão anterior."
  docker rm -f "${NAME}-previous" >/dev/null 2>&1 || true
  docker image prune -af --filter "until=24h" >/dev/null 2>&1 || true
  docker ps --filter "name=^${NAME}$" --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}'
else
  echo "!! Health check falhou. Executando rollback."
  docker logs "$NAME" || true
  docker rm -f "$NAME" >/dev/null 2>&1 || true
  if docker ps -a --format '{{.Names}}' | grep -qx "${NAME}-previous"; then
    docker rename "${NAME}-previous" "$NAME"
    docker start "$NAME" >/dev/null
    echo ">> Versão anterior restaurada."
  fi
  exit 1
fi

docker logout ghcr.io >/dev/null 2>&1 || true
