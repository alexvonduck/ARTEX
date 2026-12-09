# Step 6: Lock down with firewall rules

Port 3000/3001/3003 on the container should be reachable only from the VPN subnet:

```bash
#<proxmox-host>
iptables -A FORWARD -p tcp -d 0.0.0.0 --dport 3000 ! -s 0.0.0.0 -j DROP
iptables -A FORWARD -p tcp -d 0.0.0.0 --dport 3001 ! -s 0.0.0.0 -j DROP
iptables -A FORWARD -p tcp -d 0.0.0.0 --dport 3003 ! -s 0.0.0.0 -j DROP
iptables -L FORWARD -n | grep 0.0.0.0     # verify
```

To persist across reboots, install `iptables-persistent` (`apt install iptables-persistent`)
or add the rules to a `PostUp` in `/etc/wireguard/wg0.conf`.

Note: the existing `PostUp` in `wg0.conf` has `iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE`
but the host NIC is `eno1`, so that rule never matches — fix to `-o eno1` only if you want NAT to the LAN.
