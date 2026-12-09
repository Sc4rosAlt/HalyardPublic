# Halyard : le menu (double-cliquer sur Halyard.cmd, ou sur le raccourci du bureau que pose Installer_Halyard.cmd).
# Une fenetre : jouer, preregles, image (generation d'images comprise), jeu et manette, pseudo, moteur, outils.
# Tout ce qui est choisi est garde dans %LOCALAPPDATA%\Halyard\reglages.json ; le jeu est lance par scripts\play.ps1
# avec ces reglages, et seulement si victory.exe est bloque dans le pare-feu (check_blocked.ps1).
# Ne modifie jamais le dossier du jeu.
#   -Capture <dossier> : ouvre le menu, enregistre une image de chaque page dans <dossier>, puis le ferme.
#   -AutoPlay <minutes> (essai) : lance une partie, l'arrete apres <minutes> dans le monde, puis enregistre
#   l'accueil (avec le resume) dans <dossier> de -Capture et ferme le menu.
param([string]$Capture, [double]$AutoPlay = 0)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent $here
$play = Join-Path $root 'scripts\play.ps1'
$cfgDir = Join-Path $env:LOCALAPPDATA 'Halyard'
$cfgFile = Join-Path $cfgDir 'reglages.json'
$logs = Join-Path $cfgDir 'journaux'
New-Item -ItemType Directory -Force -Path $cfgDir, $logs | Out-Null
$inv = [Globalization.CultureInfo]::InvariantCulture

# ---------------------------------------------------------------- reglages
$Defaults = [ordered]@{
    gameExe = ''; victory = ''; runDir = (Join-Path $cfgDir 'partie')
    profile = ''; profiles = @(); nameAsked = $false
    console = 'series-s'; upscaler = 'jeu'; upscaleProfile = 'quality'; framegen = 'off'; dlssMult = '2'
    cap = '0'; output = ''; borderless = $false; hdr = $true; hdrPeak = ''; paperWhite = ''
    graphics = 'pc'; rayTracing = $false
    skipIntro = $false; autoA = '180'; minimize = $true
    kbm = $true; prompts = 'auto'; pad = 'auto'; youtube = $false
    fast = $true; stream = $true; soft = $true; gpuOpt = $true; inplace = ''; threads = 'auto'
    autoWarm = $true; stats = $false; extra = ''
    last = $null
}
$S = @{}
foreach ($k in $Defaults.Keys) { $S[$k] = $Defaults[$k] }
if (Test-Path -LiteralPath $cfgFile) {
    try {
        (Get-Content -Raw -LiteralPath $cfgFile -Encoding UTF8 | ConvertFrom-Json).PSObject.Properties | ForEach-Object {
            if ($S.ContainsKey($_.Name)) { $S[$_.Name] = $_.Value }
        }
    } catch {}
}
$S.profiles = @($S.profiles | Where-Object { $_ })
function Save-Settings { $S | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $cfgFile -Encoding UTF8 }

# Chemins : ce qui est enregistre, sinon l'ancien halyard-chemins.json, sinon les endroits habituels.
$oldPaths = @{}
$oldFile = Join-Path $root 'halyard-chemins.json'
if (Test-Path -LiteralPath $oldFile) { try { (Get-Content -Raw $oldFile | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $oldPaths[$_.Name] = [string]$_.Value } } catch {} }
function Test-File($p) { [bool]($p -and (Test-Path -LiteralPath $p -PathType Leaf)) }
function First-File([string[]]$list) { foreach ($p in $list) { if ($p -and (Test-Path -LiteralPath $p -PathType Leaf)) { return (Resolve-Path -LiteralPath $p).Path } }; return '' }
if (-not (Test-File $S.victory)) {
    $S.victory = First-File @($oldPaths.Victory, (Join-Path $root 'target\release\victory.exe'), (Join-Path $root 'bin\victory.exe'),
        $(if ($env:CARGO_TARGET_DIR) { Join-Path $env:CARGO_TARGET_DIR 'release\victory.exe' }))
}
if (-not (Test-File $S.gameExe)) {
    $S.gameExe = First-File @($oldPaths.Exe)
}
# Le jeu : l'executable que nomme MicrosoftGame.config, dans le dossier donne ou son sous-dossier Content.
function Find-GameExe([string]$dir) {
    if (-not $dir -or -not (Test-Path -LiteralPath $dir -PathType Container)) { return '' }
    foreach ($d in @($dir, (Join-Path $dir 'Content'))) {
        $cfg = Join-Path $d 'MicrosoftGame.config'
        if (-not (Test-Path -LiteralPath $cfg -PathType Leaf)) { continue }
        $name = 'game_scarlett_master.exe'
        try {
            $m = [regex]::Match((Get-Content -Raw -LiteralPath $cfg), '<Executable\s+Name="([^"]+\.exe)"')
            if ($m.Success) { $name = $m.Groups[1].Value }
        } catch {}
        $exe = Join-Path $d $name
        if (Test-Path -LiteralPath $exe -PathType Leaf) { return (Resolve-Path -LiteralPath $exe).Path }
    }
    return ''
}
# Sans jeu enregistre : les dossiers a la racine de chaque disque local, et XboxGames\*.
function Search-Game {
    $roots = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction SilentlyContinue | ForEach-Object { "$($_.DeviceID)\" })
    foreach ($r in $roots) {
        $dirs = @(Get-ChildItem -LiteralPath $r -Directory -ErrorAction SilentlyContinue)
        $dirs += @(Get-ChildItem -LiteralPath (Join-Path $r 'XboxGames') -Directory -ErrorAction SilentlyContinue)
        foreach ($d in $dirs) { $exe = Find-GameExe $d.FullName; if ($exe) { return $exe } }
    }
    return ''
}
if (-not (Test-File $S.gameExe)) {
    $S.gameExe = Search-Game
    if ($S.gameExe) { Save-Settings }
}

# ---------------------------------------------------------------- ce PC
$gpus = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { $_.PNPDeviceID -like 'PCI\VEN_*' })
$gpu = $gpus | Sort-Object @{ Expression = { if ($_.PNPDeviceID -match 'VEN_(10DE|1002)') { 1 } else { 0 } }; Descending = $true } | Select-Object -First 1
$isNvidia = [bool]($gpu -and $gpu.PNPDeviceID -match 'VEN_10DE')
$gpuName = if ($gpu) { $gpu.Name } else { 'Carte graphique inconnue' }
$cpuName = ((Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1).Name -replace '\s+', ' ' -replace '\(R\)|\(TM\)', '').Trim()
$ramGb = [math]::Round((Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue).TotalPhysicalMemory / 1GB)
$version = ''
try { $version = (& git -C $root rev-parse --short HEAD 2>$null) } catch {}

# ---------------------------------------------------------------- choix proposes
$Presets = [ordered]@{
    conseille = @{ T = 'Conseillé'; G = 0xE735; Badge = 'TESTÉ 15 MIN'
        D = 'Mode Series S, vraies images sans limite. ~27 images/s, stable, image propre.'
        V = @{ console = 'series-s'; upscaler = 'jeu'; framegen = 'off'; cap = '0'; graphics = 'pc'; rayTracing = $false; fast = $true; stream = $true; soft = $true; gpuOpt = $true } }
    fg = @{ T = 'Génération d''images'; G = 0xE945; Badge = 'TESTÉ 6 MIN'
        D = 'FSR 4 + images générées : 30 vraies, 60 affichées. Plus fluide à l''œil, un peu plus de latence.'
        V = @{ console = 'series-s'; upscaler = 'fsr4'; upscaleProfile = 'quality'; framegen = 'fsr'; cap = '33.333'; graphics = 'pc'; rayTracing = $false; fast = $true; stream = $true; soft = $true; gpuOpt = $true } }
    qualite = @{ T = 'Image fine'; G = 0xE7F4; Badge = ''
        D = 'Mode Series X, limité à 30 : plus net, mais plus lourd pour le processeur.'
        V = @{ console = 'series-x'; upscaler = 'jeu'; framegen = 'off'; cap = '33.333'; graphics = 'pc'; rayTracing = $false; fast = $true; stream = $true; soft = $true; gpuOpt = $true } }
    leger = @{ T = 'PC modeste'; G = 0xE7F8; Badge = ''
        D = 'Series S, FSR 4 Performance et réglages graphiques bas : le plus léger.'
        V = @{ console = 'series-s'; upscaler = 'fsr4'; upscaleProfile = 'performance'; framegen = 'off'; cap = '0'; graphics = 'perf'; rayTracing = $false; fast = $true; stream = $true; soft = $true; gpuOpt = $true } }
    secours = @{ T = 'Sans échec'; G = 0xE7BA; Badge = ''
        D = 'Sans les optimisations du moteur. À essayer si le jeu plante.'
        V = @{ console = 'series-s'; upscaler = 'jeu'; framegen = 'off'; cap = '33.333'; graphics = 'pc'; rayTracing = $false; fast = $false; stream = $false; soft = $false; gpuOpt = $false } }
}

$resX = @(@('', '3840×2160 (4K, celle du jeu)'), @('native', 'Celle de l''écran'), @('1920x1080', '1920×1080 (1080p)'), @('2560x1440', '2560×1440 (1440p)'),
    @('1920x1200', '1920×1200 (16:10)'), @('2560x1600', '2560×1600 (16:10)'), @('2560x1080', '2560×1080 (21:9)'), @('3440x1440', '3440×1440 (21:9)'),
    @('3840x1600', '3840×1600 (21:9)'), @('5120x1440', '5120×1440 (32:9)'), @('5120x2160', '5120×2160 (21:9 5K2K)'), @('1280x720', '1280×720 (720p)'))
$resS = @(@('', '1920×1080 (celle de la Series S)'), @('1664x936', '1664×936'), @('1280x720', '1280×720 (720p)'))

# Les reglages, page par page. T : seg (boutons), toggle, combo, text. O : (valeur, texte[, 'nvidia']). Show : quand la ligne est montree.
$Schema = @{
    Image = @(
        @{ H = 'Console et rendu' }
        @{ K = 'console'; T = 'seg'; L = 'Console imitée'; D = 'Le jeu choisit sa résolution et sa mémoire selon la console. Series S : bien plus léger (c''est le mode testé).'
            O = @(@('series-s', 'Series S'), @('series-x', 'Series X')) }
        @{ K = 'graphics'; T = 'seg'; L = 'Réglages graphiques'; D = 'Qualité PC : ombres, eau et volumétrie un cran au-dessus (testé). Performance : préréglage bas. Console : ceux d''origine.'
            O = @(@('pc', 'Qualité PC'), @('perf', 'Performance'), @('console', 'Console')) }
        @{ K = 'rayTracing'; T = 'toggle'; L = 'Ray tracing'; D = 'L''éclairage indirect en ray tracing du jeu : intérieurs mieux éclairés, environ un tiers plus lent.' }
        @{ H = 'Mise à l''échelle et génération d''images' }
        @{ K = 'upscaler'; T = 'seg'; L = 'Mise à l''échelle'; D = 'Celui du jeu (testé) ou celui du PC. Les images générées demandent FSR ou DLSS.'
            O = @(@('jeu', 'Celui du jeu'), @('fsr4', 'AMD FSR 4'), @('fsr3', 'AMD FSR 3.1'), @('dlss', 'NVIDIA DLSS', 'nvidia')) }
        @{ K = 'upscaleProfile'; T = 'seg'; L = 'Qualité de la mise à l''échelle'; D = { if ($S.console -eq 'series-s') { 'En Series S, sortie 1080p : Qualité part de 1280×720, Équilibré 1129×635, Performance 960×540.' } else { 'En Series X, sortie 4K : Qualité part de 1440p, Équilibré 1270p, Performance 1080p.' } }
            O = @(@('native', 'Natif'), @('quality', 'Qualité'), @('balanced', 'Équilibré'), @('performance', 'Performance'), @('ultra-performance', 'Ultra perf.'))
            Show = { $S.upscaler -ne 'jeu' } }
        @{ K = 'framegen'; T = 'seg'; L = 'Génération d''images'; D = 'Une image calculée entre deux vraies : deux fois plus d''images affichées, environ une image de latence en plus. Se coupe aussi en jeu (F1).'
            O = @(@('off', 'Désactivée'), @('fsr', 'AMD FSR'), @('dlss', 'NVIDIA DLSS', 'nvidia')) }
        @{ K = 'dlssMult'; T = 'seg'; L = 'Multiplicateur DLSS'; D = '2× sur RTX 40 ; 3× à 6× sur RTX 50 seulement.'
            O = @(@('2', '2×'), @('3', '3×'), @('4', '4×'), @('5', '5×'), @('6', '6×')); Show = { $S.framegen -eq 'dlss' } }
        @{ K = 'cap'; T = 'seg'; L = 'Limite d''images par seconde'; D = { if ($S.framegen -ne 'off') { 'Avec la génération : 30 vraies = 60 affichées (le plus régulier). Sans limite : le jeu va aussi vite qu''il peut.' } else { 'Sans limite : le jeu va aussi vite qu''il peut (testé, ~27 en moyenne). 30 : plus régulier.' } }
            O = @(@('33.333', '30'), @('25.000', '40'), @('16.667', '60'), @('0', 'Sans limite')) }
        @{ H = 'Affichage' }
        @{ K = 'output'; T = 'combo'; L = 'Résolution de sortie'; D = { if ($S.console -eq 'series-s') { 'La Series S ne sort pas plus grand que 1080p (le jeu ne démarre pas sinon).' } else { 'Celle que le jeu dessine ; la fenêtre l''adapte ensuite à l''écran.' } }
            O = { if ($S.console -eq 'series-s') { $resS } else { $resX } } }
        @{ K = 'borderless'; T = 'toggle'; L = 'Plein écran sans bordure'; D = 'Dès le départ. En jeu, F12 bascule à tout moment.' }
        @{ K = 'hdr'; T = 'toggle'; L = 'HDR'; D = 'Utilisé seulement si le HDR de Windows est activé sur l''écran (Win+Alt+B).' }
        @{ K = 'hdrPeak'; T = 'combo'; L = 'Luminosité maximale HDR'; D = 'Celle que l''écran annonce, ou une autre si l''image est trop sombre ou brûlée.'
            O = @(@('', 'Celle de l''écran'), @('400', '400 nits'), @('600', '600 nits'), @('800', '800 nits'), @('1000', '1000 nits'), @('1500', '1500 nits'), @('2000', '2000 nits'), @('4000', '4000 nits'))
            Show = { $S.hdr } }
        @{ K = 'paperWhite'; T = 'seg'; L = 'Blanc des menus en HDR'; D = 'Luminosité du blanc de l''interface (nits).'
            O = @(@('', 'Auto'), @('160', '160'), @('203', '203'), @('250', '250'), @('300', '300')); Show = { $S.hdr } }
    )
    Jeu = @(
        @{ H = 'Démarrage' }
        @{ K = 'autoA'; T = 'seg'; L = 'Appui automatique sur A'; D = 'Passe tout seul les écrans « appuie sur A » du début (A tenu un quart de seconde toutes les 4 s).'
            O = @(@('0', 'Non'), @('60', '1 min'), @('180', '3 min'), @('300', '5 min')) }
        @{ K = 'skipIntro'; T = 'toggle'; L = 'Passer la vidéo d''introduction'; D = 'Seulement la vidéo du lancement ; les cinématiques restent.' }
        @{ K = 'minimize'; T = 'toggle'; L = 'Réduire ce menu pendant la partie'; D = 'Il revient tout seul à la fin, avec le résumé de la partie.' }
        @{ H = 'Contrôles' }
        @{ K = 'kbm'; T = 'toggle'; L = 'Clavier et souris façon PC'; D = 'Caméra à la souris 1:1, conduite au clavier (Z/S, Maj/Ctrl), caméra de véhicule automatique.' }
        @{ K = 'prompts'; T = 'seg'; L = 'Icônes des boutons'; D = 'Celles affichées par le jeu.'
            O = @(@('auto', 'Auto'), @('xbox', 'Xbox'), @('playstation', 'PlayStation'), @('keyboard', 'Clavier')) }
        @{ K = 'pad'; T = 'seg'; L = 'Manette PlayStation'; D = 'DualSense : barre lumineuse, gâchettes adaptatives et vibrations. DualShock 4 : barre lumineuse.'
            O = @(@('auto', 'Standard'), @('dualsense', 'DualSense'), @('dualshock', 'DualShock 4')) }
        @{ H = 'Extras' }
        @{ K = 'youtube'; T = 'toggle'; L = 'Application YouTube du téléphone'; D = 'L''application ajoutée au téléphone du jeu par ReVIctory.' }
    )
    Moteur = @(
        @{ H = 'Optimisations du moteur' }
        @{ K = 'fast'; T = 'toggle'; L = 'Rendu rapide'; D = 'Les correctifs de rendu mesurés (files, barrières, pipelines). Coupé en mode sans échec.' }
        @{ K = 'stream'; T = 'toggle'; L = 'Chargement élargi'; D = 'Plus de lots de textures en vol : moins de textures floues en roulant vite.' }
        @{ K = 'soft'; T = 'toggle'; L = 'Table de pages logicielle'; D = 'Le chemin de chargement des textures du moteur actuel.' }
        @{ K = 'gpuOpt'; T = 'toggle'; L = 'Optimisations carte graphique'; D = 'Shaders optimisés, demi-précision, barrières regroupées.' }
        @{ K = 'inplace'; T = 'seg'; L = 'Mémoire en place'; D = 'Sans gain mesuré sur ce PC : laisser par défaut.'
            O = @(@('', 'Par défaut'), @('0', 'Non'), @('1', 'Fenêtres'), @('2', 'Fenêtres + tampons')) }
        @{ K = 'threads'; T = 'seg'; L = 'Fils de préparation'; D = 'Combien de cœurs préparent les images. Auto suit le processeur.'
            O = @(@('auto', 'Auto'), @('low', 'Peu'), @('medium', 'Moyen'), @('high', 'Beaucoup'), @('max', 'Max')) }
        @{ K = 'autoWarm'; T = 'toggle'; L = 'Préparer les effets avant de jouer'; D = 'Après une mise à jour, prépare d''abord les effets déjà vus : moins de saccades en jeu.' }
        @{ H = 'Diagnostic' }
        @{ K = 'stats'; T = 'toggle'; L = 'Statistiques détaillées dans le journal'; D = 'Temps de la carte, mémoire et saccades de plus de 50 ms.' }
        @{ K = 'extra'; T = 'text'; L = 'Réglages libres'; D = 'VICTORY_NOM=valeur, un par ligne ou séparés par « ; ». Ils passent après tous les autres.' }
    )
}

