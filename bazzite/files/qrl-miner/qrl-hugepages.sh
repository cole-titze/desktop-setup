#!/bin/sh
# Frees or re-reserves the QRL miner's huge pages (2.5 GiB) so games get that
# memory while the miner is paused. Runs as root via qrl-hugepages@.service,
# which the desktop user may start without a password (50-qrl-hugepages.rules).
# Installed to /usr/local/bin/qrl-hugepages by step 40.
#   qrl-hugepages release   give back every huge page not in use
#   qrl-hugepages reserve   reserve them again (compacting memory first)
set -u
CONF=/etc/sysctl.d/90-hugepages.conf
NR=/proc/sys/vm/nr_hugepages
want=$(awk -F= '/^ *vm.nr_hugepages/ {gsub(/ /, "", $2); print $2}' "$CONF" 2>/dev/null)
[ -n "$want" ] || want=1280

case "${1:-}" in
  release)
    echo 0 > "$NR"
    echo "released: $(cat "$NR") huge pages still held (in use)"
    ;;
  reserve)
    have=$(cat "$NR")
    [ "$have" -ge "$want" ] && { echo "reserved: $have/$want"; exit 0; }
    # Free memory is usually in small pieces after a game. Compaction moves
    # pages around to make 2 MiB blocks; if that isn't enough, drop the page
    # cache (clean file data only, it is re-read from disk on demand) and retry.
    echo 1 > /proc/sys/vm/compact_memory
    echo "$want" > "$NR"
    if [ "$(cat "$NR")" -lt "$want" ]; then
      sync
      echo 1 > /proc/sys/vm/drop_caches
      echo 1 > /proc/sys/vm/compact_memory
      echo "$want" > "$NR"
    fi
    echo "reserved: $(cat "$NR")/$want"
    ;;
  *) echo "usage: qrl-hugepages release|reserve" >&2; exit 2 ;;
esac
