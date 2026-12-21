# =====================================================================
#  Click by Chris Tools - Animation de démarrage « Le yin et le yang »
#  et onglet de bienvenue « Click by Chris Tools »
#  1. Le yin et le yang : un yin-yang de lumière jaune et bleue (les
#     couleurs du logo), flou, tourne de plus en plus vite pendant que
#     les deux lumières du logo tournent autour en spirale.
#  2. L'impact : tout se concentre au centre (éclair, trait de lumière,
#     onde de choc, étincelles).
#  3. La mise au point : les deux C sortent de l'éclair, flous et
#     tournoyants, et deviennent nets comme un objectif qui fait le
#     point ; les cercles se dessinent, le « BY » apparaît et un reflet
#     de lumière traverse le logo.
#  4. Le nom de l'outil, puis la lumière s'ouvre et le logo rejoint sa
#     place sur la page de bienvenue.
#  Avec un bruitage (assets\splash\demarrage.wav) : montée, impact,
#  scintillement, souffle de passage.
#  Dessinée en direct par WPF, pas de vidéo : nette sur tous les écrans,
#  4K compris. Environ 5,5 secondes ; un clic ou une touche la passe.
#  Réglages : config\settings.json > window > splash et splashSound
#  (true ou false) ; le son se coupe aussi depuis la page de bienvenue.
#  Images : assets\splash (le logo découpé en calques).
# =====================================================================

# ---------- Petits outils ----------
function ConvertTo-CbcColor {
    param([string]$Hex)
    return [System.Windows.Media.Color]([System.Windows.Media.ColorConverter]::ConvertFromString($Hex))
}

# Dégradé rond : 'couleur@position', du centre vers le bord (centre et rayon en proportion de l'élément)
function New-CbcRadialBrush {
    param([string[]]$Stops, [double]$CenterX = 0.5, [double]$Radius = 0.5)
    $brush = New-Object System.Windows.Media.RadialGradientBrush
    if ($CenterX -ne 0.5 -or $Radius -ne 0.5) {
        $center = New-Object System.Windows.Point($CenterX, 0.5)
        $brush.Center = $center
        $brush.GradientOrigin = $center
        $brush.RadiusX = $Radius
        $brush.RadiusY = $Radius
    }
    foreach ($stop in $Stops) {
        $parts = $stop.Split('@')
        [void]$brush.GradientStops.Add((New-Object System.Windows.Media.GradientStop((ConvertTo-CbcColor $parts[0]), ([double]$parts[1]))))
    }
    $brush.Freeze()
    return $brush
}

# Bande de lumière horizontale : transparente sur les bords, brillante au milieu
function New-CbcBandBrush {
    param([string]$Peak = '#F2FFFFFF')
    $brush = New-Object System.Windows.Media.LinearGradientBrush
    $brush.StartPoint = New-Object System.Windows.Point(0, 0.5)
    $brush.EndPoint = New-Object System.Windows.Point(1, 0.5)
    [void]$brush.GradientStops.Add((New-Object System.Windows.Media.GradientStop((ConvertTo-CbcColor '#00FFFFFF'), 0)))
    [void]$brush.GradientStops.Add((New-Object System.Windows.Media.GradientStop((ConvertTo-CbcColor $Peak), 0.5)))
    [void]$brush.GradientStops.Add((New-Object System.Windows.Media.GradientStop((ConvertTo-CbcColor '#00FFFFFF'), 1)))
    $brush.Freeze()
    return $brush
}

function New-CbcEase {
    param([string]$Kind, [string]$Mode = 'EaseOut', [double]$Value = 0)
    $ease = $null
    switch ($Kind) {
        'Power' { $ease = New-Object System.Windows.Media.Animation.PowerEase; $ease.Power = $Value }
        'Expo' { $ease = New-Object System.Windows.Media.Animation.ExponentialEase; $ease.Exponent = $Value }
        'Back' { $ease = New-Object System.Windows.Media.Animation.BackEase; $ease.Amplitude = $Value }
        'Quart' { $ease = New-Object System.Windows.Media.Animation.QuarticEase }
        'Sine' { $ease = New-Object System.Windows.Media.Animation.SineEase }
        default { $ease = New-Object System.Windows.Media.Animation.CubicEase }
    }
    $ease.EasingMode = $Mode
    $ease.Freeze()
    return $ease
}

# Courbe de vitesse précise (la même que l'aperçu) : deux points de contrôle entre 0 et 1
function New-CbcCurve {
    param([double]$X1, [double]$Y1, [double]$X2, [double]$Y2)
    $curve = New-Object System.Windows.Media.Animation.KeySpline($X1, $Y1, $X2, $Y2)
    $curve.Freeze()
    return $curve
}

# Une animation par étapes : Times en secondes après Begin, une valeur par étape.
# Curves : une courbe pour toutes les étapes, ou une par étape ($null = vitesse constante).
function Add-CbcSplashKeys {
    param($Target, $Property, [double]$Begin, [double[]]$Times, [double[]]$Values, [object[]]$Curves = @())
    $anim = New-Object System.Windows.Media.Animation.DoubleAnimationUsingKeyFrames
    $anim.BeginTime = [TimeSpan]::FromSeconds($Begin)
    for ($i = 0; $i -lt $Times.Count; $i++) {
        $time = [System.Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromSeconds($Times[$i]))
        $curve = $null
        if ($i -gt 0 -and $Curves.Count -eq 1) { $curve = $Curves[0] }
        elseif ($i -gt 0 -and ($i - 1) -lt $Curves.Count) { $curve = $Curves[$i - 1] }
        $frame = $null
        if ($curve) { $frame = New-Object System.Windows.Media.Animation.SplineDoubleKeyFrame($Values[$i], $time, $curve) }
        else { $frame = New-Object System.Windows.Media.Animation.LinearDoubleKeyFrame($Values[$i], $time) }
        [void]$anim.KeyFrames.Add($frame)
    }
    [void][System.Windows.Media.Animation.Storyboard]::SetTarget($anim, $Target)
    [void][System.Windows.Media.Animation.Storyboard]::SetTargetProperty($anim, (New-Object System.Windows.PropertyPath($Property)))
    [void]$Global:Cbc.Splash.Story.Children.Add($anim)
}

