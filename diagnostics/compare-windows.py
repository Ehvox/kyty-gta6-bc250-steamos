import csv,sys,datetime as dt
# args: flips.csv sys.csv btime label=HH:MM:SS-HH:MM:SS ...
fl,mw,bt=sys.argv[1],sys.argv[2],int(sys.argv[3]); W=[(w.split('=')[0],*w.split('=')[1].split('-')) for w in sys.argv[4:]]
sec={}
for r in csv.DictReader(open(fl)):
    try: t=dt.datetime.fromtimestamp(bt+float(r['t_s'])).strftime('%H:%M:%S'); sec.setdefault(t,[]).append(float(r['interval_ms']))
    except (ValueError,TypeError): pass
M={r['t']:r for r in csv.DictReader(open(mw))}
bins=[(0,10000,'<10 Mo/s'),(10000,40000,'10-40'),(40000,70000,'40-70'),(70000,1e12,'>70')]
for lab,a,b in W:
    ks=[k for k in sec if a<=k<b]; fr=sorted(x for k in ks for x in sec[k]); ms=[M[k] for k in ks if k in M]
    if not fr: print(lab,'vide'); continue
    mn=sum(fr)/60000; avg=lambda c: sum(float(m[c]) for m in ms)/len(ms)
    lo=fr[:max(1,len(fr)//100)] ; low1=1000/(sorted(fr,reverse=True)[max(0,len(fr)//100-1)])
    print(f"== {lab} {a}-{b} ({mn:.1f} min, {len(fr)/(mn*60):.1f} i/s)")
    print(f"  >37 ms {sum(x>37 for x in fr)/mn:.0f}/min | >50 ms {sum(x>50 for x in fr)/mn:.1f}/min | 1% low {low1:.1f} | max {fr[-1]:.0f} ms")
    print(f"  RAM dispo {avg('avail_MB'):.0f} Mo (min {min(int(m['avail_MB']) for m in ms)}) | libre {avg('free_MB'):.0f} | relectures {avg('refault_file'):.0f}/s | kswapd {avg('steal_kswapd'):.0f}/s | direct {avg('steal_direct'):.0f}/s | allocstall {avg('allocstall'):.1f}/s")
    print(f"  T7 {avg('usb_rd_kB')/1024:.1f} Mo/s ({sum(float(m['usb_rd_kB']) for m in ms)/1048576:.1f} Go) | défauts maj {avg('majflt'):.0f}/s | PSI mem {avg('psi_mem_some'):.2f} cpu {avg('psi_cpu_some'):.1f} io {avg('psi_io_some'):.2f} | swap kyty {avg('swap_MB'):.0f} Mo")
    for l,h,n in bins:
        f=[x for k in ks if k in M and l<=float(M[k]['usb_rd_kB'])<h for x in sec[k]]; ns=sum(1 for k in ks if k in M and l<=float(M[k]['usb_rd_kB'])<h)
        if f: print(f"    {n:9s} {ns:4d} s  >37 {100*sum(x>37 for x in f)/len(f):5.1f} %  >50 {100*sum(x>50 for x in f)/len(f):4.2f} %")
