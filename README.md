<p align="center">
  <img src="docs/brand/github/halyard-banner.svg" alt="Halyard" width="100%">
</p>

<p align="center">
  <b>Couche de compatibilité expérimentale : faire tourner un jeu Xbox Series X|S sur un PC Windows,<br>
  à partir de <u>ta propre copie</u> du jeu.</b>
</p>

<p align="center">
  <a href="LICENSE"><img alt="Licence GPL-3.0-or-later" src="https://img.shields.io/badge/licence-GPL--3.0--or--later-blue"></a>
  <img alt="Windows 10/11" src="https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6">
  <img alt="Testé sur AMD Radeon" src="https://img.shields.io/badge/test%C3%A9%20sur-AMD%20Radeon-ED1C24">
  <img alt="Travail en cours" src="https://img.shields.io/badge/%C3%A9tat-exp%C3%A9rimental-orange">
</p>

> [!IMPORTANT]
> **Halyard ne contient et ne fournit aucun fichier du jeu**, aucune clé, aucun outil de déchiffrement ou de
> contournement de protection. Il te faut ta propre copie, obtenue légalement. Lis les
> **[mentions légales](MENTIONS-LEGALES.md)** avant d'utiliser ce projet.

---

## Sommaire

- [C'est quoi ?](#cest-quoi-)
- [Où en est le projet](#où-en-est-le-projet)
- [Configuration](#configuration)
- [Installation pas à pas](#installation-pas-à-pas)
- [Les options du lanceur](#les-options-du-lanceur)
- [Dépannage](#dépannage)
- [Compiler soi-même](#compiler-soi-même)
- [Crédits et licence](#crédits-et-licence)

## C'est quoi ?

Halyard est une **couche de compatibilité** : un programme (`victory.exe`) qui charge l'exécutable d'un jeu Xbox
Series, lui fournit les services système qu'il attend de la console, et traduit son rendu (Direct3D 12.X et ses
shaders) vers le Direct3D 12 d'un PC. Le jeu lui-même n'est pas modifié : tout se passe à l'exécution, à partir des
fichiers que tu fournis.

Halyard est une **variante de [VIctory](https://github.com/Marvisak/VIctory)**, construite sur
[klbf-lab](https://github.com/PastiiJay/klbf-lab) et sur le travail de nombreux autres projets libres (voir
[NOTICE.md](NOTICE.md)). Ce qu'il ajoute : des réglages mesurés partie par partie sur une carte AMD de milieu de
gamme, des correctifs de mémoire de la carte, d'image et de vitesse, et un lanceur simple en français.

## Où en est le projet

**Expérimental.** Le jeu démarre, passe les menus, et les cinématiques et le début de l'histoire se jouent en 3D.

| Mesuré sur | Radeon RX 9060 XT 16 Go · Core i5-14400F · 24 Go de RAM · Windows 11 |
|---|---|
| Vraies images par seconde | ~17-18 en moyenne, **8-10 dans les scènes chargées** |
| Avec la génération d'images AMD | ~30-40 affichées au calme, ~15 dans l'action |
| Ray tracing du jeu | remplacé par un éclairage de secours (le vrai est disponible mais très lent) |

**Défauts connus :** chutes d'images aux gros chargements, objets qui apparaissent tard, léger grésillement des
sous-titres avec la génération d'images, écran du téléphone peu lisible, zoom des photos noir, un plantage rare
pendant la cinématique d'ouverture (relancer suffit).

## Configuration

| | Minimum testé | Remarques |
|---|---|---|
| Système | Windows 10 ou 11, 64 bits | PowerShell 5.1 (inclus dans Windows) |
| Carte graphique | 16 Go de mémoire vidéo, Direct3D 12 | Réglages faits sur AMD Radeon ; NVIDIA marche, réglages pas mesurés |
| Mémoire | 24 Go de RAM (32 Go conseillés) | Fichier d'échange Windows sur un SSD, géré par le système |
| Disque | SSD, ~20 Go libres en plus du jeu | Pour le cache des shaders et des pipelines |
| Le jeu | **Ta propre copie** | Halyard ne la fournit pas |

## Installation pas à pas

1. **Dézippe** Halyard dans un dossier à toi (par exemple `D:\Halyard`). Les espaces dans les chemins sont acceptés.
2. **DLL AMD FidelityFX** (sinon image noire en mode Series S) : récupère sur la page officielle du
   [FidelityFX SDK d'AMD](https://github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/releases) les fichiers
   `amd_fidelityfx_upscaler_dx12.dll` et, pour la génération d'images, `amd_fidelityfx_loader_dx12.dll` et
   `amd_fidelityfx_framegeneration_dx12.dll`. Mets-les dans un dossier **`ffx`**, dans le dossier Halyard
   (`D:\Halyard\ffx\`). Elles ne sont pas dans ce zip : elles appartiennent à AMD, sous leur propre licence.
3. **Double-clique sur `Lancer_Halyard.cmd`.** Au premier lancement, il te demande :
   - l'exécutable du jeu (le `.exe` de **ta** copie) ;
   - le dossier des fichiers du jeu (celui qui contient `shaders.rpf`), s'il ne le trouve pas à côté de l'exe ;
   - `victory.exe`, s'il n'est pas dans `bin\` (version précompilée) ou `target\release\` (après compilation).

   Les réponses sont gardées dans `halyard-chemins.json`. Supprime ce fichier pour les redonner.
4. **Pare-feu :** Halyard refuse de démarrer tant que `victory.exe` peut accéder au réseau. Le lanceur propose de le
   bloquer pour toi : Windows te demande alors les droits administrateur (règle « XSRT-BLOCK », entrante et sortante).
5. **Option 5, une fois** : préparation des shaders (quelques minutes, processeur seulement).
6. **Option 1 : jouer.** La fenêtre met 30 s à 1 min à apparaître. Au premier écran, appuie sur Entrée (ou A).
   La toute première partie reste longtemps sur un écran noir « compiling shaders » (10 à 30 min) : c'est normal.
7. **Après cette première partie, option 11 une fois** : elle prépare d'avance tous les effets rencontrés, pour que
   les parties suivantes démarrent vite.

> [!TIP]
> Clavier et souris : un clic dans la fenêtre prend la souris pour la caméra (F9 la rend). Les touches sont lues
> par position (Z Q S D sur un clavier AZERTY). Une manette Xbox marche aussi. Ne réduis pas la fenêtre : Windows
> met alors le jeu en pause, et il se ferme.

## Les options du lanceur

| Option | Ce qu'elle fait |
|---|---|
| **1** | Jouer : profil Series S, FSR 4 et génération d'images AMD (le plus fluide à l'écran) |
| 2 | Pareil sans génération d'images (vraies images seulement, commandes plus directes) |
| 3 | Profil Series X (plus lent, sans DLL AMD) |
| 4 | Series X avec le ray tracing du jeu (beaucoup plus lent) |
| 5 | Préparer les shaders (une fois, puis après chaque mise à jour) |
| 7 | Plus rapide : sans l'anti-scintillement (~1 image/s de plus, visages multicolores possibles) |
| 8 | Fils du jeu placés comme sur la console (retour arrière) |
| 9 | Sans le correctif des bras multicolores (retour arrière) |
| 10 | Qualité basse : moins de détail au loin, ombres et résolution interne baissées |
| 11 | Préparer les effets : après une première partie, compile d'avance tous les effets que le jeu a utilisés (~20 min la première fois, reprend là où il s'est arrêté) |

Chaque partie écrit son journal dans `work\boot\` (`play_<date>_stderr.log`). Les réglages de chaque option sont
dans [`scripts/settings.ps1`](scripts/settings.ps1), commentés avec ce qui a été mesuré.

## Dépannage

| Symptôme | Cause et solution |
|---|---|
| `error: unexpected argument '...' found` | Ancienne version du lanceur avec un chemin qui contient un espace : prends la dernière version. |
| « victory.exe n'est PAS bloqué dans le pare-feu » | Accepte le blocage proposé, ou lance `scripts\firewall_block.ps1 <chemin de victory.exe>` dans un PowerShell administrateur. |
| Image noire en Series S | Les DLL AMD manquent dans `ffx\` (étape 2), ou prends l'option 3. |
| Écran noir, « compiling shaders » dans le titre | Normal au premier lancement : la carte prépare les effets (10 à 30 min). Ne ferme pas, le nombre du titre avance. Après cette partie, l'option 11 prépare tout d'avance. |
| Très lent au début d'une partie | Normal après une mise à jour : le pilote prépare les effets. Les options 5 et 11 aident. |
| Le jeu se ferme quand on réduit la fenêtre | Comportement de la console (mise en pause) : laisse la fenêtre ouverte. |
| Windows SmartScreen bloque `victory.exe` | L'exe n'est pas signé. Vérifie son empreinte (`bin\SHA256.txt`), ou compile-le toi-même. |
| Plantage pendant la cinématique d'ouverture | Rare (~1 partie sur 6), connu : relance. |

Pour signaler un problème : joins le journal `work\boot\play_..._stderr.log`, ta carte, ton processeur et ta RAM.
**Ne joins jamais de fichier du jeu.**

## Compiler soi-même

Il faut [Rust](https://rustup.rs) (la version est fixée par `rust-toolchain.toml`) et les outils de compilation C++
de Visual Studio. Ensuite :

```powershell
cargo build --release --locked -p victory
```

L'exe est dans `target\release\victory.exe`, où le lanceur le trouve tout seul. Détails : [BUILD.md](BUILD.md).
Architecture du code : [docs/architecture.md](docs/architecture.md).

## Crédits et licence

Halyard reprend, avec leurs licences, le code de nombreux projets : VIctory, klbf-lab, victory-amd, victory-gta6,
VIctory-NVIDIA, ScarlettPort et d'autres. La liste complète, avec ce que chacun apporte, est dans
**[NOTICE.md](NOTICE.md)**. Merci à tous leurs auteurs.

Licence : **[GPL-3.0-or-later](LICENSE)**. Tu peux utiliser, étudier, modifier et redistribuer ce code, à condition
de garder cette licence et de fournir le code source de ce que tu distribues.

Marques : Xbox, Xbox Series X et Xbox Series S sont des marques de Microsoft. AMD, Radeon et FidelityFX sont des
marques d'Advanced Micro Devices. Les autres marques appartiennent à leurs propriétaires. **Halyard n'est ni
affilié, ni approuvé, ni soutenu par Microsoft, AMD, ou l'éditeur d'un jeu.**
