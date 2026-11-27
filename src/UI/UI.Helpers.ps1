# =====================================================================
#  Click by Chris Tools - Outils de construction de l'interface
#  Tout l'état de l'interface vit dans $Global:Cbc (hashtable) pour
#  éviter les pièges de portée des gestionnaires d'événements.
# =====================================================================

function Get-CbcResource {
    param([string]$Key)
    if (-not $Key) { return $null }
    return $Global:Cbc.Window.TryFindResource($Key)
}

function Get-CbcBrush {
    param([string]$Hex)
    $cache = $Global:Cbc.BrushCache
    if ($cache.ContainsKey($Hex)) { return $cache[$Hex] }
    $color = [System.Windows.Media.ColorConverter]::ConvertFromString($Hex)
    $brush = New-Object System.Windows.Media.SolidColorBrush($color)
    $brush.Freeze()
    $cache[$Hex] = $brush
    return $brush
}

# Accepte un pinceau, une clé de ressource ou une couleur #RRGGBB
function ConvertTo-CbcBrush {
    param($Value)
    if ($null -eq $Value) { return $null }
    if ($Value -is [System.Windows.Media.Brush]) { return $Value }
    $text = [string]$Value
    if ($text.StartsWith('#')) { return (Get-CbcBrush $text) }
    $res = Get-CbcResource $text
    if ($res -is [System.Windows.Media.Brush]) { return $res }
    return (Get-CbcBrush '#FFFFFF')
}

function New-CbcThickness {
    param([double]$Left = 0, [double]$Top = 0, [double]$Right = 0, [double]$Bottom = 0)
    return (New-Object System.Windows.Thickness($Left, $Top, $Right, $Bottom))
}

function New-CbcText {
    param(
        [string]$Text,
        [double]$Size = 13,
        [string]$Weight = 'Normal',
        $Foreground = $null,
        [switch]$Wrap,
        [switch]$Trim
    )
    $tb = New-Object System.Windows.Controls.TextBlock
    $tb.Text = $Text
    $tb.FontSize = $Size
    $tb.FontWeight = [System.Windows.FontWeights]::$Weight
    if ($Foreground) { $tb.Foreground = ConvertTo-CbcBrush $Foreground }
    if ($Wrap) { $tb.TextWrapping = 'Wrap' }
    if ($Trim) { $tb.TextTrimming = 'CharacterEllipsis' }
    $tb.VerticalAlignment = 'Center'
    return $tb
}

function New-CbcIcon {
    param([string]$Key, [double]$Size = 18, $Foreground = $null)
    $cc = New-Object System.Windows.Controls.ContentControl
    $cc.Style = Get-CbcResource 'Icon'
    $cc.Tag = Get-CbcResource $Key
    $cc.Width = $Size
    $cc.Height = $Size
    if ($Foreground) { $cc.Foreground = ConvertTo-CbcBrush $Foreground }
    return $cc
}

function New-CbcIconTile {
    param([string]$Icon, [string]$Gradient = 'AccentGradient', [double]$Size = 44, [double]$IconSize = 20, [double]$Radius = 12)
    $b = New-Object System.Windows.Controls.Border
    $b.Width = $Size
    $b.Height = $Size
    $b.CornerRadius = New-Object System.Windows.CornerRadius($Radius)
    $b.Background = ConvertTo-CbcBrush $Gradient
    $glyph = New-CbcIcon -Key $Icon -Size $IconSize -Foreground '#FFFFFF'
    $glyph.HorizontalAlignment = 'Center'
    $glyph.VerticalAlignment = 'Center'
    $b.Child = $glyph
    return $b
}

function New-CbcCard {
    param($Child = $null, [double]$Padding = 22)
    $b = New-Object System.Windows.Controls.Border
    $b.Style = Get-CbcResource 'Card'
    $b.Padding = New-Object System.Windows.Thickness($Padding)
    if ($Child) { $b.Child = $Child }
    return $b
}

function New-CbcBadge {
    param([string]$Text, [string]$Color = '#F59E0B')
    $c = [System.Windows.Media.ColorConverter]::ConvertFromString($Color)
    $b = New-Object System.Windows.Controls.Border
    $b.CornerRadius = New-Object System.Windows.CornerRadius(6)
    $b.Padding = New-CbcThickness 7 1 7 2
    $b.Margin = New-CbcThickness 8 0 0 0
    $b.BorderThickness = New-Object System.Windows.Thickness(1)
    $b.Background = New-Object System.Windows.Media.SolidColorBrush([System.Windows.Media.Color]::FromArgb(36, $c.R, $c.G, $c.B))
    $b.BorderBrush = New-Object System.Windows.Media.SolidColorBrush([System.Windows.Media.Color]::FromArgb(110, $c.R, $c.G, $c.B))
    $b.VerticalAlignment = 'Center'
    $b.Child = New-CbcText -Text $Text -Size 10.5 -Weight 'SemiBold' -Foreground $Color
    return $b
}

