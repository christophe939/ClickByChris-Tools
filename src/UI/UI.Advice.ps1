# =====================================================================
#  Click by Chris Tools - Conseils pour ce PC (interface)
#  Page Conseils, carte « Résumé de mon PC » de l'accueil, résumé à
#  copier et bilan joint aux demandes d'aide. La logique des conseils
#  est dans src\Engine\Advice.ps1, les textes dans config\conseils.json.
# =====================================================================

function Initialize-CbcAdvicePage {
    $Global:Cbc.Advice = @()
    $Global:Cbc.AdviceTime = $null
    $Global:Cbc.Health = $null
    Update-CbcAdvicePage
    Update-CbcHomeSummary
}

# Recalcule les conseils après une analyse du PC
function Update-CbcAdvice {
    $optim = $null
    try { $optim = Get-CbcCurrentOptim } catch { $optim = $null }
    $Global:Cbc.Advice = @(Get-CbcAdvice -Info $Global:Cbc.SystemInfo -Health $Global:Cbc.Health -Catalog $Global:Cbc.Catalogs.Advice -Optim $optim)
    $Global:Cbc.AdviceTime = Get-Date
    $counts = Get-CbcAdviceCounts -Advice $Global:Cbc.Advice
    Write-CbcLog ('Bilan de santé : {0} à faire vite, {1} conseillé(s), {2} bon(s) à savoir, {3} point(s) OK' -f $counts.urgent, $counts.conseil, $counts.info, $counts.ok) 'OK'
    Update-CbcAdvicePage
    Update-CbcHomeSummary
    try { Update-CbcReadyCard } catch { Write-CbcLog ('Prêt en cas de panne : {0}' -f $_.Exception.Message) 'WARN' }
    try { Update-CbcHardwarePage } catch { Write-CbcLog ('Mon matériel : {0}' -f $_.Exception.Message) 'WARN' }
    try { Update-CbcWelcomeStatus } catch { Write-CbcLog ('Page de bienvenue : {0}' -f $_.Exception.Message) 'WARN' }
}

# « 2 à faire vite », « 1 conseillé », « 9 points OK »…
function Format-CbcAdviceCount {
    param([string]$Level, [int]$Count)
    $words = @{
        urgent  = @('à faire vite', 'à faire vite')
        conseil = @('conseillé', 'conseillés')
        info    = @('bon à savoir', 'bons à savoir')
        unknown = @('non vérifié', 'non vérifiés')
        ok      = @('point OK', 'points OK')
    }
    $pair = $words[$Level]
    if (-not $pair) { $pair = @('point', 'points') }
    if ($Count -gt 1) { return ('{0} {1}' -f $Count, $pair[1]) }
    return ('{0} {1}' -f $Count, $pair[0])
}

function New-CbcAlphaBrush {
    param([string]$Color, [int]$Alpha)
    $c = [System.Windows.Media.ColorConverter]::ConvertFromString($Color)
    return (New-Object System.Windows.Media.SolidColorBrush([System.Windows.Media.Color]::FromArgb($Alpha, $c.R, $c.G, $c.B)))
}

function Get-CbcAdviceActionIcon {
    param([string]$Type)
    switch ($Type) {
        'fix' { return 'IcoSparkle' }
        'ready' { return 'IcoShield' }
        'restore' { return 'IcoRestore' }
        'page' { return 'IcoArrowRight' }
        default { return 'IcoExternal' }
    }
}

# ---------- Page Conseils ----------
function New-CbcAdviceStat {
    param([string]$Level, [int]$Count)
    $lv = Get-CbcAdviceLevelInfo $Level
    $b = New-Object System.Windows.Controls.Border
    $b.CornerRadius = New-Object System.Windows.CornerRadius(14)
    $b.Padding = New-CbcThickness 16 12 16 12
    $b.Margin = New-CbcThickness 0 0 14 0
    $b.BorderThickness = New-Object System.Windows.Thickness(1)
    $b.Background = New-CbcAlphaBrush -Color $lv.Color -Alpha 22
    $b.BorderBrush = New-CbcAlphaBrush -Color $lv.Color -Alpha 80
    $sp = New-Object System.Windows.Controls.StackPanel
    [void]$sp.Children.Add((New-CbcText -Text ([string]$Count) -Size 26 -Weight 'Bold' -Foreground $lv.Color))
    [void]$sp.Children.Add((New-CbcText -Text $lv.Label -Size 12.5 -Foreground 'TextSecondary'))
    $b.Child = $sp
    return $b
}