# Une animation de la scène : de From à To, à partir de Begin secondes (Ease : courbe ou fonction WPF)
function Add-CbcSplashAnim {
    param($Target, $Property, [double]$Begin, [double]$Duration, [double]$From, [double]$To, $Ease = $null)
    if ($Ease -is [System.Windows.Media.Animation.KeySpline]) {
        Add-CbcSplashKeys $Target $Property $Begin @(0, $Duration) @($From, $To) @($Ease)
        return
    }
    $anim = New-Object System.Windows.Media.Animation.DoubleAnimation
    $anim.From = $From
    $anim.To = $To
    $anim.BeginTime = [TimeSpan]::FromSeconds($Begin)
    $anim.Duration = New-Object System.Windows.Duration([TimeSpan]::FromSeconds($Duration))
    if ($Ease) { $anim.EasingFunction = $Ease }
    [void][System.Windows.Media.Animation.Storyboard]::SetTarget($anim, $Target)
    [void][System.Windows.Media.Animation.Storyboard]::SetTargetProperty($anim, (New-Object System.Windows.PropertyPath($Property)))
    [void]$Global:Cbc.Splash.Story.Children.Add($anim)
}

# Échelle, rotation et déplacement d'un élément (autour de son centre si RenderTransformOrigin = 0.5,0.5)
function Set-CbcSplashTransform {
    param($Element)
    $group = New-Object System.Windows.Media.TransformGroup
    $scale = New-Object System.Windows.Media.ScaleTransform
    $rotate = New-Object System.Windows.Media.RotateTransform
    $move = New-Object System.Windows.Media.TranslateTransform
    [void]$group.Children.Add($scale)
    [void]$group.Children.Add($rotate)
    [void]$group.Children.Add($move)
    $Element.RenderTransform = $group
    return @{ Scale = $scale; Rotate = $rotate; Move = $move }
}

# Flou animable (seulement avec une carte graphique qui l'accélère)
function Set-CbcSplashBlur {
    param($Element, [double]$Radius)
    if ($Global:Cbc.Splash.Light) { $Element.Effect = $null; return $null }
    $blur = New-Object System.Windows.Media.Effects.BlurEffect
    $blur.Radius = $Radius
    $blur.KernelType = 'Gaussian'
    $blur.RenderingBias = 'Performance'
    $Element.Effect = $blur
    return $blur
}

# Une lumière (ou une de ses traînées) : elle tourne autour du centre de la scène en se rapprochant
function New-CbcSplashOrb {
    param([double]$Size, [double]$Phase, [double]$Alpha, [string[]]$Stops)
    $holder = New-Object System.Windows.Controls.Canvas
    [System.Windows.Controls.Canvas]::SetLeft($holder, 720)
    [System.Windows.Controls.Canvas]::SetTop($holder, 390)
    $holder.Opacity = $Alpha
    $holder.IsHitTestVisible = $false
    $group = New-Object System.Windows.Media.TransformGroup
    $move = New-Object System.Windows.Media.TranslateTransform
    $move.X = 380
    $turn = New-Object System.Windows.Media.RotateTransform
    $turn.Angle = $Phase
    [void]$group.Children.Add($move)
    [void]$group.Children.Add($turn)
    $holder.RenderTransform = $group
    $dot = New-Object System.Windows.Shapes.Ellipse
    $dot.Width = $Size
    $dot.Height = $Size
    $dot.Fill = New-CbcRadialBrush $Stops
    $dot.Opacity = 0
    [System.Windows.Controls.Canvas]::SetLeft($dot, (-$Size / 2))
    [System.Windows.Controls.Canvas]::SetTop($dot, (-$Size / 2))
    [void]$holder.Children.Add($dot)
    [void]$Global:Cbc.UI.SplashLights.Children.Add($holder)
    return @{ Move = $move; Turn = $turn; Dot = $dot }
}

# Une étincelle de l'impact, lancée dans une direction
function New-CbcSplashSpark {
    param([double]$Angle, [string]$Color)
    $holder = New-Object System.Windows.Controls.Canvas
    [System.Windows.Controls.Canvas]::SetLeft($holder, 720)
    [System.Windows.Controls.Canvas]::SetTop($holder, 390)
    $holder.IsHitTestVisible = $false
    $group = New-Object System.Windows.Media.TransformGroup
    $move = New-Object System.Windows.Media.TranslateTransform
    $turn = New-Object System.Windows.Media.RotateTransform
    $turn.Angle = $Angle
    [void]$group.Children.Add($move)
    [void]$group.Children.Add($turn)
    $holder.RenderTransform = $group
    $dot = New-Object System.Windows.Shapes.Ellipse
    $dot.Width = 26
    $dot.Height = 26
    $dot.Fill = New-CbcRadialBrush @('#FFFFFFFF@0', ('#FF{0}@0.3' -f $Color), ('#99{0}@0.55' -f $Color), ('#00{0}@1' -f $Color))
    $dot.Opacity = 0
    $dot.RenderTransformOrigin = New-Object System.Windows.Point(0.5, 0.5)
    $size = New-Object System.Windows.Media.ScaleTransform
    $dot.RenderTransform = $size
    [System.Windows.Controls.Canvas]::SetLeft($dot, -13)
    [System.Windows.Controls.Canvas]::SetTop($dot, -13)
    [void]$holder.Children.Add($dot)
    [void]$Global:Cbc.UI.SplashLights.Children.Add($holder)
    return @{ Move = $move; Dot = $dot; Size = $size }
}

# Un grain de poussière de lumière qui dérive lentement
function New-CbcSplashDust {
    param([double]$Left, [double]$Top, [double]$Size, [string]$Color)
    $dot = New-Object System.Windows.Shapes.Ellipse
    $dot.Width = $Size
    $dot.Height = $Size
    $dot.Fill = Get-CbcBrush ('#' + $Color)
    $dot.Opacity = 0
    $dot.IsHitTestVisible = $false
    $move = New-Object System.Windows.Media.TranslateTransform
    $dot.RenderTransform = $move
    [System.Windows.Controls.Canvas]::SetLeft($dot, $Left)
    [System.Windows.Controls.Canvas]::SetTop($dot, $Top)
    [void]$Global:Cbc.UI.SplashLights.Children.Add($dot)
    return @{ Dot = $dot; Move = $move }
}

