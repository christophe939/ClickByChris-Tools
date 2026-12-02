# =====================================================================
#  Carnet d'entretien
#  - Ce que Windows a déjà noté : mises à jour, antivirus Microsoft
#    Defender, optimisation des disques, point de restauration, démarrage
#    et installation de Windows (lu pendant l'analyse du PC).
#  - Ce qui a été fait avec l'outil : %ProgramData%\ClickByChris\carnet.json,
#    gardé sur le PC (rien n'est envoyé). En mode démo, rien n'est écrit.
# =====================================================================

function Get-CbcCarnetPath {
    return (Join-Path (Join-Path $env:ProgramData 'ClickByChris') 'carnet.json')
}

# Nombre d'entrées gardées (les plus récentes)
function Get-CbcCarnetMax {
    return 300
}

# Date écrite dans le carnet : texte ISO (lisible et identique en PowerShell 5.1 et 7)
function ConvertFrom-CbcCarnetDate {
    param($Value)
    if ($Value -is [datetime]) { return $Value }
    $text = [string]$Value
    if (-not $text) { return $null }
    $parsed = [datetime]::MinValue
    if ([datetime]::TryParseExact($text, 'yyyy-MM-ddTHH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$parsed)) { return $parsed }
    if ([datetime]::TryParse($text, [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$parsed)) { return $parsed }
    return $null
}

# Entrées brutes du fichier (dans l'ordre d'écriture)
function Read-CbcCarnetRaw {
    $entries = New-Object System.Collections.ArrayList
    $path = Get-CbcCarnetPath
    if (-not (Test-Path -LiteralPath $path)) { return $entries.ToArray() }
    try {
        $data = Read-CbcJson $path
        foreach ($e in @(Get-CbcProp $data 'entries' @())) { if ($e) { [void]$entries.Add($e) } }
    }
    catch {
        # Fichier abîmé : on le met de côté au lieu de l'écraser
        Write-CbcLog ("Carnet d'entretien illisible, copie mise de côté : {0}" -f $_.Exception.Message) 'WARN'
        try { Move-Item -LiteralPath $path -Destination ('{0}.illisible-{1}' -f $path, (Get-Date -Format 'yyyyMMdd_HHmmss')) -Force } catch { }
        $entries.Clear()
    }
    return $entries.ToArray()
}

# Entrées du carnet, de la plus récente à la plus ancienne
function Read-CbcCarnet {
    $list = New-Object System.Collections.ArrayList
    foreach ($e in @(Read-CbcCarnetRaw)) {
        $date = ConvertFrom-CbcCarnetDate (Get-CbcProp $e 'date' $null)
        if (-not $date) { continue }
        [void]$list.Add([pscustomobject]@{
                Date    = $date
                Key     = [string](Get-CbcProp $e 'key' '')
                Title   = [string](Get-CbcProp $e 'title' '')
                Status  = [string](Get-CbcProp $e 'status' 'OK')
                Detail  = [string](Get-CbcProp $e 'detail' '')
                Items   = @(Get-CbcProp $e 'items' @())
                Version = [string](Get-CbcProp $e 'version' '')
            })
    }
    return @($list | Sort-Object Date -Descending)
}

# Nouvelle entrée (le fichier garde les entrées les plus récentes)
function New-CbcCarnetEntry {
    param([string]$Key, [string]$Title, [string]$Status = 'OK', [string]$Detail = '', [string[]]$Items = @(), [string]$Version = '')
    return [pscustomobject]@{
        Date    = (Get-Date)
        Key     = $Key
        Title   = $Title
        Status  = $Status
        Detail  = $Detail
        Items   = @($Items | Where-Object { $_ } | Select-Object -First 30)
        Version = $Version
    }
}

function Add-CbcCarnetEntry {
    param([Parameter(Mandatory = $true)]$Entry)
    $entries = New-Object System.Collections.ArrayList
    foreach ($e in @(Read-CbcCarnetRaw)) { [void]$entries.Add($e) }
    [void]$entries.Add([ordered]@{
            date    = ([datetime]$Entry.Date).ToString('yyyy-MM-ddTHH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture)
            key     = [string]$Entry.Key
            title   = [string]$Entry.Title
            status  = [string]$Entry.Status
            detail  = [string]$Entry.Detail
            items   = @($Entry.Items)
            version = [string]$Entry.Version
        })
    $max = Get-CbcCarnetMax
    $start = [Math]::Max(0, $entries.Count - $max)
    $kept = @($entries.GetRange($start, $entries.Count - $start))
    Save-CbcJson -Object ([ordered]@{ version = 1; entries = $kept }) -Path (Get-CbcCarnetPath)
}

function Clear-CbcCarnet {
    $path = Get-CbcCarnetPath
    if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force }
}

# Résultat global d'une tâche : ERROR si une erreur, WARN si un avertissement,
# SKIP si tout a été passé, sinon OK
function Get-CbcCarnetStatus {
    param([object[]]$Results)
    $statuses = New-Object System.Collections.Generic.List[string]
    foreach ($r in @($Results)) { if ($r) { [void]$statuses.Add([string]$r.Status) } }
    if ($statuses.Count -eq 0) { return 'OK' }
    if ($statuses.Contains('ERROR')) { return 'ERROR' }
    if ($statuses.Contains('WARN')) { return 'WARN' }
    foreach ($s in $statuses) { if ($s -ne 'SKIP') { return 'OK' } }
    return 'SKIP'
}

# Détail d'une tâche : le message du résultat s'il n'y en a qu'un, sinon le décompte
function Format-CbcCarnetDetail {
    param([object[]]$Results)
    $list = @($Results | Where-Object { $_ })
    if ($list.Count -eq 1) { return [string]$list[0].Detail }
    $ok = 0
    $warn = 0
    $err = 0
    $skip = 0
    foreach ($r in $list) {
        switch ([string]$r.Status) {
            'OK' { $ok++ }
            'WARN' { $warn++ }
            'ERROR' { $err++ }
            'SKIP' { $skip++ }
        }
    }
    $parts = New-Object System.Collections.Generic.List[string]
    if ($ok -gt 0) { [void]$parts.Add(('{0} réussi(s)' -f $ok)) }
    if ($warn -gt 0) { [void]$parts.Add(('{0} à vérifier' -f $warn)) }
    if ($err -gt 0) { [void]$parts.Add(('{0} en erreur' -f $err)) }
    if ($skip -gt 0) { [void]$parts.Add(('{0} passé(s)' -f $skip)) }
    return ($parts -join ' · ')
}

# Lignes de détail gardées dans le carnet (« ✓ Google Chrome », « ⚠ VLC : … »)
function Format-CbcCarnetItems {
    param([object[]]$Results)
    $lines = New-Object System.Collections.Generic.List[string]
    foreach ($r in @($Results)) {
        if (-not $r -or $lines.Count -ge 30) { continue }
        $mark = '✓'
        switch ([string]$r.Status) {
            'WARN' { $mark = '⚠' }
            'ERROR' { $mark = '✗' }
            'SKIP' { $mark = '–' }
        }
        $line = ('{0} {1}' -f $mark, [string]$r.Name)
        if ([string]$r.Detail) { $line = ('{0} : {1}' -f $line, [string]$r.Detail) }
        if ($line.Length -gt 160) { $line = $line.Substring(0, 157) + '…' }
        [void]$lines.Add($line)
    }
    return $lines.ToArray()
}

# Dernière entrée pour une action (clé), ou $null
function Get-CbcCarnetLast {
    param([object[]]$Entries, [string]$Key)
    foreach ($e in @($Entries)) { if ($e -and [string]$e.Key -eq $Key) { return $e } }
    return $null
}

# « aujourd'hui », « hier », « il y a 3 jours », « il y a 2 mois », « il y a plus d'un an »
function Format-CbcAgo {
    param($Date)
    if (-not ($Date -is [datetime])) { return '' }
    $days = [int][Math]::Floor(((Get-Date).Date - $Date.Date).TotalDays)
    if ($days -le 0) { return "aujourd'hui" }
    if ($days -eq 1) { return 'hier' }
    if ($days -lt 30) { return ('il y a {0} jours' -f $days) }
    $months = [int][Math]::Floor($days / 30.4)
    if ($months -lt 12) {
        if ($months -le 1) { return 'il y a 1 mois' }
        return ('il y a {0} mois' -f $months)
    }
    $years = [int][Math]::Floor($days / 365.25)
    if ($years -le 1) { return 'il y a plus d''un an' }
    return ('il y a {0} ans' -f $years)
}

# ---------- Ce que Windows a déjà noté ----------
# State : 'ok' (récent), 'old' (à surveiller), 'info' (simple repère) ou 'unknown'
function New-CbcWinCarnetItem {
    param([string]$Key, [string]$Title, [string]$Icon, $Date, [int]$MaxDays = 0, [string]$Detail = '', [string]$Missing = 'Non disponible sur ce PC')
    $when = $null
    if ($Date -is [datetime] -and $Date.Year -gt 2000) { $when = $Date }
    $state = 'unknown'
    $days = -1
    if ($when) {
        $days = [int][Math]::Floor(((Get-Date) - $when).TotalDays)
        if ($days -lt 0) { $days = 0 }
        $state = 'info'
        if ($MaxDays -gt 0) {
            $state = 'ok'
            if ($days -gt $MaxDays) { $state = 'old' }
        }
    }
    return [pscustomobject]@{
        Key     = $Key
        Title   = $Title
        Icon    = $Icon
        Date    = $when
        Days    = $days
        MaxDays = $MaxDays
        State   = $state
        Detail  = $Detail
        Missing = $Missing
    }
}

# Date renvoyée par Windows Update (en UTC) ; les dates « jamais » sont écartées
function ConvertFrom-CbcUpdateDate {
    param($Value)
    if (-not ($Value -is [datetime]) -or $Value.Year -le 2000) { return $null }
    return ([datetime]::SpecifyKind($Value, [System.DateTimeKind]::Utc)).ToLocalTime()
}

function Get-CbcWindowsCarnet {
    param($Health = $null)
    $items = New-Object System.Collections.ArrayList

    # Windows Update : dernière installation et dernière recherche réussies
    $wuInstall = $null
    $wuSearch = $null
    try {
        $results = (New-Object -ComObject Microsoft.Update.AutoUpdate).Results
        $wuInstall = ConvertFrom-CbcUpdateDate $results.LastInstallationSuccessDate
        $wuSearch = ConvertFrom-CbcUpdateDate $results.LastSearchSuccessDate
    }
    catch { }
    $installDetail = 'Dernière installation réussie par Windows Update'
    if (-not $wuInstall -and $Health) {
        $wuInstall = Get-CbcProp $Health 'LastUpdate' $null
        $installDetail = 'Dernière mise à jour listée par Windows'
    }
    [void]$items.Add((New-CbcWinCarnetItem -Key 'wu-install' -Title 'Mises à jour Windows installées' -Icon 'IcoDownload' -Date $wuInstall -MaxDays 45 -Detail $installDetail))
    [void]$items.Add((New-CbcWinCarnetItem -Key 'wu-search' -Title 'Recherche de mises à jour' -Icon 'IcoSearch' -Date $wuSearch -MaxDays 14 -Detail 'Dernière recherche réussie par Windows Update'))

    # Microsoft Defender : dernière analyse et définitions
    $scan = $null
    $scanKind = ''
    $signatures = $null
    $missing = 'Non disponible sur ce PC'
    try {
        $mp = Get-MpComputerStatus -ErrorAction Stop
        if ($mp.AntivirusEnabled) {
            foreach ($pair in @(@($mp.QuickScanEndTime, 'analyse rapide'), @($mp.FullScanEndTime, 'analyse complète'))) {
                $end = $pair[0]
                if ($end -is [datetime] -and $end.Year -gt 2000 -and (-not $scan -or $end -gt $scan)) {
                    $scan = $end
                    $scanKind = $pair[1]
                }
            }
            $signatures = $mp.AntivirusSignatureLastUpdated
        }
        else { $missing = 'Microsoft Defender est désactivé (un autre antivirus est peut-être installé)' }
    }
    catch { $missing = 'Microsoft Defender ne répond pas (un autre antivirus est peut-être installé)' }
    $scanDetail = 'Dernière analyse de Microsoft Defender'
    if ($scanKind) { $scanDetail = ('Dernière {0} de Microsoft Defender' -f $scanKind) }
    [void]$items.Add((New-CbcWinCarnetItem -Key 'defender-scan' -Title 'Analyse antivirus' -Icon 'IcoShield' -Date $scan -MaxDays 14 -Detail $scanDetail -Missing $missing))
    [void]$items.Add((New-CbcWinCarnetItem -Key 'defender-signatures' -Title 'Définitions antivirus' -Icon 'IcoShield' -Date $signatures -MaxDays 7 -Detail 'Dernière mise à jour des définitions de Microsoft Defender' -Missing $missing))

    # Optimisation des disques (défragmentation ou TRIM, planifiée par Windows)
    $defrag = $null
    try {
        $task = Get-ScheduledTaskInfo -TaskPath '\Microsoft\Windows\Defrag\' -TaskName 'ScheduledDefrag' -ErrorAction Stop
        if ($task.LastRunTime -is [datetime]) { $defrag = $task.LastRunTime }
    }
    catch { }
    [void]$items.Add((New-CbcWinCarnetItem -Key 'defrag' -Title 'Optimisation des disques' -Icon 'IcoDrive' -Date $defrag -MaxDays 35 -Detail 'Défragmentation ou TRIM faits automatiquement par Windows' -Missing 'Jamais faite par la tâche planifiée de Windows'))

    # Point de restauration (lu en administrateur pendant le bilan de santé)
    $restore = $null
    $restoreMissing = 'Aucun point de restauration trouvé'
    if ($Health) {
        $restore = Get-CbcProp $Health 'LastRestorePoint' $null
        if (-not [bool](Get-CbcProp $Health 'RestorePointChecked' $false)) { $restoreMissing = "Lisible seulement en lançant l'outil en administrateur" }
    }
    [void]$items.Add((New-CbcWinCarnetItem -Key 'restore' -Title 'Point de restauration' -Icon 'IcoRestore' -Date $restore -MaxDays 30 -Detail 'Dernier point de restauration du système' -Missing $restoreMissing))

    # Démarrage et installation de Windows
    $boot = $null
    if ($Health) { $boot = Get-CbcProp $Health 'LastBoot' $null }
    $installed = $null
    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
        if (-not $boot -and $os.LastBootUpTime) { $boot = [datetime]$os.LastBootUpTime }
        if ($os.InstallDate) { $installed = [datetime]$os.InstallDate }
    }
    catch { }
    [void]$items.Add((New-CbcWinCarnetItem -Key 'boot' -Title 'Dernier redémarrage' -Icon 'IcoRefresh' -Date $boot -MaxDays 7 -Detail 'Un redémarrage régulier termine les mises à jour'))
    [void]$items.Add((New-CbcWinCarnetItem -Key 'install' -Title 'Windows installé' -Icon 'IcoMonitor' -Date $installed -Detail 'Installation ou dernière grosse mise à jour de Windows'))
    return $items.ToArray()
}
