#!/usr/bin/env bash
# Builds FreeLLMAPI from source (Node + native better-sqlite3) — no Docker.
set -euo pipefail

# Make sure Node.js installed by the devcontainer feature (via nvm) is on PATH.
if ! command -v node >/dev/null 2>&1; then
  for _d in /usr/local/share/nvm/versions/node/*/bin /usr/local/nvm/versions/node/*/bin /root/.nvm/versions/node/*/bin /opt/nvm/versions/node/*/bin; do
    [ -x "$_d/node" ] && { export PATH="$_d:$PATH"; break; }
  done
fi

# Persist node/npm onto a standard PATH location so manual runs and supervisor find them.
if command -v node >/dev/null 2>&1; then
  ln -sf "$(command -v node)" /usr/local/bin/node
  command -v npm >/dev/null 2>&1 && ln -sf "$(command -v npm)" /usr/local/bin/npm
fi

REPO="${FREELLMAPI_REPO:-tashfeenahmed/freellmapi}"
VERSION="${FREELLMAPI_VERSION:-latest}"          # latest or a tag, e.g. v0.16.44
APP_DIR="${FREELLMAPI_INSTALL_DIR:-/opt/freellmapi}"
STATE_DIR="${FREELLMAPI_STATE:-/var/lib/freellmapi}"
CLOUDFLARED_VERSION="${CLOUDFLARED_VERSION:-latest}"

# Build toolchain for better-sqlite3 (node-gyp).
if ! command -v g++ >/dev/null 2>&1 || ! command -v python3 >/dev/null 2>&1 || ! command -v curl >/dev/null 2>&1; then
  apt-get update
  apt-get install -y --no-install-recommends python3 make g++ git curl ca-certificates
  rm -rf /var/lib/apt/lists/*
fi

# Cloudflare Tunnel client (cloudflared), installed from the official release.
if ! command -v cloudflared >/dev/null 2>&1; then
  case "$(uname -m)" in
    x86_64|amd64) CF_ARCH="amd64" ;;
    aarch64|arm64) CF_ARCH="arm64" ;;
    *) echo "❌ Unsupported architecture for cloudflared: $(uname -m)" >&2; exit 1 ;;
  esac
  if [ "$CLOUDFLARED_VERSION" = "latest" ]; then
    CF_URL="https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-$CF_ARCH"
  else
    CF_URL="https://github.com/cloudflare/cloudflared/releases/download/$CLOUDFLARED_VERSION/cloudflared-linux-$CF_ARCH"
  fi
  echo "⬇️  Installing cloudflared ($CF_ARCH, $CLOUDFLARED_VERSION)..."
  curl -fsSL "$CF_URL" -o /usr/local/bin/cloudflared
  chmod +x /usr/local/bin/cloudflared
  echo "✅ cloudflared installed: $(cloudflared --version)"
else
  echo "✅ cloudflared already installed: $(cloudflared --version)"
fi

if [ ! -f "$APP_DIR/server/dist/index.js" ]; then
  TMP="$(mktemp -d)"
  trap 'rm -rf "$TMP"' EXIT

  if [ "$VERSION" = "latest" ]; then
    echo "⬇️  Cloning FreeLLMAPI (latest)..."
    git clone --depth 1 "https://github.com/$REPO.git" "$TMP/freellmapi"
  else
    echo "⬇️  Cloning FreeLLMAPI $VERSION ..."
    git clone --depth 1 --branch "$VERSION" "https://github.com/$REPO.git" "$TMP/freellmapi"
  fi

  rm -rf "$APP_DIR"
  mkdir -p "$(dirname "$APP_DIR")"
  mv "$TMP/freellmapi" "$APP_DIR"
  trap - EXIT
  rm -rf "$TMP"

  cd "$APP_DIR"
  echo "📦 Installing dependencies..."
  npm ci
  echo "🔨 Building..."
  npm run build
  npm prune --omit=dev
  echo "✅ FreeLLMAPI built in $APP_DIR"
fi

mkdir -p "$STATE_DIR" "$APP_DIR/server/data"
chmod 700 "$STATE_DIR"

# Encryption key: env var > existing state file > generated.
ENV_FILE="$STATE_DIR/.env"
if [ -n "${FREELLMAPI_ENCRYPTION_KEY:-}" ]; then
  ENCRYPTION_KEY="$FREELLMAPI_ENCRYPTION_KEY"
elif [ -f "$ENV_FILE" ] && grep -q '^ENCRYPTION_KEY=' "$ENV_FILE"; then
  ENCRYPTION_KEY="$(grep '^ENCRYPTION_KEY=' "$ENV_FILE" | head -n 1 | cut -d= -f2-)"
else
  ENCRYPTION_KEY="$(node -e "console.log(require('crypto').randomBytes(32).toString('hex'))")"
fi

PORT_VAL="${FREELLMAPI_PORT:-3001}"
cat > "$APP_DIR/.env" <<EOF
ENCRYPTION_KEY=$ENCRYPTION_KEY
PORT=$PORT_VAL
HOST=0.0.0.0
EOF
cp "$APP_DIR/.env" "$ENV_FILE"
chmod 600 "$ENV_FILE"

echo "✅ FreeLLMAPI ready"