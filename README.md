<p align="center">
  <img src="docs/brand/github/halyard-banner.svg" alt="Halyard" width="100%">
</p>

<p align="center">
  <b>Experimental Xbox Series X|S compatibility layer for Windows, built for <u>AMD Radeon</u> players.<br>
  Runs GTA VI (Xbox Series build 1.0.2.1) on a PC from <u>your own copy</u> of the game.</b>
</p>

<p align="center">
  <a href="LICENSE"><img alt="License GPL-3.0-or-later" src="https://img.shields.io/badge/license-GPL--3.0--or--later-blue"></a>
  <img alt="Windows 10/11" src="https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6">
  <img alt="Made for AMD Radeon" src="https://img.shields.io/badge/made%20for-AMD%20Radeon-ED1C24">
  <img alt="FSR 4 + frame generation" src="https://img.shields.io/badge/FSR%204-frame%20generation-ED1C24">
  <img alt="Work in progress" src="https://img.shields.io/badge/status-experimental-orange">
</p>

> [!IMPORTANT]
> **Halyard contains and ships no game files**, no keys, and no decryption or protection-bypass tools. You need
> your own, legally obtained copy of the game. Read the **[legal notice](MENTIONS-LEGALES.md)** (in French)
> before using this project.

---

## Contents

- [What is it?](#what-is-it)
- [Why AMD](#why-amd)
- [Status](#status)
- [Measured results](#measured-results)
- [Requirements](#requirements)
- [Install, step by step](#install-step-by-step)
- [Launcher options](#launcher-options)
- [Troubleshooting](#troubleshooting)
- [What Halyard adds](#what-halyard-adds)
- [Build it yourself](#build-it-yourself)
- [Credits and license](#credits-and-license)

## What is it?

Halyard is a **compatibility layer**: one program (`victory.exe`) that loads an Xbox Series (GDK / Scarlett)
game's own x64 executable natively on Windows, gives it the console system services it expects (`xgameruntime`,
`xmem`, DirectStorage, input, audio), and translates its rendering (Direct3D 12.X / `d3d12_xs` and its RDNA2
shaders, recompiled to DXIL) to the PC's Direct3D 12. The game itself is not modified: everything happens at run
time, from the files you provide.

Halyard is a GPL-3.0 **variant of [VIctory](https://github.com/Marvisak/VIctory)**, built on klbf-lab and the work
of many other open projects (see [NOTICE.md](NOTICE.md)).

## Why AMD

Most public builds are tuned on NVIDIA cards. Halyard is measured and tuned **on a mid-range AMD Radeon card**,
switch by switch, with A/B benchmarks:

- **AMD FSR 4** upscaling and **AMD FidelityFX frame generation** are wired in (option 1 of the launcher).
- The console's shaders run as **native wave64** on RDNA, as on the Xbox: no folding to 32 lanes.
- Every default in [`scripts/settings.ps1`](scripts/settings.ps1) is commented with what it measured on an
  RX 9060 XT. Settings that are faster on NVIDIA but slower on AMD are left off.
- Built for **16 GB Radeon cards and 24 GB of RAM**, not just 64 GB workstations.

NVIDIA cards work too, but nothing here was measured on them.

## Status

**Experimental.** The game boots, gets through its menus, and the cutscenes and the start of the story play in 3D.

| Stage | State |
|---|---|
| Executable runs | ✅ |
| First frame / main menu | ✅ (30 fps) |
| In the world (story mode loads and draws) | ✅ |
| Playable (character control) | ✅ prologue and first missions |
| Rendering | lit and textured; ray-traced lighting replaced by a stand-in (real RT available, very slow) |
| Stability | no crash in 32 benchmark runs since the 2026-12-02 fix (was about one run in 8) |

**Known issues:** frame drops on big loads, objects popping in late, slight flicker of subtitles with frame
generation, phone screen hard to read, black photo zoom.

## Measured results

Radeon **RX 9060 XT 16 GB** · Core **i5-14400F** · **24 GB RAM** · Windows 11 · Series S profile · FSR 4.
Benchmarks: 3-minute runs of the same prologue scene, alternated A/B, 4 or more pairs per setting.

| | Frames per second |
|---|---|
| Real frames, mean | **~18-19** (median ~19-23) |
| Real frames, slowest 10 % of the time | ~8 |
| With AMD frame generation (shown) | **~33-36** in calm scenes, ~15 in heavy ones |

## Requirements

| | Minimum tested | Notes |
|---|---|---|
| System | Windows 10 or 11, 64-bit | PowerShell 5.1 (built into Windows) |
| Graphics card | **AMD Radeon with 16 GB**, Direct3D 12 | Tuned on an RX 9060 XT (RDNA 4). FSR 4 frame generation needs the AMD DLLs (step 2). NVIDIA runs, not measured |
| Memory | 24 GB of RAM (32 GB recommended) | Windows page file on an SSD, system managed |
| Disk | SSD, ~20 GB free beside the game | For the shader and pipeline caches |
| The game | **Your own copy** | Halyard does not provide it |

## Install, step by step

1. **Unzip** Halyard into a folder of yours (for example `D:\Halyard`). Spaces in paths are fine.
2. **AMD FidelityFX DLLs** (otherwise a black picture in Series S mode): from AMD's official
   [FidelityFX SDK releases](https://github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/releases), take
   `amd_fidelityfx_upscaler_dx12.dll` and, for frame generation, `amd_fidelityfx_loader_dx12.dll` and
   `amd_fidelityfx_framegeneration_dx12.dll`. Put them in a folder named **`ffx`** inside the Halyard folder
   (`D:\Halyard\ffx\`). They are not in this zip: they belong to AMD, under their own license.
3. **Double-click `Lancer_Halyard.cmd`** (the launcher's menu is in French; the options are listed below).
   On the first start it asks for:
   - the game's executable (the `.exe` of **your** copy);
   - the game's data folder (the one holding `shaders.rpf`), if it isn't beside the exe;
   - `victory.exe`, if it isn't in `bin\` (prebuilt) or `target\release\` (after building).

   The answers are kept in `halyard-chemins.json`. Delete that file to give them again.
4. **Firewall:** Halyard refuses to start while `victory.exe` can reach the network. The launcher offers to block
   it for you: Windows then asks for administrator rights (rule "XSRT-BLOCK", inbound and outbound).
5. **Option 6, once:** shader preparation (a few minutes, CPU only).
6. **Option 1: play.** The window takes 30 s to 1 min to appear. On the first screen, press Enter (or A).
   The very first game stays on a black "compiling shaders" screen for a long time (10 to 30 min): that's normal.
7. **After that first game, option 7 once:** it prepares every effect met so far, so later games start fast.

> [!TIP]
> Keyboard and mouse: click in the window to capture the mouse for the camera (F9 releases it). Keys are read by
> position (W A S D on a QWERTY keyboard, Z Q S D on AZERTY). An Xbox controller works too. Don't minimise the
> window: Windows then suspends the game, and it closes.

## Launcher options

| Option | Menu label (French) | What it does |
|---|---|---|
| **1** | Jouer | Play: Series S profile, FSR 4 and AMD frame generation (smoothest on screen) |
| 2 | Jouer sans génération | Same without frame generation (real frames only, more direct controls) |
| 3 | Jouer en qualité basse | Low quality: less distant detail, small objects and shadows lowered, lower internal resolution (smoother in town) |
| 4 | Jouer en mode Series X | Series X profile (sharper picture, much slower, no AMD DLLs needed) |
| 5 | Jouer sans nettoyage | Without the memory cleanup (slower; kept as a fallback) |
| 6 | Préparer les shaders | Prepare the shaders (once, then after every update) |
| 7 | Préparer les effets | Prepare the effects: after a first game, compiles every effect the game used (~20 min the first time, resumes where it stopped) |
| 0 | Quitter | Quit |

Each game writes its log to `work\boot\` (`play_<date>_stderr.log`). The settings of each option are in
[`scripts/settings.ps1`](scripts/settings.ps1), commented with what was measured.

## Troubleshooting

| Symptom | Cause and fix |
|---|---|
| `error: unexpected argument '...' found` | Old launcher with a path containing a space: take the latest version. |
| "victory.exe n'est PAS bloqué dans le pare-feu" | Accept the offered block, or run `scripts\firewall_block.ps1 <path to victory.exe>` in an administrator PowerShell. |
| Black picture in Series S | The AMD DLLs are missing from `ffx\` (step 2), or use option 4. |
| Black screen, "compiling shaders" in the title | Normal on the first start: the card prepares the effects (10 to 30 min). Don't close it, the number in the title goes up. Afterwards, option 7 prepares everything ahead. |
| Very slow at the start of a game | Normal after an update: the driver prepares the effects. Options 6 and 7 help. |
| The game closes when the window is minimised | Console behaviour (suspend): keep the window open. |
| Windows SmartScreen blocks `victory.exe` | The exe isn't signed. Check its hash (`bin\SHA256.txt`), or build it yourself. |

To report a problem: attach the log `work\boot\play_..._stderr.log`, your graphics card, CPU and RAM.
**Never attach game files.**

## What Halyard adds

Latest work (2026-11-28 to 2026-12-02), all measured on the RX 9060 XT above:

- **Fix for the frame-allocator crash** (`title+0x4e9b54a`, a node of the title's frame allocator read as zero
  after a few minutes): a crash probe showed a late landing of GPU writes over the node; landings now spare the
  descriptor-heap slots the title wrote lately (`VICTORY_LAND_SPARES_SLOTS`, on).
- Descriptor-heap store hooks (`KLBF_HEAP_HOOKS`): **+10 %**.
- Finer memory windows (`VICTORY_WINDOW_KB=256`, `VICTORY_WINDOW_TAILS`): **+7 %**, median 19.5 → 23.1 fps.
- klbf's RX 9000 profile and spaced heap sweeps: **+6 %**, fewer stalls.
- Ports kept off by default, with their measurements in the commit log: `VICTORY_LAND_IN_PLACE`,
  `VICTORY_STREAM_BOUND` (after VIctory-SandBar), `KLBF_SETTLE_UNLOCKED`, `KLBF_WAIT_SPIN`.
- A simple launcher (`Lancer_Halyard.cmd`): play with or without frame generation, low quality, Series X
  profile, shader and pipeline preparation.

## Build it yourself

You need [Rust](https://rustup.rs) (the version is pinned by `rust-toolchain.toml`) and the Visual Studio C++ build
tools. Then:

```powershell
cargo build --release --locked -p victory
```

The exe lands in `target\release\victory.exe`, where the launcher finds it by itself. Details: [BUILD.md](BUILD.md).
Code architecture: [docs/architecture.md](docs/architecture.md).

## Credits and license

Halyard reuses, under their licenses, code from many projects: VIctory, klbf-lab, victory-amd, victory-gta6,
VIctory-NVIDIA, VIctory-SandBar, ScarlettPort and others. The full list, with what each one brings, is in
**[NOTICE.md](NOTICE.md)**. Thanks to all their authors.

License: **[GPL-3.0-or-later](LICENSE)**. You may use, study, modify and redistribute this code, as long as you keep
this license and provide the source code of what you distribute.

Trademarks: Xbox, Xbox Series X and Xbox Series S are trademarks of Microsoft. AMD, Radeon and FidelityFX are
trademarks of Advanced Micro Devices. Other trademarks belong to their owners. **Halyard is not affiliated with,
endorsed or sponsored by Microsoft, AMD, Rockstar Games, Take-Two Interactive, or any game publisher.**
