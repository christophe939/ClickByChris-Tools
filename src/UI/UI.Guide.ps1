# =====================================================================
#  Click by Chris Tools - Pour un client autonome
#  - Mode Simple (pages du quotidien) ou Complet (tous les outils)
#  - « Que voulez-vous faire ? » sur l'accueil
#  - Guide de démarrage au premier lancement (puis bouton « Revoir le
#    guide » en bas du menu, ou touche F1)
#  Textes et réglages : config\guide.json. Choix enregistrés dans
#  config\settings.user.json > ui (gardé lors des mises à jour).
# =====================================================================

# ---------- Préférences de l'interface ----------
function Get-CbcUiPref {
    param([string]$Name, $Default = $null)
    $section = (Get-CbcUserSettings)['ui']
    return (Get-CbcProp $section $Name $Default)
}

function Set-CbcUiPref {
    param([string]$Name, $Value)
    $data = @{}
    $section = (Get-CbcUserSettings)['ui']
    if ($section -is [System.Collections.IDictionary]) { foreach ($k in $section.Keys) { $data[[string]$k] = $section[$k] } }
    elseif ($section) { foreach ($p in $section.PSObject.Properties) { $data[$p.Name] = $p.Value } }
    $data[$Name] = $Value
    try { Save-CbcUserSetting -Section 'ui' -Value $data }
    catch { Write-CbcLog ('Préférences : enregistrement impossible ({0})' -f $_.Exception.Message) 'WARN' }
}

# ---------- Mode Simple / Complet ----------
function Get-CbcSimpleMode {
    return (Get-CbcProp $Global:Cbc.Catalogs.Guide 'simpleMode' $null)
}

function Set-CbcUiMode {
    param([string]$Mode, [switch]$Save)
    $chosen = 'expert'
    if ($Mode -eq 'simple') { $chosen = 'simple' }
    $ui = $Global:Cbc.UI
    $Global:Cbc.UiMode = $chosen
    $simple = ($chosen -eq 'simple')
    $keepPages = @(Get-CbcProp (Get-CbcSimpleMode) 'pages' @())
    $keepActions = @(Get-CbcProp (Get-CbcSimpleMode) 'actions' @())

    # Menu : pages gardées en mode Simple
    foreach ($p in $Global:Cbc.PageNames) {
        $nav = $ui[('Nav{0}' -f $p)]
        if (-not $nav) { continue }
        if ($simple -and $keepPages -notcontains $p) { $nav.Visibility = 'Collapsed' }
        else { $nav.Visibility = 'Visible' }
    }
    # Barre d'actions : boutons gardés en mode Simple (TOUT FAIRE et Vider les logs : mode Complet)
    $buttons = @($ui.ActionPills.Children | Where-Object { $_ -is [System.Windows.Controls.Button] })
    $buttons += @($ui.BtnRunAll, $ui.BtnClearLogs)
    foreach ($b in $buttons) {
        if ($simple -and $keepActions -notcontains [string]$b.Name) { $b.Visibility = 'Collapsed' }
        else { $b.Visibility = 'Visible' }
    }
    # Accueil : modules, étapes du technicien et assistant TOUT FAIRE en mode Complet
    foreach ($name in @('HomeModules', 'HomeGuide', 'HomeCta')) {
        if ($simple) { $ui[$name].Visibility = 'Collapsed' } else { $ui[$name].Visibility = 'Visible' }
    }
    if ($simple) { $ui.ModeSimple.IsChecked = $true } else { $ui.ModeExpert.IsChecked = $true }
    # Page actuelle masquée : retour à l'accueil
    if ($simple -and $Global:Cbc.CurrentPage -and $keepPages -notcontains $Global:Cbc.CurrentPage) { Show-CbcPage 'Home' }
    if ($Save) {
        Set-CbcUiPref -Name 'mode' -Value $chosen
        if ($simple) { Show-CbcToast 'Mode Simple : seulement les pages du quotidien' 'info' }
        else { Show-CbcToast 'Mode Complet : tous les outils sont affichés' 'info' }
    }
}

