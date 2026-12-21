# =====================================================================
#  Click by Chris Tools - Page « Après une panne » (interface)
#  Pourquoi mon PC a planté ?, mises à jour de Windows (historique,
#  pause, désinstallation de la dernière), et ce qu'il faut vérifier
#  après une réparation. Moteur : src\Engine\Crash.ps1 et Updates.ps1 ;
#  textes et codes d'écran bleu : config\plantages.json.
# =====================================================================

$Global:CbcScripts.CrashScan = @'
param($Catalog)
Set-CbcProgress 3 'Historique des mises à jour…'
$history = @(Get-CbcUpdateHistory)
$CbcSync.Data.UpdateHistory = $history
$CbcSync.Data.CrashReport = Get-CbcCrashReport -Catalog $Catalog -Updates $history
$CbcSync.Data.UpdatesPause = Get-CbcUpdatesPause
Set-CbcProgress 100 'Analyse terminée'
'@

$Global:CbcScripts.UpdatesPause = @'
param($Days)
Set-CbcUpdatesPause -Days $Days
'@

$Global:CbcScripts.UpdatesResume = @'
Clear-CbcUpdatesPause
'@

$Global:CbcScripts.FindLastUpdate = @'
param($History)
$CbcSync.Data.LastUpdate = $null
try { $CbcSync.Data.LastUpdate = Get-CbcLastCumulativeUpdate -History $History }
catch { Write-CbcLog ('Recherche de la dernière mise à jour : {0}' -f $_.Exception.Message) 'WARN' }
'@

$Global:CbcScripts.RemoveUpdate = @'
param($PackageName, $Label, $Pause)
Remove-CbcLastUpdate -PackageName $PackageName -Label $Label -Pause ([bool]$Pause)
'@

# Couleurs des événements
function Get-CbcCrashKindColor {
    param([string]$Kind)
    switch ($Kind) {
        'bsod' { return '#F87171' }
        'whea' { return '#F87171' }
        'disk' { return '#F87171' }
        'power' { return '#FBBF24' }
        'update' { return '#FBBF24' }
        'gpu' { return '#A78BFA' }
    }
    return '#60A5FA'
}

