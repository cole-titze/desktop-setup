#!/usr/bin/env bash
set -euo pipefail

echo "==> Installing Sunshine apps (Desktop + Steam Big Picture) and cover art"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC_DIR="$ROOT_DIR/files/sunshine"
CONF_DIR="$HOME/.config/sunshine"
COVERS_DIR="$CONF_DIR/covers"

if [[ ! -x "$HOME/.local/opt/sunshine/bin/sunshine" ]]; then
  echo "Native Sunshine not installed — run step 08.0 first."
  exit 1
fi

mkdir -p "$COVERS_DIR"

# Steam Big Picture cover (600x800, Moonlight box-art size).
install -m 0644 "$SRC_DIR/steam-cover.png" "$COVERS_DIR/steam.png"

# Desktop cover: the current Plasma wallpaper, cropped to 600x800.
WALLPAPER=$(grep -m1 '^Image=' "$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc" 2>/dev/null | cut -d= -f2- || true)
WALLPAPER="${WALLPAPER#file://}"
if [[ -n "$WALLPAPER" && -f "$WALLPAPER" ]] && command -v magick >/dev/null 2>&1; then
  magick "$WALLPAPER" -resize 600x800^ -gravity center -extent 600x800 "$COVERS_DIR/desktop.png"
  echo "  Desktop cover generated from $WALLPAPER"
else
  echo "  Could not find the Plasma wallpaper (or ImageMagick) — Desktop will have no cover image"
fi

# Native Sunshine runs on the host, so apps.json starts Steam directly.
TMP=$(mktemp)
sed "s#__COVERS_DIR__#$COVERS_DIR#g" "$SRC_DIR/apps.json" > "$TMP"
if [[ -f "$CONF_DIR/apps.json" ]] && ! cmp -s "$TMP" "$CONF_DIR/apps.json"; then
  cp "$CONF_DIR/apps.json" "$CONF_DIR/apps.json.bak"
  echo "  Existing apps.json backed up to apps.json.bak"
fi
install -m 0644 "$TMP" "$CONF_DIR/apps.json"
rm -f "$TMP"

echo "08.1-sunshine-apps complete"
echo "Restart Sunshine to load the apps: ~/scripts/sunshinectl restart"
