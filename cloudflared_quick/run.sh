#!/bin/bash
set -euo pipefail

HA_URL=$(jq -r '.ha_url // "http://homeassistant:8123"' /data/options.json)
ENSURE=$(jq -r '.ensure_trusted_proxies // true' /data/options.json)

if [ "$ENSURE" = "true" ]; then
  python3 - <<'PY'
import json, shutil
from pathlib import Path
candidates = [Path('/homeassistant/.storage/http'), Path('/config/.storage/http')]
path = next((p for p in candidates if p.exists()), None)
proxy = '172.30.32.0/23'
if path is None:
    print('[cloudflared_quick] WARNING: .storage/http not found under /homeassistant or /config')
else:
    backup = path.with_name('http.bak-cf-quick-tunnel')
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
        print('[cloudflared_quick] Updated', path, 'with trusted_proxies; Home Assistant core restart required to apply.')
    else:
        print('[cloudflared_quick] Reverse-proxy settings already include hassio network at', path)
PY
fi

echo "[cloudflared_quick] Starting Cloudflare quick tunnel to ${HA_URL}"
echo "[cloudflared_quick] Public trycloudflare.com URL will appear below; it changes on restart."

# Retry quick tunnel creation on transient Cloudflare 429/5xx
attempt=1
while true; do
  set +e
  cloudflared tunnel --no-autoupdate --url "${HA_URL}"
  code=$?
  set -e
  echo "[cloudflared_quick] cloudflared exited with code ${code}; retry attempt ${attempt} in 30s"
  attempt=$((attempt+1))
  sleep 30
done
