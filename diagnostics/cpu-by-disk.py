import csv,sys,collections,datetime as dt
lab,f,mw,a,b=sys.argv[1:6]
T=collections.defaultdict(dict)
for row in csv.reader(open(f)):
    if len(row)>=4 and a<=row[0]<b: T[row[0]][row[1]]=int(row[3])
M={r['t']:float(r['usb_rd_kB']) for r in csv.DictReader(open(mw))}
ts=sorted(T); out=collections.defaultdict(list)
for x,y in zip(ts,ts[1:]):
    d=(dt.datetime.strptime(y,'%H:%M:%S')-dt.datetime.strptime(x,'%H:%M:%S')).seconds
    if d<8 or d>12: continue
    cpu=sum(k-T[x][t] for t,k in T[y].items() if t in T[x])/d
    rd=[M[k] for k in M if x<k<=y]; rd=sum(rd)/len(rd)/1024 if rd else 0
    out['calme <3 Mo/s' if rd<3 else ('3-20 Mo/s' if rd<20 else '>20 Mo/s')].append(cpu)
print("==",lab)
for k in ('calme <3 Mo/s','3-20 Mo/s','>20 Mo/s'):
    v=out[k]; 
    if v: print(f"   {k:14s} {len(v):3d} fenêtres  CPU kyty {sum(v)/len(v):6.0f} %")
