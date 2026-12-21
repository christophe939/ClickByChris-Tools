# =====================================================================
#  Carnet d'entretien : dates notées par Windows et actions faites avec
#  l'outil (« la dernière fois que ça a été fait »).
#  Les actions sont notées à la fin de chaque tâche (Start-CbcTask
#  -CarnetKey) ; en mode démo, seulement pour la session.
# =====================================================================

# Titre de chaque action notée par TOUT FAIRE en plus de sa propre ligne
function Get-CbcCarnetTitles {
    return @{
        'apps'        = 'Installation des applications'
        'apps-remove' = 'Désinstallation des applications'
        'updates'     = 'Mise à jour des applications'
        'runtimes'    = 'Installation de la compatibilité'
        'tweaks'      = 'Optimisation Windows'
        'tweaks-undo' = 'Annulation des optimisations'
        'shortcuts'   = 'Création des raccourcis'
        'structure'   = 'Création de la structure'
        'features'    = 'Fonctionnalités Windows'
        'drivers'     = 'Pilotes'
        'restore'     = 'Point de restauration'
        'ready'       = 'Prêt en cas de panne'
        'rescue-key'  = 'Clé de secours'
        'updates-pause'  = 'Pause des mises à jour'
        'updates-resume' = 'Reprise des mises à jour'
        'updates-remove' = 'Désinstallation de la dernière mise à jour'
        'report'      = 'Rapport PC'
        'runall'      = 'TOUT FAIRE'
    }
}

function Initialize-CbcCarnetPage {
    $Global:Cbc.CarnetDemo = New-Object System.Collections.ArrayList
    $Global:Cbc.WinCarnet = $null
    Update-CbcCarnetViews
}

# Entrées du carnet, de la plus récente à la plus ancienne
function Get-CbcCarnetEntries {
    if ($Global:Cbc.Demo) { return @($Global:Cbc.CarnetDemo | Sort-Object Date -Descending) }
    try { return @(Read-CbcCarnet) }
    catch {
        Write-CbcLog ("Carnet d'entretien : {0}" -f $_.Exception.Message) 'WARN'
        return @()
    }
}

# Fin d'une tâche : une ligne dans le carnet (et une par étape de TOUT FAIRE)
function Add-CbcCarnetFromTask {
    param($Task, [object[]]$Results)
    $key = [string]$Task.CarnetKey
    if (-not $key) { return }
    $status = Get-CbcCarnetStatus -Results $Results
    $version = [string]$Global:Cbc.Settings.app.version
    $entries = New-Object System.Collections.ArrayList
    [void]$entries.Add((New-CbcCarnetEntry -Key $key -Title ([string]$Task.Title) -Status $status -Detail (Format-CbcCarnetDetail -Results $Results) -Items (Format-CbcCarnetItems -Results $Results) -Version $version))
    $titles = Get-CbcCarnetTitles
    foreach ($also in @($Task.CarnetAlso)) {
        if (-not $also -or -not $titles.ContainsKey([string]$also)) { continue }
        [void]$entries.Add((New-CbcCarnetEntry -Key ([string]$also) -Title $titles[[string]$also] -Status $status -Detail ('Fait avec {0}' -f [string]$Task.Title) -Version $version))
    }
    foreach ($entry in $entries) {
        if ($Global:Cbc.Demo) { [void]$Global:Cbc.CarnetDemo.Add($entry) }
        else {
            try { Add-CbcCarnetEntry -Entry $entry }
            catch { Write-CbcLog ("Carnet d'entretien non enregistré : {0}" -f $_.Exception.Message) 'WARN' }
        }
    }
    Update-CbcCarnetViews
}

# Page Carnet, « Dernière fois » des réparations et ligne de l'accueil
function Update-CbcCarnetViews {
    $entries = @(Get-CbcCarnetEntries)
    try { Update-CbcCarnetPage -Entries $entries } catch { Write-CbcLog ('Carnet : {0}' -f $_.Exception.Message) 'WARN' }
    try { Update-CbcFixLastTexts -Entries $entries } catch { Write-CbcLog ('Carnet : {0}' -f $_.Exception.Message) 'WARN' }
    if ($Global:Cbc.SystemInfo) {
        try { Update-CbcHomeSummary } catch { }
    }
}

# « 02/12/2026 à 20:31 · aujourd'hui »
function Format-CbcCarnetWhen {
    param($Date, [switch]$WithTime)
    if (-not ($Date -is [datetime])) { return '' }
    $format = 'dd/MM/yyyy'
    if ($WithTime) { $format = "dd/MM/yyyy 'à' HH:mm" }
    return ('{0} · {1}' -f $Date.ToString($format), (Format-CbcAgo $Date))
}

