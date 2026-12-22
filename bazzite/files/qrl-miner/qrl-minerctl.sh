#!/usr/bin/env bash
# Control the QRL miner (rootless Quadlet qrl-miner.service).
# Installed to ~/scripts/qrl-minerctl by step 40.
#
#   qrl-minerctl status   JSON for the desktop widget
#   qrl-minerctl on       allow mining (waits until nothing below needs the machine)
#   qrl-minerctl off      stop mining and keep it off, across reboots
#   qrl-minerctl toggle   on <-> off
#   qrl-minerctl busy     print why mining should pause right now (exit 1 if it shouldn't)
#   qrl-minerctl watch    loop run by qrl-miner-gamewatch.service
#
# The watcher pauses the miner while any of these is true, and resumes it once
# all have been clear for RESUME_AFTER seconds:
#   game       a Steam game is running
#   sunshine   Sunshine is starting, or started less than SUNSHINE_GRACE ago (after a
#              reboot or a hang restart, a connect usually follows within seconds)
#   moonlight  a Moonlight client started talking to Sunshine within the last
#              IDLE_CLIENT_MAX seconds, or a stream ended / Sunshine (re)started that
#              recently (a failed connect makes Sunshine restart, and a retry follows). Moonlight polls
#              constantly while open (desktop Moonlight even when minimised), so a client
#              that just sits there stops counting after 3 min; if it then connects while
#              the miner runs, the hang backstop below heals Sunshine (~25 s, retry works).
#   streaming  an NVENC encoder session is open (Sunshine stream, or any other encoder)
# Sunshine's XDG-portal screen capture hangs forever if it is set up while the
# miner is running (both at Sunshine startup and on every client connect), so the
# miner must already be stopped by the time a client taps Connect. As a backstop,
# the watcher detects a hung Sunshine and restarts it with the miner stopped.
set -euo pipefail

UNIT=qrl-miner.service
FLAG="$HOME/.config/qrl-miner/disabled"   # off switch (ConditionPathExists in the Quadlet)
RUNDIR="${XDG_RUNTIME_DIR:-/run/user/$UID}"
MARKER="$RUNDIR/qrl-miner-paused-by-watcher"
BUSY_FILE="$RUNDIR/qrl-miner-busy"         # watcher's current pause reason, for status/on
WATCH_UNIT=qrl-miner-gamewatch.service
API=http://127.0.0.1:18088/2/summary
ENV_FILE="$HOME/.config/qrl-miner/qrl-miner.env"   # QRL_API_TOKEN for the API (read, never sourced)
POLL=2
# Resume only after nothing has been busy for this long. Covers Steam/SKSE/Proton
# swapping reaper processes mid-launch (~5 s gap seen with Skyrim).
RESUME_AFTER=30

SUNSHINE_UNIT=sunshine-native.service
SUNSHINE_LOG="$HOME/.config/sunshine/sunshine.log"
SUNSHINE_HTTP_PORT=47989
SUNSHINE_TCP_PORTS='47984|47989|48010'
SUNSHINE_HANG_SECS=8           # log stuck on the portal-token line this long = hung (healthy: <1 s)
SUNSHINE_GRACE=180             # keep mining paused this long after Sunshine (re)starts
SUNSHINE_HEAL_INTERVAL=300     # at most one automatic Sunshine restart per 5 min
IDLE_CLIENT_MAX=180            # a polling client counts as "about to connect" for 3 min
QRL_GUARD_SUNSHINE="${QRL_GUARD_SUNSHINE:-1}"   # 0 disables the Sunshine pause rules (for testing the backstop)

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

sunshine_state() { systemctl --user is-active "$SUNSHINE_UNIT" 2>/dev/null || true; }

# Seconds since the Sunshine unit last became active (from systemd, so it survives
# watcher restarts); a large number if unknown.
sunshine_age() {
  local enter up
  enter=$(systemctl --user show -P ActiveEnterTimestampMonotonic "$SUNSHINE_UNIT" 2>/dev/null || echo 0)
  [[ "$enter" =~ ^[0-9]+$ && "$enter" -gt 0 ]] || { echo 999999; return; }
  up=$(cut -d' ' -f1 /proc/uptime); up=${up%.*}
  echo $(( up - enter / 1000000 ))
}

sunshine_listening() { ss -Htln "sport = :$SUNSHINE_HTTP_PORT" 2>/dev/null | grep -q .; }

