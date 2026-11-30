#!/usr/bin/env bash
# Downloads the prebuilt Polygate Linux release (bundled runtime, no Docker, no build).
set -euo pipefail

REPO="${POLYGATE_REPO:-B3hnamR/Polygate}"
VERSION="${POLYGATE_VERSION:-latest}"          # e.g. POLYGATE_VERSION=v0.6.7
APP_DIR="${POLYGATE_INSTALL_DIR:-/opt/polygate}"

case "$(uname -m)" in
  x86_64|amd64)  ARCH=amd64 ;;
  aarch64|arm64) ARCH=arm64 ;;
  *) echo "❌ Unsupported CPU: $(uname -m)"; exit 1 ;;
esac

if [ -x "$APP_DIR/bin/bun" ] && [ -f "$APP_DIR/build/gateway.js" ]; then
  echo "✅ Polygate already installed in $APP_DIR"
  exit 0
fi

ASSET="polygate-linux-$ARCH.tar.gz"
if [ "$VERSION" = latest ]; then
  BASE="https://github.com/$REPO/releases/latest/download"
else
  BASE="https://github.com/$REPO/releases/download/$VERSION"
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

started=$(date +%s)
echo "⬇️  Downloading $ASSET ..."
curl -fsSL --retry 4 --retry-delay 1 --retry-all-errors --connect-timeout 15 \
  --no-progress-meter "$BASE/$ASSET" -o "$TMP/$ASSET" &
pid_asset=$!
curl -fsSL --retry 4 --retry-delay 1 --retry-all-errors --connect-timeout 15 \
  --no-progress-meter "$BASE/$ASSET.sha256" -o "$TMP/$ASSET.sha256" &
pid_sum=$!
wait "$pid_asset" || { echo "❌ Download failed"; exit 1; }
wait "$pid_sum"   || { echo "❌ Checksum download failed"; exit 1; }

expected="$(awk 'NR==1{print tolower($1)}' "$TMP/$ASSET.sha256")"
actual="$(sha256sum "$TMP/$ASSET" | awk '{print $1}')"
[ -n "$expected" ] && [ "$expected" = "$actual" ] || { echo "❌ Checksum mismatch, nothing installed"; exit 1; }
echo "🔐 Checksum verified"

tar -xzf "$TMP/$ASSET" -C "$TMP" --no-same-owner
rm -rf "$APP_DIR"
mkdir -p "$(dirname "$APP_DIR")"
mv "$TMP/polygate" "$APP_DIR"
chmod 0755 "$APP_DIR/bin/bun"
chmod 0755 "$APP_DIR"/warp/usque-* "$APP_DIR"/surfshark/wireproxy-* 2>/dev/null || true

"$APP_DIR/bin/bun" --version >/dev/null || { echo "❌ Bundled runtime does not start on this machine"; exit 1; }
echo "✅ Polygate installed in $APP_DIR ($(( $(date +%s) - started ))s)"
