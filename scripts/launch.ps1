# Halyard : lanceur (double-cliquer sur Lancer_Halyard.cmd, à la racine du dossier).
# Vérifie que victory.exe est bloqué dans le pare-feu, puis lance le jeu avec les réglages conseillés (mesurés sur une
# Radeon RX 9060 XT). Ne modifie jamais le dossier du jeu. Les journaux vont dans <dossier de travail>\boot.
# Chemins : paramètres ci-dessous, sinon halyard-chemins.json (demandés au premier lancement, scripts\paths.ps1).
# Réglages : scripts\settings.ps1.
param(
    [string]$Exe = '',
    [string]$GameDir = '',
    [string]$Victory = '',
    [string]$Work = '')
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $here 'settings.ps1')
. (Join-Path $here 'paths.ps1')
$paths = Resolve-HalyardPaths -Exe $Exe -GameDir $GameDir -Victory $Victory -Work $Work
$Exe = $paths.Exe; $GameDir = $paths.GameDir; $Victory = $paths.Victory; $Work = $paths.Work
$Host.UI.RawUI.WindowTitle = 'Halyard - lanceur'

function Show-Header {
    Clear-Host
    Write-Host ''
    Write-Host '  HALYARD - lanceur' -ForegroundColor Cyan
    Write-Host '  ------------------'
    Write-Host '  1  Jouer                   (Series S + FSR 4 + generation d''images AMD : le plus fluide a l''ecran)'
    Write-Host '  2  Jouer sans generation   (Series S + FSR 4 : vraies images seulement, commandes plus directes)'
    Write-Host '  3  Jouer, mode Series X    (plus lent : ~7 images/s)'
    Write-Host '  4  Jouer avec ray tracing  (lumiere du jeu lui-meme, beaucoup plus lent)'
    Write-Host '  5  Preparer les shaders    (une fois apres chaque mise a jour : quelques minutes)'
    Write-Host '  6  Quitter'
    Write-Host '  7  Plus rapide             (comme 1 sans l''anti-scintillement : ~1 image/s de plus, visages multicolores possibles)'
    Write-Host '  8  Retour arriere          (comme 1, fils du jeu places comme sur la console : l''option 7 du 28/11)'
    Write-Host '  9  Sans correctif des bras (comme 1, l''ancienne texture gardee : bras multicolores possibles)'
    Write-Host ' 10  Qualite basse           (comme 1, detail au loin, petits objets, ombres et rendu baisses : a juger en ville)'
    Write-Host ' 11  Preparer les effets     (apres une 1re partie : evite l''ecran noir "compiling shaders", ~20 min)'
    Write-Host ''
}