# ---------- Construction de la page ----------
function Initialize-CbcCrashPage {
    $ui = $Global:Cbc.UI
    $cfg = $Global:Cbc.Catalogs.Crash
    $Global:Cbc.CrashUi = @{}
    $Global:Cbc.CrashReport = $null
    $Global:Cbc.CrashScanned = $false
    $Global:Cbc.UpdateHistory = @()
    $Global:Cbc.UpdatesPause = $null
    $Global:Cbc.DynamicButtons['Crash'] = New-Object System.Collections.ArrayList
    $Global:Cbc.DynamicButtons['CrashView'] = New-Object System.Collections.ArrayList
    $ui.CrashSections.Children.Clear()
    $cu = $Global:Cbc.CrashUi

    # 1. Pourquoi mon PC a planté ?
    $body = New-Object System.Windows.Controls.StackPanel
    $status = New-CbcText -Text "L'analyse se lance à l'ouverture de la page." -Size 12.5 -Foreground 'TextMuted' -Wrap
    [void]$body.Children.Add($status)
    $cu.Status = $status
    $verdict = New-Object System.Windows.Controls.StackPanel
    $verdict.Margin = New-CbcThickness 0 8 0 0
    [void]$body.Children.Add($verdict)
    $cu.Verdict = $verdict
    $chips = New-Object System.Windows.Controls.WrapPanel
    $chips.Margin = New-CbcThickness 0 14 0 4
    [void]$body.Children.Add($chips)
    $cu.Chips = $chips
    $list = New-Object System.Windows.Controls.StackPanel
    $list.Margin = New-CbcThickness 0 6 0 0
    [void]$body.Children.Add($list)
    $cu.List = $list
    $card = New-CbcCategoryCard -Title 'Pourquoi mon PC a planté ?' -Icon 'IcoActivity' -Gradient 'GradRed' -Body $body
    [void]$ui.CrashSections.Children.Add($card.Card)

    # 2. Mises à jour de Windows
    $body = New-Object System.Windows.Controls.StackPanel
    $state = New-CbcText -Text '' -Size 13.5 -Weight 'SemiBold' -Wrap
    [void]$body.Children.Add($state)
    $cu.UpdState = $state
    $hint = New-CbcText -Text "Si les problèmes ont commencé juste après une mise à jour : désinstallez-la, puis mettez les mises à jour en pause une semaine, le temps que Microsoft la corrige." -Size 12.5 -Foreground '#A1A1AA' -Wrap
    $hint.Margin = New-CbcThickness 0 6 0 12
    [void]$body.Children.Add($hint)
    $buttons = New-Object System.Windows.Controls.WrapPanel
    $pause = New-CbcButton -Text 'Mettre en pause 7 jours' -Style 'PillButton' -Icon 'IcoClock' -IconSize 13
    $pause.Add_Click({ Invoke-CbcUpdatesPause })
    $resume = New-CbcButton -Text 'Reprendre les mises à jour' -Style 'PillButton' -Icon 'IcoPlay' -IconSize 13
    $resume.Add_Click({ Invoke-CbcUpdatesResume })
    $resume.Visibility = 'Collapsed'
    $remove = New-CbcButton -Text 'Désinstaller la dernière mise à jour…' -Style 'PillButton' -Icon 'IcoUndo' -IconSize 13
    $remove.Add_Click({ Invoke-CbcRemoveLastUpdate })
    $open = New-CbcButton -Text 'Ouvrir Windows Update' -Style 'PillButton' -Icon 'IcoExternal' -IconSize 13
    $open.Add_Click({ Open-CbcUrl 'ms-settings:windowsupdate' })
    $historyBtn = New-CbcButton -Text 'Historique dans Windows' -Style 'PillButton' -Icon 'IcoExternal' -IconSize 13
    $historyBtn.Add_Click({ Open-CbcUrl 'ms-settings:windowsupdate-history' })
    foreach ($b in @($pause, $resume, $remove, $open, $historyBtn)) {
        $b.Margin = New-CbcThickness 0 0 8 8
        [void]$buttons.Children.Add($b)
    }
    foreach ($b in @($pause, $resume, $remove)) { [void]$Global:Cbc.DynamicButtons['Crash'].Add($b) }
    $cu.Pause = $pause
    $cu.Resume = $resume
    [void]$body.Children.Add($buttons)
    $histTitle = New-CbcText -Text 'Dernières mises à jour' -Size 13.5 -Weight 'SemiBold'
    $histTitle.Margin = New-CbcThickness 0 12 0 6
    [void]$body.Children.Add($histTitle)
    $history = New-Object System.Windows.Controls.StackPanel
    [void]$body.Children.Add($history)
    $cu.History = $history
    $card = New-CbcCategoryCard -Title 'Mises à jour de Windows' -Icon 'IcoDownload' -Gradient 'GradBlue' -Body $body
    [void]$ui.CrashSections.Children.Add($card.Card)

    # 3. Après une réparation : à vérifier
    $body = New-Object System.Windows.Controls.StackPanel
    $intro = New-CbcText -Text 'Une fois le PC réparé, cochez au fur et à mesure : rien ne se lance tout seul.' -Size 12.5 -Foreground '#A1A1AA' -Wrap
    $intro.Margin = New-CbcThickness 0 0 0 12
    [void]$body.Children.Add($intro)
    foreach ($step in @(Get-CbcProp $cfg 'afterRepair' @())) { [void]$body.Children.Add((New-CbcAfterRepairRow -Step $step)) }
    $card = New-CbcCategoryCard -Title 'Après une réparation : à vérifier' -Icon 'IcoCheckCircle' -Gradient 'GradGreen' -Body $body
    [void]$ui.CrashSections.Children.Add($card.Card)

    Update-CbcUpdatesView
}

# Ligne de la liste « à vérifier » : case à cocher et bouton facultatif
function New-CbcAfterRepairRow {
    param($Step)
    $grid = New-Object System.Windows.Controls.Grid
    $grid.Margin = New-CbcThickness 0 0 0 10
    $c0 = New-Object System.Windows.Controls.ColumnDefinition
    $c1 = New-Object System.Windows.Controls.ColumnDefinition
    $c1.Width = [System.Windows.GridLength]::Auto
    [void]$grid.ColumnDefinitions.Add($c0)
    [void]$grid.ColumnDefinitions.Add($c1)
    $cb = New-CbcCheckRow -Text ([string]$Step.text) -SubText ([string](Get-CbcProp $Step 'sub' ''))
    [void]$grid.Children.Add($cb)
    $action = Get-CbcProp $Step 'action' $null
    $label = [string](Get-CbcProp $action 'label' '')
    if ($label) {
        $btn = New-CbcButton -Text $label -Style 'PillButton' -Icon (Get-CbcAdviceActionIcon ([string](Get-CbcProp $action 'type' ''))) -IconSize 13
        $btn.Tag = [pscustomobject]@{ Action = $action }
        $btn.VerticalAlignment = 'Center'
        $btn.Margin = New-CbcThickness 12 0 0 0
        $btn.Add_Click({ Invoke-CbcAdviceAction $this.Tag })
        [System.Windows.Controls.Grid]::SetColumn($btn, 1)
        [void]$grid.Children.Add($btn)
    }
    return $grid
}

