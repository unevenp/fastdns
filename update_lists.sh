#!/usr/bin/env bash
set -euo pipefail

RULES_DIR="rules"
mkdir -p "$RULES_DIR"

ADGUARD_URL="https://adguardteam.github.io/AdGuardSDNSFilter/Filters/filter.txt"
HOSTSVN_URL="https://raw.githubusercontent.com/bigdargon/hostsVN/master/hosts"
GAMBLING_URL="https://raw.githubusercontent.com/cflover/dns-blocklists/refs/heads/main/gambling.txt"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

echo "Fetching AdGuard DNS Filter…"
curl -sSfL --max-time 60 "$ADGUARD_URL" -o "$TMP/adguard.txt"

echo "Fetching hostsVN…"
curl -sSfL --max-time 60 "$HOSTSVN_URL" -o "$TMP/hostsvn.txt"

echo "Fetching gambling blocklist…"
curl -sSfL --max-time 60 "$GAMBLING_URL" -o "$TMP/gambling.txt"

python3 - "$TMP" "$RULES_DIR" <<'PYEOF'
import re, sys, json

tmp, rules_dir = sys.argv[1], sys.argv[2]
out = set()
counts = {}

# ---- AdGuard ----
adguard = set()
with open(f"{tmp}/adguard.txt", encoding="utf-8", errors="ignore") as f:
    for line in f:
        line = line.strip()
        if not line or line.startswith("!") or line.startswith("#"):
            continue
        if line.startswith("@@") or (line.startswith("/") and line.endswith("/")):
            continue
        m = re.match(r"^\|\|([a-zA-Z0-9\-\.]+)\^", line)
        if m:
            d = m.group(1).lower().strip(".")
            if d:
                adguard.add(d)
out |= adguard
counts["AdGuard DNS Filter"] = {
    "url": "https://adguardteam.github.io/AdGuardSDNSFilter/Filters/filter.txt",
    "count": len(adguard)
}

# ---- hostsVN ----
hostsvn = set()
with open(f"{tmp}/hostsvn.txt", encoding="utf-8", errors="ignore") as f:
    for line in f:
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split()
        if len(parts) >= 2 and parts[0] in ("0.0.0.0", "127.0.0.1"):
            d = parts[1].lower().strip(".")
            if d and d != "localhost":
                hostsvn.add(d)
out |= hostsvn
counts["hostsVN"] = {
    "url": "https://raw.githubusercontent.com/bigdargon/hostsVN/master/hosts",
    "count": len(hostsvn)
}

# ---- Gambling ----
gambling = set()
with open(f"{tmp}/gambling.txt", encoding="utf-8", errors="ignore") as f:
    for line in f:
        d = line.strip().lower()
        if d and not d.startswith("#"):
            gambling.add(d)
out |= gambling
counts["Gambling Blocklist"] = {
    "url": "https://raw.githubusercontent.com/cflover/dns-blocklists/refs/heads/main/gambling.txt",
    "count": len(gambling)
}

# ---- Write blocklist ----
with open(f"{rules_dir}/blocklist.txt", "w") as f:
    f.write("# FastDNS combined blocklist\n")
    f.write("# Sources: AdGuard DNS Filter + hostsVN + Gambling\n")
    f.write(f"# Entries: {len(out)}\n")
    for d in sorted(out):
        f.write(d + "\n")

# ---- Write meta.json ----
with open(f"{rules_dir}/meta.json", "w") as f:
    json.dump({"total": len(out), "sources": counts}, f)

print(f"Done — {len(out)} unique domains written")
PYEOF

echo "Saved → $RULES_DIR/blocklist.txt + meta.json"
