#!/usr/bin/with-contenv bashio
set -euo pipefail

HA_URL=$(bashio::config 'ha_url')
bashio::log.info "Starting Cloudflare quick tunnel to ${HA_URL}"
bashio::log.info "The public trycloudflare.com URL will appear below. It changes whenever this add-on restarts."

exec cloudflared tunnel --no-autoupdate --url "${HA_URL}"
