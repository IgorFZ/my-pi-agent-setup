#!/usr/bin/env bash
#
# Sobe o servidor ai-memory como serviço systemd de usuário.
#
# Uso:
#   ./scripts/ai-memory-up.sh            # renderiza env, instala unit, sobe
#   ./scripts/ai-memory-up.sh --status    # só mostra estado e saúde
#
# Idempotente: rodar de novo re-renderiza o env e reinicia o serviço, o que é
# como você aplica mudança de modelo ou de chave.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONF_DIR="$HOME/.config/ai-memory"
DATA_DIR="$HOME/.local/share/ai-memory"
UNIT_DIR="$HOME/.config/systemd/user"
AI_MEMORY="$HOME/.local/bin/ai-memory"
URL="http://127.0.0.1:49374"

show_status() {
  echo "==> systemd"
  systemctl --user --no-pager status ai-memory.service 2>&1 | head -12 || true
  echo
  echo "==> saúde"
  "$AI_MEMORY" status 2>&1 | head -30 || true
  echo
  echo "wiki web:  $URL/web"
}

if [ "${1:-}" = "--status" ]; then
  show_status
  exit 0
fi

if [ ! -x "$AI_MEMORY" ]; then
  echo "erro: ai-memory não encontrado em $AI_MEMORY" >&2
  echo "rode primeiro: ./scripts/install-bare-metal.sh ai-memory" >&2
  exit 1
fi

# --- 1. chave do LLM --------------------------------------------------------
# Reaproveita o mesmo arquivo de env que o caminho Docker já usa, para não
# haver duas cópias da chave divergindo.
ENV_SRC=""
for candidate in "$REPO_DIR/docker/.env" "$REPO_DIR/.env"; do
  if [ -f "$candidate" ]; then ENV_SRC="$candidate"; break; fi
done

if [ -z "$ENV_SRC" ]; then
  echo "erro: nenhum arquivo de env encontrado." >&2
  echo "crie um a partir do template:  cp .env.example docker/.env" >&2
  exit 1
fi

# shellcheck disable=SC1090
DEEPSEEK_API_KEY="$(set -a; . "$ENV_SRC" >/dev/null 2>&1; printf '%s' "${DEEPSEEK_API_KEY:-}")"

if [ -z "$DEEPSEEK_API_KEY" ] || [ "$DEEPSEEK_API_KEY" = "coloque-sua-chave-aqui" ]; then
  echo "erro: DEEPSEEK_API_KEY ausente ou não preenchida em $ENV_SRC" >&2
  exit 1
fi
echo "==> chave lida de $ENV_SRC"

# --- 2. renderiza ~/.config/ai-memory/env -----------------------------------
mkdir -p "$CONF_DIR" "$DATA_DIR"
# 0600 antes de escrever: o arquivo carrega a chave da API em texto plano.
umask 077
sed "s|__DEEPSEEK_API_KEY__|${DEEPSEEK_API_KEY}|" \
  "$REPO_DIR/bare-metal/ai-memory/env.example" > "$CONF_DIR/env"
chmod 600 "$CONF_DIR/env"
umask 022
echo "==> env renderizado em $CONF_DIR/env (0600)"

# --- 3. init (uma vez) ------------------------------------------------------
# O config fica no caminho padrão (<data-dir>/config.toml) para que qualquer
# comando `ai-memory ...` rodado na mão leia o mesmo config do servidor.
if [ ! -f "$DATA_DIR/config.toml" ]; then
  echo "==> ai-memory init"
  "$AI_MEMORY" --data-dir "$DATA_DIR" init
else
  echo "==> config.toml já existe, mantendo"
fi

# --- 4. unit systemd --------------------------------------------------------
mkdir -p "$UNIT_DIR"
install -m 0644 "$REPO_DIR/bare-metal/ai-memory/ai-memory.service" \
  "$UNIT_DIR/ai-memory.service"
systemctl --user daemon-reload
systemctl --user enable ai-memory.service >/dev/null
systemctl --user restart ai-memory.service
echo "==> serviço reiniciado"

# Sobrevive ao logout, senão a memória morre junto com a sessão gráfica.
if ! loginctl show-user "$USER" 2>/dev/null | grep -q 'Linger=yes'; then
  echo "    nota: para o serviço sobreviver ao logout, rode uma vez:"
  echo "      sudo loginctl enable-linger $USER"
fi

# --- 5. health check --------------------------------------------------------
echo "==> aguardando o servidor responder"
for i in $(seq 1 30); do
  if curl -fsS -o /dev/null "$URL/web" 2>/dev/null; then
    echo "    OK — respondendo em $URL (após ${i}s)"
    break
  fi
  if [ "$i" -eq 30 ]; then
    echo "    FALHOU após 30s. Logs:" >&2
    journalctl --user -u ai-memory.service -n 30 --no-pager >&2
    exit 1
  fi
  sleep 1
done

echo
echo "Pronto. Wiki: $URL/web"
echo "Próximo passo:  ./scripts/wire-agents.sh"
