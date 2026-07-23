#!/bin/bash
set -e

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="$HOME/.pi/agent"

mkdir -p "$TARGET/extensions"
cp "$REPO_DIR/config/settings.json" "$TARGET/settings.json"
cp "$REPO_DIR/config/models.json" "$TARGET/models.json"
cp -r "$REPO_DIR/config/extensions/." "$TARGET/extensions/"

echo "Config e extensões copiadas para $TARGET"
echo "Agora rode 'pi' e use /login para autenticar no DeepSeek,"
echo "ou exporte DEEPSEEK_API_KEY manualmente."
echo ""
echo "Para a busca web funcionar, suba o SearXNG (só precisa fazer isso uma vez):"
echo "  cp $REPO_DIR/config/searxng/settings.yml.example $REPO_DIR/config/searxng/settings.yml"
echo "  sed -i \"s|ultrasecretkey|\$(openssl rand -hex 32)|\" $REPO_DIR/config/searxng/settings.yml"
echo "  docker compose -f $REPO_DIR/docker/docker-compose.yml up -d searxng"
echo ""
echo "Rode o Pi local com os 7 built-ins habilitados:"
echo "  $REPO_DIR/scripts/pi-full.sh"