#!/usr/bin/env bash
# Kills the app that owns a window right away (SIGKILL, unsaved work is lost).
# Called by the dock's "Force Quit" menu item with the window's process ID.
#   force-quit [--confirm NAME] PID...    --confirm asks first, in a dialog
# Steam games: the whole game is killed (launcher, Wine, anti-cheat), not just
# the process with the window, so Steam stops showing it as running.
set -uo pipefail

name=
if [[ "${1:-}" == --confirm ]]; then
  name=${2:-this app}
  shift $(( $# > 1 ? 2 : 1 ))
fi
(( $# )) || { echo "usage: force-quit [--confirm NAME] PID..." >&2; exit 2; }

ppid_of() { ps -o ppid= -p "$1" 2>/dev/null | tr -d ' '; }
comm_of() { cat "/proc/$1/comm" 2>/dev/null; }

descendants() {
  local c
  for c in $(pgrep -P "$1"); do echo "$c"; descendants "$c"; done
}

# The Steam "reaper" above PID. Every process of a game stays under it, even
# daemons such as wineserver.
game_root() {
  local p=$1
  while [[ -n "$p" ]] && (( p > 1 )); do
    if [[ "$(comm_of "$p")" == reaper ]] && tr '\0' ' ' < "/proc/$p/cmdline" | grep -q ' SteamLaunch '; then
      echo "$p"; return
    fi
    p=$(ppid_of "$p")
  done
}

# Start times tell whether a PID still is the same process after the dialog.
started() { ps -o lstart= -p "$1" 2>/dev/null; }

if [[ -n "$name" ]]; then
  declare -A before
  for pid in "$@"; do before[$pid]=$(started "$pid"); done
  kdialog --title "Force Quit" --icon process-stop \
    --warningcontinuecancel "Force quit $name? Anything you haven't saved will be lost." \
    --continue-label "Force Quit" --cancel-label "Cancel" || exit 0
  same=()
  for pid in "$@"; do
    [[ -n "${before[$pid]}" && "$(started "$pid")" == "${before[$pid]}" ]] && same+=("$pid")
  done
  (( ${#same[@]} )) || exit 0                  # it closed in the meantime
  set -- "${same[@]}"
fi

rc=0
for pid in "$@"; do
  if ! [[ "$pid" =~ ^[0-9]+$ ]] || (( pid <= 1 )); then
    echo "force-quit: bad PID '$pid'" >&2; rc=1; continue
  fi
  [[ -d "/proc/$pid" ]] || continue            # already gone
  case "$(comm_of "$pid")" in
    plasmashell|kwin_wayland|kwin_x11|systemd)
      echo "force-quit: refusing to kill $(comm_of "$pid")" >&2; rc=1; continue ;;
  esac

  root=$(game_root "$pid")
  if [[ -n "$root" ]]; then
    # Repeat: killing a parent can leave children that were just started.
    for _ in {1..20}; do
      kids=$(descendants "$root")
      [[ -n "$kids" ]] || break
      # shellcheck disable=SC2086
      kill -KILL $kids 2>/dev/null
      sleep 0.2
    done
    # The reaper exits by itself once its children are gone.
    [[ -d "/proc/$root" ]] && sleep 0.5 && kill -KILL "$root" 2>/dev/null
    logger -t force-quit "killed Steam game (reaper $root, window PID $pid)"
  else
    logger -t force-quit "killing $(comm_of "$pid") ($pid)"
    kill -KILL "$pid" || rc=1
  fi
done
exit $rc
