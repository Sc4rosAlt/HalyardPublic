# Halyard : installation (double-cliquer sur Installer_Halyard.cmd, a la racine du dossier).
# Pose l'icone, un raccourci Halyard sur le bureau et dans le menu Demarrer, puis ouvre le menu, qui demande
# ce qui manque (le jeu, le moteur, le blocage du pare-feu). Rien n'est ecrit dans le dossier du jeu, rien
# n'est telecharge. -ShortcutsOnly : seulement les raccourcis (bouton du menu).
param([switch]$ShortcutsOnly)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent $here
$menu = Join-Path $here 'menu.ps1'
$ico = Join-Path $here 'halyard.ico'

# L'icone : le logo du menu dessine en 256x256, range dans un .ico (une image PNG).
if (-not (Test-Path -LiteralPath $ico)) {
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    $logo = [Windows.Markup.XamlReader]::Parse(@'
<Viewbox xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Width="256" Height="256">
  <Canvas Width="48" Height="48">
    <Rectangle Width="48" Height="48" RadiusX="11" RadiusY="11" Fill="#0D131E"/>
    <Path Data="M22,6 L22,33 L8,33 Z"><Path.Fill><LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#FF5E62" Offset="0"/><GradientStop Color="#FF9966" Offset="1"/></LinearGradientBrush></Path.Fill></Path>
    <Path Data="M26,11 L26,33 L39,33 Z" Fill="#FFD29A"/>
    <Path Data="M6,37 L42,37 L36.5,42 L11.5,42 Z" Fill="#2ED3B7"/>
  </Canvas>
</Viewbox>
'@)
    $logo.Measure([Windows.Size]::new(256, 256)); $logo.Arrange([Windows.Rect]::new(0, 0, 256, 256)); $logo.UpdateLayout()
    $rtb = New-Object Windows.Media.Imaging.RenderTargetBitmap(256, 256, 96, 96, [Windows.Media.PixelFormats]::Pbgra32)
    $rtb.Render($logo)
    $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($rtb))
    $ms = New-Object IO.MemoryStream
    $enc.Save($ms)
    $png = $ms.ToArray()
    $bw = New-Object IO.BinaryWriter([IO.File]::Create($ico))
    $bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]1)          # en-tete : une image
    $bw.Write([byte]0); $bw.Write([byte]0); $bw.Write([byte]0); $bw.Write([byte]0)  # 256x256, sans palette
    $bw.Write([uint16]1); $bw.Write([uint16]32); $bw.Write([uint32]$png.Length); $bw.Write([uint32]22)
    $bw.Write($png)
    $bw.Dispose()
}

# Les raccourcis : PowerShell sans fenetre qui ouvre menu.ps1.
$shell = New-Object -ComObject WScript.Shell
$places = @([Environment]::GetFolderPath('Desktop'), (Join-Path ([Environment]::GetFolderPath('Programs')) ''))
foreach ($dir in $places) {
    $lnk = $shell.CreateShortcut((Join-Path $dir 'Halyard.lnk'))
    $lnk.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $lnk.Arguments = "-NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$menu`""
    $lnk.WorkingDirectory = $root
    $lnk.IconLocation = "$ico,0"
    $lnk.WindowStyle = 7
    $lnk.Description = 'Halyard : lancer le jeu et le regler'
    $lnk.Save()
}
if ($ShortcutsOnly) { return }

Write-Host ''
Write-Host '  Halyard est installe :' -ForegroundColor Green
Write-Host '  - un raccourci Halyard sur le bureau et dans le menu Demarrer ;'
Write-Host '  - le menu s''ouvre maintenant : il demande ce qui manque (le jeu, le moteur, le pare-feu).'
Write-Host ''
Start-Process powershell -WindowStyle Hidden -ArgumentList @('-NoProfile', '-STA', '-WindowStyle', 'Hidden', '-ExecutionPolicy', 'Bypass', '-File', "`"$menu`"")
