#!/bin/bash
# BC-250 : séquence de réglages graphiques GTA en pleine partie (un à la fois), via le fichier relu par Kyty.
# Usage : bash gfx-sequence.sh <minutes par palier> [1er palier, 1-4 ; défaut 1]. Journal : $BC250_REPORTS/trace/ (défaut ~/bc250-reports), gfx-sequence-<date>.log
# Paliers : référence 0.80, max_tex_upgrades 3, small_cull 1.30, lod+tex 0.70, puis retour 0.80 (même si arrêt).
P=${1:-10}
FIRST=${2:-1}
J=~/.config/KytyPS5-Native/graphics/PPSA38500.graphics.json
LOG=${GFXSEQ_LOG:-${BC250_REPORTS:-$HOME/bc250-reports}/trace/gfx-sequence-$(date +%Y%m%d-%H%M%S).log}
put() { # $1 = valeurs JSON, $2 = libellé
  python3 - "$J" "$1" <<'PY'
import json,os,sys
p=sys.argv[1]; d={"schema":"kyty-graphics-settings-v1","title_id":"PPSA38500","version":"01.002.001","values":json.loads(sys.argv[2])}
open(p+".tmp","w").write(json.dumps(d,indent=1)+"\n"); os.replace(p+".tmp",p)
PY
  echo "$(date +%T) $2 $1" | tee -a "$LOG"
}
BASE='"lod_scale":0.8,"tex_lod_scale":0.8'
trap 'put "{$BASE}" "retour base 0.80"; exit' EXIT INT TERM
n=0
for step in "référence 0.80|{$BASE}" \
            "max_tex_upgrades 3|{$BASE,\"max_tex_upgrades\":3}" \
            "small_cull 1.30|{$BASE,\"small_cull_threshold\":1.3}" \
            "lod+tex 0.70|{\"lod_scale\":0.7,\"tex_lod_scale\":0.7}"; do
  n=$((n+1)); [ $n -lt "$FIRST" ] && continue
  pgrep -x kyty_emulator >/dev/null || { echo "$(date +%T) jeu fermé : arrêt" | tee -a "$LOG"; break; }
  put "${step#*|}" "${step%%|*}"
  for ((s=0; s<P*60; s+=5)); do pgrep -x kyty_emulator >/dev/null || break; sleep 5; done
done
