#!/usr/bin/env bash
# Switches the desktop to the right virtual display when a Moonlight stream
# starts, and back when it ends. Installed to ~/scripts/sunshine-display by
# step 08.3; Sunshine's global_prep_cmd runs it on the host through
# flatpak-spawn --host:
#   do WIDTH HEIGHT   stream starting: a 4:3 client = iPad (DP-2), ~2.17:1 = iPhone (DP-3);
#                     any other shape (16:9, 16:10, the MacBook) leaves the layout alone
#   undo              stream ended (app quit): restore the physical monitors
#   idle-watch        run by `do` as a transient user unit: restores after
#                     IDLE_LIMIT s with no NVENC session, for when iOS
#                     backgrounds Moonlight without quitting the app
# Uses the toggle scripts' explicit on/off so the Skyrim/FO4 iSize sync and the
# separate priority call stay in one place. Never exits non-zero: a failing
# `do` would stop Sunshine from launching the app.
set -uo pipefail

# flatpak-spawn --host gives no Wayland session env; kscreen-doctor needs it
# (same lines as the toggle scripts).
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
export WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-$(basename "$(ls -d "$XDG_RUNTIME_DIR"/wayland-[0-9] 2>/dev/null | head -n1)")}"

SCRIPTS="$HOME/scripts"
MODE_FILE="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/sunshine-display-mode"
WATCH_UNIT=sunshine-display-idle
IDLE_LIMIT=${SUNSHINE_DISPLAY_IDLE_LIMIT:-600}  # env overrides are for testing
POLL=${SUNSHINE_DISPLAY_POLL:-30}

log() { logger -t sunshine-display -- "$*" 2>/dev/null || true; echo "$*"; }

toggle_script() {
  case "$1" in
    ipad)   echo "$SCRIPTS/resolution-toggle.sh" ;;
    iphone) echo "$SCRIPTS/iphone-resolution-toggle.sh" ;;
  esac
}

# Same NVENC check as sunshinectl/qrl-minerctl (keep in step).
nvenc() {
  command -v nvidia-smi >/dev/null 2>&1 || { echo 0; return; }
  nvidia-smi --query-gpu=encoder.stats.sessionCount --format=csv,noheader 2>/dev/null \
    | awk '{s += $1} END {print s + 0}'
}

# Sunshine starts its portal capture as soon as `do` exits; if KWin is still
# applying the layout then, the portal hangs (seen 12-08: "Hang detected").
# Wait until only the target output is enabled, then let KWin settle.
wait_for_layout() {
  local want="$1" i on
  for i in $(seq 1 20); do
    on=$(kscreen-doctor -o 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' \
      | awk '/^Output/{n=$3} /^[[:space:]]+enabled/{print n}' | sort | tr '\n' ' ')
    [[ "$on" == "$want " ]] && { sleep "${SUNSHINE_DISPLAY_SETTLE:-2}"; return 0; }
    sleep 0.5
  done
  log "do: layout didn't settle (enabled: $on), continuing"
}

restore() {
  local mode
  mode=$(cat "$MODE_FILE" 2>/dev/null) || { log "restore: nothing to restore"; return 0; }
  rm -f "$MODE_FILE"
  log "restore: leaving $mode mode ($1)"
  "$(toggle_script "$mode")" off
}

case "${1:-}" in
  do)
    w=${2:-0} h=${3:-0} size="${2:-}x${3:-}"
    [[ $w =~ ^[0-9]+$ && $h =~ ^[0-9]+$ && $h -gt 0 ]] || { w=0; h=1; }
    # Match by shape, not exact size: Moonlight asks for the device's own
    # resolution (the iPhone asks 2868x1320, not DP-3's 2796x1290).
    ratio=$(( w * 100 / h ))
    if   (( ratio >= 128 && ratio <= 138 )); then mode=ipad    # 4:3
    elif (( ratio >= 200 && ratio <= 230 )); then mode=iphone  # ~2.17:1
    else log "do: client $size isn't the iPad or iPhone; leaving the layout alone"; exit 0
    fi
    log "do: client $size -> $mode mode"
    systemctl --user stop "$WATCH_UNIT" 2>/dev/null || true
    echo "$mode" > "$MODE_FILE"
    "$(toggle_script "$mode")" on
    if [[ $mode == ipad ]]; then wait_for_layout DP-2; else wait_for_layout DP-3; fi
    systemd-run --user --quiet --collect --unit="$WATCH_UNIT" \
      "$SCRIPTS/sunshine-display" idle-watch >/dev/null 2>&1 \
      || log "do: couldn't start the idle watcher"
    ;;
  undo)
    systemctl --user stop "$WATCH_UNIT" 2>/dev/null || true
    restore "stream ended"
    ;;
  idle-watch)
    last=$(date +%s)
    while [[ -f "$MODE_FILE" ]]; do
      sleep "$POLL"
      now=$(date +%s)
      if (( $(nvenc) > 0 )); then last=$now
      elif (( now - last >= IDLE_LIMIT )); then restore "no stream for $IDLE_LIMIT s"; break
      fi
    done
    ;;
  *) echo "usage: $(basename "$0") do WIDTH HEIGHT | undo | idle-watch" >&2 ;;
esac
exit 0