# ---------- Analyse ----------
function Invoke-CbcCrashScan {
    param([switch]$Auto)
    $cu = $Global:Cbc.CrashUi
    if ($Global:CbcSync.Busy) {
        if ($cu) { $cu.Status.Text = 'Une autre opération est en cours : cliquez sur « Analyser à nouveau » quand elle sera terminée.' }
        if (-not $Auto) { Show-CbcToast 'Une opération est déjà en cours, patientez…' 'warn' }
        return
    }
    $Global:Cbc.CrashScanned = $true
    $days = [int](Get-CbcProp $Global:Cbc.Catalogs.Crash 'days' 30)
    if ($cu) { $cu.Status.Text = ('Lecture des journaux de Windows ({0} derniers jours)…' -f $days) }
    $Global:CbcSync.Data.CrashReport = $null
    Start-CbcTask -Title 'Pourquoi mon PC a planté ?' -Script $Global:CbcScripts.CrashScan -Arguments @{ Catalog = $Global:Cbc.Catalogs.Crash } -Silent `
        -OnComplete { Receive-CbcCrashScan }
}

function Receive-CbcCrashScan {
    $Global:Cbc.CrashReport = $Global:CbcSync.Data.CrashReport
    $Global:Cbc.UpdateHistory = @($Global:CbcSync.Data.UpdateHistory)
    if (-not $Global:Cbc.Demo) {
        $Global:Cbc.UpdatesPause = $Global:CbcSync.Data.UpdatesPause
        if ($Global:Cbc.Health) { $Global:Cbc.Health.UpdatesPausedUntil = $Global:Cbc.UpdatesPause }
    }
    Update-CbcCrashView
    Update-CbcUpdatesView
}

# Pastille « 3 écrans bleus »
function New-CbcCrashChip {
    param([string]$Text, [string]$Color)
    $b = New-Object System.Windows.Controls.Border
    $b.CornerRadius = New-Object System.Windows.CornerRadius(9)
    $b.Padding = New-CbcThickness 10 3 10 4
    $b.Margin = New-CbcThickness 0 0 8 8
    $b.BorderThickness = New-Object System.Windows.Thickness(1)
    $b.Background = New-CbcAlphaBrush -Color $Color -Alpha 30
    $b.BorderBrush = New-CbcAlphaBrush -Color $Color -Alpha 90
    $b.Child = New-CbcText -Text $Text -Size 12 -Weight 'SemiBold' -Foreground $Color
    return $b
}

# Cause (la plus probable en grand, les autres plus discrètes)
function New-CbcCauseCard {
    param($Cause, [switch]$Main)
    $color = '#FBBF24'
    if ($Main) { $color = '#F87171' }
    if (@('application', 'maj') -contains [string]$Cause.Category) { $color = '#60A5FA' }
    $border = New-Object System.Windows.Controls.Border
    $border.CornerRadius = New-Object System.Windows.CornerRadius(12)
    $border.Background = New-CbcAlphaBrush -Color $color -Alpha 22
    $border.BorderBrush = New-CbcAlphaBrush -Color $color -Alpha 90
    $border.BorderThickness = New-Object System.Windows.Thickness(1)
    $border.Padding = New-CbcThickness 16 12 16 12
    $border.Margin = New-CbcThickness 0 0 0 10
    $grid = New-Object System.Windows.Controls.Grid
    $c0 = New-Object System.Windows.Controls.ColumnDefinition
    $c1 = New-Object System.Windows.Controls.ColumnDefinition
    $c1.Width = [System.Windows.GridLength]::Auto
    [void]$grid.ColumnDefinitions.Add($c0)
    [void]$grid.ColumnDefinitions.Add($c1)
    $sp = New-Object System.Windows.Controls.StackPanel
    $prefix = 'Autre piste'
    if ($Main) { $prefix = 'Cause la plus probable' }
    $title = '{0} : {1}' -f $prefix, [string]$Cause.Title
    if ([int]$Cause.Count -gt 0) { $title = '{0} ({1} événement(s))' -f $title, $Cause.Count }
    $size = 13.5
    if ($Main) { $size = 15 }
    [void]$sp.Children.Add((New-CbcText -Text $title -Size $size -Weight 'Bold' -Foreground $color -Wrap))
    $advice = New-CbcText -Text ([string]$Cause.Advice) -Size 12.5 -Foreground '#E4E4E7' -Wrap
    $advice.Margin = New-CbcThickness 0 4 0 0
    [void]$sp.Children.Add($advice)
    [void]$grid.Children.Add($sp)
    $action = $Cause.Action
    $label = [string](Get-CbcProp $action 'label' '')
    if ($label) {
        $btn = New-CbcButton -Text $label -Style 'PillButton' -Icon (Get-CbcAdviceActionIcon ([string](Get-CbcProp $action 'type' ''))) -IconSize 13
        $btn.Tag = [pscustomobject]@{ Action = $action }
        $btn.VerticalAlignment = 'Center'
        $btn.Margin = New-CbcThickness 14 0 0 0
        $btn.IsEnabled = (-not [bool]$Global:CbcSync.Busy)
        $btn.Add_Click({ Invoke-CbcAdviceAction $this.Tag })
        [void]$Global:Cbc.DynamicButtons['CrashView'].Add($btn)
        [System.Windows.Controls.Grid]::SetColumn($btn, 1)
        [void]$grid.Children.Add($btn)
    }
    $border.Child = $grid
    return $border
}

# « Les plantages ont commencé juste après la mise à jour du … »
function New-CbcUpdateLinkNote {
    param($Link)
    $hours = [int][Math]::Max(1, [Math]::Round(($Link.FirstCrash - $Link.UpdateDate).TotalHours))
    $name = [string]$Link.UpdateTitle
    if ($name.Length -gt 90) { $name = '{0}…' -f $name.Substring(0, 89) }
    $firstDay = $Link.FirstCrash.ToString('dd/MM/yyyy')
    $updateDay = $Link.UpdateDate.ToString('dd/MM/yyyy')
    $text = 'Les plantages ont commencé le {0}, {1} heure(s) après la mise à jour du {2} ({3}). Elle en est peut-être la cause : désinstallez-la, puis mettez les mises à jour en pause une semaine.' -f $firstDay, $hours, $updateDay, $name
    $border = New-Object System.Windows.Controls.Border
    $border.CornerRadius = New-Object System.Windows.CornerRadius(12)
    $border.Background = New-CbcAlphaBrush -Color '#FBBF24' -Alpha 26
    $border.BorderBrush = New-CbcAlphaBrush -Color '#FBBF24' -Alpha 100
    $border.BorderThickness = New-Object System.Windows.Thickness(1)
    $border.Padding = New-CbcThickness 16 12 16 12
    $border.Margin = New-CbcThickness 0 0 0 10
    $sp = New-Object System.Windows.Controls.StackPanel
    [void]$sp.Children.Add((New-CbcText -Text 'Une mise à jour juste avant les plantages' -Size 14 -Weight 'Bold' -Foreground '#FBBF24'))
    $t = New-CbcText -Text $text -Size 12.5 -Foreground '#E4E4E7' -Wrap
    $t.Margin = New-CbcThickness 0 4 0 10
    [void]$sp.Children.Add($t)
    $row = New-Object System.Windows.Controls.WrapPanel
    $remove = New-CbcButton -Text 'Désinstaller la dernière mise à jour…' -Style 'PillButton' -Icon 'IcoUndo' -IconSize 13
    $remove.Add_Click({ Invoke-CbcRemoveLastUpdate })
    $pause = New-CbcButton -Text 'Mettre en pause 7 jours' -Style 'PillButton' -Icon 'IcoClock' -IconSize 13
    $pause.Add_Click({ Invoke-CbcUpdatesPause })
    foreach ($b in @($remove, $pause)) {
        $b.Margin = New-CbcThickness 0 0 8 0
        $b.IsEnabled = (-not [bool]$Global:CbcSync.Busy)
        [void]$Global:Cbc.DynamicButtons['CrashView'].Add($b)
        [void]$row.Children.Add($b)
    }
    [void]$sp.Children.Add($row)
    $border.Child = $sp
    return $border
}

# Ligne d'un événement : date, pastille, titre, explication
function New-CbcCrashRow {
    param($Item)
    $color = Get-CbcCrashKindColor ([string]$Item.Kind)
    $border = New-Object System.Windows.Controls.Border
    $border.CornerRadius = New-Object System.Windows.CornerRadius(10)
    $border.Background = Get-CbcBrush '#08FFFFFF'
    $border.BorderBrush = Get-CbcBrush '#12FFFFFF'
    $border.BorderThickness = New-Object System.Windows.Thickness(1)
    $border.Padding = New-CbcThickness 12 8 12 9
    $border.Margin = New-CbcThickness 0 0 0 6
    $grid = New-Object System.Windows.Controls.Grid
    $c0 = New-Object System.Windows.Controls.ColumnDefinition
    $c0.Width = New-Object System.Windows.GridLength(112)
    $c1 = New-Object System.Windows.Controls.ColumnDefinition
    [void]$grid.ColumnDefinitions.Add($c0)
    [void]$grid.ColumnDefinitions.Add($c1)
    $when = New-CbcText -Text ($Item.Time.ToString('dd/MM HH:mm')) -Size 12.5 -Foreground 'TextMuted'
    $when.VerticalAlignment = 'Top'
    [void]$grid.Children.Add($when)
    $sp = New-Object System.Windows.Controls.StackPanel
    [System.Windows.Controls.Grid]::SetColumn($sp, 1)
    $line = New-Object System.Windows.Controls.StackPanel
    $line.Orientation = 'Horizontal'
    $dot = New-Object System.Windows.Shapes.Ellipse
    $dot.Width = 8
    $dot.Height = 8
    $dot.Fill = Get-CbcBrush $color
    $dot.Margin = New-CbcThickness 0 0 8 0
    [void]$line.Children.Add($dot)
    [void]$line.Children.Add((New-CbcText -Text ([string]$Item.Title) -Size 13 -Weight 'SemiBold'))
    [void]$sp.Children.Add($line)
    if ([string]$Item.Text) {
        $t = New-CbcText -Text ([string]$Item.Text) -Size 12 -Foreground 'TextSecondary' -Wrap
        $t.Margin = New-CbcThickness 16 2 0 0
        [void]$sp.Children.Add($t)
    }
    [void]$grid.Children.Add($sp)
    $border.Child = $grid
    return $border
}

function Update-CbcCrashView {
    $cu = $Global:Cbc.CrashUi
    if (-not $cu) { return }
    $cu.Verdict.Children.Clear()
    $cu.Chips.Children.Clear()
    $cu.List.Children.Clear()
    $Global:Cbc.DynamicButtons['CrashView'] = New-Object System.Collections.ArrayList
    $r = $Global:Cbc.CrashReport
    if (-not $r) {
        $cu.Status.Text = "L'analyse n'a pas abouti : cliquez sur « Analyser à nouveau »."
        return
    }
    $stamp = 'Analysé le {0} · {1} derniers jours' -f $r.Time.ToString('dd/MM/yyyy à HH:mm'), $r.Days
    if (-not $r.Admin) { $stamp = "{0} · sans les fichiers des écrans bleus (lancez l'outil en administrateur)" -f $stamp }
    if (@($r.Unreadable).Count -gt 0) { $stamp = '{0} · journaux illisibles : {1}' -f $stamp, (@($r.Unreadable) -join ', ') }
    $cu.Status.Text = $stamp

    if ($r.UpdateLink) { [void]$cu.Verdict.Children.Add((New-CbcUpdateLinkNote -Link $r.UpdateLink)) }
    $causes = @($r.Causes)
    if ($causes.Count -eq 0) {
        [void]$cu.Verdict.Children.Add((New-CbcNote -Text ("Aucun plantage enregistré ces {0} derniers jours : Windows n'a noté ni écran bleu, ni arrêt brutal, ni erreur de disque." -f $r.Days) -Color '#34D399' -Icon 'IcoCheckCircle'))
    }
    else {
        [void]$cu.Verdict.Children.Add((New-CbcCauseCard -Cause $causes[0] -Main))
        foreach ($c in @($causes | Select-Object -Skip 1)) { [void]$cu.Verdict.Children.Add((New-CbcCauseCard -Cause $c)) }
    }

    $counts = $r.Counts
    $labels = @(
        @('bsod', 'écran(s) bleu(s)', '#F87171'), @('power', 'arrêt(s) brutal(aux)', '#FBBF24'), @('whea', 'erreur(s) matérielle(s)', '#F87171'),
        @('disk', 'erreur(s) de disque', '#F87171'), @('gpu', 'blocage(s) de la carte graphique', '#A78BFA'),
        @('app', "plantage(s) d'applications", '#60A5FA'), @('update', 'mise(s) à jour en échec', '#FBBF24')
    )
    foreach ($l in $labels) {
        $n = [int]$counts[$l[0]]
        $color = $l[2]
        if ($n -eq 0) { $color = '#34D399' }
        if ($n -eq 0 -and @('app', 'update', 'gpu') -contains $l[0]) { continue }
        [void]$cu.Chips.Children.Add((New-CbcCrashChip -Text ('{0} {1}' -f $n, $l[1]) -Color $color))
    }
    $items = @($r.Items)
    foreach ($it in @($items | Select-Object -First 15)) { [void]$cu.List.Children.Add((New-CbcCrashRow -Item $it)) }
    if ($items.Count -gt 15) {
        $more = New-CbcText -Text ('… et {0} autre(s) événement(s) plus anciens (voir « Copier le résumé »).' -f ($items.Count - 15)) -Size 12 -Foreground 'TextMuted'
        $more.Margin = New-CbcThickness 2 4 0 0
        [void]$cu.List.Children.Add($more)
    }
}

# ---------- Mises à jour ----------
function Update-CbcUpdatesView {
    $cu = $Global:Cbc.CrashUi
    if (-not $cu) { return }
    $until = $Global:Cbc.UpdatesPause
    if ($until -is [datetime]) {
        $cu.UpdState.Text = ('⏸ Mises à jour en pause jusqu''au {0}' -f $until.ToString('dd/MM/yyyy'))
        $cu.UpdState.Foreground = Get-CbcBrush '#FBBF24'
        $cu.Pause.Visibility = 'Collapsed'
        $cu.Resume.Visibility = 'Visible'
    }
    else {
        $cu.UpdState.Text = 'Mises à jour actives : Windows les installe tout seul.'
        $cu.UpdState.Foreground = Get-CbcBrush '#34D399'
        $cu.Pause.Visibility = 'Visible'
        $cu.Resume.Visibility = 'Collapsed'
    }
    $cu.History.Children.Clear()
    $history = @($Global:Cbc.UpdateHistory)
    if (-not $Global:Cbc.CrashScanned) {
        [void]$cu.History.Children.Add((New-CbcText -Text "L'historique s'affiche à la fin de l'analyse." -Size 12.5 -Foreground 'TextMuted'))
        return
    }
    $main = @($history | Where-Object { -not $_.Definition })
    if ($main.Count -eq 0) {
        [void]$cu.History.Children.Add((New-CbcText -Text "Windows Update n'a rien noté dans son historique (ou il n'a pas pu être lu)." -Size 12.5 -Foreground 'TextMuted' -Wrap))
    }
    foreach ($u in @($main | Select-Object -First 12)) { [void]$cu.History.Children.Add((New-CbcUpdateRow -Update $u)) }
    $since = (Get-Date).AddDays(-30)
    $defs = @($history | Where-Object { $_.Definition -and $_.Date -ge $since }).Count
    if ($defs -gt 0) {
        $t = New-CbcText -Text ('+ {0} mise(s) à jour des définitions de Microsoft Defender ces 30 derniers jours (non listées).' -f $defs) -Size 12 -Foreground 'TextMuted' -Wrap
        $t.Margin = New-CbcThickness 2 4 0 0
        [void]$cu.History.Children.Add($t)
    }
}

function New-CbcUpdateRow {
    param($Update)
    $text = Get-CbcUpdateResultText -Result ([int]$Update.Result) -Operation ([int]$Update.Operation)
    $color = '#34D399'
    if (@('Échec', 'Désinstallation ratée') -contains $text) { $color = '#F87171' }
    elseif (@('Annulée', 'En cours', 'Installée (avec erreurs)', 'Inconnu') -contains $text) { $color = '#FBBF24' }
    elseif ($text -eq 'Désinstallée') { $color = '#A1A1AA' }
    $grid = New-Object System.Windows.Controls.Grid
    $grid.Margin = New-CbcThickness 0 0 0 7
    $c0 = New-Object System.Windows.Controls.ColumnDefinition
    $c0.Width = New-Object System.Windows.GridLength(112)
    $c1 = New-Object System.Windows.Controls.ColumnDefinition
    $c2 = New-Object System.Windows.Controls.ColumnDefinition
    $c2.Width = [System.Windows.GridLength]::Auto
    foreach ($c in @($c0, $c1, $c2)) { [void]$grid.ColumnDefinitions.Add($c) }
    [void]$grid.Children.Add((New-CbcText -Text ($Update.Date.ToString('dd/MM/yyyy')) -Size 12.5 -Foreground 'TextMuted'))
    $title = New-CbcText -Text ([string]$Update.Title) -Size 12.5 -Trim
    $title.ToolTip = [string]$Update.Title
    if ($text -eq 'Échec') { $title.ToolTip = '{0} — code {1}' -f $Update.Title, $Update.HResult }
    [System.Windows.Controls.Grid]::SetColumn($title, 1)
    [void]$grid.Children.Add($title)
    $badge = New-CbcBadge -Text $text -Color $color
    [System.Windows.Controls.Grid]::SetColumn($badge, 2)
    [void]$grid.Children.Add($badge)
    return $grid
}

function Invoke-CbcUpdatesPause {
    $msg = "Windows n'installera plus de mises à jour pendant 7 jours, comme avec « Suspendre pendant 1 semaine » dans Windows Update. Utile quand une mise à jour vient de causer une panne. Pensez à les reprendre ensuite : elles corrigent des failles de sécurité."
    Show-CbcDialog -Title 'Mettre les mises à jour en pause' -Message $msg -Icon 'IcoClock' -Gradient 'GradAmber' -PrimaryText 'Mettre en pause' -OnPrimary {
        Start-CbcTask -Title 'Pause des mises à jour' -CarnetKey 'updates-pause' -Script $Global:CbcScripts.UpdatesPause -Arguments @{ Days = 7 } `
            -OnComplete { Receive-CbcUpdatesChange -DemoDays 7 }
    }
}