# Le yin et le yang de lumière (jaune et bleu, les couleurs du logo), au centre de la scène
function New-CbcSplashYinYang {
    $yy = New-Object System.Windows.Controls.Canvas
    $yy.Width = 460
    $yy.Height = 460
    $yy.Opacity = 0
    $yy.IsHitTestVisible = $false
    $yy.RenderTransformOrigin = New-Object System.Windows.Point(0.5, 0.5)
    [System.Windows.Controls.Canvas]::SetLeft($yy, 490)
    [System.Windows.Controls.Canvas]::SetTop($yy, 160)
    $ring = New-Object System.Windows.Shapes.Ellipse
    $ring.Width = 452
    $ring.Height = 452
    $ring.Stroke = Get-CbcBrush '#8CFFFFFF'
    $ring.StrokeThickness = 3
    [System.Windows.Controls.Canvas]::SetLeft($ring, 4)
    [System.Windows.Controls.Canvas]::SetTop($ring, 4)
    [void]$yy.Children.Add($ring)
    # Les deux moitiés : grand demi-cercle, plus une petite tête ronde, moins la tête de l'autre
    $halves = @(
        @{ Data = 'M230,10 A220,220 0 0 1 230,450 A110,110 0 0 1 230,230 A110,110 0 0 0 230,10 Z'; X = 0.72; Stops = @('#FFFFF6CF@0', '#FFFDDF5A@0.55', '#8CE0B520@1') },
        @{ Data = 'M230,10 A220,220 0 0 0 230,450 A110,110 0 0 1 230,230 A110,110 0 0 0 230,10 Z'; X = 0.28; Stops = @('#FFDDF1FF@0', '#FF349CE5@0.55', '#8C1D5FA8@1') }
    )
    foreach ($half in $halves) {
        $path = New-Object System.Windows.Shapes.Path
        $path.Data = [System.Windows.Media.Geometry]::Parse($half.Data)
        $path.Fill = New-CbcRadialBrush -Stops $half.Stops -CenterX $half.X -Radius 0.72
        [void]$yy.Children.Add($path)
    }
    # Le point de l'autre couleur dans chaque tête
    foreach ($eye in @(@{ Top = 310; Color = '#349CE5' }, @{ Top = 90; Color = '#FDDF5A' })) {
        $dot = New-Object System.Windows.Shapes.Ellipse
        $dot.Width = 60
        $dot.Height = 60
        $dot.Fill = Get-CbcBrush $eye.Color
        [System.Windows.Controls.Canvas]::SetLeft($dot, 200)
        [System.Windows.Controls.Canvas]::SetTop($dot, $eye.Top)
        [void]$yy.Children.Add($dot)
    }
    [void]$Global:Cbc.UI.SplashLights.Children.Add($yy)
    return $yy
}

# Le reflet de lumière qui traverse le logo (visible seulement sur le dessin du logo)
function New-CbcSplashShine {
    $s = $Global:Cbc.Splash
    if (-not $s.Mask) { return $null }
    $box = New-Object System.Windows.Controls.Canvas
    $box.Width = 400
    $box.Height = 400
    $box.ClipToBounds = $true
    $box.IsHitTestVisible = $false
    $box.OpacityMask = $s.Mask
    $band = New-Object System.Windows.Shapes.Rectangle
    $band.Width = 110
    $band.Height = 600
    $band.Fill = New-CbcBandBrush '#E6FFFFFF'
    $band.Opacity = 0
    $band.RenderTransformOrigin = New-Object System.Windows.Point(0.5, 0.5)
    $group = New-Object System.Windows.Media.TransformGroup
    $tilt = New-Object System.Windows.Media.RotateTransform
    $tilt.Angle = 20
    $move = New-Object System.Windows.Media.TranslateTransform
    $move.X = -300
    [void]$group.Children.Add($tilt)
    [void]$group.Children.Add($move)
    $band.RenderTransform = $group
    [System.Windows.Controls.Canvas]::SetLeft($band, 0)
    [System.Windows.Controls.Canvas]::SetTop($band, -100)
    [void]$box.Children.Add($band)
    [void]$Global:Cbc.UI.SplashLogo.Children.Add($box)
    $s.Shine = $box
    return @{ Band = $band; Move = $move }
}

# Élément centré dans la scène (éclair, onde de choc, trait de lumière)
function Add-CbcSplashShape {
    param($Shape, [double]$Left, [double]$Top)
    $Shape.Opacity = 0
    $Shape.IsHitTestVisible = $false
    $Shape.RenderTransformOrigin = New-Object System.Windows.Point(0.5, 0.5)
    $scale = New-Object System.Windows.Media.ScaleTransform
    $Shape.RenderTransform = $scale
    [System.Windows.Controls.Canvas]::SetLeft($Shape, $Left)
    [System.Windows.Controls.Canvas]::SetTop($Shape, $Top)
    [void]$Global:Cbc.UI.SplashLights.Children.Add($Shape)
    return $scale
}

# Oui ou non dans un réglage (true, false, "non", 0…)
function Test-CbcSplashOn {
    param($Value)
    return (@('false', '0', 'non', 'no', 'off') -notcontains ([string]$Value).Trim().ToLower())
}

# Son au démarrage : choix fait sur la page de bienvenue, sinon config\settings.json (activé par défaut)
function Test-CbcSplashSound {
    $default = Get-CbcProp (Get-CbcProp $Global:Cbc.Settings 'window' $null) 'splashSound' $true
    return (Test-CbcSplashOn (Get-CbcUiPref 'splashSound' $default))
}

function Stop-CbcSplashSound {
    $s = $Global:Cbc.Splash
    if ($s -and $s.Player) { try { $s.Player.Stop() } catch { } }
}

