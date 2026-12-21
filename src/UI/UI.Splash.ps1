# =====================================================================
#  Click by Chris Tools - Animation de démarrage « La fusion » et
#  onglet de bienvenue « Click by Chris Tools »
#  1. Le yin et le yang : la lumière jaune et la lumière bleue du logo
#     tournent l'une autour de l'autre et dessinent les deux cercles.
#  2. La fusion : elles se percutent au centre (éclair, onde de choc,
#     étincelles).
#  3. Le logo : les deux C sortent de l'éclair en tournoyant et se
#     verrouillent, puis le « BY » apparaît.
#  4. Le nom de l'outil, puis la lumière s'ouvre et le logo rejoint sa
#     place sur la page de bienvenue.
#  Dessinée en direct par WPF, pas de vidéo : nette sur tous les écrans,
#  4K compris. Environ 5 secondes ; un clic ou une touche la passe.
#  Réglage : config\settings.json > window > splash (true ou false).
#  Images : assets\splash (le logo découpé en calques).
# =====================================================================

# ---------- Petits outils ----------
function ConvertTo-CbcColor {
    param([string]$Hex)
    return [System.Windows.Media.Color]([System.Windows.Media.ColorConverter]::ConvertFromString($Hex))
}

# Dégradé rond : 'couleur@position', du centre vers le bord
function New-CbcRadialBrush {
    param([string[]]$Stops)
    $brush = New-Object System.Windows.Media.RadialGradientBrush
    foreach ($stop in $Stops) {
        $parts = $stop.Split('@')
        [void]$brush.GradientStops.Add((New-Object System.Windows.Media.GradientStop((ConvertTo-CbcColor $parts[0]), ([double]$parts[1]))))
    }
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

# Une animation de la scène : de From à To, à partir de Begin secondes
function Add-CbcSplashAnim {
    param($Target, $Property, [double]$Begin, [double]$Duration, [double]$From, [double]$To, $Ease = $null)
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

# Une animation par étapes (Times en secondes après Begin, une valeur par étape)
function Add-CbcSplashKeys {
    param($Target, $Property, [double]$Begin, [double[]]$Times, [double[]]$Values)
    $anim = New-Object System.Windows.Media.Animation.DoubleAnimationUsingKeyFrames
    $anim.BeginTime = [TimeSpan]::FromSeconds($Begin)
    for ($i = 0; $i -lt $Times.Count; $i++) {
        $time = [System.Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromSeconds($Times[$i]))
        [void]$anim.KeyFrames.Add((New-Object System.Windows.Media.Animation.LinearDoubleKeyFrame($Values[$i], $time)))
    }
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
    if ($Global:Cbc.Splash.Light) { return $null }
    $blur = New-Object System.Windows.Media.Effects.BlurEffect
    $blur.Radius = $Radius
    $blur.KernelType = 'Gaussian'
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
    $move.X = 360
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

# Une étincelle de la fusion, lancée dans une direction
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

# ---------- Préparation (avant l'affichage de la fenêtre) ----------
function Initialize-CbcSplash {
    $ui = $Global:Cbc.UI
    $Global:Cbc.Splash = @{ Enabled = $false; Running = $false; Stopping = $false; Pending = $false; Light = $false }
    $dir = Join-Path $Global:Cbc.Root 'assets\splash'
    $images = [ordered]@{ SplashRingBlue = 'ring-blue.png'; SplashRingYellow = 'ring-yellow.png'; SplashLeftC = 'c-left.png'; SplashRightC = 'c-right.png'; SplashBy = 'by.png' }
    $complete = $true
    foreach ($name in $images.Keys) {
        $file = Join-Path $dir $images[$name]
        if (Test-Path -LiteralPath $file) { Set-CbcImage $ui[$name] $file } else { $complete = $false }
    }
    # Réglage, et animations de Windows coupées (accessibilité) : pas d'animation
    $wanted = Get-CbcProp (Get-CbcProp $Global:Cbc.Settings 'window' $null) 'splash' $true
    $on = (@('false', '0', 'non', 'no') -notcontains ([string]$wanted).Trim().ToLower())
    $animations = $true
    try { $animations = [bool][System.Windows.SystemParameters]::ClientAreaAnimation } catch { $animations = $true }
    if (-not ($on -and $animations -and $complete)) {
        $ui.SplashOverlay.Visibility = 'Collapsed'
        if (-not $complete) { Write-CbcLog "Animation de démarrage : images manquantes dans assets\splash" 'WARN' }
        return
    }
    $Global:Cbc.Splash.Enabled = $true
    # En cours dès maintenant : l'analyse du PC, le guide et la question des statistiques attendent la fin
    $Global:Cbc.Splash.Running = $true
    # Sans accélération graphique : pas de flou ni de halo, moins de traînées (l'animation reste fluide)
    try { $Global:Cbc.Splash.Light = (([System.Windows.Media.RenderCapability]::Tier -shr 16) -lt 2) } catch { $Global:Cbc.Splash.Light = $false }
    $ui.SplashOverlay.Add_MouseLeftButtonDown({ Stop-CbcSplash })
}

# ---------- Lancement (fenêtre affichée) ----------
function Start-CbcSplash {
    $s = $Global:Cbc.Splash
    $ui = $Global:Cbc.UI
    # Pas d'animation, déjà passée d'un clic, ou déjà lancée
    if (-not $s -or -not $s.Enabled -or -not $s.Running -or $s.Stopping -or $s.Story) { return }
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
        $outEase = New-CbcEase 'Expo' 'EaseOut' 4
        $softOut = New-CbcEase 'Expo' 'EaseOut' 3

        # 1. Le yin et le yang : deux lumières (avec leurs traînées) en spirale vers le centre
        $trails = @(@{ D = 0; Size = 150; Alpha = 1 }, @{ D = 0.02; Size = 120; Alpha = 0.5 }, @{ D = 0.07; Size = 96; Alpha = 0.36 }, @{ D = 0.13; Size = 74; Alpha = 0.24 }, @{ D = 0.2; Size = 54; Alpha = 0.14 })
        if ($s.Light) { $trails = @($trails[0], $trails[2], $trails[4]) }
        $colors = @(
            @{ Phase = 180; Core = @('#FFFFFFFF@0', '#FFFFF1B8@0.13', '#D9FDDF5A@0.3', '#40FDDF5A@0.62', '#00FDDF5A@1'); Trail = @('#FFFFF1B8@0', '#B3FDDF5A@0.42', '#00FDDF5A@1') },
            @{ Phase = 0; Core = @('#FFFFFFFF@0', '#FFCDEBFF@0.13', '#D9349CE5@0.3', '#40349CE5@0.62', '#00349CE5@1'); Trail = @('#FFCDEBFF@0', '#B3349CE5@0.42', '#00349CE5@1') }
        )
        $spin = New-CbcEase 'Power' 'EaseIn' 2
        $pull = New-CbcEase 'Power' 'EaseIn' 2.6
        foreach ($c in $colors) {
            foreach ($t in $trails) {
                $stops = $c.Trail
                if ($t.D -eq 0) { $stops = $c.Core }
                $orb = New-CbcSplashOrb -Size $t.Size -Phase $c.Phase -Alpha $t.Alpha -Stops $stops
                Add-CbcSplashAnim $orb.Move $tx (0.2 + $t.D) 1.85 360 0 $pull
                Add-CbcSplashAnim $orb.Turn $angle (0.2 + $t.D) 1.85 $c.Phase ($c.Phase + 540) $spin
                Add-CbcSplashKeys $orb.Dot $opacity (0.15 + $t.D) @(0, 0.29, 1.75, 1.95) @(0, 1, 1, 0)
            }
        }

        # Les deux cercles du logo se dessinent pendant que les lumières tournent
        foreach ($ring in @(@{ El = $ui.SplashRingYellow; Begin = 0.95; From = -150 }, @{ El = $ui.SplashRingBlue; Begin = 1.05; From = 150 })) {
            $tr = Set-CbcSplashTransform $ring.El
            Add-CbcSplashAnim $ring.El $opacity $ring.Begin 1.15 0 1 $outEase
            Add-CbcSplashAnim $tr.Scale $sx $ring.Begin 1.15 1.35 1 $outEase
            Add-CbcSplashAnim $tr.Scale $sy $ring.Begin 1.15 1.35 1 $outEase
            Add-CbcSplashAnim $tr.Rotate $angle $ring.Begin 1.15 $ring.From 0 $outEase
            $blur = Set-CbcSplashBlur $ring.El 10
            if ($blur) { Add-CbcSplashAnim $blur $radius $ring.Begin 1.15 10 0 $outEase }
        }

        # 2. La fusion : éclair, trait de lumière, onde de choc et étincelles
        $flash = New-Object System.Windows.Shapes.Ellipse
        $flash.Width = 1000
        $flash.Height = 1000
        $flash.Fill = New-CbcRadialBrush @('#FFFFFFFF@0', '#F2FFF8DC@0.085', '#8CC4B5FD@0.28', '#2E8B5CF6@0.54', '#008B5CF6@0.85')
        $flashScale = Add-CbcSplashShape $flash 220 -110
        Add-CbcSplashAnim $flashScale $sx 2.02 0.8 0.05 1 $softOut
        Add-CbcSplashAnim $flashScale $sy 2.02 0.8 0.05 1 $softOut
        Add-CbcSplashKeys $flash $opacity 2.02 @(0, 0.18, 0.8) @(0, 1, 0)

        $streak = New-Object System.Windows.Shapes.Rectangle
        $streak.Width = 1200
        $streak.Height = 4
        $streak.RadiusX = 2
        $streak.RadiusY = 2
        $line = New-Object System.Windows.Media.LinearGradientBrush
        $line.StartPoint = New-Object System.Windows.Point(0, 0.5)
        $line.EndPoint = New-Object System.Windows.Point(1, 0.5)
        [void]$line.GradientStops.Add((New-Object System.Windows.Media.GradientStop((ConvertTo-CbcColor '#00FFFFFF'), 0)))
        [void]$line.GradientStops.Add((New-Object System.Windows.Media.GradientStop((ConvertTo-CbcColor '#F2FFFFFF'), 0.5)))
        [void]$line.GradientStops.Add((New-Object System.Windows.Media.GradientStop((ConvertTo-CbcColor '#00FFFFFF'), 1)))
        $line.Freeze()
        $streak.Fill = $line
        if (-not $s.Light) {
            $glow = New-Object System.Windows.Media.Effects.DropShadowEffect
            $glow.Color = ConvertTo-CbcColor '#C4B5FD'
            $glow.BlurRadius = 18
            $glow.ShadowDepth = 0
            $glow.Opacity = 0.9
            $streak.Effect = $glow
        }
        $streakScale = Add-CbcSplashShape $streak 120 388
        Add-CbcSplashAnim $streakScale $sx 2.04 0.9 0.05 1.5 $softOut
        Add-CbcSplashKeys $streak $opacity 2.04 @(0, 0.27, 0.9) @(0, 1, 0)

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
        Add-CbcSplashAnim $shockScale $sx 2.05 0.95 0.08 1 $softOut
        Add-CbcSplashAnim $shockScale $sy 2.05 0.95 0.08 1 $softOut
        Add-CbcSplashKeys $shock $opacity 2.05 @(0, 0.04, 0.95) @(0, 0.95, 0)

        $sparks = @(@(8, 300, 'FDDF5A'), @(44, 240, '349CE5'), @(80, 320, 'FFFFFF'), @(116, 220, 'FDDF5A'), @(152, 290, '349CE5'), @(188, 330, 'FFFFFF'), @(224, 250, 'FDDF5A'), @(260, 310, '349CE5'), @(296, 230, 'FFFFFF'), @(332, 280, 'FDDF5A'))
        foreach ($sp in $sparks) {
            $spark = New-CbcSplashSpark -Angle $sp[0] -Color $sp[2]
            Add-CbcSplashAnim $spark.Move $tx 2.05 0.9 12 $sp[1] $softOut
            Add-CbcSplashAnim $spark.Size $sx 2.05 0.9 1 0.2 $softOut
            Add-CbcSplashAnim $spark.Size $sy 2.05 0.9 1 0.2 $softOut
            Add-CbcSplashKeys $spark.Dot $opacity 2.05 @(0, 0.05, 0.9) @(0, 1, 0)
        }

        # 3. Le logo : halo, les deux C qui tournoient et se verrouillent, puis le « BY »
        $halo = Set-CbcSplashTransform $ui.SplashHalo
        Add-CbcSplashAnim $ui.SplashHalo $opacity 2.3 0.9 0 1 $softOut
        Add-CbcSplashAnim $halo.Scale $sx 2.3 0.9 0.5 1 $softOut
        Add-CbcSplashAnim $halo.Scale $sy 2.3 0.9 0.5 1 $softOut
        $lock = New-CbcEase 'Back' 'EaseOut' 0.3
        foreach ($letter in @($ui.SplashLeftC, $ui.SplashRightC)) {
            $tr = Set-CbcSplashTransform $letter
            Add-CbcSplashAnim $tr.Scale $sx 2.12 0.85 0.5 1 $lock
            Add-CbcSplashAnim $tr.Scale $sy 2.12 0.85 0.5 1 $lock
            Add-CbcSplashAnim $tr.Rotate $angle 2.12 0.85 -110 0 $lock
            Add-CbcSplashKeys $letter $opacity 2.12 @(0, 0.55) @(0, 1)
            $blur = Set-CbcSplashBlur $letter 12
            if ($blur) { Add-CbcSplashKeys $blur $radius 2.12 @(0, 0.55) @(12, 0) }
        }
        $by = Set-CbcSplashTransform $ui.SplashBy
        $pop = New-CbcEase 'Back' 'EaseOut' 0.7
        Add-CbcSplashAnim $by.Scale $sx 2.62 0.45 0.2 1 $pop
        Add-CbcSplashAnim $by.Scale $sy 2.62 0.45 0.2 1 $pop
        Add-CbcSplashKeys $ui.SplashBy $opacity 2.62 @(0, 0.25) @(0, 1)

        # 4. Le nom de l'outil (puis il s'efface avant le passage à l'outil)
        foreach ($text in @(@{ El = $ui.SplashTitle; Begin = 3.0; Keys = @(0, 0.65, 1.1, 1.4) }, @{ El = $ui.SplashTagline; Begin = 3.25; Keys = @(0, 0.6, 0.85, 1.15) })) {
            $tr = Set-CbcSplashTransform $text.El
            Add-CbcSplashKeys $text.El $opacity $text.Begin $text.Keys @(0, 1, 1, 0)
            Add-CbcSplashAnim $tr.Move $ty $text.Begin 0.65 18 0 $softOut
        }
        Add-CbcSplashKeys $ui.SplashHint $opacity 0.9 @(0, 0.5, 3.0, 3.3) @(0, 1, 1, 0)

        # 5. Le passage à l'outil : le logo vole jusqu'à sa place sur la page de bienvenue, la lumière s'ouvre autour
        $target = Get-CbcSplashTarget
        $logo = Set-CbcSplashTransform $ui.SplashLogo
        $fly = New-CbcEase 'Quart' 'EaseInOut'
        Add-CbcSplashAnim $logo.Move $tx 4.25 0.8 0 $target.X $fly
        Add-CbcSplashAnim $logo.Move $ty 4.25 0.8 0 $target.Y $fly
        Add-CbcSplashAnim $logo.Scale $sx 4.25 0.8 1 $target.Scale $fly
        Add-CbcSplashAnim $logo.Scale $sy 4.25 0.8 1 $target.Scale $fly
        Add-CbcSplashKeys $ui.SplashLogo $opacity 4.25 @(0, 0.7, 0.8) @(1, 1, 0)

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
        $open = New-CbcEase 'Cubic' 'EaseInOut'
        Add-CbcSplashAnim $iris ([System.Windows.Media.RadialGradientBrush]::RadiusXProperty) 4.08 1.02 1 $target.Reach $open
        Add-CbcSplashAnim $iris ([System.Windows.Media.RadialGradientBrush]::RadiusYProperty) 4.08 1.02 1 $target.Reach $open
        Add-CbcSplashKeys $ui.SplashOverlay $opacity 4.39 @(0, 0.71) @(1, 0)
        # L'animation finie, elle ne bloque plus les clics
        $hide = New-Object System.Windows.Media.Animation.ObjectAnimationUsingKeyFrames
        $hide.BeginTime = [TimeSpan]::FromSeconds(5.1)
        [void]$hide.KeyFrames.Add((New-Object System.Windows.Media.Animation.DiscreteObjectKeyFrame([System.Windows.Visibility]::Collapsed, [System.Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::Zero))))
        [void][System.Windows.Media.Animation.Storyboard]::SetTarget($hide, $ui.SplashOverlay)
        [void][System.Windows.Media.Animation.Storyboard]::SetTargetProperty($hide, (New-Object System.Windows.PropertyPath([System.Windows.UIElement]::VisibilityProperty)))
        [void]$story.Children.Add($hide)

        # La page de bienvenue apparaît : le logo prend le relais, puis les textes un par un
        $ui.WelcomeLogo.Opacity = 0
        Add-CbcSplashAnim $ui.WelcomeLogo $opacity 4.92 0.25 0 1
        $delay = 0.0
        foreach ($el in (Get-CbcWelcomeTexts)) {
            $el.Opacity = 0
            $shift = New-Object System.Windows.Media.TranslateTransform
            $shift.Y = 18
            $el.RenderTransform = $shift
            Add-CbcSplashAnim $el $opacity (4.9 + $delay) 0.5 0 1 $softOut
            Add-CbcSplashAnim $shift $ty (4.9 + $delay) 0.5 18 0 $softOut
            $delay += 0.07
        }

        $story.Add_Completed({ Complete-CbcSplash })
        [void]$story.Begin($ui.SplashOverlay, $true)
    }
    catch {
        Write-CbcLog ('Animation de démarrage : {0}' -f $_.Exception.Message) 'WARN'
        Complete-CbcSplash
    }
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
    return @($ui.WelcomeEyebrow, $ui.WelcomeTitle, $ui.WelcomeLead, $ui.WelcomeHint, $ui.WelcomeButtons, $ui.WelcomeStatus)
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
    Set-CbcWelcomeFinal
    if ($s.Story) { try { [void]$s.Story.Remove($ui.SplashOverlay) } catch { } }
    [void]$ui.SplashOverlay.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null)
    $ui.SplashOverlay.Visibility = 'Collapsed'
    $ui.SplashLights.Children.Clear()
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
