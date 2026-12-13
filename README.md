# Cloudflared Quick Tunnel (Home Assistant add-on)

Runs a Cloudflare **quick tunnel** so Home Assistant is reachable at a temporary `*.trycloudflare.com` URL.

- No Cloudflare account or domain required
- The public URL changes every time the add-on restarts
- Default target: `http://homeassistant:8123`
- When the public URL changes, sends a Home Assistant Companion notification (default: `notify.mobile_app_wcy_iphone`) and updates `sensor.cloudflared_quick_url`

## Options

| Option | Default | Meaning |
| --- | --- | --- |
| `ha_url` | `http://homeassistant:8123` | Upstream Home Assistant URL inside the Docker network |
| `ensure_trusted_proxies` | `true` | Ensure HA trusts the Supervisor network for reverse proxy headers |
| `notify_service` | `mobile_app_wcy_iphone` | Companion notify service name without the `notify.` prefix |
| `notify_on_change` | `true` | Notify only when the public URL actually changes |

## Notes

Quick tunnel URLs are temporary. For a stable hostname, use a named Cloudflare tunnel with your own domain, or Home Assistant Cloud.
