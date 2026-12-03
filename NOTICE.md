# Origin and changes

Halyard is a variant of VIctory, under the same license, GPL-3.0-or-later.

## Where the code comes from

| Project | Authors | What it brings |
|---|---|---|
| [VIctory](https://github.com/Marvisak/VIctory) | Marvisak and contributors | The whole base: loader, system services, Direct3D 12.X on Direct3D 12, shader translator, formats |
| victory-fork | fxceless | Fixes to draw the game world |
| [victory-amd](https://github.com/myokex/victory-amd) | myokex | Fixes for AMD cards (Halyard's starting point) |
| [victory-gta6](https://github.com/fxceless/victory-gta6) | fxceless, with fixes by triippywhale, Flyander, AscilCH and others | The first world room drawn right, depth test, texture levels on demand, cache prefill (merged 2026-11-25) |
| [klbf-lab](https://github.com/PastiiJay/klbf-lab) | PastiiJay | The current base (since the afternoon of 2026-11-25): AMD fixes, pipeline prebuild, Series S mode |
| [victory-perf](https://github.com/vitutu1/victory-perf) | vitutu1, after ScarlettPort (ZigZagBoi1) | The stand-in lighting (`VICTORY_AMBIENT_STUB`, `VICTORY_SHADOWMASK_STUB`, `VICTORY_EXPOSURE_STUB`) |
| [ScarlettPort](https://github.com/ZigZagBoi1/ScarlettPort) (engine/, GPL-3.0-or-later) | ZigZagBoi1 and contributors | The list of the 41 programs used only for ray tracing, and their skip (`VICTORY_BVH_INPUT_SKIP`, PR 399) |
| [VIctory-6700XT](https://github.com/kyokyotosh/VIctory-6700XT) (GPL-3.0) | kyokyotosh | Placed-texture table read under a shared lock, reused readback buffers (f3c48099) |
| [VIctory-NVIDIA](https://github.com/trustno1-coder/VIctory-NVIDIA) (GPL-3.0) | trustno1-coder and contributors | `VICTORY_RAYMISS_LEFT_OUT` (PR 428), `is_miss`, `VICTORY_KEEP_SHOWN=checked` (PR 280), chunked upload and shared buffers (95509b9, rewritten); through klbf-lab: `KLBF_HEAP_HOOKS` (28403581, derkoch1337), `KLBF_SETTLE_UNLOCKED` (3a943dad, 101Leafy), `KLBF_WAIT_SPIN` (a115e71c, 1mosce) |
| [VIctory-SandBar](https://github.com/SandBar-developer/VIctory-SandBar) (GPL-3.0) | SandBar-developer | Hand ports: `VICTORY_STREAM_BOUND` (e41420457), `VICTORY_LAND_IN_PLACE` level 1 (116689d0f); the finer-window settings it measured (`VICTORY_WINDOW_KB=256`, `VICTORY_WINDOW_TAILS`) |
| [VIctory-xmem](https://github.com/lobomfz/VIctory-xmem) (GPL-3.0) | lobomfz and contributors | Guard remaps taken in parts of 256 (ba02ef7); the texture queue kept by due frame (00e353f, rewritten) |
| [ReVIctory](https://github.com/ReTerryDavis/ReVIctory) (GPL-3.0) | zeex64 (ReTerryDavis) | Swap chain buffer count and tearing switches, `VICTORY_SWAP_BUFFERS`, `VICTORY_TEARING` (after ea1c570) |
| [Neptune_VI](https://github.com/zm0kiemedia/Neptune_VI) | zm0kiemedia | Ideas: pages already in place not remapped (`VICTORY_REMAP_SAME`), card time measurement |
| gta6-victory-pc | nyalone | Placed-view shape leak, AMD compiler fixes, early depth |
| VIctory-7900XTX, VIctory-Belobug-AMD (repositories since removed) | avatarmanz, Belobug | First AMD measurements and fixes, protection against the AMD compiler crash |
| [VIctory-Hydra](https://github.com/ToLIManl/VIctory-Hydra) (GPL-3.0) | ToLIManl | Texture detiling on the card, ported by klbf-lab (`KLBF_GPU_DETILE`) |
| OP-lite / victory-scarlett | Op-lite | Series X profile, allocator, memory leak fixes (through klbf-lab) |
| foxhound, CGBJ, cool_fox and others | fork contributors | Fixes credited in code comments where they are used |

Each port is noted in its commit message and, most of the time, in a code comment at the same place. klbf-lab's
version history is in [CHANGELOG.md](CHANGELOG.md).

## What Halyard changes

- klbf-lab base, plus: `VICTORY_TITLE_DIR`; victory-perf's stand-in lighting; the ray-tracing structures' view
  address (after VIctory #2098); the launcher `Lancer_Halyard.cmd` and `scripts/launch.ps1`.
- The merge of `victory-gta6` into the AMD base ("Merge victory-gta6" commit). Where both forks had written the same
  fix, `victory-gta6`'s is kept (texture ranges, depth test, view heap size, shader cache key, pages shown at several
  addresses). From `victory-amd` what is its own is kept: compute dispatches sent in parts, textures from a mip
  level on, buffer views cut at their end, late texture catch-up and the `victory warm` command (`warm_caches`).
- `apps/victory/src/run.rs`: `VICTORY_TITLE_DIR` names the game's data folder when the executable lies elsewhere.
  The game folder thus stays read-only and is never modified.
- `xtask/src/policy.rs`: also allows `py`, `svg` and `html` files, all written here.
- `scripts/`: firewall block (`firewall_block.ps1`, `check_blocked.ps1`), controlled launch (`run_safe.ps1`),
  window captures (`watch_frames.ps1`), a key sent to the game window (`press_key.ps1`), A/B benchmark (`bench.ps1`).
- Card memory: reduced textures placed in shared heaps, small textures and small buffers grouped instead of 2 MiB
  each (`VICTORY_CAPPED_IN_HEAPS`, `VICTORY_SMALL_PLACED`, `VICTORY_PLACED_BUFFERS`, `VICTORY_BUFFER_POOL`), a
  memory reservation that lets the page file grow.
- Picture: eye reflections, multicoloured arms, klbf-lab's anti-flicker, ray-tracing preparation skipped when it is
  off.
- Speed: game threads left to Windows (`VICTORY_AFFINITY=free`), destroyed objects handled aside, lock-free memory
  guards, copy lists kept up to date, heap pass done at submit, texture table walked in pieces, unmapping in pieces.
  Each setting is commented, with its measurement, in `scripts/settings.ps1`.
- Stability: the frame-allocator crash at `title+0x4e9b54a` found with a crash probe and fixed: landings of the
  card's late bytes spare the descriptor-heap slots the title wrote lately (`VICTORY_LAND_SPARES_SLOTS`).
- `scripts/paths.ps1`: the paths asked on the first start; arguments quoted for victory.exe.
- `README.md`, `NOTICE.md` in English; `MENTIONS-LEGALES.md` (legal notice) in French. VIctory's original README is
  in `docs/VICTORY_README.md`, klbf-lab's in `docs/KLBF_README.md`.