# ---------- Préparation (avant l'affichage de la fenêtre) ----------
function Initialize-CbcSplash {
    $ui = $Global:Cbc.UI
    $Global:Cbc.Splash = @{ Ready = $false; Enabled = $false; Running = $false; Stopping = $false; Pending = $false; Light = $false; Story = $null; Player = $null; Mask = $null; Shine = $null }
    $s = $Global:Cbc.Splash
    try {
        $dir = Join-Path $Global:Cbc.Root 'assets\splash'
        $images = [ordered]@{ SplashRingBlue = 'ring-blue.png'; SplashRingYellow = 'ring-yellow.png'; SplashLeftC = 'c-left.png'; SplashRightC = 'c-right.png'; SplashBy = 'by.png' }
        $missing = @()
        foreach ($name in $images.Keys) {
            $file = Join-Path $dir $images[$name]
            if (Test-Path -LiteralPath $file) { Set-CbcImage $ui[$name] $file } else { $missing += $images[$name] }
        }
        if ($missing.Count -gt 0) {
            Write-CbcLog ("Animation de démarrage : images manquantes dans assets\splash ({0}). Réinstallez l'outil." -f ($missing -join ', ')) 'WARN'
        }
        else {
            $s.Ready = $true
            # Le logo entier, pour le reflet de lumière
            $logo = Join-Path $dir 'logo.png'
            if (Test-Path -LiteralPath $logo) {
                $bmp = New-Object System.Windows.Media.Imaging.BitmapImage
                $bmp.BeginInit()
                $bmp.UriSource = New-Object System.Uri($logo)
                $bmp.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
                $bmp.EndInit()
                $bmp.Freeze()
                $mask = New-Object System.Windows.Media.ImageBrush($bmp)
                $mask.Stretch = 'Fill'
                $mask.ViewportUnits = 'Absolute'
                $mask.Viewport = New-Object System.Windows.Rect(0, 0, 400, 400)
                $mask.Freeze()
                $s.Mask = $mask
            }
            # Le bruitage (chargé maintenant pour partir pile avec l'image)
            $wav = Join-Path $dir 'demarrage.wav'
            if (Test-Path -LiteralPath $wav) {
                try {
                    $player = New-Object System.Media.SoundPlayer($wav)
                    [void]$player.Load()
                    $s.Player = $player
                }
                catch { Write-CbcLog ('Animation de démarrage : son illisible ({0})' -f $_.Exception.Message) 'WARN' }
            }
            # Sans accélération graphique : pas de flou ni de halo, moins de traînées (l'animation reste fluide)
            try { $s.Light = (([System.Windows.Media.RenderCapability]::Tier -shr 16) -lt 2) } catch { $s.Light = $false }
            $ui.SplashOverlay.Add_MouseLeftButtonDown({ Stop-CbcSplash })
            $wanted = Get-CbcProp (Get-CbcProp $Global:Cbc.Settings 'window' $null) 'splash' $true
            $s.Enabled = (Test-CbcSplashOn $wanted)
            if (-not $s.Enabled) { Write-CbcLog 'Animation de démarrage coupée dans les réglages (settings.json > window > splash)' }
            # Effets d'animation de Windows coupés (réglage « meilleures performances ») : l'animation est jouée quand même
            try { if (-not [System.Windows.SystemParameters]::ClientAreaAnimation) { Write-CbcLog "Effets d'animation de Windows désactivés : l'animation de démarrage est jouée quand même" } } catch { }
        }
    }
    catch {
        Write-CbcLog ('Animation de démarrage : préparation impossible (ligne {0}) : {1}' -f $_.InvocationInfo.ScriptLineNumber, $_.Exception.Message) 'WARN'
        $s.Ready = $false
        $s.Enabled = $false
    }
    $ui.WelcomeReplay.Visibility = $(if ($s.Ready) { 'Visible' } else { 'Collapsed' })
    if ($s.Ready -and $s.Enabled) {
        # En cours dès maintenant : l'analyse du PC, le guide et la question des statistiques attendent la fin
        $s.Running = $true
        $ui.SplashOverlay.Visibility = 'Visible'
    }
    else { $ui.SplashOverlay.Visibility = 'Collapsed' }
}

