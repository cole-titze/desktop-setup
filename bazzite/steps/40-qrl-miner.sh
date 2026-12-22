#!/usr/bin/env bash
set -euo pipefail

echo "==> Setting up QRL miner (rootless Podman Quadlet + huge pages)"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$ROOT_DIR/files/qrl-miner"
QUADLET_DIR="$HOME/.config/containers/systemd"
CONF_DIR="$HOME/.config/qrl-miner"
ENV_FILE="$CONF_DIR/qrl-miner.env"
IMAGE="ghcr.io/cole-titze/containers/qrl-miner:latest"

if ! command -v podman >/dev/null 2>&1; then
  echo "ERROR: Podman not found. It should be pre-installed on Bazzite." >&2
  exit 1
fi

# 1. Huge pages (persistent sysctl + apply now)
sudo install -m 0644 "$SRC/90-hugepages.conf" /etc/sysctl.d/90-hugepages.conf
sudo sysctl -q -p /etc/sysctl.d/90-hugepages.conf
want=$(awk '{print $3}' "$SRC/90-hugepages.conf" | tail -1)
have=$(awk '/HugePages_Total/ {print $2}' /proc/meminfo)
echo "Huge pages reserved: $have / $want"
if (( have < want )); then
  echo "WARNING: memory is too fragmented to reserve all huge pages now; they will be reserved at next boot." >&2
fi

# Free the huge pages while the miner is paused (games get the 2.5 GiB) and
# reserve them again when it starts: a root oneshot the user may start
sudo install -m 0755 "$SRC/qrl-hugepages.sh" /usr/local/bin/qrl-hugepages
sudo install -m 0644 "$SRC/qrl-hugepages@.service" /etc/systemd/system/qrl-hugepages@.service
sed "s/__USER__/$USER/" "$SRC/50-qrl-hugepages.rules" | sudo tee /etc/polkit-1/rules.d/50-qrl-hugepages.rules >/dev/null
sudo chmod 0644 /etc/polkit-1/rules.d/50-qrl-hugepages.rules
sudo systemctl daemon-reload

# 2. Wallet config (kept out of the repo)
mkdir -p "$CONF_DIR"
if [[ ! -f "$ENV_FILE" ]]; then
  cp "$SRC/qrl-miner.env.example" "$ENV_FILE"
  chmod 600 "$ENV_FILE"
fi
if ! grep -qE '^WALLET_ADDRESS=.+' "$ENV_FILE"; then
  wallet="${QRL_WALLET_ADDRESS:-}"
  if [[ -z "$wallet" && -t 0 ]]; then
    read -rp "QRL wallet address (Q...): " wallet
  fi
  if [[ -n "$wallet" ]]; then
    sed -i "s|^WALLET_ADDRESS=.*|WALLET_ADDRESS=$wallet|" "$ENV_FILE"
  fi
fi

# API token for XMRig's local HTTP API (keeps web pages from reading the stats)
if ! grep -qE '^QRL_API_TOKEN=.+' "$ENV_FILE"; then
  token=$(od -An -tx1 -N24 /dev/urandom | tr -d ' \n')
  if grep -q '^QRL_API_TOKEN=' "$ENV_FILE"; then
    sed -i "s|^QRL_API_TOKEN=.*|QRL_API_TOKEN=$token|" "$ENV_FILE"
  else
    echo "QRL_API_TOKEN=$token" >> "$ENV_FILE"
  fi
fi

# 3. Quadlet
mkdir -p "$QUADLET_DIR"
install -m 0644 "$SRC/qrl-miner.container" "$QUADLET_DIR/qrl-miner.container"
podman pull -q "$IMAGE" >/dev/null
systemctl --user daemon-reload
# AutoUpdate=registry in the Quadlet only takes effect with this timer (daily)
systemctl --user enable --now podman-auto-update.timer

# Start at boot even before login
sudo loginctl enable-linger "$USER"

# 4. Control script, Steam-game watcher (pauses mining while a game runs)
mkdir -p "$HOME/scripts" "$HOME/.config/systemd/user"
install -m 0755 "$SRC/qrl-minerctl.sh" "$HOME/scripts/qrl-minerctl"
install -m 0644 "$SRC/qrl-miner-gamewatch.service" "$HOME/.config/systemd/user/qrl-miner-gamewatch.service"
# Reboot (checked every 15 min, with a 10 min Cancel notification) when a game
# left memory too fragmented for the huge pages and nobody is using the PC
install -m 0755 "$SRC/qrl-miner-reboot.sh" "$HOME/scripts/qrl-miner-reboot"
install -m 0644 "$SRC/qrl-miner-reboot.service" "$SRC/qrl-miner-reboot.timer" "$HOME/.config/systemd/user/"
systemctl --user daemon-reload
systemctl --user enable --now qrl-miner-reboot.timer
systemctl --user enable qrl-miner-gamewatch.service
systemctl --user restart qrl-miner-gamewatch.service

if grep -qE '^WALLET_ADDRESS=.+' "$ENV_FILE"; then
  systemctl --user restart qrl-miner.service
  echo "QRL miner running."
else
  echo "No wallet set: add WALLET_ADDRESS to $ENV_FILE, then: systemctl --user start qrl-miner"
fi

echo "Logs:   journalctl --user -u qrl-miner -f   (look for 'HUGE PAGES' and 'speed')"
echo "On/off: ~/scripts/qrl-minerctl on|off|toggle|status  (off persists across reboots)"
echo "Widget: the QRL row of the Services widget (step 41)"
echo "Threads: edit QRL_THREADS in $ENV_FILE (default 12), then restart"
echo "40-qrl-miner complete"
