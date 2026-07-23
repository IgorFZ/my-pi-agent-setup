#!/bin/sh
set -e

mkdir -p /root/.pi/agent

# Só copia config na primeira vez — o volume nomeado persiste entre execuções
if [ ! -f /root/.pi/agent/settings.json ]; then
  cp /config/settings.json /root/.pi/agent/settings.json
fi
if [ ! -f /root/.pi/agent/models.json ]; then
  cp /config/models.json /root/.pi/agent/models.json
fi
mkdir -p /root/.pi/agent/extensions /root/.pi/agent/skills
cp -r /config/extensions/. /root/.pi/agent/extensions/
cp -r /config/skills/. /root/.pi/agent/skills/
pi update

exec "$@"
