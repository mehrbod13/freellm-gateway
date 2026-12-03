#!/usr/bin/env bash
# Starts FreeLLMAPI natively and prints the URL + first-run info.
# Safe to run repeatedly: used by both postStartCommand and postAttachCommand.
set -uo pipefail

# Make sure Node.js installed by the devcontainer feature (via nvm) is on PATH.
if ! command -v node >/dev/null 2>&1; then
  for _d in /usr/local/share/nvm/versions/node/*/bin /usr/local/nvm/versions/node/*/bin /root/.nvm/versions/node/*/bin /opt/nvm/versions/node/*/bin; do
    [ -x "$_d/node" ] && { export PATH="$_d:$PATH"; break; }
  done
fi

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PORT="${FREELLMAPI_PORT:-3001}"
APP_DIR="${FREELLMAPI_INSTALL_DIR:-/opt/freellmapi}"
STATE_DIR="${FREELLMAPI_STATE:-/var/lib/freellmapi}"
INFO="$HOME/freellmapi-info.txt"
LOG="$STATE_DIR/freellmapi.log"

mkdir -p "$STATE_DIR"; chmod 700 "$STATE_DIR"

health() { curl -fs --max-time 3 "http://127.0.0.1:$PORT/api/ping" >/dev/null 2>&1; }

# One start at a time: terminal attach can overlap with postStartCommand.
exec 7>"$STATE_DIR/start.lock"
if ! flock -n 7; then
  echo "⏳ FreeLLMAPI setup is already running, waiting for it to finish..."
  flock -w 900 7 || { echo "❌ Timed out waiting for the other startup"; exit 1; }
fi

[ -f "$APP_DIR/server/dist/index.js" ] || bash "$DIR/setup.sh" || exit 1

# Load persisted env (encryption key, port).
if [ -f "$STATE_DIR/.env" ]; then
  set -a; . "$STATE_DIR/.env"; set +a
fi
PORT="${FREELLMAPI_PORT:-${PORT:-3001}}"
export PORT HOST="${HOST:-0.0.0.0}" ENCRYPTION_KEY

# Supervisor + keepalive (restarts the gateway, emits activity every 2 min).
# It exits immediately if an instance is already holding the lock.
# Close fd 7 in the child: otherwise the daemon inherits the start lock forever.
if flock -n "$STATE_DIR/keepalive.lock" -c true 2>/dev/null; then
  if command -v script >/dev/null 2>&1; then
    FREELLMAPI_INSTALL_DIR="$APP_DIR" FREELLMAPI_STATE="$STATE_DIR" FREELLMAPI_PORT="$PORT" \
      setsid nohup script -qfc "bash '$DIR/keepalive.sh'" /dev/null \
      >>"$STATE_DIR/keepalive.log" 2>&1 </dev/null 7>&- &
  else
    FREELLMAPI_INSTALL_DIR="$APP_DIR" FREELLMAPI_STATE="$STATE_DIR" FREELLMAPI_PORT="$PORT" \
      setsid nohup bash "$DIR/keepalive.sh" \
      >>"$STATE_DIR/keepalive.log" 2>&1 </dev/null 7>&- &
  fi
fi

shown=0
if ! health; then echo "⏳ Starting FreeLLMAPI..."; shown=1; fi
i=0
while [ "$i" -lt 120 ]; do
  health && break
  i=$((i + 1)); sleep 1
  [ $((i % 5)) -eq 0 ] && printf '.'
done
[ "$shown" = 1 ] && echo
if ! health; then
  echo "❌ FreeLLMAPI did not start. Log: $LOG"
  tail -n 20 "$LOG" 2>/dev/null
  exit 1
fi
exec 7>&-

SETUP_CODE="$(grep -o 'First-run setup code: [A-Z0-9]*' "$LOG" 2>/dev/null | head -n 1 | awk '{print $4}')"

if [ -n "${CODESPACE_NAME:-}" ]; then
  URL="https://${CODESPACE_NAME}-${PORT}.${GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN:-app.github.dev}"
else
  URL="http://127.0.0.1:${PORT}"
fi

cat > "$INFO" <<BANNER
==================================================
✅ FreeLLMAPI is running!
🌐 Panel & API:   $URL   (OpenAI-compatible API at $URL/v1)
🔑 First-run setup code (if shown): ${SETUP_CODE:-(none - already initialized, or finish setup from a local browser)}
🔐 Encryption key: $STATE_DIR/.env (mode 600) — keep it safe; do not share
🔓 Public access:  Ports tab → port $PORT → Port Visibility → Public (one-time)
==================================================
BANNER
chmod 600 "$INFO"

grep -q 'freellmapi-info' "$HOME/.bashrc" 2>/dev/null || \
  echo 'if [ -f "$HOME/freellmapi-info.txt" ]; then cat "$HOME/freellmapi-info.txt"; fi' >> "$HOME/.bashrc"

cat "$INFO"