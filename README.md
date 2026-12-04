# freellmapi-codespace

One-click GitHub Codespaces setup for [FreeLLMAPI](https://github.com/tashfeenahmed/freellmapi).
Builds and runs FreeLLMAPI from source — no Docker.
The [Cloudflare Tunnel](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/) client (`cloudflared`) is installed automatically during setup; no tunnel is started.

## Usage
1. **Code → Codespaces → Create codespace on main**.
2. The terminal prints the panel URL and the first-run setup code (if any). Info is also saved in `~/freellmapi-info.txt` (mode 600) and shown in every new terminal.
3. Make port `3001` public so clients outside your browser session can reach the panel: **Ports** tab → right-click `3001` → **Port Visibility** → **Public**. One click per codespace.

> FreeLLMAPI is a single-user tool. The first account is created from the dashboard; if the server is reachable from other devices, a one-time setup code (printed in the logs) is required. The panel/API is protected by your account and the unified API key — use a strong password.

## Faster creation (prebuilds)
The app is installed in `onCreateCommand`, which Codespaces runs during prebuild creation. To make new codespaces start in seconds instead of building from source:
**Repository Settings → Codespaces → Prebuild configurations → Set up prebuild** (branch `main`, your region). Prebuilds consume Actions minutes and storage.

## Staying alive
- Raise the idle timeout: [github.com/settings/codespaces](https://github.com/settings/codespaces) → **Default idle timeout** → `240` minutes (the maximum; default is 30).
- `start.sh` launches a small supervisor (`keepalive.sh`) that restarts the gateway if it crashes and prints a heartbeat every 2 minutes, which Codespaces counts as terminal activity.
- Codespaces always stop after a **12-hour maximum lifetime**, and an organization policy can cap the idle timeout lower. Restart the codespace and everything comes back automatically.

## Options (Codespaces secrets / env)
| Variable | Description |
|---|---|
| `FREELLMAPI_ENCRYPTION_KEY` | Your own 64-char hex key; empty = generated |
| `FREELLMAPI_VERSION` | Pin a release/tag, e.g. `v0.16.44` (default `latest`) |
| `FREELLMAPI_REPO` | Source (default `tashfeenahmed/freellmapi`) |
| `FREELLMAPI_PORT` | Port (default `3001`) |
| `FREELLMAPI_INSTALL_DIR` | Install dir (default `/opt/freellmapi`) |
| `FREELLMAPI_STATE` | State dir (default `/var/lib/freellmapi`) |
| `CLOUDFLARED_VERSION` | Pin cloudflared release, e.g. `2026.2.0` (default `latest`) |

## Useful
```bash
tail -f /var/lib/freellmapi/freellmapi.log     # gateway logs
tail -f /var/lib/freellmapi/keepalive.log      # supervisor + heartbeat
```