# ---------------------------------------------------------------- fenetre
$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Halyard" Width="1200" Height="780" MinWidth="1000" MinHeight="640" WindowStartupLocation="CenterScreen"
        Background="#0A0E16" Foreground="#E8ECF4" FontFamily="Segoe UI Variable Text, Segoe UI" FontSize="14"
        UseLayoutRounding="True" SnapsToDevicePixels="True" TextOptions.TextFormattingMode="Ideal">
  <WindowChrome.WindowChrome>
    <WindowChrome CaptionHeight="46" ResizeBorderThickness="6" GlassFrameThickness="0" CornerRadius="0" UseAeroCaptionButtons="False"/>
  </WindowChrome.WindowChrome>
  <Window.Resources>
    <LinearGradientBrush x:Key="Accent" StartPoint="0,0" EndPoint="1,1">
      <GradientStop Color="#FF5E62" Offset="0"/><GradientStop Color="#FF9966" Offset="1"/>
    </LinearGradientBrush>
    <SolidColorBrush x:Key="Card" Color="#121A28"/>
    <SolidColorBrush x:Key="Line" Color="#222C40"/>
    <SolidColorBrush x:Key="Sub" Color="#8C98AF"/>
    <FontFamily x:Key="Icons">Segoe Fluent Icons, Segoe MDL2 Assets</FontFamily>
    <DrawingImage x:Key="Logo">
      <DrawingImage.Drawing>
        <DrawingGroup>
          <GeometryDrawing Brush="#00000000" Geometry="M0,0 H48 V48 H0 Z"/>
          <GeometryDrawing Geometry="M22,5 L22,34 L7,34 Z"><GeometryDrawing.Brush>
            <LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#FF5E62" Offset="0"/><GradientStop Color="#FF9966" Offset="1"/></LinearGradientBrush>
          </GeometryDrawing.Brush></GeometryDrawing>
          <GeometryDrawing Brush="#FFD29A" Geometry="M26,10 L26,34 L40,34 Z"/>
          <GeometryDrawing Brush="#2ED3B7" Geometry="M4,38 L44,38 L38,44 L10,44 Z"/>
        </DrawingGroup>
      </DrawingImage.Drawing>
    </DrawingImage>

    <Style x:Key="Nav" TargetType="RadioButton">
      <Setter Property="Foreground" Value="#9AA6BD"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Margin" Value="12,2"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="RadioButton">
        <Border x:Name="B" CornerRadius="10" Background="Transparent" Padding="14,11">
          <Grid>
            <Border x:Name="Bar" Width="3" CornerRadius="2" HorizontalAlignment="Left" Margin="-14,2,0,2" Background="{StaticResource Accent}" Visibility="Hidden"/>
            <StackPanel Orientation="Horizontal">
              <TextBlock Text="{TemplateBinding Tag}" FontFamily="{StaticResource Icons}" FontSize="16" VerticalAlignment="Center" Margin="0,0,14,0"/>
              <ContentPresenter VerticalAlignment="Center"/>
            </StackPanel>
          </Grid>
        </Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Background" Value="#141C2C"/><Setter Property="Foreground" Value="#E8ECF4"/></Trigger>
          <Trigger Property="IsChecked" Value="True"><Setter TargetName="B" Property="Background" Value="#1A2336"/><Setter Property="Foreground" Value="White"/><Setter TargetName="Bar" Property="Visibility" Value="Visible"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>

    <Style x:Key="Seg" TargetType="RadioButton">
      <Setter Property="Foreground" Value="#B8C2D6"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Margin" Value="6,3,0,3"/><Setter Property="FontSize" Value="13"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="RadioButton">
        <Border x:Name="B" CornerRadius="8" Background="#182132" BorderBrush="#273148" BorderThickness="1" Padding="14,7">
          <ContentPresenter HorizontalAlignment="Center"/>
        </Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="#4A5878"/></Trigger>
          <Trigger Property="IsChecked" Value="True"><Setter TargetName="B" Property="Background" Value="{StaticResource Accent}"/><Setter TargetName="B" Property="BorderBrush" Value="Transparent"/><Setter Property="Foreground" Value="White"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.35"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>

    <Style x:Key="Switch" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox">
        <Border x:Name="T" Width="48" Height="26" CornerRadius="13" Background="#273148">
          <Ellipse x:Name="K" Width="20" Height="20" Fill="#C9D2E3" HorizontalAlignment="Left" Margin="3,0,0,0"/>
        </Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsChecked" Value="True">
            <Setter TargetName="T" Property="Background" Value="{StaticResource Accent}"/>
            <Setter TargetName="K" Property="HorizontalAlignment" Value="Right"/><Setter TargetName="K" Property="Margin" Value="0,0,3,0"/><Setter TargetName="K" Property="Fill" Value="White"/>
          </Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>

    <Style x:Key="Primary" TargetType="Button">
      <Setter Property="Foreground" Value="White"/><Setter Property="Cursor" Value="Hand"/><Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="B" CornerRadius="12" Background="{StaticResource Accent}" Padding="{TemplateBinding Padding}">
          <Border.Effect><DropShadowEffect x:Name="Glow" Color="#FF6A5E" BlurRadius="22" ShadowDepth="0" Opacity="0.45"/></Border.Effect>
          <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
        </Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Opacity" Value="0.92"/></Trigger>
          <Trigger Property="IsPressed" Value="True"><Setter TargetName="B" Property="Opacity" Value="0.8"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Background" Value="#2A3346"/><Setter Property="Foreground" Value="#7D879B"/><Setter TargetName="B" Property="Effect" Value="{x:Null}"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>

    <!-- le bouton Jouer en deux parties : JOUER, et la fleche qui ouvre le choix rapide -->
    <Style x:Key="PlayMain" TargetType="Button">
      <Setter Property="Foreground" Value="White"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="B" CornerRadius="12,0,0,12" Background="{StaticResource Accent}" Padding="{TemplateBinding Padding}">
          <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
        </Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Opacity" Value="0.92"/></Trigger>
          <Trigger Property="IsPressed" Value="True"><Setter TargetName="B" Property="Opacity" Value="0.8"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Background" Value="#2A3346"/><Setter Property="Foreground" Value="#7D879B"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="PlaySide" TargetType="Button">
      <Setter Property="Foreground" Value="White"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FontFamily" Value="{StaticResource Icons}"/><Setter Property="FontSize" Value="13"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="B" CornerRadius="0,12,12,0" Background="#E5555E" BorderBrush="#55FFFFFF" BorderThickness="1,0,0,0">
          <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
        </Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Background" Value="#F06A5E"/></Trigger>
          <Trigger Property="IsPressed" Value="True"><Setter TargetName="B" Property="Background" Value="#C94A52"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <!-- le choix rapide (menu sombre) -->
    <Style x:Key="DarkMenu" TargetType="ContextMenu">
      <Setter Property="OverridesDefaultStyle" Value="True"/><Setter Property="Foreground" Value="#E8ECF4"/>
      <Setter Property="FontFamily" Value="Segoe UI Variable Text, Segoe UI"/><Setter Property="FontSize" Value="13.5"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ContextMenu">
        <Border Background="#141C2B" BorderBrush="#2E3A55" BorderThickness="1" CornerRadius="12" Padding="6" MinWidth="290" Margin="0,6,0,0">
          <StackPanel IsItemsHost="True"/>
        </Border>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="DarkItem" TargetType="MenuItem">
      <Setter Property="OverridesDefaultStyle" Value="True"/><Setter Property="Foreground" Value="#E8ECF4"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="MenuItem">
        <Border x:Name="Bd" Background="Transparent" CornerRadius="7" Padding="8,8,14,8">
          <DockPanel>
            <TextBlock x:Name="Ic" DockPanel.Dock="Left" Width="26" Text="{TemplateBinding Tag}" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="13" Foreground="#8C98AF" VerticalAlignment="Center"/>
            <TextBlock x:Name="Chk" DockPanel.Dock="Right" Text="&#xE73E;" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="12" Foreground="#FF9A70" VerticalAlignment="Center" Margin="14,0,0,0" Visibility="Hidden"/>
            <ContentPresenter ContentSource="Header" VerticalAlignment="Center" RecognizesAccessKey="False"/>
          </DockPanel>
        </Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsChecked" Value="True"><Setter TargetName="Chk" Property="Visibility" Value="Visible"/><Setter TargetName="Ic" Property="Foreground" Value="#FF9A70"/></Trigger>
          <Trigger Property="IsHighlighted" Value="True"><Setter TargetName="Bd" Property="Background" Value="#23304A"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter Property="Foreground" Value="#5F6B82"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="MenuHead" TargetType="MenuItem">
      <Setter Property="OverridesDefaultStyle" Value="True"/><Setter Property="IsEnabled" Value="False"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="MenuItem">
        <TextBlock Text="{TemplateBinding Header}" FontSize="10.5" FontWeight="SemiBold" Foreground="#7F8BA3" Margin="10,10,10,4"/>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="MenuSep" TargetType="Separator">
      <Setter Property="OverridesDefaultStyle" Value="True"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Separator">
        <Border Height="1" Background="#222C40" Margin="8,5"/>
      </ControlTemplate></Setter.Value></Setter>
    </Style>

    <Style x:Key="Ghost" TargetType="Button">
      <Setter Property="Foreground" Value="#DDE3EE"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Padding" Value="16,9"/><Setter Property="Margin" Value="0,0,8,0"/><Setter Property="FontSize" Value="13"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="B" CornerRadius="9" Background="#182132" BorderBrush="#2A3550" BorderThickness="1" Padding="{TemplateBinding Padding}">
          <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
        </Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="#FF8A62"/><Setter TargetName="B" Property="Background" Value="#1D273B"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.4"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>

    <Style x:Key="Cap" TargetType="Button">
      <Setter Property="Foreground" Value="#9AA6BD"/><Setter Property="Width" Value="46"/><Setter Property="Height" Value="34"/>
      <Setter Property="FontFamily" Value="{StaticResource Icons}"/><Setter Property="FontSize" Value="10"/>
      <Setter Property="WindowChrome.IsHitTestVisibleInChrome" Value="True"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="B" Background="Transparent" CornerRadius="6"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Background" Value="#1D273B"/><Setter Property="Foreground" Value="White"/></Trigger></ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>

    <Style x:Key="CardBtn" TargetType="RadioButton">
      <Setter Property="Cursor" Value="Hand"/><Setter Property="Foreground" Value="#E8ECF4"/><Setter Property="Margin" Value="0,0,14,14"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="RadioButton">
        <Border x:Name="B" CornerRadius="14" Background="#121A28" BorderBrush="#222C40" BorderThickness="1.5" Padding="18,16">
          <ContentPresenter/>
        </Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Background" Value="#162033"/><Setter TargetName="B" Property="BorderBrush" Value="#3A4766"/></Trigger>
          <Trigger Property="IsChecked" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="#FF7A60"/><Setter TargetName="B" Property="Background" Value="#1C1E2C"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>

    <ControlTemplate x:Key="ComboToggle" TargetType="ToggleButton">
      <Border x:Name="B" Background="#182132" BorderBrush="#273148" BorderThickness="1" CornerRadius="8">
        <TextBlock Text="&#xE70D;" FontFamily="{StaticResource Icons}" FontSize="10" Foreground="#8C98AF" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,12,0"/>
      </Border>
      <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="#4A5878"/></Trigger></ControlTemplate.Triggers>
    </ControlTemplate>
    <Style TargetType="ComboBox">
      <Setter Property="Foreground" Value="#E8ECF4"/><Setter Property="Height" Value="36"/><Setter Property="MinWidth" Value="280"/><Setter Property="FontSize" Value="13"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ComboBox">
        <Grid>
          <ToggleButton Template="{StaticResource ComboToggle}" Focusable="False" ClickMode="Press"
                        IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}"/>
          <ContentPresenter IsHitTestVisible="False" Content="{TemplateBinding SelectionBoxItem}" Margin="14,0,34,0" VerticalAlignment="Center"/>
          <Popup IsOpen="{TemplateBinding IsDropDownOpen}" Placement="Bottom" AllowsTransparency="True" Focusable="False" PopupAnimation="Fade">
            <Border Background="#182132" BorderBrush="#2E3A55" BorderThickness="1" CornerRadius="8" Margin="0,4,0,0" Padding="4"
                    MinWidth="{Binding ActualWidth, RelativeSource={RelativeSource TemplatedParent}}" MaxHeight="340">
              <ScrollViewer VerticalScrollBarVisibility="Auto"><ItemsPresenter/></ScrollViewer>
            </Border>
          </Popup>
        </Grid>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="ComboBoxItem">
      <Setter Property="Foreground" Value="#DDE3EE"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ComboBoxItem">
        <Border x:Name="B" CornerRadius="6" Padding="12,8" Background="Transparent"><ContentPresenter/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsHighlighted" Value="True"><Setter TargetName="B" Property="Background" Value="#243049"/></Trigger>
          <Trigger Property="IsSelected" Value="True"><Setter Property="Foreground" Value="#FF9A70"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="TextBox">
      <Setter Property="Background" Value="#182132"/><Setter Property="Foreground" Value="#E8ECF4"/><Setter Property="BorderBrush" Value="#273148"/>
      <Setter Property="CaretBrush" Value="#FF9A70"/><Setter Property="Padding" Value="10,8"/><Setter Property="FontSize" Value="13"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="TextBox">
        <Border x:Name="B" CornerRadius="8" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1">
          <ScrollViewer x:Name="PART_ContentHost" Margin="{TemplateBinding Padding}"/>
        </Border>
        <ControlTemplate.Triggers><Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="#FF8A62"/></Trigger></ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="8"/><Setter Property="Background" Value="Transparent"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ScrollBar">
        <Track x:Name="PART_Track" IsDirectionReversed="True">
          <Track.Thumb><Thumb><Thumb.Template><ControlTemplate TargetType="Thumb"><Border CornerRadius="4" Background="#2A3550" Margin="1,2"/></ControlTemplate></Thumb.Template></Thumb></Track.Thumb>
        </Track>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="H1" TargetType="TextBlock"><Setter Property="FontSize" Value="28"/><Setter Property="FontWeight" Value="SemiBold"/><Setter Property="FontFamily" Value="Segoe UI Variable Display, Segoe UI"/></Style>
    <Style x:Key="SubText" TargetType="TextBlock"><Setter Property="Foreground" Value="#8C98AF"/><Setter Property="TextWrapping" Value="Wrap"/><Setter Property="FontSize" Value="13"/></Style>
    <Style x:Key="PanelCard" TargetType="Border"><Setter Property="Background" Value="#121A28"/><Setter Property="BorderBrush" Value="#1E283B"/><Setter Property="BorderThickness" Value="1"/><Setter Property="CornerRadius" Value="14"/><Setter Property="Padding" Value="22,18"/><Setter Property="Margin" Value="0,0,0,14"/></Style>
  </Window.Resources>

  <Border x:Name="Root" Background="#0A0E16">
    <Grid>
      <Grid.ColumnDefinitions><ColumnDefinition Width="250"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>

      <!-- barre laterale -->
      <Border Background="#0D131E" BorderBrush="#182033" BorderThickness="0,0,1,0">
        <DockPanel>
          <StackPanel DockPanel.Dock="Top" Orientation="Horizontal" Margin="24,26,0,30">
            <Image Source="{StaticResource Logo}" Width="40" Height="40"/>
            <StackPanel Margin="12,0,0,0" VerticalAlignment="Center">
              <TextBlock Text="HALYARD" FontSize="21" FontWeight="Bold" FontFamily="Segoe UI Variable Display, Segoe UI"/>
              <TextBlock Text="lanceur" FontSize="12" Foreground="#8C98AF" Margin="1,-2,0,0"/>
            </StackPanel>
          </StackPanel>
          <StackPanel DockPanel.Dock="Bottom" Margin="22,0,22,20">
            <Border x:Name="FwChip" CornerRadius="9" Background="#141C2B" Padding="12,9" Margin="0,0,0,8" Cursor="Hand">
              <StackPanel Orientation="Horizontal">
                <Ellipse x:Name="FwDot" Width="9" Height="9" Fill="#FFB020" VerticalAlignment="Center"/>
                <TextBlock x:Name="FwText" Text="Pare-feu : vérification…" FontSize="12" Margin="10,0,0,0" Foreground="#B8C2D6"/>
              </StackPanel>
            </Border>
            <TextBlock x:Name="GpuText" FontSize="11" Foreground="#5F6B82" TextWrapping="Wrap"/>
          </StackPanel>
          <StackPanel x:Name="Nav">
            <RadioButton x:Name="NavHome" Style="{StaticResource Nav}" Tag="&#xE768;" Content="Jouer" GroupName="nav" IsChecked="True"/>
            <RadioButton x:Name="NavImage" Style="{StaticResource Nav}" Tag="&#xE7F4;" Content="Image et fluidité" GroupName="nav"/>
            <RadioButton x:Name="NavJeu" Style="{StaticResource Nav}" Tag="&#xE7FC;" Content="Jeu et manette" GroupName="nav"/>
            <RadioButton x:Name="NavProfils" Style="{StaticResource Nav}" Tag="&#xE77B;" Content="Pseudo et sauvegardes" GroupName="nav"/>
            <RadioButton x:Name="NavMoteur" Style="{StaticResource Nav}" Tag="&#xE950;" Content="Moteur" GroupName="nav"/>
            <RadioButton x:Name="NavOutils" Style="{StaticResource Nav}" Tag="&#xE90F;" Content="Installation et outils" GroupName="nav"/>
            <RadioButton x:Name="NavInfo" Style="{StaticResource Nav}" Tag="&#xE946;" Content="À propos" GroupName="nav"/>
          </StackPanel>
        </DockPanel>
      </Border>

      <Grid Grid.Column="1">
        <Grid.RowDefinitions><RowDefinition Height="46"/><RowDefinition Height="*"/></Grid.RowDefinitions>
        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,6,8,0" VerticalAlignment="Top">
          <Button x:Name="BtnMin" Style="{StaticResource Cap}" Content="&#xE921;"/>
          <Button x:Name="BtnMax" Style="{StaticResource Cap}" Content="&#xE922;"/>
          <Button x:Name="BtnClose" Style="{StaticResource Cap}" Content="&#xE8BB;"/>
        </StackPanel>

        <Grid Grid.Row="1">
          <!-- JOUER -->
          <ScrollViewer x:Name="PageHome" VerticalScrollBarVisibility="Auto">
            <StackPanel Margin="40,0,40,36">
              <Border CornerRadius="20" Height="250" ClipToBounds="True">
                <Border.Background>
                  <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                    <GradientStop Color="#16223F" Offset="0"/><GradientStop Color="#2B1E46" Offset="0.55"/><GradientStop Color="#5A2638" Offset="1"/>
                  </LinearGradientBrush>
                </Border.Background>
                <Grid>
                  <Ellipse Width="320" Height="320" HorizontalAlignment="Right" VerticalAlignment="Bottom" Margin="0,0,40,-190">
                    <Ellipse.Fill><RadialGradientBrush><GradientStop Color="#C0FF8A5C" Offset="0"/><GradientStop Color="#40FF5E62" Offset="0.6"/><GradientStop Color="#00FF5E62" Offset="1"/></RadialGradientBrush></Ellipse.Fill>
                  </Ellipse>
                  <Path Data="M0,210 C150,180 260,235 420,205 C580,175 700,230 900,200 L900,250 L0,250 Z" Fill="#300A0E16" Stretch="None" VerticalAlignment="Bottom"/>
                  <Path Data="M0,228 C170,205 300,248 470,224 C640,200 760,245 1000,220 L1000,250 L0,250 Z" Fill="#600A0E16" Stretch="None" VerticalAlignment="Bottom"/>
                  <Grid Margin="38,30,38,30">
                    <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                    <StackPanel VerticalAlignment="Center">
                      <TextBlock x:Name="HeroKicker" Text="PRÊT À JOUER" FontSize="12" FontWeight="SemiBold" Foreground="#FFB08A"/>
                      <TextBlock x:Name="HeroTitle" Text="Bonne partie !" FontSize="34" FontWeight="SemiBold" FontFamily="Segoe UI Variable Display, Segoe UI" Margin="0,4,0,6"/>
                      <TextBlock x:Name="HeroSub" FontSize="14" Foreground="#C9D0DF" TextWrapping="Wrap" MaxWidth="520" HorizontalAlignment="Left"/>
                      <Border x:Name="ProfileChip" CornerRadius="16" Background="#33FFFFFF" Padding="6,5,14,5" Margin="0,16,0,0" HorizontalAlignment="Left" Cursor="Hand">
                        <StackPanel Orientation="Horizontal">
                          <Border Width="24" Height="24" CornerRadius="12" Background="{StaticResource Accent}">
                            <TextBlock x:Name="ProfileInitial" Text="P" FontSize="12" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                          </Border>
                          <TextBlock x:Name="ProfileName" Text="Player" FontSize="13" FontWeight="SemiBold" Margin="9,0,0,0" VerticalAlignment="Center"/>
                          <TextBlock Text="  ·  changer" FontSize="12" Foreground="#D0D6E2" VerticalAlignment="Center"/>
                        </StackPanel>
                      </Border>
                    </StackPanel>
                    <StackPanel Grid.Column="1" VerticalAlignment="Center">
                      <Grid x:Name="PlayGroup" HorizontalAlignment="Center">
                        <Grid.Effect><DropShadowEffect x:Name="PlayGlow" Color="#FF6A5E" BlurRadius="22" ShadowDepth="0" Opacity="0.45"/></Grid.Effect>
                        <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                        <Button x:Name="PlayBtn" Style="{StaticResource PlayMain}" Width="226" Height="70" Padding="16,0">
                          <StackPanel Orientation="Horizontal">
                            <TextBlock x:Name="PlayIcon" Text="&#xE768;" FontFamily="{StaticResource Icons}" FontSize="20" VerticalAlignment="Center" Margin="0,0,14,0"/>
                            <StackPanel VerticalAlignment="Center">
                              <TextBlock x:Name="PlayText" Text="JOUER" FontSize="21" FontWeight="Bold"/>
                              <TextBlock x:Name="PlaySub" FontSize="11.5" Opacity="0.88" Margin="1,-1,0,0" TextTrimming="CharacterEllipsis" MaxWidth="150"/>
                            </StackPanel>
                          </StackPanel>
                        </Button>
                        <Button x:Name="PlayMore" Grid.Column="1" Style="{StaticResource PlaySide}" Width="44" Height="70" Content="&#xE70D;" ToolTip="Choisir le préréglage et le pseudo, arrêter la partie…"/>
                      </Grid>
                      <TextBlock x:Name="PlayHint" FontSize="12" Foreground="#C9D0DF" HorizontalAlignment="Center" Margin="0,10,0,0" TextAlignment="Center" MaxWidth="260" TextWrapping="Wrap"/>
                    </StackPanel>
                  </Grid>
                </Grid>
              </Border>

              <!-- partie en cours -->
              <Border x:Name="RunCard" Style="{StaticResource PanelCard}" Margin="0,16,0,0" Visibility="Collapsed">
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <StackPanel Width="130" VerticalAlignment="Center">
                    <TextBlock x:Name="RunFps" Text="—" FontSize="44" FontWeight="Bold" FontFamily="Segoe UI Variable Display, Segoe UI" Foreground="#FF9A70" HorizontalAlignment="Center"/>
                    <TextBlock x:Name="RunFpsLabel" Text="images/s" FontSize="12" Foreground="#8C98AF" HorizontalAlignment="Center"/>
                  </StackPanel>
                  <StackPanel Grid.Column="1" Margin="18,0" VerticalAlignment="Center">
                    <TextBlock x:Name="RunTitle" Text="Démarrage du moteur…" FontSize="17" FontWeight="SemiBold"/>
                    <TextBlock x:Name="RunSub" Style="{StaticResource SubText}" Margin="0,4,0,0"/>
                    <Border Height="6" CornerRadius="3" Background="#1E283B" Margin="0,12,0,0">
                      <Border x:Name="RunBar" Height="6" CornerRadius="3" Background="{StaticResource Accent}" HorizontalAlignment="Left" Width="0"/>
                    </Border>
                  </StackPanel>
                  <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center">
                    <Button x:Name="RunLog" Style="{StaticResource Ghost}" Content="Journal"/>
                    <Button x:Name="RunStop" Style="{StaticResource Ghost}" Content="Arrêter la partie" Margin="0"/>
                  </StackPanel>
                </Grid>
              </Border>

              <!-- a regler avant de jouer -->
              <Border x:Name="SetupCard" Style="{StaticResource PanelCard}" Margin="0,16,0,0" Visibility="Collapsed" BorderBrush="#5A3A2A">
                <StackPanel>
                  <TextBlock Text="Encore une étape avant de jouer" FontSize="17" FontWeight="SemiBold"/>
                  <StackPanel x:Name="SetupRows" Margin="0,10,0,0"/>
                </StackPanel>
              </Border>

              <TextBlock Text="Préréglages" FontSize="18" FontWeight="SemiBold" Margin="2,26,0,4"/>
              <TextBlock x:Name="PresetHint" Style="{StaticResource SubText}" Margin="2,0,0,14" Text="Un clic règle tout d'un coup ; chaque réglage se change ensuite dans les autres pages."/>
              <WrapPanel x:Name="PresetPanel"/>

              <Grid Margin="0,10,0,0">
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="14"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                <Border Style="{StaticResource PanelCard}">
                  <StackPanel>
                    <TextBlock Text="DERNIÈRE PARTIE" FontSize="11" FontWeight="SemiBold" Foreground="#8C98AF"/>
                    <StackPanel x:Name="LastPanel" Margin="0,10,0,0"/>
                  </StackPanel>
                </Border>
                <Border Grid.Column="2" Style="{StaticResource PanelCard}">
                  <StackPanel>
                    <TextBlock Text="EN JEU" FontSize="11" FontWeight="SemiBold" Foreground="#8C98AF"/>
                    <Grid Margin="0,10,0,0" x:Name="KeysGrid">
                      <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                    </Grid>
                  </StackPanel>
                </Border>
              </Grid>
            </StackPanel>
          </ScrollViewer>

          <ScrollViewer x:Name="PageImage" VerticalScrollBarVisibility="Auto" Visibility="Collapsed">
            <StackPanel Margin="40,0,40,36">
              <TextBlock Text="Image et fluidité" Style="{StaticResource H1}"/>
              <TextBlock Style="{StaticResource SubText}" Margin="0,6,0,8" Text="Console imitée, mise à l'échelle, génération d'images, limite d'images, HDR."/>
              <StackPanel x:Name="RowsImage"/>
            </StackPanel>
          </ScrollViewer>
          <ScrollViewer x:Name="PageJeu" VerticalScrollBarVisibility="Auto" Visibility="Collapsed">
            <StackPanel Margin="40,0,40,36">
              <TextBlock Text="Jeu et manette" Style="{StaticResource H1}"/>
              <TextBlock Style="{StaticResource SubText}" Margin="0,6,0,8" Text="Démarrage, clavier et souris, manettes."/>
              <StackPanel x:Name="RowsJeu"/>
            </StackPanel>
          </ScrollViewer>
          <ScrollViewer x:Name="PageMoteur" VerticalScrollBarVisibility="Auto" Visibility="Collapsed">
            <StackPanel Margin="40,0,40,36">
              <TextBlock Text="Moteur" Style="{StaticResource H1}"/>
              <TextBlock Style="{StaticResource SubText}" Margin="0,6,0,8" Text="Pour les curieux : ce qui est réglé ici est déjà au mieux pour la plupart des PC."/>
              <StackPanel x:Name="RowsMoteur"/>
            </StackPanel>
          </ScrollViewer>

          <ScrollViewer x:Name="PageProfils" VerticalScrollBarVisibility="Auto" Visibility="Collapsed">
            <StackPanel Margin="40,0,40,36">
              <TextBlock Text="Pseudo et sauvegardes" Style="{StaticResource H1}"/>
              <TextBlock Style="{StaticResource SubText}" Margin="0,6,0,18" Text="Comme sur la console : le pseudo choisi est le nom que le jeu affiche, et chaque pseudo a ses propres sauvegardes. Le jeu sauvegarde tout seul (sauvegarde automatique) ; avant chaque partie, Halyard garde une copie des sauvegardes du pseudo (les 10 dernières)."/>
              <WrapPanel x:Name="ProfilePanel"/>
              <Border Style="{StaticResource PanelCard}" Margin="0,8,0,14">
                <StackPanel>
                  <TextBlock Text="Nouveau pseudo" FontSize="16" FontWeight="SemiBold"/>
                  <TextBlock Style="{StaticResource SubText}" Margin="0,4,0,12" Text="24 caractères au plus : lettres sans accent, chiffres, espaces, - et _."/>
                  <StackPanel Orientation="Horizontal">
                    <TextBox x:Name="NewProfile" Width="300" MaxLength="24" FontSize="15" VerticalContentAlignment="Center"/>
                    <Button x:Name="NewProfileBtn" Style="{StaticResource Primary}" Content="Créer et choisir" Padding="20,10" Margin="10,0,0,0"/>
                  </StackPanel>
                  <StackPanel Orientation="Horizontal" Margin="0,14,0,0">
                    <CheckBox x:Name="NewProfileCopy" Style="{StaticResource Switch}" IsChecked="False" VerticalAlignment="Center"/>
                    <TextBlock x:Name="NewProfileCopyText" FontSize="13" Foreground="#C9D0DF" Margin="12,0,0,0" VerticalAlignment="Center" TextWrapping="Wrap" MaxWidth="560"/>
                  </StackPanel>
                  <TextBlock x:Name="NewProfileMsg" FontSize="12" Foreground="#FF7A7A" Margin="2,8,0,0"/>
                </StackPanel>
              </Border>
              <StackPanel Orientation="Horizontal">
                <Button x:Name="RestoreBtn" Style="{StaticResource Ghost}" Content="Revenir à une sauvegarde précédente…"/>
                <Button x:Name="OpenSaves" Style="{StaticResource Ghost}" Content="Ouvrir le dossier des sauvegardes"/>
              </StackPanel>
            </StackPanel>
          </ScrollViewer>

          <ScrollViewer x:Name="PageOutils" VerticalScrollBarVisibility="Auto" Visibility="Collapsed">
            <StackPanel Margin="40,0,40,36">
              <TextBlock Text="Installation et outils" Style="{StaticResource H1}"/>
              <TextBlock Style="{StaticResource SubText}" Margin="0,6,0,18" Text="Où sont les fichiers, le pare-feu, la préparation des effets."/>
              <StackPanel x:Name="PathRows"/>
              <Border Style="{StaticResource PanelCard}">
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <StackPanel>
                    <TextBlock Text="Pare-feu" FontSize="15" FontWeight="SemiBold"/>
                    <TextBlock x:Name="FwLong" Style="{StaticResource SubText}" Margin="0,4,20,0"/>
                  </StackPanel>
                  <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                    <Button x:Name="FwCheck" Style="{StaticResource Ghost}" Content="Vérifier"/>
                    <Button x:Name="FwBlock" Style="{StaticResource Ghost}" Content="Bloquer victory.exe" Margin="0"/>
                  </StackPanel>
                </Grid>
              </Border>
              <Border Style="{StaticResource PanelCard}">
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <StackPanel>
                    <TextBlock Text="Préparer les effets" FontSize="15" FontWeight="SemiBold"/>
                    <TextBlock Style="{StaticResource SubText}" Margin="0,4,20,0" Text="Compile d'avance les effets que le jeu a déjà demandés, pour moins de saccades. « Tout » prépare aussi ceux des parties passées non encore vus avec ces réglages (une heure environ la première fois). Ne pas jouer pendant ce temps."/>
                  </StackPanel>
                  <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                    <Button x:Name="WarmBtn" Style="{StaticResource Ghost}" Content="Préparer"/>
                    <Button x:Name="WarmAllBtn" Style="{StaticResource Ghost}" Content="Tout préparer" Margin="0"/>
                  </StackPanel>
                </Grid>
              </Border>
              <Border Style="{StaticResource PanelCard}">
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <StackPanel>
                    <TextBlock Text="Raccourcis et journaux" FontSize="15" FontWeight="SemiBold"/>
                    <TextBlock Style="{StaticResource SubText}" Margin="0,4,20,0" Text="Un raccourci Halyard sur le bureau et dans le menu Démarrer ; les journaux des parties."/>
                  </StackPanel>
                  <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                    <Button x:Name="ShortcutBtn" Style="{StaticResource Ghost}" Content="Créer les raccourcis"/>
                    <Button x:Name="LogsBtn" Style="{StaticResource Ghost}" Content="Journaux" Margin="0"/>
                  </StackPanel>
                </Grid>
              </Border>
              <Border Style="{StaticResource PanelCard}">
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <StackPanel>
                    <TextBlock Text="Réglages d'origine" FontSize="15" FontWeight="SemiBold"/>
                    <TextBlock Style="{StaticResource SubText}" Margin="0,4,20,0" Text="Remet tous les réglages comme au premier lancement (le préréglage Conseillé). Les chemins, les pseudos et les sauvegardes restent."/>
                  </StackPanel>
                  <Button x:Name="ResetBtn" Grid.Column="1" Style="{StaticResource Ghost}" Content="Réinitialiser" Margin="0" VerticalAlignment="Center"/>
                </Grid>
              </Border>
            </StackPanel>
          </ScrollViewer>

          <ScrollViewer x:Name="PageInfo" VerticalScrollBarVisibility="Auto" Visibility="Collapsed">
            <StackPanel Margin="40,0,40,36">
              <StackPanel Orientation="Horizontal" Margin="0,0,0,18">
                <Image Source="{StaticResource Logo}" Width="64" Height="64"/>
                <StackPanel Margin="16,0,0,0" VerticalAlignment="Center">
                  <TextBlock Text="Halyard" Style="{StaticResource H1}"/>
                  <TextBlock x:Name="InfoVersion" Style="{StaticResource SubText}"/>
                </StackPanel>
              </StackPanel>
              <Border Style="{StaticResource PanelCard}">
                <StackPanel>
                  <TextBlock Text="Ce qui a été mesuré sur ce PC" FontSize="15" FontWeight="SemiBold"/>
                  <TextBlock x:Name="InfoTests" Style="{StaticResource SubText}" Margin="0,6,0,0"/>
                </StackPanel>
              </Border>
              <Border Style="{StaticResource PanelCard}">
                <StackPanel>
                  <TextBlock Text="Moteur" FontSize="15" FontWeight="SemiBold"/>
                  <TextBlock Style="{StaticResource SubText}" Margin="0,6,0,0" Text="Halyard tourne sur le moteur de ReVIctory (GPL-3), avec ses propres ajouts : ce menu, l'appui automatique sur A, la vérification du pare-feu. Le jeu tourne hors ligne : victory.exe est bloqué dans le pare-feu avant chaque lancement, et le dossier du jeu n'est jamais modifié."/>
                </StackPanel>
              </Border>
              <Border Style="{StaticResource PanelCard}">
                <StackPanel>
                  <TextBlock Text="Ce PC" FontSize="15" FontWeight="SemiBold"/>
                  <TextBlock x:Name="InfoPc" Style="{StaticResource SubText}" Margin="0,6,0,0"/>
                </StackPanel>
              </Border>
            </StackPanel>
          </ScrollViewer>

          <!-- le pseudo, demande au premier lancement -->
          <Grid x:Name="NameDlg" Background="#B0060A10" Visibility="Collapsed">
            <Border Width="540" CornerRadius="16" Background="#141C2B" BorderBrush="#2A3550" BorderThickness="1" Padding="30,26" VerticalAlignment="Center" HorizontalAlignment="Center">
              <Border.Effect><DropShadowEffect BlurRadius="40" ShadowDepth="0" Opacity="0.6"/></Border.Effect>
              <StackPanel>
                <StackPanel Orientation="Horizontal">
                  <Border Width="40" Height="40" CornerRadius="20" Background="{StaticResource Accent}">
                    <TextBlock Text="&#xE77B;" FontFamily="{StaticResource Icons}" FontSize="17" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                  </Border>
                  <TextBlock Text="Ton pseudo" FontSize="21" FontWeight="SemiBold" VerticalAlignment="Center" Margin="14,0,0,0"/>
                </StackPanel>
                <TextBlock Style="{StaticResource SubText}" FontSize="14" Margin="0,14,0,0" Text="C'est le nom que le jeu affiche, comme le gamertag sur la console. Chaque pseudo a ses propres sauvegardes ; il se change ensuite dans « Pseudo et sauvegardes »."/>
                <TextBox x:Name="NameBox" MaxLength="24" FontSize="16" Margin="0,16,0,0"/>
                <TextBlock x:Name="NameMsg" FontSize="12" Foreground="#FF7A7A" Margin="2,6,0,0"/>
                <StackPanel x:Name="NameCopyRow" Orientation="Horizontal" Margin="0,10,0,0">
                  <CheckBox x:Name="NameCopy" Style="{StaticResource Switch}" IsChecked="True" VerticalAlignment="Center"/>
                  <TextBlock x:Name="NameCopyText" FontSize="13" Foreground="#C9D0DF" Margin="12,0,0,0" VerticalAlignment="Center" TextWrapping="Wrap" MaxWidth="400"/>
                </StackPanel>
                <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,24,0,0">
                  <Button x:Name="NameSkip" Style="{StaticResource Ghost}" Content="Rester « Player »"/>
                  <Button x:Name="NameOk" Style="{StaticResource Primary}" Content="Valider et jouer" Padding="22,10"/>
                </StackPanel>
              </StackPanel>
            </Border>
          </Grid>

          <!-- revenir a une sauvegarde precedente -->
          <Grid x:Name="BackupDlg" Background="#B0060A10" Visibility="Collapsed">
            <Border Width="560" CornerRadius="16" Background="#141C2B" BorderBrush="#2A3550" BorderThickness="1" Padding="30,26" VerticalAlignment="Center" HorizontalAlignment="Center">
              <Border.Effect><DropShadowEffect BlurRadius="40" ShadowDepth="0" Opacity="0.6"/></Border.Effect>
              <StackPanel>
                <TextBlock x:Name="BackupTitle" FontSize="20" FontWeight="SemiBold" TextWrapping="Wrap"/>
                <TextBlock Style="{StaticResource SubText}" FontSize="13.5" Margin="0,10,0,14" Text="Halyard copie les sauvegardes juste avant chaque partie (et avant chaque retour en arrière). Les sauvegardes actuelles sont copiées elles aussi avant de revenir en arrière : rien n'est perdu."/>
                <ScrollViewer MaxHeight="300" VerticalScrollBarVisibility="Auto">
                  <StackPanel x:Name="BackupList"/>
                </ScrollViewer>
                <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,20,0,0">
                  <Button x:Name="BackupNo" Style="{StaticResource Ghost}" Content="Annuler"/>
                  <Button x:Name="BackupOk" Style="{StaticResource Primary}" Content="Revenir à cette sauvegarde" Padding="22,10"/>
                </StackPanel>
              </StackPanel>
            </Border>
          </Grid>

          <!-- boite de dialogue -->
          <Grid x:Name="Dialog" Background="#B0060A10" Visibility="Collapsed">
            <Border Width="480" CornerRadius="16" Background="#141C2B" BorderBrush="#2A3550" BorderThickness="1" Padding="28,24" VerticalAlignment="Center" HorizontalAlignment="Center">
              <Border.Effect><DropShadowEffect BlurRadius="40" ShadowDepth="0" Opacity="0.6"/></Border.Effect>
              <StackPanel>
                <TextBlock x:Name="DlgTitle" FontSize="18" FontWeight="SemiBold" TextWrapping="Wrap"/>
                <TextBlock x:Name="DlgText" Style="{StaticResource SubText}" FontSize="14" Margin="0,10,0,22"/>
                <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                  <Button x:Name="DlgNo" Style="{StaticResource Ghost}" Content="Annuler"/>
                  <Button x:Name="DlgYes" Style="{StaticResource Primary}" Content="OK" Padding="22,10"/>
                </StackPanel>
              </StackPanel>
            </Border>
          </Grid>
        </Grid>
      </Grid>
    </Grid>
  </Border>
