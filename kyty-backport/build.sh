#!/bin/bash
# Builds KytyPS5-Native bce8746 (the nightly this setup runs) with the patches in ./patches, the way MastaG's CI builds
# the BC-250 AppImage (Ubuntu 24.04, clang, -march=x86-64-v3 -mtune=znver2, native upscaler, LTO), inside a distrobox
# container so SteamOS itself is not touched. No sudo on the host.
#
#   bash build.sh [work dir]          (default ~/kyty-backport-build)
#
# Result: <work dir>/KytyPS5-Native/_Build/linux/kyty_emulator. Install it with kyty-backport.sh.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${1:-$HOME/kyty-backport-build}
BOX=kyty-build
BASE=bce8746f

command -v distrobox >/dev/null || { echo "distrobox is needed (SteamOS ships it)"; exit 1; }
mkdir -p "$WORK"

# 1. Sources: MastaG's tree at bce8746 plus the patches.
if [ ! -d "$WORK/KytyPS5-Native/.git" ]; then
	git clone --branch bc250 https://github.com/MastaG/KytyPS5-Native.git "$WORK/KytyPS5-Native"
fi
cd "$WORK/KytyPS5-Native"
if ! git rev-parse -q --verify bc250-backport >/dev/null; then
	git checkout -q -b bc250-backport "$BASE"
	git -c user.name=build -c user.email=build@localhost am -q --committer-date-is-author-date "$HERE"/patches/*.patch
fi
git checkout -q bc250-backport
git submodule update --init --recursive --jobs 4

# 2. Toolchain: Ubuntu 24.04 like the CI. llvm-ar is needed by LTO; libstdc++ 14 by nativeShadow.cpp (the CI's).
if ! distrobox list 2>/dev/null | grep -q " $BOX "; then
	distrobox create --yes --name "$BOX" --image docker.io/library/ubuntu:24.04 --home "$WORK/box-home"
fi
distrobox enter "$BOX" -- bash -c 'command -v clang++ >/dev/null && command -v llvm-ar >/dev/null && dpkg -s libstdc++-14-dev >/dev/null 2>&1 || {
	sudo apt-get update -qq && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
		clang lld llvm libstdc++-14-dev cmake ninja-build glslang-tools pkg-config git \
		libasound2-dev libdbus-1-dev libgl1-mesa-dev libpulse-dev libudev-dev libwayland-dev libx11-dev libxcursor-dev \
		libxext-dev libxfixes-dev libxi-dev libxkbcommon-dev libxrandr-dev libxss-dev libxtst-dev wayland-protocols; }'

# 3. Configure (once: a second configure re-applies the zarchive patch and fails) and build.
distrobox enter "$BOX" -- bash -c "cd '$WORK/KytyPS5-Native' && export CFLAGS='-march=x86-64-v3 -mtune=znver2' CXXFLAGS='-march=x86-64-v3 -mtune=znver2' &&
	{ [ -f _Build/linux/build.ninja ] || cmake -S . -B _Build/linux -G Ninja -DKYTY_NATIVE_UPSCALER=ON -DCMAKE_BUILD_TYPE=Release \
		-DCMAKE_INTERPROCEDURAL_OPTIMIZATION=ON -DKYTY_BUILD_ORIGIN=Fork -DKYTY_BUILD_REPOSITORY=local/bc250-backport \
		-DKYTY_RELEASE_TAG=bce8746-backport -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++ -DKYTY_BUILD_LAUNCHER=OFF; } &&
	nice -n 10 cmake --build _Build/linux --target kyty_emulator virtual_memory_allocation_tests native_gpu_mapping_sync_tests --parallel"

# 4. Tests that cover the patches (no GPU needed).
"$WORK/KytyPS5-Native/_Build/linux/native_gpu_mapping_sync_tests" | tail -n 1
"$WORK/KytyPS5-Native/_Build/linux/virtual_memory_allocation_tests" | tail -n 1
echo "Built: $WORK/KytyPS5-Native/_Build/linux/kyty_emulator"