# Client addresses with any non-loopback TCP entry on Sunshine's ports. TIME-WAIT
# lingers ~60 s, so a listed client made contact within the last minute.
moonlight_peers() {
  ss -Htan 2>/dev/null | awk -v p=":($SUNSHINE_TCP_PORTS)\$" \
    '$1 != "LISTEN" && $4 ~ p && $5 !~ /^(127\.|\[::1\]|\[::ffff:127\.)/ {
       peer = $5; sub(/:[0-9]+$/, "", peer); gsub(/[][]/, "", peer); print peer }' | sort -u
}

nvenc_sessions() {
  command -v nvidia-smi >/dev/null 2>&1 || { echo 0; return; }
  nvidia-smi --query-gpu=encoder.stats.sessionCount --format=csv,noheader 2>/dev/null \
    | awk '{s += $1} END {print s + 0}'
}

# Steam's Vulkan shader processing (fossilize_replay; the kernel's 15-char comm).
# After a game it can run for many minutes with ~450 MB per process: mining then
# slows it down, and its memory use leaves too few 2 MiB blocks for the huge pages.
shaders_running() { pgrep -x fossilize_repla >/dev/null 2>&1; }

# Watcher state for the moonlight rule (only meaningful inside `watch`).
declare -A PEER_FIRST_SEEN=()
LAST_ACTIVITY=0
BUSY_REASON=""

# Sets BUSY_REASON to the first reason mining should pause now ("" and return 1 if none).
# Stateful (moonlight rule): call directly once per watcher poll, never in $(...),
# or the per-client state is lost with the subshell.
compute_busy() {
  local appid ss_state now peer present=() streams
  now=$(date +%s); BUSY_REASON=""
  if appid=$(game_appid); then BUSY_REASON="game:$appid"; return 0; fi
  if shaders_running; then BUSY_REASON=shaders; return 0; fi
  [[ "$QRL_GUARD_SUNSHINE" == 1 ]] || return 1
  ss_state=$(sunshine_state)
  if [[ "$ss_state" == activating ]] || { [[ "$ss_state" == active ]] \
       && { ! sunshine_listening || (( $(sunshine_age) < SUNSHINE_GRACE )); }; }; then
    LAST_ACTIVITY=$now    # someone is probably about to (re)connect: open the grace window
    BUSY_REASON=sunshine; return 0
  fi
  streams=$(nvenc_sessions)
  if (( streams > 0 )); then LAST_ACTIVITY=$now; BUSY_REASON=streaming; return 0; fi
  mapfile -t present < <(moonlight_peers)
  local -A keep=()
  for peer in "${present[@]}"; do
    [[ -n "$peer" ]] || continue
    keep[$peer]=1
    [[ -n "${PEER_FIRST_SEEN[$peer]:-}" ]] || PEER_FIRST_SEEN[$peer]=$now
  done
  for peer in "${!PEER_FIRST_SEEN[@]}"; do [[ -n "${keep[$peer]:-}" ]] || unset "PEER_FIRST_SEEN[$peer]"; done
  for peer in "${!PEER_FIRST_SEEN[@]}"; do
    if (( now - PEER_FIRST_SEEN[$peer] < IDLE_CLIENT_MAX || now - LAST_ACTIVITY < IDLE_CLIENT_MAX )); then
      BUSY_REASON=moonlight; return 0
    fi
  done
  return 1
}

# The watcher's current reason (from its state file), for status/on. If the
# watcher isn't running, falls back to the stateless rules (no moonlight rule).
busy_reason() {
  local r
  if systemctl --user is-active --quiet "$WATCH_UNIT" && [[ -f "$BUSY_FILE" ]] \
     && (( $(date +%s) - $(stat -c %Y "$BUSY_FILE") < 10 )); then
    r=$(<"$BUSY_FILE")
    [[ -n "$r" ]] && { echo "$r"; return 0; } || return 1
  fi
  local appid
  if appid=$(game_appid); then echo "game:$appid"; return 0; fi
  if shaders_running; then echo shaders; return 0; fi
  if (( $(nvenc_sessions) > 0 )); then echo streaming; return 0; fi
  return 1
}

# Sunshine hangs on its last log line "Loaded portal restore token from disk".
# A healthy log never stays on that line (the capture session finishes in <1 s).
sunshine_hung() {
  [[ "$(sunshine_state)" == active && -f "$SUNSHINE_LOG" ]] || return 1
  tail -n 1 "$SUNSHINE_LOG" | grep -q 'Loaded portal restore token from disk' || return 1
  (( $(date +%s) - $(stat -c %Y "$SUNSHINE_LOG") >= SUNSHINE_HANG_SECS ))
}

is_active() { systemctl --user is-active --quiet "$UNIT"; }

