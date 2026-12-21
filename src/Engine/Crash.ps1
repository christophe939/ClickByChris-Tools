# =====================================================================
#  Click by Chris Tools - Pourquoi mon PC a planté ?
#  Lit les journaux de Windows, en lecture seule : écrans bleus, arrêts
#  brutaux, erreurs matérielles (WHEA), erreurs de disque, pilote
#  graphique qui ne répond plus, applications qui plantent, mises à jour
#  en échec, et les fichiers Minidump (en administrateur).
#  Codes d'écran bleu, causes et conseils : config\plantages.json.
# =====================================================================

# Requête XPath sur un journal : la liste des événements, et si le journal a pu être lu
function Get-CbcEventsXPath {
    param([string]$Log, [string]$XPath, [int]$Max = 200)
    $r = @{ Ok = $true; Events = @() }
    try { $r.Events = @(Get-WinEvent -LogName $Log -FilterXPath $XPath -MaxEvents $Max -ErrorAction Stop) }
    catch {
        # « Aucun événement trouvé » est une erreur pour Get-WinEvent : ce n'en est pas une ici
        if ([string]$_.FullyQualifiedErrorId -notlike 'NoMatchingEventsFound*') { $r.Ok = $false }
    }
    return $r
}

# Données nommées d'un événement (<Data Name="…">), quelle que soit la langue de Windows
function Get-CbcEventData {
    param($Record)
    $data = @{}
    try {
        $xml = [xml]$Record.ToXml()
        $i = 0
        foreach ($node in @($xml.Event.EventData.Data)) {
            if ($null -eq $node) { continue }
            $i++
            # <Data>texte</Data> sans nom : PowerShell le donne directement comme texte
            if ($node -is [string]) { $data[('param{0}' -f $i)] = $node; continue }
            $key = [string]$node.Name
            if (-not $key) { $key = 'param{0}' -f $i }
            $data[$key] = [string]$node.'#text'
        }
    }
    catch { }
    return $data
}

# Code d'écran bleu au format 0x0000009F
function Format-CbcBugCheck {
    param([uint64]$Code)
    if ($Code -gt [uint32]::MaxValue) { return ('0x{0:X}' -f $Code) }
    return ('0x{0:X8}' -f $Code)
}

# Fiche d'un code d'écran bleu dans le catalogue (nom, cause, explication)
function Get-CbcBugCheckInfo {
    param($Catalog, [string]$Code)
    foreach ($c in @(Get-CbcProp $Catalog 'codes' @())) {
        if ([string]$c.code -eq $Code) { return $c }
    }
    return $null
}

