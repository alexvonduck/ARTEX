# Step 4: Configure the VPN client (LMDE)

The tunnel is NetworkManager-managed. The client config file is:

```
/etc/NetworkManager/system-connections/<wg-iface>.nmconnection
```

Its `[wireguard-peer.*]` section must contain:

```ini
allowed-ips=0.0.0.0/24,0.0.0.0
```

Then apply and verify:

```bash
#<laptop>
sudo nmcli connection reload
sudo nmcli connection down <wg-iface> && sudo nmcli connection up <wg-iface>
sudo ip route replace 0.0.0.0 dev <wg-iface>
sudo ip route replace 0.0.0.0/24 dev <wg-iface>
sudo ip route flush cache
ip route get 0.0.0.0        # must say: dev <wg-iface> src 0.0.0.0
ip route get 0.0.0.0        # must say: dev <wg-iface>
sudo wg show <wg-iface> allowed-ips   # must list 0.0.0.0/24 0.0.0.0
ping -c 3 0.0.0.0
ping -c 3 0.0.0.0
curl -s -o /dev/null -w "%{http_code}\n" http://0.0.0.0:3000   # 200
```

If NM wipes the runtime allowed-ips after a reconnect, re-apply at runtime:

```bash
#<laptop>
sudo wg set <wg-iface> peer <server-wg-pubkey> allowed-ips 0.0.0.0/24,0.0.0.0
```

Gotchas hit during setup: `/etc/wireguard/` does not exist (NM-managed); multi-line pastes
over SSH get mangled (paste one line at a time); `ip route get` shows stale `cache` entries
(`sudo ip route flush cache`).

## Reconnect-proofing (learned the hard way)

NM reconnects wipe runtime `wg set` changes (allowed-ips shows `(none)` → "Required key not
available"). Make it permanent with a dispatcher script that re-applies allowed-ips on "up":

```bash
#<laptop>
sudo wg set <wg-iface> peer <server-wg-pubkey> allowed-ips 0.0.0.0/24,0.0.0.0,0.0.0.0
printf '#!/bin/bash\n[ "$2" = up ] && [ "$1" = "<wg-iface>" ] && wg set <wg-iface> peer <server-wg-pubkey> allowed-ips 0.0.0.0/24,0.0.0.0,0.0.0.0\n' > /tmp/99-wg.sh
sudo install -m 755 /tmp/99-wg.sh /etc/NetworkManager/dispatcher.d/99-wg.sh
```

To also reach the Verizon router console (`https://0.0.0.0`) over VPN, the host must NAT
VPN traffic toward the LAN (else replies from 0.0.0.0 never return):

```bash
#<proxmox-host>
iptables -t nat -A POSTROUTING -s 0.0.0.0 -o vmbr0 -j MASQUERADE
# persist in /etc/wireguard/wg0.conf PostUp; the stock "-o eth0" never matches (NIC is eno1/vmbr0)
```
