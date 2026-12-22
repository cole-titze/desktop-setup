#!/usr/bin/env bash
# Nightly reboot that gives the QRL miner back its huge pages. Pausing the miner
# frees them for games (qrl-minerctl), but after a big game memory is too
# fragmented to reserve them all again, and XMRig then mines ~40-90% slower.
# Only a reboot fixes that. Run by qrl-miner-reboot.timer (every 15 min); installed to
# ~/scripts/qrl-miner-reboot by step 40.
#   qrl-miner-reboot check   print why it would or wouldn't reboot now
#   qrl-miner-reboot run     reboot if every check passes (asks first, see below)
# Nobody may be using the PC: no game, stream or Moonlight client (now or in the
# last 10 min), no Steam shader processing, no Minecraft players, no SSH session,
# no app blocking shutdown, no OS update in progress. KDE gives no input idle
# time here, so a notification offers Cancel for 10 minutes before rebooting;
# after a Cancel it doesn't ask again for 6 hours.
set -uo pipefail
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
STATE="$HOME/.local/state/qrl-miner"
STAMP="$STATE/last-auto-reboot"
CANCELLED="$STATE/reboot-cancelled"
QUIET_SECS=600                  # no game or stream for this long
MIN_UPTIME=3600
MIN_GAP=$(( 6 * 3600 ))         # between automatic reboots
SNOOZE=$(( 6 * 3600 ))          # after Cancel
WARN_SECS=600
FLAG="$HOME/.config/qrl-miner/disabled"
CONF=/etc/sysctl.d/90-hugepages.conf
SUNSHINE_LOG="$HOME/.config/sunshine/sunshine.log"

log() { logger -t qrl-miner-reboot -- "$*" 2>/dev/null; echo "$*"; }

# Prints the first reason not to reboot; returns 1 when there is none.
blocker() {
  local now want have up t
  now=$(date +%s)
  [[ -e $FLAG ]] && { echo "miner is turned off"; return; }
  want=$(awk -F= '/^ *vm.nr_hugepages/ {gsub(/ /, "", $2); print $2}' "$CONF" 2>/dev/null)
  have=$(awk '/^HugePages_Total/ {print $2}' /proc/meminfo)
  [[ -n $want ]] || { echo "no $CONF"; return; }
  (( have < want )) || { echo "miner has all its huge pages ($have/$want)"; return; }
  up=$(cut -d. -f1 /proc/uptime)
  (( up >= MIN_UPTIME )) || { echo "up only $((up / 60)) min"; return; }
  if [[ -f $STAMP ]] && (( now - $(stat -c %Y "$STAMP") < MIN_GAP )); then
    echo "rebooted automatically less than $((MIN_GAP / 3600)) h ago"; return
  fi
  if [[ -f $CANCELLED ]] && (( now - $(stat -c %Y "$CANCELLED") < SNOOZE )); then
    echo "cancelled less than $((SNOOZE / 3600)) h ago"; return
  fi
  t=$("$HOME/scripts/qrl-minerctl" busy 2>/dev/null) && { echo "busy: $t"; return; }
  if [[ -f $SUNSHINE_LOG ]]; then
    t=$(grep -a 'CLIENT \(DIS\)\?CONNECTED' "$SUNSHINE_LOG" | tail -n1 | grep -oP '^\[\K[0-9-]+ [0-9:]+')
    if [[ -n $t ]] && (( now - $(date -d "$t" +%s) < QUIET_SECS )); then echo "Moonlight used at $t"; return; fi
  fi
  [[ "$("$HOME/scripts/sunshinectl" status 2>/dev/null)" == *'"clients":0'* ]] \
    || ! [[ -x $HOME/scripts/sunshinectl ]] || { echo "Sunshine has a client"; return; }
  # (a test on $t, not on the pipeline: grep stopping early fails it under pipefail)
  t=$(journalctl --user --since "@$((now - QUIET_SECS))" -o cat --no-pager 2>/dev/null \
      | grep -oE 'app-steam-app[0-9]+' | tail -n1)
  [[ -n $t ]] && { echo "Steam game ran in the last $((QUIET_SECS / 60)) min ($t)"; return; }
  t=$("$HOME/scripts/bedrockctl" status 2>/dev/null | grep -oP '"players":\K[0-9]+')
  [[ -n $t && $t -gt 0 ]] && { echo "$t Minecraft player(s) online"; return; }
  ss -Htn state established '( sport = :22 )' 2>/dev/null | grep -q . && { echo "SSH session open"; return; }
  t=$(busctl --json=short call org.freedesktop.login1 /org/freedesktop/login1 \
        org.freedesktop.login1.Manager ListInhibitors 2>/dev/null | python3 -c '
import json, sys
for what, who, why, mode, uid, pid in json.load(sys.stdin)["data"][0]:
    if mode == "block" and "shutdown" in what.split(":"):
        print(who); break')
  [[ -n $t ]] && { echo "$t is blocking shutdown"; return; }
  systemctl is-active -q uupd.service && { echo "OS update (uupd) running"; return; }
  rpm-ostree status --json 2>/dev/null | python3 -c 'import json,sys; sys.exit(0 if json.load(sys.stdin).get("transaction") else 1)' \
    && { echo "rpm-ostree transaction running"; return; }
  return 1
}

case "${1:-check}" in
  check)
    if r=$(blocker); then echo "no reboot: $r"; else echo "would reboot (after a ${WARN_SECS}s warning)"; fi ;;
  run)
    if r=$(blocker); then log "no reboot: $r"; exit 0; fi
    log "rebooting in $((WARN_SECS / 60)) min to restore the miner's huge pages unless cancelled"
    a=$(timeout "$WARN_SECS" notify-send --app-name="QRL miner" --icon=system-reboot --urgency=critical \
          --wait --action=cancel=Cancel "Restarting in $((WARN_SECS / 60)) minutes" \
          "The PC restarts so the QRL miner can mine at full speed again. Save your work, or cancel." 2>/dev/null)
    [[ $a == cancel ]] && { mkdir -p "$STATE"; touch "$CANCELLED"; log "cancelled from the notification: not asking again for $((SNOOZE / 3600)) h"; exit 0; }
    if r=$(blocker); then log "no reboot: $r (changed during the warning)"; exit 0; fi
    mkdir -p "$STATE"; touch "$STAMP"
    log "rebooting now"
    systemctl reboot ;;
  *) echo "usage: qrl-miner-reboot check|run" >&2; exit 2 ;;
esac