# Carte d'un conseil : niveau, titre, pourquoi, détail et bouton d'action
function New-CbcAdviceCard {
    param($Item)
    $lv = Get-CbcAdviceLevelInfo ([string]$Item.Level)
    $border = New-Object System.Windows.Controls.Border
    $border.CornerRadius = New-Object System.Windows.CornerRadius(14)
    $border.Background = Get-CbcResource 'CardBg'
    $border.BorderBrush = Get-CbcResource 'CardBorder'
    $border.BorderThickness = New-Object System.Windows.Thickness(1)
    $border.Padding = New-CbcThickness 18 16 18 16
    $border.Margin = New-CbcThickness 0 0 0 12
    $grid = New-Object System.Windows.Controls.Grid
    foreach ($w in @('Auto', '*', 'Auto')) {
        $col = New-Object System.Windows.Controls.ColumnDefinition
        if ($w -eq 'Auto') { $col.Width = [System.Windows.GridLength]::Auto }
        [void]$grid.ColumnDefinitions.Add($col)
    }

    $tile = New-Object System.Windows.Controls.Border
    $tile.Width = 40
    $tile.Height = 40
    $tile.CornerRadius = New-Object System.Windows.CornerRadius(11)
    $tile.Background = New-CbcAlphaBrush -Color $lv.Color -Alpha 40
    $tile.VerticalAlignment = 'Top'
    $glyph = New-CbcIcon -Key $lv.Icon -Size 20 -Foreground $lv.Color
    $glyph.HorizontalAlignment = 'Center'
    $glyph.VerticalAlignment = 'Center'
    $tile.Child = $glyph
    [void]$grid.Children.Add($tile)

    $info = New-Object System.Windows.Controls.StackPanel
    $info.Margin = New-CbcThickness 14 0 14 0
    [System.Windows.Controls.Grid]::SetColumn($info, 1)
    $titleRow = New-Object System.Windows.Controls.WrapPanel
    [void]$titleRow.Children.Add((New-CbcText -Text ([string]$Item.Title) -Size 14.5 -Weight 'Bold'))
    [void]$titleRow.Children.Add((New-CbcBadge -Text $lv.Label -Color $lv.Color))
    [void]$info.Children.Add($titleRow)
    $why = New-CbcText -Text ([string]$Item.Why) -Size 13 -Foreground 'TextSecondary' -Wrap
    $why.Margin = New-CbcThickness 0 5 0 0
    $why.LineHeight = 19
    [void]$info.Children.Add($why)
    if ($Item.Detail) {
        $detail = New-CbcText -Text ([string]$Item.Detail) -Size 12 -Foreground 'TextMuted' -Wrap
        $detail.Margin = New-CbcThickness 0 5 0 0
        [void]$info.Children.Add($detail)
    }
    [void]$grid.Children.Add($info)

    $action = $Item.Action
    $label = [string](Get-CbcProp $action 'label' '')
    if ($label) {
        $btn = New-CbcButton -Text $label -Style 'PillButton' -Icon (Get-CbcAdviceActionIcon ([string](Get-CbcProp $action 'type' ''))) -IconSize 13
        $btn.Tag = $Item
        $btn.VerticalAlignment = 'Center'
        [System.Windows.Controls.Grid]::SetColumn($btn, 2)
        $btn.Add_Click({ Invoke-CbcAdviceAction $this.Tag })
        [void]$grid.Children.Add($btn)
    }
    $border.Child = $grid
    return $border
}

