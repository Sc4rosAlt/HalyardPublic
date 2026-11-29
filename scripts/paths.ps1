# Halyard : where the game, victory.exe and the work folder are, on any PC.
# Dot-source : . scripts\paths.ps1 ; $p = Resolve-HalyardPaths -Exe ... -GameDir ... -Victory ... -Work ...
# For each path: the one given (if it exists), else the one saved in halyard-chemins.json at the root of the
# folder, else a usual place, else the player is asked once and the answer is saved there. Nothing is written in
# the game folder.

function Read-HalyardPath([string]$Question, [switch]$Folder) {
    while ($true) {
        Write-Host ''
        Write-Host "  $Question" -ForegroundColor Cyan
        $answer = (Read-Host '  Chemin').Trim().Trim('"').Trim("'")
        if ($answer -eq '') { continue }
        if ($Folder -and (Test-Path -LiteralPath $answer -PathType Container)) { return (Resolve-Path -LiteralPath $answer).Path }
        if (-not $Folder -and (Test-Path -LiteralPath $answer -PathType Leaf)) { return (Resolve-Path -LiteralPath $answer).Path }
        Write-Host '  Introuvable, reessaie (copie le chemin depuis l''Explorateur : clic droit > Copier en tant que chemin d''acces).' -ForegroundColor Yellow
    }
}

function Resolve-HalyardPaths([string]$Exe, [string]$GameDir, [string]$Victory, [string]$Work, [switch]$NoPrompt) {
    $root = Split-Path -Parent $PSScriptRoot
    $file = Join-Path $root 'halyard-chemins.json'
    $saved = @{}
    if (Test-Path -LiteralPath $file) {
        try { (Get-Content -Raw -LiteralPath $file | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $saved[$_.Name] = [string]$_.Value } }
        catch { Write-Host "  $file illisible : les chemins seront redemandes." -ForegroundColor Yellow }
    }
    $isFile = { param($p) $p -and (Test-Path -LiteralPath $p -PathType Leaf) }
    $isDir = { param($p) $p -and (Test-Path -LiteralPath $p -PathType Container) }
    $changed = $false

    if (-not (& $isFile $Exe)) {
        if (& $isFile $saved.Exe) { $Exe = $saved.Exe }
        elseif ($NoPrompt) { throw 'Executable du jeu introuvable (parametre -Exe).' }
        else { $Exe = Read-HalyardPath 'Ou est l''executable du jeu (le fichier .exe de TA copie du jeu) ?'; $changed = $true }
    }
    if (-not (& $isDir $GameDir)) {
        $beside = Split-Path -Parent $Exe
        if (& $isDir $saved.GameDir) { $GameDir = $saved.GameDir }
        elseif (Test-Path -LiteralPath (Join-Path $beside 'shaders.rpf')) { $GameDir = $beside; $changed = $true }
        elseif ($NoPrompt) { throw 'Dossier du jeu introuvable (parametre -GameDir).' }
        else { $GameDir = Read-HalyardPath 'Ou est le dossier des fichiers du jeu (celui qui contient shaders.rpf) ?' -Folder; $changed = $true }
    }
    if (-not (& $isFile $Victory)) {
        $usual = @((Join-Path $root 'bin\victory.exe'), (Join-Path $root 'target\release\victory.exe')) | Where-Object { & $isFile $_ } | Select-Object -First 1
        if (& $isFile $saved.Victory) { $Victory = $saved.Victory }
        elseif ($usual) { $Victory = $usual; $changed = $true }
        elseif ($NoPrompt) { throw 'victory.exe introuvable (parametre -Victory).' }
        else { $Victory = Read-HalyardPath 'Ou est victory.exe (dans bin\ du zip, ou target\release\ apres compilation) ?'; $changed = $true }
    }
    if (-not $Work) {
        $Work = if ($saved.Work) { $saved.Work } else { Join-Path $root 'work' }
        if ($Work -ne $saved.Work) { $changed = $true }
    }
    New-Item -ItemType Directory -Force -Path $Work | Out-Null

    if ($changed) {
        [ordered]@{ Exe = $Exe; GameDir = $GameDir; Victory = $Victory; Work = $Work } | ConvertTo-Json |
            Set-Content -LiteralPath $file -Encoding UTF8
        Write-Host "  Chemins enregistres dans $file (supprime ce fichier pour les redonner)." -ForegroundColor Green
    }
    return [pscustomobject]@{ Exe = $Exe; GameDir = $GameDir; Victory = $Victory; Work = $Work }
}
