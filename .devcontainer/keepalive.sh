#!/usr/bin/env bash
# Supervises the gateway and emits periodic output so Codespaces sees activity.
set -uo pipefail

APP_DIR="${POLYGATE_INSTALL_DIR:-/opt/polygate}"
STATE_DIR="${POLYGATE_STATE:-/var/lib/polygate}"
LOG="$STATE_DIR/gateway.log"
PORT="${POLYGATE_PORT:-4317}"
INTERVAL="${POLYGATE_KEEPALIVE_INTERVAL:-120}"

mkdir -p "$STATE_DIR"
exec 9>"$STATE_DIR/keepalive.lock"
flock -n 9 || exit 0

health() { curl -fs --max-time 5 "http://127.0.0.1:$PORT/healthz" >/dev/null 2>&1; }

start_gateway() {
  POLYGATE_APP_DIR="$APP_DIR" \
  POLYGATE_UI_DIST="$APP_DIR/dist" \
  POLYGATE_STATE="$STATE_DIR" \
  POLYGATE_HOST=0.0.0.0 \
  POLYGATE_PORT="$PORT" \
  POLYGATE_ALLOWED_HOSTS='*' \
  POLYGATE_TRUST_PROXY=1 \
  "$APP_DIR/bin/bun" "$APP_DIR/build/gateway.js" >>"$LOG" 2>&1 </dev/null 9>&- &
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
