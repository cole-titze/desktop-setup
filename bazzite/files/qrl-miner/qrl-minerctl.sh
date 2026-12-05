#!/usr/bin/env bash
# Control the QRL miner (rootless Quadlet qrl-miner.service).
# Installed to ~/scripts/qrl-minerctl by step 40.
#
#   qrl-minerctl status   JSON for the desktop widget
#   qrl-minerctl on       allow mining (waits for any running Steam game to exit)
#   qrl-minerctl off      stop mining and keep it off, across reboots
#   qrl-minerctl toggle   on <-> off
#   qrl-minerctl watch    loop run by qrl-miner-gamewatch.service: stop the miner
#                         while a Steam game runs, start it again afterwards
set -euo pipefail

UNIT=qrl-miner.service
FLAG="$HOME/.config/qrl-miner/disabled"   # off switch (ConditionPathExists in the Quadlet)
MARKER="${XDG_RUNTIME_DIR:-/run/user/$UID}/qrl-miner-paused-by-game"
API=http://127.0.0.1:18088/2/summary
POLL=5
# Resume only after no game has been seen for this long: Steam/SKSE/Proton launches
# can swap reaper processes, leaving a few seconds with none (seen with Skyrim).
RESUME_AFTER=30

# Prints the AppId of a running Steam game, if any. Steam starts every game
# (native and Proton) under `reaper SteamLaunch AppId=<id> ...`.
game_appid() {
  local pid cmd
  for pid in $(pgrep -x reaper 2>/dev/null); do
    cmd=$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null) || continue
    if [[ "$cmd" == *SteamLaunch* ]]; then
      [[ "$cmd" =~ AppId=([0-9]+) ]] && echo "${BASH_REMATCH[1]}" || echo 0
      return 0
    fi
  done
  return 1
}

is_active() { systemctl --user is-active --quiet "$UNIT"; }

cmd_on() {
  rm -f "$FLAG"
  if game_appid >/dev/null; then
    touch "$MARKER"            # the watcher starts it when the game exits
  else
    systemctl --user start "$UNIT"
  fi
}

cmd_off() {
  mkdir -p "$(dirname "$FLAG")"
  touch "$FLAG"
  rm -f "$MARKER"
  systemctl --user stop "$UNIT"
}

cmd_toggle() { if [[ -e "$FLAG" ]]; then cmd_on; else cmd_off; fi; }

cmd_watch() {
  local last_game_seen=0
  while true; do
    if [[ ! -e "$FLAG" ]]; then
      if appid=$(game_appid); then
        last_game_seen=$(date +%s)
        if is_active; then
          echo "Steam game $appid started: pausing miner"
          touch "$MARKER"
          systemctl --user stop "$UNIT" || true
        fi
      elif [[ -e "$MARKER" ]] && (( $(date +%s) - last_game_seen >= RESUME_AFTER )); then
        echo "No Steam game for ${RESUME_AFTER}s: resuming miner"
        rm -f "$MARKER"
        systemctl --user start "$UNIT" || true
      fi
    fi
    sleep "$POLL"
  done
}

cmd_status() {
  local state game="" summary=""
  game=$(game_appid) || game=""
  if [[ -e "$FLAG" ]]; then
    state=off
  elif is_active; then
    summary=$(curl -sf --max-time 2 "$API" || true)
    state=mining
  elif [[ -e "$MARKER" ]]; then
    state=paused
  else
    state=stopped
  fi
  STATE="$state" GAME="$game" SUMMARY="$summary" python3 -I -c '
import json, os
s = os.environ["SUMMARY"]
d = json.loads(s) if s else {}
hr = (d.get("hashrate") or {}).get("total") or [None, None, None]
conn = d.get("connection") or {}
state = os.environ["STATE"]
if state == "mining" and hr[0] is None:
    state = "starting"
print(json.dumps({
    "state": state,
    "game": os.environ["GAME"] or None,
    "hashrate": {"10s": hr[0], "60s": hr[1], "15m": hr[2]},
    "accepted": conn.get("accepted"),
    "rejected": conn.get("rejected"),
    "pool": conn.get("pool"),
    "uptime": d.get("uptime"),
    "hugepages": d.get("hugepages"),
}))'
}

case "${1:-status}" in
  status) cmd_status ;;
  on)     cmd_on ;;
  off)    cmd_off ;;
  toggle) cmd_toggle ;;
  watch)  cmd_watch ;;
  *) echo "usage: $(basename "$0") status|on|off|toggle|watch" >&2; exit 2 ;;
esac
