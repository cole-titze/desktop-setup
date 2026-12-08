#!/usr/bin/env bash
set -euo pipefail

echo "==> Sunshine virtual display (sized to the client while streaming)"

# Builds files/sunshine-virtual-display.m and hooks it into Sunshine's
# global_prep_cmd: when a stream starts, a virtual display at the client's
# resolution and frame rate becomes the main display (Sunshine streams the
# main display); quitting the app in Moonbeam removes it and restores the
# monitor layout. A plain disconnect keeps it for 10 minutes (resume), then
# removes it. Nothing runs outside a stream.
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$ROOT_DIR/files/sunshine-virtual-display.m"
BIN="$HOME/.local/bin/sunshine-virtual-display"
CONF="$HOME/.config/sunshine/sunshine.conf"

if ! xcrun --find clang >/dev/null 2>&1; then
  echo "Needs the Xcode command line tools: xcode-select --install, then rerun this step." >&2
  exit 1
fi

mkdir -p "$(dirname "$BIN")"
xcrun clang -fobjc-arc -O2 -Wall -framework Foundation -framework CoreGraphics -framework IOKit \
  "$SRC" -o "$BIN"
echo "Built $BIN"

mkdir -p "$(dirname "$CONF")"
touch "$CONF"
if grep -q '^global_prep_cmd' "$CONF"; then
  if ! grep -q 'sunshine-virtual-display' "$CONF"; then
    echo "WARNING: $CONF already has a global_prep_cmd; add this entry to it by hand:"
    echo "  {\"do\":\"$BIN start\",\"undo\":\"$BIN stop\"}"
  fi
else
  echo "global_prep_cmd = [{\"do\":\"$BIN start\",\"undo\":\"$BIN stop\"}]" >> "$CONF"
  echo "Added global_prep_cmd to $CONF"
fi

echo "Restart Sunshine to pick it up: brew services stop cole-titze/local/sunshine && brew services run cole-titze/local/sunshine"
echo "Log: ~/Library/Logs/sunshine-virtual-display.log"
echo "13-sunshine-virtual-display complete"
