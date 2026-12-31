#!/usr/bin/env bash
set -euo pipefail

# Lets the backup Pi pull ~/Backups/Skyrim (the save tarballs step 31's launch wrapper writes) and
# ~/Backups/Minecraft (copies of the Bedrock server's world backups) every night at 4:10; the
# MacBook then copies them into iCloud at 4:30. Both sides live in the
# ansible-setup repo (backup-node-jobs.yml / homelab-skyrim-pull, mac-playbooks/backup/offsite/
# skyrim-backup.yml) and post to Discord when a copy fails.
# The Pi's key may only read ~/Backups (it pulls Skyrim/ and Minecraft/ from there): rrsync -ro as
# a forced command, so it can't run anything, write, or see the rest of the home folder.

echo "==> Game backups: let the backup Pi read ~/Backups/Skyrim and ~/Backups/Minecraft"

ROOT_DIR="${ROOT_DIR:-$(cd "$(dirname "$0")/.." && pwd)}"
PUBKEY_FILE="$ROOT_DIR/files/skyrim-offsite/backuppi-skyrim-pull.pub"
BACKUPS="$HOME/Backups"
RRSYNC="$HOME/scripts/rrsync"
AUTH="$HOME/.ssh/authorized_keys"

# Fedora ships rrsync only as rsync documentation, not executable; /usr is read-only on Bazzite
install -D -m 0755 /usr/share/doc/rsync/support/rrsync "$RRSYNC"
echo "Installed $RRSYNC"
mkdir -p "$BACKUPS/Skyrim" "$BACKUPS/Minecraft"

# ~/Backups/Minecraft: copies of the Bedrock server's world backups. bedrock-backup.sh (root) writes
# them to /opt/bedrock/backups on every server stop and keeps 10; a user path unit copies each new
# one here and keeps 30, so the Pi's key never needs to see /opt.
MC_SRC="$ROOT_DIR/files/minecraft-backup-mirror"
install -D -m 0755 "$MC_SRC/minecraft-backup-mirror.sh" "$HOME/scripts/minecraft-backup-mirror.sh"
install -D -m 0644 "$MC_SRC/minecraft-backup-mirror.service" "$HOME/.config/systemd/user/minecraft-backup-mirror.service"
install -D -m 0644 "$MC_SRC/minecraft-backup-mirror.path" "$HOME/.config/systemd/user/minecraft-backup-mirror.path"
systemctl --user daemon-reload
systemctl --user enable --now minecraft-backup-mirror.path
systemctl --user start minecraft-backup-mirror.service
echo "Installed the Minecraft backup copy (~/Backups/Minecraft)"

if [ ! -s "$PUBKEY_FILE" ]; then
  echo
  echo "No Pi key yet ($PUBKEY_FILE)."
  echo "Run ansible-setup's raspberry-pi-playbooks/utilities/backup-node-jobs.yml on the backup Pi,"
  echo "put the public key it prints ('Show the Skyrim pull key') in that file, and re-run this step."
else
  key=$(head -1 "$PUBKEY_FILE")
  line="restrict,command=\"$RRSYNC -ro $BACKUPS\" $key"
  mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
  touch "$AUTH" && chmod 600 "$AUTH"
  # Replace any earlier line for this key's comment, so a new key or path doesn't pile up
  comment=$(awk '{print $3}' <<<"$key")
  tmp=$(mktemp)
  grep -vF " $comment" "$AUTH" >"$tmp" || true
  echo "$line" >>"$tmp"
  cat "$tmp" >"$AUTH" && rm -f "$tmp"
  echo "Authorized $comment for read-only rsync of $BACKUPS"
fi

if ! systemctl is-active --quiet sshd; then
  echo "Enabling sshd (the Pi pulls over SSH)"
  sudo systemctl enable --now sshd
fi

MAC=$(cat /sys/class/net/"$(ip -o route get 10.42.0.3 | awk '{for(i=1;i<NF;i++) if($i=="dev") print $(i+1)}')"/address)
echo
echo "MANUAL: the Pi pulls from 10.42.0.50 and pins this PC's SSH host key. Keep that address with"
echo "a Pi-hole DHCP reservation on node04 (and the backup Pi, which takes over DHCP on failover):"
echo "   $MAC -> 10.42.0.50 (keep the existing reservations: sudo pihole-FTL --config dhcp.hosts)"
echo "A reinstall makes a new host key: update desktop_pc_host_key in ansible-setup's"
echo "backup-node-jobs.yml (cat /etc/ssh/ssh_host_ed25519_key.pub) and re-run it on the Pi."
echo
echo "45-skyrim-offsite complete"
