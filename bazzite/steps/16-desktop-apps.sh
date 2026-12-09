#!/usr/bin/env bash
set -euo pipefail

echo "==> Installing desktop apps (Flatpak, system-wide)"

# Bazzite already ships Firefox, Gwenview, Okular, KCalc, Firmware,
# ProtonPlus and Protontricks; VS Code, LIMO and OpenRGB have their own steps.
APPS=(
  com.discordapp.Discord        # Discord
  com.spotify.Client            # Spotify
  com.github.tchx84.Flatseal    # Flatpak permissions editor
  io.github.flattool.Warehouse  # Flatpak manager (versions, leftover data)
  io.github.DenysMb.Kontainer   # Distrobox GUI
  org.kde.haruna                # video player
)

missing=()
for app in "${APPS[@]}"; do
  if flatpak info "$app" >/dev/null 2>&1; then
    echo "  $app already installed"
  else
    missing+=("$app")
  fi
done

if (( ${#missing[@]} )); then
  flatpak install -y --system flathub "${missing[@]}"
fi

echo "16-desktop-apps complete"