</Window>
'@
$window = [Windows.Markup.XamlReader]::Parse($xaml)
try { $window.Icon = $window.FindResource('Logo') } catch {}
function N([string]$n) { $window.FindName($n) }
$UI = @{ Busy = $false; Rows = New-Object System.Collections.ArrayList; Proc = $null; Fw = 'unknown'; FwJob = $null; DlgYes = $null }
$bc = New-Object Windows.Media.BrushConverter
function Brush([string]$c) { $bc.ConvertFromString($c) }

function New-Text([string]$t, [double]$size = 14, [string]$color = '#E8ECF4', [string]$weight = 'Normal') {
    $tb = New-Object Windows.Controls.TextBlock
    $tb.Text = $t; $tb.FontSize = $size; $tb.Foreground = Brush $color; $tb.FontWeight = $weight; $tb.TextWrapping = 'Wrap'
    return $tb
}

# ---------------------------------------------------------------- lignes de reglages
function Get-Options($row) {
    $o = $row.O
    if ($o -is [scriptblock]) { $o = & $o }
    return @($o | Where-Object { $_.Count -lt 3 -or $_[2] -ne 'nvidia' -or $isNvidia })
}

function Build-Rows([string]$page, $panel) {
    foreach ($row in $Schema[$page]) {
        if ($row.H) {
            $h = New-Text $row.H.ToUpper() 11 '#8C98AF' 'SemiBold'
            $h.Margin = '2,22,0,10'
            [void]$panel.Children.Add($h)
            continue
        }
        $card = New-Object Windows.Controls.Border
        $card.Style = $window.FindResource('PanelCard'); $card.Margin = '0,0,0,8'; $card.Padding = '22,16'
        $grid = New-Object Windows.Controls.Grid
        $c1 = New-Object Windows.Controls.ColumnDefinition; $c1.Width = '*'
        $c2 = New-Object Windows.Controls.ColumnDefinition; $c2.Width = 'Auto'
        $grid.ColumnDefinitions.Add($c1); $grid.ColumnDefinitions.Add($c2)
        $left = New-Object Windows.Controls.StackPanel
        $left.Margin = '0,0,24,0'; $left.VerticalAlignment = 'Center'
        [void]$left.Children.Add((New-Text $row.L 15 '#E8ECF4' 'SemiBold'))
        $desc = New-Text '' 12.5 '#8C98AF'
        $desc.Margin = '0,4,0,0'
        [void]$left.Children.Add($desc)
        [void]$grid.Children.Add($left)
        $entry = @{ Row = $row; Card = $card; Desc = $desc; Control = $null }
        switch ($row.T) {
            'seg' {
                $wrap = New-Object Windows.Controls.WrapPanel
                $wrap.HorizontalAlignment = 'Right'; $wrap.VerticalAlignment = 'Center'; $wrap.MaxWidth = 470
                $entry.Control = $wrap
            }
            'toggle' {
                $cb = New-Object Windows.Controls.CheckBox
                $cb.Style = $window.FindResource('Switch'); $cb.VerticalAlignment = 'Center'; $cb.Tag = $row.K
                $cb.add_Click({ if (-not $UI.Busy) { Set-Setting $this.Tag ([bool]$this.IsChecked) } })
                $entry.Control = $cb
            }
            'combo' {
                $co = New-Object Windows.Controls.ComboBox
                $co.VerticalAlignment = 'Center'; $co.Tag = $row.K
                $co.add_SelectionChanged({ if (-not $UI.Busy -and $this.SelectedItem) { Set-Setting $this.Tag ([string]$this.SelectedItem.Tag) } })
                $entry.Control = $co
            }
            'text' {
                $tx = New-Object Windows.Controls.TextBox
                $tx.Width = 420; $tx.Height = 90; $tx.AcceptsReturn = $true; $tx.TextWrapping = 'Wrap'; $tx.VerticalScrollBarVisibility = 'Auto'
                $tx.FontFamily = 'Cascadia Mono, Consolas'; $tx.Tag = $row.K; $tx.Text = [string]$S[$row.K]
                $tx.add_LostFocus({ Set-Setting $this.Tag $this.Text })
                $entry.Control = $tx
            }
        }
        [Windows.Controls.Grid]::SetColumn($entry.Control, 1)
        [void]$grid.Children.Add($entry.Control)
        $card.Child = $grid
        [void]$panel.Children.Add($card)
        [void]$UI.Rows.Add($entry)
    }
}

