# Origine et changements

Halyard est une variante de VIctory, sous la même licence, GPL-3.0-or-later.

## D'où vient le code

| Projet | Auteurs | Ce qu'il apporte |
|---|---|---|
| [VIctory](https://github.com/Marvisak/VIctory) | Marvisak et ses contributeurs | La base complète : chargeur, services système, Direct3D 12.X sur Direct3D 12, traducteur de shaders, formats |
| victory-fork | fxceless | Correctifs pour afficher le monde du jeu |
| [victory-amd](https://github.com/myokex/victory-amd) | myokex | Correctifs pour les cartes AMD (le point de départ de Halyard) |
| [victory-gta6](https://github.com/fxceless/victory-gta6) | fxceless, avec des correctifs de triippywhale, Flyander, AscilCH et d'autres | La première pièce du monde rendue juste, le test de profondeur, le niveau des textures à la demande, le préremplissage du cache (fusionné le 2026-11-25) |
| [klbf-lab](https://github.com/PastiiJay/klbf-lab) | PastiiJay | La base actuelle (depuis le 2026-11-25 après-midi) : correctifs AMD, pré-construction des pipelines, mode Series S |
| [victory-perf](https://github.com/vitutu1/victory-perf) | vitutu1, d'après ScarlettPort (ZigZagBoi1) | L'éclairage de secours (`VICTORY_AMBIENT_STUB`, `VICTORY_SHADOWMASK_STUB`, `VICTORY_EXPOSURE_STUB`) |
| [ScarlettPort](https://github.com/ZigZagBoi1/ScarlettPort) (engine/, GPL-3.0-or-later) | ZigZagBoi1 et contributeurs | La liste des 41 programmes qui ne servent qu'au ray tracing et leur saut (`VICTORY_BVH_INPUT_SKIP`, PR 399) |
| [VIctory-6700XT](https://github.com/kyokyotosh/VIctory-6700XT) (GPL-3.0) | kyokyotosh | Table des textures placées lue sous verrou partagé, tampons de relecture réutilisés (f3c48099) |
| [VIctory-NVIDIA](https://github.com/trustno1-coder/VIctory-NVIDIA) (GPL-3.0) | trustno1-coder et contributeurs | `VICTORY_RAYMISS_LEFT_OUT` (PR 428), `is_miss`, `VICTORY_KEEP_SHOWN=checked` (PR 280), les tampons d'envoi et partagés en blocs (95509b9, réécrit) |
| [Neptune_VI](https://github.com/zm0kiemedia/Neptune_VI) | zm0kiemedia | Idées reprises : pages déjà en place non remappées (`VICTORY_REMAP_SAME`), mesure du temps de la carte |
| gta6-victory-pc | nyalone | Fuite des formes de vues placées, correctifs du compilateur AMD, profondeur anticipée |
| VIctory-7900XTX, VIctory-Belobug-AMD (dépôts retirés depuis) | avatarmanz, Belobug | Premières mesures et correctifs AMD, protection contre le plantage du compilateur AMD |
| [VIctory-Hydra](https://github.com/ToLIManl/VIctory-Hydra) (GPL-3.0) | ToLIManl | Le désentrelacement des textures sur la carte, porté par klbf-lab (`KLBF_GPU_DETILE`) |
| OP-lite / victory-scarlett | Op-lite | Profil Series X, allocateur, correctifs de fuites mémoire (via klbf-lab) |
| foxhound, CGBJ, cool_fox et d'autres | contributeurs des forks | Correctifs cités dans les commentaires du code là où ils sont utilisés |

Chaque reprise est notée dans le message de commit et, le plus souvent, dans un commentaire du code au même endroit. Le détail des versions de klbf-lab est dans [CHANGELOG.md](CHANGELOG.md).

## Ce que Halyard change

- Base klbf-lab, avec : `VICTORY_TITLE_DIR` ; l'éclairage de secours de victory-perf ; l'adresse de vue des
  structures de ray tracing (d'après VIctory #2098) ; le lanceur `Lancer_Halyard.cmd` et `scripts/launch.ps1`.
- La fusion de `victory-gta6` dans la base AMD (commit « Merge victory-gta6 »). Quand les deux forks avaient écrit la
  même correction, on garde celle de `victory-gta6` (zones des textures, test de profondeur, taille du tas de vues,
  clé du cache de shaders, pages montrées à plusieurs adresses). On garde de `victory-amd` ce qui lui est propre :
  envois de calcul en plusieurs parts, textures à partir d'un niveau de détail, vues de buffer coupées à leur fin,
  rattrapage des textures en retard et la commande `victory warm` (fonction `warm_caches`).

- `apps/victory/src/run.rs` : `VICTORY_TITLE_DIR` désigne le dossier des fichiers du jeu quand l'exécutable est
  ailleurs. Le dossier du jeu reste ainsi en lecture seule et n'est jamais modifié.
- `xtask/src/policy.rs` : autorise aussi les fichiers `py`, `svg` et `html`, tous écrits ici.
- `scripts/` : blocage pare-feu (`firewall_block.ps1`, `check_blocked.ps1`), lancement contrôlé (`run_safe.ps1`),
  captures de la fenêtre (`watch_frames.ps1`), touche envoyée à la fenêtre du jeu (`press_key.ps1`).
- Mémoire de la carte : textures réduites placées dans des tas partagés, petites textures et petits tampons
  regroupés au lieu de 2 Mio chacun (`VICTORY_CAPPED_IN_HEAPS`, `VICTORY_SMALL_PLACED`, `VICTORY_PLACED_BUFFERS`,
  `VICTORY_BUFFER_POOL`), réservation de mémoire qui laisse grandir le fichier d'échange.
- Image : reflets des yeux, bras multicolores, anti-scintillement repris de klbf-lab, préparation du ray tracing
  sautée quand il est éteint.
- Vitesse : fils du jeu laissés à Windows (`VICTORY_AFFINITY=free`), objets détruits à part, gardes mémoire sans
  verrou, listes de copies tenues à jour, passe du tas faite à l'envoi, table des textures parcourue par morceaux,
  démappage par morceaux. Chaque réglage est commenté, avec sa mesure, dans `scripts/settings.ps1`.
- `scripts/paths.ps1` : les chemins demandés au premier lancement ; arguments passés entre guillemets à victory.exe.
- `README.md`, `NOTICE.md`, `MENTIONS-LEGALES.md`, en français. Le README d'origine de VIctory est dans
  `docs/VICTORY_README.md`, celui de klbf-lab dans `docs/KLBF_README.md`.
