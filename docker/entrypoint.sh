#!/bin/sh
set -e

mkdir -p /root/.pi/agent

# Sempre sobrescreve com a config versionada no git
cp /config/settings.json /root/.pi/agent/settings.json
cp /config/models.json /root/.pi/agent/models.json

mkdir -p /root/.pi/agent/extensions /root/.pi/agent/skills
cp -r /config/extensions/. /root/.pi/agent/extensions/
cp -r /config/skills/. /root/.pi/agent/skills/

pi update

exec "$@"