# ---------- « Que voulez-vous faire ? » ----------
function Initialize-CbcQuickActions {
    $grid = $Global:Cbc.UI.HomeQuickGrid
    $grid.Children.Clear()
    foreach ($q in @(Get-CbcProp $Global:Cbc.Catalogs.Guide 'quick' @())) {
        $btn = New-Object System.Windows.Controls.Button
        $btn.Style = Get-CbcResource 'CardButton'
        $btn.Margin = New-CbcThickness 0 0 14 14
        $btn.Padding = New-CbcThickness 18 16 18 16
        $btn.Tag = [string]$q.page
        $sp = New-Object System.Windows.Controls.StackPanel
        $tile = New-CbcIconTile -Icon ([string]$q.icon) -Gradient ([string]$q.gradient) -Size 40 -IconSize 19 -Radius 11
        $tile.HorizontalAlignment = 'Left'
        [void]$sp.Children.Add($tile)
        $title = New-CbcText -Text ([string]$q.title) -Size 15 -Weight 'Bold' -Wrap
        $title.Margin = New-CbcThickness 0 12 0 0
        [void]$sp.Children.Add($title)
        $text = New-CbcText -Text ([string]$q.text) -Size 12.5 -Foreground 'TextSecondary' -Wrap
        $text.Margin = New-CbcThickness 0 4 0 0
        [void]$sp.Children.Add($text)
        $btn.Content = $sp
        $btn.Add_Click({ Show-CbcPage ([string]$this.Tag) })
        [void]$grid.Children.Add($btn)
    }
}

# ---------- Guide de démarrage ----------
function Get-CbcTutorialSteps {
    return @(Get-CbcProp $Global:Cbc.Catalogs.Guide 'tutorial' @())
}

function Show-CbcTutorial {
    param([int]$Step = 0)
    $steps = @(Get-CbcTutorialSteps)
    if ($steps.Count -eq 0) { return }
    $Global:Cbc.TutorialStep = [Math]::Max(0, [Math]::Min($Step, $steps.Count - 1))
    $Global:Cbc.UI.TutorialOverlay.Visibility = 'Visible'
    Update-CbcTutorialStep
    try { [void]$Global:Cbc.UI.TutorialNext.Focus() } catch { }
}

# Au premier lancement, une fois la fenêtre affichée (attend la fin d'une fenêtre de dialogue ouverte)
function Start-CbcTutorialLater {
    if ([bool](Get-CbcUiPref 'tutorialSeen' $false)) { return }
    $Global:Cbc.TutorialWait = 0
    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(800)
    $timer.Add_Tick({
            param($sender, $e)
            $Global:Cbc.TutorialWait = [int]$Global:Cbc.TutorialWait + 1
            $busy = ($Global:Cbc.UI.DialogOverlay.Visibility -eq 'Visible' -or (Test-CbcSplashRunning))
            if ($busy -and $Global:Cbc.TutorialWait -lt 150) { return }
            $sender.Stop()
            if ($Global:Cbc.UI.DialogOverlay.Visibility -ne 'Visible' -and -not (Test-CbcSplashRunning)) { Show-CbcTutorial -Step 0 }
        })
    [void]$timer.Start()
}

function Close-CbcTutorial {
    $Global:Cbc.UI.TutorialOverlay.Visibility = 'Collapsed'
    if (-not [bool](Get-CbcUiPref 'tutorialSeen' $false)) { Set-CbcUiPref -Name 'tutorialSeen' -Value $true }
}

function Move-CbcTutorial {
    param([int]$By)
    $steps = @(Get-CbcTutorialSteps)
    $next = [int]$Global:Cbc.TutorialStep + $By
    if ($next -ge $steps.Count) { Close-CbcTutorial; return }
    if ($next -lt 0) { return }
    $Global:Cbc.TutorialStep = $next
    Update-CbcTutorialStep
}

