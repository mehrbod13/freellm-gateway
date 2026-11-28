#!/usr/bin/env bash
set -e

until docker info >/dev/null 2>&1; do sleep 1; done

if [ -d "Polygate" ] && [ -f "Polygate/docker-compose.yml" ]; then
  cd Polygate
fi

docker compose up -d
sleep 4

PASS=$(docker compose exec -T polygate cat /data/admin-password.txt 2>/dev/null || echo "Check .env or logs")
URL="https://${CODESPACE_NAME}-4317.${GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN}"

echo "=================================================="
echo "✅ Polygate با موفقیت اجرا شد!"
echo "🌐 آدرس پنل و API:  $URL"
echo "🔑 رمز عبور ادمین:  $PASS"
echo "=================================================="