# ---------- Lancement (fenêtre affichée) ----------
function Start-CbcSplash {
    $s = $Global:Cbc.Splash
    $ui = $Global:Cbc.UI
    # Pas d'animation, déjà passée d'un clic, ou déjà lancée
    if (-not $s -or -not $s.Ready -or -not $s.Running -or $s.Stopping -or $s.Story) { return }
    $step = 'préparation'
    try {
        Show-CbcPage 'Welcome'
        $ui.RootGrid.UpdateLayout()
        $story = New-Object System.Windows.Media.Animation.Storyboard
        $s.Story = $story
        $opacity = [System.Windows.UIElement]::OpacityProperty
        $tx = [System.Windows.Media.TranslateTransform]::XProperty
        $ty = [System.Windows.Media.TranslateTransform]::YProperty
        $sx = [System.Windows.Media.ScaleTransform]::ScaleXProperty
        $sy = [System.Windows.Media.ScaleTransform]::ScaleYProperty
        $angle = [System.Windows.Media.RotateTransform]::AngleProperty
        $radius = [System.Windows.Media.Effects.BlurEffect]::RadiusProperty
        # Les mêmes courbes de vitesse que l'aperçu
        $cFocus = New-CbcCurve 0.16 1 0.3 1      # arrivée très douce (mise au point)
        $cSoft = New-CbcCurve 0 0 0.58 1         # ralenti en fin de mouvement
        $cShock = New-CbcCurve 0.1 0.7 0.2 1     # onde de choc
        $cSpark = New-CbcCurve 0.1 0.8 0.3 1     # étincelles
        $cText = New-CbcCurve 0.2 0.7 0.2 1      # textes
        $cFly = New-CbcCurve 0.7 0 0.3 1         # vol du logo
        $cIris = New-CbcCurve 0.6 0 0.4 1        # ouverture de la lumière
        $cSpin = New-CbcCurve 0.5 0 0.9 0.6      # lumières : de plus en plus vite
        $cPull = New-CbcCurve 0.55 0 1 0.65      # lumières : vers le centre
        $cYinYang = New-CbcCurve 0.55 0 0.85 0.35  # yin-yang : de plus en plus vite
        $cShine = New-CbcCurve 0.45 0 0.55 1     # reflet

        # Poussière de lumière, tout le long
        $step = 'poussière'
        $dust = @(
            @(180, 140, 3, 'FFF6CF', 0.35, -30, -40, 0.05), @(310, 700, 4, 'CDEBFF', 0.25, -20, 30, 0.12),
            @(460, 90, 3, 'FFFFFF', 0.3, 10, -50, 0.2), @(560, 820, 3, 'FFF6CF', 0.2, 30, 20, 0.08),
            @(240, 420, 4, 'CDEBFF', 0.3, -40, 10, 0.15), @(1180, 160, 3, 'FFFFFF', 0.35, 40, -30, 0.1),
            @(1300, 520, 4, 'FFF6CF', 0.25, 30, 20, 0.22), @(1040, 760, 3, 'CDEBFF', 0.3, 20, 40, 0.06),
            @(920, 60, 3, 'FFFFFF', 0.2, -10, -40, 0.18), @(1360, 820, 4, 'FFF6CF', 0.3, 30, 30, 0.25),
            @(110, 620, 3, 'CDEBFF', 0.3, -30, 30, 0.14), @(1240, 330, 3, 'FFFFFF', 0.22, 40, -10, 0.09)
        )
        $index = 0
        foreach ($d in $dust) {
            $index++
            if ($s.Light -and ($index % 2) -eq 0) { continue }
            $grain = New-CbcSplashDust -Left $d[0] -Top $d[1] -Size $d[2] -Color $d[3]
            Add-CbcSplashKeys $grain.Dot $opacity $d[7] @(0, 0.66, 3.52, 4.4) @(0, $d[4], $d[4], 0)
            Add-CbcSplashAnim $grain.Move $tx $d[7] 4.4 0 $d[5]
            Add-CbcSplashAnim $grain.Move $ty $d[7] 4.4 0 $d[6]
        }

        # 1. Le yin et le yang de lumière : flou, il tourne de plus en plus vite puis se concentre en un point
        $step = 'yin-yang'
        $yy = New-CbcSplashYinYang
        $yyMove = Set-CbcSplashTransform $yy
        Add-CbcSplashAnim $yyMove.Rotate $angle 0.1 2.05 0 1080 $cYinYang
        $sizes = @(0.526, 0.957, 0.995, 0.115)
        Add-CbcSplashKeys $yyMove.Scale $sx 0.1 @(0, 1.23, 1.845, 2.05) $sizes
        Add-CbcSplashKeys $yyMove.Scale $sy 0.1 @(0, 1.23, 1.845, 2.05) $sizes
        $glowMax = 0.92
        if ($s.Light) { $glowMax = 0.8 }
        Add-CbcSplashKeys $yy $opacity 0.1 @(0, 0.697, 1.845, 2.05) @(0, $glowMax, ($glowMax + 0.03), 0)
        $blur = Set-CbcSplashBlur $yy 34
        if ($blur) { Add-CbcSplashKeys $blur $radius 0.1 @(0, 1.845, 2.05) @(34, 8, 4) }

        # Les deux lumières du logo (et leurs traînées) tournent autour en spirale jusqu'à l'impact
        $step = 'lumières'
        $trails = @(@{ D = 0; Size = 150; Alpha = 1 }, @{ D = 0.1; Size = 96; Alpha = 0.4 }, @{ D = 0.2; Size = 60; Alpha = 0.2 })
        if ($s.Light) { $trails = @($trails[0], $trails[2]) }
        $colors = @(
            @{ Phase = 180; Core = @('#FFFFFFFF@0', '#FFFFF1B8@0.13', '#D9FDDF5A@0.3', '#40FDDF5A@0.62', '#00FDDF5A@1'); Trail = @('#FFFFF1B8@0', '#B3FDDF5A@0.42', '#00FDDF5A@1') },
            @{ Phase = 0; Core = @('#FFFFFFFF@0', '#FFCDEBFF@0.13', '#D9349CE5@0.3', '#40349CE5@0.62', '#00349CE5@1'); Trail = @('#FFCDEBFF@0', '#B3349CE5@0.42', '#00349CE5@1') }
        )
        foreach ($c in $colors) {
            foreach ($t in $trails) {
                $stops = $c.Trail
                if ($t.D -eq 0) { $stops = $c.Core }
                $orb = New-CbcSplashOrb -Size $t.Size -Phase $c.Phase -Alpha $t.Alpha -Stops $stops
                Add-CbcSplashAnim $orb.Move $tx (0.3 + $t.D) 1.8 380 0 $cPull
                Add-CbcSplashAnim $orb.Turn $angle (0.3 + $t.D) 1.8 $c.Phase ($c.Phase + 540) $cSpin
                Add-CbcSplashKeys $orb.Dot $opacity (0.25 + $t.D) @(0, 0.2775, 1.665, 1.85) @(0, 1, 1, 0)
            }
        }

        # 2. L'impact : éclair, trait de lumière, onde de choc et étincelles
        $step = 'impact'
        $flash = New-Object System.Windows.Shapes.Ellipse
        $flash.Width = 1000
        $flash.Height = 1000
        $flash.Fill = New-CbcRadialBrush @('#FFFFFFFF@0', '#F2FFF8DC@0.085', '#8CC4B5FD@0.28', '#2E8B5CF6@0.54', '#008B5CF6@0.85')
        $flashScale = Add-CbcSplashShape $flash 220 -110
        Add-CbcSplashAnim $flashScale $sx 2.06 0.8 0.05 1 $cSoft
        Add-CbcSplashAnim $flashScale $sy 2.06 0.8 0.05 1 $cSoft
        Add-CbcSplashKeys $flash $opacity 2.06 @(0, 0.176, 0.8) @(0, 1, 0) @($cSoft)

        $streak = New-Object System.Windows.Shapes.Rectangle
        $streak.Width = 1200
        $streak.Height = 4
        $streak.RadiusX = 2
        $streak.RadiusY = 2
        $streak.Fill = New-CbcBandBrush '#F2FFFFFF'
        if (-not $s.Light) {
            $glow = New-Object System.Windows.Media.Effects.DropShadowEffect
            $glow.Color = ConvertTo-CbcColor '#C4B5FD'
            $glow.BlurRadius = 18
            $glow.ShadowDepth = 0
            $glow.Opacity = 0.9
            $streak.Effect = $glow
        }
        $streakScale = Add-CbcSplashShape $streak 120 388
        Add-CbcSplashAnim $streakScale $sx 2.08 0.9 0.05 1.5 $cSoft
        Add-CbcSplashKeys $streak $opacity 2.08 @(0, 0.27, 0.9) @(0, 1, 0) @($cSoft)

        $shock = New-Object System.Windows.Shapes.Ellipse
        $shock.Width = 756
        $shock.Height = 756
        $shock.Stroke = Get-CbcBrush '#D9FFFFFF'
        $shock.StrokeThickness = 2
        if (-not $s.Light) {
            $ringGlow = New-Object System.Windows.Media.Effects.DropShadowEffect
            $ringGlow.Color = ConvertTo-CbcColor '#A78BFA'
            $ringGlow.BlurRadius = 30
            $ringGlow.ShadowDepth = 0
            $ringGlow.Opacity = 0.8
            $shock.Effect = $ringGlow
        }
        $shockScale = Add-CbcSplashShape $shock 342 12
        Add-CbcSplashAnim $shockScale $sx 2.1 0.95 0.08 1 $cShock
        Add-CbcSplashAnim $shockScale $sy 2.1 0.95 0.08 1 $cShock
        Add-CbcSplashKeys $shock $opacity 2.1 @(0, 0.038, 0.95) @(0, 0.95, 0) @($cShock)

        $sparks = @(@(8, 300, 'FDDF5A'), @(44, 240, '349CE5'), @(80, 320, 'FFFFFF'), @(116, 220, 'FDDF5A'), @(152, 290, '349CE5'), @(188, 330, 'FFFFFF'), @(224, 250, 'FDDF5A'), @(260, 310, '349CE5'), @(296, 230, 'FFFFFF'), @(332, 280, 'FDDF5A'))
        foreach ($sp in $sparks) {
            $spark = New-CbcSplashSpark -Angle $sp[0] -Color $sp[2]
            Add-CbcSplashAnim $spark.Move $tx 2.1 0.9 12 $sp[1] $cSpark
            Add-CbcSplashAnim $spark.Size $sx 2.1 0.9 1 0.2 $cSpark
            Add-CbcSplashAnim $spark.Size $sy 2.1 0.9 1 0.2 $cSpark
            Add-CbcSplashKeys $spark.Dot $opacity 2.1 @(0, 0.054, 0.9) @(0, 1, 0) @($cSpark)
        }

        # 3. La mise au point : halo, les deux C sortent de l'éclair flous et tournoyants puis deviennent nets
        $step = 'logo'
        $halo = Set-CbcSplashTransform $ui.SplashHalo
        Add-CbcSplashAnim $ui.SplashHalo $opacity 2.3 0.9 0 1 $cSoft
        Add-CbcSplashAnim $halo.Scale $sx 2.3 0.9 0.5 1 $cSoft
        Add-CbcSplashAnim $halo.Scale $sy 2.3 0.9 0.5 1 $cSoft
        foreach ($letter in @($ui.SplashLeftC, $ui.SplashRightC)) {
            $tr = Set-CbcSplashTransform $letter
            Add-CbcSplashAnim $tr.Scale $sx 2.12 0.95 2.2 1 $cFocus
            Add-CbcSplashAnim $tr.Scale $sy 2.12 0.95 2.2 1 $cFocus
            Add-CbcSplashAnim $tr.Rotate $angle 2.12 0.95 -180 0 $cFocus
            Add-CbcSplashAnim $letter $opacity 2.12 0.24 0 1 $cFocus
            $blur = Set-CbcSplashBlur $letter 30
            if ($blur) { Add-CbcSplashKeys $blur $radius 2.12 @(0, 0.55, 0.95) @(30, 4, 0) @($cFocus) }
        }
        # Les deux cercles se dessinent en tournant, du flou au net
        foreach ($ring in @(@{ El = $ui.SplashRingBlue; From = 120 }, @{ El = $ui.SplashRingYellow; From = -120 })) {
            $tr = Set-CbcSplashTransform $ring.El
            Add-CbcSplashAnim $ring.El $opacity 2.15 0.25 0 1 $cFocus
            Add-CbcSplashAnim $tr.Scale $sx 2.15 1 1.5 1 $cFocus
            Add-CbcSplashAnim $tr.Scale $sy 2.15 1 1.5 1 $cFocus
            Add-CbcSplashAnim $tr.Rotate $angle 2.15 1 $ring.From 0 $cFocus
            $blur = Set-CbcSplashBlur $ring.El 16
            if ($blur) { Add-CbcSplashAnim $blur $radius 2.15 1 16 0 $cFocus }
        }
        # Le « BY » apparaît d'un coup, puis le reflet de lumière traverse le logo
        $by = Set-CbcSplashTransform $ui.SplashBy
        $pop = New-CbcEase 'Back' 'EaseOut' 0.7
        Add-CbcSplashAnim $by.Scale $sx 2.7 0.45 0.2 1 $pop
        Add-CbcSplashAnim $by.Scale $sy 2.7 0.45 0.2 1 $pop
        Add-CbcSplashKeys $ui.SplashBy $opacity 2.7 @(0, 0.25) @(0, 1)
        $step = 'reflet'
        $shine = New-CbcSplashShine
        if ($shine) {
            Add-CbcSplashKeys $shine.Band $opacity 2.95 @(0, 0.09, 0.6375, 0.75) @(0, 1, 1, 0)
            Add-CbcSplashAnim $shine.Move $tx 2.95 0.75 -300 560 $cShine
        }

        # 4. Le nom de l'outil, du flou au net (puis il s'efface avant le passage à l'outil)
        $step = 'titre'
        $title = Set-CbcSplashTransform $ui.SplashTitle
        Add-CbcSplashKeys $ui.SplashTitle $opacity 3.0 @(0, 0.55, 1.45, 1.75) @(0, 1, 1, 0) @($cText, $null, $null)
        Add-CbcSplashAnim $title.Scale $sx 3.0 0.55 1.06 1 $cText
        Add-CbcSplashAnim $title.Scale $sy 3.0 0.55 1.06 1 $cText
        $blur = Set-CbcSplashBlur $ui.SplashTitle 12
        if ($blur) { Add-CbcSplashAnim $blur $radius 3.0 0.55 12 0 $cText }
        $tagline = Set-CbcSplashTransform $ui.SplashTagline
        Add-CbcSplashKeys $ui.SplashTagline $opacity 3.2 @(0, 0.55, 1.25, 1.55) @(0, 1, 1, 0) @($cText, $null, $null)
        Add-CbcSplashAnim $tagline.Move $ty 3.2 0.55 18 0 $cText
        $blur = Set-CbcSplashBlur $ui.SplashTagline 6
        if ($blur) { Add-CbcSplashAnim $blur $radius 3.2 0.55 6 0 $cText }
        Add-CbcSplashKeys $ui.SplashHint $opacity 0.9 @(0, 0.5, 3.3, 3.6) @(0, 1, 1, 0)

        # 5. Le passage à l'outil : la lumière s'ouvre, le logo vole jusqu'à sa place sur la page de bienvenue
        $step = 'passage'
        $target = Get-CbcSplashTarget
        $logo = Set-CbcSplashTransform $ui.SplashLogo
        Add-CbcSplashAnim $logo.Move $tx 4.55 0.8 0 $target.X $cFly
        Add-CbcSplashAnim $logo.Move $ty 4.55 0.8 0 $target.Y $cFly
        Add-CbcSplashAnim $logo.Scale $sx 4.55 0.8 1 $target.Scale $cFly
        Add-CbcSplashAnim $logo.Scale $sy 4.55 0.8 1 $target.Scale $cFly
        Add-CbcSplashKeys $ui.SplashLogo $opacity 4.55 @(0, 0.704, 0.8) @(1, 1, 0)

        $iris = New-Object System.Windows.Media.RadialGradientBrush
        $iris.MappingMode = 'Absolute'
        $iris.Center = $target.Iris
        $iris.GradientOrigin = $target.Iris
        $iris.RadiusX = 1
        $iris.RadiusY = 1
        [void]$iris.GradientStops.Add((New-Object System.Windows.Media.GradientStop((ConvertTo-CbcColor '#00000000'), 0)))
        [void]$iris.GradientStops.Add((New-Object System.Windows.Media.GradientStop((ConvertTo-CbcColor '#00000000'), 0.86)))
        [void]$iris.GradientStops.Add((New-Object System.Windows.Media.GradientStop((ConvertTo-CbcColor '#FF000000'), 1)))
        $ui.SplashBg.OpacityMask = $iris
        Add-CbcSplashAnim $iris ([System.Windows.Media.RadialGradientBrush]::RadiusXProperty) 4.4 1.0 1 $target.Reach $cIris
        Add-CbcSplashAnim $iris ([System.Windows.Media.RadialGradientBrush]::RadiusYProperty) 4.4 1.0 1 $target.Reach $cIris
        Add-CbcSplashAnim $ui.SplashOverlay $opacity 4.7 0.7 1 0
        # L'animation finie, elle ne bloque plus les clics
        $hide = New-Object System.Windows.Media.Animation.ObjectAnimationUsingKeyFrames
        $hide.BeginTime = [TimeSpan]::FromSeconds(5.4)
        [void]$hide.KeyFrames.Add((New-Object System.Windows.Media.Animation.DiscreteObjectKeyFrame([System.Windows.Visibility]::Collapsed, [System.Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::Zero))))
        [void][System.Windows.Media.Animation.Storyboard]::SetTarget($hide, $ui.SplashOverlay)
        [void][System.Windows.Media.Animation.Storyboard]::SetTargetProperty($hide, (New-Object System.Windows.PropertyPath([System.Windows.UIElement]::VisibilityProperty)))
        [void]$story.Children.Add($hide)

        # La page de bienvenue apparaît : le logo prend le relais, puis les textes un par un
        $step = 'bienvenue'
        $ui.WelcomeLogo.Opacity = 0
        Add-CbcSplashAnim $ui.WelcomeLogo $opacity 5.22 0.25 0 1
        $delay = 0.0
        foreach ($el in (Get-CbcWelcomeTexts)) {
            $el.Opacity = 0
            $shift = New-Object System.Windows.Media.TranslateTransform
            $shift.Y = 18
            $el.RenderTransform = $shift
            Add-CbcSplashAnim $el $opacity (5.2 + $delay) 0.5 0 1 $cText
            Add-CbcSplashAnim $shift $ty (5.2 + $delay) 0.5 18 0 $cText
            $delay += 0.07
        }

        $step = 'lancement'
        $story.Add_Completed({ Complete-CbcSplash })
        $mode = 'complète'
        if ($s.Light) { $mode = 'légère (sans flou)' }
        $sound = 'sans son'
        # Le son part juste avant l'image, pour qu'ils restent ensemble
        if ($s.Player -and (Test-CbcSplashSound)) {
            try { [void]$s.Player.Play(); $sound = 'avec le son' }
            catch { Write-CbcLog ('Animation de démarrage : son impossible à jouer ({0})' -f $_.Exception.Message) 'WARN' }
        }
        [void]$story.Begin($ui.SplashOverlay, $true)
        Write-CbcLog ('Animation de démarrage lancée (version {0}, {1})' -f $mode, $sound)
    }
    catch {
        Write-CbcLog ('Animation de démarrage : erreur à l''étape « {0} » (ligne {1}) : {2}' -f $step, $_.InvocationInfo.ScriptLineNumber, $_.Exception.Message) 'WARN'
        Stop-CbcSplashSound
        Complete-CbcSplash
    }
}

