#!/bin/bash
# Converts a game .zar (zstd blocks) into KYL4 (LZ4 blocks, same layout) with Kyty's own kyl4conv. KytyPS5-Native
# bce8746 reads both; the footer tells it which. LZ4 costs far less CPU to decode while streaming; the file is ~12 %
# bigger. kyl4conv decodes, re-encodes, decodes again and compares every block before writing it.
#
#   bash kyl4-convert.sh <source.zar> <destination.zar> [threads]
#
# - Writes <destination>.kyl4.tmp, checks the "KYL4" footer, then renames it to <destination> (keep the old name and
#   Steam/Kyty shortcuts keep working). Refuses to overwrite an existing destination: delete the zstd copy yourself
#   first if source and destination are on different disks and space is short (keep the original somewhere).
# - Waits for the game to be closed. No sudo. Status lines go to <destination>.kyl4.status.
#
# GTA VI: 243.5 GB -> 272.5 GB in 33 min on a BC-250 (14 threads, 287 MB/s of uncompressed data), source on a
# USB SATA SSD, destination on a USB NVMe SSD.
set -u
SRC=${1:?source .zar}; DST=${2:?destination .zar}; THREADS=${3:-14}
CONV=${XDG_DATA_HOME:-$HOME/.local/share}/KytyPS5-Native/appimage/kyl4conv
TMP="$DST.kyl4.tmp"; STATUS="$DST.kyl4.status"; LOG="$DST.kyl4.log"
say() { echo "$(date '+%F %T') $*" | tee -a "$STATUS"; }

[ -x "$CONV" ] || { echo "kyl4conv not found ($CONV): install KytyPS5-Native first"; exit 1; }
[ -f "$SRC" ] || { echo "no $SRC"; exit 1; }
[ -e "$DST" ] && { echo "$DST exists: delete it first (keep the original elsewhere)"; exit 1; }
tail -c 512 "$SRC" | grep -a -q KYL4 && { echo "$SRC is already KYL4"; exit 1; }
NEED=$(( $(stat -c %s "$SRC") * 115 / 100 ))
FREE=$(df -B1 --output=avail "$(dirname "$DST")" | tail -1)
[ "$FREE" -gt "$NEED" ] || { echo "not enough space: $((FREE/1000000000)) GB free, ~$((NEED/1000000000)) GB needed"; exit 1; }

while pgrep -x kyty_emulator >/dev/null; do sleep 10; done
say "converting $SRC -> $DST ($THREADS threads, log $LOG)"
START=$(date +%s)
nice -n 5 "$CONV" "$SRC" "$TMP" 6 "$THREADS" > "$LOG" 2>&1; RC=$?
if [ $RC -eq 0 ] && tail -c 512 "$TMP" | grep -a -q KYL4; then
	mv "$TMP" "$DST" && sync -f "$(dirname "$DST")"
	say "OK: $(( ($(date +%s) - START) / 60 )) min, $(( $(stat -c %s "$DST") / 1000000000 )) GB"
else
	rm -f "$TMP"; say "FAILED (code $RC, see $LOG)"; exit 1
fi
