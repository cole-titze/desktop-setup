#!/usr/bin/env bash
# On/off/status for the RGB (GPU, motherboard, RAM, Razer mouse, Keychron keyboard)
# through OpenRGB (flatpak).
# Installed to ~/scripts/rgbctl by step 42; polled by the Services widget (step 41).
#   status  JSON: {"state": on|off|failed}  (reads the flag only; never touches hardware)
#   on|off  set the flag and apply it to every device OpenRGB detects
#   apply   re-apply the flag's state (rgb-apply.service runs this at boot: the GPU
#           forgets Direct-mode colors on power-off)
# Off = ~/.config/rgb/off exists. Per device: mode Off if it has one, else Static black,
# else Direct black. On = OpenRGB profile "on" if saved in the GUI, else a color cycle,
# except GPUs get Direct blue: the RTX 4070 Ti Eagle ignores its effect modes.
# The mouse and keyboard sit behind the KVM, so they're missing while it's switched to
# the other computer: that's reported at the end, not treated as a failure.
set -euo pipefail
FLAG="$HOME/.config/rgb/off"
FAIL="${XDG_RUNTIME_DIR:-/tmp}/rgb-failed"
APP=org.openrgb.OpenRGB
PROFILE_DIR="$HOME/.var/app/$APP/config/OpenRGB"

openrgb() { flatpak run --command=openrgb "$APP" --noautoconnect "$@" 2>&1 | { grep -v '^\[' || true; }; }

# One line per device: "<index>|<type>|<mode>|<mode>|..."
devices() {
  openrgb -ld | awk '
    /^[0-9]+: / { idx = $1; sub(":", "", idx) }
    /^  Type:/  { type = $2 }
    /^  Modes:/ {
      line = substr($0, index($0, ":") + 1); out = idx "|" type
      while (match(line, /\x27[^\x27]+\x27|[^ \x27]+/)) {
        m = substr(line, RSTART, RLENGTH); gsub(/[\x27\[\]]/, "", m)
        out = out "|" m; line = substr(line, RSTART + RLENGTH)
      }
      print out
    }'
}

pick() {   # pick <modes...> -- <wanted...>: first wanted mode the device has
  local -a have=() ; while [[ $1 != -- ]]; do have+=("${1,,}"); shift; done; shift
  local w h; for w in "$@"; do for h in "${have[@]}"; do [[ $h == "${w,,}" ]] && { echo "$w"; return; }; done; done
}

# Report the mouse/keyboard if OpenRGB didn't see them (KVM on the other computer)
note_missing() {
  local -a missing=()
  cut -d'|' -f2 <<<"$1" | grep -qx Mouse    || missing+=(mouse)
  cut -d'|' -f2 <<<"$1" | grep -qx Keyboard || missing+=(keyboard)
  case ${#missing[@]} in
    1) echo "rgbctl: ${missing[0]} not detected, skipped (KVM switched to the other computer?)" ;;
    2) echo "rgbctl: mouse and keyboard not detected, skipped (KVM switched to the other computer?)" ;;
  esac
  return 0
}

apply() {
  local want=on; [[ -e "$FLAG" ]] && want=off
  local list="" args=() idx mode i
  for i in 1 2 3 4 5 6; do   # at boot the GPU's I2C buses can appear late
    list=$(devices || true); [[ -n "$list" ]] && break; sleep 10
  done
  if [[ -z "$list" ]]; then touch "$FAIL"; echo "rgbctl: OpenRGB found no devices" >&2; return 1; fi

  if [[ $want == on && -f "$PROFILE_DIR/on.orp" ]]; then
    openrgb -p on >/dev/null && { rm -f "$FAIL"; note_missing "$list"; return; }
  fi
  while IFS='|' read -r idx type rest; do
    IFS='|' read -ra modes <<<"$rest"
    if [[ $want == off ]]; then
      mode=$(pick "${modes[@]}" -- Off Static "Solid Color" Direct)
      case "$mode" in
        Off) args+=(-d "$idx" -m off) ;;
        "") ;;
        *)  args+=(-d "$idx" -m "${mode,,}" -c 000000) ;;
      esac
    elif [[ $type == GPU ]]; then
      args+=(-d "$idx" -m direct -c 0000FF -b 100)
    else
      mode=$(pick "${modes[@]}" -- "Color Cycle" "Spectrum Cycle" Rainbow "Rainbow Wave" "Cycle All" Static Direct)
      case "$mode" in
        Static|Direct) args+=(-d "$idx" -m "${mode,,}" -c 0000FF) ;;
        "") ;;
        *) args+=(-d "$idx" -m "$mode") ;;
      esac
    fi
  done <<<"$list"
  if out=$(openrgb "${args[@]}") && ! grep -q '^Error' <<<"$out"; then rm -f "$FAIL"; note_missing "$list"
  else touch "$FAIL"; echo "$out" >&2; return 1; fi
}

case "${1:-status}" in
  status)
    if [[ -e "$FAIL" ]]; then s=failed; elif [[ -e "$FLAG" ]]; then s=off; else s=on; fi
    printf '{"state":"%s"}\n' "$s" ;;
  off)    mkdir -p "${FLAG%/*}"; touch "$FLAG"; apply ;;
  on)     rm -f "$FLAG"; apply ;;
  toggle) if [[ -e "$FLAG" ]]; then "$0" on; else "$0" off; fi ;;
  apply)  apply ;;
  *) echo "usage: $(basename "$0") status|on|off|toggle|apply" >&2; exit 2 ;;
esac