# Rejouer l'animation (lien « Revoir l'animation » de la page de bienvenue)
function Restart-CbcSplash {
    $s = $Global:Cbc.Splash
    $ui = $Global:Cbc.UI
    if (-not $s -or -not $s.Ready -or $s.Running) { return }
    if ($ui.DialogOverlay.Visibility -eq 'Visible' -or $ui.TutorialOverlay.Visibility -eq 'Visible') { return }
    Stop-CbcWelcomeGlow
    $s.Story = $null
    $s.Stopping = $false
    $s.Running = $true
    [void]$ui.SplashOverlay.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null)
    $ui.SplashOverlay.Opacity = 1
    $ui.SplashOverlay.Visibility = 'Visible'
    Start-CbcSplash
}

# Où le logo doit arriver : le logo de la page de bienvenue, en coordonnées de la scène (1440 x 900)
function Get-CbcSplashTarget {
    $ui = $Global:Cbc.UI
    $result = @{ X = 130.0; Y = -145.0; Scale = 0.475; Iris = (New-Object System.Windows.Point(850, 245)); Reach = 2400.0 }
    try {
        $logo = $ui.WelcomeLogo
        $toStage = $logo.TransformToVisual($ui.SplashStage)
        $a = $toStage.Transform((New-Object System.Windows.Point(0, 0)))
        $b = $toStage.Transform((New-Object System.Windows.Point($logo.ActualWidth, $logo.ActualHeight)))
        if (($b.X - $a.X) -gt 1) {
            $result.X = ($a.X + $b.X) / 2 - 720
            $result.Y = ($a.Y + $b.Y) / 2 - 390
            $result.Scale = ($b.X - $a.X) / 400
        }
        $toBg = $logo.TransformToVisual($ui.SplashBg)
        $result.Iris = $toBg.Transform((New-Object System.Windows.Point(($logo.ActualWidth / 2), ($logo.ActualHeight / 2))))
        $w = [double]$ui.SplashBg.ActualWidth
        $h = [double]$ui.SplashBg.ActualHeight
        $result.Reach = [Math]::Max(1200, [Math]::Sqrt($w * $w + $h * $h) * 1.3)
    }
    catch { Write-CbcLog ('Animation de démarrage : position du logo non trouvée ({0})' -f $_.Exception.Message) 'WARN' }
    return $result
}

