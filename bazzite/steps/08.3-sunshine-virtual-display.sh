#!/usr/bin/env bash
set -euo pipefail

echo "==> Sunshine: stream a virtual display at the client's exact size"

# Any client, any size or orientation: the patched Sunshine (step 08.0) asks
# KWin for a virtual output at the client's resolution when a stream starts
# and drops it when the stream ends; ~/scripts/sunshine-virtual-display sets
# its scale and makes it the only enabled output. Replaced the fixed DP-2/DP-3
# EDID displays, their toggle scripts and ~/scripts/sunshine-display (12-09).
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONF_DIR="$HOME/.config/sunshine"
CONF="$CONF_DIR/sunshine.conf"
HOOK="$HOME/scripts/sunshine-virtual-display"

if [[ ! -x "$HOME/.local/opt/sunshine/bin/sunshine" ]]; then
  echo "Native Sunshine not installed — run step 08.0 first."
  exit 1
fi

mkdir -p "$HOME/scripts" "$CONF_DIR"
install -m 0755 "$ROOT_DIR/files/sunshine/sunshine-virtual-display.sh" "$HOOK"
# The old prep-cmd helper, its idle watcher and the EDID display toggles are gone.
systemctl --user stop sunshine-display-idle 2>/dev/null || true
rm -f "$HOME/scripts/sunshine-display" \
  "$HOME/scripts/resolution-toggle.sh" "$HOME/scripts/iphone-resolution-toggle.sh" \
  "$HOME/Desktop/resolution-toggle.desktop" "$HOME/Desktop/iphone-resolution-toggle.desktop"

set_key() {  # set_key KEY VALUE: replace the line if present, else append
  local key="$1" val="$2" tmp
  tmp=$(mktemp)
  if [[ -f "$CONF" ]]; then
    K="$key" V="$val" awk '
      BEGIN { k = ENVIRON["K"]; v = ENVIRON["V"] }
      $0 ~ "^[[:space:]]*" k "[[:space:]]*=" { if (!done) print k " = " v; done = 1; next }
      { print }
      END { if (!done) print k " = " v }' "$CONF" > "$tmp"
  else
    printf '%s = %s\n' "$key" "$val" > "$tmp"
  fi
  cat "$tmp" > "$CONF.new"; rm -f "$tmp"; mv "$CONF.new" "$CONF"
}
del_key() {  # del_key KEY: drop the line
  [[ -f "$CONF" ]] || return 0
  K="$1" awk 'BEGIN { k = ENVIRON["K"] } $0 !~ "^[[:space:]]*" k "[[:space:]]*=" { print }' "$CONF" > "$CONF.new"
  mv "$CONF.new" "$CONF"
}

[[ -f "$CONF" ]] && cp "$CONF" "$CONF.bak"
set_key capture kwin
set_key kwin_virtual_output enabled
set_key kwin_virtual_output_cmd "$(realpath "$HOOK")"
# Always a virtual DualSense: "auto" made Moonbeam's PlayStation controller an
# Xbox pad (Steam showed Xbox prompts; no gyro, touchpad or light bar).
set_key gamepad ds5
# Leftovers from the flatpak/EDID setup: a fixed output and the prep-cmd hook.
del_key output_name
del_key global_prep_cmd

echo "08.3-sunshine-virtual-display complete"
echo "Restart Sunshine to load it: ~/scripts/sunshinectl restart"
echo "Log: journalctl --user -t sunshine-virtual-display -f"