# Give the huge pages (2.5 GiB) to a game. The Quadlet takes them back when the
# miner starts, often only partly (memory is fragmented after a big game; then
# qrl-miner-reboot restores them). Non-blocking, and harmless without step 40's
# polkit rule (it just fails).
release_hugepages() { systemctl start --no-block qrl-hugepages@release.service 2>/dev/null || true; }

# Only a game (local, or streamed: an NVENC session) needs the memory. Pauses for
# Steam shader processing (also after every boot), Sunshine starting or an idle
# Moonlight client keep the pages, or each one would cost a reboot to get back.
wants_hugepages() { [[ $1 == game:* || $1 == streaming ]]; }
hugepages_held() { (( $(awk '/^HugePages_Total/ {print $2}' /proc/meminfo) > 0 )); }

cmd_on() {
  rm -f "$FLAG"
  if busy_reason >/dev/null; then
    touch "$MARKER"            # the watcher starts it once things are clear
  else
    systemctl --user start "$UNIT"
  fi
}

cmd_off() {
  mkdir -p "$(dirname "$FLAG")"
  touch "$FLAG"
  rm -f "$MARKER"
  systemctl --user stop "$UNIT"
  release_hugepages
}

cmd_toggle() { if [[ -e "$FLAG" ]]; then cmd_on; else cmd_off; fi; }

cmd_watch() {
  local last_busy=0 last_heal=0 now
  while true; do
    now=$(date +%s)

    # Backstop: a hung Sunshine never recovers by itself, even once the miner stops.
    if sunshine_hung && (( now - last_heal >= SUNSHINE_HEAL_INTERVAL )); then
      last_heal=$now
      echo "Sunshine hung on portal capture: stopping miner and restarting Sunshine"
      if is_active; then touch "$MARKER"; systemctl --user stop "$UNIT" || true; fi
      last_busy=$now
      systemctl --user reset-failed "$SUNSHINE_UNIT" 2>/dev/null || true
      systemctl --user restart --no-block "$SUNSHINE_UNIT" || true
    fi

    if [[ ! -e "$FLAG" ]]; then
      if compute_busy; then
        echo "$BUSY_REASON" > "$BUSY_FILE"
        last_busy=$now
        if is_active; then
          echo "Busy ($BUSY_REASON): pausing miner"
          touch "$MARKER"
          systemctl --user stop "$UNIT" || true
        fi
        # Also when a pause for something else turns into a game.
        if wants_hugepages "$BUSY_REASON" && ! is_active && hugepages_held; then
          echo "Busy ($BUSY_REASON): giving the huge pages to it"
          release_hugepages
        fi
      else
        : > "$BUSY_FILE"
        if [[ -e "$MARKER" ]] && (( now - last_busy >= RESUME_AFTER )); then
          echo "Nothing busy for ${RESUME_AFTER}s: resuming miner"
          rm -f "$MARKER"
          systemctl --user start "$UNIT" || true
        fi
      fi
    fi
    sleep "$POLL"
  done
}

cmd_busy() { busy_reason; }

cmd_status() {
  local state reason="" summary=""
  reason=$(busy_reason) || reason=""
  if [[ -e "$FLAG" ]]; then
    state=off
  elif is_active; then
    local token
    token=$(sed -n 's/^QRL_API_TOKEN=//p' "$ENV_FILE" 2>/dev/null | tail -n 1)
    # Header from stdin, so the token never shows in ps. No token = no header:
    # XMRig rejects any Authorization header when it has no token configured.
    summary=$( { [[ -n "$token" ]] && printf 'Authorization: Bearer %s\n' "$token"; } \
      | curl -sf --max-time 2 -H @- "$API" || true)
    state=mining
  elif [[ -e "$MARKER" ]]; then
    state=paused
  else
    state=stopped
  fi
  STATE="$state" REASON="$reason" SUMMARY="$summary" python3 -I -c '
import json, os
s = os.environ["SUMMARY"]
d = json.loads(s) if s else {}
hr = (d.get("hashrate") or {}).get("total") or [None, None, None]
conn = d.get("connection") or {}
state = os.environ["STATE"]
if state == "mining" and hr[0] is None:
    state = "starting"
reason = os.environ["REASON"] or None
game = reason.split(":", 1)[1] if reason and reason.startswith("game:") else None
print(json.dumps({
    "state": state,
    "reason": reason.split(":", 1)[0] if reason else None,
    "game": game,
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
  busy)   cmd_busy ;;
  watch)  cmd_watch ;;
  *) echo "usage: $(basename "$0") status|on|off|toggle|busy|watch" >&2; exit 2 ;;
esac
