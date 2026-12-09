# Backups & upgrades

## Backups

Everything needed to restore the instance:

- `/var/lib/cryptpad-data` on the Proxmox host (the bind-mounted `/data`: datastore, blob, block, data, customize)
- `/opt/cryptpad/config/config.js` inside CT 910 (contains your `adminKeys` — keep it private)

```bash
#<proxmox-host>
tar -czf /root/cryptpad-backup-$(date +%F).tar.gz -C /var/lib cryptpad-data
pct exec 910 -- tar -czf /tmp/config.js.tgz -C /opt/cryptpad/config config.js
pct pull 910 /tmp/config.js.tgz /root/cryptpad-config-$(date +%F).tgz
```

## Upgrades

Read the CryptPad release notes between tags first.

```bash
#<proxmox-host>
pct exec 910 -- bash -c 'cd /opt/cryptpad && git fetch --depth 1 origin tag <NEW-TAG> && git checkout <NEW-TAG> && npm ci && npm run install:components'
pct exec 910 -- systemctl restart cryptpad
pct exec 910 -- systemctl is-active cryptpad
```

## Rebuild from scratch

```bash
#<proxmox-host>
pct stop 910 && pct destroy 910
PUBLIC_ORIGIN="http://0.0.0.0:3000" NET_IP="0.0.0.0/24,gw=0.0.0.0" VPN_CIDR="0.0.0.0" \
  /root/artex/scripts/cryptpad-proxmox/create-cryptpad-lxc.sh
# then restore /var/lib/cryptpad-data from backup and config.js into the new CT
```
