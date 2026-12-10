#!/usr/bin/env bash
# Installe / retire le module amdgpu LIVE_FLUSH à la place du module du toolkit.
#   bash install-module.sh status
#   bash install-module.sh install <amdgpu-liveflush.ko.zst>   (sudo, puis REDÉMARRER)
#   bash install-module.sh revert                               (remet le module du toolkit, puis REDÉMARRER)
# La 1re installation sauvegarde le module en place dans ~/.local/share/bc250-liveflush/.
# Utilisable depuis un TTY (Ctrl+Alt+F4) : sudo demande le mot de passe si besoin.
set -u
REL=$(uname -r)
DST=/usr/lib/modules/$REL/updates/amdgpu.ko.zst
TK=${BC250_TOOLKIT_DIR:-$HOME/.local/share/bc250-fixes/bc250-steamos}/bc250-audio-fix
SAVE=$HOME/.local/share/bc250-liveflush
OLD=$SAVE/amdgpu.ko.zst.toolkit-$REL
PRESET=linux-neptune-72
SUDO=""; [ "$(id -u)" -eq 0 ] || SUDO="sudo"

status() {
    echo "installé : $DST ($(sha256sum "$DST" 2>/dev/null | cut -c1-16))"
    [ -f "$OLD" ] && echo "sauvegarde du toolkit : $OLD ($(sha256sum "$OLD" | cut -c1-16))"
    if [ -e /sys/module/amdgpu/parameters/bc250_vm_flush ]; then
        echo "chargé   : LIVE_FLUSH présent (bc250_vm_flush=$(cat /sys/module/amdgpu/parameters/bc250_vm_flush), stats=$(cat /sys/module/amdgpu/parameters/bc250_vm_flush_stats))"
    else echo "chargé   : sans LIVE_FLUSH"; fi
}
put() {
    [ -f "$1" ] || { echo "introuvable : $1"; exit 1; }
    bash "$TK/check-module.sh" "$1" "$REL" || { echo "check-module.sh refuse ce module"; exit 1; }
    local ro=0
    if steamos-readonly status 2>/dev/null | grep -qi enabled; then $SUDO steamos-readonly disable && ro=1; fi
    $SUDO install -m644 "$1" "$DST" && $SUDO depmod "$REL" && $SUDO "$TK/mkinitcpio-compat.sh" "$REL" -p "$PRESET"
    local rc=$?
    [ $ro = 1 ] && $SUDO steamos-readonly enable
    [ $rc = 0 ] || { echo "ÉCHEC (code $rc) : lancer 'revert' avant de redémarrer"; exit 1; }
    echo "module amdgpu au prochain démarrage : $(modinfo -k "$REL" -F filename amdgpu)"
}
case "${1:-status}" in
  status) status ;;
  install)
    [ -n "${2:-}" ] || { echo "usage : $0 install <amdgpu-liveflush.ko.zst>"; exit 2; }
    mkdir -p "$SAVE"; [ -f "$OLD" ] || cp -a "$DST" "$OLD"
    put "$2"; status; echo ">>> REDÉMARRER." ;;
  revert)
    [ -f "$OLD" ] || { echo "pas de sauvegarde ($OLD) : réinstaller le module avec le toolkit (patch-driver.sh)"; exit 1; }
    put "$OLD"; status; echo ">>> REDÉMARRER." ;;
  *) echo "usage : $0 [status|install <module>|revert]"; exit 2 ;;
esac