function New-CbcButton {
    param([string]$Text, [string]$Style = 'GhostButton', [string]$Icon = '', [double]$IconSize = 16)
    $btn = New-Object System.Windows.Controls.Button
    $btn.Style = Get-CbcResource $Style
    if ($Icon) {
        $sp = New-Object System.Windows.Controls.StackPanel
        $sp.Orientation = 'Horizontal'
        [void]$sp.Children.Add((New-CbcIcon -Key $Icon -Size $IconSize))
        $t = New-CbcText -Text $Text
        $t.Margin = New-CbcThickness 8 0 0 0
        [void]$sp.Children.Add($t)
        $btn.Content = $sp
    }
    else { $btn.Content = $Text }
    return $btn
}

# Ligne à cocher : titre + sous-titre facultatif + badges
function New-CbcCheckRow {
    param(
        [string]$Text,
        [bool]$Checked = $false,
        $Tag = $null,
        [string]$SubText = '',
        [object[]]$Badges = @(),
        [string]$ToolTip = ''
    )
    $cb = New-Object System.Windows.Controls.CheckBox
    $cb.Style = Get-CbcResource 'CheckRow'
    $cb.IsChecked = $Checked
    $cb.Tag = $Tag
    $cb.HorizontalAlignment = 'Stretch'
    if (-not $SubText -and @($Badges).Count -eq 0) {
        $cb.Content = $Text
    }
    else {
        $sp = New-Object System.Windows.Controls.StackPanel
        $line = New-Object System.Windows.Controls.WrapPanel
        $line.Orientation = 'Horizontal'
        [void]$line.Children.Add((New-CbcText -Text $Text -Size 13.5))
        foreach ($badge in @($Badges)) {
            if ($badge) { [void]$line.Children.Add((New-CbcBadge -Text $badge.Text -Color $badge.Color)) }
        }
        [void]$sp.Children.Add($line)
        if ($SubText) {
            $s = New-CbcText -Text $SubText -Size 12 -Foreground '#8E8E9A' -Wrap
            $s.Margin = New-CbcThickness 0 4 0 0
            [void]$sp.Children.Add($s)
        }
        $cb.Content = $sp
    }
    if ($ToolTip) { $cb.ToolTip = $ToolTip }
    return $cb
}

# Carte de catégorie : en-tête (icône + titre + lien) et contenu
function New-CbcCategoryCard {
    param([string]$Title, [string]$Icon, [string]$Gradient, $Body, [string]$LinkText = '', $LinkTag = $null, [scriptblock]$OnLink = $null)
    $stack = New-Object System.Windows.Controls.StackPanel
    $head = New-Object System.Windows.Controls.Grid
    $c0 = New-Object System.Windows.Controls.ColumnDefinition
    $c0.Width = [System.Windows.GridLength]::Auto
    $c1 = New-Object System.Windows.Controls.ColumnDefinition
    $c2 = New-Object System.Windows.Controls.ColumnDefinition
    $c2.Width = [System.Windows.GridLength]::Auto
    [void]$head.ColumnDefinitions.Add($c0)
    [void]$head.ColumnDefinitions.Add($c1)
    [void]$head.ColumnDefinitions.Add($c2)
    $tile = New-CbcIconTile -Icon $Icon -Gradient $Gradient -Size 38 -IconSize 18 -Radius 10
    [void]$head.Children.Add($tile)
    $titleText = New-CbcText -Text $Title -Size 16.5 -Weight 'Bold'
    $titleText.Margin = New-CbcThickness 12 0 0 0
    [System.Windows.Controls.Grid]::SetColumn($titleText, 1)
    [void]$head.Children.Add($titleText)
    $link = $null
    if ($LinkText) {
        $link = New-CbcButton -Text $LinkText -Style 'LinkButton'
        $link.Tag = $LinkTag
        $link.VerticalAlignment = 'Center'
        if ($OnLink) { $link.Add_Click($OnLink) }
        [System.Windows.Controls.Grid]::SetColumn($link, 2)
        [void]$head.Children.Add($link)
    }
    [void]$stack.Children.Add($head)
    if ($Body) {
        $Body.Margin = New-CbcThickness 0 16 0 0
        [void]$stack.Children.Add($Body)
    }
    $card = New-CbcCard -Child $stack
    $card.Margin = New-CbcThickness 0 0 0 20
    return @{ Card = $card; Link = $link }
}

