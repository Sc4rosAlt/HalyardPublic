# Mentions légales et utilisation responsable

> Ce texte donne des **informations générales** sur le cadre légal de ce projet. Ce n'est **pas un conseil
> juridique**. Les lois changent d'un pays à l'autre : en cas de doute, renseigne-toi sur celles de ton pays ou
> demande à un professionnel du droit.

## 1. Ce qu'est Halyard, et ce qu'il n'est pas

Halyard est un **logiciel libre de compatibilité** (GPL-3.0-or-later) : il permet à un jeu conçu pour la console
Xbox Series X|S de s'exécuter sur un PC Windows, en fournissant à ce jeu, au moment où il tourne, des équivalents des
services de la console et en traduisant son rendu graphique vers Direct3D 12.

**Halyard ne contient pas et ne distribue pas :**

- de fichier d'un jeu (exécutable, données, textures, sons, shaders ou cache tiré du jeu) ;
- de logiciel système ou de fichier de la console ;
- de clé de chiffrement, de certificat, ni d'outil pour déchiffrer un jeu ;
- de moyen de contourner une mesure technique de protection (DRM, protection anticopie) ;
- de code ou de document obtenu sous accord de confidentialité (NDA) ou par une fuite.

Le dépôt est surveillé dans ce sens : un fichier `.gitignore` et une vérification automatique
(`cargo xtask policy`, voir [docs/asset-policy.md](docs/asset-policy.md)) refusent les fichiers du jeu.

## 2. Ta copie du jeu : ta responsabilité

Pour utiliser Halyard, il te faut **une copie du jeu que tu as le droit d'utiliser** (achetée et à toi). Halyard ne
t'aide pas à en obtenir une, et ses auteurs ne fournissent aucun fichier du jeu, à personne.