function Invoke-CbcUpdatesResume {
    Start-CbcTask -Title 'Reprise des mises à jour' -CarnetKey 'updates-resume' -Script $Global:CbcScripts.UpdatesResume -OnComplete { Receive-CbcUpdatesChange -DemoDays 0 }
}

# Après une pause, une reprise ou une désinstallation : état à jour partout
function Receive-CbcUpdatesChange {
    param([int]$DemoDays = -1)
    $pause = $Global:Cbc.UpdatesPause
    if ($Global:Cbc.Demo) {
        if ($DemoDays -gt 0) { $pause = (Get-Date).AddDays($DemoDays) }
        elseif ($DemoDays -eq 0) { $pause = $null }
    }
    else {
        try { $pause = Get-CbcUpdatesPause } catch { $pause = $null }
    }
    $Global:Cbc.UpdatesPause = $pause
    if ($Global:Cbc.Health) { $Global:Cbc.Health.UpdatesPausedUntil = $pause }
    Update-CbcUpdatesView
    try { Update-CbcAdvice } catch { Write-CbcLog ('Conseils : {0}' -f $_.Exception.Message) 'WARN' }
}

# Désinstallation de la dernière mise à jour : recherche (en arrière-plan), puis confirmation
function Invoke-CbcRemoveLastUpdate {
    if ($Global:CbcSync.Busy) { Show-CbcToast 'Une opération est déjà en cours, patientez…' 'warn'; return }
    Show-CbcToast 'Recherche de la dernière mise à jour…' 'info'
    $Global:CbcSync.Data.LastUpdate = $null
    Start-CbcTask -Title 'Recherche de la dernière mise à jour' -Script $Global:CbcScripts.FindLastUpdate -Arguments @{ History = @($Global:Cbc.UpdateHistory) } -Silent `
        -OnComplete { Show-CbcRemoveUpdateDialog }
}

function Show-CbcRemoveUpdateDialog {
    $u = $Global:CbcSync.Data.LastUpdate
    if (-not $u) {
        Show-CbcDialog -Title 'Désinstaller la dernière mise à jour' -Message "Aucune mise à jour cumulative désinstallable n'a été trouvée. Autres solutions : Paramètres > Windows Update > Historique des mises à jour > Désinstaller des mises à jour, ou le menu de récupération (Désinstaller des mises à jour)." `
            -Icon 'IcoUndo' -Gradient 'GradAmber' -PrimaryText 'Ouvrir l''historique' -OnPrimary { Open-CbcUrl 'ms-settings:windowsupdate-history' }
        return
    }
    $label = [string]$u.Title
    if (-not $label) { $label = 'Mise à jour cumulative {0}' -f $u.Version }
    $when = ''
    if ($u.InstallTime -is [datetime]) { $when = ', installée le {0}' -f $u.InstallTime.ToString('dd/MM/yyyy') }
    $msg = "Dernière mise à jour cumulative : {0}{1}.`n`nWindows va revenir à la mise à jour précédente. À faire seulement si les problèmes ont commencé juste après celle-ci. Comptez 10 à 30 minutes, puis un redémarrage ; ne pas éteindre le PC pendant l'opération. Vos fichiers ne sont pas touchés." -f $label, $when
    $cb = New-CbcCheckRow -Text 'Mettre aussi les mises à jour en pause 7 jours' -SubText "Sinon, Windows Update la réinstallera dans la journée." -Checked $true
    $cb.Margin = New-CbcThickness 0 6 0 0
    $Global:Cbc.RemovePauseCheck = $cb
    $Global:Cbc.PendingLastUpdate = $u
    $Global:Cbc.PendingLastUpdateLabel = $label
    Show-CbcDialog -Title 'Désinstaller la dernière mise à jour' -Message $msg -Icon 'IcoUndo' -Gradient 'GradAmber' -Content @($cb) -PrimaryText 'Désinstaller' -OnPrimary {
        $pending = $Global:Cbc.PendingLastUpdate
        $pause = ($Global:Cbc.RemovePauseCheck.IsChecked -eq $true)
        $Global:Cbc.PendingRemoveDemoDays = -1
        if ($pause) { $Global:Cbc.PendingRemoveDemoDays = 7 }
        Start-CbcTask -Title 'Désinstallation de la dernière mise à jour' -CarnetKey 'updates-remove' -Script $Global:CbcScripts.RemoveUpdate `
            -Arguments @{ PackageName = [string]$pending.PackageName; Label = [string]$Global:Cbc.PendingLastUpdateLabel; Pause = $pause } -ShowLogs `
            -OnComplete { Receive-CbcUpdatesChange -DemoDays ([int]$Global:Cbc.PendingRemoveDemoDays) }
    }
}

