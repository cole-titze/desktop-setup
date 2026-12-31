#!/usr/bin/env bash
# Mirrors the Bedrock server's world backups into ~/Backups/Minecraft so the
# Mac can pull them (alongside ~/Backups/Skyrim) into iCloud.
#
# The backups themselves are made by /usr/local/bin/bedrock-backup.sh (root),
# which runs every time bedrock.service stops/restarts and keeps the newest 10
# in /opt/bedrock/backups. This copy keeps more history (newest $KEEP) and is
# triggered by minecraft-backup-mirror.path whenever that folder changes.
set -euo pipefail
SRC=/opt/bedrock/backups
DST="$HOME/Backups/Minecraft"
KEEP=30
mkdir -p "$DST"
shopt -s nullglob
for f in "$SRC"/bedrock_*.tar.gz; do
  [[ -e "$DST/${f##*/}" ]] || cp --preserve=timestamps "$f" "$DST/"
done
ls -1t "$DST"/bedrock_*.tar.gz 2>/dev/null | tail -n +$((KEEP + 1)) | xargs -r rm -f
