#!/bin/bash
# Pi local, sem sandbox e sem memória — o caminho mais curto.
# Para rodar sandboxed e com memória de longo prazo: ./scripts/agent.sh pi
#
# 8081 e não 8080: o compose publica o SearXNG como "8081:8080", então 8080 é a
# porta INTERNA do container. Do host, o serviço está em 8081.
export SEARXNG_URL="${SEARXNG_URL:-http://localhost:8081}"
exec pi --tools read,write,edit,bash,grep,find,ls "$@"
