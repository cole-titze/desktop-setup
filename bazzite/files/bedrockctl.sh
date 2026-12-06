#!/usr/bin/env bash
# Status and start/stop for the Minecraft Bedrock server (system unit bedrock.service).
# Installed to ~/scripts/bedrockctl by step 23; polled by the Services widget (step 41).
#   status    JSON: {"state": running|starting|stopped|failed, "players": N}
#   on|off    start/stop (no password: polkit rule 50-bedrock-control.rules from step 23).
#             Stopping triggers the backup drop-in; boot-time start is left enabled.
set -euo pipefail
UNIT=bedrock.service

status() {
  local active state=stopped players=null inv log
  active=$(systemctl is-active "$UNIT" 2>/dev/null || true)
  case "$active" in
    active)
      inv=$(systemctl show -P InvocationID "$UNIT")
      # Server log of this run only (SYSLOG_IDENTIFIER skips podman's duplicate copy).
      # Readable without sudo for wheel members. The server no longer answers the
      # RakNet status ping (NetherNet only), so players are counted from the log.
      log=$(journalctl -q -o cat --no-pager -u "$UNIT" SYSLOG_IDENTIFIER=bedrock \
              _SYSTEMD_INVOCATION_ID="$inv" 2>/dev/null \
            | grep -aE 'Server started\.|Player connected:|Player disconnected:' || true)
      if grep -q 'Server started\.' <<<"$log"; then
        state=running
        local c d
        c=$(grep -c 'Player connected:' <<<"$log" || true)
        d=$(grep -c 'Player disconnected:' <<<"$log" || true)
        players=$(( c > d ? c - d : 0 ))
      else
        state=starting
      fi ;;
    activating|reloading) state=starting ;;
    failed) state=failed ;;
  esac
  printf '{"state":"%s","players":%s}\n' "$state" "$players"
}

case "${1:-status}" in
  status) status ;;
  on)     systemctl start --no-ask-password "$UNIT" ;;
  off)    systemctl stop --no-ask-password "$UNIT" ;;
  *) echo "usage: $(basename "$0") status|on|off" >&2; exit 2 ;;
esac
