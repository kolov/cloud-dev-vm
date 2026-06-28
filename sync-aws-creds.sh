#!/usr/bin/env bash
# Copy your local ~/.aws (credentials + config, incl. the `ak` profile) to the
# dev box so `aws --profile ak ...` works there. gcloud auth is automatic via
# the VM's service account, so only AWS needs this.
set -euo pipefail
cd "$(dirname "$0")"
source ./config.env

[ -d "$HOME/.aws" ] || { echo "No ~/.aws on this machine — nothing to sync."; exit 1; }

ARGS=(compute scp --recurse "$HOME/.aws" "$INSTANCE_NAME:~/.aws"
      --zone="$ZONE" --project="$PROJECT")
[ "$USE_IAP" = "true" ] && ARGS+=(--tunnel-through-iap)
gcloud "${ARGS[@]}"
echo "✓ ~/.aws synced. Verify on the box: ./ssh.sh -- 'aws --profile ak sts get-caller-identity'"