# Ligne compacte (ce qui va bien, non vérifié)
function New-CbcAdviceOkRow {
    param($Item)
    $lv = Get-CbcAdviceLevelInfo ([string]$Item.Level)
    $border = New-Object System.Windows.Controls.Border
    $border.CornerRadius = New-Object System.Windows.CornerRadius(12)
    $border.Background = Get-CbcBrush '#08FFFFFF'
    $border.BorderBrush = Get-CbcBrush '#12FFFFFF'
    $border.BorderThickness = New-Object System.Windows.Thickness(1)
    $border.Padding = New-CbcThickness 14 10 14 10
    $border.Margin = New-CbcThickness 0 0 12 10
    $grid = New-Object System.Windows.Controls.Grid
    $c0 = New-Object System.Windows.Controls.ColumnDefinition
    $c0.Width = [System.Windows.GridLength]::Auto
    $c1 = New-Object System.Windows.Controls.ColumnDefinition
    [void]$grid.ColumnDefinitions.Add($c0)
    [void]$grid.ColumnDefinitions.Add($c1)
    $glyph = New-CbcIcon -Key $lv.Icon -Size 17 -Foreground $lv.Color
    $glyph.VerticalAlignment = 'Top'
    $glyph.Margin = New-CbcThickness 0 1 0 0
    [void]$grid.Children.Add($glyph)
    $sp = New-Object System.Windows.Controls.StackPanel
    $sp.Margin = New-CbcThickness 11 0 0 0
    [System.Windows.Controls.Grid]::SetColumn($sp, 1)
    [void]$sp.Children.Add((New-CbcText -Text ([string]$Item.Title) -Size 13 -Weight 'SemiBold'))
    $text = New-CbcText -Text ([string]$Item.Why) -Size 12 -Foreground 'TextSecondary' -Wrap
    $text.Margin = New-CbcThickness 0 2 0 0
    [void]$sp.Children.Add($text)
    [void]$grid.Children.Add($sp)
    $border.Child = $grid
    return $border
}

function Update-CbcAdvicePage {
    $ui = $Global:Cbc.UI
    $items = @($Global:Cbc.Advice)
    $ui.AdviceStats.Children.Clear()
    $ui.AdviceList.Children.Clear()
    $ui.AdviceOk.Children.Clear()
    $ui.AdviceUnknown.Children.Clear()
    $sections = @('AdviceStats', 'AdviceListTitle', 'AdviceList', 'AdviceOkTitle', 'AdviceOk', 'AdviceUnknownTitle', 'AdviceUnknown')
    if ($items.Count -eq 0) {
        foreach ($name in $sections) { $ui[$name].Visibility = 'Collapsed' }
        $ui.AdviceWaiting.Visibility = 'Visible'
        if ($Global:Cbc.AdviceTime) { $ui.AdviceWaitingText.Text = "Le bilan n'a pas pu être établi. Cliquez sur « Réanalyser » pour réessayer." }
        else { $ui.AdviceWaitingText.Text = "Analyse du PC en cours… Les conseils s'afficheront ici dans quelques secondes." }
        $ui.AdviceSubtitle.Text = 'Bilan de santé et recommandations, avec le pourquoi'
        return
    }
    $ui.AdviceWaiting.Visibility = 'Collapsed'
    $counts = Get-CbcAdviceCounts -Advice $items
    foreach ($level in @('urgent', 'conseil', 'info', 'ok')) {
        [void]$ui.AdviceStats.Children.Add((New-CbcAdviceStat -Level $level -Count ([int]$counts[$level])))
    }
    $problems = @($items | Where-Object { $_.Rank -le 2 })
    foreach ($a in $problems) { [void]$ui.AdviceList.Children.Add((New-CbcAdviceCard -Item $a)) }
    if ($problems.Count -eq 0) {
        [void]$ui.AdviceList.Children.Add((New-CbcNote -Text 'Aucun problème détecté : ce PC est en bonne santé.' -Color '#34D399' -Icon 'IcoCheckCircle'))
    }
    $ok = @($items | Where-Object { $_.Level -eq 'ok' })
    foreach ($a in $ok) { [void]$ui.AdviceOk.Children.Add((New-CbcAdviceOkRow -Item $a)) }
    $unknown = @($items | Where-Object { $_.Level -eq 'unknown' })
    foreach ($a in $unknown) { [void]$ui.AdviceUnknown.Children.Add((New-CbcAdviceOkRow -Item $a)) }
    foreach ($name in @('AdviceStats', 'AdviceListTitle', 'AdviceList')) { $ui[$name].Visibility = 'Visible' }
    $okVisibility = 'Collapsed'
    if ($ok.Count -gt 0) { $okVisibility = 'Visible' }
    $ui.AdviceOkTitle.Visibility = $okVisibility
    $ui.AdviceOk.Visibility = $okVisibility
    $unknownVisibility = 'Collapsed'
    if ($unknown.Count -gt 0) { $unknownVisibility = 'Visible' }
    $ui.AdviceUnknownTitle.Visibility = $unknownVisibility
    $ui.AdviceUnknown.Visibility = $unknownVisibility
    $i = $Global:Cbc.SystemInfo
    $what = Join-CbcParts -Parts @([string](Get-CbcProp $i 'PcType' ''), [string](Get-CbcProp $i 'OsName' ''))
    $ui.AdviceSubtitle.Text = ('{0} · analysé le {1}' -f $what, $Global:Cbc.AdviceTime.ToString('dd/MM/yyyy à HH:mm'))
}

