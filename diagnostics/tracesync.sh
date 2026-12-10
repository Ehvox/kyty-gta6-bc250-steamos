#!/bin/bash
# BC-250 : accompagne les sessions Kyty tracées (lecture seule sur le système).
# Pour chaque session : lance microwatch, force l'écriture sur disque (fsync) des traces toutes les 2 s
# (sinon jusqu'à 30 s de trace restent en mémoire et sont perdues au gel), puis range flips.csv à la fin.
# S'arrête seul après MAXH heures. Sortie : $BC250_REPORTS/trace/<date>/ (défaut ~/bc250-reports).
# Lancement : systemd-run --user --unit=bc250-tracesync --collect -p Nice=10 bash /chemin/tracesync.sh 4
MAXH=${1:-4}
REP=${BC250_REPORTS:-$HOME/bc250-reports}
HERE=$(cd "$(dirname "$0")" && pwd)
K=~/.local/share/KytyPS5-Native
END=$(( $(date +%s) + MAXH*3600 ))
while [ $(date +%s) -lt $END ]; do
  P=$(pgrep -x kyty_emulator | head -1)
  if [ -z "$P" ]; then sleep 2; continue; fi
  O=$REP/trace/$(date +%Y%m%d-%H%M%S); mkdir -p "$O"
  {
    echo "pid $P"; echo "debut $(date '+%F %T')"; echo "boot $(cat /proc/sys/kernel/random/boot_id)"
    echo "log_offset $(stat -c %s $K/logs/PPSA38500.log 2>/dev/null)"
    echo "live_offset $(stat -c %s $K/logs/live.log 2>/dev/null)"
    tr '\0' '\n' < /proc/$P/environ 2>/dev/null | grep -E '^KYTY|^KYTYPS5' | sort
  } > "$O/info"
  sync "$O/info"
  bash "$HERE/microwatch.sh" &
  MW=$!
  while kill -0 $P 2>/dev/null; do
    sync $K/logs/PPSA38500.log $K/logs/live.log $K/data/flips.csv "$REP"/microwatch/*/sys.csv 2>/dev/null
    sleep 2
  done
  echo "fin $(date '+%F %T')" >> "$O/info"
  sleep 3; kill $MW 2>/dev/null
  [ -f $K/data/flips.csv ] && mv $K/data/flips.csv "$O/flips.csv"
  tail -c +$(( $(grep -oP '^log_offset \K\d+' "$O/info" || echo 0) + 1 )) $K/logs/PPSA38500.log > "$O/kyty.log" 2>/dev/null
  sync -f "$O"
done
