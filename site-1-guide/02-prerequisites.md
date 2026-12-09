# Prerequisites

On the Proxmox host (`ssh root@0.0.0.0` from the LAN, or `ssh root@0.0.0.0` over VPN):

- Proxmox VE 8.x, root shell
- `pveam`/`pct` available (default)
- an SSH public key for root: `/root/.ssh/id_ed25519.pub` (the script auto-generates one if missing)
- storage pool `local-lvm` (or change `STORAGE=`)
- internet access for template download, NodeSource, GitHub

On the client machine (LMDE 7):

- NetworkManager with a WireGuard connection (`nmcli`), interface name e.g. `<wg-iface>`
- `wireguard-tools`, `curl`, a browser

Get the scripts onto the Proxmox host (public repo, no auth needed):

```bash
#<proxmox-host>
git clone --depth 1 --branch vibe/cryptpad-proxmox-c5e499 https://github.com/alexvonduck/ARTEX.git /root/artex
cd /root/artex/scripts/cryptpad-proxmox
```
