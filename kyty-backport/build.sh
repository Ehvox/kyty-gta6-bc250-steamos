#!/bin/bash
# Builds KytyPS5-Native 18d977c85 (MastaG's bc250 branch, nightly bc250-nightly-20261229-1403-18d977c) with the patch in
# ./patches, the way MastaG's CI builds the BC-250 AppImage (Ubuntu 24.04, clang 23 with his profile, -march=x86-64-v3
# -mtune=znver2, native upscaler, LTO), inside a distrobox container so SteamOS itself is not touched. No sudo on the host.
#
#   bash build.sh [work dir]          (default ~/kyty-backport-build)
#
# Close the game and other large programs first: linking takes several GB of RAM.
# Result: <work dir>/KytyPS5-Native/_Build/clang23/kyty_emulator. Install it with kyty-backport.sh.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${1:-$HOME/kyty-backport-build}
BOX=kyty-build
BASE=18d977c85
UAPI=$WORK/uapi-7.3

command -v distrobox >/dev/null || { echo "distrobox is needed (SteamOS ships it)"; exit 1; }
mkdir -p "$WORK"

# 1. Sources: MastaG's tree plus the patch.
if [ ! -d "$WORK/KytyPS5-Native/.git" ]; then
	git clone --branch bc250 https://github.com/MastaG/KytyPS5-Native.git "$WORK/KytyPS5-Native"
fi
cd "$WORK/KytyPS5-Native"
if ! git rev-parse -q --verify "bc250-$BASE" >/dev/null; then
	git checkout -q -b "bc250-$BASE" "$BASE"
	git -c user.name=build -c user.email=build@localhost am -q --committer-date-is-author-date "$HERE"/patches/*.patch
fi
git checkout -q "bc250-$BASE"
git submodule update --init --recursive --jobs 4

# 2. Toolchain: Ubuntu 24.04 and clang 23 (apt.llvm.org), like the CI. Older clangs cannot read the profile.
if ! distrobox list 2>/dev/null | grep -q " $BOX "; then
	distrobox create --yes --name "$BOX" --image docker.io/library/ubuntu:24.04 --home "$WORK/box-home"
fi
distrobox enter "$BOX" -- bash -c 'set -e; [ -x /usr/lib/llvm-23/bin/clang++ ] && dpkg -s libstdc++-14-dev rsync >/dev/null 2>&1 && exit 0
	sudo apt-get update -qq; sudo apt-get install -y -qq --no-install-recommends ca-certificates curl
	sudo mkdir -p /etc/apt/keyrings
	curl -fsSL --retry 3 https://apt.llvm.org/llvm-snapshot.gpg.key | sudo tee /etc/apt/keyrings/llvm.asc >/dev/null
	echo "deb [signed-by=/etc/apt/keyrings/llvm.asc] https://apt.llvm.org/noble/ llvm-toolchain-noble-23 main" | sudo tee /etc/apt/sources.list.d/llvm-23.list >/dev/null
	sudo apt-get update -qq
	sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
		clang-23 lld-23 llvm-23 libstdc++-14-dev cmake ninja-build glslang-tools pkg-config git make gcc rsync xz-utils \
		libasound2-dev libdbus-1-dev libgl1-mesa-dev libpulse-dev libudev-dev libwayland-dev libx11-dev libxcursor-dev \
		libxext-dev libxfixes-dev libxi-dev libxkbcommon-dev libxrandr-dev libxss-dev libxtst-dev wayland-protocols \
		libxcb1-dev libxcb-dri3-dev libxcb-present-dev libx11-xcb-dev'

# 3. Kernel 7.3's UAPI headers (amdgpu / KFD interfaces that Ubuntu's are too old for), as in the CI. Compile time only.
if [ ! -d "$UAPI/include" ]; then
	curl -fsSL --retry 3 -o "$WORK/linux-7.3.tar.xz" https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-7.3.tar.xz
	echo "87363c24f10e06321eb362765521094e94471f6bff8bce2d6b3e40f39f004953  $WORK/linux-7.3.tar.xz" | sha256sum -c --quiet -
	mkdir -p "$WORK/linux-7.3" && tar -xJf "$WORK/linux-7.3.tar.xz" -C "$WORK/linux-7.3" --strip-components=1
	distrobox enter "$BOX" -- make -s -C "$WORK/linux-7.3" ARCH=x86_64 INSTALL_HDR_PATH="$UAPI" headers_install
	rm -rf "$WORK/linux-7.3" "$WORK/linux-7.3.tar.xz"
fi

# 4. Configure (once: a second configure re-applies the zarchive patch and fails) and build.
F="-march=x86-64-v3 -mtune=znver2 -isystem $UAPI/include"
distrobox enter "$BOX" -- bash -c "cd '$WORK/KytyPS5-Native' && export PATH=/usr/lib/llvm-23/bin:\$PATH CFLAGS='$F' CXXFLAGS='$F' &&
	{ [ -f _Build/clang23/build.ninja ] || cmake -S . -B _Build/clang23 -G Ninja -DKYTY_NATIVE_UPSCALER=ON -DCMAKE_BUILD_TYPE=Release \
		-DCMAKE_INTERPROCEDURAL_OPTIMIZATION=ON -DKYTY_BUILD_ORIGIN=Fork -DKYTY_BUILD_REPOSITORY=local/bc250-backport \
		-DKYTY_RELEASE_TAG=$BASE-backport -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++ -DKYTY_BUILD_LAUNCHER=OFF; } &&
	nice -n 10 cmake --build _Build/clang23 --target kyty_emulator --parallel"
echo "Built: $(find "$WORK/KytyPS5-Native/_Build/clang23" -name kyty_emulator -type f | head -1)"
