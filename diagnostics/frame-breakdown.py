import csv,sys,datetime as dt
# args: flips.csv sys.csv btime a b  -> décomposition des images selon leur durée
fl,mw,bt,a,b=sys.argv[1],sys.argv[2],int(sys.argv[3]),sys.argv[4],sys.argv[5]
M={r['t']:r for r in csv.DictReader(open(mw))}
G={'<37':[], '37-50':[], '>50':[]}
for r in csv.DictReader(open(fl)):
    try: t=dt.datetime.fromtimestamp(bt+float(r['t_s'])).strftime('%H:%M:%S'); x=float(r['interval_ms'])
    except: continue
    if not a<=t<b: continue
    k='<37' if x<37 else '37-50' if x<=50 else '>50'
    m=M.get(t); G[k].append((float(r['translate_ms']),float(r['gpu_busy_ms']),float(r['game_gap_ms']),float(r['submit_ms']),int(float(r['majflt'])),float(m['usb_rd_kB'])/1024 if m else -1,int(m['refault_file']) if m else -1))
for k,v in G.items():
    if not v: continue
    n=len(v); f=lambda i: sum(x[i] for x in v)/n
    md=lambda i: sorted(x[i] for x in v)[n//2]
    print(f"  {k:6s} n={n:6d} traduction moy {f(0):5.1f} (méd {md(0):4.1f}) | GPU occupé {f(1):5.1f} | attente jeu {f(2):5.1f} | submit {f(3):4.1f} | déf.maj {f(4):5.1f} | T7 {f(5):5.1f} Mo/s | relect {f(6):6.0f}/s")