function Update-Row($entry) {
    $row = $entry.Row
    $show = if ($row.Show) { [bool](& $row.Show) } else { $true }
    $entry.Card.Visibility = if ($show) { 'Visible' } else { 'Collapsed' }
    $entry.Desc.Text = if ($row.D -is [scriptblock]) { & $row.D } else { $row.D }
    $value = $S[$row.K]
    switch ($row.T) {
        'seg' {
            $opts = Get-Options $row
            $wrap = $entry.Control
            $sig = ($opts | ForEach-Object { $_[0] }) -join '|'
            if ($wrap.Tag -ne $sig) {
                $wrap.Children.Clear()
                foreach ($o in $opts) {
                    $rb = New-Object Windows.Controls.RadioButton
                    $rb.Style = $window.FindResource('Seg'); $rb.GroupName = 'g_' + $row.K; $rb.Content = $o[1]
                    $rb.Tag = @{ K = $row.K; V = $o[0] }
                    $rb.add_Checked({ if (-not $UI.Busy) { Set-Setting $this.Tag.K $this.Tag.V } })
                    [void]$wrap.Children.Add($rb)
                }
                $wrap.Tag = $sig
            }
            foreach ($rb in $wrap.Children) { $rb.IsChecked = ([string]$rb.Tag.V -eq [string]$value) }
        }
        'toggle' { $entry.Control.IsChecked = [bool]$value }
        'combo' {
            $co = $entry.Control
            $opts = Get-Options $row
            $sig = ($opts | ForEach-Object { $_[0] }) -join '|'
            if ($co.Uid -ne $sig) {
                $co.Items.Clear()
                foreach ($o in $opts) {
                    $it = New-Object Windows.Controls.ComboBoxItem
                    $it.Content = $o[1]; $it.Tag = $o[0]
                    [void]$co.Items.Add($it)
                }
                $co.Uid = $sig
            }
            $co.SelectedItem = $null
            foreach ($it in $co.Items) { if ([string]$it.Tag -eq [string]$value) { $co.SelectedItem = $it } }
        }
        'text' { if (-not $entry.Control.IsKeyboardFocused) { $entry.Control.Text = [string]$value } }
    }
}

# Les liens entre reglages, apres chaque changement.
function Fix-Settings([string]$changed) {
    if (-not $isNvidia) {
        if ($S.upscaler -eq 'dlss') { $S.upscaler = 'fsr4' }
        if ($S.framegen -eq 'dlss') { $S.framegen = 'fsr' }
    }
    if ($changed -eq 'framegen' -and $S.framegen -ne 'off') {
        if ($S.upscaler -eq 'jeu') { $S.upscaler = if ($S.framegen -eq 'dlss') { 'dlss' } else { 'fsr4' } }
        if ($S.framegen -eq 'dlss') { $S.upscaler = 'dlss' }
        if ($S.cap -eq '0') { $S.cap = '33.333' }
    }
    if ($changed -eq 'upscaler' -and $S.upscaler -eq 'jeu') { $S.framegen = 'off' }
    if ($changed -eq 'upscaler' -and $S.upscaler -ne 'dlss' -and $S.framegen -eq 'dlss') { $S.framegen = 'fsr' }
    if ($S.console -eq 'series-s' -and ($resS | ForEach-Object { $_[0] }) -notcontains $S.output) { $S.output = '' }
}

function Set-Setting([string]$k, $v) {
    if ([string]$S[$k] -eq [string]$v -and $S[$k] -isnot [bool]) { return }
    $S[$k] = $v
    Fix-Settings $k
    Save-Settings
    Update-All
}

