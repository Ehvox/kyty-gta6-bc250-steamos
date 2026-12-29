# KytyPS5-Native 18d977c85 + one patch

One patch on top of MastaG's `bc250` branch at `18d977c85` (2026-12-29, nightly
`bc250-nightly-20261229-1403-18d977c`), the version this setup runs:

| Patch | What |
|---|---|
| 0001 | the GTA VI graphics settings file is re-read while the game runs (every 60 frames, when its date changes) and its live values applied, so settings can be changed from a shell, without the menu |

Until 2026-12-12 this folder held nine patches for the nightly `bce8746`: AMM GTT reclamation and the GTA VI graphics
settings with their menu page, taken from MastaG's newer tree. They are all in his branch now; the old patches are in this
repository's history (commit `7570095`). GPL-2.0, like Kyty.

## Build and install

```bash
bash kyty-backport/build.sh                 # distrobox Ubuntu 24.04 + clang 23, like MastaG's CI; about 10 min
bash kyty-backport/kyty-backport.sh install ~/kyty-backport-build/KytyPS5-Native/_Build/clang23/kyty_emulator
```

Install the matching nightly first and start it once: only `kyty_emulator` is replaced, the rest must be of the same commit.
`install` keeps the shipped binary as `appimage/kyty_emulator.orig` (`revert` puts it back), adds `KYTY_AMM_VA_BATCH=0` to
`env/PPSA38500` and turns `KYTY_AMM_DEMOTE` on in the live file. The AppImage only copies its program again when its
version changes, so the binary stays in place until Kyty is updated. After an update, delete the old `kyty_emulator.orig`
before installing again.

Notes from building it on SteamOS:
- MastaG's profile (`tools/pgo/kyty.profdata`) is only readable by clang 23; Ubuntu's clang 18 builds without it.
- `nativeShadow.cpp` only compiles with GCC 14's libstdc++, hence `libstdc++-14-dev`.
- A second `cmake` configure in the same build directory fails (the zarchive patch is applied again): configure once, or
  delete `_Build/clang23` first.
- Close everything large while it builds: with 9 GB free it goes through, with a game open it does not.

## Use

- In game: Home menu (F10 / PS) → **Settings** → **Game**: one row per setting with the game's value and yours; Left/Right change it;
  **Apply** (live settings), **Save** (next launches), **Restore** (the game's values).
- From a shell while the game runs: `kyty-backport.sh demote on|off`, `kyty-backport.sh lod 0.8` / `lod game`.
- `KYTY_GRAPHICS_SETTINGS=0` in `env/PPSA38500` turns the graphics settings module off.

## Measured with bce8746 (GTA VI, 1080p, FSR3 2x, game on a KYL4 `.zar`, 2026-12-12)

`KYTY_AMM_DEMOTE` switched live during one session (frame times from `KYTY_NATIVE_GPU_FLIP_TRACE`):

| | GTT | RAM available | page cache re-reads | frames > 37 ms while the disk reads > 70 MB/s |
|---|---|---|---|---|
| without the patches (zstd `.zar`, earlier session) | 11.95 GB | 1.4-1.6 GB | 2,477/s | 42 % |
| DEMOTE on (20.7 min) | 11.17 GB, then 12.3 GB in the city | 2.2 GB | 2,239/s | 30 % |
| DEMOTE off (5.6 min, city) | stays at 12.3 GB | 1.2 GB | 5,016/s | 39 % |
| DEMOTE on again | 11.9 → 11.2 GB within a minute | 1.7-1.9 GB | | |

- Demotion costs under 1 ms per call; ~1.6 GB went back during the first load.
- The remaining city stutters are CPU-side: frames > 50 ms have 2.5x the translate time and 4x the major page faults of
  normal frames, at the same GPU time. The page cache still cannot hold what the city streams; the LOD settings
  (`lod_scale`, `tex_lod_scale`) are the next thing to measure.

### Graphics settings, one at a time (same session, city, 2026-12-12)

`graphics-tests/gfx-sequence.sh` writes the settings file every 10 minutes (Kyty re-reads it within ~2 s);
`gfx-test-auto.sh` waits for the game to start first; `gfx-step.sh` runs a single step. The first 2 minutes of
each step are left out: every LOD change starts a wave of streaming.

| Step (~8 min measured each) | frames > 37 ms / min | > 50 ms / min | 1 % low (fps) | read from disk |
|---|---|---|---|---|
| `lod_scale` + `tex_lod_scale` 0.80 (reference) | 513 | 27.3 | 19.4 | 20.6 GB |
| 0.80 + `max_tex_upgrades` 3 | 473 | 12.2 | 20.4 | 20.6 GB |
| 0.80 + `small_cull_threshold` 1.30 | 819 | 39.7 | 18.9 | 19.9 GB |
| 0.70 | 382 | 8.3 | 20.7 | 13.0 GB |
| **0.70 + `max_tex_upgrades` 3** | **377** | **2.6** | **21.6** | 14.9 GB |

- `small_cull_threshold` 1.30 is worse everywhere, even when the disk is idle. Avoid it.
- 0.70 shows nothing blurrier in play. Kept: `env/PPSA38500.graphics.json` →
  `~/.config/KytyPS5-Native/graphics/PPSA38500.graphics.json`.
- Earlier, LOD 0.80 alone against the game's 1.00 (two sessions, same area): frames > 50 ms 8.9 → 3.5 / min.
