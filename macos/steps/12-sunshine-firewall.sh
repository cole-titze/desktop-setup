#!/usr/bin/env bash
set -euo pipefail

echo "==> Allowing Sunshine through the macOS firewall"

# The app is Developer ID signed, so with the firewall's default "allow
# signed software" it's already let in (12-08: "Incoming connection to
# /Applications/Sunshine.app is permitted" without this step). Adding it
# explicitly covers a firewall set to block everything not listed.
FW=/usr/libexec/ApplicationFirewall/socketfilterfw
BIN=/Applications/Sunshine.app

if [[ "$("$FW" --getglobalstate)" != *"enabled"* ]]; then
  echo "Firewall is off; nothing to do."
elif "$FW" --getappblocked "$BIN" 2>/dev/null | grep -q 'is permitted'; then
  echo "Sunshine is already allowed."
else
  sudo "$FW" --add "$BIN"
  sudo "$FW" --unblockapp "$BIN"
fi

echo "12-sunshine-firewall complete"
