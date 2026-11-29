#!/usr/bin/env bash
set -uo pipefail

SERVICE="${POLYGATE_SERVICE:-polygate}"
PORT=4317
INFO="$HOME/polygate-info.txt"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

cd "$ROOT"
[ -f docker-compose.yml ] || { [ -f Polygate/docker-compose.yml ] && cd Polygate; }

# Wait for Docker (max 120s)
for _ in $(seq 1 120); do
  docker info >/dev/null 2>&1 && break
  sleep 1
done
docker info >/dev/null 2>&1 || { echo "❌ Docker did not start"; exit 1; }

if ! docker compose up -d; then
  echo "❌ docker compose up failed"
  exit 1
fi

# ---- Admin password -------------------------------------------------------
# 1) custom password from .env  2) generated password file inside the container
PASS=""
if [ -f .env ]; then
  PASS="$(grep -E '^POLYGATE_ADMIN_PASSWORD=' .env | tail -n1 | cut -d= -f2- | sed -E "s/^['\"]//; s/['\"]$//")"
fi
if [ -z "$PASS" ]; then
  for _ in $(seq 1 90); do
    PASS="$(docker compose exec -T "$SERVICE" cat /data/admin-password.txt 2>/dev/null)" && [ -n "$PASS" ] && break
    PASS=""
    sleep 1
  done
fi
[ -z "$PASS" ] && PASS="(not available - it was probably changed from the panel; set POLYGATE_ADMIN_PASSWORD in .env to choose one)"

# ---- Make the panel port public --------------------------------------------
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
  PORT_STATUS="⚠️ could not be made public automatically (Ports tab → right-click $PORT → Port Visibility → Public, or add a GH_PAT Codespaces secret with 'codespace' scope)"
fi

URL="https://${CODESPACE_NAME:-localhost}-${PORT}.${GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN:-app.github.dev}"

# ---- Print + persist (shown again in every new terminal) --------------------
cat > "$INFO" <<BANNER
==================================================
✅ Polygate با موفقیت اجرا شد!
🌐 آدرس پنل و API:  $URL
🔑 رمز عبور ادمین:  $PASS
🔓 پورت $PORT:       $PORT_STATUS
==================================================
BANNER

grep -q 'polygate-info' "$HOME/.bashrc" 2>/dev/null || \
  echo '[ -f "$HOME/polygate-info.txt" ] && cat "$HOME/polygate-info.txt"' >> "$HOME/.bashrc"

cat "$INFO"