# ---------- Carte « Résumé de mon PC » (accueil) ----------
function New-CbcSpecLine {
    param([string]$Label, [string]$Value)
    $grid = New-Object System.Windows.Controls.Grid
    $grid.Margin = New-CbcThickness 0 0 0 7
    $c0 = New-Object System.Windows.Controls.ColumnDefinition
    $c0.Width = New-Object System.Windows.GridLength(122)
    $c1 = New-Object System.Windows.Controls.ColumnDefinition
    [void]$grid.ColumnDefinitions.Add($c0)
    [void]$grid.ColumnDefinitions.Add($c1)
    [void]$grid.Children.Add((New-CbcText -Text $Label -Size 12.5 -Foreground 'TextMuted'))
    $shown = $Value
    if (-not $shown) { $shown = 'Inconnu' }
    $v = New-CbcText -Text $shown -Size 13 -Weight 'SemiBold' -Trim
    $v.ToolTip = $shown
    [System.Windows.Controls.Grid]::SetColumn($v, 1)
    [void]$grid.Children.Add($v)
    return $grid
}

function New-CbcAdviceChip {
    param([string]$Level, [int]$Count)
    $lv = Get-CbcAdviceLevelInfo $Level
    $b = New-Object System.Windows.Controls.Border
    $b.CornerRadius = New-Object System.Windows.CornerRadius(9)
    $b.Padding = New-CbcThickness 10 3 10 4
    $b.Margin = New-CbcThickness 0 0 8 6
    $b.BorderThickness = New-Object System.Windows.Thickness(1)
    $b.Background = New-CbcAlphaBrush -Color $lv.Color -Alpha 30
    $b.BorderBrush = New-CbcAlphaBrush -Color $lv.Color -Alpha 90
    $b.Child = New-CbcText -Text (Format-CbcAdviceCount -Level $Level -Count $Count) -Size 12 -Weight 'SemiBold' -Foreground $lv.Color
    return $b
}

