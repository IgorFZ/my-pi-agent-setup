#!/usr/bin/env bash
#
# Conecta Pi e OpenCode ao servidor ai-memory.
#
# Uso:
#   ./scripts/wire-agents.sh              # conecta os dois
#   ./scripts/wire-agents.sh pi           # só o Pi
#   ./scripts/wire-agents.sh opencode     # só o OpenCode
#
# Idempotente: rodar de novo regenera as integrações na versão atual do
# ai-memory. É assim que se atualiza depois de um upgrade do binário.
#
# O que é gerado (NÃO editar à mão — some no próximo run):
#   ~/.pi/agent/extensions/ai-memory.ts        captura de ciclo de vida + ponte
#                                              das tools MCP para dentro do Pi
#   ~/.config/opencode/plugins/ai-memory.ts    plugin de ciclo de vida
#
# O que é sincronizado deste repo:
#   config/settings.json, config/models.json, config/extensions/, config/skills/
#     -> ~/.pi/agent/
#   config/opencode/opencode.json -> ~/.config/opencode/opencode.json
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
AI_MEMORY="$HOME/.local/bin/ai-memory"
SERVER_URL="http://127.0.0.1:49374"
PI_DIR="$HOME/.pi/agent"
OC_DIR="$HOME/.config/opencode"

if [ ! -x "$AI_MEMORY" ]; then
  echo "erro: ai-memory não encontrado. rode ./scripts/install-bare-metal.sh" >&2
  exit 1
fi

if ! curl -fsS -o /dev/null "$SERVER_URL/web" 2>/dev/null; then
  echo "erro: servidor ai-memory não responde em $SERVER_URL" >&2
  echo "rode primeiro: ./scripts/ai-memory-up.sh" >&2
  exit 1
fi

wire_pi() {
  echo "==> Pi"
  mkdir -p "$PI_DIR/extensions" "$PI_DIR/skills"

  # Config versionada primeiro. Isto é uma cópia, não um merge: o repo é a fonte
  # da verdade para settings/models. auth.json e models-store.json ficam de fora
  # de propósito — são estado local com credencial.
  cp "$REPO_DIR/config/settings.json" "$PI_DIR/settings.json"
  cp "$REPO_DIR/config/models.json"   "$PI_DIR/models.json"
  # Copia por conteúdo (não apaga o diretório), senão o ai-memory.ts gerado
  # logo abaixo seria removido a cada sincronização.
  cp -r "$REPO_DIR/config/extensions/." "$PI_DIR/extensions/"
  cp -r "$REPO_DIR/config/skills/."     "$PI_DIR/skills/"
  echo "    config do repo sincronizada"

  # O Pi não lê mcp.json; a extensão gerada faz as duas coisas — captura de
  # ciclo de vida e registro das tools MCP do ai-memory via pi.registerTool.
  "$AI_MEMORY" install-hooks --agent pi --apply --server-url "$SERVER_URL" \
    2>&1 | grep -vE '^\s*$|INFO' | sed 's/^/    /' || true
  echo "    extensão: $PI_DIR/extensions/ai-memory.ts"
}

wire_opencode() {
  echo "==> OpenCode"
  mkdir -p "$OC_DIR/plugins"

  # Inclui o bloco mcp.ai-memory, então não é preciso rodar install-mcp aqui
  # (ver config/opencode/README.md).
  cp "$REPO_DIR/config/opencode/opencode.json" "$OC_DIR/opencode.json"
  echo "    config do repo sincronizada"

  "$AI_MEMORY" install-hooks --agent opencode --apply --server-url "$SERVER_URL" \
    2>&1 | grep -vE '^\s*$|INFO' | sed 's/^/    /' || true
  echo "    plugin: $OC_DIR/plugins/ai-memory.ts"
}

targets=("$@")
if [ ${#targets[@]} -eq 0 ]; then
  targets=(pi opencode)
fi

for t in "${targets[@]}"; do
  case "$t" in
    pi)       wire_pi ;;
    opencode) wire_opencode ;;
    *) echo "erro: alvo desconhecido '$t' (use: pi, opencode)" >&2; exit 1 ;;
  esac
done

echo
echo "Pronto. Os agentes leem extensões só na inicialização — se um deles"
echo "estava aberto, reinicie."
echo
echo "Rodar sandboxed com memória compartilhada:"
echo "  ./scripts/agent.sh pi"
echo "  ./scripts/agent.sh opencode"
