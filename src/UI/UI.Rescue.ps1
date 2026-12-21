# =====================================================================
#  Click by Chris Tools - Prêt en cas de panne et clé de secours (interface)
#  Carte en tête de la page Dépannage : ce qui aidera le jour où Windows
#  ne démarre plus, « Tout préparer », et la clé de secours USB.
#  Logique : src\Engine\Rescue.ps1 ; textes : config\troubleshoot.json
#  (readyIntro, ready, rescue) ; menu copié sur la clé : secours\.
# =====================================================================

$Global:CbcScripts.Ready = @'
param($Items)
Invoke-CbcReady -Items $Items
'@

$Global:CbcScripts.RescueKey = @'
param($Drive, $PcLabel, $OsLabel, $AppLabel, $SaveBitLocker)
New-CbcRescueKey -Drive $Drive -PcLabel $PcLabel -OsLabel $OsLabel -AppLabel $AppLabel -SaveBitLocker ([bool]$SaveBitLocker)
'@

# Carte « Prêt en cas de panne » (construite par Initialize-CbcTroubleshootPage)
function New-CbcReadySection {
    $cfg = $Global:Cbc.Catalogs.Troubleshoot
    $Global:Cbc.ReadyUi = @{}
    $Global:Cbc.DynamicButtons['Ready'] = New-Object System.Collections.ArrayList
    $Global:Cbc.DynamicButtons['Usb'] = New-Object System.Collections.ArrayList
    $Global:Cbc.UsbDrives = @()
    $body = New-Object System.Windows.Controls.StackPanel
    [void]$body.Children.Add((New-CbcText -Text ([string](Get-CbcProp $cfg 'readyIntro' '')) -Size 13 -Foreground '#A1A1AA' -Wrap))

    $summary = New-CbcText -Text '' -Size 13.5 -Weight 'SemiBold' -Wrap
    $summary.Margin = New-CbcThickness 0 14 0 10
    [void]$body.Children.Add($summary)
    $Global:Cbc.ReadyUi.Summary = $summary
    $rows = New-Object System.Windows.Controls.StackPanel
    [void]$body.Children.Add($rows)
    $Global:Cbc.ReadyUi.Rows = $rows
    $all = New-CbcButton -Text 'Tout préparer' -Style 'PrimaryButton' -Icon 'IcoShield'
    $all.HorizontalAlignment = 'Left'
    $all.Margin = New-CbcThickness 0 6 0 0
    $all.Add_Click({ Invoke-CbcReadyAll })
    [void]$Global:Cbc.DynamicButtons['Troubleshoot'].Add($all)
    [void]$body.Children.Add($all)
    $Global:Cbc.ReadyUi.All = $all

    # Clé de secours USB
    $rescue = Get-CbcProp $cfg 'rescue' $null
    $keyTitle = New-CbcText -Text 'Clé de secours USB' -Size 15 -Weight 'Bold'
    $keyTitle.Margin = New-CbcThickness 0 28 0 0
    [void]$body.Children.Add($keyTitle)
    $keyIntro = New-CbcText -Text ([string](Get-CbcProp $rescue 'intro' '')) -Size 12.5 -Foreground '#A1A1AA' -Wrap
    $keyIntro.Margin = New-CbcThickness 0 6 0 12
    [void]$body.Children.Add($keyIntro)
    $usb = New-Object System.Windows.Controls.StackPanel
    [void]$body.Children.Add($usb)
    $Global:Cbc.ReadyUi.Usb = $usb
    $tools = New-Object System.Windows.Controls.WrapPanel
    $tools.Margin = New-CbcThickness 0 6 0 0
    $refresh = New-CbcButton -Text 'Actualiser' -Style 'PillButton' -Icon 'IcoRefresh' -IconSize 13
    $refresh.Add_Click({ Update-CbcUsbList })
    $guide = New-CbcButton -Text "Mode d'emploi" -Style 'PillButton' -Icon 'IcoBook' -IconSize 13
    $guide.Add_Click({ Show-CbcRescueHelp })
    $winKey = New-CbcButton -Text 'Lecteur de récupération Windows' -Style 'PillButton' -Icon 'IcoExternal' -IconSize 13
    $winKey.Add_Click({ Open-CbcRecoveryDrive })
    [void]$Global:Cbc.DynamicButtons['Troubleshoot'].Add($winKey)
    foreach ($b in @($refresh, $guide, $winKey)) {
        $b.Margin = New-CbcThickness 0 0 8 8
        [void]$tools.Children.Add($b)
    }
    [void]$body.Children.Add($tools)
    $last = New-CbcText -Text '' -Size 12 -Foreground 'TextMuted' -Wrap
    $last.Margin = New-CbcThickness 0 4 0 0
    [void]$body.Children.Add($last)
    $Global:Cbc.ReadyUi.Last = $last

    $card = New-CbcCategoryCard -Title 'Prêt en cas de panne' -Icon 'IcoShield' -Gradient 'GradGreen' -Body $body
    Update-CbcReadyCard
    [void]$usb.Children.Add((New-CbcNote -Text 'Les clés USB branchées s''affichent ici.' -Color '#60A5FA' -Icon 'IcoInfo'))
    return $card.Card
}

