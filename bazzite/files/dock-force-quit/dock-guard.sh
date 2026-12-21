#!/usr/bin/env bash
# Runs before plasmashell starts (drop-in from step 43). The patched dock is a
# copy of one Plasma version's QML; after a Plasma update, remove it so the
# stock dock loads. Re-run step 43 to get "Force Quit" back.
PKG="$HOME/.local/share/plasma/plasmoids/org.kde.plasma.icontasks"
[[ -f "$PKG/.plasma-version" ]] || exit 0
now=$(rpm -q --qf '%{VERSION}' plasma-desktop 2>/dev/null)
if [[ "$(cat "$PKG/.plasma-version")" != "$now" ]]; then
  rm -rf "$PKG"
  echo "Plasma is now $now: removed the patched dock (re-run desktop-setup bazzite step 43)"
fi
exit 0
