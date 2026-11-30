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
if flock -n "$STATE_DIR/keepalive.lock" -c true 2>/dev/null; then
  if command -v script >/dev/null 2>&1; then
    POLYGATE_INSTALL_DIR="$APP_DIR" POLYGATE_STATE="$STATE_DIR" POLYGATE_PORT="$PORT" \
      setsid nohup script -qfc "bash '$DIR/keepalive.sh'" /dev/null \
      >>"$STATE_DIR/keepalive.log" 2>&1 </dev/null &
  else
    POLYGATE_INSTALL_DIR="$APP_DIR" POLYGATE_STATE="$STATE_DIR" POLYGATE_PORT="$PORT" \
      setsid nohup bash "$DIR/keepalive.sh" \
      >>"$STATE_DIR/keepalive.log" 2>&1 </dev/null &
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

if [ -n "${POLYGATE_ADMIN_PASSWORD:-}" ]; then
  PASS="(your POLYGATE_ADMIN_PASSWORD secret)"
elif PASS="$(cat "$STATE_DIR/admin-password.txt" 2>/dev/null)" && [ -n "$PASS" ]; then
  :
else
  PASS="(not available - it was probably changed from the panel)"
fi

if [ -n "${CODESPACE_NAME:-}" ]; then
  URL="https://${CODESPACE_NAME}-${PORT}.${GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN:-app.github.dev}"
else
  URL="http://127.0.0.1:${PORT}"
fi

cat > "$INFO" <<BANNER
==================================================
✅ Polygate با موفقیت اجرا شد!
🌐 پنل:        $URL   (به /polygate/ هدایت می‌شود)
🔌 API:        $URL/v1
🔑 رمز ادمین:  $PASS
🔓 دسترسی از بیرون: تب Ports → پورت $PORT → Port Visibility → Public (یک‌بار)
==================================================
BANNER

grep -q 'polygate-info' "$HOME/.bashrc" 2>/dev/null || \
  echo 'if [ -f "$HOME/polygate-info.txt" ]; then cat "$HOME/polygate-info.txt"; fi' >> "$HOME/.bashrc"

cat "$INFO"