function Update-CbcTutorialStep {
    $ui = $Global:Cbc.UI
    $steps = @(Get-CbcTutorialSteps)
    $i = [int]$Global:Cbc.TutorialStep
    $s = $steps[$i]
    $page = [string](Get-CbcProp $s 'page' '')
    if ($page) { Show-CbcPage $page }
    $ui.TutorialTitle.Text = [string]$s.title
    $ui.TutorialText.Text = [string]$s.text
    $ui.TutorialStep.Text = '{0} / {1}' -f ($i + 1), $steps.Count
    if ($i -gt 0) { $ui.TutorialPrev.Visibility = 'Visible' } else { $ui.TutorialPrev.Visibility = 'Collapsed' }
    if ($i -eq $steps.Count - 1) { $ui.TutorialNext.Content = 'Terminer' } else { $ui.TutorialNext.Content = 'Suivant' }
    if ($i -eq $steps.Count - 1) { $ui.TutorialSkip.Visibility = 'Hidden' } else { $ui.TutorialSkip.Visibility = 'Visible' }
    # Points d'avancement
    $ui.TutorialDots.Children.Clear()
    for ($d = 0; $d -lt $steps.Count; $d++) {
        $dot = New-Object System.Windows.Controls.Border
        $dot.Height = 6
        $dot.CornerRadius = New-Object System.Windows.CornerRadius(3)
        $dot.Margin = New-CbcThickness 0 0 6 0
        if ($d -eq $i) { $dot.Width = 22; $dot.Background = Get-CbcResource 'AccentGradient' }
        else { $dot.Width = 6; $dot.Background = Get-CbcBrush '#33FFFFFF' }
        [void]$ui.TutorialDots.Children.Add($dot)
    }
    # Élément à montrer : le faire apparaître à l'écran avant de l'entourer
    $name = [string](Get-CbcProp $s 'target' '')
    if ($name -and $ui.ContainsKey($name)) {
        try { $ui[$name].BringIntoView() } catch { }
    }
    $ui.RootGrid.UpdateLayout()
    Update-CbcTutorialLayout
}

