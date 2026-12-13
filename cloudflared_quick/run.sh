#!/bin/bash
set -euo pipefail

HA_URL=$(jq -r '.ha_url // "http://homeassistant:8123"' /data/options.json)
ENSURE=$(jq -r '.ensure_trusted_proxies // true' /data/options.json)
HTTP_STORE="/config/.storage/http"
PROXY_CIDR="172.30.32.0/23"

if [ "$ENSURE" = "true" ] && [ -f "$HTTP_STORE" ]; then
  python3 - <<'PY'
import json, shutil, time
from pathlib import Path
path = Path('/config/.storage/http')
backup = Path('/config/.storage/http.bak-cf-quick-tunnel')
proxy = '172.30.32.0/23'
raw = json.loads(path.read_text())
data = raw.setdefault('data', raw)
stable = data.setdefault('stable', {})
changed = False
if not stable.get('use_x_forwarded_for', False):
    stable['use_x_forwarded_for'] = True
    changed = True
proxies = list(stable.get('trusted_proxies') or [])
if proxy not in proxies:
    proxies.append(proxy)
    stable['trusted_proxies'] = proxies
    changed = True
if changed:
    if not backup.exists():
        shutil.copy2(path, backup)
    path.write_text(json.dumps(raw, indent=2) + chr(10))
    print('[cloudflared_quick] Updated .storage/http trusted_proxies/use_x_forwarded_for; Home Assistant core restart required to apply.')
else:
    print('[cloudflared_quick] Reverse-proxy settings already include hassio network.')
PY
elif [ "$ENSURE" = "true" ]; then
  echo "[cloudflared_quick] WARNING: $HTTP_STORE not found; cannot ensure trusted_proxies"
fi

echo "[cloudflared_quick] Starting Cloudflare quick tunnel to ${HA_URL}"
echo "[cloudflared_quick] Public trycloudflare.com URL will appear below; it changes on restart."
exec cloudflared tunnel --no-autoupdate --url "${HA_URL}"
