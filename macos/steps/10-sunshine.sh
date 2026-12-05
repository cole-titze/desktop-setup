#!/usr/bin/env bash
set -euo pipefail

echo "==> Installing Sunshine (Homebrew)"

# Sunshine on macOS is experimental upstream: gamepads may not work, and
# Moonlight clients don't forward Command (Right Option acts as Command).
if ! brew list --formula sunshine >/dev/null 2>&1; then
  brew tap LizardByte/homebrew
  # Homebrew 7+ only loads third-party formulas you trust; trust just this one
  brew trust --formula lizardbyte/homebrew/sunshine
  brew install sunshine
fi

# The web UI (https://localhost:47990) accepts the whole LAN by default.
# This Mac is sensitive, so allow it from the Mac only (pair over Screen
# Sharing if you're away from it). The service reads this file.
CONF="$HOME/.config/sunshine/sunshine.conf"
mkdir -p "$(dirname "$CONF")"
touch "$CONF"
if ! grep -q '^origin_web_ui_allowed' "$CONF"; then
  echo 'origin_web_ui_allowed = pc' >> "$CONF"
fi

# H.264 only: Apple's VideoToolbox encoder stalls on 10-bit HEVC in Sunshine
# (the picture freezes while input still works; the log repeats "Encoder did
# not produce IDR frame when requested"). Tested on an M1 Pro, macOS 27.2.
if ! grep -q '^hevc_mode' "$CONF"; then
  printf '%s\n' 'hevc_mode = 1' 'av1_mode = 1' >> "$CONF"
fi

# Start it through launchd, not from Terminal: macOS attributes permissions
# to the launching app, and Terminal must not get screen or input access.
# "run" starts it once; it doesn't register Sunshine to start at login.
echo "Sunshine installed. Start it with: brew services run sunshine"
echo "Stop it with: brew services stop sunshine"
echo "Then visit https://localhost:47990 to set a username and password."
echo "10-sunshine complete"
