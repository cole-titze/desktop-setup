#!/usr/bin/env bash
set -euo pipefail

echo "==> Allowing Sunshine through the macOS firewall"

# The Homebrew build is ad-hoc signed, so the firewall doesn't trust it and
# silently blocks Moonlight/Moonbeam until someone answers the "Allow incoming
# connections?" prompt on the Mac's screen. Allow it up front instead.
# The rule is per binary path, which changes with every `brew upgrade sunshine`:
# rerun this step after upgrading.
FW=/usr/libexec/ApplicationFirewall/socketfilterfw
BIN="$(readlink -f "$(brew --prefix)/opt/sunshine/bin/sunshine")"

if [[ "$("$FW" --getglobalstate)" != *"enabled"* ]]; then
  echo "Firewall is off; nothing to do."
else
  sudo "$FW" --add "$BIN"
  sudo "$FW" --unblockapp "$BIN"
fi

echo "12-sunshine-firewall complete"
