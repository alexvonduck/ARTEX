# Overview & topology

Goal: a self-hosted, end-to-end encrypted CryptPad reachable **only over WireGuard VPN** — no public domain.

## Network topology

```
Internet
   │
   ▼
Verizon router (public IP 0.0.0.0)          ← WAN
   │ NAT
Netgear router  0.0.0.0  (LAN 0.0.0.0/24)
   │
   ├── Proxmox host "<proxmox-host>"
   │     vmbr0 = 0.0.0.0        (LAN side; web UI https://0.0.0.0:8006)
   │     wg0   = 0.0.0.0/24      (VPN server side, port 51820)
   │     └── LXC CT 910 "cryptpad" 0.0.0.0/24, gw=0.0.0.0
   │           CryptPad listens on 0.0.0.0:3000 (main), 0.0.0.0:3001 (sandbox), 0.0.0.0:3003 (websocket)
   │
   └── (other LAN devices)

Remote laptop "<laptop>" (LMDE 7)
   wlp192s0 = 0.0.0.0 (local Wi-Fi)
   wg iface "<wg-iface>" = 0.0.0.0/32  → tunnel to 0.0.0.0:51820
```

## Addresses to remember

| What | Address |
|---|---|
| Proxmox host (LAN / web UI) | `0.0.0.0` (:8006) |
| Proxmox host on VPN (wg0) | `0.0.0.0` |
| CryptPad container | `0.0.0.0` |
| CryptPad URL for VPN users | `http://0.0.0.0:3000` |
| VPN subnet | `0.0.0.0` |
| Your laptop on VPN | `0.0.0.0` |
| Server public endpoint | `0.0.0.0:51820` |
| Container gateway (IMPORTANT) | `0.0.0.0` (the Proxmox host, NOT the Netgear 0.0.0.0) |

## Files

Automation scripts live in the sandbox and in git branch
`vibe/cryptpad-proxmox-c5e499` (PR #1 on github.com/alexvonduck/ARTEX), under
`scripts/cryptpad-proxmox/`:

- `create-cryptpad-lxc.sh` — run on the Proxmox host
- `setup-cryptpad.sh` — runs inside the container
- `cryptpad.nginx.conf` — optional reverse proxy (not needed for VPN-only)
- `vpn-access.md`, `README.md` — notes
