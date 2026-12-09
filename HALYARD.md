# Halyard

Since 2026-12-09 Halyard runs on the ReVIctory engine (https://github.com/ReTerryDavis/ReVIctory, GPL-3.0),
merged in with its history so later ReVIctory updates come in with `git merge revictory/main`.
The earlier Halyard engine (klbf / VIctory lineage) is kept at the tag `archive/engine-klbf`.

Why: on the RX 9060 XT test PC, uncapped, ReVIctory dd307da3d averaged 27.6 and 29.2 fps in the world
(median 31-33) where the earlier Halyard engine averaged 17-18.

## Installing and playing

1. Build `victory.exe` (README.md), or put a built one in `bin\`.
2. Double-click `Installer_Halyard.cmd`: it makes the icon, puts a Halyard shortcut on the desktop and in the
   Start menu, and opens the menu.
3. The menu asks for what is missing: the game's executable, `victory.exe`, and blocking `victory.exe` in the
   firewall (one click; Windows asks for administrator rights). The game is never started unblocked.
4. Choose a preset (or tune each setting), then **JOUER**. The first time, the menu asks for a nickname: the
   name the game shows. It can start a new game or take over the default profile's progress.

`Lancer_Halyard.cmd` opens the same menu. The game is found by itself (the folders at the root of each local disk
and `XboxGames`); otherwise the play button reads CHOISIR LE JEU and asks for the game's folder (the one with
`MicrosoftGame.config` and the game's executable).

## The menu (`halyard/menu.ps1`)

A WPF window (Windows PowerShell 5.1, nothing to install), in French. Settings are kept in
`%LOCALAPPDATA%\Halyard\reglages.json`, game logs in `%LOCALAPPDATA%\Halyard\journaux`, saves and caches in the
"dossier de partie" (`%LOCALAPPDATA%\Halyard\partie` by default). Every game goes through `scripts\play.ps1`; the
exact command is written next to its log (`*_commande.txt`).

- **Jouer**: a split play button. JOUER starts the game with the shown preset and nickname (and says whether it
  resumes a saved game or starts a new one); its arrow picks a preset or a nickname in one click. While the game
  runs the button brings the game back to the front, and the arrow stops it cleanly (the window's close, as on the
  console: the engine suspends the title, which finishes writing) or, if it hangs, forcibly. Also: presets, a live
  frame rate while playing (minimised menu optional), and a summary of the last game (median, average, lowest,
  time under 15 fps, nickname, whether the game saved).
- **Presets**: Conseillé (Series S, uncapped real frames, PC quality: tested 15 min), Génération d'images
  (FSR 4 Quality + AMD frame generation, 30 real / 60 shown: tested 6 min), Image fine (Series X, 30),
  PC modeste (FSR 4 Performance, low graphics), Sans échec (engine optimisations off).
- **Image et fluidité**: console (Series S/X), graphics preset (PC quality / performance / console), ray tracing,
  upscaler (game's own, FSR 4, FSR 3.1, DLSS on NVIDIA), its quality, frame generation (AMD FSR, NVIDIA DLSS with
  2x-6x), frame cap (30/40/60/uncapped), output resolution (Series S limited to 1080p), borderless, HDR, peak and
  paper white.
- **Jeu et manette**: automatic A at start (off/1/3/5 min), skip the intro video, keyboard and mouse,
  button icons, DualSense / DualShock 4 features, the phone YouTube app.
- **Pseudo et sauvegardes**: the nickname is ReVIctory's save profile (`VICTORY_SAVE_PROFILE`): the game shows it
  as the gamertag and keeps its saves apart. "Player" is the default profile. Each card says when the game last
  saved (its `SARC*` container) and how many backups exist. A new nickname starts a new game or copies the current
  one's saves. "Revenir à une sauvegarde précédente" restores one of the engine's ten pre-launch backups
  (`saves-backup`), after backing up the current saves too. A nickname changed in the game (Y on the start screen)
  is picked up after the game.
- **Moteur**: the play.ps1 switch groups (-Fast, -Stream, -SoftPages, GPU optimisations), in-place memory,
  preparing threads, warm before playing, detailed stats, free `VICTORY_*` settings.
- **Installation et outils**: paths, firewall check/block, warm (-Warm / -WarmAll), shortcuts, logs, reset.

`menu.ps1 -Capture <dir>` saves a picture of each page; `-AutoPlay <minutes>` (with -Capture) plays one game
from the menu, stops it after that many minutes in the world and saves the home page with its summary.

## Measured on the test PC (RX 9060 XT, i5-14400F, 24 GB)

| Run | Settings | In the world |
|---|---|---|
| stab1, 15 min | Series S, uncapped, PC quality | 26.7 fps avg and median, 1 % under 15, no error, clean pictures |
| fg1, 6 min | Series S, FSR 4 Quality + frame generation, cap 30 | 28.9 real fps avg (median 30, so ~60 shown), 3 % under 15, clean pictures |
| save_b, 6 min | same, `VICTORY_FRAMEGEN_HUDLESS=0`, nickname copied from Player | 28.5 real fps avg (median 30); the story resumed from the copied save |
| fg2, 9 min | Series S, FSR 4 Quality + frame generation, cap 30; the boat driven for 4 min | cutscene 30 real (median), ~59 shown; boat 27.8 real median (27.2 avg), ~54 shown; 97 % of frames got a generated one |
| cons1, 9 min | Conseillé: Series S, the game's own upscaling, no frame generation, uncapped; same drive | cutscene 28.4 median (29.1 avg); boat 24.2 median (24.3 avg), 5 % low 20 |
| fg4, 9 min | as fg2, movie bars watched | bars held at 60 rows through the cutscene; 16 of 16 cutscene captures with clean black bars |

Not measured yet: driving through the city (the runs above drive the first mission's boat).

Frame generation and the cutscenes' black bars: the HUD-less picture the generation works from has scene where the
title draws its bars on the UI plane, so a thin smeared strip of scene could show inside the bars. Halyard now
reads the bottom and top black rows of the shown picture every fourth frame (a copy to a readback buffer, read
three frames later, ~0.5 ms) and leaves them out of the generation rectangle (`generationRect`, made for movie
bars). A row with a small prompt on it (the pulsing skip button) still counts as bar; more bars apply after two
readings agree, fewer at once. `VICTORY_FRAMEGEN_BARS=0` turns it off.

## Other additions

- The name: the game window, the start screen's welcome logo, the icon of `victory.exe`, the controller mod menu's
  header and the F3 HUD say Halyard (`halyard/make_branding.ps1` draws `crates/victory-gpu/assets/boot-logo.png` and
  `apps/victory/assets/icon.ico` from the menu's logo).

- `VICTORY_AUTO_A=<seconds>` (crates/victory-hle/src/modules/gameinput.rs, from Neptune): A is pressed a quarter
  of a second in every four for that long after the start, so the title's "press A" screens pass unattended.
  The menu sets 180 by default.
- `halyard/`: firewall check and block, path helper, key press and window capture helpers, installer.
