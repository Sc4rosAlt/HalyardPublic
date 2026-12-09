# Origin and changes

Halyard is a variant of ReVIctory, under the same licence, GPL-3.0-or-later ([LICENSE](LICENSE)).

## Where the code comes from

| Project | Authors | What it brings |
|---|---|---|
| [ReVIctory](https://github.com/ReTerryDavis/ReVIctory) (GPL-3.0) | zeex64 (ReTerryDavis) and its PR contributors | The whole engine Halyard runs on since 2026-12-09: loader, system services, Direct3D 12.X on Direct3D 12, shader translator, FSR and DLSS, frame generation, saves |
| [VIctory](https://github.com/Marvisak/VIctory) | Marvisak and contributors | ReVIctory's base |
| [victory-fork](https://github.com/fxceless/victory-fork) | fxceless | ReVIctory's base |
| The forks ReVIctory credits | DexNom, Belobug, myokex, FQY55kai, TrustNo1 (Darner), lobomfz and contributors (VIctory-xmem), monte-alt (vesper), VIda, VIctory-AMD-UM, and the people named in [REVICTORY.md](REVICTORY.md) | Fixes and features ReVIctory adapted, with their commits kept in its history |
| [Neptune_VI](https://github.com/zm0kiemedia/Neptune_VI) | zm0kiemedia | The automatic A on the start screens (`VICTORY_AUTO_A`), rewritten |
| [larp-amd](https://github.com/iceboerg00/larp-amd) | iceboerg00 | Frame generation's context and rectangle in a larger back buffer (PR #622), through ReVIctory |

## What Halyard adds

- `halyard\`: the launcher (`menu.ps1`), its installer, the firewall check and block, the game-window helpers, and
  `make_branding.ps1`, which draws the Halyard start-screen logo and icon.
- The engine says Halyard: window title, start-screen logo, `victory.exe` icon, controller mod menu, F3 HUD.
- `VICTORY_AUTO_A`: A pressed for a while after the start, so the "press A" screens pass unattended.
- Frame generation leaves the game's cutscene bars out of the generation rectangle (`VICTORY_FRAMEGEN_BARS`), so
  no smeared strip of the scene shows in the bottom bar.

Each change is in [HALYARD.md](HALYARD.md) and in the commit that made it.
