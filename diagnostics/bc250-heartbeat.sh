#!/bin/bash
# Battement de cœur : écrit l'heure chaque seconde (forcée sur disque), sans jamais lire le GPU.
# Si le fichier continue après un gel de l'image -> le système vivait encore (GPU seul bloqué).
F=${BC250_REPORTS:-$HOME/bc250-reports}/heartbeat/$(date +%Y%m%d-%H%M%S).log
ls -t "${BC250_REPORTS:-$HOME/bc250-reports}"/heartbeat/*.log 2>/dev/null | tail -n +21 | xargs -r rm -f   # garde les 20 derniers démarrages
while :; do date '+%T' >> "$F"; sync -d "$F" 2>/dev/null; sleep 1; done