# Lignes de la carte : état (ok, todo, info, unknown), texte et préparation possible
function Get-CbcReadyItems {
    $h = $Global:Cbc.Health
    $ready = Get-CbcProp $h 'Ready' $null
    $list = New-Object System.Collections.ArrayList
    if (-not $ready) { return $list.ToArray() }
    $letter = $env:SystemDrive
    $notChecked = "Non vérifié : lancez l'outil normalement, en administrateur."

    $protect = [string]$ready.SysProtect
    $row = @{ Title = 'Protection du système'; State = 'unknown'; Text = $notChecked; Ids = @(); Url = ''; Label = '' }
    switch ($protect) {
        'on' { $row.State = 'ok'; $row.Text = ('Activée sur {0} : Windows peut revenir en arrière avec un point de restauration.' -f $letter) }
        'off' { $row.State = 'todo'; $row.Text = ('Désactivée sur {0} : aucun point de restauration possible.' -f $letter); $row.Ids = @('sysprotect', 'restorepoint'); $row.Label = 'Activer' }
        'policy' { $row.State = 'info'; $row.Text = "Interdite par une stratégie du PC (normal sur un PC d'entreprise)." }
    }
    [void]$list.Add([pscustomobject]$row)

    $row = @{ Title = 'Point de restauration récent'; State = 'unknown'; Text = $notChecked; Ids = @(); Url = ''; Label = '' }
    if ([bool](Get-CbcProp $h 'RestorePointChecked' $false)) {
        $point = Get-CbcProp $h 'LastRestorePoint' $null
        $maxDays = Get-CbcAdviceThreshold $Global:Cbc.Catalogs.Advice 'restorePointDays' 30
        if ($point -is [datetime]) {
            $row.Text = 'Le dernier date du {0} ({1}).' -f $point.ToString('dd/MM/yyyy'), (Format-CbcAgo $point)
            if (((Get-Date) - $point).TotalDays -le $maxDays) { $row.State = 'ok' }
            else { $row.State = 'todo'; $row.Text = '{0} Mieux vaut en avoir un récent.' -f $row.Text }
        }
        else { $row.State = 'todo'; $row.Text = 'Aucun point de restauration sur ce PC.' }
        if ($row.State -eq 'todo') {
            if ($protect -eq 'policy') { $row.State = 'info'; $row.Text = '{0} Impossible d''en créer : la protection du système est interdite.' -f $row.Text }
            else { $row.Ids = @('restorepoint'); $row.Label = 'Créer' }
        }
    }
    [void]$list.Add([pscustomobject]$row)

    $row = @{ Title = 'Menu de récupération de Windows'; State = 'unknown'; Text = $notChecked; Ids = @(); Url = ''; Label = '' }
    switch ([string]$ready.WinRe) {
        'on' { $row.State = 'ok'; $row.Text = "Activé : il s'ouvrira si Windows ne démarre plus." }
        'off' { $row.State = 'todo'; $row.Text = "Désactivé : en cas de panne, le menu bleu « Options avancées » ne s'ouvrira pas."; $row.Ids = @('winre'); $row.Label = 'Réactiver' }
    }
    [void]$list.Add([pscustomobject]$row)

    $row = @{ Title = 'Copie automatique du registre'; State = 'todo'; Text = 'Désactivée (par défaut depuis 2018) : rien pour relancer un Windows dont le registre est abîmé.'; Ids = @('regbackup'); Url = ''; Label = 'Activer' }
    if ([string]$ready.RegBackup -eq 'on') {
        $row.State = 'ok'
        $row.Ids = @()
        $row.Label = ''
        $row.Text = 'Activée : la première copie sera faite pendant la nuit.'
        if ($ready.RegBackupDate -is [datetime]) { $row.Text = 'Activée : dernière copie le {0} ({1}).' -f $ready.RegBackupDate.ToString('dd/MM/yyyy'), (Format-CbcAgo $ready.RegBackupDate) }
    }
    [void]$list.Add([pscustomobject]$row)

    $row = @{ Title = 'Clé de secours Click by Chris'; State = 'todo'; Text = 'Pas encore préparée : branchez une clé USB, elle apparaît plus bas.'; Ids = @(); Url = ''; Label = '' }
    if ($ready.RescueKey -is [datetime]) {
        $row.State = 'ok'
        $row.Text = 'Préparée le {0} ({1}). Gardez-la à portée de main.' -f $ready.RescueKey.ToString('dd/MM/yyyy'), (Format-CbcAgo $ready.RescueKey)
    }
    [void]$list.Add([pscustomobject]$row)

    $row = @{ Title = 'Chiffrement BitLocker'; State = 'unknown'; Text = $notChecked; Ids = @(); Url = ''; Label = '' }
    switch ([string]$ready.BitLocker) {
        'off' { $row.State = 'ok'; $row.Text = ('Disque {0} non chiffré : aucune clé ne sera demandée en cas de panne.' -f $letter) }
        'paused' { $row.State = 'info'; $row.Text = ('Disque {0} chiffré, protection en pause : aucune clé demandée pour le moment.' -f $letter) }
        default {
            if (@('on', 'progress') -contains [string]$ready.BitLocker) {
                $row.State = 'info'
                $row.Text = ('Disque {0} chiffré : en cas de panne, sa clé de récupération (48 chiffres) sera demandée. Vérifiez où elle est, ou enregistrez-la sur la clé de secours.' -f $letter)
                if (-not [bool]$ready.BitLockerRecovery) { $row.State = 'todo'; $row.Text = ('Disque {0} chiffré, mais aucune clé de récupération trouvée : ajoutez-en une dans « Gérer BitLocker ».' -f $letter) }
                $row.Url = 'https://aka.ms/myrecoverykey'
                $row.Label = 'Retrouver ma clé'
            }
        }
    }
    [void]$list.Add([pscustomobject]$row)
    return $list.ToArray()
}

