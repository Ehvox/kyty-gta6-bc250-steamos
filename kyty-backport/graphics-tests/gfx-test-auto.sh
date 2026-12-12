#!/bin/bash
# BC-250 : attend le lancement de GTA (Kyty), attend que le jeu ait lu ses réglages graphiques,
# laisse 3 min de chargement, puis lance gfx-sequence.sh (paliers de 10 min). Abandon après 8 h sans jeu.
K=~/.local/share/KytyPS5-Native/logs/PPSA38500.log
LOG=${BC250_REPORTS:-$HOME/bc250-reports}/trace/gfx-sequence-$(date +%Y%m%d-%H%M%S).log
export GFXSEQ_LOG=$LOG
END=$(( $(date +%s) + 8*3600 ))
echo "$(date +%T) en attente du lancement du jeu" | tee -a "$LOG"
until pgrep -x kyty_emulator >/dev/null; do
  [ $(date +%s) -ge $END ] && { echo "$(date +%T) pas de jeu en 8 h : abandon" | tee -a "$LOG"; exit 0; }
  sleep 5
done
OFF=$(stat -c %s "$K" 2>/dev/null || echo 0)
echo "$(date +%T) jeu lancé (pid $(pgrep -x kyty_emulator | head -1)), attente de la lecture des réglages" | tee -a "$LOG"
for ((i=0; i<1200; i+=5)); do
  tail -c +$((OFF+1)) "$K" 2>/dev/null | grep -aq "GraphicsSettings\] game values read" && break
  pgrep -x kyty_emulator >/dev/null || { echo "$(date +%T) jeu fermé avant : abandon" | tee -a "$LOG"; exit 0; }
  sleep 5
done
echo "$(date +%T) réglages lus ; 3 min de chargement avant le 1er palier" | tee -a "$LOG"
sleep 180
exec bash "$(cd "$(dirname "$0")" && pwd)/gfx-sequence.sh" 10
