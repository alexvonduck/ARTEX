#!/usr/bin/env bash
# Runs INSIDE the new LXC container (pushed there by create-cryptpad-lxc.sh).
set -euo pipefail

CRYPTPAD_TAG="${CRYPTPAD_TAG:-2026.2.0}"
# VPN-only, no public domain: this is the exact address users type in the browser.
# Examples: http://0.0.0.0:3000  |  http://0.0.0.0:3000  |  https://cryptpad.tailnet.ts.net
PUBLIC_ORIGIN="${PUBLIC_ORIGIN:?PUBLIC_ORIGIN must be set, e.g. http://0.0.0.0:3000}"
# Leave httpSafeOrigin at its default (commented) unless a real separate sandbox
# domain is provided: with it unset, CryptPad serves the sandbox itself on httpPort+1 (3001).
# Setting it to host:3001 makes the server NOT open 3001 locally (expects a proxy), which breaks the UI.
SANDBOX_ORIGIN="${SANDBOX_ORIGIN:-}"
INSTALL_DIR="/opt/cryptpad"
DATA_DIR="${DATA_DIR:-/data}"                # Proxmox bind mount; falls back to local disk
NODE_MAJOR="${NODE_MAJOR:-22}"               # Node.js active LTS
SERVICE_USER="cryptpad"

if [ ! -d "$DATA_DIR" ]; then
  DATA_DIR="$INSTALL_DIR/data-local"
  mkdir -p "$DATA_DIR"
fi

export DEBIAN_FRONTEND=noninteractive

echo "==> Installing base packages and Node.js $NODE_MAJOR"
apt-get update
apt-get install -y --no-install-recommends curl ca-certificates git xz-utils gnupg
curl -fsSL "https://deb.nodesource.com/setup_${NODE_MAJOR}.x" | bash -
apt-get install -y nodejs
node --version

echo "==> Creating service user $SERVICE_USER"
id "$SERVICE_USER" 2>/dev/null || useradd --system --home-dir "$INSTALL_DIR" --shell /usr/sbin/nologin "$SERVICE_USER"

echo "==> Cloning CryptPad tag $CRYPTPAD_TAG"
mkdir -p "$INSTALL_DIR"
if [ ! -d "$INSTALL_DIR/.git" ]; then
  git clone --depth 1 --branch "$CRYPTPAD_TAG" https://github.com/cryptpad/cryptpad.git "$INSTALL_DIR"
else
  echo "    (already cloned, skipping)"
fi
cd "$INSTALL_DIR"

echo "==> Installing npm dependencies"
if [ ! -d node_modules ]; then
  npm ci
else
  echo "    (node_modules present, skipping npm ci)"
fi
npm run install:components 2>/dev/null || echo "    (no install:components script in this tag, skipping)"

echo "==> Configuring config/config.js"
cp config/config.example.js config/config.js
sed -i -E "s|(//)?[[:space:]]*httpAddress:.*|httpAddress: '0.0.0.0',|" config/config.js
sed -i -E "s|(//)?[[:space:]]*httpUnsafeOrigin:.*|httpUnsafeOrigin: '${PUBLIC_ORIGIN}',|" config/config.js
if [ -n "$SANDBOX_ORIGIN" ]; then
  sed -i -E "s|(//)?[[:space:]]*httpSafeOrigin:.*|httpSafeOrigin: '${SANDBOX_ORIGIN}',|" config/config.js
fi
grep -E "httpAddress|httpUnsafeOrigin|httpSafeOrigin" config/config.js | grep -v '^\s*//' || true

echo "==> Moving data directories to persistent storage $DATA_DIR"
mkdir -p "$DATA_DIR"
for d in datastore blob block data customize; do
  mkdir -p "$DATA_DIR/$d"
  if [ -e "$INSTALL_DIR/$d" ] && [ ! -L "$INSTALL_DIR/$d" ]; then
    cp -a "$INSTALL_DIR/$d/." "$DATA_DIR/$d/" 2>/dev/null || true
    rm -rf "$INSTALL_DIR/$d"
  fi
  ln -sfn "$DATA_DIR/$d" "$INSTALL_DIR/$d"
done

echo "==> Installing systemd service"
cat > /etc/systemd/system/cryptpad.service <<'EOF'
[Unit]
Description=CryptPad (end-to-end encrypted collaboration suite)
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=cryptpad
Group=cryptpad
WorkingDirectory=/opt/cryptpad
Environment=NODE_ENV=production
ExecStart=/usr/bin/node server.js
Restart=on-failure
RestartSec=5
NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=full
ProtectHome=true

[Install]
WantedBy=multi-user.target
EOF

chown -R "$SERVICE_USER:$SERVICE_USER" "$INSTALL_DIR"
chown -R "$SERVICE_USER:$SERVICE_USER" "$DATA_DIR" 2>/dev/null || echo "    (warning: could not chown $DATA_DIR — check bind-mount ownership on the host)"
systemctl daemon-reload
systemctl enable --now cryptpad

sleep 3
systemctl status cryptpad --no-pager || true
echo "==> CryptPad setup complete. It listens on 0.0.0.0:3000 inside the container."
