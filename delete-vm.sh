#!/usr/bin/env bash
# Permanently delete the dev box AND its boot disk. Asks for confirmation.
set -euo pipefail
cd "$(dirname "$0")"
source ./config.env

read -rp "Delete instance '$INSTANCE_NAME' and its boot disk in $ZONE? [y/N] " ans
case "$ans" in
  y|Y) ;;
  *) echo "Aborted."; exit 1 ;;
esac

gcloud compute instances delete "$INSTANCE_NAME" \
  --zone="$ZONE" --project="$PROJECT" --delete-disks=all
echo "✓ Deleted."