# ---------- Résumé à copier (sans nom du PC ni nom d'utilisateur) ----------
function Copy-CbcCrashSummary {
    $r = $Global:Cbc.CrashReport
    if (-not $r) { Show-CbcToast "L'analyse n'est pas encore terminée" 'warn'; return }
    $lines = New-Object System.Collections.Generic.List[string]
    [void]$lines.Add(('Pourquoi mon PC a planté ? - {0} {1} - analysé le {2} ({3} derniers jours)' -f $Global:Cbc.Settings.app.name, $Global:Cbc.Settings.app.version, $r.Time.ToString('dd/MM/yyyy à HH:mm'), $r.Days))
    $c = $r.Counts
    [void]$lines.Add(('Écrans bleus : {0} · arrêts brutaux : {1} · erreurs matérielles : {2} · erreurs de disque : {3} · carte graphique bloquée : {4} · plantages d''applications : {5} · mises à jour en échec : {6}' -f
            $c.bsod, $c.power, $c.whea, $c.disk, $c.gpu, $c.app, $c.update))
    if ($r.UpdateLink) {
        [void]$lines.Add(('Plantages depuis le {0}, juste après la mise à jour du {1} : {2}' -f $r.UpdateLink.FirstCrash.ToString('dd/MM/yyyy'), $r.UpdateLink.UpdateDate.ToString('dd/MM/yyyy'), $r.UpdateLink.UpdateTitle))
    }
    $n = 0
    foreach ($cause in @($r.Causes)) {
        $n++
        $prefix = 'Autre piste'
        if ($n -eq 1) { $prefix = 'Cause la plus probable' }
        [void]$lines.Add(('{0} : {1} ({2} événement(s))' -f $prefix, $cause.Title, $cause.Count))
    }
    [void]$lines.Add('')
    foreach ($it in @($r.Items | Select-Object -First 40)) {
        [void]$lines.Add(('{0} · {1} · {2}' -f $it.Time.ToString('dd/MM/yyyy HH:mm'), $it.Title, $it.Text))
    }
    Copy-CbcText -Text (Hide-CbcPersonalText ($lines -join [Environment]::NewLine)) -Done 'Résumé des plantages copié'
}
