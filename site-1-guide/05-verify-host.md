# Step 3: Verify CryptPad from the host

```bash
#<proxmox-host>
pct exec 910 -- systemctl is-active cryptpad                 # active
pct exec 910 -- ss -tlnp | grep -E '3000|3001|3003'          # all three listening
curl -s -o /dev/null -w "%{http_code}\n" http://0.0.0.0:3000   # 200
curl -s -o /dev/null -w "%{http_code}\n" http://0.0.0.0:3001   # 200 (sandbox port)
```

Notes:

- Ports 3000 (main), 3001 (sandbox), 3003 (websocket) must ALL be reachable by VPN clients.
- `httpSafeOrigin` in `config/config.js` must stay **commented out** — if it is set to
  `http://0.0.0.0:3001`, CryptPad does not open port 3001 locally and the UI shows
  "unable to connect". Fix: `pct exec 910 -- sed -i -E "s|^(.*httpSafeOrigin:.*)|// \\1|" /opt/cryptpad/config/config.js`
  then `pct exec 910 -- systemctl restart cryptpad`.
- First-run setup URL: `pct exec 910 -- journalctl -u cryptpad -n 5 --no-pager | grep install`
