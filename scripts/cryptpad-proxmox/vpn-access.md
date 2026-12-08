# VPN-only access options (no public domain)

Pick one. In all cases `PUBLIC_ORIGIN` in `create-cryptpad-lxc.sh` must match
**exactly** what users type in the browser, including scheme and port.

## Option A — direct IP over the VPN (simplest)

Users connect to the VPN, then browse to `http://<container-ip>:3000`.

```bash
PUBLIC_ORIGIN="http://0.0.0.0:3000" NET_IP="0.0.0.0/24,gw=0.0.0.0" \
VPN_CIDR="0.0.0.0" ./create-cryptpad-lxc.sh
```

- No reverse proxy, no certificates. Traffic is inside your VPN, so plain HTTP
  is acceptable for most homelab setups.
- The sandbox origin defaults to `http://0.0.0.0:3001` (same host, port
  3001) — make sure VPN clients can also reach port 3001, or some editors
  (rich-text, OnlyOffice) won't render. Add a matching `! -s $VPN_CIDR -d $CT_IP --dport 3001` DROP
  rule if you use `VPN_CIDR`, or just don't set `VPN_CIDR`.
- `VPN_CIDR` adds a host iptables rule so port 3000 on the container is only
  reachable from the VPN subnet, not from the LAN/other bridges.

## Option B — Tailscale serve (automatic HTTPS, no domain to buy)

Install Tailscale inside the container and let it provide TLS + access control:

```bash
pct exec <CTID> -- bash -c 'curl -fsSL https://tailscale.com/install.sh | sh && tailscale up'
# then expose CryptPad with automatic HTTPS on your tailnet:
pct exec <CTID> -- tailscale serve --bg 3000
```

Users browse to `https://<machine-name>.<your-tailnet>.ts.net` (visible via
`tailscale status`). Only tailnet members can reach it. Set:

```bash
PUBLIC_ORIGIN="https://<machine-name>.<your-tailnet>.ts.net" ./create-cryptpad-lxc.sh
```

Note: with Tailscale the browser never talks to port 3000 directly, so the
`VPN_CIDR` iptables rule is unnecessary — tailnet ACLs do the restricting.
Sandbox origin defaults to the same ts.net host on port 3001; if that breaks,
run `tailscale serve --bg 3001` as well and set `SANDBOX_ORIGIN` accordingly,
or use `--https=3001`-style separate serve rules per Tailscale docs.

## Option C — self-signed cert + local reverse proxy

If your VPN gives every client an internal DNS name (e.g. `cryptpad.vpn.lan`):

1. Create a self-signed cert for that name (or from your internal CA / step-ca):
   ```bash
   openssl req -x509 -newkey rsa:4096 -nodes -days 825 \
     -keyout /etc/ssl/private/cryptpad.key -out /etc/ssl/certs/cryptpad.crt \
     -subj "/CN=cryptpad.vpn.lan" -addext "subjectAltName=DNS:cryptpad.vpn.lan"
   ```
2. Use `cryptpad.nginx.conf` as a template, replacing the Let's Encrypt paths
   with the cert above and `proxy_pass` with the container IP.
3. Set `PUBLIC_ORIGIN="https://cryptpad.vpn.lan"`.

Users must trust the cert (import your CA root, or accept the browser warning
once per device).

## Firewall summary

- Option A: set `VPN_CIDR` in the host script (iptables on the Proxmox host),
  or use the Proxmox container firewall: `pct set <CTID> --features firewall=1`
  and a `/etc/pve/firewall/<CTID>.fw` with `IN ACCEPT -p tcp --dport 3000 -s <vpn-subnet>`.
- Option B: Tailscale ACLs; nothing to open on the host.
- Option C: reverse proxy listens on 443; restrict it to the VPN subnet the
  same way.
