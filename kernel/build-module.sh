#!/usr/bin/env bash
# Compile le module amdgpu du toolkit keyboardspecialist/bc250-steamos + LIVE_FLUSH
# (patchs 0036 + 0038 de MastaG/linux-cachyos-bc250, portés sur le noyau Valve 7.2.7)
# + interruptions EOP vers Kyty (patch 0024, bc250_gfx_eop_events, 0 = coupé par défaut ;
# l'activer avec eop-events.sh on).
#
# Prérequis : le toolkit est installé ET son module amdgpu a déjà été compilé une fois
# (bc250-audio-fix/patch-driver.sh) : il laisse un arbre noyau Valve patché et préparé
# dans bc250-audio-fix/valve-kernel. Testé avec le toolkit v0.40.1 et le noyau
# 7.2.7-valve2-2-neptune-72-g31504582a073 (SteamOS 3.9.5).
#
#   bash build-module.sh [dossier de travail]     (défaut : ~/bc250-liveflush-build, ~4 Go)
# Résultat : <dossier>/amdgpu-liveflush.ko.zst, vérifié par check-module.sh du toolkit.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
TK=${BC250_TOOLKIT_DIR:-$HOME/.local/share/bc250-fixes/bc250-steamos}/bc250-audio-fix
SRC=$TK/valve-kernel
WORK=${1:-$HOME/bc250-liveflush-build}
PATCH=$HERE/bc250-amdgpu-live-vm-flush-7.2.patch
REL=$(uname -r)
M=drivers/gpu/drm/amd/amdgpu

[[ $REL == 7.2.* ]] || { echo "noyau $REL : ce patch n'est porté que sur 7.2"; exit 1; }
[ -d "$SRC/$M" ] || { echo "arbre du toolkit introuvable : $SRC (lancer d'abord patch-driver.sh du toolkit)"; exit 1; }
grep -qsF "\"$REL\"" "$SRC/include/generated/utsrelease.h" \
    || { echo "l'arbre du toolkit n'est pas préparé pour $REL (relancer patch-driver.sh du toolkit)"; exit 1; }
# shellcheck source=/dev/null
source "$TK/build-env.sh"

mkdir -p "$WORK"; rm -rf "$WORK/ktree"
echo "copie de l'arbre du toolkit (~4 Go)..."
cp -a --reflink=auto "$SRC" "$WORK/ktree"
cd "$WORK/ktree"
if grep -qF bc250_flush_vmid "$M/amdgpu_gmc.h"; then
    echo "patch LIVE_FLUSH déjà présent"
else
    patch -p1 --fuzz=0 --dry-run -s -f < "$PATCH" \
        || { echo "le patch ne s'applique pas exactement : arbre différent (toolkit v0.40.x + Valve 7.2.7 attendus)"; exit 1; }
    patch -p1 --fuzz=0 -s < "$PATCH"
fi
EOP=$HERE/bc250-kfd-eop-events-7.2.7.patch
if grep -qF bc250_gfx_eop_events drivers/gpu/drm/amd/amdkfd/kfd_int_process_v10.c; then
    echo "patch EOP déjà présent"
else
    patch -p1 --fuzz=0 --dry-run -s -f < "$EOP" \
        || { echo "le patch EOP ne s'applique pas exactement : arbre différent"; exit 1; }
    patch -p1 --fuzz=0 -s < "$EOP"
fi
make M=$M clean
make -j"$(nproc)" M=$M modules
OUT=$WORK/amdgpu-liveflush.ko
cp "$M/amdgpu.ko" "$OUT"
strip --strip-debug "$OUT"
zstd -19 -q -f "$OUT" -o "$OUT.zst"; rm -f "$OUT"
bash "$TK/check-module.sh" "$OUT.zst" "$REL"
sha256sum "$OUT.zst"
echo "OK : $OUT.zst"
echo "Installer : bash $HERE/install-module.sh install $OUT.zst   (puis redémarrer)"
