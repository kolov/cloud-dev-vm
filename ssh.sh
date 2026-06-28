#!/usr/bin/env bash
# SSH into the dev box (IAP tunnel when USE_IAP=true). Extra args/commands are
# forwarded, e.g.  ./ssh.sh -- 'uname -a'   or   ./ssh.sh -- -L 8080:localhost:8080
set -euo pipefail
cd "$(dirname "$0")"
source ./config.env

ARGS=(compute ssh "$INSTANCE_NAME" --zone="$ZONE" --project="$PROJECT")
[ "$USE_IAP" = "true" ] && ARGS+=(--tunnel-through-iap)
exec gcloud "${ARGS[@]}" "$@"
