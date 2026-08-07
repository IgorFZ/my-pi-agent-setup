#!/usr/bin/env bash
#
# Diagnostica o caminho bare metal e diz o que fazer para cada falha.
#
# Uso:
#   ./scripts/doctor.sh
#
# Sai com 1 se algo essencial estiver quebrado, 0 se estiver tudo utilizável.
# Rode como usuário comum, nunca com sudo — o teste do bwrap dá falso positivo
# como root, que não sofre a restrição de user namespace.
set -uo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SERVER_URL="http://127.0.0.1:49374"
FAILURES=0

ok()   { printf '  \033[32m✓\033[0m %s\n' "$1"; }
bad()  { printf '  \033[31m✗\033[0m %s\n' "$1"; [ -n "${2:-}" ] && printf '      -> %s\n' "$2"; FAILURES=$((FAILURES+1)); }
warn() { printf '  \033[33m!\033[0m %s\n' "$1"; [ -n "${2:-}" ] && printf '      -> %s\n' "$2"; }

if [ "$(id -u)" -eq 0 ]; then
  echo "erro: rode como usuário comum, sem sudo." >&2
  exit 1
fi

echo "== binários =="
for b in ai-jail ai-memory pi opencode; do
  p="$HOME/.local/bin/$b"
  if [ -x "$p" ]; then
    ok "$b $("$p" --version 2>&1 | head -1 | tr -d '\n')"
  elif command -v "$b" >/dev/null 2>&1; then
    ok "$b (em $(command -v "$b"))"
  else
    bad "$b ausente" "./scripts/install-bare-metal.sh"
  fi
done

echo
echo "== sandbox (bwrap) =="
if ! command -v bwrap >/dev/null 2>&1; then
  bad "bwrap não instalado" "sudo ./scripts/host-prereqs.sh"
else
  restrict="$(sysctl -n kernel.apparmor_restrict_unprivileged_userns 2>/dev/null || echo 0)"
  if bwrap --ro-bind / / --unshare-user --unshare-pid true 2>/dev/null; then
    ok "bwrap cria user namespaces"
  else
    if [ "$restrict" = "1" ] && [ ! -e /etc/apparmor.d/bwrap ]; then
      bad "bwrap bloqueado pelo AppArmor (restrict_unprivileged_userns=1)" \
          "sudo ./scripts/host-prereqs.sh"
    else
      bad "bwrap não consegue criar user namespaces" \
          "perfil já existe em /etc/apparmor.d/bwrap? tente logout/login"
    fi
  fi
  # Landlock é defesa em profundidade sobre o bwrap; sem ele o sandbox ainda
  # funciona, então isto é aviso e não falha.
  if grep -q landlock /sys/kernel/security/lsm 2>/dev/null; then
    ok "Landlock LSM disponível"
  else
    warn "Landlock indisponível" "sandbox funciona, sem a camada extra de VFS"
  fi
fi

echo
echo "== servidor ai-memory =="
if systemctl --user is-active ai-memory.service >/dev/null 2>&1; then
  ok "serviço ativo"
else
  bad "serviço inativo" "./scripts/ai-memory-up.sh"
fi

if curl -fsS -o /dev/null "$SERVER_URL/web" 2>/dev/null; then
  ok "responde em $SERVER_URL"
else
  bad "não responde em $SERVER_URL" "journalctl --user -u ai-memory -n 30"
fi

if loginctl show-user "$USER" 2>/dev/null | grep -q 'Linger=yes'; then
  ok "linger ativo (sobrevive ao logout)"
else
  warn "linger inativo" "sudo loginctl enable-linger $USER"
fi

echo
echo "== LLM de consolidação =="
if [ -f "$HOME/.config/ai-memory/env" ]; then
  ok "env presente ($(stat -c %a "$HOME/.config/ai-memory/env"))"
  if grep -q '__DEEPSEEK_API_KEY__' "$HOME/.config/ai-memory/env" 2>/dev/null; then
    bad "chave não substituída no env" "./scripts/ai-memory-up.sh"
  else
    ok "chave preenchida"
  fi
else
  bad "~/.config/ai-memory/env ausente" "./scripts/ai-memory-up.sh"
fi

echo
echo "== integrações dos agentes =="
[ -f "$HOME/.pi/agent/extensions/ai-memory.ts" ] \
  && ok "extensão do Pi instalada" \
  || bad "extensão do Pi ausente" "./scripts/wire-agents.sh pi"
[ -f "$HOME/.config/opencode/plugins/ai-memory.ts" ] \
  && ok "plugin do OpenCode instalado" \
  || bad "plugin do OpenCode ausente" "./scripts/wire-agents.sh opencode"
[ -f "$HOME/.config/opencode/opencode.json" ] \
  && ok "config do OpenCode sincronizada" \
  || bad "config do OpenCode ausente" "./scripts/wire-agents.sh opencode"

echo
echo "== credenciais =="
ENV_SRC=""
for c in "$REPO_DIR/docker/.env" "$REPO_DIR/.env"; do
  [ -f "$c" ] && { ENV_SRC="$c"; break; }
done
if [ -z "$ENV_SRC" ]; then
  bad "nenhum arquivo de env" "cp .env.example docker/.env"
else
  ok "env: ${ENV_SRC#"$REPO_DIR"/}"
  key="$(set -a; . "$ENV_SRC" >/dev/null 2>&1; printf '%s' "${DEEPSEEK_API_KEY:-}")"
  if [ -z "$key" ] || [ "$key" = "coloque-sua-chave-aqui" ]; then
    bad "DEEPSEEK_API_KEY não preenchida" "edite $ENV_SRC"
  else
    ok "DEEPSEEK_API_KEY preenchida"
  fi
fi

echo
echo "== busca web (SearXNG) =="
# O compose publica em 8081 no host; 8080 é a porta interna do container.
if curl -fsS -o /dev/null "http://localhost:8081" 2>/dev/null; then
  ok "SearXNG responde em localhost:8081"
else
  warn "SearXNG não responde em localhost:8081" \
       "docker compose -f docker/docker-compose.yml up -d searxng (a tool web_search fica indisponível)"
fi

echo
if [ "$FAILURES" -eq 0 ]; then
  printf '\033[32mtudo ok\033[0m — rode: ./scripts/agent.sh pi\n'
  exit 0
fi
printf '\033[31m%d problema(s)\033[0m — resolva na ordem acima.\n' "$FAILURES"
exit 1
