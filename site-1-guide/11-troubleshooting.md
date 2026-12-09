# Troubleshooting

| Symptom | Cause / fix |
|---|---|
| Paste of a multi-line script into SSH garbles/corrupts the file | Paste heredocs only, or use git clone; verify with `sha256sum` / `bash -n` |
| `pct create` fails: no `id_ed25519.pub` | Script auto-generates it; or `ssh-keygen -t ed25519 -N "" -f /root/.ssh/id_ed25519` (pass the private path, ssh-keygen appends `.pub`) |
| Container named after the host | bash sets `HOSTNAME` itself; script uses `CT_HOSTNAME` |
| `mkdir /data/...: Permission denied` in CT | Unprivileged CT: `chown -R <first-subuid-uid>:` on the host dir (here `100000:100000`), e.g. `chown -R 100000:100000 /var/lib/cryptpad-data` |
| `cryptpad.service` inactive/failed | `pct exec 910 -- journalctl -u cryptpad --no-pager \| tail -30`; common cause: `/data` not writable |
| UI says "unable to connect" after install | Sandbox port 3001 not listening → leave `httpSafeOrigin` commented (Step 3), restart service, `Ctrl+Shift+R` |
| VPN client can't reach 0.0.0.0 | Client needs `AllowedIPs = 0.0.0.0, 0.0.0.0/24` AND routes for both subnets via the wg interface; `ip route get 0.0.0.0` must show the wg dev |
| Container can't reply to VPN clients | Container gateway must be the Proxmox host `0.0.0.0`, not the LAN router `0.0.0.0` (Step 2) |
| `Required key not available` on ping | Live wg peer has no allowed-ips — re-run `wg set ... allowed-ips ...` (NM reconnects can wipe it) |
| Host unreachable over VPN but handshakes fresh | One-way tunnel: check host `iptables -L INPUT/OUTPUT -nvx` for drops on wg0 |
| Proxmox host seems "dead" remotely | It isn't — the VPN return path was broken; reach it via `ssh root@0.0.0.0` or physical console |
| "Required key not available" on ping over VPN | Live wg peer allowed-ips empty after NM reconnect → re-run `wg set ... allowed-ips 0.0.0.0/24,0.0.0.0,0.0.0.0`; dispatcher script (ch. 6) makes it permanent |
| Can't reach Proxmox UI / router console over VPN | Return path: MASQUERADE `-s 0.0.0.0 -o vmbr0` on the host; add `0.0.0.0` to client allowed-ips+routes for the Verizon console (0.0.0.0) |
| `sudo cmd > /root/file` permission denied | Redirect runs as the user, not root — use `sudo install` / `sudo bash -c` |
| NM keeps removing wg routes/allowed-ips | peer-routes unreliable on this NM version → dispatcher.d script re-applies both on "up" (ch. 6) |
