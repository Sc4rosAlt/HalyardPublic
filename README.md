# Halyard

Halyard plays **your own copy** of Grand Theft Auto VI for Xbox Series X|S on a Windows PC. It is the
[ReVIctory](https://github.com/ReTerryDavis/ReVIctory) compatibility layer (GPL-3.0) with a launcher of its own:
one button to play, presets that were measured, a nickname with its own saves, a clean stop, and the game window,
icon and start screen named Halyard.

No game file, key or console file is included or provided: you need your own lawfully obtained copy
([MENTIONS-LEGALES.md](MENTIONS-LEGALES.md)).

**En français :** voir [Installer en 5 minutes](#installer-en-5-minutes) juste en dessous.

## Installer en 5 minutes

1. **Télécharge** le dernier zip (bouton *Code* → *Download ZIP*, ou la page *Releases*) et **décompresse-le**
   où tu veux, par exemple `C:\Halyard`. Pas dans le dossier du jeu.
2. **Double-clique sur `Installer_Halyard.cmd`.** Il pose un raccourci *Halyard* sur le bureau et dans le menu
   Démarrer, puis ouvre le menu. Rien n'est téléchargé, rien n'est écrit dans le dossier du jeu.
3. **Le jeu** : le menu le cherche tout seul (à la racine de tes disques et dans `XboxGames`). S'il ne le trouve
   pas, le gros bouton dit **CHOISIR LE JEU** : montre-lui le dossier de ta copie, celui où se trouvent
   `MicrosoftGame.config` et `game_scarlett_master.exe` (le dossier du jeu lui-même, ou son sous-dossier `Content`).
4. **Le pare-feu** : clique sur **Bloquer (administrateur)** quand le menu le propose. Le jeu tourne hors ligne et
   ne doit jamais aller sur Internet ; le menu vérifie ce blocage à chaque lancement.
5. **JOUER.** La première fois, le menu demande ton **pseudo** (le nom que le jeu affiche, avec ses propres
   sauvegardes). Le tout premier lancement est long : le moteur traduit les effets du jeu pour ta carte graphique
   (*Préparer les effets d'abord*, dans la flèche à côté de JOUER, le fait à l'avance).

Pour désinstaller : supprime le dossier, les deux raccourcis *Halyard*, et `%LOCALAPPDATA%\Halyard` (tes réglages,
tes sauvegardes et le cache des effets ; garde `partie\victory_data` si tu veux tes sauvegardes).

## What you need

| | |
|---|---|
| Windows | Windows 11 x64 (Windows 10: ReVIctory's own launcher, `victory.exe` alone, installs the D3D12 Agility SDK it needs) |
| Processor | x64 with AVX2 |
| Graphics | Direct3D 12, Shader Model 6.6 and mesh shaders: AMD Radeon RX 7000 / 9000 (tested: RX 9060 XT), NVIDIA RTX 20 and newer (less tested) |
| Memory | 24 GB tested, 32 GB recommended, and a page file of 32 GB or more |
| Disk | Your copy of the game, plus a few GB for the effects cache |
| The game | Your own copy, with `game_scarlett_master.exe` next to `MicrosoftGame.config` |

## Measured on the test PC

AMD Radeon RX 9060 XT, Intel Core i5-14400F, 24 GB, the game's world (cutscene, then driving a boat):

| Preset | Cutscene | Driving the boat |
|---|---|---|
| Conseillé (Series S, game's own upscaling, no frame generation) | 28 fps | 24 fps |
| Génération d'images (FSR 4 Quality + AMD frame generation) | ~59 shown (30 real) | ~54 shown (28 real) |

## The launcher

- **JOUER** starts the game with the chosen preset and nickname; the arrow beside it picks another preset or
  nickname in one click. While you play, the button brings the game back to the front, and the arrow stops it
  cleanly (the game finishes writing its save, as on the console) or, if it hangs, forcibly.
- **Presets**: Conseillé (Series S, uncapped), Génération d'images (FSR 4 Quality + frame generation, 30 real
  frames, about 60 shown), Image fine (Series X, 30), PC modeste (FSR 4 Performance, low graphics), Sans échec
  (engine optimisations off, if the game crashes).
- **Image et fluidité**, **Jeu et manette**, **Moteur**: every setting of the presets, one by one (upscaler, frame
  generation, cap, resolution, HDR, ray tracing; keyboard and mouse, DualSense, start-screen helpers; engine
  switches).
- **Pseudo et sauvegardes**: one nickname per player, each with its own saves; when the game last saved; go back to
  one of the ten copies made before each launch.
- In the game: **F1** the in-game settings menu, **F12** borderless full screen, **Y** on the start screen
  another nickname, **Alt+F4** quits cleanly and the launcher shows a summary (frames per second, nickname, save).

Logs: `%LOCALAPPDATA%\Halyard\journaux`. Saves: `%LOCALAPPDATA%\Halyard\partie\victory_data`.

## Building it yourself

The zip carries `bin\victory.exe`, built from this source (`bin\SHA256.txt`) with `VICTORY_DLLS_BESIDE=1`: AMD's
and NVIDIA's DLLs stay beside it in `bin\` rather than inside it. To build it yourself: install
[Rust](https://rustup.rs/) (the version is pinned in `rust-toolchain.toml`) and Visual Studio Build Tools
(*Desktop development with C++*), then:

```powershell
cargo build --release --locked -p victory
```

The launcher finds `target\release\victory.exe` by itself. [HALYARD.md](HALYARD.md) lists what Halyard adds to
ReVIctory; ReVIctory's own documentation is [REVICTORY.md](REVICTORY.md).

## Licence and credits

GPL-3.0-or-later ([LICENSE](LICENSE)). Halyard is ReVIctory with a launcher and a few engine changes;
ReVIctory itself is built on [VIctory](https://github.com/Marvisak/VIctory) and many community forks: see
[NOTICE.md](NOTICE.md). Not affiliated with, endorsed by or sponsored by any console maker, game developer or
publisher; all trademarks belong to their owners.
