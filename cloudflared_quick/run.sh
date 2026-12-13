#!/bin/bash
set -euo pipefail

HA_URL=$(jq -r '.ha_url // "http://homeassistant:8123"' /data/options.json)
ENSURE=$(jq -r '.ensure_trusted_proxies // true' /data/options.json)
NOTIFY_SERVICE=$(jq -r '.notify_service // "mobile_app_wcy_iphone"' /data/options.json)
NOTIFY_ON=$(jq -r '.notify_on_change // true' /data/options.json)
LAST_FILE=/data/last_notified_url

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

ha_api() {
  local method="$1"
  local path="$2"
  local data="$3"
  if [ -z "${SUPERVISOR_TOKEN:-}" ]; then
    echo "[cloudflared_quick] WARNING: SUPERVISOR_TOKEN missing; cannot call Home Assistant API" >&2
    return 0
  fi
  curl -sS -X "$method" \
    -H "Authorization: Bearer ${SUPERVISOR_TOKEN}" \
    -H "Content-Type: application/json" \
    -d "$data" \
    "http://supervisor/core/api${path}" >/data/ha_api_last.json 2>/data/ha_api_last.err || true
}

set_sensor() {
  local url="$1"
  local payload
  payload=$(jq -nc --arg u "$url" '{state:$u, attributes:{friendly_name:"Cloudflare Quick Tunnel URL", icon:"mdi:cloud-outline", url:$u}}')
  ha_api POST "/states/sensor.cloudflared_quick_url" "$payload"
}

notify_change() {
  local url="$1"
  local payload
  payload=$(jq -nc --arg u "$url" '{title:"HA 通道網址已更新", message:("通道網址已更新，請將 Companion app 外部網址改為 " + $u), data:{url:$u}}')
  ha_api POST "/services/notify/${NOTIFY_SERVICE}" "$payload"
  payload=$(jq -nc --arg u "$url" '{notification_id:"cloudflared_quick_url", title:"HA 通道網址已更新", message:("通道網址已更新，請將 Companion app 外部網址改為 " + $u)}')
  ha_api POST "/services/persistent_notification/create" "$payload"
}

handle_line() {
  local line="$1"
  echo "$line"
  local url
  url=$(printf '%s\n' "$line" | grep -oE 'https://[a-zA-Z0-9-]+\.trycloudflare\.com' | head -1 || true)
  if [ -z "$url" ]; then
    return 0
  fi
  set_sensor "$url"
  local last=""
  if [ -f "$LAST_FILE" ]; then
    last=$(cat "$LAST_FILE" 2>/dev/null || true)
  fi
  if [ "$url" != "$last" ]; then
    printf '%s\n' "$url" > "$LAST_FILE"
    echo "[cloudflared_quick] Public URL changed to ${url}"
    if [ "$NOTIFY_ON" = "true" ]; then
      notify_change "$url"
    fi
  else
    echo "[cloudflared_quick] Public URL unchanged: ${url}"
  fi
}

echo "[cloudflared_quick] Starting Cloudflare quick tunnel to ${HA_URL}"
echo "[cloudflared_quick] Public trycloudflare.com URL will appear below; it changes on restart."
echo "[cloudflared_quick] Notify service: notify.${NOTIFY_SERVICE} (on change=${NOTIFY_ON})"

attempt=1
while true; do
  set +e
  set -o pipefail
  cloudflared tunnel --no-autoupdate --url "${HA_URL}" 2>&1 | while IFS= read -r line || [ -n "$line" ]; do
    handle_line "$line"
  done
  code=${PIPESTATUS[0]:-$?}
  set +o pipefail
  set -e
  echo "[cloudflared_quick] cloudflared exited with code ${code}; retry attempt ${attempt} in 30s"
  attempt=$((attempt+1))
  sleep 30
done