# Code d'écran bleu lu dans l'en-tête d'un fichier .dmp (Minidump ou MEMORY.DMP)
function Get-CbcDumpBugCheck {
    param([string]$Path)
    $stream = $null
    try {
        $stream = New-Object System.IO.FileStream($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        $buffer = New-Object byte[] 64
        if ($stream.Read($buffer, 0, 64) -lt 64) { return $null }
        $sig = [System.Text.Encoding]::ASCII.GetString($buffer, 0, 8)
        if ($sig -eq 'PAGEDU64') { return [uint64][System.BitConverter]::ToUInt32($buffer, 0x38) }
        if ($sig -eq 'PAGEDUMP') { return [uint64][System.BitConverter]::ToUInt32($buffer, 0x20) }
    }
    catch { }
    finally { if ($stream) { $stream.Dispose() } }
    return $null
}

# Nouvelle ligne du rapport
function New-CbcCrashItem {
    param([datetime]$Time, [string]$Kind, [string]$Category, [string]$Title, [string]$Text = '', [string]$Code = '', [string]$Source = '')
    return [pscustomobject]@{
        Time     = $Time
        Kind     = $Kind
        Category = $Category
        Title    = $Title
        Text     = $Text
        Code     = $Code
        Source   = $Source
    }
}

# Rapport complet : événements, compteurs, cause la plus probable
function Get-CbcCrashReport {
    param($Catalog, [object[]]$Updates = @())
    $days = [int](Get-CbcProp $Catalog 'days' 30)
    if ($days -le 0) { $days = 30 }
    $since = (Get-Date).AddDays(-$days)
    $window = 'TimeCreated[timediff(@SystemTime) <= {0}]' -f ([int64]$days * 86400000)
    $items = New-Object System.Collections.ArrayList
    $unreadable = New-Object System.Collections.Generic.List[string]

    # 1. Écrans bleus notés par Windows au redémarrage suivant
    Set-CbcProgress 10 'Écrans bleus…'
    $bsod = Get-CbcEventsXPath -Log 'System' -XPath ("*[System[Provider[@Name='Microsoft-Windows-WER-SystemErrorReporting' or @Name='BugCheck'] and EventID=1001 and {0}]]" -f $window)
    if (-not $bsod.Ok) { [void]$unreadable.Add('écrans bleus') }
    foreach ($e in $bsod.Events) {
        $data = Get-CbcEventData $e
        $raw = ''
        foreach ($k in @('param1', 'BugcheckCode')) { if ($data.ContainsKey($k) -and $data[$k]) { $raw = $data[$k]; break } }
        $m = [regex]::Match($raw, '0x([0-9A-Fa-f]{1,16})')
        $code = ''
        if ($m.Success) { $code = Format-CbcBugCheck ([Convert]::ToUInt64($m.Groups[1].Value, 16)) }
        [void]$items.Add((New-CbcCrashItem -Time $e.TimeCreated -Kind 'bsod' -Category '' -Title 'Écran bleu' -Code $code -Source 'journal'))
    }

    # 2. Redémarrages sans arrêt propre (Kernel-Power 41)
    Set-CbcProgress 25 'Arrêts brutaux…'
    $power = Get-CbcEventsXPath -Log 'System' -XPath ("*[System[Provider[@Name='Microsoft-Windows-Kernel-Power'] and EventID=41 and {0}]]" -f $window)
    if (-not $power.Ok) { [void]$unreadable.Add('arrêts brutaux') }
    foreach ($e in $power.Events) {
        $data = Get-CbcEventData $e
        $bug = [uint64]0
        if ($data['BugcheckCode']) { try { $bug = [uint64]$data['BugcheckCode'] } catch { $bug = 0 } }
        if ($bug -gt 0) {
            # Écran bleu : déjà noté par l'événement 1001, sinon on le garde ici
            $code = Format-CbcBugCheck $bug
            $twin = @($items | Where-Object { $_.Kind -eq 'bsod' -and [Math]::Abs(($_.Time - $e.TimeCreated).TotalMinutes) -le 20 })
            if ($twin.Count -eq 0) { [void]$items.Add((New-CbcCrashItem -Time $e.TimeCreated -Kind 'bsod' -Category '' -Title 'Écran bleu' -Code $code -Source 'journal')) }
            continue
        }
        $text = "Le PC s'est arrêté sans passer par « Arrêter » : coupure de courant, blocage complet, surchauffe ou alimentation."
        $button = [string]$data['PowerButtonTimestamp']
        if ($button -and $button -ne '0') { $text = "Le bouton d'alimentation a été maintenu pour forcer l'arrêt : le PC était sans doute bloqué." }
        [void]$items.Add((New-CbcCrashItem -Time $e.TimeCreated -Kind 'power' -Category 'coupure' -Title 'Arrêt brutal' -Text $text))
    }

    # 3. Fichiers Minidump (si les journaux ont été vidés) : administrateur seulement
    Set-CbcProgress 40 'Fichiers des écrans bleus…'
    $dumps = @()
    $dumpDir = Join-Path $env:WINDIR 'Minidump'
    if ((Test-CbcAdmin) -and (Test-Path -LiteralPath $dumpDir)) {
        $dumps = @(Get-ChildItem -LiteralPath $dumpDir -Filter '*.dmp' -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -ge $since })
    }
    foreach ($f in $dumps) {
        $twin = @($items | Where-Object { $_.Kind -eq 'bsod' -and [Math]::Abs(($_.Time - $f.LastWriteTime).TotalMinutes) -le 20 })
        $bug = Get-CbcDumpBugCheck -Path $f.FullName
        $code = ''
        if ($null -ne $bug -and $bug -gt 0) { $code = Format-CbcBugCheck $bug }
        if ($twin.Count -gt 0) {
            if (-not $twin[0].Code -and $code) { $twin[0].Code = $code }
            $twin[0].Source = 'journal + {0}' -f $f.Name
            continue
        }
        [void]$items.Add((New-CbcCrashItem -Time $f.LastWriteTime -Kind 'bsod' -Category '' -Title 'Écran bleu' -Code $code -Source $f.Name))
    }

    # 4. Erreurs matérielles graves (WHEA)
    Set-CbcProgress 50 'Erreurs matérielles…'
    $whea = Get-CbcEventsXPath -Log 'System' -XPath ("*[System[Provider[@Name='Microsoft-Windows-WHEA-Logger'] and (Level=1 or Level=2) and {0}]]" -f $window)
    foreach ($e in $whea.Events) {
        [void]$items.Add((New-CbcCrashItem -Time $e.TimeCreated -Kind 'whea' -Category 'materiel' -Title 'Erreur matérielle' `
                    -Text ('Le matériel a signalé une erreur grave (événement WHEA {0}).' -f $e.Id)))
    }

    # 5. Disque : secteurs illisibles, délais dépassés, système de fichiers abîmé
    Set-CbcProgress 60 'Erreurs de disque…'
    # Trois requêtes simples (une requête trop longue est refusée par Windows),
    # puis seulement les événements qui signalent un vrai problème
    $diskEvents = New-Object System.Collections.ArrayList
    $groups = @(
        @("Provider[@Name='disk']", @(7, 11, 15, 51, 52, 153, 154)),
        @("Provider[@Name='Ntfs' or @Name='Microsoft-Windows-Ntfs']", @(55, 98, 130, 137)),
        @("Provider[@Name='storahci' or @Name='stornvme' or @Name='iaStorAC' or @Name='iaStorA' or @Name='iaStorAVC']", @(9, 11, 129))
    )
    foreach ($g in $groups) {
        $found = Get-CbcEventsXPath -Log 'System' -XPath ("*[System[{0} and (Level=1 or Level=2 or Level=3) and {1}]]" -f $g[0], $window)
        foreach ($e in $found.Events) { if (@($g[1]) -contains [int]$e.Id) { [void]$diskEvents.Add($e) } }
    }
    foreach ($e in $diskEvents) {
        $where = ''
        $msg = ''
        try { $msg = [string]$e.Message } catch { $msg = '' }
        $m = [regex]::Match($msg, '(?i)Harddisk(\d+)')
        if ($m.Success) { $where = 'disque {0}' -f $m.Groups[1].Value }
        else {
            $m = [regex]::Match($msg, '\b([A-Z]):')
            if ($m.Success) { $where = 'lecteur {0}:' -f $m.Groups[1].Value }
        }
        $text = 'Windows a eu du mal à lire ou écrire sur le disque ({0}, événement {1}).' -f $e.ProviderName, $e.Id
        if ($where) { $text = 'Windows a eu du mal à lire ou écrire sur le {0} ({1}, événement {2}).' -f $where, $e.ProviderName, $e.Id }
        [void]$items.Add((New-CbcCrashItem -Time $e.TimeCreated -Kind 'disk' -Category 'disque' -Title 'Erreur de disque' -Text $text -Source $where))
    }

    # 6. Carte graphique qui ne répondait plus (récupérée sans écran bleu)
    Set-CbcProgress 70 'Carte graphique…'
    $gpu = Get-CbcEventsXPath -Log 'System' -XPath ("*[System[Provider[@Name='Display'] and EventID=4101 and {0}]]" -f $window)
    foreach ($e in $gpu.Events) {
        $driver = ''
        try { $driver = [string]$e.Properties[0].Value } catch { }
        $text = "Le pilote de la carte graphique a cessé de répondre, puis Windows l'a relancé (écran noir quelques secondes)."
        if ($driver) { $text = "Le pilote de la carte graphique ({0}) a cessé de répondre, puis Windows l'a relancé (écran noir quelques secondes)." -f $driver }
        [void]$items.Add((New-CbcCrashItem -Time $e.TimeCreated -Kind 'gpu' -Category 'graphique' -Title 'Carte graphique bloquée' -Text $text))
    }

    # 7. Mises à jour Windows en échec
    Set-CbcProgress 78 'Mises à jour en échec…'
    $wu = Get-CbcEventsXPath -Log 'System' -XPath ("*[System[Provider[@Name='Microsoft-Windows-WindowsUpdateClient'] and EventID=20 and {0}]]" -f $window) -Max 50
    foreach ($e in $wu.Events) {
        $data = Get-CbcEventData $e
        $title = [string]$data['updateTitle']
        $err = [string]$data['errorCode']
        $text = 'Une mise à jour n''a pas pu s''installer'
        if ($title) { $text = '{0} : {1}' -f $text, $title }
        if ($err) { $text = '{0} (code {1})' -f $text, $err }
        [void]$items.Add((New-CbcCrashItem -Time $e.TimeCreated -Kind 'update' -Category 'maj' -Title 'Mise à jour en échec' -Text ('{0}.' -f $text) -Code $err))
    }

    # 8. Applications qui plantent (regroupées par application)
    Set-CbcProgress 86 'Applications…'
    $apps = Get-CbcEventsXPath -Log 'Application' -XPath ("*[System[Provider[@Name='Application Error'] and EventID=1000 and {0}]]" -f $window) -Max 300
    $byApp = @{}
    foreach ($e in $apps.Events) {
        $name = ''
        try { $name = [string]$e.Properties[0].Value } catch { }
        if (-not $name) { continue }
        if (-not $byApp.ContainsKey($name)) { $byApp[$name] = New-Object System.Collections.ArrayList }
        [void]$byApp[$name].Add($e.TimeCreated)
    }
    $topApps = @($byApp.Keys | Sort-Object { $byApp[$_].Count } -Descending | Select-Object -First 5)
    foreach ($name in $topApps) {
        $times = @($byApp[$name] | Sort-Object -Descending)
        [void]$items.Add((New-CbcCrashItem -Time $times[0] -Kind 'app' -Category 'application' -Title ('{0} a planté' -f $name) `
                    -Text ('{0} plantage(s) de cette application en {1} jours.' -f $times.Count, $days) -Source $name))
    }

    # Écrans bleus : cause et explication d'après le code
    foreach ($it in $items) {
        if ($it.Kind -ne 'bsod') { continue }
        $info = $null
        if ($it.Code) { $info = Get-CbcBugCheckInfo -Catalog $Catalog -Code $it.Code }
        if ($info) {
            $it.Category = [string]$info.category
            $it.Title = 'Écran bleu {0}' -f $info.name
            $it.Text = '{0} (code {1})' -f [string]$info.text, $it.Code
        }
        else {
            $it.Category = 'inconnu'
            if ($it.Code) { $it.Text = "Code {0} : peu courant, il faut l'analyser." -f $it.Code }
            else { $it.Text = "Windows n'a pas noté le code de l'écran bleu." }
        }
    }

    Set-CbcProgress 94 'Cause la plus probable…'
    $sorted = @($items | Sort-Object Time -Descending)
    $counts = @{ bsod = 0; power = 0; whea = 0; disk = 0; gpu = 0; app = 0; update = 0 }
    foreach ($it in $sorted) {
        if ($it.Kind -eq 'app') { $counts.app += [int]([regex]::Match($it.Text, '^\d+').Value) }
        else { $counts[$it.Kind] = [int]$counts[$it.Kind] + 1 }
    }
    return [pscustomobject]@{
        Days       = $days
        Time       = (Get-Date)
        Items      = $sorted
        Counts     = $counts
        Causes     = @(Get-CbcCrashCauses -Items $sorted -Catalog $Catalog)
        UpdateLink = (Get-CbcCrashUpdateLink -Items $sorted -Updates $Updates)
        Unreadable = $unreadable.ToArray()
        Admin      = (Test-CbcAdmin)
    }
}

