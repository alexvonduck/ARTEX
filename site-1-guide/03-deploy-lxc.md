# Step 1: Deploy the LXC container

All commands on the Proxmox host:

```bash
#<proxmox-host>
cd /root/artex/scripts/cryptpad-proxmox

PUBLIC_ORIGIN="http://0.0.0.0:3000" \
NET_IP="0.0.0.0/24,gw=0.0.0.0" \
VPN_CIDR="0.0.0.0" \
./create-cryptpad-lxc.sh
```

What it does:

1. Downloads the newest Debian 12 template (`pveam`).
2. Creates unprivileged CT **910** (`cryptpad`), 2 cores / 4 GB RAM, rootfs 12 GB on `local-lvm`.
3. Bind-mounts `/var/lib/cryptpad-data` → `/data` inside the CT and chowns it to the
   container's mapped root UID (first range in `/etc/subuid`, here `100000`) — required in
   unprivileged containers or `/data` is unusable.
4. Starts the CT, pushes `setup-cryptpad.sh` in, runs it: Node.js 22 (NodeSource), clones
   CryptPad tag `2026.2.0`, `npm ci`, writes `config/config.js` with your origin, symlinks
   data dirs to `/data`, installs a hardened systemd unit `cryptpad.service`.
5. Adds an iptables rule restricting port 3000 on 0.0.0.0 to the VPN subnet (if `VPN_CIDR` set).

If the run aborts midway, the bootstrap is idempotent — re-push and re-run it:

```bash
#<proxmox-host>
pct push 910 scripts/cryptpad-proxmox/setup-cryptpad.sh /root/setup-cryptpad.sh
pct exec 910 -- env PUBLIC_ORIGIN="http://0.0.0.0:3000" bash /root/setup-cryptpad.sh 2>&1 | tail -20
pct exec 910 -- systemctl is-active cryptpad    # expect: active
```
