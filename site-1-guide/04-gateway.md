# Step 2: Fix the container gateway (critical)

The container must use the **Proxmox host** as its gateway, not the LAN router,
otherwise its traffic to the VPN subnet `0.0.0.0` leaks to the Netgear and dies.

```bash
#<proxmox-host>
pct set 910 --net0 name=eth0,bridge=vmbr0,gw=0.0.0.0,hwaddr=00:00:00:00:00:00,ip=0.0.0.0/24,type=veth
pct reboot 910
sleep 8
pct exec 910 -- ip route get 0.0.0.0     # must say: via 0.0.0.0 dev eth0
```

(If you recreate the CT with a different MAC, take the `hwaddr` from `pct config 910`.)