# Causes classées : nombre d'événements x poids de la catégorie
function Get-CbcCrashCauses {
    param([object[]]$Items, $Catalog)
    $cats = Get-CbcProp $Catalog 'categories' $null
    $scores = @{}
    $countByCat = @{}
    foreach ($it in @($Items)) {
        $cat = [string]$it.Category
        if (-not $cat) { continue }
        $entry = Get-CbcProp $cats $cat $null
        $weight = [double](Get-CbcProp $entry 'weight' 1)
        $n = 1
        if ($it.Kind -eq 'app') { $n = [int]([regex]::Match([string]$it.Text, '^\d+').Value) }
        $scores[$cat] = [double]$scores[$cat] + $n * $weight
        $countByCat[$cat] = [int]$countByCat[$cat] + $n
    }
    $list = New-Object System.Collections.ArrayList
    foreach ($cat in @($scores.Keys | Sort-Object { $scores[$_] } -Descending)) {
        $entry = Get-CbcProp $cats $cat $null
        [void]$list.Add([pscustomobject]@{
                Category = $cat
                Score    = [double]$scores[$cat]
                Count    = [int]$countByCat[$cat]
                Title    = [string](Get-CbcProp $entry 'title' $cat)
                Advice   = [string](Get-CbcProp $entry 'advice' '')
                Action   = (Get-CbcProp $entry 'action' $null)
            })
    }
    return $list.ToArray()
}

