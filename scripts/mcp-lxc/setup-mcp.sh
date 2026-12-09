#!/usr/bin/env bash
# Runs INSIDE the new LXC (pushed by create-mcp-lxc.sh).
# Installs Node.js + a minimal MCP SSE server skeleton, systemd unit.
set -euo pipefail

MCP_PORT="${MCP_PORT:-8787}"
NODE_MAJOR="${NODE_MAJOR:-22}"
INSTALL_DIR="/opt/mcp-server"
SERVICE_USER="mcp"

export DEBIAN_FRONTEND=noninteractive

echo "==> Installing base packages and Node.js $NODE_MAJOR"
apt-get update
apt-get install -y --no-install-recommends curl ca-certificates git xz-utils gnupg
curl -fsSL "https://deb.nodesource.com/setup_${NODE_MAJOR}.x" | bash -
apt-get install -y nodejs
node --version

id "$SERVICE_USER" 2>/dev/null || useradd --system --home-dir "$INSTALL_DIR" --shell /usr/sbin/nologin "$SERVICE_USER"

echo "==> Creating MCP server skeleton at $INSTALL_DIR"
mkdir -p "$INSTALL_DIR"
cd "$INSTALL_DIR"
cat > package.json <<'EOF'
{
  "name": "homelab-mcp",
  "version": "0.1.0",
  "private": true,
  "type": "module",
  "dependencies": {
    "@modelcontextprotocol/sdk": "^1.0.0",
    "express": "^4.19.0"
  }
}
EOF
cat > server.js <<'EOF'
import express from 'express';
import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import { SSEServerTransport } from '@modelcontextprotocol/sdk/server/sse.js';

const PORT = process.env.MCP_PORT || 8787;
const server = new McpServer({ name: 'homelab-mcp', version: '0.1.0' });

server.registerTool('ping', { description: 'health check' }, async () => ({
  content: [{ type: 'text', text: 'pong' }],
}));

const app = express();
const transports = new Map();
app.get('/sse', async (req, res) => {
  const t = new SSEServerTransport('/message', res);
  transports.set(t.sessionId, t);
  await server.connect(t);
});
app.post('/message', async (req, res) => {
  const t = transports.get(req.query.sessionId);
  if (t) await t.handlePostMessage(req, res);
  else res.status(404).end();
});
app.listen(PORT, '0.0.0.0', () => console.log(`MCP SSE listening on 0.0.0.0:${PORT}/sse`));
EOF
npm install --omit=dev

echo "==> Installing systemd service"
cat > /etc/systemd/system/mcp.service <<EOF
[Unit]
Description=MCP server (SSE)
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=$SERVICE_USER
Group=$SERVICE_USER
WorkingDirectory=$INSTALL_DIR
Environment=MCP_PORT=$MCP_PORT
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
systemctl daemon-reload
systemctl enable --now mcp
sleep 2
systemctl status mcp --no-pager || true
echo "==> MCP server up on 0.0.0.0:$MCP_PORT/sse — point your MCP client at http://<ct-ip>:$MCP_PORT/sse"
