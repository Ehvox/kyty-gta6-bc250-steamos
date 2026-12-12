#!/bin/bash
# BC-250 : UN palier de réglages graphiques GTA, puis retour à la base (même si arrêt ou jeu fermé).
# Usage : bash gfx-step.sh <minutes> '<json palier>' '<json base>' [libellé]
P=$1; STEP=$2; BASE=$3; LAB=${4:-palier}
J=~/.config/KytyPS5-Native/graphics/PPSA38500.graphics.json
LOG=${GFXSEQ_LOG:-${BC250_REPORTS:-$HOME/bc250-reports}/trace/gfx-sequence-$(date +%Y%m%d-%H%M%S).log}
put() {
  python3 - "$J" "$1" <<'PY'
import json,os,sys
p=sys.argv[1]; d={"schema":"kyty-graphics-settings-v1","title_id":"PPSA38500","version":"01.002.001","values":json.loads(sys.argv[2])}
open(p+".tmp","w").write(json.dumps(d,indent=1)+"\n"); os.replace(p+".tmp",p)
PY
  echo "$(date +%T) $2 $1" | tee -a "$LOG"
}
pgrep -x kyty_emulator >/dev/null || { echo "$(date +%T) jeu fermé : rien fait" | tee -a "$LOG"; exit 0; }
trap 'put "$BASE" "retour base"; trap - EXIT; exit' EXIT INT TERM
put "$STEP" "$LAB"
for ((s=0; s<P*60; s+=5)); do pgrep -x kyty_emulator >/dev/null || break; sleep 5; done