# Une ligne de la carte : pastille d'état, titre, explication, bouton
function New-CbcReadyRow {
    param($Item)
    $colors = @{ ok = '#34D399'; todo = '#FBBF24'; info = '#60A5FA'; unknown = '#A1A1AA' }
    $icons = @{ ok = 'IcoCheckCircle'; todo = 'IcoAlert'; info = 'IcoInfo'; unknown = 'IcoHelp' }
    $state = [string]$Item.State
    $color = $colors[$state]
    if (-not $color) { $color = '#A1A1AA' }
    $glyphKey = $icons[$state]
    if (-not $glyphKey) { $glyphKey = 'IcoHelp' }
    $border = New-Object System.Windows.Controls.Border
    $border.CornerRadius = New-Object System.Windows.CornerRadius(12)
    $border.Background = Get-CbcBrush '#08FFFFFF'
    $border.BorderBrush = Get-CbcBrush '#12FFFFFF'
    $border.BorderThickness = New-Object System.Windows.Thickness(1)
    $border.Padding = New-CbcThickness 14 10 14 10
    $border.Margin = New-CbcThickness 0 0 0 8
    $grid = New-Object System.Windows.Controls.Grid
    foreach ($w in @('Auto', '*', 'Auto')) {
        $col = New-Object System.Windows.Controls.ColumnDefinition
        if ($w -eq 'Auto') { $col.Width = [System.Windows.GridLength]::Auto }
        [void]$grid.ColumnDefinitions.Add($col)
    }
    $glyph = New-CbcIcon -Key $glyphKey -Size 18 -Foreground $color
    $glyph.VerticalAlignment = 'Top'
    $glyph.Margin = New-CbcThickness 0 1 0 0
    [void]$grid.Children.Add($glyph)
    $sp = New-Object System.Windows.Controls.StackPanel
    $sp.Margin = New-CbcThickness 12 0 12 0
    [System.Windows.Controls.Grid]::SetColumn($sp, 1)
    [void]$sp.Children.Add((New-CbcText -Text ([string]$Item.Title) -Size 13.5 -Weight 'SemiBold'))
    $text = New-CbcText -Text ([string]$Item.Text) -Size 12.5 -Foreground 'TextSecondary' -Wrap
    $text.Margin = New-CbcThickness 0 2 0 0
    [void]$sp.Children.Add($text)
    [void]$grid.Children.Add($sp)
    if ([string]$Item.Label) {
        $icon = 'IcoShield'
        if ([string]$Item.Url) { $icon = 'IcoExternal' }
        elseif ([string](Get-CbcProp $Item 'Page' '')) { $icon = 'IcoArrowRight' }
        $btn = New-CbcButton -Text ([string]$Item.Label) -Style 'PillButton' -Icon $icon -IconSize 13
        $btn.Tag = $Item
        $btn.VerticalAlignment = 'Center'
        $btn.IsEnabled = (-not [bool]$Global:CbcSync.Busy)
        [System.Windows.Controls.Grid]::SetColumn($btn, 2)
        $btn.Add_Click({
                $it = $this.Tag
                $target = [string](Get-CbcProp $it 'Page' '')
                if ([string]$it.Url) { Open-CbcUrl ([string]$it.Url) }
                elseif ($target) { Show-CbcPage $target }
                else { Invoke-CbcReadyItems -Ids @($it.Ids) }
            })
        if (@($Item.Ids).Count -gt 0) { [void]$Global:Cbc.DynamicButtons['Ready'].Add($btn) }
        [void]$grid.Children.Add($btn)
    }
    $border.Child = $grid
    return $border
}

