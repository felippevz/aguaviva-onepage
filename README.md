# ÁguaViva · One-Page na AWS com CI/CD

Projeto do **LAB11 – Projeto Cloud (DevOps LAB · Turma A)**.
🌐 **Página no ar:** http://44.209.108.37 · Repositório: https://github.com/felippevz/aguaviva-onepage
🎬 **Vídeo de apresentação:** https://youtu.be/031ZLDyZRKE

Case 5 — **Companhia ÁguaViva** (Saneamento / Água) · foco: cibersegurança, sistemas legados, conformidade setorial e gestão de riscos críticos.

| Integrante | RA |
|---|---|
| Felippe Vaz Pereira | 26175209 |
| Miguel Santana Dias | 26176306 |
| Fabio Silva | 26174961 |

## Arquitetura

```
 Desenvolvedor ──git push──▶ GitHub (main)
                                │
                                ▼
                     GitHub Actions (ci-cd.yml)
   ┌───────────────┬──────────────────────┬──────────────────┬──────────────────────┐
   │ CI 1/2        │ CI 2/2               │ CD 1/2           │ CD 2/2               │
   │ HTMLHint      │ docker build         │ push da imagem   │ SSH no EC2           │
   │ Hadolint      │ container de teste   │ para o GHCR      │ deploy.sh: pull, run,│
   │ ShellCheck    │ smoke test + health  │ (:sha e :latest) │ /health e rollback   │
   └───────────────┴──────────────────────┴──────────────────┴──────────┬───────────┘
                                                                        ▼
                    Amazon EC2 (Amazon Linux 2023, t3.micro)      ─ Docker
                    container "aguaviva" (Nginx sem root) ─ porta 80 → 8080
                                                                        ▲
                         monitor.yml (a cada 15 min) ── GET /health ────┘
```

## Estrutura

| Caminho | Conteúdo |
|---|---|
| `app/index.html` | One-page do case (rodapé mostra a instância e a versão do build) |
| `Dockerfile` | Imagem Nginx sem privilégios, healthcheck e versão injetada no build |
| `nginx/default.conf` | Porta 8080, endpoint `/health`, cabeçalhos de segurança, gzip |
| `docker/40-instance-label.sh` | Preenche `INSTANCE_LABEL` com o ID da instância EC2 ao subir o container |
| `.github/workflows/ci-cd.yml` | Pipeline CI/CD (4 jobs) |
| `.github/workflows/monitor.yml` | Monitoramento agendado da página em produção |
| `infra/ec2-user-data.sh` | User data do EC2: instala Docker e publica a página no 1º boot |
| `infra/deploy.sh` | Deploy no EC2 com validação de saúde e rollback automático |
| `tests/smoke-test.sh` | Testes de fumaça (HTTP, conteúdo, cabeçalhos, 404) |
| `docker-compose.yml` | Execução local |

## Executar localmente

```bash
docker compose up --build -d
# abrir http://localhost:8088
bash tests/smoke-test.sh http://localhost:8088
```

## Segurança (foco do case)

- Container executa como usuário `nginx` (UID 101), sem root, com `no-new-privileges` e limites de CPU/memória.
- Cabeçalhos `X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy`, `Permissions-Policy`; versão do Nginx oculta.
- Chave SSH e credenciais somente em *GitHub Secrets*; `.pem` bloqueado no `.gitignore`.
- Lint de Dockerfile e scripts no CI; imagem só é publicada após passar nos testes; deploy com rollback automático.
- Metadados do EC2 lidos via IMDSv2 (token).
