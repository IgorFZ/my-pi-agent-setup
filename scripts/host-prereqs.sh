#!/usr/bin/env bash
#
# Pré-requisitos de host para o caminho bare metal (ai-jail).
# Este é o ÚNICO script deste repositório que precisa de root.
#
# Uso:
#   sudo ./scripts/host-prereqs.sh
#
# O que faz:
#   1. Instala o bubblewrap (bwrap), usado pelo ai-jail para criar o sandbox.
#   2. Instala um perfil AppArmor que permite ao bwrap criar user namespaces
#      sem privilégio — bloqueado por padrão no Ubuntu 24.04+ / Debian 13+.
#
# Por que o passo 2 é necessário:
#   Essas distros ativam kernel.apparmor_restrict_unprivileged_userns=1, então
#   o bwrap falha com "setting up uid map: Permission denied". Em vez de
#   desligar a restrição para todo o sistema (sysctl=0), instalamos um perfil
#   direcionado que concede a permissão APENAS ao /usr/bin/bwrap. O resto da
#   política AppArmor continua intacta.
#   Ref: https://github.com/akitaonrails/ai-jail#ubuntu-2404--debian-13-users
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "erro: rode com sudo — sudo $0" >&2
  exit 1
fi

BWRAP_BIN=/usr/bin/bwrap

echo "==> 1/2 bubblewrap"
if [ -x "$BWRAP_BIN" ]; then
  echo "    já instalado: $("$BWRAP_BIN" --version)"
else
  apt-get update
  apt-get install -y --no-install-recommends bubblewrap
fi

echo "==> 2/2 perfil AppArmor para o bwrap"
if [ ! -d /etc/apparmor.d ]; then
  echo "    /etc/apparmor.d ausente — sistema sem AppArmor, nada a fazer."
else
  # abi <abi/4.0> existe no Ubuntu 24.04+; em versões mais antigas o parser
  # rejeita a linha, então só a incluímos quando o arquivo de abi existe.
  if [ -e /etc/apparmor.d/abi/4.0 ]; then
    ABI_LINE='abi <abi/4.0>,'
  else
    ABI_LINE=''
  fi

  cat > /etc/apparmor.d/bwrap <<EOF
# Instalado por pi-agent-setup/scripts/host-prereqs.sh
# Concede criação de user namespace apenas ao bwrap, mantendo o restante da
# política AppArmor do sistema inalterado.
${ABI_LINE}
include <tunables/global>

profile bwrap ${BWRAP_BIN} flags=(unconfined) {
  userns,

  include if exists <local/bwrap>
}
EOF

  if command -v apparmor_parser >/dev/null 2>&1; then
    apparmor_parser -r /etc/apparmor.d/bwrap
    echo "    perfil carregado."
  else
    systemctl reload apparmor
    echo "    apparmor recarregado."
  fi
fi

echo
echo "==> verificação"
# Testa exatamente o que falhava antes: mapear uid dentro de um user namespace.
# Precisa rodar como usuário comum — root não sofre a restrição, então testar
# como root daria um falso positivo.
if [ -n "${SUDO_USER:-}" ] && sudo -u "$SUDO_USER" \
      bwrap --ro-bind / / --unshare-user --unshare-pid true 2>/dev/null; then
  echo "    OK — bwrap consegue criar user namespaces (testado como $SUDO_USER)."
elif [ -z "${SUDO_USER:-}" ]; then
  echo "    (pulado: SUDO_USER não definido — rode ./scripts/doctor.sh como usuário comum)"
else
  echo "    AVISO: o teste do bwrap ainda falhou."
  echo "    Faça logout/login (ou reinicie) e rode: ./scripts/doctor.sh"
  echo "    Se persistir, use o fallback global:"
  echo "      echo 'kernel.apparmor_restrict_unprivileged_userns=0' \\"
  echo "        | sudo tee /etc/sysctl.d/60-userns.conf && sudo sysctl --system"
fi

echo
echo "Pronto. Próximo passo (SEM sudo):"
echo "  ./scripts/install-bare-metal.sh"
