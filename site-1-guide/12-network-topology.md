# Network topology

## As deployed today

```
                        INTERNET
                            │
              ┌─────────────┴─────────────┐
              │  Verizon router           │
              │  public IP 0.0.0.0  │
              └─────────────┬─────────────┘
                            │ NAT
              ┌─────────────┴─────────────┐
              │  Netgear 0.0.0.0         │
              │  LAN 0.0.0.0/24          │
              └──────┬────────────────────┘
                     │ vmbr0
        ┌────────────┴─────────────────────────────┐
        │  Proxmox host "<proxmox-host>"               │
        │   vmbr0 = 0.0.0.0   wg0 = 0.0.0.0   │
        │   ┌──────────────────────────────┐       │
        │   │ CT 910 cryptpad 0.0.0.0    │       │
        │   │  :3000 main  :3001 sandbox   │       │
        │   │  :3003 websocket             │       │
        │   │  /data ← /var/lib/cryptpad-data      │
        │   └──────────────────────────────┘       │
        └──────────────────┬───────────────────────┘
                    wg0   │  WireGuard :51820
        ┌───────────────┴──────────────┐
        │  <laptop> (LMDE)              │
        │  wg 0.0.0.0  → 0.0.0.0 + 0.0.0.0/24 │
        │  browser: http://0.0.0.0:3000           │
        └────────────────────────────────┘
```

## Planned end state

- Domain on Namecheap, DNS on Cloudflare, A record → 0.0.0.0, DDNS for changing IP
- nginx + certbot on the Proxmox host (reverse proxy, :443) → `cryptpad.yourdomain.tld` → CT 910
- AdGuard Home on the Proxmox host as internal DNS (internal zones local, upstream → Cloudflare 0.0.0.0/0.0.0.0), handed to VPN clients via `DNS = 0.0.0.0`
- CT 911 = MCP server (0.0.0.0), VPN-only
- Site 2 Proxmox host with the same pattern (own wg, CT 920, 0.0.0.0)

```
                          INTERNET
                              │
        ┌─────────────────────┴──────────────────────┐
        │ Verizon router  0.0.0.0 (DDNS)       │◄──── Cloudflare DNS (domain, A record)
        │   │ 443/80 forwarded (optional public web) │
        │   └──────────────┬─────────────────────────┘
        │            Netgear 0.0.0.0 (LAN 0.0.0.0/24)
        │                    │ vmbr0
        │   ┌────────────────┴───────────────────────────────┐
        │   │ Proxmox host "<proxmox-host>"  0.0.0.0          │
        │   │  wg0 = 0.0.0.0:51820                         │
        │   │  ┌─────────────┐  ┌────────────────────────┐  │
        │   │  │ nginx+certbot│  │ AdGuard Home (DNS)     │  │
        │   │  │ :443 ────────┼─►│  internal zones        │  │
        │   │  │ cryptpad.dom─┼─►│  upstream → 0.0.0.0/3  │  │
        │   │  └──────┬──────┘  │  (via wg DNS=0.0.0.0)│  │
        │   │         │         └────────────────────────┘  │
        │   │  ┌──────┴─────────┴───────────┐               │
        │   │  │ CT 910 cryptpad 0.0.0.0  │               │
        │   │  │  3000/3001/3003            │               │
        │   │  │ CT 911 mcp      0.0.0.0  │               │
        │   │  └────────────────────────────┘               │
        │   └──────────────────┬─────────────────────────────┘
        │                 wg0  │ VPN 0.0.0.0
        │   ┌──────────────────┼───────────────┐
        │   │ <laptop> 0.0.0.0│  site2 clients │
        │   └──────────────────┘
        │
        │   Site 2 Proxmox host: same pattern (own wg, CT 920 cryptpad 0.0.0.0)
        └──────────────────────────────────────────────

Public path:   https://cryptpad.yourdomain → nginx :443 → 0.0.0.0:3000 (optional)
Private path:  WireGuard → http://0.0.0.0:3000 (always available)
```

## Mermaid version

```mermaid
flowchart LR
  inet((Internet))
  vzw[Verizon router<br/>0.0.0.0]
  cf[Cloudflare DNS<br/>yourdomain.tld + DDNS]
  net[Netgear 0.0.0.0<br/>LAN 0.0.0.0/24]
  pve[Proxmox <proxmox-host><br/>vmbr0 0.0.0.0<br/>wg0 0.0.0.0:51820]
  ngx[nginx + certbot :443<br/>cryptpad.yourdomain.tld]
  adg[AdGuard Home DNS<br/>local zones + 0.0.0.0/0.0.0.0]
  ct910[CT 910 cryptpad 0.0.0.0<br/>3000/3001/3003]
  ct911[CT 911 MCP 0.0.0.0]
  wg((WireGuard VPN 0.0.0.0))
  duck[<laptop> 0.0.0.0<br/>DNS=0.0.0.0]
  site2[Site 2 Proxmox<br/>CT 920 0.0.0.0]

  inet --> vzw
  cf -.-> vzw
  vzw --> net --> pve
  pve --> ngx --> ct910
  pve --> adg
  pve --> ct910
  pve --> ct911
  pve --- wg --- duck
  wg --- site2
  duck -->|http://0.0.0.0:3000| ct910
```
