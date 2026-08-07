#!/bin/bash
# Setup local mínimo: só sincroniza a config versionada para ~/.pi/agent.
# Sem sandbox, sem memória de longo prazo.
#
# Para o setup completo bare metal (ai-jail + ai-memory + OpenCode):
#   sudo ./scripts/host-prereqs.sh     # uma vez, precisa de root
#   ./scripts/install-bare-metal.sh
#   ./scripts/ai-memory-up.sh
#   ./scripts/wire-agents.sh           # cobre também o que este script faz
set -e

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="$HOME/.pi/agent"

mkdir -p "$TARGET/extensions" "$TARGET/skills"
cp "$REPO_DIR/config/settings.json" "$TARGET/settings.json"
cp "$REPO_DIR/config/models.json" "$TARGET/models.json"
# Copia por conteúdo, sem apagar o diretório: se o ai-memory já instalou seu
# ai-memory.ts aqui, ele precisa sobreviver a uma sincronização.
cp -r "$REPO_DIR/config/extensions/." "$TARGET/extensions/"
cp -r "$REPO_DIR/config/skills/." "$TARGET/skills/"

echo "Config, extensões e skills copiadas para $TARGET"
echo "Agora rode 'pi' e use /login para autenticar no DeepSeek,"
echo "ou exporte DEEPSEEK_API_KEY manualmente."
echo ""
echo "Para a busca web funcionar, suba o SearXNG (só precisa fazer isso uma vez):"
echo "  cp $REPO_DIR/config/searxng/settings.yml.example $REPO_DIR/config/searxng/settings.yml"
echo "  sed -i \"s|ultrasecretkey|\$(openssl rand -hex 32)|\" $REPO_DIR/config/searxng/settings.yml"
echo "  docker compose -f $REPO_DIR/docker/docker-compose.yml up -d searxng"
echo ""
echo "Rode o Pi local com os built-ins habilitados:"
echo "  $REPO_DIR/scripts/pi-full.sh"
echo ""
echo "Ou sandboxed, com memória compartilhada entre Pi e OpenCode:"
echo "  $REPO_DIR/scripts/agent.sh pi"
