#!/usr/bin/env bash
set -euo pipefail
docker compose config --quiet
docker compose -f compose.yaml -f compose.dind.yaml config --quiet
chart=charts/familiar
helm lint "$chart" --strict
helm template familiar "$chart" --set docker.mode=dind >/dev/null
helm template familiar "$chart" --set docker.mode=external \
  --set docker.host=tcp://engine:2376 --set docker.tlsSecret=client >/dev/null
if helm template familiar "$chart" --set docker.mode=external \
  --set docker.host=tcp://engine:2376 >/dev/null 2>&1; then
  echo 'External Docker must require a client certificate secret' >&2
  exit 1
fi
