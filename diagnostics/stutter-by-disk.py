import csv,sys,datetime as dt
# args: label flips sys.csv btime a b
lab,fl,mw,bt,a,b=sys.argv[1:7]; bt=int(float(bt))
sec={}
for r in csv.DictReader(open(fl)):
    try: t=dt.datetime.fromtimestamp(bt+float(r['t_s'])).strftime('%H:%M:%S')
    except ValueError: continue
    if a<=t<b: sec.setdefault(t,[]).append(float(r['interval_ms']))
M={r['t']:r for r in csv.DictReader(open(mw))}
bins=[(0,2000,'disque calme (<2 Mo/s)'),(2000,10000,'2-10 Mo/s'),(10000,40000,'10-40 Mo/s'),(40000,70000,'40-70 Mo/s'),(70000,1e12,'>70 Mo/s')]
print(f"== {lab}")
for lo,hi,name in bins:
    fr=[x for k,v in sec.items() if k in M and lo<=float(M[k]['usb_rd_kB'])<hi for x in v]
    ns=sum(1 for k in sec if k in M and lo<=float(M[k]['usb_rd_kB'])<hi)
    if fr: 
        fr.sort(); print(f"  {name:24s} {ns:4d} s  {len(fr)/ns:4.1f} i/s  >37ms {100*sum(x>37 for x in fr)/len(fr):5.1f} %  >50ms {100*sum(x>50 for x in fr)/len(fr):4.2f} %  méd {fr[len(fr)//2]:.1f}")
