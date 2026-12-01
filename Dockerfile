# ---------------------------------------------------------------------------
# Companhia ÁguaViva — One-Page institucional
# Imagem de produção: Nginx sem privilégios de root (usuário "nginx", UID 101)
# ---------------------------------------------------------------------------
FROM nginxinc/nginx-unprivileged:1.27-alpine

# Versão do build (SHA curto do commit), injetada pelo pipeline do GitHub Actions
ARG APP_VERSION=dev

LABEL org.opencontainers.image.title="aguaviva-onepage" \
      org.opencontainers.image.description="One-page da Companhia ÁguaViva servida por Nginx" \
      org.opencontainers.image.version="${APP_VERSION}" \
      org.opencontainers.image.licenses="MIT"

# Rótulo exibido no rodapé da página; se vazio, o script usa o hostname do container
ENV INSTANCE_LABEL=""

# Configuração do servidor web (porta 8080, /health, cabeçalhos de segurança)
COPY --chown=nginx:nginx nginx/default.conf /etc/nginx/conf.d/default.conf

# Script executado automaticamente pelo entrypoint oficial do Nginx na subida do container
COPY --chown=nginx:nginx docker/40-instance-label.sh /docker-entrypoint.d/40-instance-label.sh

# Conteúdo estático da one-page
COPY --chown=nginx:nginx app/ /usr/share/nginx/html/

# Grava a versão do build no rodapé da página
# (o diretório pertence ao root; por isso reescrevemos o arquivo em vez de usar "sed -i")
RUN sed "s/__APP_VERSION__/${APP_VERSION}/" /usr/share/nginx/html/index.html > /tmp/index.html \
 && cat /tmp/index.html > /usr/share/nginx/html/index.html \
 && rm /tmp/index.html \
 && chmod 755 /docker-entrypoint.d/40-instance-label.sh

EXPOSE 8080

# O Docker marca o container como "unhealthy" se o endpoint /health parar de responder
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -qO- http://127.0.0.1:8080/health || exit 1
