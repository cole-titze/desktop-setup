#!/usr/bin/env bash
set -euo pipefail

echo "==> RGB on/off (OpenRGB): GPU, motherboard, RAM, mouse and keyboard lighting"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$ROOT_DIR/files/rgb"

# Bazzite ships OpenRGB's udev rules (openrgb-udev-rules) but not the app
flatpak info org.openrgb.OpenRGB >/dev/null 2>&1 \
  || flatpak install -y --system flathub org.openrgb.OpenRGB

# ...and those rules cover the Razer mouse but not Keychron (vendor 3434): without this
# the keyboard's hidraw nodes are root-only and OpenRGB doesn't list it
RULE=/etc/udev/rules.d/60-keychron-openrgb.rules
if ! cmp -s "$SRC/60-keychron-openrgb.rules" "$RULE"; then
  sudo install -m 0644 "$SRC/60-keychron-openrgb.rules" "$RULE"
  sudo udevadm control --reload
  sudo udevadm trigger --subsystem-match=hidraw
fi

mkdir -p "$HOME/scripts" "$HOME/.config/systemd/user"
install -m 0755 "$SRC/rgbctl.sh" "$HOME/scripts/rgbctl"
install -m 0644 "$SRC/rgb-apply.service" "$HOME/.config/systemd/user/rgb-apply.service"
systemctl --user daemon-reload
systemctl --user enable rgb-apply.service

# RAM RGB sits on the AMD SMBus (i2c-piix4), which the X570 BIOS also claims in ACPI,
# so the kernel refuses it without this karg. Needs a TTY for sudo: run it yourself.
if ! grep -qw 'acpi_enforce_resources=lax' /proc/cmdline; then
  echo "RAM RGB: run this in your own terminal, then reboot:"
  echo "  sudo rpm-ostree kargs --append-if-missing=acpi_enforce_resources=lax"
fi

echo "On/off:  ~/scripts/rgbctl on|off|status (or the RGB row of the Services widget; state persists across reboots)"
echo "42-rgb complete"
