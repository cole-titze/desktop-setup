#!/usr/bin/env bash
set -euo pipefail

echo "==> Sunshine privacy permissions"

# macOS doesn't allow granting these from a script. Open each pane so the
# user can switch Sunshine on (it appears after its first launch).
cat <<'MSG'
Grant Sunshine (or the Terminal it runs from) these in System Settings:
  - Screen & System Audio Recording  (video and audio capture)
  - Accessibility                    (mouse and keyboard input)
  - Microphone                       (asked on first start)
Opening the panes now...
MSG

open "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"

echo "11-sunshine-permissions complete"
