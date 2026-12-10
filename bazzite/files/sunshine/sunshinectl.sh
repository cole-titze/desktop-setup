#!/usr/bin/env bash
# Status and on/off/restart for Sunshine (native build, user unit; step 08.0). Installed to
# ~/scripts/sunshinectl by step 08.2; polled by the Services widget (step 41).
#   status   JSON: {"state": streaming|connected|ready|starting|hung|off|failed, "clients": N}
#            streaming = NVENC encoder session open; connected = a Moonlight client
#            is talking to it (Moonlight polls while open, even idle); hung = the
#            known portal-token hang of the old flatpak (portal capture; the
#            native build captures through KWin and never logs that line)
#   on|off|restart   start/stop/restart now (doesn't change starting at login)
set -euo pipefail
UNIT=sunshine-native.service
LOG="$HOME/.config/sunshine/sunshine.log"
HTTP_PORT=47989
TCP_PORTS='47984|47989|48010'

# Same checks as qrl-minerctl's moonlight_peers / nvenc_sessions (keep in step).
# TIME-WAIT lingers ~60 s, so a client counts for a minute after it goes quiet.
clients() {
  ss -Htan 2>/dev/null | awk -v p=":($TCP_PORTS)\$" \
    '$1 != "LISTEN" && $4 ~ p && $5 !~ /^(127\.|\[::1\]|\[::ffff:127\.)/ {
       peer = $5; sub(/:[0-9]+$/, "", peer); gsub(/[][]/, "", peer); print peer }' | sort -u | wc -l
}
nvenc() {
  command -v nvidia-smi >/dev/null 2>&1 || { echo 0; return; }
  nvidia-smi --query-gpu=encoder.stats.sessionCount --format=csv,noheader 2>/dev/null \
    | awk '{s += $1} END {print s + 0}'
}
hung() {
  [[ -f "$LOG" ]] || return 1
  tail -n 1 "$LOG" | grep -q 'Loaded portal restore token from disk' || return 1
  (( $(date +%s) - $(stat -c %Y "$LOG") >= 8 ))
}

status() {
  local active state n=0 enc
  active=$(systemctl --user is-active "$UNIT" 2>/dev/null || true)
  case "$active" in
    active)
      n=$(clients); enc=$(nvenc)
      if hung; then state=hung
      elif ! ss -Htln "sport = :$HTTP_PORT" 2>/dev/null | grep -q .; then state=starting
      elif (( ${enc:-0} > 0 )); then state=streaming
      elif (( n > 0 )); then state=connected
      else state=ready; fi ;;
    activating|reloading) state=starting ;;
    failed) state=failed ;;
    *) state=off ;;
  esac
  printf '{"state":"%s","clients":%s}\n' "$state" "$n"
}

case "${1:-status}" in
  status)  status ;;
  on)      systemctl --user reset-failed "$UNIT" 2>/dev/null || true; systemctl --user start --no-block "$UNIT" ;;
  off)     systemctl --user stop "$UNIT" ;;
  restart) systemctl --user reset-failed "$UNIT" 2>/dev/null || true; systemctl --user restart --no-block "$UNIT" ;;
  *) echo "usage: $(basename "$0") status|on|off|restart" >&2; exit 2 ;;
esac
