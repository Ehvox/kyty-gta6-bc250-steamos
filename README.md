# kyty-gta6-bc250-steamos: KytyPS5-Native + GTA VI on BC-250 with SteamOS

What I use to run MastaG's KytyPS5-Native (`18d977c85`, nightly `bc250-nightly-20261229-1403-18d977c`) on stock SteamOS on an AMD BC-250: Kyty settings, one patch and the build, a kernel module, scripts, and measurements. This repository does not contain Kyty itself.

- Kyty: [MastaG/KytyPS5-Native](https://github.com/MastaG/KytyPS5-Native) (`bc250`), a fork of [superkeka/KytyPS5-Native](https://github.com/superkeka/KytyPS5-Native)
- BC-250 toolkit for SteamOS: [keyboardspecialist/bc250-steamos](https://github.com/keyboardspecialist/bc250-steamos) v0.40.1
- Kernel patches: [MastaG/linux-cachyos-bc250](https://github.com/MastaG/linux-cachyos-bc250) (0036 + 0038, ported here)

Use only game files you obtained legally.

## Machine

| | |
|---|---|
| Board | AMD BC-250 (Cyan Skillfish, gfx1013), 40 CU and 8 cores unlocked, watercooled |
| OS | SteamOS 3.9.5, kernel `7.2.7-valve2-2-neptune-72-g31504582a073`, updates blocked |
| Toolkit | bc250-steamos v0.40.1, GTT 14 GiB (`ttm.pages_limit=3670016`) |
| Clocks | GPU 2230 MHz, CPU 3900 MHz @ 1300 mV (toolkit `cpu-oc`, scale -21) |
| Game | GTA VI (PPSA38500), `.zar` converted to KYL4 on a USB NVMe SSD (UAS), 1080p, FSR3 2x (30 real + 30 generated fps), VRR on |

## Contents

| Path | What |
|---|---|
| `env/PPSA38500` | Kyty settings for GTA VI → `~/.config/KytyPS5-Native/env/PPSA38500` |
| `env/PPSA38500.graphics.json` | GTA VI graphics settings used here (LOD 0.70, `max_tex_upgrades` 3) → `~/.config/KytyPS5-Native/graphics/` |
| `kyty-backport/` | the one patch left on 18d977c85 (the GTA VI graphics settings file is re-read while the game runs), the build with clang 23 and MastaG's profile (distrobox) and an install/revert script. See [its README](kyty-backport/README.md) |
| `kyl4/kyl4-convert.sh` | converts the game's `.zar` from zstd to KYL4 (LZ4) with Kyty's `kyl4conv` |
| `kernel/bc250-amdgpu-live-vm-flush-7.2.patch` | MastaG's live VM flush op (0036 + 0038) ported to Valve 7.2.7 on top of the toolkit's amdgpu patches. Author: MastaG |
| `kernel/build-module.sh` | builds the toolkit's amdgpu module plus that patch (copies the toolkit's prepared tree, about 4 GB) |
| `kernel/install-module.sh` | installs it (`status` / `install <module>` / `revert`), backs up the toolkit module first |
| `kernel/bc250-kfd-eop-events-7.2.7.patch` | MastaG's 0024 (`bc250_gfx_eop_events`): EOP interrupts of every ring reach Kyty as KFD events / an EOP log, instead of Kyty's relay queue. Ported to 7.2.7, built by `build-module.sh`. Author: MastaG |
| `kernel/eop-events.sh` | turns it on (`on [1\|2]`, default 2) or off through `/etc/modprobe.d` + initramfs; reboot after |
| `system/bc250-noupdate.sh` | blocks or unblocks SteamOS system updates (atomupd + update hosts) |
| `system/bc250-journald10s.sh` | journald writes to disk every 10 s, so a hard freeze keeps the kernel log |
| `system/bc250-vrr.sh` + `.service` | keeps gamescope's VRR on in game mode |
| `diagnostics/` | black box (sensors every second, synced to disk), heartbeat, a per-session tracer for Kyty sessions (`tracesync.sh` + `microwatch.sh`), a pointer logger, and frame-time analysis scripts (`compare-windows.py`: stutters, memory and disk per time window and per disk throughput; `frame-breakdown.py`: what slow frames spend their time on) |

## Install order

1. Install the toolkit and its patched amdgpu module, and set GTT to 14 GiB. Reboot and check.
2. Install Kyty (MastaG nightly `18d977c`) and copy `env/PPSA38500`. Optional: build and install the patched Kyty (`kyty-backport/`), convert the game to KYL4 (`kyl4/`).
3. LIVE_FLUSH module:
   1. `bash kernel/build-module.sh`
   2. `bash kernel/install-module.sh install ~/bc250-liveflush-build/amdgpu-liveflush.ko.zst`
   3. Reboot.
   4. Check that Kyty's log shows `live VM flush on` and that `/sys/module/amdgpu/parameters/bc250_vm_flush_stats` counts calls.
   5. EOP interrupts (same module): `bash kernel/eop-events.sh on`, reboot. Kyty's log then shows
      `the graphics queue's interrupts with context ids are raised by the GPU (EOP log), context id 0 too`
      instead of `through the relay queue (stock amdgpu)`. `eop-events.sh off` + reboot goes back.
4. Optional:
   - `bash system/bc250-noupdate.sh` (an update replaces the kernel; the module must then be rebuilt)
   - `sudo bash system/bc250-journald10s.sh`
   - the user services: copy each script to `~/.local/bin`, each unit to `~/.config/systemd/user`, then run `systemctl --user enable --now …`

## What the module does

KytyPS5-Native streams GTA's GPU command buffers in chains. Without the op, each page-table update ends the chain (about 2,500 times per session). With `AMDGPU_VM_OP_BC250_FLUSH`, Kyty makes the update visible to the GPU work already running and the chain continues. `KYTY_NATIVE_GPU_STREAM_LIVE_FLUSH` defaults to 2 for GTA.

The module had more than 5 h of play by 2026-12-10:
- about 4 M flushes;
- flush timeouts only in the first seconds of a session, while loading;
- no `Timeout waiting for VM flush` in the kernel log.

The op is inert unless userspace calls it, and `amdgpu.bc250_vm_flush=0` refuses it.

## Kyty 18d977c85 (2026-12-29)

What it brings for GTA VI since bce8746, from MastaG's branch:

- `KYTY_NATIVE_GPU_EMIT_STOP=1` (default for GTA VI): explosions no longer work out particles that have no place left. Its author, huma0xB, measured 3.2 to 3.7 ms of GPU time less per frame in the heaviest scenes, on 01.002.001. Not measured here yet.
- `KYTY_GEM_LOCKFREE_READ=1` (default): less waiting on the GPU memory lock while driving.
- AMM GTT reclamation (`KYTY_AMM_DEMOTE`) and the GTA VI graphics settings with their menu page, which this repository used to backport.
- Kyty's Vulkan renderer and its former Home menu are gone; the game pauses while the Home menu is open (`KYTY_MENU_PAUSE=0` turns that off).

MastaG supports CachyOS with his own kernel and Mesa only. On SteamOS this is at your own risk.

The measurements below were made on bce8746.

## Measured settings (2026-12-10)

Frame times come from `KYTY_NATIVE_GPU_FLIP_TRACE`, on real frames only (30 fps target), with pauses and mouse moves excluded.

| Setting | p99 frame | frames > 37 ms | frames > 50 ms | 1 % low | Verdict |
|---|---|---|---|---|---|
| reference (31 min) | 42.2 ms | 71/min | 2.0/min | 21.6 fps | |
| `STREAM_REHEAD=1` | — | — | — | — | 0 reheads with LIVE_FLUSH: no effect |
| `FLUSH_FIRST=1` | 42.5 ms | 84/min | 1.0/min | 21.7 fps | no gain |
| `APR_FADVISE=random` | 42.5 ms | 87/min | 2.8/min | 20.5 fps | kept (much heavier streaming in that run; fewer stutters per disk-bound frame) |
| **`FLIP_SUBMIT_DEPTH=2`** | **36.4 ms** | **14/min** | **0.2/min** | **25.4 fps** | **kept**: smoother pacing |
| `WAIT_SPIN_US=50` (with DEPTH 2) | 38.6 ms | 39/min | 0.15/min | 24.5 fps | no gain |

Other findings:
- `KYTY_NATIVE_GPU_VA_BATCH` needs CachyOS patch 0032, so it does nothing on SteamOS. Kyty says so in its log.
- `KYTY_APR_LOOKAHEAD` accepts only 0 to 3. `4` is read as 0 (no read-ahead), and GTA already uses 3.
- Moving the mouse pointer (for example from a controller's trackpad mapped to a mouse) drops the game to about 8 fps while the cursor moves. The GPU and the game are on time; the display pacing collapses. Disable the trackpad mouse in Steam Input for the game.
- `KYTY_NATIVE_GPU_FLIP_TRACE=1` writes `data/flips.csv` only together with `KYTY_NATIVE_GPU_FLIP_STATS=1` in this build.
- Never enable `KYTY_THREAD_RT` / `KYTY_GPU_RT` on SteamOS. `sched_rt_runtime_us` equals the period, so a looping real-time thread can hard-lock the board.

## Memory and disk (2026-12-12)

The small freezes left after the settings above come from memory, not from the GPU. The game keeps 11-12 GB in GTT out
of 16 GB, which leaves 1.4-1.9 GB of page cache for a 243 GB `.zar`. When the game streams a new area (driving fast,
the city), pages it just read are evicted and read again: frames > 50 ms line up with seconds of 5,000-17,000 page
cache re-reads, 4-6x the disk throughput and 3x the major page faults of smooth seconds, at the same CPU pressure.

| Change | Result |
|---|---|
| Samsung T7 (USB NVMe, UAS) instead of a SATA SSD in a Bulk-Only USB enclosure | data on time (textures no longer late), but in bursts: more short stutters while streaming |
| `KYTY_ARCHIVE_IO_THREADS=2` (decompression threads, default 4) | frames > 37 ms at > 70 MB/s: 72 % → 55 % |
| `.zar` → KYL4 (LZ4) | CPU pressure (PSI) 11 → 7; 243.5 → 272.5 GB, 33 min to convert |
| `KYTY_AMM_DEMOTE` (backport) | GTT -0.8 GB, RAM available +0.7 GB, re-reads -25 %; gives memory back after the city |
| no Claude Code / other apps (≈ 200 MB) | +60 MB available: the kernel refills the cache at once; no effect |
| GTA VI graphics settings (backport): LOD + texture LOD 0.70, `max_tex_upgrades` 3 | city, same session: frames > 50 ms 27.3 → 2.6 / min, > 37 ms 513 → 377 / min (details in `kyty-backport/README.md`) |
| EOP interrupts (`bc250_gfx_eop_events=2`) | city, same settings, after a reboot: frames > 37 ms 377 → 143 / min, 1 % low 21.6 → 22.9 fps, with more disk reads (39.9 vs 34.8 MB/s); translate 10.0 → 7.0 ms, submit 10.9 → 7.6 ms per normal frame; no kernel errors. Different route, one session |

Open areas are smooth (frames > 50 ms under 1/min). With the last two rows the city is much better too, though not stutter-free. Not useful here:
`KYTY_APR_FADVISE` (plain files only, not `.zar` members), `KYTY_ZAR_READAHEAD` (fills the cache with bytes never read),
`KYTY_APR_DIRECT` (not for `.zar` members), `KYTY_NATIVE_GPU_BLOCK_MIB=8` (GTT unchanged), swappiness (Kyty's
memory is not swappable; ~180 MB of other anonymous memory).

## License

GPL-2.0 (see `LICENSE`). The patch is GPL-2.0, like the kernel.
