#!/bin/sh
# Executado pelo entrypoint oficial do Nginx antes de o servidor subir.
# Preenche a constante INSTANCE_LABEL do index.html com a variável de ambiente
# INSTANCE_LABEL (no EC2, o deploy envia o ID da instância) ou, se vazia, com o hostname.
set -e

HTML=/usr/share/nginx/html/index.html
LABEL="${INSTANCE_LABEL:-$(hostname)}"

# Aceita apenas caracteres seguros para evitar injeção no HTML/JS
LABEL=$(printf '%s' "$LABEL" | tr -cd 'A-Za-z0-9._-' | cut -c1-63)
[ -n "$LABEL" ] || LABEL="web-srv-01"

# O container roda sem root e o diretório html pertence ao root: reescreve o arquivo no lugar
TMP=$(mktemp)
sed "s|const INSTANCE_LABEL = \"[^\"]*\";|const INSTANCE_LABEL = \"${LABEL}\";|" "$HTML" > "$TMP"
cat "$TMP" > "$HTML"
rm -f "$TMP"
echo "40-instance-label.sh: INSTANCE_LABEL=${LABEL}"
