import csv,sys,datetime as dt,statistics as st
fl,mw,btime,a,b=sys.argv[1],sys.argv[2],int(sys.argv[3]),sys.argv[4],sys.argv[5]
sec={}
for r in csv.DictReader(open(fl)):
    t=dt.datetime.fromtimestamp(btime+float(r['t_s'])).strftime('%H:%M:%S')
    if not(a<=t<b): continue
    s=sec.setdefault(t,{'n':0,'b37':0,'b50':0,'worst':0,'nivcsw':0,'tr':0})
    i=float(r['interval_ms']); s['n']+=1; s['b37']+=i>37; s['b50']+=i>50; s['worst']=max(s['worst'],i); s['nivcsw']+=float(r['nivcsw']); s['tr']=max(s['tr'],float(r['translate_ms']))
M={r['t']:r for r in csv.DictReader(open(mw))}
keys=[k for k in sorted(sec) if k in M]
cols=['psi_cpu_some','psi_mem_some','psi_io_some','majflt','usb_rd_kB','ctxsw_invol','refault_file','steal_kswapd','steal_direct','allocstall','avail_MB']
def corr(x,y):
    mx,my=st.mean(x),st.mean(y); sx=sum((i-mx)**2 for i in x)**.5; sy=sum((j-my)**2 for j in y)**.5
    return sum((i-mx)*(j-my) for i,j in zip(x,y))/(sx*sy) if sx and sy else 0
W=[sec[k]['worst'] for k in keys]; B=[sec[k]['b37'] for k in keys]
print(f"{len(keys)} secondes")
for c in cols:
    v=[float(M[k][c]) for k in keys]
    print(f"{c:14s} corr(pire image) {corr(v,W):+.2f}  corr(nb>37ms) {corr(v,B):+.2f}  moy {st.mean(v):9.1f}")
# seconds with a >50ms frame vs others
bad=[k for k in keys if sec[k]['b50']>0]; ok=[k for k in keys if sec[k]['worst']<40]
print(f"\nsecondes avec image >50 ms : {len(bad)} ; secondes propres (<40 ms) : {len(ok)}")
for c in cols:
    print(f"{c:14s} mauvaises {st.mean(float(M[k][c]) for k in bad):9.1f}  propres {st.mean(float(M[k][c]) for k in ok) if ok else 0:9.1f}")
print("\nexemples mauvaises secondes : t pire refault kswapd direct allocstall majflt psi_cpu")
for k in sorted(bad,key=lambda k:-sec[k]['worst'])[:12]:
    m=M[k]; print(k, round(sec[k]['worst']), m['refault_file'], m['steal_kswapd'], m['steal_direct'], m['allocstall'], m['majflt'], m['psi_cpu_some'])
