#!/usr/bin/env bash
set -euo pipefail

echo "==> Installing bedrockctl (Minecraft server status/start/stop, used by the Services widget)"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RULE=/etc/polkit-1/rules.d/50-bedrock-control.rules

# Start/stop bedrock.service without a password prompt, for this user only
sed "s/__USER__/$USER/" "$ROOT_DIR/files/50-bedrock-control.rules" | sudo tee "$RULE" >/dev/null
sudo chmod 0644 "$RULE"

mkdir -p "$HOME/scripts"
install -m 0755 "$ROOT_DIR/files/bedrockctl.sh" "$HOME/scripts/bedrockctl"

echo "Status: ~/scripts/bedrockctl status   (on|off; stopping runs the world backup)"
echo "23-bedrockctl complete"