# Les textes de la page de bienvenue, dans leur ordre d'apparition
function Get-CbcWelcomeTexts {
    $ui = $Global:Cbc.UI
    return @($ui.WelcomeEyebrow, $ui.WelcomeTitle, $ui.WelcomeLead, $ui.WelcomeHint, $ui.WelcomeButtons, $ui.WelcomeStatus, $ui.WelcomeExtras)
}

# Page de bienvenue dans son état final (après l'animation, ou si on la passe)
function Set-CbcWelcomeFinal {
    $ui = $Global:Cbc.UI
    $ui.WelcomeLogo.Opacity = 1
    foreach ($el in (Get-CbcWelcomeTexts)) {
        $el.Opacity = 1
        $el.RenderTransform = [System.Windows.Media.Transform]::Identity
    }
}

# Un clic ou une touche : l'image se fige et s'efface vite, l'outil apparaît
function Stop-CbcSplash {
    $s = $Global:Cbc.Splash
    if (-not $s -or -not $s.Running -or $s.Stopping) { return }
    $s.Stopping = $true
    $overlay = $Global:Cbc.UI.SplashOverlay
    # Déjà effacée (les derniers textes de la page apparaissent) : on termine tout de suite
    if ($overlay.Visibility -ne 'Visible') { Complete-CbcSplash; return }
    Stop-CbcSplashSound
    Set-CbcWelcomeFinal
    if ($s.Story) { try { [void]$s.Story.Pause($overlay) } catch { } }
    $fade = New-Object System.Windows.Media.Animation.DoubleAnimation([double]$overlay.Opacity, 0, (New-Object System.Windows.Duration([TimeSpan]::FromSeconds(0.3))))
    $fade.Add_Completed({ Complete-CbcSplash })
    [void]$overlay.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $fade)
}

