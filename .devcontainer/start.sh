#!/usr/bin/env bash
set -uo pipefail

SERVICE="${POLYGATE_SERVICE:-polygate}"

# Wait for Docker (max 120s)
for _ in $(seq 1 120); do
  docker info >/dev/null 2>&1 && break
  sleep 1
done
docker info >/dev/null 2>&1 || { echo "❌ Docker did not start"; exit 1; }

if [ -d "Polygate" ] && [ -f "Polygate/docker-compose.yml" ]; then
  cd Polygate
fi

if ! docker compose up -d; then
  echo "❌ docker compose up failed"
  exit 1
fi

# Poll for the admin password (max 30s)
PASS=""
for _ in $(seq 1 30); do
  if PASS=$(docker compose exec -T "$SERVICE" cat /data/admin-password.txt 2>/dev/null) && [ -n "$PASS" ]; then
    break
  fi
  PASS=""
  sleep 1
done
PASS="${PASS:-Check .env or logs (service: $SERVICE)}"

URL="https://${CODESPACE_NAME:-localhost}-4317.${GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN:-app.github.dev}"

echo "=================================================="
echo "✅ Polygate با موفقیت اجرا شد!"
echo "🌐 آدرس پنل و API:  $URL"
echo "🔑 رمز عبور ادمین:  $PASS"
echo "=================================================="
