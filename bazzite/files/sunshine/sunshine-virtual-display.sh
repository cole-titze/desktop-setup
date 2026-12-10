#!/usr/bin/env bash
# Layout hook for the patched native Sunshine (kwin_virtual_output_cmd, set by
# step 08.3). Sunshine creates a KWin virtual output at the client's exact size
# when capture starts, then runs this before capturing:
#   sunshine-virtual-display OUTPUT WIDTH HEIGHT SCALE
# It sets the scale (KWin ignores the one Sunshine requests and picks 2), makes
# the virtual output primary, turns every other output off, and waits until
# KWin has applied that, so Sunshine reads the final geometry for absolute
# mouse/touch. Nothing to undo for the layout: the output exists only while the
# stream is open, and when it goes KWin restores the saved physical layout.
# Also syncs Skyrim/Fallout 4's iSize to the stream (SKSE/F4SE skip the
# launcher's resolution picker, see resolution-toggle.sh) and starts a
# transient unit that puts DP-1's 2560x1440 back once the output is gone:
#   sunshine-virtual-display restore-watch OUTPUT
# Never exits non-zero. Log: journalctl --user -t sunshine-virtual-display
set -uo pipefail
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
export WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-$(basename "$(ls -d "$XDG_RUNTIME_DIR"/wayland-[0-9] 2>/dev/null | head -n1)")}"

PHYSICAL_GAME_SIZE=(2560 1440)  # DP-1 native
WATCH_UNIT=sunshine-virtual-restore
GAME_INIS=(
  "$HOME/.local/share/Steam/steamapps/compatdata/489830/pfx/drive_c/users/steamuser/Documents/My Games/Skyrim Special Edition/SkyrimPrefs.ini"
  "$HOME/.local/share/Steam/steamapps/compatdata/377160/pfx/drive_c/users/steamuser/Documents/My Games/Fallout4/Fallout4Prefs.ini"
)

log() { logger -t sunshine-virtual-display -- "$*" 2>/dev/null || true; echo "$*"; }

set_game_resolution() {
  local ini
  for ini in "${GAME_INIS[@]}"; do
    [[ -f "$ini" ]] && sed -i -E "s/^iSize W=.*/iSize W=$1/; s/^iSize H=.*/iSize H=$2/" "$ini"
  done
}

# "name enabled scale", one line per output
outputs() {
  kscreen-doctor -j 2>/dev/null | python3 -c '
import json, sys
for o in json.load(sys.stdin)["outputs"]:
    print(o["name"], int(o.get("enabled", True)), o["scale"])'
}

if [[ "${1:-}" == restore-watch ]]; then
  out=${2:?output}
  while outputs | awk -v o="$out" '$1 == o {f = 1} END {exit !f}'; do sleep 5; done
  set_game_resolution "${PHYSICAL_GAME_SIZE[@]}"
  log "$out gone: game resolution back to ${PHYSICAL_GAME_SIZE[0]}x${PHYSICAL_GAME_SIZE[1]}"
  exit 0
fi

out=${1:?usage: sunshine-virtual-display OUTPUT WIDTH HEIGHT SCALE | restore-watch OUTPUT}
w=${2:-0} h=${3:-0} scale=${4:-1}
[[ $scale =~ ^[0-9]+([.][0-9]+)?$ ]] || scale=1

args=("output.$out.scale.$scale" "output.$out.priority.1")
while read -r name en _; do
  [[ $name != "$out" && $en == 1 ]] && args+=("output.$name.disable")
done < <(outputs)
log "$out ${w}x${h} at scale $scale: ${args[*]}"
kscreen-doctor "${args[@]}" >/dev/null 2>&1 || log "kscreen-doctor failed"

if [[ $w =~ ^[0-9]+$ && $h =~ ^[0-9]+$ && $w -gt 0 && $h -gt 0 ]]; then
  set_game_resolution "$w" "$h"
  systemctl --user stop "$WATCH_UNIT" 2>/dev/null || true
  systemd-run --user --quiet --collect --unit="$WATCH_UNIT" \
    "$(readlink -f "$0")" restore-watch "$out" >/dev/null 2>&1 \
    || log "couldn't start the game-resolution restore watcher"
fi

for _ in $(seq 1 20); do
  state=$(outputs | awk '$2 == 1')
  # settled: only the virtual output enabled, at the wanted scale
  if awk -v o="$out" -v s="$scale" '{n++} $1 == o && $3 + 0 == s + 0 {f = 1} END {exit !(f && n == 1)}' <<<"$state"; then
    sleep 0.5
    exit 0
  fi
  sleep 0.25
done
log "layout didn't settle: $(tr '\n' ' ' <<<"$state")"
exit 0
