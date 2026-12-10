import csv, sys, datetime as dt
path, btime = sys.argv[1], int(sys.argv[2]); wins=[w.split('-') for w in sys.argv[3:]]
n=big=io=io_big=0; dur=0; mj=0
for r in csv.DictReader(open(path)):
    try: s=dt.datetime.fromtimestamp(btime+float(r['t_s'])).strftime('%H:%M:%S')
    except: continue
    if not any(a<=s<b for a,b in wins): continue
    i=float(r['interval_ms']); m=int(float(r['majflt'])); n+=1; dur+=i; mj+=m
    hit = m>=100
    io+=hit
    if i>50: big+=1; io_big+=hit
mn=dur/60000
print(f"{mn:.1f} min | images avec >=100 défauts majeurs : {io/mn:.1f}/min | défauts majeurs/s : {mj/(dur/1000):.0f} | images >50 ms : {big/mn:.2f}/min dont {io_big} liées au disque ({100*io_big/max(big,1):.0f} %) | saccades >50 ms pour 100 images disque : {100*io_big/max(io,1):.1f}")