# Un des conseils les plus importants, sur l'accueil (clic : page Conseils)
function New-CbcAdviceMiniRow {
    param($Item)
    $lv = Get-CbcAdviceLevelInfo ([string]$Item.Level)
    $row = New-Object System.Windows.Controls.Border
    $row.CornerRadius = New-Object System.Windows.CornerRadius(10)
    $row.Background = New-CbcAlphaBrush -Color $lv.Color -Alpha 20
    $row.Padding = New-CbcThickness 12 8 12 9
    $row.Margin = New-CbcThickness 0 6 0 0
    $row.Cursor = [System.Windows.Input.Cursors]::Hand
    $row.ToolTip = [string]$Item.Why
    $grid = New-Object System.Windows.Controls.Grid
    $c0 = New-Object System.Windows.Controls.ColumnDefinition
    $c0.Width = [System.Windows.GridLength]::Auto
    $c1 = New-Object System.Windows.Controls.ColumnDefinition
    [void]$grid.ColumnDefinitions.Add($c0)
    [void]$grid.ColumnDefinitions.Add($c1)
    $dot = New-Object System.Windows.Shapes.Ellipse
    $dot.Width = 9
    $dot.Height = 9
    $dot.Fill = Get-CbcBrush $lv.Color
    $dot.VerticalAlignment = 'Top'
    $dot.Margin = New-CbcThickness 0 6 0 0
    [void]$grid.Children.Add($dot)
    $sp = New-Object System.Windows.Controls.StackPanel
    $sp.Margin = New-CbcThickness 10 0 0 0
    [System.Windows.Controls.Grid]::SetColumn($sp, 1)
    [void]$sp.Children.Add((New-CbcText -Text ([string]$Item.Title) -Size 13.5 -Weight 'SemiBold' -Trim))
    $sub = [string]$Item.Fact
    if (-not $sub) { $sub = [string]$Item.Why }
    [void]$sp.Children.Add((New-CbcText -Text $sub -Size 12 -Foreground 'TextSecondary' -Trim))
    [void]$grid.Children.Add($sp)
    $row.Child = $grid
    $row.Add_MouseLeftButtonUp({ Show-CbcPage 'Advice' })
    return $row
}

function Update-CbcHomeSummary {
    $ui = $Global:Cbc.UI
    $i = $Global:Cbc.SystemInfo
    $ui.HomeSummarySpecs.Children.Clear()
    $ui.HomeSummaryCounts.Children.Clear()
    $ui.HomeSummaryAdvice.Children.Clear()
    $ready = ($null -ne $i)
    $ui.HomeSummaryCopy.IsEnabled = $ready
    $ui.HomeSummarySend.IsEnabled = $ready
    if (-not $ready) {
        $ui.HomeSummaryTypeBadge.Visibility = 'Collapsed'
        if ($Global:Cbc.AdviceTime) { $ui.HomeSummarySubtitle.Text = "L'analyse du PC n'a pas abouti : relancez-la depuis la page Conseils." }
        else { $ui.HomeSummarySubtitle.Text = 'Analyse du PC en cours…' }
        [void]$ui.HomeSummaryAdvice.Children.Add((New-CbcText -Text "Les conseils s'afficheront à la fin de l'analyse." -Size 12.5 -Foreground 'TextMuted' -Wrap))
        return
    }

    # Type de PC (portable en violet, fixe en bleu)
    $typeColor = '#60A5FA'
    if ($i.IsLaptop) { $typeColor = '#A78BFA' }
    $ui.HomeSummaryType.Text = [string]$i.PcType
    $ui.HomeSummaryType.Foreground = Get-CbcBrush $typeColor
    $ui.HomeSummaryTypeBadge.Background = New-CbcAlphaBrush -Color $typeColor -Alpha 36
    $ui.HomeSummaryTypeBadge.BorderBrush = New-CbcAlphaBrush -Color $typeColor -Alpha 115
    $ui.HomeSummaryTypeBadge.Visibility = 'Visible'
    $device = ('{0} {1}' -f $i.Manufacturer, $i.Model).Trim()
    $stamp = ''
    if ($Global:Cbc.AdviceTime) { $stamp = 'analysé le {0}' -f $Global:Cbc.AdviceTime.ToString('dd/MM/yyyy à HH:mm') }
    $ui.HomeSummarySubtitle.Text = Join-CbcParts -Parts @($device, $stamp)

    $storageKind = [string]$i.StorageDetail -replace '^[A-Za-z]:\s*·?\s*', ''
    $specs = @(
        @('Système', (Join-CbcParts -Parts @([string]$i.OsName, [string]$i.OsDisplayVersion))),
        @('Processeur', [string]$i.Cpu),
        @('Mémoire', (Join-CbcParts -Parts @([string]$i.Ram, [string]$i.RamDetail))),
        @('Carte graphique', [string]$i.Gpu),
        @(('Stockage ({0})' -f $env:SystemDrive), (Join-CbcParts -Parts @([string]$i.Storage, $storageKind))),
        @('Dernier entretien', (Get-CbcCarnetHomeText))
    )
    foreach ($s in $specs) { [void]$ui.HomeSummarySpecs.Children.Add((New-CbcSpecLine -Label $s[0] -Value $s[1])) }

    $items = @($Global:Cbc.Advice)
    if ($items.Count -eq 0) {
        [void]$ui.HomeSummaryAdvice.Children.Add((New-CbcText -Text 'Bilan de santé indisponible : relancez l''analyse depuis la page Conseils.' -Size 12.5 -Foreground 'TextMuted' -Wrap))
        return
    }
    $counts = Get-CbcAdviceCounts -Advice $items
    foreach ($level in @('urgent', 'conseil', 'info', 'ok')) {
        $n = [int]$counts[$level]
        if ($n -eq 0 -and $level -ne 'ok') { continue }
        [void]$ui.HomeSummaryCounts.Children.Add((New-CbcAdviceChip -Level $level -Count $n))
    }
    $problems = @($items | Where-Object { $_.Rank -le 2 })
    if ($problems.Count -eq 0) {
        [void]$ui.HomeSummaryAdvice.Children.Add((New-CbcNote -Text 'Aucun problème détecté : ce PC est en bonne santé.' -Color '#34D399' -Icon 'IcoCheckCircle'))
        return
    }
    foreach ($a in @($problems | Select-Object -First 3)) { [void]$ui.HomeSummaryAdvice.Children.Add((New-CbcAdviceMiniRow -Item $a)) }
    if ($problems.Count -gt 3) {
        $more = New-CbcText -Text ('… et {0} autre(s) dans la page Conseils' -f ($problems.Count - 3)) -Size 12 -Foreground 'TextMuted'
        $more.Margin = New-CbcThickness 2 6 0 0
        [void]$ui.HomeSummaryAdvice.Children.Add($more)
    }
}

