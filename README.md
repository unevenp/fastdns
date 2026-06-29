# FastDNS

A serverless DNS-over-HTTPS (DoH) gateway running on Cloudflare Pages, with ad-blocking powered by AdGuard DNS Filter and hostsVN.

## Features

- **DoH endpoint** at `/dns-query` (GET + POST, RFC 8484)
- **Ad & tracker blocking** via merged blocklist
- **Geo-bypass** — domains returning loopback are re-resolved via Google DNS
- **ECS injection** for CDN geo-optimisation
- **iOS / macOS `.mobileconfig`** download at `/apple`
- **Private TLD blocking** (local, localhost, lan, …)
- **DNS redirect rules** (optional CNAME overrides)
- **Auto-updated blocklists** every 6 h via GitHub Actions

## Upstreams

| Role | URL |
|------|-----|
| Primary | `https://qi0w15q016.cloudflare-gateway.com/dns-query` |
| Fallback | `https://6in6o9osam.cloudflare-gateway.com/dns-query` |
| Google fallback | `https://dns.google/dns-query` |

## Blocklist sources

| Name | URL |
|------|-----|
| AdGuard DNS Filter | `https://adguardteam.github.io/AdGuardSDNSFilter/Filters/filter.txt` |
| hostsVN | `https://raw.githubusercontent.com/bigdargon/hostsVN/master/hosts` |

## Deploy

1. Fork / push this repo to GitHub.
2. Connect to **Cloudflare Pages** → *Create a project* → pick this repo.
3. Build settings: leave blank (no build command, output dir `/`).
4. Deploy — your DoH endpoint will be at `https://<your-domain>/dns-query`.
5. Trigger the **"Update DNS Blocklists"** GitHub Action once to populate `rules/blocklist.txt`.

## Files

```
fastdns/
├── index.html                          # Landing page
├── _routes.json                        # Cloudflare Pages routing
├── update_lists.sh                     # Blocklist fetch script
├── functions/
│   └── [[path]].js                     # Cloudflare Pages worker
└── rules/
    ├── blocklist.txt                   # Auto-generated merged blocklist
    ├── allowlists.txt                  # Domains to whitelist
    ├── private_tlds.txt                # Internal TLDs to block
    └── redirect_rules.txt             # CNAME override rules
```

## License

MIT