# Couleur, icône et libellé d'un résultat
function Get-CbcCarnetStatusInfo {
    param([string]$Status)
    switch ($Status) {
        'WARN' { return @{ Color = '#FBBF24'; Icon = 'IcoAlert'; Label = 'À vérifier' } }
        'ERROR' { return @{ Color = '#F87171'; Icon = 'IcoAlertCircle'; Label = 'Erreur' } }
        'SKIP' { return @{ Color = '#A1A1AA'; Icon = 'IcoInfo'; Label = 'Rien à faire' } }
    }
    return @{ Color = '#34D399'; Icon = 'IcoCheckCircle'; Label = 'Fait' }
}

# Tuile « Noté par Windows »
function New-CbcWinCarnetTile {
    param($Item)
    $gradient = 'GradSlate'
    $color = 'TextSecondary'
    $when = [string]$Item.Missing
    if ($Item.Date) {
        $when = Format-CbcCarnetWhen -Date $Item.Date
        if ($Item.State -eq 'ok') { $gradient = 'GradGreen'; $color = '#34D399' }
        elseif ($Item.State -eq 'old') { $gradient = 'GradAmber'; $color = '#FBBF24' }
        else { $gradient = 'GradBlue'; $color = '#93C5FD' }
    }
    $border = New-Object System.Windows.Controls.Border
    $border.CornerRadius = New-Object System.Windows.CornerRadius(12)
    $border.Background = Get-CbcBrush '#08FFFFFF'
    $border.BorderBrush = Get-CbcBrush '#12FFFFFF'
    $border.BorderThickness = New-Object System.Windows.Thickness(1)
    $border.Padding = New-CbcThickness 14 12 14 12
    $border.Margin = New-CbcThickness 0 0 12 12
    $grid = New-Object System.Windows.Controls.Grid
    $c0 = New-Object System.Windows.Controls.ColumnDefinition
    $c0.Width = [System.Windows.GridLength]::Auto
    $c1 = New-Object System.Windows.Controls.ColumnDefinition
    [void]$grid.ColumnDefinitions.Add($c0)
    [void]$grid.ColumnDefinitions.Add($c1)
    $tile = New-CbcIconTile -Icon ([string]$Item.Icon) -Gradient $gradient -Size 36 -IconSize 17 -Radius 10
    $tile.VerticalAlignment = 'Top'
    [void]$grid.Children.Add($tile)
    $sp = New-Object System.Windows.Controls.StackPanel
    $sp.Margin = New-CbcThickness 12 0 0 0
    [System.Windows.Controls.Grid]::SetColumn($sp, 1)
    [void]$sp.Children.Add((New-CbcText -Text ([string]$Item.Title) -Size 13 -Weight 'SemiBold' -Wrap))
    $whenText = New-CbcText -Text $when -Size 12.5 -Weight 'SemiBold' -Foreground $color -Wrap
    $whenText.Margin = New-CbcThickness 0 3 0 0
    [void]$sp.Children.Add($whenText)
    $detail = [string]$Item.Detail
    if ($Item.State -eq 'old' -and [int]$Item.MaxDays -gt 0) { $detail = ('{0} · à surveiller après {1} jours' -f $detail, $Item.MaxDays) }
    if ($Item.Date -and $detail) {
        $d = New-CbcText -Text $detail -Size 11.5 -Foreground 'TextMuted' -Wrap
        $d.Margin = New-CbcThickness 0 2 0 0
        [void]$sp.Children.Add($d)
    }
    [void]$grid.Children.Add($sp)
    $border.Child = $grid
    return $border
}

