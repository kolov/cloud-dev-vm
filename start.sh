#!/usr/bin/env bash
# Boot the dev box (creates it on first run).
set -euo pipefail
cd "$(dirname "$0")"
source ./config.env

if ! gcloud compute instances describe "$INSTANCE_NAME" \
       --zone="$ZONE" --project="$PROJECT" >/dev/null 2>&1; then
  exec ./create-vm.sh
fi

echo "Starting $INSTANCE_NAME…"
gcloud compute instances start "$INSTANCE_NAME" --zone="$ZONE" --project="$PROJECT"
echo "✓ Running. Connect with ./ssh.sh"
