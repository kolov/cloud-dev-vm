#!/usr/bin/env bash
# Create (provision) the dev box. Idempotent: no-op if it already exists.
set -euo pipefail
cd "$(dirname "$0")"
source ./config.env

if gcloud compute instances describe "$INSTANCE_NAME" \
     --zone="$ZONE" --project="$PROJECT" >/dev/null 2>&1; then
  echo "✓ instance '$INSTANCE_NAME' already exists in $ZONE. Use ./start.sh to boot it."
  exit 0
fi

# Firewall for IAP-tunnelled SSH (no public IP). Safe to re-run.
if [ "$USE_IAP" = "true" ]; then
  gcloud compute firewall-rules describe allow-iap-ssh --project="$PROJECT" >/dev/null 2>&1 || \
  gcloud compute firewall-rules create allow-iap-ssh \
    --project="$PROJECT" --direction=INGRESS --action=ALLOW \
    --rules=tcp:22 --source-ranges=35.235.240.0/20 \
    --description="IAP SSH range for dev box"
fi

NET_ARGS=()
[ "$USE_IAP" = "true" ] && NET_ARGS+=(--no-address)

SPOT_ARGS=()
if [ "$USE_SPOT" = "true" ]; then
  SPOT_ARGS+=(--provisioning-model=SPOT --instance-termination-action=STOP)
fi

echo "Creating $INSTANCE_NAME ($MACHINE_TYPE, spot=$USE_SPOT, iap=$USE_IAP) in $ZONE…"
gcloud compute instances create "$INSTANCE_NAME" \
  --project="$PROJECT" --zone="$ZONE" \
  --machine-type="$MACHINE_TYPE" \
  --image-family="$IMAGE_FAMILY" --image-project="$IMAGE_PROJECT" \
  --boot-disk-size="$DISK_SIZE" --boot-disk-type="$DISK_TYPE" \
  --metadata=enable-oslogin=TRUE \
  --metadata-from-file=startup-script=./startup.sh \
  --scopes=cloud-platform \
  "${SPOT_ARGS[@]}" "${NET_ARGS[@]}"

cat <<EOF

✓ Created. First boot runs the provisioning script (~3–5 min: Rust, docker,
  gcloud, aws). Watch it with:
    ./ssh.sh -- 'cloud-init status --wait 2>/dev/null; tail -n 40 /var/log/syslog | grep dev-box'

Then connect:           ./ssh.sh
Stop when idle:         ./stop.sh        (you only pay for the disk while stopped)
EOF
