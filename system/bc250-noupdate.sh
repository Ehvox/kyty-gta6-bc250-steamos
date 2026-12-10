#!/usr/bin/env bash
# Bloque / débloque les mises à jour du système SteamOS (pas celles du client Steam).
#   bash bc250-noupdate.sh            -> bloque (défaut)
#   bash bc250-noupdate.sh unblock    -> débloque
#   bash bc250-noupdate.sh status     -> état, sans rien changer
# Utilisable depuis un TTY (Ctrl+Alt+F4) : demande le mot de passe sudo si besoin.
set -u
TAG='# bc250-noupdate'
HOSTS_LINE="0.0.0.0 steamdeck-atomupd.steamos.cloud steamdeck-images.steamos.cloud  $TAG
:: steamdeck-atomupd.steamos.cloud steamdeck-images.steamos.cloud  $TAG"
LOG=${BC250_LOG:-}   # optionnel : fichier journal où noter les actions
SUDO=""; [ "$(id -u)" -eq 0 ] || SUDO="sudo"

status() {
    echo "atomupd.service : $(systemctl is-enabled atomupd.service 2>/dev/null) / $(systemctl is-active atomupd.service 2>/dev/null)"
    if grep -q "$TAG" /etc/hosts; then echo "/etc/hosts      : serveurs de mise à jour bloqués"
    else echo "/etc/hosts      : serveurs de mise à jour NON bloqués"; fi
    local ip; ip=$(getent ahosts steamdeck-atomupd.steamos.cloud | awk '{print $1}' | grep -vxE '0\.0\.0\.0|::' | head -1)
    if [ -z "$ip" ]; then echo "résolution DNS  : bloquée"; else echo "résolution DNS  : $ip (joignable)"; fi
}

journal() { [ -n "$LOG" ] && [ -w "$LOG" ] && printf -- '- %s : bc250-noupdate.sh %s\n' "$(date '+%F %H:%M')" "$1" >> "$LOG"; }

case "${1:-block}" in
  block)
    $SUDO systemctl stop atomupd.service 2>/dev/null
    $SUDO systemctl mask atomupd.service || { echo "ÉCHEC : mask atomupd.service"; exit 1; }
    if ! grep -q "$TAG" /etc/hosts; then
        echo "$HOSTS_LINE" | $SUDO tee -a /etc/hosts >/dev/null || { echo "ÉCHEC : /etc/hosts"; exit 1; }
    fi
    echo "== Mises à jour SteamOS BLOQUÉES =="; status
    journal "block (atomupd masqué + serveurs bloqués dans /etc/hosts). Revert : bash bc250-noupdate.sh unblock"
    ;;
  unblock)
    $SUDO systemctl unmask atomupd.service
    $SUDO sed -i "/$TAG/d" /etc/hosts
    echo "== Mises à jour SteamOS DÉBLOQUÉES =="; status
    echo "Après une mise à jour : bc250-toolkit.sh repair-plan puis repair, et recompiler le module amdgpu patché."
    journal "unblock"
    ;;
  status) status ;;
  *) echo "usage : $0 [block|unblock|status]"; exit 2 ;;
esac