# ---------------------------------------------------------------- preregles
function Get-Preset {
    foreach ($id in $Presets.Keys) {
        $ok = $true
        foreach ($k in $Presets[$id].V.Keys) { if ([string]$S[$k] -ne [string]$Presets[$id].V[$k]) { $ok = $false; break } }
        if ($ok) { return $id }
    }
    return ''
}
function Set-Preset([string]$id) {
    $v = $Presets[$id].V
    foreach ($k in $v.Keys) { $S[$k] = $v[$k] }
    Fix-Settings ''
    Save-Settings; Update-All
}
function Build-Presets {
    $panel = N 'PresetPanel'
    foreach ($id in $Presets.Keys) {
        $p = $Presets[$id]
        $rb = New-Object Windows.Controls.RadioButton
        $rb.Style = $window.FindResource('CardBtn'); $rb.GroupName = 'presets'; $rb.Width = 266; $rb.Tag = $id
        $sp = New-Object Windows.Controls.StackPanel
        $top = New-Object Windows.Controls.DockPanel
        $ic = New-Text ([string][char]$p.G) 20 '#FF9A70'
        $ic.FontFamily = $window.FindResource('Icons')
        [void]$top.Children.Add($ic)
        if ($p.Badge) {
            $b = New-Object Windows.Controls.Border
            $b.CornerRadius = 6; $b.Background = Brush '#1A3A36'; $b.Padding = '7,2'; $b.HorizontalAlignment = 'Right'; $b.VerticalAlignment = 'Center'
            $b.Child = New-Text $p.Badge 10 '#2ED3B7' 'Bold'
            [Windows.Controls.DockPanel]::SetDock($b, 'Right')
            $top.Children.Insert(0, $b)
        }
        [void]$sp.Children.Add($top)
        $t = New-Text $p.T 16 '#FFFFFF' 'SemiBold'; $t.Margin = '0,10,0,4'
        [void]$sp.Children.Add($t)
        [void]$sp.Children.Add((New-Text $p.D 12.5 '#8C98AF'))
        $rb.Content = $sp
        $rb.add_Checked({ if (-not $UI.Busy) { Set-Preset ([string]$this.Tag) } })
        [void]$panel.Children.Add($rb)
    }
}

# ---------------------------------------------------------------- pseudos
function Get-TitleDir {
    if (-not ($S.runDir -and (Test-Path -LiteralPath $S.runDir))) { return $null }
    $data = Join-Path $S.runDir 'victory_data'
    if (-not (Test-Path -LiteralPath $data)) { return $null }
    $dirs = @(Get-ChildItem -LiteralPath $data -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^[0-9A-Fa-f]{8}$' -and $_.Name -ne '00000000' })
    $best = $dirs | Where-Object { (Test-Path (Join-Path $_.FullName 'saves')) -or (Test-Path (Join-Path $_.FullName 'save-profiles')) } | Select-Object -First 1
    if (-not $best) { $best = $dirs | Select-Object -First 1 }
    if ($best) { return $best.FullName }
    return $null
}
# Les sauvegardes d'un pseudo : <titre>\saves pour Player (le profil par defaut), <titre>\save-profiles\<pseudo> sinon.
# Une partie sauvegardee est un conteneur SARC* (le jeu en ecrit un a chaque sauvegarde automatique) ; Player~ et
# SettingsProfileSettings~ ne gardent que le profil et les options.
function Get-SavesDir([string]$name) {
    $t = Get-TitleDir
    if (-not $t) { return $null }
    if ($name) { return Join-Path $t "save-profiles\$name" }
    return Join-Path $t 'saves'
}
function Get-LastWrite([string]$dir, [string]$filter = '*') {
    if (-not $dir -or -not (Test-Path -LiteralPath $dir)) { return $null }
    $f = Get-ChildItem -LiteralPath $dir -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.FullName -like $filter } |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($f) { return $f.LastWriteTime }
    return $null
}
function Get-StoryTime([string]$dir) { Get-LastWrite $dir '*\SARC*' }
function Get-SaveInfo([string]$dir) {
    $story = Get-StoryTime $dir
    if ($story) { return ('Partie sauvegardée le {0:dd/MM} à {0:HH:mm}' -f $story) }
    if (Get-LastWrite $dir) { return 'Profil créé, pas encore de partie sauvegardée' }
    return 'Pas encore de sauvegarde : nouvelle partie'
}
function Get-BackupRoot([string]$name) {
    $t = Get-TitleDir
    if (-not $t) { return $null }
    return Join-Path $t ('saves-backup\' + $(if ($name) { $name } else { 'Default' }))
}
function Get-Backups([string]$name) {
    $r = Get-BackupRoot $name
    if (-not $r -or -not (Test-Path -LiteralPath $r)) { return @() }
    return @(Get-ChildItem -LiteralPath $r -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^\d{13}$' } | Sort-Object Name -Descending | ForEach-Object {
        @{ Dir = $_.FullName; When = [DateTimeOffset]::FromUnixTimeMilliseconds([int64]$_.Name).LocalDateTime; Story = (Get-StoryTime $_.FullName) }
    })
}
function Copy-Saves([string]$from, [string]$to) {
    New-Item -ItemType Directory -Force -Path $to | Out-Null
    Get-ChildItem -LiteralPath $from -Force | Copy-Item -Destination $to -Recurse -Force
}
function Test-GameRunning { [bool](Get-Process victory -ErrorAction SilentlyContinue) }
# Un nouveau pseudo : son dossier de sauvegardes, vide ou copie de celles du pseudo choisi jusqu'ici.
function New-Profile([string]$name, [bool]$copy) {
    $from = Get-SavesDir ([string]$S.profile)
    $to = Get-SavesDir $name
    if ($to) {
        New-Item -ItemType Directory -Force -Path $to | Out-Null
        if ($copy -and $from -and (Get-LastWrite $from) -and -not (Get-LastWrite $to)) { Copy-Saves $from $to }
    }
    if ($S.profiles -notcontains $name) { $S.profiles = @($S.profiles) + $name }
    $S.profile = $name
    Save-Settings
}
# Le pseudo choisi dans le jeu (Y sur l'ecran de depart) : le moteur l'ecrit dans %LOCALAPPDATA%\revictory\launcher.txt.
function Sync-ProfileFromGame([datetime]$since) {
    $f = Join-Path $env:LOCALAPPDATA 'revictory\launcher.txt'
    if (-not (Test-Path -LiteralPath $f) -or (Get-Item -LiteralPath $f).LastWriteTime -lt $since) { return }
    $line = Get-Content -LiteralPath $f -ErrorAction SilentlyContinue | Where-Object { $_ -match '^\s*save_profile\s*=' } | Select-Object -Last 1
    if ($null -eq $line) { return }
    $v = ($line -split '=', 2)[1].Trim()
    if ($v -ieq 'Default') { $v = '' }
    if ($v -ne [string]$S.profile) {
        $S.profile = $v
        if ($v -and $S.profiles -notcontains $v) { $S.profiles = @($S.profiles) + $v }
        Save-Settings
    }
}
function Test-ProfileName([string]$raw) {
    $n = $raw.Trim()
    if (-not $n) { return 'Écris un pseudo.' }
    if ($n.Length -gt 24) { return '24 caractères au plus.' }
    if ($n -notmatch '^[A-Za-z0-9 _-]+$') { return 'Seulement des lettres sans accent, des chiffres, des espaces, - et _.' }
    if ($n -in @('Default', 'Player')) { return "« $n » est réservé au profil par défaut." }
    if ($n -in @('CON', 'PRN', 'AUX', 'NUL') -or $n -match '^(COM|LPT)[1-9]$') { return "« $n » est un nom réservé de Windows." }
    return ''
}
function Build-Profiles {
    $panel = N 'ProfilePanel'
    $panel.Children.Clear()
    $title = Get-TitleDir
    $names = New-Object System.Collections.ArrayList
    [void]$names.Add('')
    if ($title) {
        Get-ChildItem -LiteralPath (Join-Path $title 'save-profiles') -Directory -ErrorAction SilentlyContinue | ForEach-Object { if ($names -notcontains $_.Name) { [void]$names.Add($_.Name) } }
    }
    foreach ($p in $S.profiles) { if ($names -notcontains $p) { [void]$names.Add($p) } }
    if ($S.profile -and $names -notcontains $S.profile) { [void]$names.Add($S.profile) }
    foreach ($n in $names) {
        $shown = if ($n) { $n } else { 'Player' }
        $dir = Get-SavesDir $n
        $rb = New-Object Windows.Controls.RadioButton
        $rb.Style = $window.FindResource('CardBtn'); $rb.GroupName = 'profiles'; $rb.Width = 300; $rb.Tag = $n
        $dock = New-Object Windows.Controls.DockPanel
        $av = New-Object Windows.Controls.Border
        $av.Width = 44; $av.Height = 44; $av.CornerRadius = 22; $av.Background = $window.FindResource('Accent'); $av.Margin = '0,0,14,0'
        $ini = New-Text $shown.Substring(0, 1).ToUpper() 18 '#FFFFFF' 'Bold'
        $ini.HorizontalAlignment = 'Center'; $ini.VerticalAlignment = 'Center'
        $av.Child = $ini
        [void]$dock.Children.Add($av)
        $sp = New-Object Windows.Controls.StackPanel
        $sp.VerticalAlignment = 'Center'
        [void]$sp.Children.Add((New-Text $shown 16 '#FFFFFF' 'SemiBold'))
        [void]$sp.Children.Add((New-Text $(if ($n) { "Dans le jeu : $n" } else { 'Profil par défaut · dans le jeu : Player' }) 12 '#FF9A70'))
        [void]$sp.Children.Add((New-Text (Get-SaveInfo $dir) 12 '#B8C2D6'))
        $nb = @(Get-Backups $n).Count
        if ($nb -gt 0) { [void]$sp.Children.Add((New-Text ('{0} copie{1} de secours' -f $nb, $(if ($nb -gt 1) { 's' } else { '' })) 12 '#6F7B92')) }
        [void]$dock.Children.Add($sp)
        $rb.Content = $dock
        $rb.IsChecked = ($n -eq [string]$S.profile)
        $rb.add_Checked({ if (-not $UI.Busy) { Set-Setting 'profile' ([string]$this.Tag); Build-Profiles } })
        [void]$panel.Children.Add($rb)
    }
    $cur = if ($S.profile) { $S.profile } else { 'Player' }
    $has = [bool](Get-LastWrite (Get-SavesDir ([string]$S.profile)))
    (N 'NewProfileCopy').Visibility = if ($has) { 'Visible' } else { 'Collapsed' }
    (N 'NewProfileCopyText').Text = if ($has) { "Reprendre la progression de « $cur » (ses sauvegardes sont copiées). Sinon, le nouveau pseudo commence une nouvelle partie (avec les écrans de départ du jeu : mentions légales, réglages)." } else { 'Le nouveau pseudo commence une nouvelle partie (avec les écrans de départ du jeu : mentions légales, réglages).' }
    $nb = @(Get-Backups ([string]$S.profile)).Count
    (N 'RestoreBtn').IsEnabled = ($nb -gt 0)
    (N 'RestoreBtn').Content = if ($nb -gt 0) { "Revenir à une sauvegarde précédente de « $cur »…" } else { "Pas encore de copie de secours pour « $cur »" }
}

function Show-NameDialog {
    $has = [bool](Get-LastWrite (Get-SavesDir ''))
    (N 'NameBox').Text = ''; (N 'NameMsg').Text = ''
    (N 'NameCopyRow').Visibility = if ($has) { 'Visible' } else { 'Collapsed' }
    (N 'NameCopy').IsChecked = $true
    (N 'NameCopyText').Text = 'Reprendre la progression de « Player » (ses sauvegardes sont copiées). Sinon, une nouvelle partie commence, avec les écrans de départ du jeu à passer à la manette ou au clavier.'
    (N 'NameDlg').Visibility = 'Visible'
    $window.Dispatcher.BeginInvoke([Action] { [void](N 'NameBox').Focus() }, [Windows.Threading.DispatcherPriority]::Input) | Out-Null
}

function Show-BackupDialog {
    $name = [string]$S.profile
    $cur = if ($name) { $name } else { 'Player' }
    (N 'BackupTitle').Text = "Revenir en arrière : « $cur »"
    $list = N 'BackupList'
    $list.Children.Clear()
    $first = $true
    foreach ($b in (Get-Backups $name)) {
        $rb = New-Object Windows.Controls.RadioButton
        $rb.Style = $window.FindResource('CardBtn'); $rb.GroupName = 'backups'; $rb.Tag = $b.Dir; $rb.Margin = '0,0,0,8'
        $sp = New-Object Windows.Controls.StackPanel
        [void]$sp.Children.Add((New-Text ('Copie du {0:dd/MM/yyyy} à {0:HH:mm}' -f $b.When) 14.5 '#FFFFFF' 'SemiBold'))
        [void]$sp.Children.Add((New-Text $(if ($b.Story) { 'Partie sauvegardée le {0:dd/MM} à {0:HH:mm}' -f $b.Story } else { 'Sans partie sauvegardée (profil seulement)' }) 12 '#8C98AF'))
        $rb.Content = $sp
        $rb.IsChecked = $first; $first = $false
        [void]$list.Children.Add($rb)
    }
    (N 'BackupDlg').Visibility = 'Visible'
}

# Revenir a une copie : les sauvegardes actuelles sont d'abord copiees elles aussi (un retour en arriere se defait).
function Restore-Backup([string]$backupDir) {
    if (Test-GameRunning) { Show-Dialog 'Le jeu est ouvert' 'Ferme d''abord le jeu : il ne faut pas changer ses sauvegardes pendant qu''il tourne.' 'OK' $null $null; return }
    $name = [string]$S.profile
    $saves = Get-SavesDir $name
    if (-not $saves -or -not (Test-Path -LiteralPath $backupDir)) { return }
    if (Get-LastWrite $saves) {
        $stamp = '{0:D13}' -f [DateTimeOffset]::Now.ToUnixTimeMilliseconds()
        Copy-Saves $saves (Join-Path (Get-BackupRoot $name) $stamp)
        Get-ChildItem -LiteralPath $saves -Force | Remove-Item -Recurse -Force
    }
    Copy-Saves $backupDir $saves
    Build-Profiles; Update-All
    Show-Dialog 'Sauvegardes remises' 'La prochaine partie reprend à cette sauvegarde. Celles d''avant sont gardées dans les copies de secours.' 'OK' $null $null
}

# ---------------------------------------------------------------- chemins
$PathDefs = @(
    @{ K = 'gameExe'; L = 'Le jeu'; D = 'Le dossier de ta copie du jeu, celui de MicrosoftGame.config ; il n''est jamais modifié.'; F = 'Exécutable (*.exe)|*.exe' }
    @{ K = 'victory'; L = 'Le moteur (victory.exe)'; D = 'Compilé depuis ce dossier (target\release) ou fourni dans bin\.'; F = 'victory.exe|victory.exe|Exécutable (*.exe)|*.exe' }
    @{ K = 'runDir'; L = 'Dossier de partie'; D = 'Sauvegardes, effets traduits et cache du moteur. Le dossier du jeu n''est jamais modifié.'; Folder = $true }
)
function Build-PathRows {
    $panel = N 'PathRows'
    $panel.Children.Clear()
    foreach ($d in $PathDefs) {
        $card = New-Object Windows.Controls.Border
        $card.Style = $window.FindResource('PanelCard')
        $grid = New-Object Windows.Controls.Grid
        $c1 = New-Object Windows.Controls.ColumnDefinition; $c1.Width = '*'
        $c2 = New-Object Windows.Controls.ColumnDefinition; $c2.Width = 'Auto'
        $grid.ColumnDefinitions.Add($c1); $grid.ColumnDefinitions.Add($c2)
        $sp = New-Object Windows.Controls.StackPanel
        $head = New-Object Windows.Controls.StackPanel; $head.Orientation = 'Horizontal'
        $value = [string]$S[$d.K]
        $ok = if ($d.Folder) { [bool]$value } else { $value -and (Test-Path -LiteralPath $value -PathType Leaf) }
        $dot = New-Object Windows.Shapes.Ellipse
        $dot.Width = 9; $dot.Height = 9; $dot.Fill = Brush $(if ($ok) { '#2ED3B7' } else { '#FF5470' }); $dot.Margin = '0,0,10,0'; $dot.VerticalAlignment = 'Center'
        [void]$head.Children.Add($dot)
        [void]$head.Children.Add((New-Text $d.L 15 '#E8ECF4' 'SemiBold'))
        [void]$sp.Children.Add($head)
        $pt = New-Text $(if ($value) { $value } else { 'Pas encore choisi' }) 12.5 $(if ($ok) { '#B8C2D6' } else { '#FF8A8A' })
        $pt.FontFamily = 'Cascadia Mono, Consolas'; $pt.Margin = '19,6,20,2'
        [void]$sp.Children.Add($pt)
        $ds = New-Text $d.D 12 '#6F7B92'; $ds.Margin = '19,0,20,0'
        [void]$sp.Children.Add($ds)
        [void]$grid.Children.Add($sp)
        $btn = New-Object Windows.Controls.Button
        $btn.Style = $window.FindResource('Ghost'); $btn.Content = 'Choisir…'; $btn.Margin = '0'; $btn.VerticalAlignment = 'Center'; $btn.Tag = $d
        $btn.add_Click({ Pick-Path $this.Tag })
        [Windows.Controls.Grid]::SetColumn($btn, 1)
        [void]$grid.Children.Add($btn)
        $card.Child = $grid
        [void]$panel.Children.Add($card)
    }
}
function Pick-GameFolder {
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = 'Le dossier de ta copie du jeu : celui qui contient MicrosoftGame.config et game_scarlett_master.exe.'
    $dlg.ShowNewFolderButton = $false
    if ($S.gameExe) { try { $dlg.SelectedPath = Split-Path -Parent $S.gameExe } catch {} }
    if ($dlg.ShowDialog() -ne 'OK') { return }
    $exe = Find-GameExe $dlg.SelectedPath
    if (-not $exe) {
        Show-Dialog 'Le jeu n''est pas dans ce dossier' "Choisis le dossier où se trouvent MicrosoftGame.config et game_scarlett_master.exe (le dossier du jeu lui-même, ou son sous-dossier Content).`nDossier choisi : $($dlg.SelectedPath)" 'OK' $null $null
        return
    }
    $S.gameExe = $exe
    Save-Settings; Build-PathRows; Build-Profiles; Update-All
}
function Pick-Path($d) {
    if ($d.K -eq 'gameExe') { Pick-GameFolder; return }
    if ($d.Folder) {
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = $d.L; $dlg.SelectedPath = [string]$S[$d.K]
        if ($dlg.ShowDialog() -ne 'OK') { return }
        $S[$d.K] = $dlg.SelectedPath
    } else {
        $dlg = New-Object Microsoft.Win32.OpenFileDialog
        $dlg.Filter = $d.F; $dlg.Title = $d.L
        if ($S[$d.K]) { try { $dlg.InitialDirectory = Split-Path -Parent $S[$d.K] } catch {} }
        if (-not $dlg.ShowDialog($window)) { return }
        $S[$d.K] = $dlg.FileName
        if ($d.K -eq 'gameExe' -and -not (Test-Path -LiteralPath (Join-Path (Split-Path -Parent $dlg.FileName) 'MicrosoftGame.config'))) {
            Show-Dialog 'Fichier inhabituel' 'Il n''y a pas de MicrosoftGame.config à côté de cet exécutable : ce n''est sans doute pas celui du jeu. Il est gardé quand même ; change-le s''il ne démarre pas.' 'OK' $null $null
        }
        if ($d.K -eq 'victory') { Start-FirewallCheck }
    }
    Save-Settings; Build-PathRows; Build-Profiles; Update-All
}

