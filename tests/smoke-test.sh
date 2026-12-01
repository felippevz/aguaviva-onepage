#!/usr/bin/env bash
# Teste de fumaça da one-page. Uso: ./tests/smoke-test.sh http://localhost:8080
set -euo pipefail

URL="${1:-http://localhost:8080}"
FAIL=0

check() {
  local desc="$1"; shift
  if "$@"; then echo "  [OK]   $desc"; else echo "  [FALHA] $desc"; FAIL=1; fi
}

not_contains() { ! grep -qiE "$1" <<<"$2"; }
status_is()    { [ "$(curl -s -o /dev/null -w '%{http_code}' "$2")" = "$1" ]; }

echo "Smoke test em ${URL}"

# Aguarda o container responder (até 30 s)
for _ in $(seq 1 30); do
  curl -fs "${URL}/health" >/dev/null 2>&1 && break
  sleep 1
done

BODY=$(curl -fsS "${URL}/")
HEADERS=$(curl -fsSI "${URL}/")

check "GET /health retorna 200"              curl -fs -o /dev/null "${URL}/health"
check "GET / retorna 200"                    curl -fs -o /dev/null "${URL}/"
check "Página contém a marca ÁguaViva"       grep -q "ÁguaViva" <<<"$BODY"
check "Rótulo da instância foi preenchido"   grep -Eq 'const INSTANCE_LABEL = "[A-Za-z0-9._-]+";' <<<"$BODY"
check "Versão do build foi gravada"          not_contains "__APP_VERSION__" "$BODY"
check "Header X-Content-Type-Options"        grep -qi "x-content-type-options: nosniff" <<<"$HEADERS"
check "Header X-Frame-Options"               grep -qi "x-frame-options: deny" <<<"$HEADERS"
check "Versão do Nginx oculta"               not_contains "server: nginx/[0-9]" "$HEADERS"
check "Rota inexistente retorna 404"         status_is 404 "${URL}/nao-existe"

if [ "$FAIL" -ne 0 ]; then
  echo "Smoke test FALHOU"; exit 1
fi
echo "Smoke test OK"