function Complete-CbcSplash {
    $s = $Global:Cbc.Splash
    $ui = $Global:Cbc.UI
    if (-not $s -or -not $s.Running) { return }
    $s.Running = $false
    $s.Stopping = $false
    Set-CbcWelcomeFinal
    if ($s.Story) { try { [void]$s.Story.Remove($ui.SplashOverlay) } catch { } }
    $s.Story = $null
    [void]$ui.SplashOverlay.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null)
    $ui.SplashOverlay.Visibility = 'Collapsed'
    $ui.SplashLights.Children.Clear()
    if ($s.Shine) { [void]$ui.SplashLogo.Children.Remove($s.Shine); $s.Shine = $null }
    $ui.SplashBg.OpacityMask = $null
    # Analyse du PC finie pendant l'animation : ses résultats s'affichent maintenant
    if ($s.Pending) {
        $s.Pending = $false
        try { Receive-CbcScan } catch { Write-CbcLog ('Analyse du PC : {0}' -f $_.Exception.Message) 'WARN' }
    }
    if ($Global:Cbc.CurrentPage -eq 'Welcome') { Start-CbcWelcomeGlow }
}

function Test-CbcSplashRunning {
    return [bool]($Global:Cbc.Splash -and $Global:Cbc.Splash.Running)
}

# ---------- Onglet « Click by Chris Tools » (page de bienvenue) ----------
function Initialize-CbcWelcomePage {
    $ui = $Global:Cbc.UI
    $logo = Join-Path $Global:Cbc.Root 'assets\splash\logo.png'
    if (-not (Test-Path -LiteralPath $logo)) { $logo = Join-Path $Global:Cbc.Root 'assets\logo.png' }
    Set-CbcImage $ui.WelcomeLogo $logo
    $glow = New-Object System.Windows.Media.ScaleTransform
    $ui.WelcomeGlow.RenderTransform = $glow
    $Global:Cbc.WelcomeGlowScale = $glow
    $ui.WelcomeStart.Add_Click({ Show-CbcPage 'Home' })
    $ui.WelcomeGuide.Add_Click({ Show-CbcTutorial -Step 0 })
    $ui.WelcomeStatusLink.Add_Click({ Show-CbcPage 'Advice' })
    $ui.WelcomeReplay.Add_Click({ Restart-CbcSplash })
    # Son au démarrage : retenu pour les prochains lancements
    $ui.WelcomeSoundSwitch.IsChecked = [bool](Test-CbcSplashSound)
    $ui.WelcomeSoundSwitch.Add_Click({
        $on = [bool]$Global:Cbc.UI.WelcomeSoundSwitch.IsChecked
        Set-CbcUiPref 'splashSound' $on
        if (-not $on) { Stop-CbcSplashSound }
    })
    # Petite roue pendant l'analyse du PC
    $turn = New-Object System.Windows.Media.Animation.DoubleAnimation(0, 360, (New-Object System.Windows.Duration([TimeSpan]::FromSeconds(1))))
    $turn.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
    [void]$ui.WelcomeSpinner.RenderTransform.BeginAnimation([System.Windows.Media.RotateTransform]::AngleProperty, $turn)
}

# Le halo du logo respire doucement (seulement quand la page est affichée)
function Start-CbcWelcomeGlow {
    $ui = $Global:Cbc.UI
    if (Test-CbcSplashRunning) { return }
    $ease = New-CbcEase 'Sine' 'EaseInOut'
    $breathe = New-Object System.Windows.Media.Animation.DoubleAnimation(0.55, 0.95, (New-Object System.Windows.Duration([TimeSpan]::FromSeconds(2.25))))
    $breathe.AutoReverse = $true
    $breathe.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
    $breathe.EasingFunction = $ease
    [void]$ui.WelcomeGlow.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $breathe)
    $grow = New-Object System.Windows.Media.Animation.DoubleAnimation(0.95, 1.05, (New-Object System.Windows.Duration([TimeSpan]::FromSeconds(2.25))))
    $grow.AutoReverse = $true
    $grow.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
    $grow.EasingFunction = $ease
    [void]$Global:Cbc.WelcomeGlowScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleXProperty, $grow)
    [void]$Global:Cbc.WelcomeGlowScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleYProperty, $grow)
}

function Stop-CbcWelcomeGlow {
    $ui = $Global:Cbc.UI
    if (-not $Global:Cbc.WelcomeGlowScale) { return }
    [void]$ui.WelcomeGlow.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null)
    [void]$Global:Cbc.WelcomeGlowScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleXProperty, $null)
    [void]$Global:Cbc.WelcomeGlowScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleYProperty, $null)
}

# Résultat de l'analyse du PC sur la page de bienvenue
function Update-CbcWelcomeStatus {
    $ui = $Global:Cbc.UI
    if (-not $Global:Cbc.AdviceTime) { return }
    [void]$ui.WelcomeSpinner.RenderTransform.BeginAnimation([System.Windows.Media.RotateTransform]::AngleProperty, $null)
    $ui.WelcomeSpinner.Visibility = 'Collapsed'
    $ui.WelcomeStatusIcon.Visibility = 'Visible'
    $ui.WelcomeStatusLink.Visibility = 'Visible'
    $counts = Get-CbcAdviceCounts -Advice $Global:Cbc.Advice
    $todo = [int]$counts.urgent + [int]$counts.conseil
    if ($todo -gt 0) {
        $ui.WelcomeStatusIcon.Tag = Get-CbcResource 'IcoAlertCircle'
        $ui.WelcomeStatusIcon.Foreground = Get-CbcBrush '#FBBF24'
        if ([int]$counts.urgent -gt 0) { $ui.WelcomeStatusIcon.Foreground = Get-CbcBrush '#F87171' }
        $text = 'PC analysé : 1 conseil à voir'
        if ($todo -gt 1) { $text = 'PC analysé : {0} conseils à voir' -f $todo }
        $ui.WelcomeStatusText.Text = $text
        $ui.WelcomeStatusLink.Content = 'Voir les conseils'
    }
    else {
        $ui.WelcomeStatusIcon.Tag = Get-CbcResource 'IcoCheckCircle'
        $ui.WelcomeStatusIcon.Foreground = Get-CbcBrush '#34D399'
        $ui.WelcomeStatusText.Text = 'PC analysé : tout est en ordre'
        $ui.WelcomeStatusLink.Content = 'Voir le bilan'
    }
}
