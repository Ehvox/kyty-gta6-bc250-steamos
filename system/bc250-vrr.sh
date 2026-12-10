#!/bin/bash
# BC-250 : garde le VRR (FreeSync) de gamescope activé en mode jeu.
# Steam ne propose pas l'option pour cet écran externe et remet parfois GAMESCOPE_VRR_ENABLED à 0
# (redémarrage de Steam, lancement de Kyty...). Vérifie toutes les 10 s et le remet à 1 si besoin,
# seulement si gamescope annonce l'écran compatible (GAMESCOPE_VRR_CAPABLE=1).
# Arrêt : systemctl --user disable --now bc250-vrr.service
export DISPLAY=${BC250_VRR_DISPLAY:-:0}
last=""
while true; do
    cap=$(xprop -root GAMESCOPE_VRR_CAPABLE 2>/dev/null | awk '{print $NF}')
    cur=$(xprop -root GAMESCOPE_VRR_ENABLED 2>/dev/null | awk '{print $NF}')
    if [ "$cap" = 1 ] && [ "$cur" != 1 ]; then
        if xprop -root -f GAMESCOPE_VRR_ENABLED 32c -set GAMESCOPE_VRR_ENABLED 1 2>/dev/null; then
            [ "$last" != on ] && echo "VRR réactivé (était : ${cur:-absent})"
            last=on
        fi
    fi
    sleep 10
done