# ---------------------------------------------------------------- pare-feu
function Start-FirewallCheck {
    $UI.Fw = 'checking'
    if (-not (Test-File $S.victory)) { $UI.Fw = 'noexe'; Update-Firewall; return }
    $ps = [powershell]::Create()
    [void]$ps.AddScript({ param($script, $exe) & $script $exe }).AddArgument((Join-Path $here 'check_blocked.ps1')).AddArgument($S.victory)
    $UI.FwJob = @{ PS = $ps; Handle = $ps.BeginInvoke() }
    Update-Firewall
}
function Poll-Firewall {
    if (-not $UI.FwJob -or -not $UI.FwJob.Handle.IsCompleted) { return }
    $out = try { ($UI.FwJob.PS.EndInvoke($UI.FwJob.Handle) | Out-String) } catch { '' }
    $UI.FwJob.PS.Dispose(); $UI.FwJob = $null
    $UI.Fw = if ($out.TrimStart().StartsWith('BLOQUE')) { 'ok' } else { 'open' }
    Update-Firewall; Update-Home
}
function Update-Firewall {
    $map = @{
        ok = @('#2ED3B7', 'Pare-feu : bloqué', 'victory.exe est bloqué dans les deux sens : le jeu reste hors ligne. Le lancement est autorisé.')
        open = @('#FF5470', 'Pare-feu : à bloquer', 'victory.exe n''est pas bloqué : Halyard refuse de lancer le jeu tant qu''il ne l''est pas. « Bloquer » ajoute les deux règles (Windows demande les droits administrateur).')
        checking = @('#FFB020', 'Pare-feu : vérification…', 'Vérification des règles du pare-feu…')
        noexe = @('#FFB020', 'Pare-feu : moteur absent', 'Choisis d''abord victory.exe ci-dessus.')
        unknown = @('#FFB020', 'Pare-feu : ?', '')
    }
    $m = $map[$UI.Fw]
    (N 'FwDot').Fill = Brush $m[0]; (N 'FwText').Text = $m[1]; (N 'FwLong').Text = $m[2]
    (N 'FwBlock').IsEnabled = ($UI.Fw -eq 'open')
}
function Block-Firewall {
    try {
        Start-Process powershell -Verb RunAs -Wait -WindowStyle Hidden -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File',
            "`"$(Join-Path $here 'firewall_block.ps1')`"", "`"$($S.victory)`"")
    } catch { Show-Dialog 'Blocage annulé' 'Windows n''a pas donné les droits administrateur : rien n''a changé.' 'OK' $null $null; return }
    Start-FirewallCheck
}

# ---------------------------------------------------------------- dialogue
function Show-Dialog([string]$title, [string]$text, [string]$yes, [string]$no, [scriptblock]$onYes) {
    (N 'DlgTitle').Text = $title; (N 'DlgText').Text = $text
    (N 'DlgYes').Content = $yes
    (N 'DlgNo').Visibility = if ($no) { 'Visible' } else { 'Collapsed' }
    if ($no) { (N 'DlgNo').Content = $no }
    $UI.DlgYes = $onYes
    (N 'Dialog').Visibility = 'Visible'
}

# ---------------------------------------------------------------- lancement
function Quote([string]$v) { "'" + ($v -replace "'", "''") + "'" }
function Get-PlayCommand([string]$mode) {
    $a = New-Object System.Collections.ArrayList
    $more = [ordered]@{}
    [void]$a.AddRange(@('-Exe', (Quote $S.gameExe), '-Victory', (Quote $S.victory), '-Build', 'release', '-Console', $S.console))
    if (-not $S.fast) { [void]$a.Add('-NoFast') }
    if (-not $S.stream) { [void]$a.Add('-NoStream') }
    if (-not $S.soft) { [void]$a.Add('-NoSoftPages') }
    if (-not $S.gpuOpt) { [void]$a.Add('-NoGpuOpt') }
    if ($mode -eq 'warm') { [void]$a.Add('-Warm') } elseif ($mode -eq 'warmall') { [void]$a.Add('-WarmAll') }
    if ($S.graphics -eq 'console') { [void]$a.Add('-NoPcQuality') }
    if ($S.graphics -eq 'perf') { $more.VICTORY_TITLE_QUALITY = ''; $more.VICTORY_PERFORMANCE_MODE = '1' }
    if ($S.rayTracing) { [void]$a.Add('-RayTracing') }
    switch ($S.upscaler) {
        'fsr4' { [void]$a.AddRange(@('-Fsr4K', $S.upscaleProfile, '-FsrVersion', '4')) }
        'fsr3' { [void]$a.AddRange(@('-Fsr4K', $S.upscaleProfile, '-FsrVersion', '3')) }
        'dlss' { [void]$a.AddRange(@('-Dlss', $S.upscaleProfile)) }
        default { $more.VICTORY_FSR_4K = '0' }
    }
    switch ($S.framegen) {
        'fsr' { if ($S.upscaler -ne 'jeu') { [void]$a.Add('-FrameGen') } }
        'dlss' { [void]$a.AddRange(@('-DlssFrameGen', '-DlssFgMult', $S.dlssMult)) }
        default { $more.VICTORY_FSR_FRAMEGEN = '0' }
    }
    if ($S.borderless) { [void]$a.Add('-Borderless') }
    if (-not $S.hdr) { [void]$a.Add('-NoHdr') } else {
        if ($S.hdrPeak) { [void]$a.AddRange(@('-HdrPeak', $S.hdrPeak)) }
        if ($S.paperWhite) { [void]$a.AddRange(@('-HdrPaperWhite', $S.paperWhite)) }
    }
    if ($S.skipIntro) { [void]$a.Add('-SkipIntro') }
    if ($S.pad -eq 'dualsense') { [void]$a.Add('-DualSense') } elseif ($S.pad -eq 'dualshock') { [void]$a.Add('-DualShock') }
    if (-not $S.autoWarm) { [void]$a.Add('-NoAutoWarm') }
    $more.VICTORY_FRAME_INTERVAL_MS = $S.cap
    if ([int]$S.autoA -gt 0 -and $mode -eq 'play') { $more.VICTORY_AUTO_A = $S.autoA }
    $more.VICTORY_SAVE_PROFILE = [string]$S.profile
    if ($S.prompts -ne 'xbox') { $more.VICTORY_PROMPTS = $S.prompts }
    if ($S.kbm) {
        $more.VICTORY_KBM_GTA = '1'; $more.VICTORY_MOUSE_CAMERA = 'direct'; $more.VICTORY_MOUSE_RAW = '1'
        $more.VICTORY_KEYBOARD_DRIVING = '1'; $more.VICTORY_VEHICLE_AUTO_CENTER = 'auto'
    }
    if ($S.youtube) { $more.VICTORY_PHONE_YOUTUBE = '1' }
    if ($S.output) {
        $more.VICTORY_OUTPUT = $S.output
        if ($S.output -match '^(\d+)x(\d+)$' -and [math]::Abs([double]$Matches[1] / [double]$Matches[2] - 16 / 9) -gt 0.02) { $more.VICTORY_ULTRAWIDE = '1' }
    }
    if ($S.inplace) { $more.VICTORY_INPLACE = $S.inplace }
    if ($S.threads -ne 'auto' -and $S.fast) {
        $n = [Math]::Max(2, [Environment]::ProcessorCount)
        $tw = switch ($S.threads) {
            'low' { @([Math]::Min(8, [Math]::Max(2, [int][Math]::Floor($n * 3 / 8))), [Math]::Min(4, [Math]::Max(1, [int][Math]::Floor($n / 5)))) }
            'medium' { @([Math]::Min(12, [Math]::Max(3, [int][Math]::Floor($n / 2))), [Math]::Min(6, [Math]::Max(2, [int][Math]::Floor($n / 4)))) }
            'high' { @([Math]::Min(24, [Math]::Max(4, [int][Math]::Floor($n * 3 / 4))), [Math]::Min(10, [Math]::Max(2, [int][Math]::Floor($n * 3 / 8)))) }
            'max' { @([Math]::Min(32, [Math]::Max(4, $n)), [Math]::Min(12, [Math]::Max(2, [int][Math]::Floor($n / 2)))) }
        }
        $more.VICTORY_THIN_THREADS = [string]$tw[0]; $more.VICTORY_WIDE_THREADS = [string]$tw[1]
    }
    if ($S.stats) { $more.VICTORY_STATS_LOG = '1'; $more.VICTORY_MEM_BREAKDOWN = '1' }
    foreach ($part in ([string]$S.extra -split '[;\r\n]+')) {
        if ($part -match '^\s*(VICTORY_[A-Za-z0-9_]+)\s*=\s*(.*?)\s*$') { $more[$Matches[1].ToUpper()] = $Matches[2].Trim('"', "'") }
    }
    $more.VICTORY_DATA_DIR = Join-Path $S.runDir 'victory_data'
    $more.VICTORY_CACHE_DIR = Join-Path $S.runDir 'cache'
    $moreText = ($more.Keys | ForEach-Object { "$_=$(Quote ([string]$more[$_]))" }) -join ';'
    return "& $(Quote $play) $($a -join ' ') -More @{$moreText}"
}

function Get-Problems {
    $p = @()
    if (-not ($S.gameExe -and (Test-File $S.gameExe))) { $p += , @('Le jeu n''est pas encore trouvé : choisis le dossier de ta copie.', 'Choisir le dossier', 'gameExe') }
    if (-not ($S.victory -and (Test-File $S.victory))) { $p += , @('Le moteur victory.exe n''est pas trouvé.', 'Choisir victory.exe', 'victory') }
    elseif ($UI.Fw -eq 'open') { $p += , @('victory.exe n''est pas bloqué dans le pare-feu : le jeu ne doit jamais aller sur Internet.', 'Bloquer (administrateur)', 'fw') }
    return ,$p
}

# La fenetre du jeu : la plus grande fenetre visible de victory.exe (celui choisi dans les chemins).
if (-not ('Halyard.GameWin' -as [type])) {
    Add-Type @"
using System; using System.Runtime.InteropServices;
namespace Halyard {
public static class GameWin {
  delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr l);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
  struct RECT { public int L, T, R, B; }
  public static IntPtr Find(uint pid) { IntPtr found = IntPtr.Zero; long best = -1;
    EnumWindows((h, l) => { uint p; GetWindowThreadProcessId(h, out p);
      if (p == pid && IsWindowVisible(h)) { RECT r; GetWindowRect(h, out r); long a = (long)(r.R - r.L) * (r.B - r.T); if (a > best) { best = a; found = h; } }
      return true; }, IntPtr.Zero); return found; }
}
}
"@
}
function Get-GameProc { Get-Process victory -ErrorAction SilentlyContinue | Where-Object { $_.Path -ieq $S.victory } | Select-Object -First 1 }
function Show-Game {
    $p = Get-GameProc
    if (-not $p) { return }
    $h = [Halyard.GameWin]::Find([uint32]$p.Id)
    if ($h -eq [IntPtr]::Zero) { return }
    if ([Halyard.GameWin]::IsIconic($h)) { [void][Halyard.GameWin]::ShowWindow($h, 9) }
    [void][Halyard.GameWin]::SetForegroundWindow($h)
}
# Arreter comme la console : la fermeture de la fenetre (WM_SYSCOMMAND / SC_CLOSE) fait suspendre le jeu par le moteur,
# qui finit ce qu'il ecrit puis s'arrete. -Force : tout de suite (seulement si le jeu ne repond plus).
function Stop-Game([switch]$Force) {
    $p = Get-GameProc
    if (-not $p) { $p = Get-Process victory -ErrorAction SilentlyContinue | Select-Object -First 1 }
    if (-not $p) { return }
    $h = [Halyard.GameWin]::Find([uint32]$p.Id)
    if ($Force -or $h -eq [IntPtr]::Zero -or $UI.Mode -ne 'play') { $p | Stop-Process -Force -ErrorAction SilentlyContinue; return }
    [void][Halyard.GameWin]::PostMessageW($h, 0x0112, [IntPtr]0xF060, [IntPtr]::Zero)
    $UI.StopAsked = Get-Date
    Update-Home
}

# JOUER : au tout premier lancement, demander le pseudo (le nom que le jeu affiche) ; pendant la partie, revenir au jeu.
function Start-Play {
    if ($UI.Proc) { if ($UI.Mode -eq 'play') { Show-Game }; return }
    if (-not (Test-File $S.gameExe)) { Pick-GameFolder; return }
    if (-not $S.profile -and -not $S.nameAsked -and $AutoPlay -eq 0) { Show-NameDialog; return }
    Start-Run 'play'
}

function New-MenuItem([string]$header, [int]$glyph, $tag, [scriptblock]$onClick, [bool]$checked = $false) {
    $mi = New-Object Windows.Controls.MenuItem
    $mi.Style = $window.FindResource('DarkItem')
    $mi.Header = $header
    $mi.Tag = if ($glyph) { [string][char]$glyph } else { '' }
    $mi.IsChecked = $checked
    $mi.CommandParameter = $tag
    $mi.add_Click($onClick)
    return $mi
}
function Add-MenuHead($cm, [string]$text) {
    $h = New-Object Windows.Controls.MenuItem
    $h.Style = $window.FindResource('MenuHead'); $h.Header = $text
    [void]$cm.Items.Add($h)
}
function Add-MenuSep($cm) { $sep = New-Object Windows.Controls.Separator; $sep.Style = $window.FindResource('MenuSep'); [void]$cm.Items.Add($sep) }

