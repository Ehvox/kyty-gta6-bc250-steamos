# BC-250 : note l'heure de chaque mouvement du pointeur sur les écrans X de gamescope (:0 et :1), 20 fois/s.
# Lecture seule. Sortie : une ligne "heure_epoch display x y" par changement.
import ctypes, ctypes.util, time, sys, os
X = ctypes.CDLL(ctypes.util.find_library('X11'))
X.XOpenDisplay.restype = ctypes.c_void_p; X.XOpenDisplay.argtypes = [ctypes.c_char_p]
X.XDefaultRootWindow.restype = ctypes.c_ulong; X.XDefaultRootWindow.argtypes = [ctypes.c_void_p]
X.XQueryPointer.argtypes = [ctypes.c_void_p, ctypes.c_ulong] + [ctypes.c_void_p]*2 + [ctypes.POINTER(ctypes.c_int)]*4 + [ctypes.POINTER(ctypes.c_uint)]
out = open(sys.argv[1], 'a', buffering=1)
disp = {}
for d in (':0', ':1'):
    p = X.XOpenDisplay(d.encode())
    if p: disp[d] = (p, X.XDefaultRootWindow(p))
out.write('# %s displays %s\n' % (time.strftime('%F %T'), ','.join(disp)))
last = {}
r, c = ctypes.c_ulong(), ctypes.c_ulong(); rx, ry, wx, wy = (ctypes.c_int() for _ in range(4)); m = ctypes.c_uint()
end = time.time() + float(sys.argv[2]) * 3600
while time.time() < end:
    for d, (p, root) in disp.items():
        X.XQueryPointer(p, root, ctypes.byref(r), ctypes.byref(c), ctypes.byref(rx), ctypes.byref(ry), ctypes.byref(wx), ctypes.byref(wy), ctypes.byref(m))
        pos = (rx.value, ry.value)
        if last.get(d) not in (None, pos): out.write('%.3f %s %d %d\n' % (time.time(), d, *pos))
        last[d] = pos
    time.sleep(0.05)
