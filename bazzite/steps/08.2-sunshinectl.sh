#!/usr/bin/env bash
set -euo pipefail

echo "==> Installing sunshinectl (Sunshine status/restart, used by the Services widget)"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

mkdir -p "$HOME/scripts"
install -m 0755 "$ROOT_DIR/files/sunshine/sunshinectl.sh" "$HOME/scripts/sunshinectl"

echo "Status: ~/scripts/sunshinectl status   (on|off|restart)"
echo "08.2-sunshinectl complete"
