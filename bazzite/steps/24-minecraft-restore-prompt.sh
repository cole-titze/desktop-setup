#!/usr/bin/env bash
set -euo pipefail

# Prints a prompt to paste into Claude Code on the MacBook, which holds the off-PC copies of the
# Bedrock world backups (step 45 -> backup Pi -> ansible-setup's minecraft-bedrock-backup.yml).
# The Mac agent picks a backup, checks it, copies it here over SSH with a temporary key, and writes
# the prompt for this PC's Claude Code that does the restore. Nothing on the Mac runs from here
# (macOS setup only runs when the user asks), and nothing on this PC changes.

echo "==> Minecraft world restore: prompt for Claude Code on the MacBook"

HOSTKEY=/etc/ssh/ssh_host_ed25519_key.pub
FP=$(ssh-keygen -lf "$HOSTKEY" | awk '{print $2}')
# This PC's LAN address (10.42.0.50 with the Pi-hole reservation from step 45)
IP=$(ip -o route get 10.42.0.3 | awk '{for(i=1;i<NF;i++) if($i=="src") print $(i+1)}')
USER_NAME=$(id -un)
DEST="/home/$USER_NAME/minecraft-restore"

if ! systemctl is-active --quiet sshd; then
  echo "sshd is not running: the copy needs it (step 15, or: sudo systemctl enable --now sshd)"
fi
if ! systemctl cat bedrock.service >/dev/null 2>&1; then
  echo "bedrock.service is not installed yet: run steps 20-23 before restoring"
fi

cat <<PROMPT

---------------------------------------------------------------- copy from here
Help me restore a Minecraft Bedrock world onto my gaming PC (Bazzite, $USER_NAME@$IP).

1. Find the world backups on this Mac: dated bedrock_<YYYY-MM-DD_HH-MM-SS>.tar.gz files in
   ~/source/ansible-files/backups/minecraft-bedrock/ (the iCloud copy, newest 30) and
   ~/source/backups/minecraft-bedrock/ (staging, with SHA256SUMS). Older backups from the Kubuntu
   server may be in ~/source/ansible-files/backups/minecraft/. If a folder can't be read, tell me;
   don't change any privacy settings or grant Terminal more access.
2. List what's there (newest first, with sizes), and for the newest few list the worlds inside
   (tar tzf: each holds ./<world name>/ with level.dat, levelname.txt and db/). Ask me which
   backup and world to restore; suggest the newest backup that holds a real world (a tiny
   "Bedrock level" is a fresh empty world, not mine).
3. Check the chosen file: its sha256 against SHA256SUMS where it's listed, and that it extracts
   cleanly (tar tzf with no errors, nothing outside ./<world>/).
4. Copy it to the PC. The PC has no key for this Mac: give me your public key
   (~/.ssh/id_ed25519.pub) with its comment, and I'll have the PC's Claude add it to
   ~/.ssh/authorized_keys for this one copy. The PC's ED25519 host key fingerprint is
   $FP
   Check it on first connect and stop if it differs. Then:
   ssh $USER_NAME@$IP 'mkdir -p $DEST' and scp the file into $DEST/.
5. Finally, write me a prompt to paste into Claude Code on the PC, with: the file's full path on
   the PC and its sha256; the world folder name inside it; and these steps: stop bedrock.service
   (systemctl --no-ask-password stop; its stop hook also tars the current worlds), back up
   /opt/bedrock/data/worlds first, extract the world into /opt/bedrock/data/worlds/, set
   level-name in /opt/bedrock/data/server.properties to the world name, start bedrock.service
   and check its log (journalctl SYSLOG_IDENTIFIER=bedrock) shows "Level Name: <world>" and
   "Server started.", then remove this Mac's key (by its comment) from ~/.ssh/authorized_keys.
---------------------------------------------------------------- to here

PROMPT

echo "24-minecraft-restore-prompt complete"
