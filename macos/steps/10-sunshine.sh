#!/usr/bin/env bash
set -euo pipefail

echo "==> Installing Sunshine (LizardByte's notarized app)"

# Sunshine on macOS is experimental upstream: gamepads may not work, and
# Moonlight clients don't forward Command (Right Option acts as Command).
#
# The official app, pinned, not the Homebrew formula: the app is Developer ID
# signed, so its privacy grants and firewall rule survive updates (the
# Homebrew build is ad-hoc signed and lost them on every rebuild). The pin is a
# pre-release because the virtual display (step 13) needs two fixes the 9/14
# stable lacks: ScreenCaptureKit capture (AVFoundation got no frames from a
# display added after Sunshine started) and the mouse aimed at the current
# main display (libvirtualhid #145). Move to a stable release once one has
# both: update TAG and SHA256.
TAG="v2026.1208.44423"
SHA256="35349a48d8e79d63bc580f2ab3d16081d834a37a9aaea87da3c56a5ce725e912"
TEAM_ID="F8XQ7XCN2R"  # LizardByte LLC
APP="/Applications/Sunshine.app"

case "$(uname -m)" in
  arm64) DMG_NAME="Sunshine-macOS-arm64.dmg" ;;
  *) DMG_NAME="Sunshine-macOS-x86_64.dmg"; SHA256="" ;;  # not pinned: check by hand
esac

installed="$(defaults read "$APP/Contents/Info" CFBundleShortVersionString 2>/dev/null || true)"
if [[ -n "$installed" && "v$installed" == "$TAG"* ]]; then
  echo "Sunshine $installed already installed."
else
  WORK="$(mktemp -d)"
  trap 'hdiutil detach "$WORK/mnt" >/dev/null 2>&1 || true; rm -rf "$WORK"' EXIT
  curl -fL --retry 3 -o "$WORK/$DMG_NAME" \
    "https://github.com/LizardByte/Sunshine/releases/download/$TAG/$DMG_NAME"
  if [[ -n "$SHA256" ]]; then
    echo "$SHA256  $WORK/$DMG_NAME" | shasum -a 256 -c -
  fi
  hdiutil attach -nobrowse -readonly -mountpoint "$WORK/mnt" "$WORK/$DMG_NAME" >/dev/null
  codesign --verify --deep --strict "$WORK/mnt/Sunshine.app"
  codesign -dv "$WORK/mnt/Sunshine.app" 2>&1 | grep -q "TeamIdentifier=$TEAM_ID" \
    || { echo "Sunshine.app isn't signed by LizardByte; not installing." >&2; exit 1; }
  spctl -a "$WORK/mnt/Sunshine.app"  # notarized
  pkill -x Sunshine 2>/dev/null || true
  rm -rf "$APP"
  ditto "$WORK/mnt/Sunshine.app" "$APP"
  echo "Installed Sunshine $TAG to $APP"
fi

# The earlier Homebrew build (patched, from the local tap cole-titze/local).
# Uninstalling keeps ~/.config/sunshine, which the app uses too (config, login,
# paired clients).
if brew list --formula sunshine >/dev/null 2>&1; then
  brew services stop sunshine >/dev/null 2>&1 || true
  brew uninstall --formula sunshine
fi
if brew tap | grep -qx 'cole-titze/local'; then
  brew untap cole-titze/local
fi

# The web UI (https://localhost:47990) accepts the whole LAN by default.
# This Mac is sensitive, so allow it from the Mac only (pair over Screen
# Sharing if you're away from it).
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

# The app registers no login item itself; ansible-setup's com.coletitze.login-apps
# LaunchAgent starts it at login. Start it from
# Finder or with `open`, not by running the binary in Terminal (macOS would
# ask for the permissions on Terminal's behalf).
echo "Start Sunshine with: open -a Sunshine   (quit it from its menu bar icon, or: pkill -x Sunshine)"
echo "Then visit https://localhost:47990 to set a username and password."
echo "10-sunshine complete"