**Télécharger, copier ou partager un jeu sans en avoir le droit est illégal.** En France, la reproduction ou la
diffusion d'un logiciel en violation des droits de son auteur est un **délit de contrefaçon**
([art. L335-3 du Code de la propriété intellectuelle](https://www.legifrance.gouv.fr/codes/article_lc/LEGIARTI000020740345)),
puni de **trois ans d'emprisonnement et 300 000 € d'amende**
([art. L335-2](https://www.legifrance.gouv.fr/codes/article_lc/LEGIARTI000032655082/)). Les autres pays ont des règles
comparables (aux États-Unis, par exemple, le titre 17 du *U.S. Code*).

Contourner une mesure technique de protection est aussi interdit, de même que fournir un moyen de le faire :
- dans l'Union européenne, article 6 de la directive 2001/29/CE pour les œuvres, et article 7, paragraphe 1,
  point c, de la [directive 2009/24/CE](https://eur-lex.europa.eu/legal-content/FR/TXT/?uri=CELEX:32009L0024) pour
  les logiciels. La Cour de justice de l'UE a jugé qu'un jeu vidéo n'est pas seulement un logiciel, et que les
  mesures qui le protègent relèvent aussi de la directive 2001/29/CE
  ([arrêt *Nintendo*, C-355/12, 23 janvier 2014](https://eur-lex.europa.eu/legal-content/FR/TXT/?uri=CELEX:62012CJ0355)) ;
- en France, [art. L335-3-1 du CPI](https://www.legifrance.gouv.fr/codes/article_lc/LEGIARTI000006279236) ;
- aux États-Unis, [17 U.S.C. § 1201(a)](https://www.law.cornell.edu/uscode/text/17/1201).

**Halyard ne contourne aucune protection** : il exécute un jeu qui doit déjà être lisible tel qu'il est.

**Ne publie jamais, nulle part, de fichier d'un jeu** : ni dans un ticket, ni dans un message, ni dans une demande de
modification de ce projet. Les journaux de Halyard ne contiennent pas les fichiers du jeu : ils suffisent pour
signaler un problème.

## 3. Pourquoi ce type de logiciel peut exister : l'interopérabilité

Créer, de façon indépendante, un programme qui fonctionne avec un autre est un objectif que la loi reconnaît et
protège.

- **Union européenne**, [directive 2009/24/CE](https://eur-lex.europa.eu/legal-content/FR/TXT/?uri=CELEX:32009L0024)
  sur la protection juridique des programmes d'ordinateur :
  - **article 5, paragraphe 3** : la personne qui a le droit d'utiliser un programme peut, sans autorisation,
    observer, étudier ou tester son fonctionnement pour en comprendre les idées et principes ;
  - **article 6** : la reproduction du code et la traduction de sa forme sont permises sans autorisation quand elles
    sont indispensables pour obtenir les informations nécessaires à l'**interopérabilité** d'un programme créé de
    façon indépendante, par une personne ayant le droit d'utiliser le programme, quand ces informations ne sont pas
    déjà facilement accessibles, et seulement pour les parties nécessaires ;
  - les clauses d'un contrat contraires à l'article 6 et à l'article 5, paragraphes 2 et 3, sont **nulles**
    (article 8).
- **France** : ces règles sont reprises à
  l'[article L122-6-1 du Code de la propriété intellectuelle](https://www.legifrance.gouv.fr/codes/article_lc/LEGIARTI000044365559).
  Les informations obtenues ne peuvent servir qu'à l'interopérabilité, et pas à créer un programme substantiellement
  similaire.
- **États-Unis** : le [17 U.S.C. § 1201(f)](https://www.law.cornell.edu/uscode/text/17/1201) prévoit une exception
  pour la rétro-ingénierie faite dans le seul but d'interopérabilité. Les tribunaux ont aussi admis l'étude d'un
  programme pour réaliser un produit compatible, en particulier dans *Sega Enterprises v. Accolade* (9ᵉ circuit,
  1992) et *Sony Computer Entertainment v. Connectix* (9ᵉ circuit, 2000), cette dernière affaire concernant un
  émulateur de console.

Ces exceptions ont des **conditions**, et elles ne rendent jamais licite l'usage d'une copie illégale. Halyard est
écrit pour les respecter : son code est **original ou repris de projets libres** cités dans [NOTICE.md](NOTICE.md),
et il ne contient aucun code du jeu ni de la console.

## 4. Licence de Halyard

Halyard est distribué sous **GNU General Public License, version 3 ou ultérieure** ([LICENSE](LICENSE)) :

- tu peux l'utiliser, l'étudier, le modifier et le redistribuer, y compris modifié ;
- si tu le redistribues, tu dois garder cette licence et les crédits, et fournir le code source correspondant ;
- il est fourni **sans aucune garantie** (articles 15 et 16 de la GPL) : tu l'utilises à tes propres risques.

Le code repris d'autres projets garde ses auteurs et sa licence d'origine. La liste complète est dans
[NOTICE.md](NOTICE.md), et l'historique détaillé de ce que chaque projet a apporté est dans
[CHANGELOG.md](CHANGELOG.md).

## 5. Composants tiers non inclus

- **AMD FidelityFX** (`amd_fidelityfx_*.dll`) : fichiers d'AMD, **non inclus**, à récupérer sur la
  [page officielle du FidelityFX SDK](https://github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK), selon la licence
  d'AMD qui les accompagne.
- **Bibliothèques Rust** : téléchargées par `cargo` lors de la compilation, chacune sous sa propre licence (voir
  `Cargo.lock` et la page de chaque bibliothèque sur crates.io).

## 6. Marques

Xbox, Xbox Series X et Xbox Series S sont des marques de Microsoft Corporation. AMD, Radeon et FidelityFX sont des
marques d'Advanced Micro Devices, Inc. NVIDIA est une marque de NVIDIA Corporation. Les autres noms et marques
appartiennent à leurs propriétaires respectifs et ne sont cités que pour décrire la compatibilité.

**Halyard est un projet indépendant, non officiel.** Il n'est ni affilié, ni approuvé, ni soutenu par Microsoft,
AMD, NVIDIA, ou l'éditeur d'un jeu.

## 7. Hors ligne, et respect des autres joueurs

Halyard refuse de démarrer si `victory.exe` peut accéder au réseau : le jeu tourne **hors ligne**, sans connexion à
un service en ligne. N'utilise pas Halyard pour accéder à un service en ligne, tricher, ou gêner d'autres joueurs.

## 8. Signaler un contenu

Si tu es titulaire de droits et que tu penses qu'un fichier de ce dépôt ne devrait pas y être, ouvre un ticket
(sans y joindre de contenu protégé) : il sera examiné et retiré si la demande est fondée.