function Test-Ready {
    if (-not (Test-Path $Victory)) { Write-Host "  victory.exe introuvable : $Victory" -ForegroundColor Red; return $false }
    if (-not (Test-Path $Exe)) { Write-Host "  Executable du jeu introuvable : $Exe" -ForegroundColor Red; return $false }
    Write-Host '  Verification du pare-feu...'
    & (Join-Path $here 'check_blocked.ps1') $Victory
    if ($LASTEXITCODE -ne 0) {
        Write-Host '  victory.exe n''est PAS bloque dans le pare-feu : lancement refuse.' -ForegroundColor Red
        Write-Host '  Halyard ne doit jamais acceder au reseau : le jeu tourne hors ligne.'
        $ok = Read-Host '  Bloquer victory.exe maintenant ? Windows va demander les droits administrateur (o/n)'
        if ($ok -notmatch '^[oOyY]') { return $false }
        try {
            Start-Process powershell -Verb RunAs -Wait -ArgumentList (ConvertTo-HalyardArgs @('-NoProfile',
                '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $here 'firewall_block.ps1'), $Victory))
        } catch { Write-Host '  Blocage annule.' -ForegroundColor Yellow; return $false }
        & (Join-Path $here 'check_blocked.ps1') $Victory
        if ($LASTEXITCODE -ne 0) { Write-Host '  Toujours pas bloque : lancement refuse.' -ForegroundColor Red; return $false }
        Write-Host '  victory.exe est bloque.' -ForegroundColor Green
    }
    return $true
}

function Start-Game([string]$Console, [switch]$RayTracing, [switch]$FrameGen, [hashtable]$More = @{}) {
    if (-not (Test-Ready)) { return }
    Set-HalyardSettings -GameDir $GameDir -Work $Work -RayTracing:$RayTracing -FrameGen:$FrameGen -More $More
    if ($Console -eq 'series-s' -and -not $env:VICTORY_FSR_DLL) {
        Write-Host '  Sans la DLL FSR d''AMD (amd_fidelityfx_upscaler_dx12.dll dans un dossier ffx, dans le dossier Halyard' -ForegroundColor Yellow
        Write-Host '  ou juste a cote), le mode Series S affiche une image noire : choisis plutot l''option 3 (voir README).' -ForegroundColor Yellow
        return
    }
    $runArgs = @('run', '--console', $Console, $Exe, '--execute')
    $stamp = Get-Date -Format 'MMdd_HHmmss'
    $logs = Join-Path $Work 'boot'
    Write-Host ''
    Write-Host '  Le jeu demarre (la fenetre met 30 secondes a 1 minute a apparaitre).' -ForegroundColor Green
    Write-Host '  - Ecran de profil (et ecrans noirs du debut) : appuie sur Entree, ou A sur la manette.'
    Write-Host '  - Clavier et souris : un clic dans le jeu prend la souris pour la camera (F9 la rend) ; touches par position'
    Write-Host '    (Z Q S D sur AZERTY). Une manette Xbox marche aussi.'
    Write-Host '  - Ne reduis pas la fenetre du jeu : il se ferme quand Windows le met en pause.'
    Write-Host '  - La premiere partie apres une mise a jour est lente par moments (le pilote prepare les effets).'
    Write-Host '  - Ferme la fenetre pour quitter.'
    $p = Start-Process -FilePath $Victory -ArgumentList (ConvertTo-HalyardArgs $runArgs) -WorkingDirectory $Work `
        -RedirectStandardError (Join-Path $logs "play_${stamp}_stderr.log") `
        -RedirectStandardOutput (Join-Path $logs "play_${stamp}_stdout.log") -PassThru -NoNewWindow
    # Un observateur a part note chaque seconde ce que font les fils du jeu (scripts\thread_watch.ps1) : sert a
    # trouver la cause des baisses. Il ne change rien au jeu.
    $watch = Start-Process powershell -WindowStyle Hidden -PassThru -ArgumentList (ConvertTo-HalyardArgs @('-NoProfile', '-ExecutionPolicy', 'Bypass',
        '-File', (Join-Path $here 'thread_watch.ps1'), '-Out', (Join-Path $logs "play_${stamp}_threads.csv")))
    $p.WaitForExit()
    $log = Join-Path $logs "play_${stamp}_stderr.log"
    # Les lignes du journal ont des codes de couleur ; seules comptent celles du monde 3D (1 000 objets ou plus).
    $ansi = [string][char]27 + '\[[0-9;]*m'
    $clean = Get-Content -LiteralPath $log | ForEach-Object { $_ -replace $ansi, '' }
    $fps = @($clean | Select-String -Pattern 'host: ([0-9.]+) fps,.*?, ([0-9]+) draws/frame' |
        Where-Object { [int]$_.Matches[0].Groups[2].Value -ge 1000 } | ForEach-Object { [double]$_.Matches[0].Groups[1].Value }) | Sort-Object
    $draws = 0
    $shown = @(foreach ($l in $clean) {
        if ($l -match ', ([0-9]+) draws/frame') { $draws = [int]$Matches[1] }
        elseif ($draws -ge 1000 -and $l -match 'presented=([0-9.]+)') { [double]::Parse($Matches[1], [Globalization.CultureInfo]::InvariantCulture) }
    }) | Sort-Object
    Write-Host ''
    Write-Host "  Partie terminee (code $($p.ExitCode))."
    if ($fps.Count -gt 0) { Write-Host ("  Vraies images par seconde dans le monde : mediane {0:N1}, maximum {1:N1}." -f $fps[[int]($fps.Count / 2)], $fps[-1]) }
    if ($shown.Count -gt 0) { Write-Host ("  Images affichees avec la generation : mediane {0:N1}, maximum {1:N1}." -f $shown[[int]($shown.Count / 2)], $shown[-1]) }
    Write-Host "  Journal : $log"
}

function Start-Prebuild {
    if (-not (Test-Ready)) { return }
    Set-HalyardSettings -GameDir $GameDir -Work $Work
    Write-Host '  Traduction de tous les shaders du jeu (processeur seulement, quelques minutes). Ne ferme pas cette fenetre.'
    $log = Join-Path $Work 'boot\prepare_shaders.log'
    & $Victory shaders (Join-Path $GameDir 'shaders.rpf') *> $log
    if ($LASTEXITCODE -eq 0) { Write-Host '  Termine.' -ForegroundColor Green } else { Write-Host "  Echec (journal : $log)." -ForegroundColor Yellow }
}

# (29/11) `victory warm` : fait d'avance, dans des processus a part, les pipelines de tous les effets que le jeu a
# deja crees (chaque partie les note : VICTORY_PIPELINE_BOOK=1), pour que le cache du pilote les ait avant la partie
# suivante. Sans ca, le premier passage dans un endroit montre un ecran noir « compiling shaders ». Reprend la ou il
# s'est arrete ; a refaire apres une mise a jour de Halyard ou du pilote graphique.
function Start-Warm {
    if (-not (Test-Ready)) { return }
    Set-HalyardSettings -GameDir $GameDir -Work $Work
    $book = Join-Path $env:VICTORY_CACHE_DIR 'pipelines\known-pipelines.bin'
    if (-not (Test-Path -LiteralPath $book)) {
        Write-Host '  Rien a preparer pour l''instant : joue d''abord une partie (option 1), meme courte, jusqu''au monde 3D.' -ForegroundColor Yellow
        Write-Host '  Le jeu note alors les effets qu''il utilise ; cette option les prepare ensuite tous d''un coup.'
        return
    }
    Write-Host '  Preparation des effets du jeu (environ 20 minutes la premiere fois, beaucoup moins ensuite).'
    Write-Host '  Tu peux fermer cette fenetre a tout moment : la prochaine fois, ca reprendra la ou ca s''est arrete.'
    $log = Join-Path $Work 'boot\prepare_effects.log'
    & $Victory warm 2> $log
    if ($LASTEXITCODE -eq 0) { Write-Host '  Termine.' -ForegroundColor Green } else { Write-Host "  Arrete ou echec (journal : $log)." -ForegroundColor Yellow }
}

while ($true) {
    Show-Header
    $choice = Read-Host '  Ton choix'
    switch ($choice) {
        '1' { Start-Game 'series-s' -FrameGen }
        '2' { Start-Game 'series-s' }
        '3' { Start-Game 'series-x' }
        '4' { Start-Game 'series-x' -RayTracing }
        '5' { Start-Prebuild }
        '6' { return }
        '7' { Start-Game 'series-s' -FrameGen -More @{ KLBF_PRELUDE_UPLOADS = '0'; KLBF_SHOW_NEW_LATER = '0'; KLBF_TABLED_REREAD = '0' } }
        '8' { Start-Game 'series-s' -FrameGen -More @{ VICTORY_AFFINITY = 'console' } }
        '9' { Start-Game 'series-s' -FrameGen -More @{ VICTORY_KEEP_SHOWN = '1' } }
        # (29/11) Le preset Low performance de klbf (10440179, f0071d8b ; idee : VIctory-Hydra Max-FPS, +38,8 % la-bas).
        '10' { Start-Game 'series-s' -FrameGen -More @{ KLBF_LOD_SCALE = '0.3'; KLBF_SMALL_CULL = '3'; KLBF_VEHICLE_LOD_BIAS = '1'; KLBF_SHADOW_MAX = '1024'; KLBF_S_RENDER_SCALE = '0.5' } }
        '11' { Start-Warm }
        default { continue }
    }
    Write-Host ''
    Read-Host '  Appuie sur Entree pour revenir au menu' | Out-Null
}
