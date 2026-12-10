#!/bin/bash
# BC-250 : journald écrit sur disque toutes les 10 s (traces noyau d'un gel). Lancer : sudo bash ~/bc250-journald10s.sh
# Annuler : sudo bash ~/bc250-journald10s.sh --revert
set -e
F=/etc/systemd/journald.conf.d/bc250-sync.conf
if [ "$(id -u)" != 0 ]; then echo "À lancer avec sudo : sudo bash $0 $*"; exit 1; fi
if [ "$1" = "--revert" ]; then
  rm -f "$F"; systemctl restart systemd-journald; echo "Annulé (retour à 5 min)."; exit 0
fi
mkdir -p /etc/systemd/journald.conf.d
printf '[Journal]\nSyncIntervalSec=10s\n' > "$F"
systemctl restart systemd-journald
echo "OK : $(cat "$F" | tr '\n' ' ')"
systemctl is-active systemd-journald
