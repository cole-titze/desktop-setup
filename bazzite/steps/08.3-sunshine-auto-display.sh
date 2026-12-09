#!/usr/bin/env bash
set -euo pipefail

echo "==> Sunshine: switch to the iPad/iPhone virtual display automatically on stream start"

APP_ID="dev.lizardbyte.app.Sunshine"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONF_DIR="$HOME/.var/app/$APP_ID/config/sunshine"
CONF="$CONF_DIR/sunshine.conf"
HELPER="$HOME/scripts/sunshine-display"

if ! flatpak info "$APP_ID" >/dev/null 2>&1; then
  echo "Sunshine flatpak ($APP_ID) not installed — install it via Bazzite Portal first. Skipping."
  exit 0
fi
for s in resolution-toggle.sh iphone-resolution-toggle.sh; do
  [[ -x "$HOME/scripts/$s" ]] || { echo "~/scripts/$s missing — run steps 05 and 07 first."; exit 1; }
done

mkdir -p "$HOME/scripts" "$CONF_DIR"
install -m 0755 "$ROOT_DIR/files/sunshine/sunshine-display.sh" "$HELPER"

# Sunshine is sandboxed: the hook runs the helper on the host. sh -c expands
# the client size Sunshine puts in the prep command's environment.
PREP="[{\"do\":\"sh -c \\\"flatpak-spawn --host $HELPER do \${SUNSHINE_CLIENT_WIDTH} \${SUNSHINE_CLIENT_HEIGHT}\\\"\",\"undo\":\"flatpak-spawn --host $HELPER undo\",\"elevated\":false}]"

set_key() {  # set_key KEY VALUE: replace the line if present, else append
  local key="$1" val="$2" tmp
  tmp=$(mktemp)
  if [[ -f "$CONF" ]]; then
    # values via ENVIRON: awk -v would eat the JSON's backslashes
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

[[ -f "$CONF" ]] && cp "$CONF" "$CONF.bak"
# Probe/capture DP-2 by default; with only DP-3 enabled (iPhone) Sunshine
# falls back to the one stream the portal offers.
set_key output_name DP-2
set_key global_prep_cmd "$PREP"

echo "08.3-sunshine-auto-display complete"
echo "Restart Sunshine to load the hook: ~/scripts/sunshinectl restart"
echo "Log: journalctl --user -t sunshine-display -f"
