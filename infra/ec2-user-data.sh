#!/bin/bash
# ---------------------------------------------------------------------------
# User data da instância EC2 (Amazon Linux 2023).
# Cole este conteúdo em "Advanced details > User data" ao lançar a instância.
# Instala o Docker e publica a one-page já no primeiro boot (Fase 1).
# Depois disso, cada push na branch main atualiza a página pelo pipeline (Fase 3).
# ---------------------------------------------------------------------------
set -euxo pipefail

dnf update -y
dnf install -y docker git
systemctl enable --now docker
usermod -aG docker ec2-user

# Primeira publicação: clona o repositório e constrói a imagem localmente.
# >>> Ajuste a URL abaixo para o repositório do grupo <<<
REPO_URL="https://github.com/SEU-USUARIO/aguaviva-onepage.git"

if git clone --depth 1 "$REPO_URL" /opt/aguaviva; then
  cd /opt/aguaviva
  TOKEN=$(curl -fsS -X PUT http://169.254.169.254/latest/api/token -H "X-aws-ec2-metadata-token-ttl-seconds: 60")
  IID=$(curl -fsS -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/instance-id)
  AZ=$(curl -fsS -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/placement/availability-zone)
  docker build --build-arg APP_VERSION=bootstrap -t aguaviva-onepage:bootstrap .
  docker run -d --name aguaviva --restart unless-stopped -p 80:8080 \
    -e INSTANCE_LABEL="${IID}-${AZ}" --security-opt no-new-privileges \
    aguaviva-onepage:bootstrap
fi
