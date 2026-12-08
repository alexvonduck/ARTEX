# CryptPad on Proxmox — automated LXC deployment (VPN-only, no public domain)

Three pieces:

1. `create-cryptpad-lxc.sh` — run **on the Proxmox host** as root. Downloads the
   newest Debian 12 template, creates an unprivileged LXC, bind-mounts a host
   directory as `/data` for persistent storage, then pushes and runs the
   bootstrap script inside the container. Optionally locks port 3000 to your
   VPN subnet via `VPN_CIDR`.
2. `setup-cryptpad.sh` — runs **inside the container** (do not run manually on
   the host). Installs Node.js LTS, clones a pinned CryptPad release tag,
   installs dependencies, writes `config/config.js`, symlinks data dirs to
   `/data`, and installs a hardened systemd service.
3. `vpn-access.md` — how VPN clients reach the instance (direct IP, Tailscale
   serve, or self-signed reverse proxy). `cryptpad.nginx.conf` is only needed
   for the self-signed/public-domain variants.

## Usage

On the Proxmox host:

```bash
PUBLIC_ORIGIN="http://0.0.0.0:3000" \
NET_IP="0.0.0.0/24,gw=0.0.0.0" \
VPN_CIDR="0.0.0.0" \
SSH_PUBKEY_FILE="$HOME/.ssh/id_ed25519.pub" \
./create-cryptpad-lxc.sh
```

Note: the container `gw=` must be the **Proxmox host's vmbr0 IP** (e.g. `0.0.0.0`),
not the LAN router — otherwise the container sends VPN-subnet traffic to the router,
which has no route to the VPN, and VPN clients can't reach it.

`PUBLIC_ORIGIN` must be **exactly** the URL users type in their browser
(scheme + host + port all matter) — see `vpn-access.md` for the options.

All knobs are env vars at the top of the host script: `CTID`, `STORAGE`,
`MEMORY_MB`, `CRYPTPAD_TAG`, `DATA_HOST_PATH`, etc. Pin `CRYPTPAD_TAG` to a
release from https://github.com/cryptpad/cryptpad/releases and read the
upgrade notes between your old and new tag before upgrading.

## Afterwards

- Share the `PUBLIC_ORIGIN` URL with VPN users.
- Edit `pct exec <CTID> -- nano /opt/cryptpad/config/config.js` to set
  `adminKeys` (your user's public signature key from Settings) to reach `/admin`.
- Back up `/var/lib/cryptpad-data` (the bind-mounted `/data`) and
  `/opt/cryptpad/config/config.js`. Restoring both into a fresh container
  restores the instance.
- Upgrade: inside the container, `git fetch --depth 1 origin tag <new-tag>`,
  checkout, `npm ci`, `npm run install:components`, then
  `systemctl restart cryptpad`.
