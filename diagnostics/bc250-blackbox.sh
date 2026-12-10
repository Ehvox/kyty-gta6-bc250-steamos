#!/bin/bash
# "Boîte noire" : chaque seconde, une ligne (températures, fréquence/tension/puissance GPU, RAM, GTT, Kyty)
# écrite et forcée sur le disque, pour savoir dans quel état était la carte juste avant un freeze complet.
# - Capteurs trouvés par NOM (k10temp, amdgpu), pas par numéro hwmon : les numéros changent d'un boot à l'autre
#   (ex. manette PS5 en hwmon0). Recherche relancée si un capteur disparaît (reset GPU...).
# - Un capteur absent donne une case vide, jamais un plantage.
# - Un seul fichier par démarrage (nommé d'après le boot) : un redémarrage du service continue le même fichier,
#   et la rotation (10 derniers démarrages) ne peut plus effacer les vrais enregistrements.
# - Presque tout en builtins bash (2 sous-processus par ligne : pgrep et sync) -> quelques Mo de RAM.
INTERVAL=${BLACKBOX_INTERVAL:-1}
D=${BC250_REPORTS:-$HOME/bc250-reports}/blackbox; mkdir -p "$D"
read -r BOOT < /proc/sys/kernel/random/boot_id
# heure de démarrage fixe donnée par le noyau (btime) : l'ancien calcul (maintenant - uptime) pouvait varier
# d'une seconde et créer un 2e fichier pour le même démarrage après un redémarrage du service
START=; while read -r k v; do [ "$k" = btime ] && { START=$v; break; }; done < /proc/stat
F=$D/$(printf '%(%Y%m%d-%H%M%S)T' "$START")-${BOOT:0:8}.csv
if [ ! -f "$F" ]; then
  ls -1t "$D"/*.csv 2>/dev/null | tail -n +10 | xargs -r rm -f   # 9 anciens + celui-ci = 10 démarrages
  echo "heure,cpu_C,gpu_C,gpu_MHz,gpu_mV,gpu_W,gpu_busy,ram_dispo_Mo,swap_libre_Mo,gtt_Mo,kyty,ppt_pic_W,cpu_MHz" > "$F"
fi

find_sensors() {
  C=; G=; DEV=
  local h n
  for h in /sys/class/hwmon/hwmon*; do
    read -r n < "$h/name" 2>/dev/null || continue
    case $n in k10temp) C=$h ;; amdgpu) G=$h ;; esac
  done
  [ -n "$G" ] && DEV=$(readlink -f "$G/device")
}
# lit un fichier sysfs dans la variable $1 (vide si absent), divise par $3 si demandé
rd() { local v=; read -r v < "$2" 2>/dev/null; [ -n "$v" ] && [ -n "$3" ] && v=$(( v / $3 )); printf -v "$1" '%s' "$v"; }

# pause sans sous-processus (read avec délai sur un descripteur qui ne reçoit jamais rien)
exec {SFD}<> <(:)
nap() { read -r -t "$1" -u "$SFD" _ 2>/dev/null; }
# ppt_pic_W : pic de PPT (puissance puce CPU+GPU) sur l'intervalle, lu 4x/s (le capteur se met à jour ~toutes les 250 ms)
# cpu_MHz : fréquence moyenne des cœurs (le CPU compte aussi dans le PPT)
NSUB=$(( INTERVAL * 4 )); pmax=
find_sensors
while :; do
  [ -r "$C/temp1_input" ] && [ -r "$G/temp1_input" ] || find_sensors
  rd ct "$C/temp1_input" 1000
  rd gt "$G/temp1_input" 1000
  rd gf "$G/freq1_input" 1000000
  rd gv "$G/in0_input"
  rd gw "$G/power1_average" 1000000; [ -z "$gw" ] && rd gw "$G/power1_input" 1000000
  rd gb "$DEV/gpu_busy_percent"
  rd gtt "$DEV/mem_info_gtt_used" 1048576
  ma=; sf=
  while read -r key val _; do
    case $key in MemAvailable:) ma=$(( val / 1024 )) ;; SwapFree:) sf=$(( val / 1024 )); break ;; esac
  done < /proc/meminfo
  pgrep -x kyty_emulator >/dev/null && k=1 || k=0
  cs=0; cn=0
  for q in /sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_cur_freq; do
    read -r v < "$q" 2>/dev/null && { cs=$(( cs + v )); cn=$(( cn + 1 )); }
  done
  cm=; (( cn )) && cm=$(( cs / cn / 1000 ))
  printf '%(%T)T,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s\n' -1 "$ct" "$gt" "$gf" "$gv" "$gw" "$gb" "$ma" "$sf" "$gtt" "$k" "$pmax" "$cm" >> "$F"
  sync "$F"
  pmax=
  for (( i = 0; i < NSUB; i++ )); do
    nap 0.25
    rd p "$G/power1_input" 1000000
    [ -n "$p" ] && { [ -z "$pmax" ] || (( p > pmax )); } && pmax=$p
  done
done
