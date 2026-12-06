#!/usr/bin/env bash
# On/off/status for the claude-rc user service (claude remote-control).
# Installed to ~/scripts/claude-rcctl by step 14.1; polled by the Services widget (step 41).
#   status  JSON: {"state": running|connecting|starting|off|failed, "sessions": N}
#   on|off  enable --now / disable --now (persists across reboots)
set -euo pipefail
UNIT=claude-rc.service

status() {
  local active state sessions=null line
  active=$(systemctl --user is-active "$UNIT" 2>/dev/null || true)
  case "$active" in
    active)
      # The newest status lines it printed since this start say if it reached claude.ai
      line=$(journalctl --user -u "$UNIT" -o cat --no-pager -n 40 \
               _SYSTEMD_INVOCATION_ID="$(systemctl --user show -p InvocationID --value "$UNIT")" 2>/dev/null \
             | grep -aoE 'Connected|Connecting|Reconnecting|Capacity: [0-9]+' || true)
      case "$(grep -E 'Connect' <<<"$line" | tail -1)" in
        Connected) state=running ;;
        *)         state=connecting ;;
      esac
      n=$(grep -oE '[0-9]+$' <<<"$(grep Capacity <<<"$line" | tail -1)" || true)
      [[ -n "$n" ]] && sessions=$n ;;
    activating|reloading) state=starting ;;
    failed) state=failed ;;
    *) if systemctl --user is-enabled -q "$UNIT" 2>/dev/null; then state=starting; else state=off; fi ;;
  esac
  printf '{"state":"%s","sessions":%s}\n' "$state" "$sessions"
}

case "${1:-status}" in
  status) status ;;
  on)     systemctl --user enable --now "$UNIT" ;;
  off)    systemctl --user disable --now "$UNIT" ;;
  toggle) if systemctl --user is-active -q "$UNIT"; then "$0" off; else "$0" on; fi ;;
  *) echo "usage: $(basename "$0") status|on|off|toggle" >&2; exit 2 ;;
esac
