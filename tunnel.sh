#!/usr/bin/env bash
# Open a persistent IAP tunnel forwarding a local port to the VM's SSH port, so
# JetBrains Gateway (or any SSH client) can reach the IAP-only box at
# localhost:$LOCAL_PORT. Leave this running in a terminal while you work.
#
#   ./tunnel.sh                 # forwards localhost:2222 -> dev-box:22
#   LOCAL_PORT=2200 ./tunnel.sh # pick a different local port
#
# In Gateway: New SSH Connection -> Host: localhost  Port: 2222  User: <your
# OS-Login username>. Then open the remote project folder.
set -euo pipefail
cd "$(dirname "$0")"
source ./config.env

LOCAL_PORT="${LOCAL_PORT:-2222}"

if [ "$USE_IAP" != "true" ]; then
  echo "USE_IAP=false — the box has a public IP, so no tunnel is needed."
  echo "Point Gateway straight at the instance via ./ssh.sh's host config."
  exit 0
fi

echo "Tunnelling localhost:$LOCAL_PORT -> $INSTANCE_NAME:22 (Ctrl-C to stop)…"
echo "Gateway / ssh target:  localhost  port $LOCAL_PORT"
exec gcloud compute start-iap-tunnel "$INSTANCE_NAME" 22 \
  --local-host-port="localhost:$LOCAL_PORT" \
  --zone="$ZONE" --project="$PROJECT"
