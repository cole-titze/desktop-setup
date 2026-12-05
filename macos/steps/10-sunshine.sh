#!/usr/bin/env bash
set -euo pipefail

echo "==> Installing Sunshine (Homebrew)"

# Sunshine on macOS is experimental upstream: gamepads may not work, and
# Moonlight clients don't forward Command (Right Option acts as Command).
if ! brew list --formula sunshine >/dev/null 2>&1; then
  brew tap LizardByte/homebrew
  brew install sunshine
fi

# Start it through launchd, not from Terminal: macOS attributes permissions
# to the launching app, and Terminal must not get screen or input access.
# "run" starts it once; it doesn't register Sunshine to start at login.
echo "Sunshine installed. Start it with: brew services run sunshine"
echo "Stop it with: brew services stop sunshine"
echo "Then visit https://localhost:47990 to set a username and password."
echo "10-sunshine complete"
