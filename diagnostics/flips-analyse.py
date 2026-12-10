import csv, sys, datetime as dt, statistics as st
path, btime = sys.argv[1], int(sys.argv[2])
wins = [w.split('-') for w in sys.argv[3:]]  # HH:MM:SS-HH:MM:SS
def inwin(t):
    s = t.strftime('%H:%M:%S')
    return any(a <= s < b for a, b in wins)
rows = []
with open(path) as f:
    for r in csv.DictReader(f):
        try: t = dt.datetime.fromtimestamp(btime + float(r['t_s']))
        except: continue
        if inwin(t): rows.append((t, r))
def q(v, p): v = sorted(v); return v[min(len(v)-1, int(p/100*len(v)))]
iv = [float(r['interval_ms']) for _, r in rows]
dur = sum(iv)/1000
print(f"images réelles analysées : {len(iv)} sur {dur/60:.1f} min ({len(iv)/dur:.1f} i/s)")
print(f"premiere {rows[0][0]:%H:%M:%S} derniere {rows[-1][0]:%H:%M:%S}")
print("interval_ms : med %.1f p90 %.1f p95 %.1f p99 %.1f p99.9 %.1f max %.1f" % (st.median(iv), q(iv,90), q(iv,95), q(iv,99), q(iv,99.9), max(iv)))
worst1 = sorted(iv)[-max(1, len(iv)//100):]
print("1 %% low : %.1f i/s" % (1000/st.mean(worst1)))
for th in (37, 50, 100, 250):
    n = sum(1 for x in iv if x > th); print(f"  > {th} ms : {n} ({n/(dur/60):.2f}/min)")
for col in ('gpu_busy_ms','stall_max_ms','dcb_latency_ms','translate_ms','submit_ms','majflt','gfx_wait_ms','idle_game_ms','idle_flush_ms','idle_kernel_ms','irq_timeouts'):
    v = [float(r[col]) for _, r in rows if r.get(col) not in (None, '')]
    if v: print(f"{col:15s} moy {st.mean(v):7.2f} med {st.median(v):7.2f} p99 {q(v,99):7.2f} max {max(v):8.2f}")
print("pires images :")
for t, r in sorted(rows, key=lambda x: -float(x[1]['interval_ms']))[:12]:
    print(f"  {t:%H:%M:%S.%f}"[:-3], "int %s gpu %s stall %s dcb_ago %s majflt %s game_gap %s idle_game %s idle_kernel %s" % tuple(r[c] for c in ('interval_ms','gpu_busy_ms','stall_max_ms','dcb_ago_ms','majflt','game_gap_ms','idle_game_ms','idle_kernel_ms')))