# ---------- Notification ----------
function Show-CbcToast {
    param([string]$Message, [ValidateSet('success', 'info', 'warn', 'error')][string]$Kind = 'success')
    $ui = $Global:Cbc.UI
    $map = @{
        success = @('IcoCheckCircle', '#4ADE80')
        info    = @('IcoInfo', '#60A5FA')
        warn    = @('IcoAlert', '#FBBF24')
        error   = @('IcoAlert', '#F87171')
    }
    $ui.ToastIcon.Tag = Get-CbcResource $map[$Kind][0]
    $ui.ToastIcon.Foreground = Get-CbcBrush $map[$Kind][1]
    $ui.ToastText.Text = $Message
    $ui.Toast.Visibility = 'Visible'
    if (-not $Global:Cbc.ToastTimer) {
        $timer = New-Object System.Windows.Threading.DispatcherTimer
        $timer.Interval = [TimeSpan]::FromMilliseconds(3000)
        $timer.Add_Tick({
            $Global:Cbc.UI.Toast.Visibility = 'Collapsed'
            $Global:Cbc.ToastTimer.Stop()
        })
        $Global:Cbc.ToastTimer = $timer
    }
    $Global:Cbc.ToastTimer.Stop()
    $Global:Cbc.ToastTimer.Start()
}

# ---------- Fenêtre de dialogue (superposée) ----------
function Show-CbcDialog {
    param(
        [string]$Title,
        [string]$Message = '',
        [string]$Icon = 'IcoSparkle',
        [string]$Gradient = 'AccentGradient',
        [object[]]$Content = @(),
        [string]$PrimaryText = 'Confirmer',
        [scriptblock]$OnPrimary = $null,
        [string]$SecondaryText = 'Annuler',
        [scriptblock]$OnSecondary = $null,
        [switch]$NoSecondary
    )
    $ui = $Global:Cbc.UI
    $ui.DialogTitle.Text = $Title
    $ui.DialogMessage.Text = $Message
    if ($Message) { $ui.DialogMessage.Visibility = 'Visible' } else { $ui.DialogMessage.Visibility = 'Collapsed' }
    $ui.DialogIcon.Tag = Get-CbcResource $Icon
    $ui.DialogIconTile.Background = ConvertTo-CbcBrush $Gradient
    $ui.DialogContent.Children.Clear()
    foreach ($c in @($Content)) {
        if ($c -is [System.Windows.UIElement]) { [void]$ui.DialogContent.Children.Add($c) }
    }
    $ui.DialogPrimary.Content = $PrimaryText
    $ui.DialogSecondary.Content = $SecondaryText
    if ($NoSecondary) { $ui.DialogSecondary.Visibility = 'Collapsed' } else { $ui.DialogSecondary.Visibility = 'Visible' }
    $Global:Cbc.DialogOnPrimary = $OnPrimary
    $Global:Cbc.DialogOnSecondary = $OnSecondary
    $ui.DialogOverlay.Visibility = 'Visible'
}

function Hide-CbcDialog {
    $Global:Cbc.UI.DialogOverlay.Visibility = 'Collapsed'
}

# Liste à puces pour les confirmations (au-delà de 12 : « … et N autres »)
function New-CbcBulletList {
    param([string[]]$Items, [int]$Max = 12)
    $sp = New-Object System.Windows.Controls.StackPanel
    $all = @($Items | Where-Object { $_ })
    $shown = $all | Select-Object -First $Max
    foreach ($it in $shown) {
        $row = New-Object System.Windows.Controls.StackPanel
        $row.Orientation = 'Horizontal'
        $row.Margin = New-CbcThickness 0 3 0 3
        [void]$row.Children.Add((New-CbcIcon -Key 'IcoCheck' -Size 15 -Foreground '#A78BFA'))
        $t = New-CbcText -Text $it -Size 13 -Foreground '#E4E4E7' -Wrap
        $t.Margin = New-CbcThickness 10 0 0 0
        [void]$row.Children.Add($t)
        [void]$sp.Children.Add($row)
    }
    if ($all.Count -gt $Max) {
        $more = New-CbcText -Text ('… et {0} autre(s)' -f ($all.Count - $Max)) -Size 12.5 -Foreground '#8E8E9A'
        $more.Margin = New-CbcThickness 25 4 0 0
        [void]$sp.Children.Add($more)
    }
    return $sp
}

function Open-CbcUrl {
    param([string]$Url)
    if ([string]::IsNullOrWhiteSpace($Url)) { return }
    try { Start-Process $Url }
    catch { Show-CbcToast ("Impossible d'ouvrir : {0}" -f $Url) 'error' }
}
