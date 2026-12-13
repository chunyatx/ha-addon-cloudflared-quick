#!/bin/bash
set -euo pipefail

HA_URL=$(jq -r '.ha_url // "http://homeassistant:8123"' /data/options.json)
echo "[cloudflared_quick] Starting Cloudflare quick tunnel to ${HA_URL}"
echo "[cloudflared_quick] Public trycloudflare.com URL will appear below; it changes on restart."
exec cloudflared tunnel --no-autoupdate --url "${HA_URL}"
