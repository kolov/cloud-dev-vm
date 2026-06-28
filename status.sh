#!/usr/bin/env bash
# Show current state, machine type, and IPs of the dev box.
set -euo pipefail
cd "$(dirname "$0")"
source ./config.env
gcloud compute instances describe "$INSTANCE_NAME" \
  --zone="$ZONE" --project="$PROJECT" \
  --format='table(name, status, machineType.basename(), scheduling.provisioningModel, networkInterfaces[0].networkIP:label=INTERNAL_IP)' \
  2>/dev/null || echo "Instance '$INSTANCE_NAME' does not exist. Run ./start.sh to create it."
