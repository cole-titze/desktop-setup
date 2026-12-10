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

# Sunshine derives each app's ID from its name + cover image, and clients
# launch by that cached ID: a changed cover breaks joining from devices that
# already know the app ("Couldn't find app with ID" in the log). So covers are
# only created when missing, never replaced. Carry the flatpak's over first.
FLATPAK_COVERS="$HOME/.var/app/dev.lizardbyte.app.Sunshine/config/sunshine/covers"
for c in desktop.png steam.png; do
  [[ ! -e "$COVERS_DIR/$c" && -f "$FLATPAK_COVERS/$c" ]] && cp -a "$FLATPAK_COVERS/$c" "$COVERS_DIR/$c"
done

# Steam Big Picture cover (600x800, Moonlight box-art size).
[[ -e "$COVERS_DIR/steam.png" ]] || install -m 0644 "$SRC_DIR/steam-cover.png" "$COVERS_DIR/steam.png"

# Desktop cover: the current Plasma wallpaper, cropped to 600x800.
if [[ ! -e "$COVERS_DIR/desktop.png" ]]; then
  WALLPAPER=$(grep -m1 '^Image=' "$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc" 2>/dev/null | cut -d= -f2- || true)
  WALLPAPER="${WALLPAPER#file://}"
  if [[ -n "$WALLPAPER" && -f "$WALLPAPER" ]] && command -v magick >/dev/null 2>&1; then
    magick "$WALLPAPER" -resize 600x800^ -gravity center -extent 600x800 "$COVERS_DIR/desktop.png"
    echo "  Desktop cover generated from $WALLPAPER"
  else
    echo "  Could not find the Plasma wallpaper (or ImageMagick) — Desktop will have no cover image"
  fi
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
