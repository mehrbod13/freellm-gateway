#!/usr/bin/env bash
# Supervises FreeLLMAPI and emits periodic output so Codespaces sees activity.
set -uo pipefail

APP_DIR="${FREELLMAPI_INSTALL_DIR:-/opt/freellmapi}"
STATE_DIR="${FREELLMAPI_STATE:-/var/lib/freellmapi}"
LOG="$STATE_DIR/freellmapi.log"
PORT="${FREELLMAPI_PORT:-3001}"
INTERVAL="${FREELLMAPI_KEEPALIVE_INTERVAL:-120}"

# Make sure Node.js installed by the devcontainer feature (via nvm) is on PATH.
if ! command -v node >/dev/null 2>&1; then
  for _d in /usr/local/share/nvm/versions/node/*/bin /usr/local/nvm/versions/node/*/bin /root/.nvm/versions/node/*/bin /opt/nvm/versions/node/*/bin; do
    [ -x "$_d/node" ] && { export PATH="$_d:$PATH"; break; }
  done
fi
export PATH="/usr/local/bin:/usr/bin:/bin:$PATH"

mkdir -p "$STATE_DIR"
exec 9>"$STATE_DIR/keepalive.lock"
flock -n 9 || exit 0

if [ -f "$STATE_DIR/.env" ]; then
  set -a; . "$STATE_DIR/.env"; set +a
fi
PORT="${FREELLMAPI_PORT:-${PORT:-3001}}"
export PORT HOST="${HOST:-0.0.0.0}" ENCRYPTION_KEY

health() { curl -fs --max-time 5 "http://127.0.0.1:$PORT/api/ping" >/dev/null 2>&1; }

start_gateway() {
  cd "$APP_DIR"
  PORT="$PORT" HOST="$HOST" ENCRYPTION_KEY="$ENCRYPTION_KEY" \
    FREELLMAPI_INSTALL_METHOD=codespace \
    node "$APP_DIR/server/dist/index.js" >>"$LOG" 2>&1 </dev/null 9>&- &
}

while true; do
  if health; then
    state=up
  else
    echo "[keepalive] $(date -u +%Y-%m-%dT%H:%M:%SZ) gateway down, restarting"
    start_gateway
    sleep 10 9>&-
    if health; then state=up; else state=down; fi
  fi
  echo "[keepalive] $(date -u +%Y-%m-%dT%H:%M:%SZ) gateway=$state"
  sleep "$INTERVAL" 9>&-
done