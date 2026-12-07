#!/usr/bin/env bash
set -euo pipefail

echo "==> Installing the Services desktop widget (QRL miner, Claude RC, Minecraft, Sunshine, RGB)"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$ROOT_DIR/files/services-widget/plasmoid"

# Rows read ~/scripts/{qrl-minerctl,claude-rcctl,bedrockctl,sunshinectl,rgbctl} (steps 40,
# 14.1, 23, 08.2, 42); a row whose script is missing is hidden.
kpackagetool6 -t Plasma/Applet -u "$SRC" >/dev/null 2>&1 \
  || kpackagetool6 -t Plasma/Applet -i "$SRC"

# Older one-service widgets this card replaced
for old in local.qrlminer local.clauderc local.bedrock local.sunshine; do
  kpackagetool6 -t Plasma/Applet -r "$old" >/dev/null 2>&1 || true
done

echo "Widget: right-click desktop -> Add Widgets -> 'Services' (restart plasmashell or log out/in if it isn't listed)"
echo "41-services-widget complete"
