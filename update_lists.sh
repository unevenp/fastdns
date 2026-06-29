#!/usr/bin/env bash
# update_lists.sh — fetch and merge all blocklists into rules/blocklist.txt

set -euo pipefail

RULES_DIR="rules"
mkdir -p "$RULES_DIR"

ADGUARD_URL="https://adguardteam.github.io/AdGuardSDNSFilter/Filters/filter.txt"
HOSTSVN_URL="https://raw.githubusercontent.com/bigdargon/hostsVN/master/hosts"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

echo "Fetching AdGuard DNS Filter…"
curl -sSfL --max-time 60 "$ADGUARD_URL" -o "$TMP/adguard.txt"

echo "Fetching hostsVN…"
curl -sSfL --max-time 60 "$HOSTSVN_URL" -o "$TMP/hostsvn.txt"

# ---------------------------------------------------------------------------
# Parse both lists into a unified plain-domain file.
#
# AdGuard format lines look like:
#   ||example.com^          → domain: example.com
#   @@||example.com^        → allowlist entry (skip)
#   /regex/                 → skip
#   # comment               → skip
#
# hostsVN / hosts format:
#   0.0.0.0 example.com
#   127.0.0.1 example.com
# ---------------------------------------------------------------------------

python3 - <<'PYEOF'
import re, sys

out = set()

# ---- AdGuard ----
with open("/tmp/adguard.tmp" if False else "$TMP/adguard.txt".replace("$TMP", sys.argv[1]), encoding="utf-8", errors="ignore") as f:
    for line in f:
        line = line.strip()
        if not line or line.startswith("!") or line.startswith("#"):
            continue
        if line.startswith("@@"):      # allowlist — skip
            continue
        if line.startswith("/") and line.endswith("/"):
            continue                   # regex rule
        # ||domain.tld^  or  ||domain.tld^$option
        m = re.match(r"^\|\|([a-zA-Z0-9\-\.]+)\^", line)
        if m:
            d = m.group(1).lower().strip(".")
            if d:
                out.add(d)

# ---- hostsVN ----
with open("$TMP/hostsvn.txt".replace("$TMP", sys.argv[1]), encoding="utf-8", errors="ignore") as f:
    for line in f:
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split()
        if len(parts) >= 2 and parts[0] in ("0.0.0.0", "127.0.0.1"):
            d = parts[1].lower().strip(".")
            if d and d != "localhost":
                out.add(d)

with open("$TMP/blocklist.txt".replace("$TMP", sys.argv[1]), "w") as f:
    f.write("# FastDNS combined blocklist\n")
    f.write(f"# Sources: AdGuard DNS Filter, hostsVN\n")
    f.write(f"# Entries: {len(out)}\n")
    for d in sorted(out):
        f.write(d + "\n")

print(f"Done — {len(out)} unique domains")
PYEOF
# re-run python properly (heredoc above embeds $TMP literally)
python3 - "$TMP" <<'PYEOF'
import re, sys

tmp = sys.argv[1]
out = set()

with open(f"{tmp}/adguard.txt", encoding="utf-8", errors="ignore") as f:
    for line in f:
        line = line.strip()
        if not line or line.startswith("!") or line.startswith("#"):
            continue
        if line.startswith("@@"):
            continue
        if line.startswith("/") and line.endswith("/"):
            continue
        m = re.match(r"^\|\|([a-zA-Z0-9\-\.]+)\^", line)
        if m:
            d = m.group(1).lower().strip(".")
            if d:
                out.add(d)

with open(f"{tmp}/hostsvn.txt", encoding="utf-8", errors="ignore") as f:
    for line in f:
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split()
        if len(parts) >= 2 and parts[0] in ("0.0.0.0", "127.0.0.1"):
            d = parts[1].lower().strip(".")
            if d and d != "localhost":
                out.add(d)

with open(f"{tmp}/blocklist.txt", "w") as f:
    f.write("# FastDNS combined blocklist\n")
    f.write("# Sources: AdGuard DNS Filter + hostsVN\n")
    f.write(f"# Entries: {len(out)}\n")
    for d in sorted(out):
        f.write(d + "\n")

print(f"Done — {len(out)} unique domains written")
PYEOF

cp "$TMP/blocklist.txt" "$RULES_DIR/blocklist.txt"
echo "Saved → $RULES_DIR/blocklist.txt"
