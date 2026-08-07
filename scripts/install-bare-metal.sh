#!/usr/bin/env bash
#
# Instala o toolchain bare metal em ~/.local (sem root, idempotente).
#
#   ai-jail    sandbox (bwrap) que confina o agente ao diretório do projeto
#   ai-memory  memória de longo prazo compartilhada entre agentes
#   opencode   segundo agente, alternativa ao Pi
#
# Uso:
#   ./scripts/install-bare-metal.sh              # instala/atualiza tudo
#   ./scripts/install-bare-metal.sh ai-jail      # só um componente
#
# Rodar de novo atualiza para a última release. Antes disso, rode uma vez:
#   sudo ./scripts/host-prereqs.sh
set -euo pipefail

# Resolve o symlink (ex.: ~/.local/bin/install-bare-metal.sh) para achar o repo
# e linkar o atalho `ai-env` de volta para scripts/.
REPO_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"

BIN_DIR="$HOME/.local/bin"
OPT_DIR="$HOME/.local/opt"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$BIN_DIR" "$OPT_DIR"

case "$(uname -m)" in
  x86_64)          ARCH=x86_64 ;;
  aarch64|arm64)   ARCH=aarch64 ;;
  *) echo "erro: arquitetura não suportada: $(uname -m)" >&2; exit 1 ;;
esac

# Baixa um asset de release e o valida contra o .sha256 publicado ao lado.
# Um download corrompido ou substituído aborta a instalação em vez de virar
# um binário executado às cegas.
#
# Imprime o caminho do arquivo baixado no stdout. O nome do arquivo é o basename
# da URL, e não um nome escolhido por nós: o .sha256 publicado tem o formato
# "<hash>  <basename-original>", então renomear o download faz o `sha256sum -c`
# procurar um arquivo que não existe.
fetch_verified() {
  local url="$1" dir="$2"
  local name; name="$(basename "$url")"
  curl -fsSL "$url" -o "$dir/$name"
  curl -fsSL "$url.sha256" -o "$dir/$name.sha256"
  (cd "$dir" && sha256sum -c "$name.sha256" >/dev/null) \
    || { echo "erro: checksum não confere para $name" >&2; return 1; }
  echo "    checksum OK" >&2
  printf '%s\n' "$dir/$name"
}

install_ai_jail() {
  echo "==> ai-jail"
  local tgz
  tgz="$(fetch_verified \
    "https://github.com/akitaonrails/ai-jail/releases/latest/download/ai-jail-linux-${ARCH}.tar.gz" \
    "$TMP")"
  tar xzf "$tgz" -C "$TMP"
  install -m 0755 "$TMP/ai-jail" "$BIN_DIR/ai-jail"
  echo "    $("$BIN_DIR/ai-jail" --version) -> $BIN_DIR/ai-jail"
}

install_ai_memory() {
  echo "==> ai-memory"
  local tgz dest="$OPT_DIR/ai-memory"
  tgz="$(fetch_verified \
    "https://github.com/akitaonrails/ai-memory/releases/latest/download/ai-memory-linux-${ARCH}.tar.gz" \
    "$TMP")"
  # A árvore inteira é extraída porque o install-hooks descobre os templates
  # em hooks/ pelo diretório irmão do binário. Só o binário não basta.
  rm -rf "$dest"
  mkdir -p "$dest"
  tar xzf "$tgz" -C "$dest"
  chmod +x "$dest/ai-memory"
  ln -sfn "$dest/ai-memory" "$BIN_DIR/ai-memory"
  echo "    $("$BIN_DIR/ai-memory" --version) -> $dest (hooks/ ao lado do binário)"

  # Um servidor que já estava rodando continua no binário ANTIGO: no Linux o
  # inode sobrevive ao rm enquanto o processo o mantém aberto. Reinicia para o
  # servidor e o CLI ficarem na mesma versão.
  if systemctl --user is-active ai-memory.service >/dev/null 2>&1; then
    systemctl --user restart ai-memory.service
    echo "    serviço reiniciado na versão nova"
  fi
}

install_opencode() {
  echo "==> opencode"
  # Instalador oficial: baixa em ~/.opencode/bin e acrescenta o PATH no seu
  # shell rc. Criamos um symlink em ~/.local/bin para não depender disso.
  curl -fsSL https://opencode.ai/install | bash
  if [ -x "$HOME/.opencode/bin/opencode" ]; then
    ln -sfn "$HOME/.opencode/bin/opencode" "$BIN_DIR/opencode"
  fi
  echo "    opencode $("$BIN_DIR/opencode" --version) -> $BIN_DIR/opencode"
}

install_ai_env() {
  echo "==> ai-env"
  ln -sfn "$REPO_DIR/scripts/ai-env" "$BIN_DIR/ai-env"
  echo "    $BIN_DIR/ai-env -> $REPO_DIR/scripts/ai-env"
}

targets=("$@")
if [ ${#targets[@]} -eq 0 ]; then
  targets=(ai-jail ai-memory opencode ai-env)
fi

for t in "${targets[@]}"; do
  case "$t" in
    ai-jail)   install_ai_jail ;;
    ai-memory) install_ai_memory ;;
    opencode)  install_opencode ;;
    ai-env)    install_ai_env ;;
    *) echo "erro: componente desconhecido '$t' (use: ai-jail, ai-memory, opencode, ai-env)" >&2; exit 1 ;;
  esac
done

echo
case ":$PATH:" in
  *":$BIN_DIR:"*) ;;
  *) echo "AVISO: $BIN_DIR não está no PATH. Acrescente ao seu shell rc:"
     echo "  export PATH=\"\$HOME/.local/bin:\$PATH\""
     echo ;;
esac

echo "Pronto. Próximos passos:"
echo "  ./scripts/ai-memory-up.sh     # sobe o servidor de memória"
echo "  ./scripts/wire-agents.sh      # conecta Pi e OpenCode à memória"
echo "  ./scripts/agent.sh pi         # roda o Pi sandboxed com memória"