# Rafraîchit la carte (après l'analyse du PC, une préparation ou une clé)
function Update-CbcReadyCard {
    $rui = $Global:Cbc.ReadyUi
    if (-not $rui -or -not $rui.Rows) { return }
    $rui.Rows.Children.Clear()
    $Global:Cbc.DynamicButtons['Ready'] = New-Object System.Collections.ArrayList
    $items = @(Get-CbcReadyItems)
    $ready = Get-CbcProp $Global:Cbc.Health 'Ready' $null
    $rui.Last.Text = ''
    if ($items.Count -eq 0) {
        $rui.Summary.Text = 'Analyse du PC en cours…'
        if ($Global:Cbc.AdviceTime) { $rui.Summary.Text = "L'analyse du PC n'a pas abouti : relancez-la depuis la page Conseils." }
        $rui.Summary.Foreground = ConvertTo-CbcBrush 'TextSecondary'
        $rui.All.Visibility = 'Collapsed'
        return
    }
    foreach ($it in $items) { [void]$rui.Rows.Children.Add((New-CbcReadyRow -Item $it)) }
    $checked = @($items | Where-Object { $_.State -ne 'unknown' }).Count
    $unknown = $items.Count - $checked
    $ok = @($items | Where-Object { $_.State -eq 'ok' -or $_.State -eq 'info' }).Count
    $todo = @(Get-CbcReadyTodoIds)
    if ($checked -gt 0 -and $ok -eq $checked) {
        $rui.Summary.Text = '✓ Ce PC est prêt : tout ce qui a été vérifié est en place.'
        $rui.Summary.Foreground = Get-CbcBrush '#34D399'
    }
    else {
        $rui.Summary.Text = ('{0} point(s) prêt(s) sur {1}' -f $ok, $checked)
        if ($todo.Count -gt 0) { $rui.Summary.Text = ('{0} : « Tout préparer » s''occupe du reste, sauf la clé USB.' -f $rui.Summary.Text) }
        $rui.Summary.Foreground = Get-CbcBrush '#FBBF24'
    }
    if ($unknown -gt 0) { $rui.Summary.Text = ('{0} ({1} non vérifié(s) : lancez l''outil en administrateur).' -f $rui.Summary.Text.TrimEnd('.'), $unknown) }
    if ($todo.Count -gt 0) { $rui.All.Visibility = 'Visible' } else { $rui.All.Visibility = 'Collapsed' }
    if ($ready -and $ready.RescueKey -is [datetime]) {
        $rui.Last.Text = ('Dernière clé de secours préparée sur ce PC : {0}' -f (Format-CbcCarnetWhen -Date $ready.RescueKey))
    }
}

