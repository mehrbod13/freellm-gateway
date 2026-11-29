# ploygate-gateway

One-click GitHub Codespaces setup for [Polygate](https://github.com/B3hnamR/Polygate).
Runs the prebuilt release directly.

## Usage
1. **Code → Codespaces → Create codespace on main**.
2. When the terminal opens it prints the panel URL and the admin password. Port `4317` is made public automatically.

Info is also saved in `~/polygate-info.txt` and shown in every new terminal.

## Options (Codespaces secrets / env)
| Variable | Description |
|---|---|
| `POLYGATE_ADMIN_PASSWORD` | Your own password (12+ chars); empty = generated |
| `GH_PAT` | Token with `codespace` scope, if the port can't be made public automatically |
| `POLYGATE_VERSION` | Pin a release, e.g. `v0.6.7` (default `latest`) |
| `POLYGATE_REPO` | Release source (default `B3hnamR/Polygate`) |

## Useful
```bash
tail -f /var/lib/polygate/gateway.log   # logs
```

> The panel is protected only by the admin password. Use a strong one.
