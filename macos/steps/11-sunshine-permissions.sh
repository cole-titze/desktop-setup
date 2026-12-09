#!/usr/bin/env bash
set -euo pipefail

echo "==> Sunshine privacy permissions"

# macOS doesn't allow granting these from a script. Open each pane so the
# user can switch Sunshine on (it appears after its first launch).
cat <<'MSG'
Grant Sunshine itself (not Terminal) these in System Settings:
  - Screen & System Audio Recording  (video; add it under BOTH the screen list
                                      and "System Audio Recording Only", or
                                      the stream has no audio)
  - Accessibility                    (mouse and keyboard input)
  - Microphone                       (asked on first start)
Terminal and Python keep Documents-only access: don't give Terminal
Screen Recording, Accessibility or Full Disk Access.
Opening the panes now...
MSG

open "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"

echo "If Sunshine isn't listed, use + and add /Applications/Sunshine.app (dragging it in from Finder works too)."
echo "After granting, restart it: pkill -x Sunshine; open -a Sunshine"
echo "11-sunshine-permissions complete"