# ---------- Actions ----------
function Invoke-CbcAdviceAction {
    param($Item)
    $action = $Item.Action
    if (-not $action) { return }
    $type = [string](Get-CbcProp $action 'type' '')
    $target = [string](Get-CbcProp $action 'target' '')
    switch ($type) {
        'fix' {
            $fix = @($Global:Cbc.Catalogs.Troubleshoot.fixes) | Where-Object { [string]$_.id -eq $target } | Select-Object -First 1
            if ($fix) { Invoke-CbcRunFix $fix } else { Show-CbcToast 'Réparation introuvable dans cette version' 'error' }
        }
        'ready' { Invoke-CbcReadyAction $target }
        'restore' { Invoke-CbcRestorePoint }
        'page' { if ($Global:Cbc.PageNames -contains $target) { Show-CbcPage $target } }
        'url' { if ($target -like 'https://*') { Open-CbcUrl $target } }
        'settings' { if ($target -like 'ms-settings:*') { Open-CbcUrl $target } }
        'run' {
            if ($target -match '^[a-z0-9]+\.(msc|cpl|exe)$') {
                try { Start-Process -FilePath $target -ErrorAction Stop }
                catch { Show-CbcToast ('Impossible d''ouvrir {0}' -f $target) 'error' }
            }
        }
    }
}

