#!/bin/bash
# Installs and drives the backported kyty_emulator (see README.md). No sudo. Close the game before install/revert.
#
#   bash kyty-backport.sh install <kyty_emulator>  replaces appimage/kyty_emulator (the original is kept as
#                                                  kyty_emulator.orig), adds KYTY_AMM_VA_BATCH=0 to env/PPSA38500,
#                                                  writes the live file with KYTY_AMM_DEMOTE=1
#   bash kyty-backport.sh revert                   puts the original back, removes VA_BATCH=0 and the live file
#   bash kyty-backport.sh demote on|off            KYTY_AMM_DEMOTE while the game runs (Kyty re-reads it every 250 ms;
#                                                  blocks already given back stay given back)
#   bash kyty-backport.sh lod <0.5..1.5>           lod_scale and tex_lod_scale while the game runs (re-read every 60
#                                                  frames); the in-game menu (Graphics settings) does the same
#   bash kyty-backport.sh lod game                 gives both back to the game
#   bash kyty-backport.sh status
#
# The AppImage copies its program again only when its VERSION changes: VERSION is left alone, so the binary stays until
# Kyty itself is updated (then run install again on a rebuilt binary, or not at all).
set -u
K=${XDG_DATA_HOME:-$HOME/.local/share}/KytyPS5-Native
C=${XDG_CONFIG_HOME:-$HOME/.config}/KytyPS5-Native
APP=$K/appimage
ENV=$C/env/PPSA38500
LIVE=$C/live
GJSON=$C/graphics/PPSA38500.graphics.json

running() { pgrep -x kyty_emulator >/dev/null; }
live() {
	mkdir -p "$C"
	printf '# kyty-backport.sh: switches read while the game runs\nKYTY_AMM_DEMOTE=%s\n' "$1" > "$LIVE.tmp" && mv "$LIVE.tmp" "$LIVE"
	echo "KYTY_AMM_DEMOTE=$1 ($(date +%T))"
}
lod() { # $1 = value, or empty to give both back to the game
	mkdir -p "$(dirname "$GJSON")"
	python3 - "$GJSON" "$1" <<'EOF'
import json, os, sys
p, v = sys.argv[1], sys.argv[2]
try: d = json.load(open(p))
except Exception: d = {}
d.setdefault("schema", "kyty-graphics-settings-v1"); d.setdefault("title_id", "PPSA38500"); d.setdefault("version", "01.002.001")
vals = d.setdefault("values", {})
for k in ("lod_scale", "tex_lod_scale"):
    if v: vals[k] = round(min(1.5, max(0.5, float(v.replace(",", ".")))), 2)
    else: vals.pop(k, None)
open(p + ".tmp", "w").write(json.dumps(d, indent=1) + "\n"); os.replace(p + ".tmp", p)
print(json.dumps(vals))
EOF
}

case "${1:-status}" in
install)
	[ -n "${2:-}" ] && [ -x "$2" ] || { echo "usage: install <path to the built kyty_emulator>"; exit 1; }
	running && { echo "Close the game first."; exit 1; }
	[ -f "$APP/kyty_emulator.orig" ] || cp -a "$APP/kyty_emulator" "$APP/kyty_emulator.orig" || exit 1
	cp "$2" "$APP/kyty_emulator.new" && chmod +x "$APP/kyty_emulator.new" && mv "$APP/kyty_emulator.new" "$APP/kyty_emulator" || exit 1
	mkdir -p "$(dirname "$ENV")"; touch "$ENV"
	grep -q '^KYTY_AMM_VA_BATCH=' "$ENV" || echo 'KYTY_AMM_VA_BATCH=0' >> "$ENV"
	[ -f "$LIVE" ] || live 1
	echo "Installed; takes effect at the next launch. Original: $APP/kyty_emulator.orig" ;;
revert)
	running && { echo "Close the game first."; exit 1; }
	[ -f "$APP/kyty_emulator.orig" ] || { echo "No kyty_emulator.orig: nothing to put back."; exit 1; }
	mv "$APP/kyty_emulator.orig" "$APP/kyty_emulator" && sed -i '/^KYTY_AMM_VA_BATCH=0/d' "$ENV" && rm -f "$LIVE"
	echo "Original kyty_emulator back." ;;
demote)
	case "${2:-}" in on) live 1 ;; off) live 0 ;; *) echo "usage: demote on|off"; exit 1 ;; esac ;;
lod)
	case "${2:-}" in "") echo "usage: lod <0.5..1.5> | lod game"; exit 1 ;; game) lod "" ;; *) lod "$2" ;; esac ;;
status|*)
	[ -f "$APP/kyty_emulator.orig" ] && echo "kyty_emulator: backport (original kept)" || echo "kyty_emulator: as shipped"
	grep -h '^KYTY_AMM\|^KYTY_GRAPHICS' "$ENV" "$LIVE" 2>/dev/null
	[ -f "$GJSON" ] && echo "graphics settings: $(python3 -c "import json,sys;print(json.load(open(sys.argv[1])).get('values',{}))" "$GJSON" 2>/dev/null)"
	true ;;
esac
