#!/usr/bin/env bash
#
# Roda um agente bare metal, sandboxed e com memória de longo prazo.
#
# Uso:
#   ./scripts/agent.sh pi                    # Pi
#   ./scripts/agent.sh opencode              # OpenCode
#   ./scripts/agent.sh                       # retoma o workstream mais recente
#   ./scripts/agent.sh pi --dry-run-jail     # mostra os mounts e sai
#
# O diretório ATUAL é o projeto: ele é a única coisa montada read-write dentro
# do sandbox. Rode de dentro do projeto em que você quer trabalhar, não daqui.
#
# A ordem `ai-jail ai-memory run <harness>` é intencional e não comutativa:
# o ai-jail precisa ficar do lado de fora para que o launcher e o harness filho
# caiam no MESMO jail. Invertido (`ai-memory run ai-jail pi`) a memória rodaria
# fora do sandbox, e `ai-memory run pi` sozinho não cria sandbox nenhum.
#
# É o `ai-memory run` que dá continuidade entre agentes: sair do Pi no meio de
# uma tarefa e abrir o OpenCode no mesmo diretório continua o mesmo workstream,
# com handoff entregue antes do primeiro prompt.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
AI_JAIL="$HOME/.local/bin/ai-jail"
AI_MEMORY="$HOME/.local/bin/ai-memory"
SERVER_URL="http://127.0.0.1:49374"

HARNESS="${1:-}"
[ $# -gt 0 ] && shift

case "$HARNESS" in
  pi|opencode|"") ;;
  # Imprime o bloco de comentário do topo (após o shebang) até a primeira
  # linha que não é comentário, para o help não sair de sincronia com o doc.
  -h|--help) awk 'NR>1 && /^#/ {sub(/^# ?/,""); print; next} NR>1 {exit}' "$0"; exit 0 ;;
  *) echo "erro: harness '$HARNESS' não suportado (use: pi, opencode)" >&2; exit 1 ;;
esac

# --- preflight ---------------------------------------------------------------
fail() { echo "erro: $1" >&2; [ -n "${2:-}" ] && echo "  -> $2" >&2; exit 1; }

[ -x "$AI_JAIL" ]   || fail "ai-jail não instalado"   "./scripts/install-bare-metal.sh"
[ -x "$AI_MEMORY" ] || fail "ai-memory não instalado" "./scripts/install-bare-metal.sh"

# O bwrap falhando aqui é o modo de falha mais comum no Ubuntu 24.04+, e a
# mensagem crua ("setting up uid map: Permission denied") não diz o que fazer.
if ! bwrap --ro-bind / / --unshare-user --unshare-pid true 2>/dev/null; then
  fail "bwrap não consegue criar user namespaces (restrição do AppArmor)" \
       "sudo ./scripts/host-prereqs.sh"
fi

curl -fsS -o /dev/null "$SERVER_URL/web" 2>/dev/null \
  || fail "servidor ai-memory não responde em $SERVER_URL" "./scripts/ai-memory-up.sh"

if [ "$HARNESS" = "pi" ] && [ ! -f "$HOME/.pi/agent/extensions/ai-memory.ts" ]; then
  fail "Pi não está conectado à memória" "./scripts/wire-agents.sh pi"
fi
if [ "$HARNESS" = "opencode" ] && [ ! -f "$HOME/.config/opencode/plugins/ai-memory.ts" ]; then
  fail "OpenCode não está conectado à memória" "./scripts/wire-agents.sh opencode"
fi

# --- ambiente ---------------------------------------------------------------
# O ai-jail herda as variáveis do shell, então exportar aqui basta para que os
# agentes autentiquem lá dentro. É também por isso que o repo nunca põe chave
# em arquivo de config: config/models.json usa "$DEEPSEEK_API_KEY" e
# config/opencode/opencode.json usa "{env:DEEPSEEK_API_KEY}".
ENV_SRC=""
for candidate in "$REPO_DIR/docker/.env" "$REPO_DIR/.env"; do
  [ -f "$candidate" ] && { ENV_SRC="$candidate"; break; }
done
if [ -n "$ENV_SRC" ]; then
  set -a
  # shellcheck disable=SC1090
  . "$ENV_SRC"
  set +a
fi
[ -n "${DEEPSEEK_API_KEY:-}" ] || fail "DEEPSEEK_API_KEY não definida" \
  "preencha docker/.env (cp .env.example docker/.env)"

# O compose publica o SearXNG em 8081 no host (8081:8080), então o padrão do
# host é 8081 — dentro do container do Pi é que vale http://searxng:8080.
export SEARXNG_URL="${SEARXNG_URL:-http://localhost:8081}"

# --- run ---------------------------------------------------------------------
JAIL_FLAGS=()
if [ "${1:-}" = "--dry-run-jail" ]; then
  JAIL_FLAGS+=(--dry-run)
  shift
fi

echo "projeto : $PWD"
echo "harness : ${HARNESS:-(retomar mais recente)}"
echo "memória : $SERVER_URL"
echo

exec "$AI_JAIL" "${JAIL_FLAGS[@]}" "$AI_MEMORY" run ${HARNESS:+"$HARNESS"} "$@"
