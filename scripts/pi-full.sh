#!/bin/bash
export SEARXNG_URL="${SEARXNG_URL:-http://localhost:8080}"
exec pi --tools read,write,edit,bash,grep,find,ls "$@"