# La fleche du bouton JOUER : le choix rapide (preregle, pseudo) ou, pendant la partie, revenir au jeu et l'arreter.
function Open-PlayMenu {
    $cm = New-Object Windows.Controls.ContextMenu
    $cm.Style = $window.FindResource('DarkMenu')
    if ($UI.Proc) {
        if ($UI.Mode -eq 'play') {
            [void]$cm.Items.Add((New-MenuItem 'Revenir au jeu' 0xE8A7 $null { Show-Game }))
            [void]$cm.Items.Add((New-MenuItem 'Arrêter la partie' 0xE71A $null { Confirm-Stop }))
            [void]$cm.Items.Add((New-MenuItem 'Forcer l''arrêt (le jeu ne répond plus)' 0xE7BA $null {
                Show-Dialog 'Forcer l''arrêt ?' 'Le jeu est fermé tout de suite, sans finir ce qu''il écrit. À garder pour quand il ne répond plus.' 'Forcer' 'Annuler' { Stop-Game -Force } }))
        } else {
            [void]$cm.Items.Add((New-MenuItem 'Arrêter la préparation' 0xE71A $null { Stop-Game -Force }))
        }
        Add-MenuSep $cm
        [void]$cm.Items.Add((New-MenuItem 'Ouvrir le journal' 0xE8A5 $null { if ($UI.Err) { Start-Process notepad $UI.Err } }))
    } else {
        Add-MenuHead $cm 'JOUER AVEC LE PRÉRÉGLAGE'
        $cur = Get-Preset
        foreach ($id in $Presets.Keys) {
            [void]$cm.Items.Add((New-MenuItem $Presets[$id].T $Presets[$id].G $id { Set-Preset ([string]$this.CommandParameter) } ($id -eq $cur)))
        }
        if (-not $cur) { [void]$cm.Items.Add((New-MenuItem 'Personnalisé (réglages à la main)' 0xE713 $null { (N 'NavImage').IsChecked = $true } $true)) }
        Add-MenuSep $cm
        Add-MenuHead $cm 'PSEUDO'
        $names = @('') + @($S.profiles | Where-Object { $_ })
        if ($S.profile -and $names -notcontains $S.profile) { $names += $S.profile }
        foreach ($n in $names) {
            [void]$cm.Items.Add((New-MenuItem $(if ($n) { $n } else { 'Player (par défaut)' }) 0xE77B $n { Set-Setting 'profile' ([string]$this.CommandParameter); Build-Profiles; Update-All } ($n -eq [string]$S.profile)))
        }
        [void]$cm.Items.Add((New-MenuItem 'Nouveau pseudo…' 0xE710 $null { (N 'NavProfils').IsChecked = $true; [void](N 'NewProfile').Focus() }))
        Add-MenuSep $cm
        [void]$cm.Items.Add((New-MenuItem 'Préparer les effets d''abord' 0xE945 $null { Start-Run 'warm' }))
        [void]$cm.Items.Add((New-MenuItem 'Tous les réglages de l''image' 0xE713 $null { (N 'NavImage').IsChecked = $true }))
    }
    $cm.PlacementTarget = N 'PlayGroup'
    $cm.Placement = 'Bottom'
    $cm.IsOpen = $true
    return $cm
}
function Confirm-Stop {
    Show-Dialog 'Arrêter la partie ?' 'Le jeu se ferme comme sur la console : ce qu''il a sauvegardé est gardé ; ce qui a été fait depuis la dernière sauvegarde automatique est perdu.' 'Arrêter' 'Continuer à jouer' { Stop-Game }
}

function Start-Run([string]$mode) {
    if ($UI.Proc) { return }
    $running = @(Get-Process victory -ErrorAction SilentlyContinue)
    if ($running.Count -gt 0) {
        Show-Dialog 'Le moteur tourne déjà' 'Un victory.exe est déjà ouvert (une partie ou une préparation). Ferme-le avant d''en lancer un autre.' 'OK' $null $null
        return
    }
    $window.Cursor = 'Wait'
    $out = & (Join-Path $here 'check_blocked.ps1') $S.victory
    $window.Cursor = $null
    if ($LASTEXITCODE -ne 0) {
        $UI.Fw = 'open'; Update-Firewall; Update-Home
        Show-Dialog 'Lancement refusé' 'victory.exe n''est pas bloqué dans le pare-feu. Halyard ne lance le jeu que hors ligne. Le bloquer maintenant ? Windows va demander les droits administrateur.' 'Bloquer' 'Annuler' { Block-Firewall }
        return
    }
    $UI.Fw = 'ok'; Update-Firewall
    New-Item -ItemType Directory -Force -Path $S.runDir | Out-Null
    $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    $UI.Err = Join-Path $logs "${mode}_${stamp}.log"
    $UI.Out = Join-Path $logs "${mode}_${stamp}_sortie.log"
    $cmd = Get-PlayCommand $mode
    Set-Content -LiteralPath (Join-Path $logs "${mode}_${stamp}_commande.txt") -Value $cmd -Encoding UTF8
    $UI.Proc = Start-Process powershell -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', $cmd) -WorkingDirectory $root `
        -RedirectStandardError $UI.Err -RedirectStandardOutput $UI.Out -PassThru -WindowStyle Hidden
    $UI.Mode = $mode; $UI.Pos = 0; $UI.Rest = ''; $UI.Phase = 'start'; $UI.Started = Get-Date; $UI.Last = $null
    $UI.StopAsked = $null; $UI.ForceAsked = $false; $UI.WorldAt = $null; $UI.Stopping = $false
    $UI.SaveDir = Get-SavesDir ([string]$S.profile); $UI.SaveBefore = Get-StoryTime $UI.SaveDir
    $UI.Fps = New-Object System.Collections.Generic.List[double]
    $UI.Minimized = $false
    Update-Home
    (N 'NavHome').IsChecked = $true
}

$ansi = [string][char]27 + '\[[0-9;]*m'
function Poll-Run {
    if (-not $UI.Proc) { return }
    foreach ($f in @($UI.Err, $UI.Out)) {
        if (-not (Test-Path -LiteralPath $f)) { continue }
        try {
            $fs = New-Object IO.FileStream($f, 'Open', 'Read', 'ReadWrite')
            $key = 'Pos_' + [IO.Path]::GetFileName($f)
            $pos = if ($UI.ContainsKey($key)) { $UI[$key] } else { 0 }
            if ($fs.Length -gt $pos) {
                [void]$fs.Seek($pos, 'Begin')
                $sr = New-Object IO.StreamReader($fs)
                $text = $sr.ReadToEnd()
                $UI[$key] = $fs.Length
                $sr.Dispose()
                foreach ($line in ($text -split "`n")) {
                    $l = $line -replace $ansi, ''
                    if ($l -match '\] ([0-9.]+) fps \|.*?draws=([0-9]+)') {
                        $fps = [double]::Parse($Matches[1], $inv); $draws = [int]$Matches[2]
                        if ($draws -ge 1000) { $UI.Phase = 'world'; $UI.Fps.Add($fps); $UI.Last = $fps }
                        elseif ($UI.Phase -ne 'world') { $UI.Phase = 'menu'; $UI.Last = $fps }
                    } elseif ($l -match '^Auto-warm: [0-9]') { $UI.Phase = 'warm' }
                }
            }
            $fs.Dispose()
        } catch {}
    }
    if ($UI.Mode -eq 'play' -and $S.minimize -and $AutoPlay -eq 0 -and $UI.Phase -eq 'world' -and -not $UI.Minimized) { $UI.Minimized = $true; $window.WindowState = 'Minimized' }
    $UI.Proc.Refresh()
    if ($AutoPlay -gt 0 -and $UI.Mode -eq 'play' -and $UI.Fps.Count -gt 0 -and -not $UI.Stopping) {
        if (-not $UI.WorldAt) { $UI.WorldAt = Get-Date }
        if (((Get-Date) - $UI.WorldAt).TotalMinutes -ge $AutoPlay) { $UI.Stopping = $true; Stop-Game }
    }
    # Fermeture demandee mais le jeu tourne encore : forcer seul en essai, proposer sinon.
    if ($UI.StopAsked -and -not $UI.ForceAsked -and ((Get-Date) - $UI.StopAsked).TotalSeconds -ge 30 -and (Get-GameProc)) {
        $UI.ForceAsked = $true
        if ($AutoPlay -gt 0) { Stop-Game -Force }
        else { Show-Dialog 'Le jeu ne se ferme pas' 'Il ne répond pas à la fermeture depuis 30 secondes. Le fermer de force ?' 'Forcer' 'Attendre' { Stop-Game -Force } }
    }
    if ($UI.Proc.HasExited) { Finish-Run } else { Update-RunCard }
}

function Test-LogHas([string]$file, [string]$text) {
    if (-not $file -or -not (Test-Path -LiteralPath $file)) { return $false }
    try {
        $fs = New-Object IO.FileStream($file, 'Open', 'Read', 'ReadWrite')
        $sr = New-Object IO.StreamReader($fs)
        $all = $sr.ReadToEnd(); $sr.Dispose()
        return $all.Contains($text)
    } catch { return $false }
}
function Get-Stats($list) {
    $v = @($list | Sort-Object)
    if ($v.Count -eq 0) { return $null }
    $under = @($v | Where-Object { $_ -lt 15 }).Count
    $over = @($v | Where-Object { $_ -ge 28 }).Count
    return @{ Median = $v[[int][Math]::Floor($v.Count / 2)]; Avg = ($v | Measure-Object -Average).Average; Min = $v[0]; Max = $v[-1]
        Under15 = 100.0 * $under / $v.Count; Over28 = 100.0 * $over / $v.Count; Count = $v.Count }
}

function Finish-Run {
    $mode = $UI.Mode
    $st = Get-Stats $UI.Fps
    $minutes = ((Get-Date) - $UI.Started).TotalMinutes
    $UI.Proc = $null
    # Ferme par la fenetre (le bouton Arreter, Alt+F4, la croix) : le moteur l'ecrit ; ce n'est pas un plantage.
    $clean = ([bool]$UI.StopAsked -and -not $UI.ForceAsked) -or (Test-LogHas $UI.Err 'window closed: suspending the title')
    $UI.StopAsked = $null
    if ($UI.Minimized) { $window.WindowState = 'Normal'; $window.Activate() | Out-Null }
    if ($mode -eq 'play') {
        $who = if ($S.profile) { $S.profile } else { 'Player' }
        Sync-ProfileFromGame $UI.Started
        $after = Get-StoryTime $UI.SaveDir
        $saved = if ($after -and (-not $UI.SaveBefore -or $after -gt $UI.SaveBefore)) { $after.ToString('HH:mm') } else { '' }
        $S.last = [ordered]@{ Date = (Get-Date).ToString('dd/MM/yyyy HH:mm'); Minutes = [math]::Round($minutes, 1); Preset = (Get-PresetLabel)
            Median = $(if ($st) { [math]::Round($st.Median, 1) }); Avg = $(if ($st) { [math]::Round($st.Avg, 1) }); Min = $(if ($st) { [math]::Round($st.Min, 1) })
            Under15 = $(if ($st) { [math]::Round($st.Under15, 1) }); FrameGen = ($S.framegen -ne 'off'); Log = $UI.Err; World = [bool]$st
            Profile = $who; Saved = $saved; HadSave = [bool]$UI.SaveBefore; Clean = $clean }
        if ($clean) { $S.last.Result = 'fermée' }
        Save-Settings
        if (-not $st -and $minutes -lt 10 -and -not $clean) {
            Show-Dialog 'Le jeu s''est arrêté' 'Il s''est fermé avant d''arriver dans le monde. Le journal dit pourquoi ; le préréglage « Sans échec » est le premier à essayer.' 'Ouvrir le journal' 'Fermer' { Start-Process notepad $S.last.Log }
        }
    } else {
        Show-Dialog 'Préparation terminée' 'Les effets sont prêts : la prochaine partie aura moins de saccades.' 'OK' $null $null
    }
    Build-Profiles
    Update-Home
    if ($AutoPlay -gt 0) { $window.Dispatcher.BeginInvoke([Action] { Save-Page (Join-Path $Capture 'apres_partie.png'); $window.Close() }, [Windows.Threading.DispatcherPriority]::ContextIdle) | Out-Null }
}

function Get-PresetLabel { $id = Get-Preset; if ($id) { $Presets[$id].T } else { 'Personnalisé' } }

# ---------------------------------------------------------------- affichage
function Get-Summary {
    $parts = @()
    $parts += if ($S.console -eq 'series-s') { 'Series S' } else { 'Series X' }
    $parts += switch ($S.upscaler) { 'fsr4' { "FSR 4 $(Get-ProfileLabel)" } 'fsr3' { "FSR 3.1 $(Get-ProfileLabel)" } 'dlss' { "DLSS $(Get-ProfileLabel)" } default { 'mise à l''échelle du jeu' } }
    $capTxt = switch ($S.cap) { '33.333' { '30' } '25.000' { '40' } '16.667' { '60' } default { '' } }
    if ($S.framegen -ne 'off') {
        $mult = if ($S.framegen -eq 'dlss') { [int]$S.dlssMult } else { 2 }
        $parts += if ($capTxt) { "génération d'images : $capTxt vraies → $([int]$capTxt * $mult) affichées" } else { "génération d'images ×$mult" }
    } else {
        $parts += if ($capTxt) { "limité à $capTxt images/s" } else { 'vraies images, sans limite' }
    }
    $parts += switch ($S.graphics) { 'perf' { 'graphismes bas' } 'console' { 'graphismes console' } default { 'qualité PC' } }
    if ($S.rayTracing) { $parts += 'ray tracing' }
    return ($parts -join '  ·  ')
}
function Get-ProfileLabel { switch ($S.upscaleProfile) { 'native' { 'Natif' } 'quality' { 'Qualité' } 'balanced' { 'Équilibré' } 'performance' { 'Performance' } default { 'Ultra perf.' } } }

function Update-RunCard {
    $card = N 'RunCard'
    if (-not $UI.Proc) { $card.Visibility = 'Collapsed'; return }
    $card.Visibility = 'Visible'
    $secs = [int]((Get-Date) - $UI.Started).TotalSeconds
    $time = '{0}:{1:D2}' -f [int][Math]::Floor($secs / 60), ($secs % 60)
    $st = Get-Stats $UI.Fps
    if ($UI.Mode -ne 'play') {
        (N 'RunTitle').Text = if ($UI.Mode -eq 'warmall') { 'Préparation de tous les effets…' } else { 'Préparation des effets…' }
        (N 'RunSub').Text = "Depuis $time. Ne joue pas pendant ce temps ; ça reprend où ça s'est arrêté si tu l'arrêtes."
        (N 'RunFps').Text = '…'; (N 'RunFpsLabel').Text = ''
        (N 'RunBar').Width = 0
        return
    }
    switch ($UI.Phase) {
        'start' { (N 'RunTitle').Text = 'Démarrage du moteur…'; (N 'RunSub').Text = "Depuis $time. La fenêtre du jeu met 30 secondes à 1 minute à apparaître." }
        'warm' { (N 'RunTitle').Text = 'Préparation des effets avant la partie…'; (N 'RunSub').Text = "Depuis $time. Une fois après chaque mise à jour, pour éviter les saccades." }
        'menu' { (N 'RunTitle').Text = 'Écrans titre et chargement'; (N 'RunSub').Text = "Depuis $time. $(if ([int]$S.autoA -gt 0) { 'A est appuyé tout seul pour passer les écrans.' } else { 'Appuie sur A (ou Entrée) pour avancer.' })" }
        'world' {
            (N 'RunTitle').Text = 'Dans le monde'
            (N 'RunSub').Text = ('Depuis {0}. Médiane {1:N1} images/s, {2:N0} % du temps sous 15. F1 : menu en jeu, F12 : plein écran.' -f $time, $st.Median, $st.Under15)
        }
    }
    (N 'RunFps').Text = if ($null -ne $UI.Last) { '{0:N0}' -f $UI.Last } else { '—' }
    (N 'RunFpsLabel').Text = if ($S.framegen -ne 'off') { 'vraies images/s' } else { 'images/s' }
    $w = if ($null -ne $UI.Last) { [Math]::Min(1.0, $UI.Last / 60.0) } else { 0 }
    (N 'RunBar').Width = [Math]::Max(0, ((N 'RunBar').Parent.ActualWidth) * $w)
}

function Add-Line($panel, [string]$k, [string]$v, [string]$color = '#E8ECF4') {
    $g = New-Object Windows.Controls.DockPanel
    $g.Margin = '0,3'
    $a = New-Text $k 13 '#8C98AF'
    [void]$g.Children.Add($a)
    $b = New-Text $v 13 $color 'SemiBold'
    $b.HorizontalAlignment = 'Right'; $b.TextAlignment = 'Right'
    [void]$g.Children.Add($b)
    [void]$panel.Children.Add($g)
}