# Ligne « Fait avec Click by Chris Tools »
function New-CbcCarnetRow {
    param($Entry)
    $info = Get-CbcCarnetStatusInfo ([string]$Entry.Status)
    $border = New-Object System.Windows.Controls.Border
    $border.CornerRadius = New-Object System.Windows.CornerRadius(12)
    $border.Background = Get-CbcBrush '#08FFFFFF'
    $border.BorderBrush = Get-CbcBrush '#12FFFFFF'
    $border.BorderThickness = New-Object System.Windows.Thickness(1)
    $border.Padding = New-CbcThickness 14 10 14 10
    $border.Margin = New-CbcThickness 0 0 0 8
    $grid = New-Object System.Windows.Controls.Grid
    $c0 = New-Object System.Windows.Controls.ColumnDefinition
    $c0.Width = [System.Windows.GridLength]::Auto
    $c1 = New-Object System.Windows.Controls.ColumnDefinition
    $c2 = New-Object System.Windows.Controls.ColumnDefinition
    $c2.Width = [System.Windows.GridLength]::Auto
    [void]$grid.ColumnDefinitions.Add($c0)
    [void]$grid.ColumnDefinitions.Add($c1)
    [void]$grid.ColumnDefinitions.Add($c2)
    $glyph = New-CbcIcon -Key $info.Icon -Size 17 -Foreground $info.Color
    $glyph.VerticalAlignment = 'Top'
    $glyph.Margin = New-CbcThickness 0 1 0 0
    [void]$grid.Children.Add($glyph)
    $sp = New-Object System.Windows.Controls.StackPanel
    $sp.Margin = New-CbcThickness 11 0 12 0
    [System.Windows.Controls.Grid]::SetColumn($sp, 1)
    $titleLine = New-Object System.Windows.Controls.WrapPanel
    [void]$titleLine.Children.Add((New-CbcText -Text ([string]$Entry.Title) -Size 13 -Weight 'SemiBold'))
    [void]$titleLine.Children.Add((New-CbcBadge -Text $info.Label -Color $info.Color))
    [void]$sp.Children.Add($titleLine)
    if ([string]$Entry.Detail) {
        $d = New-CbcText -Text ([string]$Entry.Detail) -Size 12 -Foreground 'TextSecondary' -Wrap
        $d.Margin = New-CbcThickness 0 2 0 0
        [void]$sp.Children.Add($d)
    }
    [void]$grid.Children.Add($sp)
    $when = New-CbcText -Text ($Entry.Date.ToString("dd/MM/yyyy 'à' HH:mm")) -Size 12 -Foreground 'TextMuted'
    $when.VerticalAlignment = 'Top'
    $when.ToolTip = Format-CbcAgo $Entry.Date
    [System.Windows.Controls.Grid]::SetColumn($when, 2)
    [void]$grid.Children.Add($when)
    $items = @($Entry.Items | Where-Object { $_ })
    if ($items.Count -gt 0) { $border.ToolTip = ($items -join [Environment]::NewLine) }
    $border.Child = $grid
    return $border
}

function Update-CbcCarnetPage {
    param([object[]]$Entries = @())
    $ui = $Global:Cbc.UI
    if (-not $ui.ContainsKey('CarnetList')) { return }

    # Noté par Windows
    $ui.CarnetWin.Children.Clear()
    $win = @($Global:Cbc.WinCarnet)
    if ($win.Count -eq 0 -or -not $Global:Cbc.WinCarnet) {
        $ui.CarnetWinWaiting.Visibility = 'Visible'
        if ($Global:Cbc.SystemInfo) { $ui.CarnetWinWaitingText.Text = "Les dates notées par Windows n'ont pas pu être lues : relancez l'analyse depuis la page Conseils." }
        else { $ui.CarnetWinWaitingText.Text = "Analyse du PC en cours… Les dates notées par Windows s'afficheront ici dans quelques secondes." }
    }
    else {
        $ui.CarnetWinWaiting.Visibility = 'Collapsed'
        foreach ($item in $win) { [void]$ui.CarnetWin.Children.Add((New-CbcWinCarnetTile -Item $item)) }
    }

    # Fait avec l'outil
    $ui.CarnetList.Children.Clear()
    $list = @($Entries)
    $shown = [Math]::Min($list.Count, 60)
    for ($i = 0; $i -lt $shown; $i++) { [void]$ui.CarnetList.Children.Add((New-CbcCarnetRow -Entry $list[$i])) }
    if ($list.Count -eq 0) {
        $ui.CarnetEmpty.Visibility = 'Visible'
        $ui.CarnetCount.Text = ''
    }
    else {
        $ui.CarnetEmpty.Visibility = 'Collapsed'
        $first = $list[$list.Count - 1].Date
        $ui.CarnetCount.Text = ('{0} · depuis le {1}' -f (Format-CbcCount $list.Count 'action notée' 'actions notées'), $first.ToString('dd/MM/yyyy'))
    }
    if ($list.Count -gt $shown) {
        $ui.CarnetMore.Text = ('… et {0} plus ancienne(s) : « Copier le carnet » les donne toutes.' -f ($list.Count - $shown))
        $ui.CarnetMore.Visibility = 'Visible'
    }
    else { $ui.CarnetMore.Visibility = 'Collapsed' }
    $ui.CarnetClear.IsEnabled = ($list.Count -gt 0)
    if ($Global:Cbc.Demo) { $ui.CarnetSubtitle.Text = "Mode démo : les actions simulées sont notées pour cette session seulement" }
}