# Résumé texte (copie) : jamais le nom du PC ni le nom d'utilisateur
function Format-CbcPcSummaryText {
    $i = $Global:Cbc.SystemInfo
    if (-not $i) { return '' }
    $lines = New-Object System.Collections.Generic.List[string]
    $stamp = Get-Date
    if ($Global:Cbc.AdviceTime) { $stamp = $Global:Cbc.AdviceTime }
    [void]$lines.Add(('Résumé du PC - {0} {1} - {2}' -f $Global:Cbc.Settings.app.name, $Global:Cbc.Settings.app.version, $stamp.ToString('dd/MM/yyyy à HH:mm')))
    [void]$lines.Add('')
    [void]$lines.Add(('Type : {0}' -f $i.PcType))
    [void]$lines.Add(('Appareil : {0}' -f (('{0} {1}' -f $i.Manufacturer, $i.Model).Trim())))
    [void]$lines.Add(('Windows : {0}' -f (Join-CbcParts -Parts @($i.OsName, $i.OsVersion))))
    [void]$lines.Add(('Processeur : {0}' -f $i.Cpu))
    [void]$lines.Add(('Mémoire : {0}' -f (Join-CbcParts -Parts @($i.Ram, $i.RamDetail))))
    [void]$lines.Add(('Carte graphique : {0}' -f (Join-CbcParts -Parts @($i.Gpu, $i.GpuDetail))))
    [void]$lines.Add(('Stockage : {0}' -f (Join-CbcParts -Parts @($i.Storage, $i.StorageDetail))))
    try { [void]$lines.Add(('Dernier entretien : {0}' -f (Get-CbcCarnetHomeText))) } catch { }
    $items = @($Global:Cbc.Advice)
    if ($items.Count -gt 0) {
        $counts = Get-CbcAdviceCounts -Advice $items
        $summary = @(
            (Format-CbcAdviceCount -Level 'urgent' -Count $counts.urgent),
            (Format-CbcAdviceCount -Level 'conseil' -Count $counts.conseil),
            (Format-CbcAdviceCount -Level 'info' -Count $counts.info),
            (Format-CbcAdviceCount -Level 'ok' -Count $counts.ok)
        )
        [void]$lines.Add('')
        [void]$lines.Add(('Bilan : {0}' -f ($summary -join ', ')))
        foreach ($a in @($items | Where-Object { $_.Rank -le 2 })) {
            $lv = Get-CbcAdviceLevelInfo ([string]$a.Level)
            [void]$lines.Add(('{0} {1} : {2}' -f $lv.Emoji, $a.Title, $a.Why))
        }
        $okNames = @($items | Where-Object { $_.Level -eq 'ok' } | ForEach-Object { [string]$_.Title })
        if ($okNames.Count -gt 0) { [void]$lines.Add(('✅ Ce qui va bien : {0}' -f ($okNames -join ', '))) }
    }
    return (Hide-CbcPersonalText ($lines -join "`r`n"))
}

function Copy-CbcPcSummary {
    $text = Format-CbcPcSummaryText
    if (-not $text) { Show-CbcToast "L'analyse du PC n'est pas encore terminée" 'warn'; return }
    try {
        [System.Windows.Clipboard]::SetText($text)
        Show-CbcToast 'Résumé du PC copié'
    }
    catch { Show-CbcToast 'Copie impossible' 'error' }
}

# Lignes courtes du bilan pour la demande d'aide : problèmes seulement, sans nom
function Get-CbcAdviceTicketLines {
    $lines = New-Object System.Collections.Generic.List[string]
    $items = @($Global:Cbc.Advice)
    if ($items.Count -eq 0) { return $lines.ToArray() }
    foreach ($a in $items) {
        if ($a.Rank -gt 2) { continue }
        $lv = Get-CbcAdviceLevelInfo ([string]$a.Level)
        $line = '{0} {1}' -f $lv.Emoji, $a.Title
        if ($a.Fact) { $line = '{0} — {1}' -f $line, $a.Fact }
        [void]$lines.Add((Hide-CbcPersonalText $line))
        if ($lines.Count -ge 10) { break }
    }
    if ($lines.Count -eq 0) { [void]$lines.Add('✅ Le bilan de santé ne signale aucun problème') }
    return $lines.ToArray()
}

# « Envoyer à Click by Chris » : demande d'aide avec le résumé du PC joint
function Open-CbcSupportWithSummary {
    Show-CbcPage 'Contact'
    $Global:Cbc.UI.TicketAttach.IsChecked = $true
    [void]$Global:Cbc.Window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Input, [Action]{
            [void]$Global:Cbc.UI.TicketMessage.BringIntoView()
            [void]$Global:Cbc.UI.TicketMessage.Focus()
        })
    Show-CbcToast 'Décrivez votre problème : le résumé du PC sera joint à la demande'
}