function Update-Home {
    $profileShown = if ($S.profile) { $S.profile } else { 'Player' }
    (N 'ProfileName').Text = $profileShown
    (N 'ProfileInitial').Text = $profileShown.Substring(0, 1).ToUpper()
    (N 'HeroSub').Text = (Get-Summary).Trim()
    $presetLbl = Get-PresetLabel
    (N 'HeroKicker').Text = "PRÉRÉGLAGE : $($presetLbl.ToUpper())"
    $problems = Get-Problems
    $rows = N 'SetupRows'
    $rows.Children.Clear()
    foreach ($p in $problems) {
        $d = New-Object Windows.Controls.DockPanel
        $d.Margin = '0,6'
        $btn = New-Object Windows.Controls.Button
        $btn.Style = $window.FindResource('Ghost'); $btn.Content = $p[1]; $btn.Tag = $p[2]; $btn.Margin = '12,0,0,0'
        $btn.add_Click({
            switch ($this.Tag) {
                'fw' { Block-Firewall }
                default { $k = $this.Tag; Pick-Path ($PathDefs | Where-Object { $_.K -eq $k }) }
            }
        })
        [Windows.Controls.DockPanel]::SetDock($btn, 'Right')
        [void]$d.Children.Add($btn)
        $t = New-Text "•  $($p[0])" 14 '#FFC9A8'
        $t.VerticalAlignment = 'Center'
        [void]$d.Children.Add($t)
        [void]$rows.Children.Add($d)
    }
    (N 'SetupCard').Visibility = if ($problems.Count -gt 0 -and -not $UI.Proc) { 'Visible' } else { 'Collapsed' }
    $btn = N 'PlayBtn'
    $presetShort = if ($presetLbl -eq 'Génération d''images') { 'Génération' } else { $presetLbl }
    if ($UI.Proc -and $UI.Mode -eq 'play') {
        $btn.IsEnabled = $true
        (N 'PlayIcon').Text = [string][char]0xE8A7
        if ($UI.StopAsked) {
            (N 'PlayText').Text = 'FERMETURE…'; (N 'PlaySub').Text = 'le jeu se ferme'
            (N 'PlayHint').Text = 'Le jeu finit ce qu''il écrit puis se ferme.'
        } else {
            (N 'PlayText').Text = 'AU JEU'; (N 'PlaySub').Text = "revenir à la partie"
            (N 'PlayHint').Text = "Partie en cours · $profileShown · la flèche pour l'arrêter"
        }
        (N 'HeroTitle').Text = "Bonne partie, $profileShown !"
    } elseif ($UI.Proc) {
        $btn.IsEnabled = $false; (N 'PlayIcon').Text = [string][char]0xE945
        (N 'PlayText').Text = 'PRÉPARATION'; (N 'PlaySub').Text = 'des effets'
        (N 'PlayHint').Text = 'Ne joue pas pendant ce temps ; la flèche l''arrête.'
        (N 'HeroTitle').Text = 'Préparation…'
    } elseif ($problems | Where-Object { $_[2] -eq 'gameExe' }) {
        # Sans jeu : le bouton le fait choisir.
        $btn.IsEnabled = $true; (N 'PlayIcon').Text = [string][char]0xE8B7
        (N 'PlayText').Text = 'CHOISIR LE JEU'; (N 'PlaySub').Text = 'le dossier de ta copie'
        (N 'PlayHint').Text = 'Le dossier qui contient MicrosoftGame.config ; il n''est jamais modifié.'
        (N 'HeroTitle').Text = 'Bienvenue sur Halyard'
    } elseif ($problems.Count -gt 0) {
        $btn.IsEnabled = $false; (N 'PlayIcon').Text = [string][char]0xE768
        (N 'PlayText').Text = 'JOUER'; (N 'PlaySub').Text = "$presetShort · $profileShown"
        (N 'PlayHint').Text = 'Règle d''abord ce qui est indiqué en dessous.'
        (N 'HeroTitle').Text = 'Presque prêt'
    } else {
        $btn.IsEnabled = $true; (N 'PlayIcon').Text = [string][char]0xE768
        (N 'PlayText').Text = 'JOUER'; (N 'PlaySub').Text = "$presetShort · $profileShown"
        $story = Get-StoryTime (Get-SavesDir ([string]$S.profile))
        $cont = if ($story) { 'Reprend ta partie du {0:dd/MM} à {0:HH:mm}' -f $story } else { 'Nouvelle partie' }
        (N 'PlayHint').Text = "$cont · $(if ($UI.Fw -eq 'ok') { 'hors ligne, pare-feu vérifié' } else { 'pare-feu vérifié au lancement' })"
        (N 'HeroTitle').Text = "Prêt, $profileShown ?"
    }
    (N 'PlayGlow').Opacity = if ($btn.IsEnabled) { 0.45 } else { 0 }
    $lp = N 'LastPanel'
    $lp.Children.Clear()
    $l = $S.last
    if (-not $l) {
        [void]$lp.Children.Add((New-Text 'Aucune partie lancée depuis ce menu pour l''instant. Le résumé apparaîtra ici.' 13 '#8C98AF'))
    } else {
        Add-Line $lp 'Quand' "$($l.Date) · $($l.Minutes) min"
        Add-Line $lp 'Préréglage' "$($l.Preset)$(if ($l.FrameGen) { ' (génération)' })"
        if ($l.Profile) { Add-Line $lp 'Pseudo' $l.Profile }
        if ($null -ne $l.Saved) {
            if ($l.Saved) { Add-Line $lp 'Sauvegarde' "faite à $($l.Saved)" '#2ED3B7' }
            elseif ($l.HadSave) { Add-Line $lp 'Sauvegarde' 'pas de nouvelle sauvegarde (la précédente reste)' '#B8C2D6' }
            else { Add-Line $lp 'Sauvegarde' 'pas encore de sauvegarde' '#B8C2D6' }
        }
        if ($l.World) {
            $col = if ([double]$l.Median -ge 28) { '#2ED3B7' } elseif ([double]$l.Median -ge 22) { '#FFC24A' } else { '#FF7A7A' }
            Add-Line $lp 'Images/s dans le monde' ('médiane {0} · moyenne {1}' -f $l.Median, $l.Avg) $col
            Add-Line $lp 'Le plus bas' ('{0} images/s · {1} % du temps sous 15' -f $l.Min, $l.Under15)
        } else {
            if ($l.Clean) { Add-Line $lp 'Résultat' 'fermée avant d''arriver dans le monde' '#B8C2D6' }
            else { Add-Line $lp 'Résultat' 'arrêtée avant le monde' '#FF7A7A' }
        }
    }
    Update-RunCard
}

function Update-All {
    $UI.Busy = $true
    try {
        foreach ($e in $UI.Rows) { Update-Row $e }
        $id = Get-Preset
        foreach ($rb in (N 'PresetPanel').Children) { $rb.IsChecked = ($rb.Tag -eq $id) }
        foreach ($rb in (N 'ProfilePanel').Children) { $rb.IsChecked = ([string]$rb.Tag -eq [string]$S.profile) }
        Update-Home
    } finally { $UI.Busy = $false }
}

# ---------------------------------------------------------------- montage
Build-Rows 'Image' (N 'RowsImage')
Build-Rows 'Jeu' (N 'RowsJeu')
Build-Rows 'Moteur' (N 'RowsMoteur')
Build-Presets
Build-Profiles
Build-PathRows
$keys = @(@('F1', 'Menu de réglages en jeu (génération d''images, limite, stats)'), @('F12', 'Plein écran sans bordure'), @('Échap', 'Pause du jeu'),
    @('Y', 'Changer de pseudo sur l''écran de départ (le menu suit)'), @('Alt+F4', 'Quitter proprement ; le résumé s''affiche ici'))
$kg = N 'KeysGrid'
for ($i = 0; $i -lt $keys.Count; $i++) {
    $kg.RowDefinitions.Add((New-Object Windows.Controls.RowDefinition))
    $kb = New-Object Windows.Controls.Border
    $kb.CornerRadius = 5; $kb.Background = Brush '#1E283B'; $kb.Padding = '8,2'; $kb.Margin = '0,3,12,3'; $kb.HorizontalAlignment = 'Left'
    $kb.Child = New-Text $keys[$i][0] 12 '#E8ECF4' 'SemiBold'
    [Windows.Controls.Grid]::SetRow($kb, $i); [void]$kg.Children.Add($kb)
    $kt = New-Text $keys[$i][1] 13 '#B8C2D6'; $kt.VerticalAlignment = 'Center'
    [Windows.Controls.Grid]::SetRow($kt, $i); [Windows.Controls.Grid]::SetColumn($kt, 1); [void]$kg.Children.Add($kt)
}
(N 'GpuText').Text = "$gpuName`n$cpuName · $ramGb Go"
(N 'InfoVersion').Text = "Moteur ReVIctory · lanceur Halyard$(if ($version) { " · $version" })"
(N 'InfoPc').Text = "Carte graphique : $gpuName`nProcesseur : $cpuName`nMémoire : $ramGb Go$(if ($ramGb -lt 32) { "`nAvec moins de 32 Go, la mémoire est juste : ferme le navigateur et les autres programmes avant de jouer." })"
(N 'InfoTests').Text = "Préréglage Conseillé (Series S, vraies images sans limite, qualité PC) : 15 minutes dans le monde sans plantage ni erreur, image propre ; 26,7 images/s en moyenne et en médiane, sous 15 seulement 1 % du temps. L'ancien moteur de Halyard faisait 17 à 18.`nPréréglage Génération d'images (FSR 4 Qualité + images générées, limite 30) : 6 minutes sans erreur, image propre ; 28,9 vraies images/s en moyenne (médiane 30), donc environ 60 affichées ; sous 15 : 3 % du temps.`nPas encore mesuré : les déplacements rapides en ville."

$pages = @{ NavHome = 'PageHome'; NavImage = 'PageImage'; NavJeu = 'PageJeu'; NavProfils = 'PageProfils'; NavMoteur = 'PageMoteur'; NavOutils = 'PageOutils'; NavInfo = 'PageInfo' }
foreach ($nav in $pages.Keys) {
    (N $nav).add_Checked({
        foreach ($k in $pages.Keys) { (N $pages[$k]).Visibility = if ($k -eq $this.Name) { 'Visible' } else { 'Collapsed' } }
        if ($this.Name -eq 'NavProfils') { Build-Profiles; Update-All }
    })
}

(N 'BtnMin').add_Click({ $window.WindowState = 'Minimized' })
(N 'BtnMax').add_Click({ $window.WindowState = if ($window.WindowState -eq 'Maximized') { 'Normal' } else { 'Maximized' } })
(N 'BtnClose').add_Click({ $window.Close() })
$window.add_StateChanged({ (N 'Root').Margin = if ($window.WindowState -eq 'Maximized') { '7' } else { '0' } })
(N 'PlayBtn').add_Click({ Start-Play })
(N 'PlayMore').add_Click({ [void](Open-PlayMenu) })
(N 'RunStop').add_Click({ if ($UI.Mode -eq 'play') { Confirm-Stop } else { Stop-Game -Force } })
(N 'NameOk').add_Click({
    $name = (N 'NameBox').Text.Trim()
    $err = Test-ProfileName $name
    (N 'NameMsg').Text = $err
    if ($err) { return }
    New-Profile $name ([bool](N 'NameCopy').IsChecked -and (N 'NameCopyRow').Visibility -eq 'Visible')
    $S.nameAsked = $true; Save-Settings
    (N 'NameDlg').Visibility = 'Collapsed'
    Build-Profiles; Update-All
    Start-Run 'play'
})
(N 'NameBox').add_KeyDown({ if ($_.Key -eq 'Return') { (N 'NameOk').RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) } })
(N 'NameSkip').add_Click({ $S.nameAsked = $true; Save-Settings; (N 'NameDlg').Visibility = 'Collapsed'; Start-Run 'play' })
(N 'RestoreBtn').add_Click({ Show-BackupDialog })
(N 'BackupNo').add_Click({ (N 'BackupDlg').Visibility = 'Collapsed' })
(N 'BackupOk').add_Click({
    $sel = (N 'BackupList').Children | Where-Object { $_.IsChecked } | Select-Object -First 1
    (N 'BackupDlg').Visibility = 'Collapsed'
    if ($sel) { Restore-Backup ([string]$sel.Tag) }
})
(N 'RunLog').add_Click({ if ($UI.Err) { Start-Process notepad $UI.Err } })
(N 'ProfileChip').add_MouseLeftButtonUp({ (N 'NavProfils').IsChecked = $true })
(N 'FwChip').add_MouseLeftButtonUp({ (N 'NavOutils').IsChecked = $true })
(N 'FwCheck').add_Click({ Start-FirewallCheck })
(N 'FwBlock').add_Click({ Block-Firewall })
(N 'WarmBtn').add_Click({ Start-Run 'warm' })
(N 'WarmAllBtn').add_Click({
    Show-Dialog 'Tout préparer ?' 'La première fois, cela prend environ une heure (ça reprend où ça s''est arrêté). Ne joue pas pendant ce temps.' 'Lancer' 'Annuler' { Start-Run 'warmall' }
})
(N 'LogsBtn').add_Click({ Start-Process explorer $logs })
(N 'ShortcutBtn').add_Click({
    & (Join-Path $here 'install.ps1') -ShortcutsOnly | Out-Null
    Show-Dialog 'Raccourcis créés' 'Halyard est sur le bureau et dans le menu Démarrer.' 'OK' $null $null
})
(N 'ResetBtn').add_Click({
    Show-Dialog 'Réinitialiser les réglages ?' 'Tous les réglages reviennent au préréglage Conseillé. Les chemins, les pseudos et les sauvegardes restent.' 'Réinitialiser' 'Annuler' {
        $keep = @('gameExe', 'victory', 'runDir', 'profile', 'profiles', 'last')
        foreach ($k in $Defaults.Keys) { if ($keep -notcontains $k) { $S[$k] = $Defaults[$k] } }
        Save-Settings; Update-All
    }
})
(N 'OpenSaves').add_Click({
    $t = Get-TitleDir
    $dir = if ($t) { $t } elseif ($S.runDir -and (Test-Path -LiteralPath $S.runDir)) { $S.runDir } else { $null }
    if ($dir) { Start-Process explorer $dir } else { Show-Dialog 'Pas encore de sauvegardes' 'Le dossier apparaîtra après la première partie.' 'OK' $null $null }
})
(N 'NewProfileBtn').add_Click({
    $name = (N 'NewProfile').Text.Trim()
    $err = Test-ProfileName $name
    (N 'NewProfileMsg').Text = $err
    if ($err) { return }
    New-Profile $name ([bool](N 'NewProfileCopy').IsChecked -and (N 'NewProfileCopy').Visibility -eq 'Visible')
    (N 'NewProfile').Text = ''; (N 'NewProfileCopy').IsChecked = $false
    $S.nameAsked = $true; Save-Settings
    Build-Profiles; Update-All
})
(N 'DlgYes').add_Click({ (N 'Dialog').Visibility = 'Collapsed'; $cb = $UI.DlgYes; $UI.DlgYes = $null; if ($cb) { & $cb } })
(N 'DlgNo').add_Click({ (N 'Dialog').Visibility = 'Collapsed'; $UI.DlgYes = $null })

$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(1000)
$timer.add_Tick({ try { Poll-Firewall; Poll-Run } catch { Add-Content -LiteralPath (Join-Path $logs 'menu_erreurs.log') -Value "$(Get-Date -Format s) $_ $($_.InvocationInfo.PositionMessage)" } })
$timer.Start()

Fix-Settings ''
Update-Firewall
Update-All
Start-FirewallCheck

function Save-Page([string]$path, $el = $null) {
    $window.Dispatcher.Invoke([Action] {}, [Windows.Threading.DispatcherPriority]::ContextIdle)
    if (-not $el) { $el = N 'Root' }
    $rtb = New-Object Windows.Media.Imaging.RenderTargetBitmap([int]$el.ActualWidth, [int]$el.ActualHeight, 96, 96, [Windows.Media.PixelFormats]::Pbgra32)
    $rtb.Render($el)
    $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($rtb))
    $fs = [IO.File]::Create($path)
    $enc.Save($fs); $fs.Dispose()
}
if ($Capture) {
    New-Item -ItemType Directory -Force -Path $Capture | Out-Null
    if ($AutoPlay -eq 0) { $window.WindowStartupLocation = 'Manual'; $window.Top = 0; $window.Left = 0; $window.Height = 1500 }
    $window.add_ContentRendered({
        $deadline = (Get-Date).AddSeconds(6)
        while ($UI.FwJob -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 200; Poll-Firewall }
        Update-All
        if ($AutoPlay -gt 0) { Start-Run 'play'; Save-Page (Join-Path $Capture 'pendant_demarrage.png'); return }
        $i = 0
        foreach ($nav in @('NavHome', 'NavImage', 'NavJeu', 'NavProfils', 'NavMoteur', 'NavOutils', 'NavInfo')) {
            $i++
            (N $nav).IsChecked = $true
            Save-Page (Join-Path $Capture ('{0:D2}_{1}.png' -f $i, $nav.Substring(3).ToLower()))
        }
        (N 'NavHome').IsChecked = $true
        Show-NameDialog; Save-Page (Join-Path $Capture '08_pseudo_demande.png'); (N 'NameDlg').Visibility = 'Collapsed'
        if (@(Get-Backups ([string]$S.profile)).Count -gt 0) { Show-BackupDialog; Save-Page (Join-Path $Capture '09_retour_arriere.png'); (N 'BackupDlg').Visibility = 'Collapsed' }
        $cm = Open-PlayMenu
        $window.Dispatcher.Invoke([Action] {}, [Windows.Threading.DispatcherPriority]::ContextIdle)
        Save-Page (Join-Path $Capture '10_choix_rapide.png') $cm
        $cm.IsOpen = $false
        $window.Close()
    })
}
[void]$window.ShowDialog()
