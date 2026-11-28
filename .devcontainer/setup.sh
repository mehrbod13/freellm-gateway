#!/usr/bin/env bash
set -e

# اگر فایل docker-compose.yml در روت نباشد، مخزن Polygate را کلون می‌کند
if [ ! -f "docker-compose.yml" ]; then
  if [ ! -d "Polygate" ]; then
    git clone https://github.com/B3hnamR/Polygate.git
  fi
  cd Polygate
fi

cp -n .env.example .env || true

# باز کردن پورت از 127.0.0.1 به 0.0.0.0 برای دسترسی از بیرون کداسپیس
sed -i 's/127\.0\.0\.1://g' docker-compose.yml

# صبر برای آماده شدن سرویس داکر و بیلد ایمیج
until docker info >/dev/null 2>&1; do sleep 1; done
docker compose build