# Page Dépannage : « Dernière fois » sous chaque réparation rapide
function Update-CbcFixLastTexts {
    param([object[]]$Entries = @())
    $texts = $Global:Cbc.FixLastTexts
    if (-not $texts) { return }
    foreach ($id in @($texts.Keys)) {
        $tb = $texts[$id]
        $last = Get-CbcCarnetLast -Entries $Entries -Key ('fix:{0}' -f $id)
        if ($last) {
            $tb.Text = ('Dernière fois : {0}' -f (Format-CbcCarnetWhen -Date $last.Date))
            $tb.Foreground = Get-CbcBrush ((Get-CbcCarnetStatusInfo ([string]$last.Status)).Color)
            $tb.ToolTip = ('{0} — {1}' -f (Get-CbcCarnetStatusInfo ([string]$last.Status)).Label, [string]$last.Detail)
        }
        else {
            $tb.Text = "Jamais faite avec l'outil sur ce PC"
            $tb.Foreground = Get-CbcResource 'TextMuted'
            $tb.ToolTip = $null
        }
    }
}

# Ligne « Dernier entretien » de l'accueil
function Get-CbcCarnetHomeText {
    $last = @(Get-CbcCarnetEntries | Select-Object -First 1)
    if ($last.Count -eq 0) { return "Aucun avec l'outil sur ce PC" }
    return ('{0} ({1})' -f (Format-CbcAgo $last[0].Date), [string]$last[0].Title)
}

# Ligne jointe aux demandes d'aide (bilan de santé)
function Get-CbcCarnetTicketLine {
    $last = @(Get-CbcCarnetEntries | Select-Object -First 1)
    if ($last.Count -eq 0) { return "🧰 Aucun entretien noté avec l'outil sur ce PC" }
    return ("🧰 Dernier entretien avec l'outil : {0} le {1} ({2})" -f [string]$last[0].Title, $last[0].Date.ToString('dd/MM/yyyy'), (Format-CbcAgo $last[0].Date))
}

# Texte du carnet (copie)
function Format-CbcCarnetText {
    $lines = New-Object System.Collections.Generic.List[string]
    [void]$lines.Add("Carnet d'entretien — Click by Chris Tools")
    [void]$lines.Add('')
    [void]$lines.Add('Noté par Windows :')
    foreach ($item in @($Global:Cbc.WinCarnet)) {
        if (-not $item) { continue }
        $when = [string]$item.Missing
        if ($item.Date) { $when = Format-CbcCarnetWhen -Date $item.Date }
        [void]$lines.Add(('- {0} : {1}' -f $item.Title, $when))
    }
    [void]$lines.Add('')
    [void]$lines.Add("Fait avec l'outil :")
    $entries = @(Get-CbcCarnetEntries)
    if ($entries.Count -eq 0) { [void]$lines.Add('- Rien pour le moment') }
    foreach ($e in $entries) {
        $line = ('- {0} : {1} ({2})' -f $e.Date.ToString("dd/MM/yyyy 'à' HH:mm"), $e.Title, (Get-CbcCarnetStatusInfo ([string]$e.Status)).Label)
        if ([string]$e.Detail) { $line = ('{0} — {1}' -f $line, $e.Detail) }
        [void]$lines.Add($line)
    }
    return ($lines -join [Environment]::NewLine)
}

function Copy-CbcCarnet {
    Copy-CbcText -Text (Format-CbcCarnetText) -Done "Carnet d'entretien copié"
}

# « Effacer » : historique de l'outil seulement (les dates de Windows restent)
function Clear-CbcCarnetUi {
    $count = @(Get-CbcCarnetEntries).Count
    if ($count -eq 0) { Show-CbcToast 'Le carnet est déjà vide' 'info'; return }
    $msg = ("Les {0} actions notées pour ce PC seront effacées. Les dates notées par Windows ne sont pas touchées. Cette opération ne peut pas être annulée." -f $count)
    Show-CbcDialog -Title "Effacer le carnet d'entretien" -Message $msg -Icon 'IcoTrash' -Gradient 'GradRed' -PrimaryText 'Effacer' -OnPrimary {
        if ($Global:Cbc.Demo) { $Global:Cbc.CarnetDemo.Clear() }
        else {
            try { Clear-CbcCarnet }
            catch { Show-CbcToast ("Impossible d'effacer le carnet : {0}" -f $_.Exception.Message) 'error'; return }
        }
        Update-CbcCarnetViews
        Show-CbcToast "Carnet d'entretien effacé"
    }
}

# Données du carnet pour le rapport PC (les 15 dernières actions)
function Get-CbcCarnetReportData {
    return @{
        Windows = @($Global:Cbc.WinCarnet)
        Entries = @(Get-CbcCarnetEntries | Select-Object -First 15)
    }
}
