#!/bin/bash
# BC-250 : enregistreur 1 s pendant une session Kyty (lecture seule). Sortie : ~/bc250-reports/microwatch/<date>/
O=${BC250_REPORTS:-$HOME/bc250-reports}/microwatch/$(date +%Y%m%d-%H%M%S); mkdir -p $O
for i in $(seq 300); do P=$(pgrep -x kyty_emulator | head -1); [ -n "$P" ] && break; sleep 2; done
[ -z "$P" ] && { echo "pas de kyty" > $O/erreur; exit 1; }
echo "pid $P" > $O/info
# disque de jeux : celui qui porte le .zar ouvert par Kyty (ou BC250_GAMES_DEV=sdb)
ZAR=$(ls -l /proc/$P/fd 2>/dev/null | grep -o '/[^ ]*\.zar' | head -1)
DEV=${BC250_GAMES_DEV:-$( [ -n "$ZAR" ] && findmnt -no SOURCE --target "$ZAR" | sed 's#/dev/##;s/[0-9]*$//')}
echo "zar $DEV" >> $O/info
echo "t,psi_cpu_some,psi_mem_some,psi_mem_full,psi_io_some,psi_io_full,majflt,minflt,usb_rd_kB,usb_rd_ms,ctxsw_vol,ctxsw_invol,rss_MB,swap_MB" > $O/sys.csv
pmaj=0; pmin=0; prd=0; prt=0; pv=0; pi=0
while kill -0 $P 2>/dev/null; do
  t=$(date +%T)
  pc=$(awk '/some/{split($4,a,"=");print a[2]}' /proc/pressure/cpu)
  pm=$(awk '{split($4,a,"=");printf "%s,",a[2]}' /proc/pressure/memory); pm=${pm%,}
  pio=$(awk '{split($4,a,"=");printf "%s,",a[2]}' /proc/pressure/io); pio=${pio%,}
  read maj min < <(awk '{print $12, $10}' /proc/$P/stat 2>/dev/null)
  read rd rt < <(awk -v d=$DEV '$3==d{print $6/2, $7}' /proc/diskstats)
  v=$(awk '/^voluntary_ctxt/{print $2}' /proc/$P/status 2>/dev/null); iv=$(awk '/^nonvoluntary_ctxt/{print $2}' /proc/$P/status 2>/dev/null)
  rss=$(awk '/VmRSS/{print int($2/1024)}' /proc/$P/status 2>/dev/null); sw=$(awk '/VmSwap/{print int($2/1024)}' /proc/$P/status 2>/dev/null)
  [ $pmaj -gt 0 ] && echo "$t,$pc,$pm,$pio,$((maj-pmaj)),$((min-pmin)),$((${rd%.*}-prd)),$((rt-prt)),$((v-pv)),$((iv-pi)),$rss,$sw" >> $O/sys.csv
  pmaj=$maj; pmin=$min; prd=${rd%.*}; prt=$rt; pv=$v; pi=$iv
  # threads toutes les 10 s
  if [ $(( $(date +%s) % 10 )) -eq 0 ]; then
    for s in /proc/$P/task/*/stat; do awk -v t=$t '{c=$0; sub(/.*\) /,"",c); split(c,f," "); n=$0; sub(/^[0-9]+ \(/,"",n); sub(/\) .*/,"",n); print t","$1","n","f[12]+f[13]","f[37]}' $s 2>/dev/null; done >> $O/threads.csv
  fi
  sleep 1
done
echo "fin $(date +%T)" >> $O/info
