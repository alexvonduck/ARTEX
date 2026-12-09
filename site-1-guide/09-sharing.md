# Step 7: Share with other people

The instance is VPN-only, so everyone needs a VPN peer first.

## Add a person to the VPN

On their machine:

```bash
#new-user-machine
wg genkey | tee /tmp/priv | wg pubkey > /tmp/pub
cat /tmp/pub     # send you this public key
```

On the Proxmox host, assign the next free VPN IP (e.g. 0.0.0.0):

```bash
#<proxmox-host>
wg set wg0 peer <THEIR-PUBKEY> allowed-ips 0.0.0.0/32
# persist:
nano /etc/wireguard/wg0.conf   # [Peer] PublicKey=<THEIR-PUBKEY>  AllowedIPs=0.0.0.0/32
```

Give them this client config (fill in their private key from `/tmp/priv`):

```ini
[Interface]
PrivateKey = <their-private-key>
Address = 0.0.0.0/32
DNS = 0.0.0.0

[Peer]
PublicKey = <server-wg-pubkey>
Endpoint = 0.0.0.0:51820
PersistentKeepalive = 25
AllowedIPs = 0.0.0.0, 0.0.0.0/24
```

They connect and browse to `http://0.0.0.0:3000`. The firewall rules already allow the
whole `0.0.0.0`, so no extra rules are needed.

## Accounts vs share links

- Registration is closed → new VPN users can't self-register. Either temporarily set
  `disableRegistration: false` (Step 5), or share **pad links** — anyone with a pad's share
  link can open/edit it without an account, as long as they are on the VPN.
