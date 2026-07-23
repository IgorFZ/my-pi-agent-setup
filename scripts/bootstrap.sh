#!/bin/bash
set -e

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="$HOME/.pi/agent"

mkdir -p "$TARGET"
cp "$REPO_DIR/config/settings.json" "$TARGET/settings.json"
cp "$REPO_DIR/config/models.json" "$TARGET/models.json"

echo "Config copiada para $TARGET"
echo "Agora rode 'pi' e use /login para autenticar no DeepSeek,"
echo "ou exporte DEEPSEEK_API_KEY manualmente."
