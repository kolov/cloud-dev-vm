#!/usr/bin/env bash
# Stop the dev box. You keep paying only for the persistent disk (~$10/mo).
set -euo pipefail
cd "$(dirname "$0")"
source ./config.env
echo "Stopping $INSTANCE_NAME…"
gcloud compute instances stop "$INSTANCE_NAME" --zone="$ZONE" --project="$PROJECT"
echo "✓ Stopped."
