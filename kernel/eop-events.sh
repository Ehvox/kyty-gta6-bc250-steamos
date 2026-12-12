#!/usr/bin/env bash
# Active / coupe bc250_gfx_eop_events (patch EOP, compilé dans le module de build-module.sh).
# Avec 2, Kyty reçoit les interruptions de fin de pipeline de tous les anneaux (journal EOP)
# au lieu de passer par la file relais KFD ; il le détecte seul (/sys/module/amdgpu/parameters).
#   bash eop-events.sh status
#   bash eop-events.sh on [1|2]   (sudo, défaut 2, puis REDÉMARRER)
#   bash eop-events.sh off        (sudo, puis REDÉMARRER ; = comportement sans le patch)
# Vérifier après redémarrage + lancement : kyty.log « ...raised by the GPU (EOP log), context id 0 too ».
set -u
REL=$(uname -r)
CONF=/etc/modprobe.d/bc250-eop-events.conf
TK=${BC250_TOOLKIT_DIR:-$HOME/.local/share/bc250-fixes/bc250-steamos}/bc250-audio-fix
PRESET=linux-neptune-72
SUDO=""; [ "$(id -u)" -eq 0 ] || SUDO="sudo"
P=/sys/module/amdgpu/parameters/bc250_gfx_eop_events

status() {
    if [ -f "$CONF" ]; then echo "option   : $(grep -v '^#' "$CONF")"; else echo "option   : aucune"; fi
    modinfo -k "$REL" -p amdgpu 2>/dev/null | grep -q '^bc250_gfx_eop_events:' \
        && echo "installé : le module amdgpu contient le patch EOP" || echo "installé : module SANS le patch EOP"
    if [ -e $P ]; then echo "chargé   : bc250_gfx_eop_events=$(cat $P)"; else echo "chargé   : sans le patch EOP"; fi
}
apply() {   # $1 = valeur, vide = retirer l'option
    modinfo -k "$REL" -p amdgpu 2>/dev/null | grep -q '^bc250_gfx_eop_events:' \
        || { echo "le module installé n'a pas le patch EOP : build-module.sh puis install-module.sh d'abord"; exit 1; }
    local ro=0
    if steamos-readonly status 2>/dev/null | grep -qi enabled; then $SUDO steamos-readonly disable && ro=1; fi
    if [ -n "$1" ]; then
        printf '# BC-250 : interruptions EOP vers Kyty (eop-events.sh)\noptions amdgpu bc250_gfx_eop_events=%s\n' "$1" | $SUDO tee "$CONF" >/dev/null
    else
        $SUDO rm -f "$CONF"
    fi
    # amdgpu est chargé depuis l'initramfs (hooks modconf + kms) : l'option doit y être.
    $SUDO "$TK/mkinitcpio-compat.sh" "$REL" -p "$PRESET"
    local rc=$?
    [ $ro = 1 ] && $SUDO steamos-readonly enable
    [ $rc = 0 ] || { echo "ÉCHEC (code $rc) de l'initramfs : relancer avant de redémarrer"; exit 1; }
}
case "${1:-status}" in
  status) status ;;
  on)  v=${2:-2}; [[ $v == [12] ]] || { echo "valeur : 1 ou 2"; exit 2; }; apply "$v"; status; echo ">>> REDÉMARRER." ;;
  off) apply ""; status; echo ">>> REDÉMARRER." ;;
  *) echo "usage : $0 [status|on [1|2]|off]"; exit 2 ;;
esac
