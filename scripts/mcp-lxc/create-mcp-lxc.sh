#!/usr/bin/env bash
# Run ON THE PROXMOX HOST as root.
# Creates an unprivileged LXC (default CT 911) running a minimal MCP SSE server,
# reachable only from the VPN subnet (VPN_CIDR) unless you say otherwise.
set -euo pipefail

CTID="${CTID:-911}"
CT_HOSTNAME="${CT_HOSTNAME:-mcp}"
STORAGE="${STORAGE:-local-lvm}"
ROOTFS_GB="${ROOTFS_GB:-8}"
CORES="${CORES:-1}"
MEMORY_MB="${MEMORY_MB:-1024}"
SWAP_MB="${SWAP_MB:-512}"
BRIDGE="${BRIDGE:-vmbr0}"
# Container IP + gateway. GATEWAY MUST BE THE PROXMOX HOST's vmbr0 IP, not the LAN router.
NET_IP="${NET_IP:-dhcp}"                  # e.g. "0.0.0.0/24,gw=0.0.0.0"
MCP_PORT="${MCP_PORT:-8787}"
SSH_PUBKEY_FILE="${SSH_PUBKEY_FILE:-$HOME/.ssh/id_ed25519.pub}"
VPN_CIDR="${VPN_CIDR:-}"                  # e.g. "0.0.0.0" -> firewall MCP port to VPN only
NODE_MAJOR="${NODE_MAJOR:-22}"

if [ ! -f "$SSH_PUBKEY_FILE" ]; then
  echo "==> No SSH public key at $SSH_PUBKEY_FILE — generating a new ed25519 keypair for root"
  mkdir -p "$(dirname "$SSH_PUBKEY_FILE")"
  ssh-keygen -t ed25519 -N "" -f "${SSH_PUBKEY_FILE%.pub}" -C "root@proxmox-$(hostname)"
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "==> Picking newest Debian 12 template"
pveam update
TEMPLATE="${TEMPLATE:-$(pveam available --section system | awk '/debian-12-standard/ {print $2}' | sort -V | tail -1)}"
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

pct start "$CTID"
for i in $(seq 1 30); do pct exec "$CTID" -- true 2>/dev/null && break; sleep 2; done

pct push "$CTID" "$SCRIPT_DIR/setup-mcp.sh" /root/setup-mcp.sh
pct exec "$CTID" -- env MCP_PORT="$MCP_PORT" NODE_MAJOR="$NODE_MAJOR" bash /root/setup-mcp.sh

if [ -n "$VPN_CIDR" ]; then
  CT_IP="$(pct exec "$CTID" -- hostname -I | awk '{print $1}')"
  echo "==> Restricting port $MCP_PORT on $CT_IP to VPN subnet $VPN_CIDR"
  iptables -C FORWARD -p tcp -d "$CT_IP" --dport "$MCP_PORT" ! -s "$VPN_CIDR" -j DROP 2>/dev/null \
    || iptables -A FORWARD -p tcp -d "$CT_IP" --dport "$MCP_PORT" ! -s "$VPN_CIDR" -j DROP
fi

echo "==> Done. MCP server on CT $CTID, port $MCP_PORT (VPN-only if VPN_CIDR set)."
pct exec "$CTID" -- systemctl status mcp --no-pager || true