# Les plantages ont-ils commencé juste après une mise à jour ?
function Get-CbcCrashUpdateLink {
    param([object[]]$Items, [object[]]$Updates)
    $crashes = @($Items | Where-Object { @('bsod', 'power', 'whea', 'gpu') -contains $_.Kind } | Sort-Object Time)
    if ($crashes.Count -eq 0) { return $null }
    $first = $crashes[0].Time
    $before = @($Updates | Where-Object { $_ -and -not $_.Definition -and [int]$_.Operation -eq 1 -and @(2, 3) -contains [int]$_.Result -and $_.Date -le $first })
    $installed = @($before | Sort-Object Date -Descending)
    if ($installed.Count -eq 0) { return $null }
    $update = $installed[0]
    if (($first - $update.Date).TotalHours -gt 72) { return $null }
    return [pscustomobject]@{
        UpdateDate  = $update.Date
        UpdateTitle = [string]$update.Title
        Kb          = [string]$update.Kb
        FirstCrash  = $first
    }
}

# Compteurs rapides pour le bilan de santé (analyse du PC au lancement)
function Get-CbcCrashCounts {
    param([int]$Days = 30)
    $window = 'TimeCreated[timediff(@SystemTime) <= {0}]' -f ([int64]$Days * 86400000)
    $r = @{ Checked = $false; Days = $Days; Bsod = 0; Power = 0; Disk = 0; Last = $null }
    $bsod = Get-CbcEventsXPath -Log 'System' -XPath ("*[System[Provider[@Name='Microsoft-Windows-WER-SystemErrorReporting' or @Name='BugCheck'] and EventID=1001 and {0}]]" -f $window) -Max 100
    $power = Get-CbcEventsXPath -Log 'System' -XPath ("*[System[Provider[@Name='Microsoft-Windows-Kernel-Power'] and EventID=41 and {0}]]" -f $window) -Max 100
    $disk = Get-CbcEventsXPath -Log 'System' -XPath ("*[System[Provider[@Name='disk'] and (EventID=7 or EventID=11 or EventID=51 or EventID=153) and {0}]]" -f $window) -Max 100
    $r.Checked = ($bsod.Ok -and $power.Ok)
    $r.Bsod = @($bsod.Events).Count
    foreach ($e in $power.Events) {
        $data = Get-CbcEventData $e
        if (-not $data['BugcheckCode'] -or $data['BugcheckCode'] -eq '0') { $r.Power = $r.Power + 1 }
        elseif ($r.Bsod -eq 0) { $r.Bsod = 1 }
    }
    $r.Disk = @($disk.Events).Count
    $all = @(@($bsod.Events) + @($power.Events) | Sort-Object TimeCreated -Descending)
    if ($all.Count -gt 0) { $r.Last = $all[0].TimeCreated }
    return $r
}