# Préparations à faire, dans l'ordre (sans doublon)
function Get-CbcReadyTodoIds {
    $wanted = @()
    foreach ($it in @(Get-CbcReadyItems)) {
        if ([string]$it.State -eq 'todo') { $wanted += @($it.Ids) }
    }
    $ordered = @()
    foreach ($id in @('sysprotect', 'restorepoint', 'winre', 'regbackup')) {
        if ($wanted -contains $id) { $ordered += $id }
    }
    return $ordered
}

function Invoke-CbcReadyAll {
    $ids = @(Get-CbcReadyTodoIds)
    if ($ids.Count -eq 0) { Show-CbcToast 'Tout ce qui peut être préparé est déjà en place'; return }
    Invoke-CbcReadyItems -Ids $ids
}

# Conseil « Activer », « Réactiver »… (page Conseils)
function Invoke-CbcReadyAction {
    param([string]$Id)
    $ids = @($Id)
    if ($Id -eq 'sysprotect') { $ids = @('sysprotect', 'restorepoint') }
    Invoke-CbcReadyItems -Ids $ids
}

function Invoke-CbcReadyItems {
    param([string[]]$Ids)
    $catalog = @(Get-CbcProp $Global:Cbc.Catalogs.Troubleshoot 'ready' @())
    $items = @()
    foreach ($id in @('sysprotect', 'restorepoint', 'winre', 'regbackup')) {
        if (@($Ids) -notcontains $id) { continue }
        $entry = $catalog | Where-Object { [string]$_.id -eq $id } | Select-Object -First 1
        if ($entry) { $items += $entry }
    }
    if ($items.Count -eq 0) { Show-CbcToast 'Rien à préparer' 'info'; return }
    $Global:Cbc.PendingReady = $items
    $content = New-Object System.Windows.Controls.StackPanel
    foreach ($it in $items) {
        $row = New-Object System.Windows.Controls.StackPanel
        $row.Margin = New-CbcThickness 0 4 0 8
        $line = New-Object System.Windows.Controls.StackPanel
        $line.Orientation = 'Horizontal'
        [void]$line.Children.Add((New-CbcIcon -Key 'IcoCheck' -Size 15 -Foreground '#34D399'))
        $name = New-CbcText -Text ([string]$it.name) -Size 13.5 -Weight 'SemiBold'
        $name.Margin = New-CbcThickness 10 0 0 0
        [void]$line.Children.Add($name)
        [void]$row.Children.Add($line)
        $desc = New-CbcText -Text ([string]$it.desc) -Size 12 -Foreground '#9A9AA6' -Wrap
        $desc.Margin = New-CbcThickness 25 2 0 0
        [void]$row.Children.Add($desc)
        [void]$content.Children.Add($row)
    }
    $msg = "Ces réglages de Windows vont être mis en place. Rien n'est effacé et cela prend une à deux minutes."
    Show-CbcDialog -Title 'Prêt en cas de panne' -Message $msg -Icon 'IcoShield' -Gradient 'GradGreen' -Content @($content) `
        -PrimaryText 'Préparer' -OnPrimary {
        $Global:CbcSync.Data.Ready = $null
        Start-CbcTask -Title 'Prêt en cas de panne' -CarnetKey 'ready' -Script $Global:CbcScripts.Ready `
            -Arguments @{ Items = @($Global:Cbc.PendingReady) } -OnComplete { Receive-CbcReady }
    }
}

