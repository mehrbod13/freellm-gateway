#!/usr/bin/env bash
# Starts Polygate natively (no Docker), makes the port public, prints URL + password.
set -uo pipefail

PORT=4317
APP_DIR="${POLYGATE_INSTALL_DIR:-/opt/polygate}"
STATE_DIR="${POLYGATE_STATE:-/var/lib/polygate}"
INFO="$HOME/polygate-info.txt"
LOG="$STATE_DIR/gateway.log"

[ -x "$APP_DIR/bin/bun" ] || bash "$(dirname "${BASH_SOURCE[0]}")/setup.sh" || exit 1

mkdir -p "$STATE_DIR"; chmod 700 "$STATE_DIR"

# ---- Start the gateway (skip if already running) ---------------------------
if ! curl -fs "http://127.0.0.1:$PORT/healthz" >/dev/null 2>&1; then
  POLYGATE_APP_DIR="$APP_DIR" \
  POLYGATE_UI_DIST="$APP_DIR/dist" \
  POLYGATE_STATE="$STATE_DIR" \
  POLYGATE_HOST=0.0.0.0 \
  POLYGATE_PORT="$PORT" \
  POLYGATE_ALLOWED_HOSTS='*' \
  POLYGATE_TRUST_PROXY=1 \
  setsid nohup "$APP_DIR/bin/bun" "$APP_DIR/build/gateway.js" >>"$LOG" 2>&1 < /dev/null &
fi

for _ in $(seq 1 60); do
  curl -fs "http://127.0.0.1:$PORT/healthz" >/dev/null 2>&1 && break
  sleep 1
done
curl -fs "http://127.0.0.1:$PORT/healthz" >/dev/null 2>&1 || { echo "❌ Polygate did not start. Log: $LOG"; tail -n 20 "$LOG"; exit 1; }

# ---- Admin password ---------------------------------------------------------
if [ -n "${POLYGATE_ADMIN_PASSWORD:-}" ]; then
  PASS="(your POLYGATE_ADMIN_PASSWORD Codespaces secret)"
elif PASS="$(cat "$STATE_DIR/admin-password.txt" 2>/dev/null)" && [ -n "$PASS" ]; then
  :
else
  PASS="(not available - it was probably changed from the panel)"
fi

# ---- Make the panel port public ---------------------------------------------
make_public() {
  command -v gh >/dev/null 2>&1 && [ -n "${CODESPACE_NAME:-}" ] || return 1
  local i
  for i in $(seq 1 15); do
    if [ -n "${GH_PAT:-}" ]; then
      GH_TOKEN="$GH_PAT" gh codespace ports visibility "$PORT:public" -c "$CODESPACE_NAME" >/dev/null 2>&1 && return 0
    else
      gh codespace ports visibility "$PORT:public" -c "$CODESPACE_NAME" >/dev/null 2>&1 && return 0
    fi
    sleep 2
  done
  return 1
}

if make_public; then
  PORT_STATUS="public ✅"
else
  PORT_STATUS="⚠️ not public yet (Ports tab → right-click $PORT → Port Visibility → Public, or add a GH_PAT Codespaces secret with 'codespace' scope)"
fi

URL="https://${CODESPACE_NAME:-localhost}-${PORT}.${GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN:-app.github.dev}"

# ---- Print + persist ---------------------------------------------------------
cat > "$INFO" <<BANNER
==================================================
✅ Polygate با موفقیت اجرا شد!
🌐 آدرس پنل و API:  $URL
🔑 رمز عبور ادمین:  $PASS
🔓 پورت $PORT:       $PORT_STATUS
==================================================
BANNER

grep -q 'polygate-info' "$HOME/.bashrc" 2>/dev/null || \
  echo 'if [ -f "$HOME/polygate-info.txt" ]; then cat "$HOME/polygate-info.txt"; else echo "⏳ Polygate is still starting... open a new terminal in a minute"; fi' >> "$HOME/.bashrc"

cat "$INFO"
for t in /dev/pts/[0-9]*; do [ -w "$t" ] && cat "$INFO" > "$t" 2>/dev/null; done
