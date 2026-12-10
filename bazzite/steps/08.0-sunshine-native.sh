#!/usr/bin/env bash
set -euo pipefail

echo "==> Sunshine: native build patched for a KWin virtual output sized to the client"

# Replaces the Bazzite Portal flatpak (dev.lizardbyte.app.Sunshine): upstream
# Sunshine can't create a display at the client's size, and the flatpak can't
# use KWin's screencast protocol without disabling KWin's permission checks
# for the whole session. See CLAUDE.md.
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC_DIR="$ROOT_DIR/files/sunshine"
UNIT=sunshine-native.service
FLATPAK_ID=dev.lizardbyte.app.Sunshine
FLATPAK_UNIT="app-$FLATPAK_ID.service"
CONF_DIR="$HOME/.config/sunshine"
FLATPAK_CONF="$HOME/.var/app/$FLATPAK_ID/config/sunshine"

command -v distrobox >/dev/null 2>&1 || { echo "distrobox not found (Bazzite ships it)."; exit 1; }

# Build + install to ~/.local/opt/sunshine (skip with SUNSHINE_SKIP_BUILD=1 when
# it's already installed and only the rest of this step should run).
if [[ "${SUNSHINE_SKIP_BUILD:-0}" != 1 || ! -x "$HOME/.local/opt/sunshine/bin/sunshine" ]]; then
  bash "$SRC_DIR/build-sunshine.sh"
fi

# Carry the flatpak's pairing and web UI login over, so clients don't re-pair.
mkdir -p "$CONF_DIR"
if [[ -d "$FLATPAK_CONF" && ! -e "$CONF_DIR/sunshine_state.json" ]]; then
  for f in credentials sunshine_state.json; do
    [[ -e "$FLATPAK_CONF/$f" ]] && cp -a "$FLATPAK_CONF/$f" "$CONF_DIR/"
  done
  echo "  Copied pairing/credentials from the flatpak's config"
fi

# Remove the flatpak: its unit (aliased sunshine.service) would fight over the
# ports. Its data in ~/.var/app stays (no --delete-data), so the pairing copied
# above and the covers step 08.1 carries over remain available.
if systemctl --user cat "$FLATPAK_UNIT" >/dev/null 2>&1; then
  systemctl --user disable --now "$FLATPAK_UNIT" 2>/dev/null || true
fi
if flatpak info "$FLATPAK_ID" >/dev/null 2>&1; then
  flatpak uninstall -y --noninteractive "$FLATPAK_ID"
  flatpak uninstall -y --unused --noninteractive || true
  echo "  Uninstalled the $FLATPAK_ID flatpak (its config is kept in ~/.var/app)"
fi

mkdir -p "$HOME/.config/systemd/user"
install -m 0644 "$SRC_DIR/$UNIT" "$HOME/.config/systemd/user/$UNIT"
systemctl --user daemon-reload
systemctl --user enable "$UNIT"
systemctl --user reset-failed "$UNIT" 2>/dev/null || true
systemctl --user restart "$UNIT"

echo "08.0-sunshine-native complete"
echo "Web UI: https://localhost:47990   Log: ~/.config/sunshine/sunshine.log"
echo "Rebuild/update: bash $SRC_DIR/build-sunshine.sh && ~/scripts/sunshinectl restart"