# Fin de la préparation : nouvel état du PC, conseils et carte à jour
function Receive-CbcReady {
    $h = $Global:Cbc.Health
    $ready = $Global:CbcSync.Data.Ready
    if ($h -and $ready) {
        $h.Ready = $ready
        $h.RestorePointChecked = [bool]$ready.RestoreChecked
        $h.LastRestorePoint = $ready.LastRestorePoint
    }
    # Mode démo : rien n'a été modifié, la carte montre le résultat simulé
    if ($Global:Cbc.Demo -and $h -and $h.Ready) {
        foreach ($it in @($Global:Cbc.PendingReady)) {
            switch ([string]$it.id) {
                'sysprotect' { $h.Ready.SysProtect = 'on' }
                'winre' { $h.Ready.WinRe = 'on' }
                'regbackup' { $h.Ready.RegBackup = 'on' }
                'restorepoint' { $h.RestorePointChecked = $true; $h.LastRestorePoint = Get-Date }
            }
        }
    }
    try { Update-CbcAdvice } catch { Write-CbcLog ('Conseils : {0}' -f $_.Exception.Message) 'WARN' }
}

# Point de restauration créé (bouton « Créer » des conseils ou de la barre du bas)
function Receive-CbcRestoreDone {
    $ok = @($Global:CbcSync.Results.ToArray() | Where-Object { [string]$_.Status -eq 'OK' }).Count -gt 0
    $h = $Global:Cbc.Health
    if (-not $ok -or -not $h) { return }
    $now = Get-Date
    $h.LastRestorePoint = $now
    $h.RestorePointChecked = $true
    $ready = Get-CbcProp $h 'Ready' $null
    if ($ready) {
        $ready.LastRestorePoint = $now
        $ready.RestoreChecked = $true
        # Créer un point active la protection du système
        if ([string]$ready.SysProtect -eq 'off') { $ready.SysProtect = 'on' }
    }
    try { Update-CbcAdvice } catch { Write-CbcLog ('Conseils : {0}' -f $_.Exception.Message) 'WARN' }
}

# ---------------------------------------------------------------------
#  Clé de secours USB
# ---------------------------------------------------------------------
# Clés branchées (à l'ouverture de la page Dépannage et avec « Actualiser »)
function Update-CbcUsbList {
    $rui = $Global:Cbc.ReadyUi
    if (-not $rui -or -not $rui.Usb) { return }
    $rui.Usb.Children.Clear()
    $Global:Cbc.DynamicButtons['Usb'] = New-Object System.Collections.ArrayList
    $drives = @()
    try { $drives = @(Get-CbcUsbDrives) } catch { Write-CbcLog ('Clés USB : {0}' -f $_.Exception.Message) 'WARN' }
    $Global:Cbc.UsbDrives = $drives
    if ($drives.Count -eq 0) {
        [void]$rui.Usb.Children.Add((New-CbcNote -Text 'Aucune clé USB détectée : branchez une clé (8 Go ou plus, 32 Go pour sauvegarder des photos), puis cliquez sur « Actualiser ».' -Color '#60A5FA' -Icon 'IcoInfo'))
        return
    }
    foreach ($d in $drives) { [void]$rui.Usb.Children.Add((New-CbcUsbRow -Drive $d)) }
}

# Nom affiché d'une clé : « E: · KINGSTON (DataTraveler 3.0) »
function Get-CbcUsbName {
    param($Drive)
    $parts = @([string]$Drive.Letter)
    $label = [string]$Drive.Label
    $model = [string]$Drive.Model
    if ($label) { $parts += $label }
    if ($model -and $model -ne $label) { $parts += $model }
    if ($parts.Count -eq 1) { $parts += 'Clé USB' }
    return ($parts -join ' · ')
}

