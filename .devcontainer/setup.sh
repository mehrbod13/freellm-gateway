#!/usr/bin/env bash
set -euo pipefail

# Optional: pin to a tag/branch/commit, e.g. POLYGATE_REF=v1.0.0
POLYGATE_REF="${POLYGATE_REF:-}"

# Clone Polygate if docker-compose.yml is not in the repo root
if [ ! -f "docker-compose.yml" ]; then
  if [ ! -d "Polygate" ]; then
    git clone https://github.com/B3hnamR/Polygate.git
    if [ -n "$POLYGATE_REF" ]; then
      git -C Polygate checkout "$POLYGATE_REF"
    fi
  fi
  cd Polygate
fi

cp -n .env.example .env || true

# Expose ports on all interfaces (only "ports" entries like "127.0.0.1:4317:4317")
sed -i -E 's/^([[:space:]]*-[[:space:]]*["'\'']?)127\.0\.0\.1:/\1/' docker-compose.yml

# Wait for Docker (max 120s)
for _ in $(seq 1 120); do
  docker info >/dev/null 2>&1 && break
  sleep 1
done
docker info >/dev/null 2>&1 || { echo "❌ Docker did not start"; exit 1; }

docker compose build
