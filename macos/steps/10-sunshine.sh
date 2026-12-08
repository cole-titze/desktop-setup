#!/usr/bin/env bash
set -euo pipefail

echo "==> Installing Sunshine (Homebrew)"

# Sunshine on macOS is experimental upstream: gamepads may not work, and
# Moonlight clients don't forward Command (Right Option acts as Command).
#
# Built from source with one local patch (files/sunshine-mouse-main-display.patch):
# the official build aims the mouse at the display that was main when Sunshine
# started, so with the virtual display (step 13) the pointer misses the stream.
# Fixed upstream in libvirtualhid #145; once a Sunshine release has it, go back
# to the plain formula (brew uninstall sunshine && brew install
# lizardbyte/homebrew/sunshine) and drop the patch and the local tap.
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PATCH="$ROOT_DIR/files/sunshine-mouse-main-display.patch"
brew tap LizardByte/homebrew
# Homebrew 7+ only loads third-party formulas you trust; trust just this one
brew trust --formula lizardbyte/homebrew/sunshine
brew tap-new --no-git cole-titze/local >/dev/null 2>&1 || true
LOCAL_FORMULA="$(brew --repository cole-titze/local)/Formula/sunshine.rb"
mkdir -p "$(dirname "$LOCAL_FORMULA")"
# The official formula plus the patch, without its bottles (they're unpatched)
/usr/bin/python3 - "$(brew formula lizardbyte/homebrew/sunshine)" "$LOCAL_FORMULA" "$PATCH" \
  "$(shasum -a 256 "$PATCH" | cut -d' ' -f1)" <<'PY'
import re, sys
src, dst, patch, sha = sys.argv[1:]
s = open(src).read()
anchor = "    # Match the FetchContent version and checksum in the pinned Sunshine release."
assert anchor in s, "formula layout changed; add the patch by hand"
s = s.replace(anchor, f"""    # Local: mouse follows the current main display (libvirtualhid #145).
    patch do
      url "file://{patch}"
      sha256 "{sha}"
    end

""" + anchor, 1)
s = re.sub(r"\n  bottle do\n.*?\n  end\n", "\n", s, count=1, flags=re.S)
open(dst, "w").write(s)
PY
brew trust --formula cole-titze/local/sunshine
if brew list --formula lizardbyte/homebrew/sunshine >/dev/null 2>&1; then
  brew uninstall --formula lizardbyte/homebrew/sunshine  # keeps ~/.config/sunshine
fi
if ! brew list --formula cole-titze/local/sunshine >/dev/null 2>&1; then
  echo "Building Sunshine from source (20-40 minutes)..."
  brew install --build-from-source cole-titze/local/sunshine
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
echo "Sunshine installed. Start it with: brew services run cole-titze/local/sunshine"
echo "Stop it with: brew services stop cole-titze/local/sunshine"
echo "Then visit https://localhost:47990 to set a username and password."
echo "10-sunshine complete"