# Place l'ombre, le cadre autour de l'élément et la bulle (aussi quand la fenêtre change de taille)
function Update-CbcTutorialLayout {
    $ui = $Global:Cbc.UI
    $root = $ui.RootGrid
    $w = [double]$root.ActualWidth
    $h = [double]$root.ActualHeight
    if ($w -le 0 -or $h -le 0) { return }
    $steps = @(Get-CbcTutorialSteps)
    $s = $steps[[int]$Global:Cbc.TutorialStep]
    $name = [string](Get-CbcProp $s 'target' '')
    $hasTarget = $false
    $x = 0.0; $y = 0.0; $tw = 0.0; $th = 0.0
    if ($name -and $ui.ContainsKey($name)) {
        $target = $ui[$name]
        if ($target.IsVisible -and $target.ActualWidth -gt 0 -and $target.ActualHeight -gt 0) {
            try {
                $pt = $target.TransformToAncestor($root).Transform((New-Object System.Windows.Point(0, 0)))
                # Cadre un peu plus grand que l'élément, limité à la fenêtre
                $x = [Math]::Max(4, $pt.X - 6)
                $y = [Math]::Max(4, $pt.Y - 6)
                $right = [Math]::Min($w - 4, $pt.X + $target.ActualWidth + 6)
                $bottom = [Math]::Min($h - 4, $pt.Y + $target.ActualHeight + 6)
                $tw = $right - $x
                $th = $bottom - $y
                $hasTarget = ($tw -gt 10 -and $th -gt 10)
            }
            catch { $hasTarget = $false }
        }
    }

    $full = New-Object System.Windows.Media.RectangleGeometry((New-Object System.Windows.Rect(0, 0, $w, $h)))
    $ring = $ui.TutorialRing
    if ($hasTarget) {
        $hole = New-Object System.Windows.Media.RectangleGeometry((New-Object System.Windows.Rect($x, $y, $tw, $th)), 14, 14)
        $ui.TutorialShade.Data = New-Object System.Windows.Media.CombinedGeometry([System.Windows.Media.GeometryCombineMode]::Exclude, $full, $hole)
        [System.Windows.Controls.Canvas]::SetLeft($ring, $x)
        [System.Windows.Controls.Canvas]::SetTop($ring, $y)
        $ring.Width = $tw
        $ring.Height = $th
        $ring.Visibility = 'Visible'
    }
    else {
        $ui.TutorialShade.Data = $full
        $ring.Visibility = 'Collapsed'
    }

    # Bulle : à droite d'un élément étroit (menu), sinon dessous, sinon dessus, sinon au centre
    $bubble = $ui.TutorialBubble
    $bw = [double]$bubble.Width
    [void]$bubble.Measure((New-Object System.Windows.Size($bw, [double]::PositiveInfinity)))
    $bh = [double]$bubble.DesiredSize.Height
    $gap = 18
    $top = 0.0
    $left = 0.0
    if (-not $hasTarget) {
        $left = ($w - $bw) / 2
        $top = ($h - $bh) / 2
    }
    elseif ($tw -lt $w / 2 -and $x + $tw + $gap + $bw -le $w - 16) {
        $left = $x + $tw + $gap
        $top = $y + ($th - $bh) / 2
    }
    elseif ($y + $th + $gap + $bh -le $h - 16) {
        $left = $x + ($tw - $bw) / 2
        $top = $y + $th + $gap
    }
    elseif ($y - $gap - $bh -ge 50) {
        $left = $x + ($tw - $bw) / 2
        $top = $y - $gap - $bh
    }
    else {
        $left = ($w - $bw) / 2
        $top = ($h - $bh) / 2
    }
    # Toujours dans la fenêtre, sous la barre de titre (zone de déplacement de la fenêtre)
    $left = [Math]::Max(16, [Math]::Min($left, $w - $bw - 16))
    $top = [Math]::Max(50, [Math]::Min($top, $h - $bh - 16))
    [System.Windows.Controls.Canvas]::SetLeft($bubble, $left)
    [System.Windows.Controls.Canvas]::SetTop($bubble, $top)
}

# Touches pendant le guide : Échap ferme, flèches et Entrée pour avancer ou reculer
function Invoke-CbcTutorialKey {
    param([System.Windows.Input.Key]$Key)
    if ($Key -eq [System.Windows.Input.Key]::Escape) { Close-CbcTutorial; return $true }
    if ($Key -eq [System.Windows.Input.Key]::Right -or $Key -eq [System.Windows.Input.Key]::Enter) { Move-CbcTutorial 1; return $true }
    if ($Key -eq [System.Windows.Input.Key]::Left) { Move-CbcTutorial -1; return $true }
    return $false
}

# ---------- Mise en place ----------
function Initialize-CbcGuide {
    $ui = $Global:Cbc.UI
    Initialize-CbcQuickActions
    $mode = [string](Get-CbcUiPref 'mode' '')
    if (@('simple', 'expert') -notcontains $mode) { $mode = [string](Get-CbcProp (Get-CbcSimpleMode) 'default' 'simple') }
    Set-CbcUiMode -Mode $mode
    $ui.ModeSimple.Add_Checked({ if ($Global:Cbc.UiMode -ne 'simple') { Set-CbcUiMode -Mode 'simple' -Save } })
    $ui.ModeExpert.Add_Checked({ if ($Global:Cbc.UiMode -ne 'expert') { Set-CbcUiMode -Mode 'expert' -Save } })
    $ui.BtnTutorial.Add_Click({ Show-CbcTutorial -Step 0 })
    $ui.TutorialNext.Add_Click({ Move-CbcTutorial 1 })
    $ui.TutorialPrev.Add_Click({ Move-CbcTutorial -1 })
    $ui.TutorialSkip.Add_Click({ Close-CbcTutorial })
    $ui.RootGrid.Add_SizeChanged({
            if ($Global:Cbc.UI.TutorialOverlay.Visibility -eq 'Visible') { Update-CbcTutorialLayout }
        })
}
