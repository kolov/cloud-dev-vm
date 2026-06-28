#!/usr/bin/env bash
# GCE startup-script: provisions a ready-to-code Rust dev box.
# Runs as root on every boot; the heavy install is guarded by a sentinel so
# subsequent boots are fast. The per-boot tail (docker group, perms) is cheap
# and must run every time because OS Login users appear only after first login.
set -euo pipefail

log() { echo "[dev-box startup] $*"; }

# --- per-boot: make sure every human user can use docker ------------------
# OS Login creates users lazily, so we (re)apply this on each boot.
ensure_docker_access() {
  getent group docker >/dev/null || groupadd docker
  # every non-system account (UID >= 1000) that isn't 'nobody'
  while IFS=: read -r name _ uid _ _ _ _; do
    if [ "$uid" -ge 1000 ] && [ "$name" != "nobody" ]; then
      usermod -aG docker "$name" 2>/dev/null || true
    fi
  done < <(getent passwd)
}

SENTINEL=/opt/dev-box-provisioned
if [ -f "$SENTINEL" ]; then
  ensure_docker_access
  log "already provisioned; ensured docker access; done."
  exit 0
fi

export DEBIAN_FRONTEND=noninteractive

log "apt update + base toolchain"
apt-get update -y
apt-get install -y \
  build-essential pkg-config libssl-dev cmake \
  git curl wget unzip jq direnv mosh \
  ca-certificates gnupg lsb-release

# --- Docker + compose v2 ---------------------------------------------------
log "installing docker"
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
chmod a+r /etc/apt/keyrings/docker.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" \
  > /etc/apt/sources.list.d/docker.list
apt-get update -y
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
systemctl enable --now docker

# --- Google Cloud CLI ------------------------------------------------------
log "installing gcloud"
echo "deb [signed-by=/usr/share/keyrings/cloud.google.gpg] https://packages.cloud.google.com/apt cloud-sdk main" \
  > /etc/apt/sources.list.d/google-cloud-sdk.list
curl -fsSL https://packages.cloud.google.com/apt/doc/apt-key.gpg | gpg --dearmor -o /usr/share/keyrings/cloud.google.gpg
apt-get update -y
apt-get install -y google-cloud-cli

# --- AWS CLI v2 ------------------------------------------------------------
log "installing aws cli v2"
ARCH=$(uname -m)   # x86_64 on c3
curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-${ARCH}.zip" -o /tmp/awscliv2.zip
unzip -q /tmp/awscliv2.zip -d /tmp
/tmp/aws/install --update
rm -rf /tmp/aws /tmp/awscliv2.zip

# --- Rust toolchain (system-wide, read-only; user installs go to $HOME) ----
log "installing rust toolchain (shared)"
export RUSTUP_HOME=/opt/rust/rustup
export CARGO_HOME=/opt/rust/cargo
curl -fsSL https://sh.rustup.rs | sh -s -- -y --no-modify-path --profile default
chmod -R a+rX /opt/rust
# add common components
/opt/rust/cargo/bin/rustup component add clippy rustfmt rust-analyzer 2>/dev/null || true

# --- shell environment for all users --------------------------------------
log "writing /etc/profile.d/dev-box.sh"
cat > /etc/profile.d/dev-box.sh <<'PROFILE'
# Shared Rust toolchain (read-only). User-installed binaries live in $HOME.
export RUSTUP_HOME=/opt/rust/rustup
export PATH="/opt/rust/cargo/bin:$HOME/.cargo-installs/bin:$PATH"
# `cargo install` would fail writing to the shared CARGO_HOME, so redirect it.
export CARGO_INSTALL_ROOT="$HOME/.cargo-installs"
# direnv (per-repo .envrc — matches the local dev workflow)
command -v direnv >/dev/null && eval "$(direnv hook bash)"
PROFILE

ensure_docker_access

touch "$SENTINEL"
log "provisioning complete."
