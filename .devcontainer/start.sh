#!/usr/bin/env bash
# Starts Polygate natively (no Docker) and prints the URL + password in the terminal.
# Safe to run repeatedly: it is used by both postStartCommand and postAttachCommand.
set -uo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PORT="${POLYGATE_PORT:-4317}"
APP_DIR="${POLYGATE_INSTALL_DIR:-/opt/polygate}"
STATE_DIR="${POLYGATE_STATE:-/var/lib/polygate}"
INFO="$HOME/polygate-info.txt"
LOG="$STATE_DIR/gateway.log"

mkdir -p "$STATE_DIR"; chmod 700 "$STATE_DIR"

health() { curl -fs --max-time 3 "http://127.0.0.1:$PORT/healthz" >/dev/null 2>&1; }

# One start at a time: the terminal attach can overlap with postStartCommand.
exec 7>"$STATE_DIR/start.lock"
if ! flock -n 7; then
  echo "⏳ Polygate setup is already running, waiting for it to finish..."
  flock -w 900 7 || { echo "❌ Timed out waiting for the other startup"; exit 1; }
fi

[ -x "$APP_DIR/bin/bun" ] || bash "$DIR/setup.sh" || exit 1

# Supervisor + keepalive (restarts the gateway, emits activity every 2 min).
# It exits immediately if an instance is already holding the lock.
# Close fd 7 in the child: otherwise the daemon inherits the start lock forever.
if flock -n "$STATE_DIR/keepalive.lock" -c true 2>/dev/null; then
  if command -v script >/dev/null 2>&1; then
    POLYGATE_INSTALL_DIR="$APP_DIR" POLYGATE_STATE="$STATE_DIR" POLYGATE_PORT="$PORT" \
      setsid nohup script -qfc "bash '$DIR/keepalive.sh'" /dev/null \
      >>"$STATE_DIR/keepalive.log" 2>&1 </dev/null 7>&- &
  else
    POLYGATE_INSTALL_DIR="$APP_DIR" POLYGATE_STATE="$STATE_DIR" POLYGATE_PORT="$PORT" \
      setsid nohup bash "$DIR/keepalive.sh" \
      >>"$STATE_DIR/keepalive.log" 2>&1 </dev/null 7>&- &
  fi
fi

shown=0
if ! health; then echo "⏳ Starting Polygate..."; shown=1; fi
i=0
while [ "$i" -lt 120 ]; do
  health && break
  i=$((i + 1)); sleep 1
  [ $((i % 5)) -eq 0 ] && printf '.'
done
[ "$shown" = 1 ] && echo
if ! health; then
  echo "❌ Polygate did not start. Log: $LOG"
  tail -n 20 "$LOG" 2>/dev/null
  exit 1
fi
exec 7>&-

# Ask the gateway which password is really in effect: env or generated file.
env_managed=0
[ -n "${POLYGATE_ADMIN_PASSWORD:-}" ] && env_managed=1
whoami_json="$(curl -fs --max-time 5 "http://127.0.0.1:$PORT/admin/whoami" 2>/dev/null || true)"
case "$whoami_json" in
  *'"passwordManagedByEnv":true'*)  env_managed=1 ;;
  *'"passwordManagedByEnv":false'*) env_managed=0 ;;
esac

if [ "$env_managed" = 1 ]; then
  PASS="${POLYGATE_ADMIN_PASSWORD:-}"
  [ -n "$PASS" ] || PASS="(set via POLYGATE_ADMIN_PASSWORD)"
else
  for _ in $(seq 1 10); do [ -s "$STATE_DIR/admin-password.txt" ] && break; sleep 1; done
  PASS="$(cat "$STATE_DIR/admin-password.txt" 2>/dev/null || true)"
  [ -n "$PASS" ] || PASS="(not available - it was probably changed from the panel)"
fi

if [ -n "${CODESPACE_NAME:-}" ]; then
  URL="https://${CODESPACE_NAME}-${PORT}.${GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN:-app.github.dev}"
else
  URL="http://127.0.0.1:${PORT}"
fi

cat > "$INFO" <<BANNER
==================================================
✅ Polygate is running!
🌐 Panel:          $URL   (redirects to /polygate/)
🔌 API:            $URL/v1
🔑 Admin password: $PASS
🔓 Public access:  Ports tab → port $PORT → Port Visibility → Public (one-time)
==================================================
BANNER
chmod 600 "$INFO"

grep -q 'polygate-info' "$HOME/.bashrc" 2>/dev/null || \
  echo 'if [ -f "$HOME/polygate-info.txt" ]; then cat "$HOME/polygate-info.txt"; fi' >> "$HOME/.bashrc"

cat "$INFO"
