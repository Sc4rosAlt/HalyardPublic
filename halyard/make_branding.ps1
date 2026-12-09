# Halyard : dessine les images du nom Halyard que le moteur embarque (a relancer seulement si le logo change).
# - crates/victory-gpu/assets/boot-logo.png : le logo de l'ecran d'accueil du jeu (« WELCOME TO » + logo), fond transparent ;
# - apps/victory/assets/icon.ico : l'icone de victory.exe et de la fenetre du jeu (16, 24, 32, 48, 64, 256 px).
# Le meme dessin que le logo du menu (halyard/menu.ps1) : une voile, son foc et une coque.
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent $here
$ns = 'xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"'

$sail = @'
    <Path Data="M22,6 L22,33 L8,33 Z"><Path.Fill><LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#FF5E62" Offset="0"/><GradientStop Color="#FF9966" Offset="1"/></LinearGradientBrush></Path.Fill></Path>
    <Path Data="M26,11 L26,33 L39,33 Z" Fill="#FFD29A"/>
    <Path Data="M6,37 L42,37 L36.5,42 L11.5,42 Z" Fill="#2ED3B7"/>
'@

function Get-Png($element, [int]$w, [int]$h) {
    $element.Measure([Windows.Size]::new($w, $h)); $element.Arrange([Windows.Rect]::new(0, 0, $w, $h)); $element.UpdateLayout()
    $rtb = New-Object Windows.Media.Imaging.RenderTargetBitmap($w, $h, 96, 96, [Windows.Media.PixelFormats]::Pbgra32)
    $rtb.Render($element)
    $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($rtb))
    $ms = New-Object IO.MemoryStream
    $enc.Save($ms)
    return , $ms.ToArray()
}

# Le logo de l'ecran d'accueil : la voile a gauche, HALYARD en grand, une ligne de couleur dessous.
$bootXaml = @"
<Grid $ns Width="1400" Height="460">
  <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
  <Viewbox Width="400" Height="400" VerticalAlignment="Center" Margin="10,0,0,0">
    <Canvas Width="48" Height="48">
$sail
    </Canvas>
  </Viewbox>
  <StackPanel Grid.Column="1" VerticalAlignment="Center" Margin="40,0,30,0">
    <Viewbox Stretch="Uniform" HorizontalAlignment="Left">
      <Grid>
        <TextBlock Text="HALYARD" FontFamily="Segoe UI" FontWeight="Black" FontSize="200" Foreground="#C0000000" Margin="7,9,0,0"/>
        <TextBlock Text="HALYARD" FontFamily="Segoe UI" FontWeight="Black" FontSize="200" Foreground="White"/>
      </Grid>
    </Viewbox>
    <Border Height="16" CornerRadius="8" Margin="8,6,8,0">
      <Border.Background>
        <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
          <GradientStop Color="#FF5E62" Offset="0"/><GradientStop Color="#FF9966" Offset="0.5"/><GradientStop Color="#2ED3B7" Offset="1"/>
        </LinearGradientBrush>
      </Border.Background>
    </Border>
  </StackPanel>
</Grid>
"@
$boot = [Windows.Markup.XamlReader]::Parse($bootXaml)
$png = Get-Png $boot 1400 460
$bootPath = Join-Path $root 'crates\victory-gpu\assets\boot-logo.png'
[IO.File]::WriteAllBytes($bootPath, $png)
"boot logo  $bootPath ($($png.Length) octets)"

# L'icone : le logo du menu (fond sombre arrondi), une image PNG par taille.
$sizes = @(256, 64, 48, 32, 24, 16)
$images = foreach ($s in $sizes) {
    $icon = [Windows.Markup.XamlReader]::Parse(@"
<Viewbox $ns Width="$s" Height="$s">
  <Canvas Width="48" Height="48">
    <Rectangle Width="48" Height="48" RadiusX="11" RadiusY="11" Fill="#0D131E"/>
$sail
  </Canvas>
</Viewbox>
"@)
    , (Get-Png $icon $s $s)
}
$icoPaths = @((Join-Path $root 'apps\victory\assets\icon.ico'), (Join-Path $here 'halyard.ico'))
foreach ($icoPath in $icoPaths) {
    $bw = New-Object IO.BinaryWriter([IO.File]::Create($icoPath))
    $bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]$sizes.Count)
    $offset = 6 + 16 * $sizes.Count
    for ($i = 0; $i -lt $sizes.Count; $i++) {
        $d = if ($sizes[$i] -ge 256) { 0 } else { $sizes[$i] }
        $bw.Write([byte]$d); $bw.Write([byte]$d); $bw.Write([byte]0); $bw.Write([byte]0)
        $bw.Write([uint16]1); $bw.Write([uint16]32); $bw.Write([uint32]$images[$i].Length); $bw.Write([uint32]$offset)
        $offset += $images[$i].Length
    }
    foreach ($img in $images) { $bw.Write($img) }
    $bw.Dispose()
    "icone      $icoPath"
}
