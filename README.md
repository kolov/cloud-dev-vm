# cloud-dev-vm

A throwaway, burst-only GCP VM that replaces a powerful laptop for **local-style
development** — clone a repo, `cargo build`, run the app, hit it with Postgres in
docker. Not specific to any one project.

The model is **offload, not replace**: keep your laptop as the editor + browser
(VS Code Remote-SSH / JetBrains Gateway over SSH), and let the VM do the
compiling and running. Stop the box when you're idle — you only pay for the disk
(~$10/mo) while it's stopped.

## Quick start

```bash
./start.sh          # creates the VM on first run, else just boots it
# wait ~3–5 min for first-boot provisioning (Rust, docker, gcloud, aws)
./ssh.sh            # connect (IAP tunnel, no public IP)
./stop.sh           # stop when done for the day
./status.sh         # state / machine type / internal IP
./delete-vm.sh      # tear it all down (with confirmation)
```

Editor: see **[Running IntelliJ against the box](#running-intellij-against-the-box)**
below. For VS Code, point **Remote-SSH** at the host `gcloud` configures (run
`./ssh.sh` once so the SSH config / known_hosts get written, then reuse that alias).

## Running IntelliJ against the box

Two ways. **Gateway is recommended** — it keeps indexing + building on the VM
(the whole point) and needs no file sync.

### Option A — JetBrains Gateway (thin client, recommended)

The full IDE backend runs **on the VM**; your Mac renders a thin client. One copy
of the code, on the VM disk. Because the box is IAP-only (no public IP), front it
with a tunnel:

```bash
./start.sh        # box running
./tunnel.sh       # leave running: forwards localhost:2222 -> dev-box:22
```

Then in **Gateway → New SSH Connection**: Host `localhost`, Port `2222`, User =
your OS-Login username (`./ssh.sh -- whoami` if unsure), pick the IDE (IDEA /
RustRover), open the remote project folder. Indexing, `cargo build`, the running
app, and Postgres-in-docker all execute on the VM; only the UI is local.

> `USE_IAP=false`? The box has a public IP — skip `tunnel.sh` and point Gateway
> straight at it via the host `./ssh.sh` configures.

### Option B — local IntelliJ + Mutagen sync (fallback)

Only if the thin client feels laggy. IntelliJ runs fully local; `mutagen.yml`
mirrors the project to the VM, where you build/run over SSH.

```bash
brew install mutagen-io/mutagen/mutagen
./tunnel.sh                       # another terminal — gives localhost:2222
# edit mutagen.yml: set alpha (local path) + beta (VM path + your OS-Login user)
mutagen project start             # start syncing
mutagen project list              # watch status / conflicts
mutagen project terminate         # stop
```

`mutagen.yml` deliberately **excludes `target/`, `.git`, `node_modules`,
`.idea`** — Rust build output is huge and churns constantly; syncing it kills
performance and causes conflicts. So the VM builds into its own `target/` and
your laptop indexes its own copy. (Don't SSHFS-mount the disk and open it locally
— IntelliJ indexing over SSHFS is unusably slow.)

## Helper scripts

| Script | What it does |
|---|---|
| `start.sh` | Boot the VM (creates it on first run). |
| `stop.sh` | Stop the VM — only the disk is billed while stopped. |
| `ssh.sh` | SSH in over the IAP tunnel; forwards extra args (`./ssh.sh -- 'cargo --version'`). |
| `tunnel.sh` | Persistent IAP port-forward `localhost:2222 → dev-box:22` for **Gateway**/SSH clients. |
| `status.sh` | Show state / machine type / internal IP. |
| `sync-aws-creds.sh` | Copy `~/.aws` (the `ak` profile) to the box. |
| `create-vm.sh` | Provision the VM + IAP firewall rule (idempotent; `start.sh` calls it). |
| `delete-vm.sh` | Tear down the VM + boot disk (confirms first). |
| `config.env` | All defaults — machine type, zone, spot, disk, IAP. |
| `mutagen.yml` | Sync config for the local-IntelliJ fallback (Option B). |

## What you get on the box

Installed by `startup.sh` on first boot:

- **Rust** toolchain (shared, read-only under `/opt/rust`) + clippy, rustfmt,
  rust-analyzer. `cargo install` is redirected to `~/.cargo-installs` so it works
  without touching the shared dir.
- **Docker + compose v2** — your login user is added to the `docker` group
  automatically (log out/in once after the very first login to pick up the group).
- **gcloud** — authenticates automatically as the VM's service account
  (`cloud-platform` scope), so `gsutil`/`gcloud` to your GCP project just work.
- **AWS CLI v2** — run `./sync-aws-creds.sh` once to copy your `~/.aws` (the `ak`
  profile) over.
- **direnv** (bash hook preinstalled) — per-repo `.envrc` like your local setup.
- build-essential, pkg-config, libssl-dev, cmake, git, jq, mosh.

## Default machine

`c3-standard-8` — 8 vCPU / 32 GB, **spot** (preemptible), 100 GB pd-balanced,
zone `us-east4-c`. Sized for: incremental Rust builds + the running app +
Postgres-in-docker + rust-analyzer, all at once. Everything is overridable via
`config.env` (or one-off env vars):

```bash
MACHINE_TYPE=c3-standard-16 ./start.sh   # bigger box for this session
USE_SPOT=false ./start.sh                # on-demand, never preempted
ZONE=europe-west1-b ./start.sh           # different region
```

## Cost (approx, us-east4, Jan-2026 rates)

| Machine | vCPU / RAM | on-demand /hr | spot /hr |
|---|---|---|---|
| c3-standard-4 | 4 / 16 GB | ~$0.21 | ~$0.09 |
| **c3-standard-8** (default) | 8 / 32 GB | ~$0.42 | ~$0.17 |
| c3-highcpu-16 | 16 / 32 GB | ~$0.69 | ~$0.28 |

- Disk: ~100 GB pd-balanced ≈ **$10/mo**, billed even while stopped.
- 8 hrs/day × 22 days on default **spot** ≈ **~$30/mo** + disk.
- Same on **on-demand** ≈ **~$74/mo** + disk.
- Leaving it running 24/7 is the trap — `./stop.sh` is the whole cost story.

Spot eviction just stops the VM (`--instance-termination-action=STOP`); your disk
and work survive — `./start.sh` brings it back.

## Notes / caveats

- **Interactive/browser work stays local.** Remote compile is great; remote
  graphical or browser-in-the-loop testing is worse — run that on the laptop.
- **First login + docker group:** the startup script adds your user to `docker`
  on each boot, but group membership only applies to *new* sessions — reconnect
  once if `docker ps` says permission denied (or `sudo usermod -aG docker $USER`).
- **IAP SSH:** `create-vm.sh` opens a firewall rule for the IAP range
  (`35.235.240.0/20`) on tcp:22 and gives the VM no public IP. Set
  `USE_IAP=false` in `config.env` for a classic public-IP + SSH setup.
- **Secrets:** gcloud is automatic; AWS needs `./sync-aws-creds.sh`. Repo SSH
  keys / git auth are up to you (e.g. `gh auth login` on the box, or SSH agent
  forwarding via `./ssh.sh -- -A`).