function New-CbcUsbRow {
    param($Drive)
    $hasKey = [bool][string]$Drive.KeyVersion
    $gradient = 'GradSlate'
    if ($hasKey) { $gradient = 'GradGreen' }
    $facts = @(('{0:N1} Go' -f [double]$Drive.SizeGB), ('{0:N1} Go libres' -f [double]$Drive.FreeGB))
    if ([string]$Drive.FileSystem) { $facts += [string]$Drive.FileSystem }
    $desc = $facts -join ' · '
    $notes = @()
    if ($hasKey) { $notes += ('Menu de secours v{0} déjà présent sur cette clé.' -f $Drive.KeyVersion) }
    if ([string]$Drive.FileSystem -eq 'FAT32') { $notes += 'En FAT32, les fichiers de plus de 4 Go (vidéos) ne pourront pas y être sauvegardés.' }
    if ([double]$Drive.SizeGB -lt 7.5) { $notes += 'Petite clé : assez pour les bilans, un peu juste pour sauvegarder des photos.' }
    $extra = $null
    if ($notes.Count -gt 0) {
        $extra = New-CbcText -Text ($notes -join ' ') -Size 11.5 -Foreground 'TextMuted' -Wrap
        $extra.Margin = New-CbcThickness 0 6 0 0
    }
    $label = 'Préparer cette clé'
    if ($hasKey) { $label = 'Mettre à jour la clé' }
    $btn = New-CbcButton -Text $label -Style 'PillButton' -Icon 'IcoDownload' -IconSize 13
    $btn.Tag = [string]$Drive.Letter
    $btn.IsEnabled = (-not [bool]$Global:CbcSync.Busy)
    $btn.Add_Click({ Invoke-CbcRescueKey -Letter ([string]$this.Tag) })
    [void]$Global:Cbc.DynamicButtons['Usb'].Add($btn)
    $card = New-CbcActionCard -Icon 'IcoDrive' -Gradient $gradient -Title (Get-CbcUsbName $Drive) -Description $desc -Buttons @($btn) -Extra $extra
    $card.Margin = New-CbcThickness 0 0 0 10
    return $card
}

