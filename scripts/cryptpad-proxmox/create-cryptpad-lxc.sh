#!/usr/bin/env bash
# Run ON THE PROXMOX HOST as root.
# Creates an unprivileged LXC container and bootstraps CryptPad inside it.
set -euo pipefail

CTID="${CTID:-910}"                          # container ID
CT_HOSTNAME="${CT_HOSTNAME:-cryptpad}"       # container hostname (not HOSTNAME: bash sets that itself)
STORAGE="${STORAGE:-local-lvm}"              # container rootfs storage
ROOTFS_GB="${ROOTFS_GB:-12}"
CORES="${CORES:-2}"
MEMORY_MB="${MEMORY_MB:-4096}"
SWAP_MB="${SWAP_MB:-1024}"
BRIDGE="${BRIDGE:-vmbr0}"
NET_IP="${NET_IP:-dhcp}"                     # e.g. "0.0.0.0/24,gw=0.0.0.0" — gw MUST be the Proxmox host's vmbr0 IP, NOT the LAN router, so VPN-subnet traffic routes via the host's wg0
SSH_PUBKEY_FILE="${SSH_PUBKEY_FILE:-$HOME/.ssh/id_ed25519.pub}"
if [ ! -f "$SSH_PUBKEY_FILE" ]; then
  echo "==> No SSH public key at $SSH_PUBKEY_FILE — generating a new ed25519 keypair for root"
  mkdir -p "$(dirname "$SSH_PUBKEY_FILE")"
  ssh-keygen -t ed25519 -N "" -f "${SSH_PUBKEY_FILE%.pub}" -C "root@proxmox-$(hostname)"
fi
DATA_HOST_PATH="${DATA_HOST_PATH:-/var/lib/cryptpad-data}"   # persistent data (back this up)
CRYPTPAD_TAG="${CRYPTPAD_TAG:-2026.2.0}"     # pin a release tag from github.com/cryptpad/cryptpad/releases
# No public domain needed: use the VPN-reachable address users will type in the browser.
# Examples: http://0.0.0.0:3000  |  http://0.0.0.0:3000  |  https://cryptpad.tailnet.ts.net
PUBLIC_ORIGIN="${PUBLIC_ORIGIN:?set PUBLIC_ORIGIN, e.g. http://0.0.0.0:3000}"
# Optional: restrict the container's port 3000 to this CIDR on the Proxmox host (e.g. WireGuard subnet).
# Example: VPN_CIDR="0.0.0.0"
VPN_CIDR="${VPN_CIDR:-}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "==> Updating template list and picking newest Debian 12 template"
pveam update
TEMPLATE="${TEMPLATE:-$(pveam available --section system | awk '/debian-12-standard/ {print $2}' | sort -V | tail -1)}"
echo "    Using template: $TEMPLATE"
pveam download local "$TEMPLATE"

echo "==> Creating container $CTID ($CT_HOSTNAME)"
pct create "$CTID" "local:vztmpl/$TEMPLATE" \
  --hostname "$CT_HOSTNAME" \
  --storage "$STORAGE" \
  --rootfs "$ROOTFS_GB" \
  --cores "$CORES" \
  --memory "$MEMORY_MB" \
  --swap "$SWAP_MB" \
  --net0 "name=eth0,bridge=${BRIDGE},ip=${NET_IP}" \
  --ssh-public-keys "$SSH_PUBKEY_FILE" \
  --unprivileged 1 \
  --onboot 1

echo "==> Adding persistent data mount $DATA_HOST_PATH -> /data"
mkdir -p "$DATA_HOST_PATH"
pct set "$CTID" --mp0 "${DATA_HOST_PATH},mp=/data"
# Unprivileged CT: host root maps to nobody inside, so hand the dir to the container's mapped root.
# Proxmox allocates subuid ranges in creation order: the first range in /etc/subuid is the base.
MAPPED_UID="$(awk -F: '/^root:/{print $2; exit}' /etc/subuid)"
echo "    Mapping container root to host UID $MAPPED_UID for $DATA_HOST_PATH"
chown -R "$MAPPED_UID:$MAPPED_UID" "$DATA_HOST_PATH"

echo "==> Starting container and bootstrapping CryptPad"
pct start "$CTID"
for i in $(seq 1 30); do
  pct exec "$CTID" -- true 2>/dev/null && break
  sleep 2
done

pct push "$CTID" "$SCRIPT_DIR/setup-cryptpad.sh" /root/setup-cryptpad.sh
pct exec "$CTID" -- env CRYPTPAD_TAG="$CRYPTPAD_TAG" PUBLIC_ORIGIN="$PUBLIC_ORIGIN" bash /root/setup-cryptpad.sh

if [ -n "$VPN_CIDR" ]; then
  CT_IP="$(pct exec "$CTID" -- hostname -I | awk '{print $1}')"
  echo "==> Restricting port 3000 on $CT_IP to VPN subnet $VPN_CIDR"
  iptables -C FORWARD -p tcp -d "$CT_IP" --dport 3000 ! -s "$VPN_CIDR" -j DROP 2>/dev/null \
    || iptables -A FORWARD -p tcp -d "$CT_IP" --dport 3000 ! -s "$VPN_CIDR" -j DROP
fi

echo "==> Done. Container $CTID is running."
pct exec "$CTID" -- systemctl status cryptpad --no-pager || true
