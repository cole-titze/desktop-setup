#!/usr/bin/env bash
set -euo pipefail

echo "==> Setting up Claude Code Remote Control (background service)"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$ROOT_DIR/files/claude-rc"

if [[ ! -x "$HOME/.local/bin/claude" ]]; then
  echo "ERROR: Claude Code not found at ~/.local/bin/claude — run 14-claude-code.sh first." >&2
  exit 1
fi

# Remote Control needs a logged-in account and a trusted home folder; the service
# has no terminal to ask on, so both have to happen once in an interactive `claude`.
if [[ ! -s "$HOME/.claude/.credentials.json" ]]; then
  echo "WARNING: not logged in yet. Run 'claude' in a terminal in ~ (log in, trust the folder)," >&2
  echo "         then: systemctl --user restart claude-rc" >&2
fi

mkdir -p "$HOME/scripts" "$HOME/.config/systemd/user"
install -m 0755 "$SRC/claude-rcctl.sh" "$HOME/scripts/claude-rcctl"
install -m 0644 "$SRC/claude-rc.service" "$HOME/.config/systemd/user/claude-rc.service"
systemctl --user daemon-reload
systemctl --user enable claude-rc.service
systemctl --user restart claude-rc.service

# Start at boot even before login
sudo loginctl enable-linger "$USER"

echo "Connect: Claude app -> Code -> pick this computer's session (or claude.ai/code)"
echo "Logs:    journalctl --user -u claude-rc -f"
echo "On/off:  ~/scripts/claude-rcctl on|off|status  (off persists across reboots)"
echo "14.1-claude-remote-control complete"