function Invoke-CbcRescueKey {
    param([string]$Letter)
    $drive = @($Global:Cbc.UsbDrives) | Where-Object { [string]$_.Letter -eq $Letter } | Select-Object -First 1
    if (-not $drive) { Show-CbcToast 'Clé introuvable : cliquez sur « Actualiser »' 'warn'; return }
    $content = New-Object System.Collections.ArrayList
    [void]$content.Add((New-CbcBulletList -Items @(
                'SECOURS.cmd : le menu de secours (bilan, sauvegarde, réparations)',
                "LISEZ-MOI.txt : le mode d'emploi",
                'ClickByChris-Secours : la fiche de ce PC, puis les bilans et les sauvegardes')))
    $Global:Cbc.RescueBitLockerCheck = $null
    $ready = Get-CbcProp $Global:Cbc.Health 'Ready' $null
    if ((@('on', 'paused', 'progress') -contains [string](Get-CbcProp $ready 'BitLocker' '')) -and [bool](Get-CbcProp $ready 'BitLockerRecovery' $false)) {
        $sub = "Le menu de secours pourra alors déverrouiller le disque tout seul. Attention : avec cette clé USB et le PC, on peut lire vos fichiers. Rangez-la en lieu sûr, pas avec le PC."
        $cb = New-CbcCheckRow -Text 'Enregistrer aussi la clé de récupération BitLocker de ce PC' -SubText $sub
        $cb.Margin = New-CbcThickness 0 12 0 0
        $Global:Cbc.RescueBitLockerCheck = $cb
        [void]$content.Add($cb)
    }
    $msg = "Le menu de secours Click by Chris va être copié sur {0}. Rien n'est effacé : deux fichiers et un dossier sont ajoutés." -f (Get-CbcUsbName $drive)
    if ([string]$drive.KeyVersion) { $msg = "{0} Le menu déjà présent (version {1}) est remplacé ; les bilans et sauvegardes sont gardés." -f $msg, $drive.KeyVersion }
    $Global:Cbc.PendingRescueDrive = [string]$drive.Letter
    Show-CbcDialog -Title 'Préparer la clé de secours' -Message $msg -Icon 'IcoDrive' -Gradient 'GradGreen' -Content @($content.ToArray()) `
        -PrimaryText 'Préparer' -OnPrimary {
        $save = $false
        if ($Global:Cbc.RescueBitLockerCheck -and $Global:Cbc.RescueBitLockerCheck.IsChecked -eq $true) { $save = $true }
        $info = $Global:Cbc.SystemInfo
        $pc = ''
        $os = ''
        if ($info) {
            $pc = ('{0} {1}' -f $info.Manufacturer, $info.Model).Trim()
            $os = Join-CbcParts -Parts @([string]$info.OsName, [string]$info.OsDisplayVersion)
        }
        $app = '{0} {1}' -f $Global:Cbc.Settings.app.name, $Global:Cbc.Settings.app.version
        Start-CbcTask -Title 'Clé de secours' -CarnetKey 'rescue-key' -Script $Global:CbcScripts.RescueKey `
            -Arguments @{ Drive = $Global:Cbc.PendingRescueDrive; PcLabel = $pc; OsLabel = $os; AppLabel = $app; SaveBitLocker = $save } `
            -OnComplete { Receive-CbcRescueKey }
    }
}

function Receive-CbcRescueKey {
    $ok = @($Global:CbcSync.Results.ToArray() | Where-Object { [string]$_.Name -eq 'Clé de secours' -and [string]$_.Status -eq 'OK' }).Count -gt 0
    $ready = Get-CbcProp $Global:Cbc.Health 'Ready' $null
    if ($ok -and $ready) { $ready.RescueKey = Get-Date }
    if ($ok) {
        try { Update-CbcAdvice } catch { Write-CbcLog ('Conseils : {0}' -f $_.Exception.Message) 'WARN' }
    }
    Update-CbcUsbList
}

# Liste numérotée (mode d'emploi)
function New-CbcStepList {
    param([string[]]$Steps)
    $sp = New-Object System.Windows.Controls.StackPanel
    $n = 0
    foreach ($s in @($Steps | Where-Object { $_ })) {
        $n++
        $grid = New-Object System.Windows.Controls.Grid
        $grid.Margin = New-CbcThickness 0 4 0 6
        $c0 = New-Object System.Windows.Controls.ColumnDefinition
        $c0.Width = New-Object System.Windows.GridLength(28)
        $c1 = New-Object System.Windows.Controls.ColumnDefinition
        [void]$grid.ColumnDefinitions.Add($c0)
        [void]$grid.ColumnDefinitions.Add($c1)
        $num = New-CbcText -Text ('{0}.' -f $n) -Size 13.5 -Weight 'Bold' -Foreground '#A78BFA'
        $num.VerticalAlignment = 'Top'
        [void]$grid.Children.Add($num)
        $t = New-CbcText -Text $s -Size 13 -Foreground '#E4E4E7' -Wrap
        $t.VerticalAlignment = 'Top'
        [System.Windows.Controls.Grid]::SetColumn($t, 1)
        [void]$grid.Children.Add($t)
        [void]$sp.Children.Add($grid)
    }
    return $sp
}

function Show-CbcRescueHelp {
    $rescue = Get-CbcProp $Global:Cbc.Catalogs.Troubleshoot 'rescue' $null
    $steps = New-CbcStepList -Steps @(Get-CbcProp $rescue 'steps' @())
    $msg = "Le jour où Windows ne démarre plus :"
    Show-CbcDialog -Title "Clé de secours : mode d'emploi" -Message $msg -Icon 'IcoBook' -Gradient 'GradGreen' -Content @($steps) `
        -PrimaryText 'Compris' -SecondaryText 'Mode d''emploi complet' -OnSecondary {
        $path = Join-Path $Global:Cbc.Root 'secours\LISEZ-MOI.txt'
        if (Test-Path -LiteralPath $path) { Start-CbcUserProcess $path }
        else { Show-CbcToast 'Mode d''emploi introuvable (dossier secours)' 'error' }
    }
}

# Assistant de Microsoft « Créer un lecteur de récupération » (efface la clé)
function Open-CbcRecoveryDrive {
    $rescue = Get-CbcProp $Global:Cbc.Catalogs.Troubleshoot 'rescue' $null
    Show-CbcDialog -Title 'Lecteur de récupération Windows' -Message ([string](Get-CbcProp $rescue 'recoveryDrive' '')) -Icon 'IcoDrive' -Gradient 'GradBlue' `
        -PrimaryText "Ouvrir l'assistant" -OnPrimary {
        if ($Global:Cbc.Demo) { Show-CbcToast "Mode démo : l'assistant de Microsoft n'est pas ouvert" 'info'; return }
        $exe = Join-Path $env:WINDIR 'System32\RecoveryDrive.exe'
        if (-not (Test-Path -LiteralPath $exe)) { Show-CbcToast 'Assistant introuvable sur ce Windows' 'error'; return }
        try { Start-Process -FilePath $exe -ErrorAction Stop }
        catch { Show-CbcToast ("Impossible d'ouvrir l'assistant : {0}" -f $_.Exception.Message) 'error' }
    }
}
