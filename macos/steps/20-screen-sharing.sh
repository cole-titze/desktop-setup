#!/usr/bin/env bash
set -euo pipefail

echo "==> Screen Sharing (for unlocking the Mac remotely)"

# Sunshine runs inside the logged-in session, so it can't show or type into
# the lock screen. Apple's Screen Sharing (VNC, port 5900) can, and Moonbeam
# connects to it as a VNC host: unlock there, then start the Sunshine stream.
if nc -z localhost 5900 >/dev/null 2>&1; then
  echo "Screen Sharing is already on."
else
  cat <<'MSG'
Turn on System Settings > General > Sharing > Screen Sharing, and allow
only your own user. macOS doesn't allow enabling it from a script.
Opening Sharing settings...
MSG
  open "x-apple.systempreferences:com.apple.Sharing-Settings.extension"
fi

echo "20-screen-sharing complete"
