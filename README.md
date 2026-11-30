# ploygate-gateway

One-click GitHub Codespaces setup for [Polygate](https://github.com/B3hnamR/Polygate).
Runs the prebuilt release directly — no Docker, no build.

## Usage
1. **Code → Codespaces → Create codespace on main**.
2. The terminal prints the panel URL and the admin password in use (the generated one, or your `POLYGATE_ADMIN_PASSWORD` if set). Info is also saved in `~/polygate-info.txt` (mode 600) and shown in every new terminal.
3. Make port `4317` public so clients outside your browser session can reach the panel: **Ports** tab → right-click `4317` → **Port Visibility** → **Public**. One click per codespace.

> A GitHub token is **not** needed. GitHub offers no token-free way to flip port visibility automatically (the CLI requires a `codespace`-scoped sign-in), so the port stays private until you toggle it in the Ports tab. The panel is protected only by the admin password — use a strong one.

## Faster creation (prebuilds)
The app is installed in `onCreateCommand`, which Codespaces runs during prebuild creation. To make new codespaces start in seconds instead of downloading ~73 MB:
**Repository Settings → Codespaces → Prebuild configurations → Set up prebuild** (branch `main`, your region). Prebuilds consume Actions minutes and storage.

## Staying alive
- Raise the idle timeout: [github.com/settings/codespaces](https://github.com/settings/codespaces) → **Default idle timeout** → `240` minutes (the maximum; default is 30).
- `start.sh` launches a small supervisor (`keepalive.sh`) that restarts the gateway if it crashes and prints a heartbeat every 2 minutes, which Codespaces counts as terminal activity.
- Codespaces always stop after a **12-hour maximum lifetime**, and an organization policy can cap the idle timeout lower. Restart the codespace and everything comes back automatically.

## Options (Codespaces secrets / env)
| Variable | Description |
|---|---|
| `POLYGATE_ADMIN_PASSWORD` | Your own password (12+ chars); empty = generated |
| `POLYGATE_VERSION` | Pin a release, e.g. `v0.6.7` (default `latest`) |
| `POLYGATE_REPO` | Release source (default `B3hnamR/Polygate`) |

## Useful
```bash
tail -f /var/lib/polygate/gateway.log     # gateway logs
tail -f /var/lib/polygate/keepalive.log   # supervisor + heartbeat
```
