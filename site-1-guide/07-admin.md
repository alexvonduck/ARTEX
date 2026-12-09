# Step 5: First login & admin key

1. From a VPN-connected browser open the install URL:
   `http://0.0.0.0:3000/install/#<token>` (token from the container log, see Step 3).
   Create the first admin account there.
2. Log in at `http://0.0.0.0:3000` (hard-refresh with `Ctrl+Shift+R` if the UI says
   "unable to connect" — that was the missing sandbox port 3001).
3. Go to **Settings → Account**, copy your **public signature key**.
4. Put it in the admin list (stays only on the server, never in git):

```bash
#<proxmox-host>
pct exec 910 -- nano /opt/cryptpad/config/config.js
# set: adminKeys: [ "http://0.0.0.0:3000/user/#/1/<you>/<YOUR-KEY>" ],
pct exec 910 -- systemctl restart cryptpad
```

5. Admin panel: `http://0.0.0.0:3000/admin`.

Registration is closed by the install flow; to let VPN users self-register set
`disableRegistration: false` in the same config, restart, then set it back to `true`.
