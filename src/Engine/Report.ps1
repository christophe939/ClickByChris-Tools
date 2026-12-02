# =====================================================================
#  Click by Chris Tools - Rapport PC en HTML (rapport d'intervention)
#  Tout est lu sur le PC (lecture seule) et écrit dans un seul fichier
#  HTML autonome : logo intégré, aucune ressource externe, rien n'est
#  envoyé sur Internet. Le rapport s'imprime ou s'enregistre en PDF.
# =====================================================================

# Contrôles de santé complémentaires (lecture seule)
function Get-CbcHealthInfo {
    $h = [ordered]@{}

    # Disques locaux
    $disks = @()
    try {
        foreach ($d in @(Get-CimInstance -ClassName Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction Stop)) {
            $size = [double]$d.Size
            if ($size -le 0) { continue }
            $free = [double]$d.FreeSpace
            $disks += [pscustomobject]@{
                Letter  = [string]$d.DeviceID
                Label   = [string]$d.VolumeName
                SizeGB  = [Math]::Round($size / 1GB)
                FreeGB  = [Math]::Round($free / 1GB)
                FreePct = [int][Math]::Round(100 * $free / $size)
            }
        }
    }
    catch { }
    $h.Disks = $disks

    # Antivirus (Centre de sécurité Windows)
    $h.AntivirusChecked = $false
    $av = @()
    try {
        foreach ($p in @(Get-CimInstance -Namespace 'root/SecurityCenter2' -ClassName AntiVirusProduct -ErrorAction Stop)) {
            $hex = '{0:X6}' -f [int]$p.productState
            $av += [pscustomobject]@{
                Name     = [string]$p.displayName
                Enabled  = (@('10', '11') -contains $hex.Substring(2, 2))
                UpToDate = ($hex.Substring(4, 2) -eq '00')
            }
        }
        $h.AntivirusChecked = $true
    }
    catch { }
    $h.Antivirus = $av

    # Dernière mise à jour Windows installée
    $h.LastUpdate = $null
    $h.LastUpdateId = ''
    try {
        $fixes = @(Get-HotFix -ErrorAction Stop | Where-Object { $_.InstalledOn -is [datetime] } | Sort-Object InstalledOn -Descending)
        if ($fixes.Count -gt 0) {
            $h.LastUpdate = [datetime]$fixes[0].InstalledOn
            $h.LastUpdateId = [string]$fixes[0].HotFixID
        }
    }
    catch { }

    # Redémarrage en attente
    $pending = $false
    foreach ($key in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending',
            'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')) {
        if (Test-Path -LiteralPath $key) { $pending = $true }
    }
    $h.RebootPending = $pending

    # Dernier démarrage
    $h.LastBoot = $null
    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
        if ($os.LastBootUpTime) { $h.LastBoot = [datetime]$os.LastBootUpTime }
    }
    catch { }

    # Usure de la batterie (PC portables)
    $h.BatteryHealth = $null
    try {
        $static = Get-CimInstance -Namespace 'root/wmi' -ClassName BatteryStaticData -ErrorAction Stop | Select-Object -First 1
        $full = Get-CimInstance -Namespace 'root/wmi' -ClassName BatteryFullChargedCapacity -ErrorAction Stop | Select-Object -First 1
        if ($static -and $full -and [double]$static.DesignedCapacity -gt 0 -and [double]$full.FullChargedCapacity -gt 0) {
            $pct = [int][Math]::Round(100 * [double]$full.FullChargedCapacity / [double]$static.DesignedCapacity)
            $h.BatteryHealth = [Math]::Min(100, $pct)
        }
    }
    catch { }
    if ($null -eq $h.BatteryHealth) {
        $xmlPath = Join-Path $env:TEMP ('cbc_batterie_{0}.xml' -f $PID)
        try {
            & powercfg.exe /batteryreport /xml /output $xmlPath 2>&1 | Out-Null
            if (Test-Path -LiteralPath $xmlPath) {
                $doc = New-Object System.Xml.XmlDocument
                [void]$doc.Load($xmlPath)
                $bat = @($doc.BatteryReport.Batteries.Battery) | Where-Object { $_ } | Select-Object -First 1
                if ($bat) {
                    $design = [double]$bat.DesignCapacity
                    $fullCap = [double]$bat.FullChargeCapacity
                    if ($design -gt 0 -and $fullCap -gt 0) {
                        $h.BatteryHealth = [Math]::Min(100, [int][Math]::Round(100 * $fullCap / $design))
                    }
                }
            }
        }
        catch { }
        finally { Remove-Item -LiteralPath $xmlPath -Force -ErrorAction SilentlyContinue }
    }

    return [pscustomobject]$h
}

# Assemble les morceaux non vides avec « · »
function Join-CbcParts {
    param([object[]]$Parts)
    return ((@($Parts) | Where-Object { $_ -and ([string]$_).Trim() }) -join ' · ')
}

function ConvertTo-CbcHtmlText {
    param($Value)
    if ($null -eq $Value) { return '' }
    return [System.Net.WebUtility]::HtmlEncode([string]$Value)
}

function Get-CbcReportCss {
    return @'
:root{--ink:#14161c;--muted:#5d6472;--line:#e3e6ec;--soft:#f6f8fb;--yel:#ffde59;--blu:#339be4;--ok:#16a34a;--warn:#d97706;--bad:#dc2626}
*{box-sizing:border-box}
html{background:#e9ecf1}
body{margin:0;font-family:"Segoe UI",system-ui,-apple-system,"Helvetica Neue",Arial,sans-serif;color:var(--ink);font-size:14px;line-height:1.45}
.toolbar{position:sticky;top:0;z-index:5;display:flex;gap:14px;align-items:center;justify-content:center;flex-wrap:wrap;padding:10px 16px;background:#14161c;color:#e8eaee;font-size:13px}
.toolbar button{background:var(--yel);color:#14161c;border:0;border-radius:999px;padding:8px 18px;font-weight:700;cursor:pointer;font-size:13px;font-family:inherit}
.page{max-width:920px;margin:24px auto;background:#fff;padding:36px 44px 28px;border-radius:14px;box-shadow:0 10px 40px rgba(20,22,28,.12)}
.head{display:flex;align-items:center;gap:22px}
.logo{width:100px;height:100px;object-fit:contain;flex:none}
.title{flex:1;min-width:0}
.kicker{font-size:11px;letter-spacing:.22em;font-weight:700;color:var(--blu)}
h1{margin:4px 0 2px;font-size:28px;letter-spacing:-.01em;line-height:1.15}
.sub{color:var(--muted)}
.meta{display:grid;gap:3px;text-align:right;font-size:12.5px;flex:none}
.meta span{color:var(--muted);margin-right:8px}
.demo{display:inline-block;justify-self:end;margin-top:4px;background:#fff4cc;color:#8a6100;border:1px solid #f0d27a;border-radius:999px;padding:2px 10px;font-weight:700;font-size:11px}
.accent{height:4px;border-radius:4px;margin:18px 0 4px;background:linear-gradient(90deg,var(--yel),var(--blu))}
section{margin-top:24px}
h2{font-size:14px;text-transform:uppercase;letter-spacing:.09em;margin:0 0 10px;display:flex;align-items:center;gap:10px}
h2:before{content:"";width:6px;height:16px;border-radius:3px;background:var(--blu)}
.hint{font-size:12px;color:var(--muted);margin:-4px 0 10px}
.grid2{display:grid;grid-template-columns:1fr 1fr;gap:0 16px}
.field{margin-bottom:10px}
.field label{display:block;font-size:11.5px;color:var(--muted);margin-bottom:3px;font-weight:600}
.edit{min-height:31px;border:1.5px dashed #c8ced8;border-radius:8px;padding:5px 10px;outline:none;white-space:pre-wrap}
.edit:focus{border-color:var(--blu);background:#f4f9fe}
.edit.tall{min-height:58px}
.edit:empty:before{content:attr(data-ph);color:#9aa1ad}
.cards{display:grid;grid-template-columns:repeat(3,1fr);gap:10px}
.card{border:1px solid var(--line);border-radius:10px;padding:10px 12px;background:var(--soft);break-inside:avoid}
.card .k{font-size:11.5px;color:var(--muted);font-weight:600}
.card .v{font-weight:700;margin-top:2px;word-break:break-word}
.card .d{font-size:12px;color:var(--muted);margin-top:2px;word-break:break-word}
.bar{height:7px;border-radius:7px;background:#e3e6ec;margin-top:7px;overflow:hidden}
.bar i{display:block;height:100%;border-radius:7px;background:var(--blu)}
.bar i.warn{background:var(--warn)}
.bar i.bad{background:var(--bad)}
.checks{list-style:none;margin:0;padding:0;border:1px solid var(--line);border-radius:10px;overflow:hidden}
.checks li{display:flex;align-items:center;gap:12px;padding:9px 12px;border-top:1px solid var(--line);break-inside:avoid}
.checks li:first-child{border-top:0}
.dot{width:24px;height:24px;border-radius:50%;display:flex;align-items:center;justify-content:center;font-weight:800;color:#fff;flex:none;font-size:13px}
.ok .dot{background:var(--ok)}
.warn .dot{background:var(--warn)}
.bad .dot{background:var(--bad)}
.info .dot{background:#8a93a3}
.checks div{flex:1;min-width:0}
.checks b{display:block}
.checks p{margin:1px 0 0;color:var(--muted);font-size:12.5px}
.tag{font-size:11px;font-weight:700;padding:3px 9px;border-radius:999px;white-space:nowrap}
.ok .tag{background:#e7f6ec;color:#15803d}
.warn .tag{background:#fdf1dc;color:#b45309}
.bad .tag{background:#fde8e8;color:#b91c1c}
.info .tag{background:#eef0f3;color:#5d6472}
table{width:100%;border-collapse:collapse;font-size:12.5px}
th{text-align:left;font-size:11px;text-transform:uppercase;letter-spacing:.06em;color:var(--muted);padding:6px 8px;border-bottom:1.5px solid var(--line)}
td{padding:6px 8px;border-bottom:1px solid var(--line);vertical-align:top}
tr{break-inside:avoid}
td small{display:block;color:var(--muted)}
.badge{display:inline-block;font-weight:700;font-size:11px;padding:2px 8px;border-radius:999px;white-space:nowrap}
.b-ok{background:#e7f6ec;color:#15803d}
.b-warn{background:#fdf1dc;color:#b45309}
.b-err{background:#fde8e8;color:#b91c1c}
.b-skip{background:#eef0f3;color:#5d6472}
.summary{display:flex;gap:8px;margin-bottom:10px;flex-wrap:wrap}
.profile{margin:0 0 10px;font-size:13px}
.empty{color:var(--muted);background:var(--soft);border:1px solid var(--line);border-radius:10px;padding:10px 12px;margin:0}
.kv td:first-child{color:var(--muted);width:32%}
footer{margin-top:26px;border-top:1px solid var(--line);padding-top:14px;break-inside:avoid}
.sign{display:grid;grid-template-columns:1fr 1fr;gap:16px;align-items:end}
.sign span{display:block;font-size:11.5px;color:var(--muted);font-weight:600;margin-bottom:3px}
.signbox{height:72px;border:1.5px dashed #c8ced8;border-radius:8px}
.contact{margin-top:14px;font-size:12.5px;text-align:center}
.fine{margin-top:4px;font-size:11px;color:var(--muted);text-align:center}
@media screen and (max-width:760px){.cards{grid-template-columns:1fr 1fr}.grid2,.sign{grid-template-columns:1fr}.page{padding:24px;margin:0;border-radius:0}.head{flex-wrap:wrap}.meta{text-align:left}}
@page{size:A4;margin:0}
@media print{html{background:#fff}body{font-size:12.5px}.no-print{display:none!important}.page{box-shadow:none;margin:0;max-width:none;padding:11mm 12mm;border-radius:0;-webkit-box-decoration-break:clone;box-decoration-break:clone}.logo{width:76px;height:76px}.head{gap:16px}h1{font-size:23px}.kicker{font-size:10px;letter-spacing:.16em}.meta{font-size:11.5px}section{margin-top:18px}.cards{gap:8px}.card{padding:8px 10px}.checks li{padding:6px 10px}.edit{min-height:27px}.edit.tall{min-height:46px}td,th{padding:5px 7px}.edit:empty:before{content:""}*{-webkit-print-color-adjust:exact;print-color-adjust:exact}section{break-inside:auto}h2{break-after:avoid}}
'@
}

# Une ligne du bilan de santé
function New-CbcCheckRow {
    param($Level, $Title, $Text, $Tag)
    $symbols = @{ ok = '&#10003;'; warn = '!'; bad = '&#10005;'; info = 'i' }
    return ('<li class="{0}"><span class="dot">{1}</span><div><b>{2}</b><p>{3}</p></div><span class="tag">{4}</span></li>' -f
        $Level, $symbols[$Level], (ConvertTo-CbcHtmlText $Title), (ConvertTo-CbcHtmlText $Text), (ConvertTo-CbcHtmlText $Tag))
}

function Get-CbcHealthRows {
    param($Info, $Health)
    $rows = New-Object System.Collections.Generic.List[string]
    $now = Get-Date

    # Espace disque du lecteur système
    $sys = $null
    foreach ($d in @($Health.Disks)) { if ($d.Letter -eq $env:SystemDrive) { $sys = $d } }
    if ($sys) {
        $txt = '{0} Go libres sur {1} Go ({2} % libres) sur le lecteur {3}' -f $sys.FreeGB, $sys.SizeGB, $sys.FreePct, $sys.Letter
        if ($sys.FreePct -lt 10) { [void]$rows.Add((New-CbcCheckRow 'bad' 'Espace disque' ($txt + '. Il faut libérer de la place : Windows ralentit fortement.') 'Critique')) }
        elseif ($sys.FreePct -lt 20) { [void]$rows.Add((New-CbcCheckRow 'warn' 'Espace disque' ($txt + '. Pensez à faire un peu de ménage.') 'À surveiller')) }
        else { [void]$rows.Add((New-CbcCheckRow 'ok' 'Espace disque' $txt 'Bon')) }
    }

    # Autres disques presque pleins (disque de données, de sauvegarde…)
    foreach ($d in @($Health.Disks)) {
        if ($d.Letter -eq $env:SystemDrive -or $d.FreePct -ge 10) { continue }
        $name = 'Disque {0}' -f $d.Letter
        if ($d.Label) { $name += ' « {0} »' -f $d.Label }
        $pct = '{0} %' -f $d.FreePct
        if ($d.FreePct -lt 1) { $pct = 'moins de 1 %' }
        [void]$rows.Add((New-CbcCheckRow 'warn' $name ('{0} Go libres sur {1} Go ({2} libre) : ce disque est presque plein.' -f $d.FreeGB, $d.SizeGB, $pct) 'Presque plein'))
    }

    # Type de disque
    if ($Info -and $Info.SystemDiskIsSsd) {
        [void]$rows.Add((New-CbcCheckRow 'ok' 'Disque système' 'Windows est installé sur un SSD : démarrage et ouverture des logiciels rapides.' 'Rapide'))
    }
    elseif ($Info -and [string]$Info.StorageDetail -match 'HDD') {
        [void]$rows.Add((New-CbcCheckRow 'info' 'Disque système' 'Windows est installé sur un disque dur classique : passer à un SSD rendrait le PC beaucoup plus rapide.' 'Conseil'))
    }

    # Activation
    $act = [string]$Info.Activation
    if ($act -eq 'Activé') { [void]$rows.Add((New-CbcCheckRow 'ok' 'Activation de Windows' 'Windows est activé.' 'Activé')) }
    elseif ($act -and $act -ne 'Inconnu') { [void]$rows.Add((New-CbcCheckRow 'warn' 'Activation de Windows' ('État : {0}.' -f $act) 'À régulariser')) }
    else { [void]$rows.Add((New-CbcCheckRow 'info' 'Activation de Windows' "L'état d'activation n'a pas pu être lu." 'Non vérifié')) }

    # Antivirus
    if (-not $Health.AntivirusChecked) {
        [void]$rows.Add((New-CbcCheckRow 'info' 'Protection antivirus' "L'état de l'antivirus n'a pas pu être lu." 'Non vérifié'))
    }
    else {
        $on = @($Health.Antivirus | Where-Object { $_.Enabled })
        $names = (@($on | ForEach-Object { $_.Name }) -join ', ')
        if ($on.Count -eq 0) {
            [void]$rows.Add((New-CbcCheckRow 'bad' 'Protection antivirus' 'Aucun antivirus actif : le PC n''est pas protégé.' 'Désactivé'))
        }
        elseif (@($on | Where-Object { -not $_.UpToDate }).Count -gt 0) {
            [void]$rows.Add((New-CbcCheckRow 'warn' 'Protection antivirus' ('{0} : actif, mais pas à jour.' -f $names) 'À mettre à jour'))
        }
        else { [void]$rows.Add((New-CbcCheckRow 'ok' 'Protection antivirus' ('{0} : actif et à jour.' -f $names) 'Protégé')) }
    }

    # Mises à jour Windows
    if ($Health.LastUpdate) {
        $days = [int]($now - $Health.LastUpdate).TotalDays
        $txt = 'Dernière mise à jour installée le {0} (il y a {1} jour(s)).' -f $Health.LastUpdate.ToString('dd/MM/yyyy'), $days
        if ($days -gt 90) { [void]$rows.Add((New-CbcCheckRow 'bad' 'Mises à jour Windows' ($txt + ' Lancez Windows Update.') 'Très en retard')) }
        elseif ($days -gt 45) { [void]$rows.Add((New-CbcCheckRow 'warn' 'Mises à jour Windows' ($txt + ' Lancez Windows Update.') 'En retard')) }
        else { [void]$rows.Add((New-CbcCheckRow 'ok' 'Mises à jour Windows' $txt 'À jour')) }
    }
    else { [void]$rows.Add((New-CbcCheckRow 'info' 'Mises à jour Windows' "La date de la dernière mise à jour n'a pas pu être lue." 'Non vérifié')) }

    # Redémarrage en attente
    if ($Health.RebootPending) { [void]$rows.Add((New-CbcCheckRow 'warn' 'Redémarrage en attente' 'Des mises à jour attendent un redémarrage pour se terminer.' 'À faire')) }
    else { [void]$rows.Add((New-CbcCheckRow 'ok' 'Redémarrage en attente' 'Aucun redémarrage en attente.' 'Non')) }

    # Temps depuis le dernier démarrage
    if ($Health.LastBoot) {
        $up = $now - $Health.LastBoot
        if ($up.TotalDays -ge 7) {
            [void]$rows.Add((New-CbcCheckRow 'warn' 'Dernier redémarrage' ('Le PC est allumé depuis {0} jours sans redémarrage : un redémarrage régulier garde Windows en forme.' -f [int]$up.TotalDays) 'Conseillé'))
        }
        else { [void]$rows.Add((New-CbcCheckRow 'ok' 'Dernier redémarrage' ('Dernier démarrage le {0}.' -f $Health.LastBoot.ToString('dd/MM/yyyy à HH:mm')) 'Récent')) }
    }

    # Mémoire vive
    $ramGb = 0
    $m = [regex]::Match([string]$Info.Ram, '^\d+')
    if ($m.Success) { $ramGb = [int]$m.Value }
    if ($ramGb -gt 0) {
        if ($ramGb -lt 8) { [void]$rows.Add((New-CbcCheckRow 'warn' 'Mémoire vive' ('{0} : un peu juste, 8 Go sont conseillés pour Windows 11.' -f $Info.Ram) 'Limite')) }
        else { [void]$rows.Add((New-CbcCheckRow 'ok' 'Mémoire vive' ('{0} : suffisant pour un usage courant.' -f $Info.Ram) 'Suffisante')) }
    }

    # Batterie
    if ($null -ne $Health.BatteryHealth) {
        $b = [int]$Health.BatteryHealth
        $txt = 'La batterie garde {0} % de sa capacité d''origine.' -f $b
        if ($b -lt 60) { [void]$rows.Add((New-CbcCheckRow 'bad' 'Batterie' ($txt + ' Un remplacement est à prévoir.') 'Usée')) }
        elseif ($b -lt 80) { [void]$rows.Add((New-CbcCheckRow 'warn' 'Batterie' ($txt + ' L''autonomie a baissé.') 'À surveiller')) }
        else { [void]$rows.Add((New-CbcCheckRow 'ok' 'Batterie' $txt 'Bonne')) }
    }

    # Pilote graphique
    $gpu = $null
    if ($Info) { $gpu = @($Info.Gpus) | Select-Object -First 1 }
    if ($gpu -and $gpu.DriverDate) {
        try {
            $dd = [datetime]::ParseExact([string]$gpu.DriverDate, 'dd/MM/yyyy', [Globalization.CultureInfo]::InvariantCulture)
            $age = ($now - $dd).TotalDays
            if ($age -gt 365) {
                [void]$rows.Add((New-CbcCheckRow 'info' 'Pilote graphique' ('Pilote du {0} : une mise à jour peut améliorer les performances et la stabilité.' -f $gpu.DriverDate) 'Conseil'))
            }
            else { [void]$rows.Add((New-CbcCheckRow 'ok' 'Pilote graphique' ('Pilote du {0} pour {1}.' -f $gpu.DriverDate, $gpu.Name) 'Récent')) }
        }
        catch { }
    }
    return $rows
}

function New-CbcHtmlReport {
    param($Info, $Health, $Results, $Contact, $App, $LogoPath, $OutDir, $Demo, $PcProfile = '')
    $now = Get-Date
    $version = [string]$App.version
    $toolName = [string]$App.name
    if (-not $toolName) { $toolName = 'Click by Chris Tools' }
    $author = [string]$Contact.author
    if (-not $author) { $author = 'Click by Chris' }

    # Logo intégré (le rapport reste un seul fichier)
    $logoTag = ''
    try {
        if ($LogoPath -and (Test-Path -LiteralPath $LogoPath)) {
            $b64 = [Convert]::ToBase64String([System.IO.File]::ReadAllBytes($LogoPath))
            $logoTag = '<img class="logo" alt="Click by Chris" src="data:image/png;base64,{0}">' -f $b64
        }
    }
    catch { }

    $device = ('{0} {1}' -f $Info.Manufacturer, $Info.Model).Trim()
    $ref = 'CBC-{0}' -f $now.ToString('yyyyMMdd-HHmm')
    $stamp = $now.ToString('dd/MM/yyyy à HH:mm')
    $sb = New-Object System.Text.StringBuilder

    [void]$sb.Append('<!DOCTYPE html><html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">')
    [void]$sb.Append(('<title>Rapport PC - {0} - {1}</title>' -f (ConvertTo-CbcHtmlText $Info.ComputerName), $now.ToString('dd/MM/yyyy')))
    [void]$sb.Append('<style>').Append((Get-CbcReportCss)).Append('</style></head><body>')
    [void]$sb.Append('<div class="toolbar no-print"><span>Complétez les zones en pointillés si besoin, puis :</span><button type="button" onclick="window.print()">Imprimer ou enregistrer en PDF</button></div>')
    [void]$sb.Append('<main class="page">')

    # ---------- En-tête
    [void]$sb.Append('<header class="head">').Append($logoTag)
    [void]$sb.Append('<div class="title"><div class="kicker">CLICK BY CHRIS &middot; DÉPANNAGE INFORMATIQUE</div><h1>Rapport d&#39;intervention</h1>')
    [void]$sb.Append(('<div class="sub">{0}</div></div>' -f (ConvertTo-CbcHtmlText (Join-CbcParts -Parts @($Info.OsName, $device)))))
    [void]$sb.Append('<div class="meta">')
    [void]$sb.Append(('<div><span>Date</span><b>{0}</b></div>' -f $stamp))
    [void]$sb.Append(('<div><span>Référence</span><b>{0}</b></div>' -f $ref))
    [void]$sb.Append(('<div><span>Outil</span><b>{0} {1}</b></div>' -f (ConvertTo-CbcHtmlText $toolName), (ConvertTo-CbcHtmlText $version)))
    if ($Demo) { [void]$sb.Append('<span class="demo">MODE DÉMO : opérations simulées</span>') }
    [void]$sb.Append('</div></header><div class="accent"></div>')

    # ---------- Client
    [void]$sb.Append('<section><h2>Client et intervention</h2><p class="hint no-print">Cliquez dans une zone en pointillés pour écrire dedans.</p><div class="grid2">')
    [void]$sb.Append('<div class="field"><label>Client</label><div class="edit" contenteditable="true" data-ph="Nom du client"></div></div>')
    [void]$sb.Append('<div class="field"><label>Contact</label><div class="edit" contenteditable="true" data-ph="Téléphone ou e-mail"></div></div>')
    [void]$sb.Append(('<div class="field"><label>Appareil</label><div class="edit" contenteditable="true">{0}</div></div>' -f (ConvertTo-CbcHtmlText $device)))
    [void]$sb.Append(('<div class="field"><label>Intervention réalisée par</label><div class="edit" contenteditable="true">{0}</div></div>' -f (ConvertTo-CbcHtmlText $author)))
    [void]$sb.Append('</div>')
    [void]$sb.Append('<div class="field"><label>Motif de l&#39;intervention</label><div class="edit tall" contenteditable="true" data-ph="Ex. : PC lent, virus, installation de logiciels…"></div></div>')
    [void]$sb.Append('<div class="field"><label>Remarques et conseils</label><div class="edit tall" contenteditable="true" data-ph="Vos remarques pour le client"></div></div>')
    [void]$sb.Append('</section>')

    # ---------- Résumé
    $sys = $null
    foreach ($d in @($Health.Disks)) { if ($d.Letter -eq $env:SystemDrive) { $sys = $d } }
    [void]$sb.Append('<section><h2>Le PC en résumé</h2><div class="cards">')
    $bios = ''
    if ($Info.Bios) { $bios = 'BIOS {0}' -f $Info.Bios }
    $cards = @(
        @('Système', $Info.OsName, (Join-CbcParts -Parts @($Info.OsVersion, $Info.Architecture))),
        @('Processeur', $Info.Cpu, $Info.CpuDetail),
        @('Mémoire vive', $Info.Ram, $Info.RamDetail),
        @('Carte graphique', $Info.Gpu, $Info.GpuDetail),
        @('Fabricant', $Info.Manufacturer, (Join-CbcParts -Parts @($Info.Model, $bios)))
    )
    foreach ($c in $cards) {
        [void]$sb.Append(('<div class="card"><div class="k">{0}</div><div class="v">{1}</div><div class="d">{2}</div></div>' -f
                (ConvertTo-CbcHtmlText $c[0]), (ConvertTo-CbcHtmlText $c[1]), (ConvertTo-CbcHtmlText $c[2])))
    }
    if ($sys) {
        $used = 100 - $sys.FreePct
        $cls = ''
        if ($sys.FreePct -lt 10) { $cls = 'bad' } elseif ($sys.FreePct -lt 20) { $cls = 'warn' }
        [void]$sb.Append(('<div class="card"><div class="k">Stockage ({0})</div><div class="v">{1} Go libres sur {2} Go</div><div class="d">{3}</div><div class="bar"><i class="{4}" style="width:{5}%"></i></div></div>' -f
                (ConvertTo-CbcHtmlText $sys.Letter), $sys.FreeGB, $sys.SizeGB, (ConvertTo-CbcHtmlText $Info.StorageDetail), $cls, $used))
    }
    else {
        [void]$sb.Append(('<div class="card"><div class="k">Stockage</div><div class="v">{0}</div><div class="d">{1}</div></div>' -f (ConvertTo-CbcHtmlText $Info.Storage), (ConvertTo-CbcHtmlText $Info.StorageDetail)))
    }
    [void]$sb.Append('</div></section>')

    # ---------- Santé
    [void]$sb.Append('<section><h2>Bilan de santé</h2><ul class="checks">')
    foreach ($row in (Get-CbcHealthRows -Info $Info -Health $Health)) { [void]$sb.Append($row) }
    [void]$sb.Append('</ul></section>')

    # ---------- Opérations
    [void]$sb.Append('<section><h2>Opérations réalisées</h2>')
    if ($PcProfile) { [void]$sb.Append(('<p class="profile">Préparation avec le profil PC <b>{0}</b></p>' -f (ConvertTo-CbcHtmlText $PcProfile))) }
    $res = @($Results)
    if ($res.Count -eq 0) {
        [void]$sb.Append('<p class="empty">Aucune opération n&#39;a été lancée avec l&#39;outil pendant cette session : ce rapport présente l&#39;état du PC.</p>')
    }
    else {
        $labels = @{ OK = @('Réussi', 'b-ok'); WARN = @('Avertissement', 'b-warn'); ERROR = @('Échec', 'b-err'); SKIP = @('Ignoré', 'b-skip') }
        $nOk = @($res | Where-Object { $_.Status -eq 'OK' }).Count
        $nWarn = @($res | Where-Object { $_.Status -eq 'WARN' }).Count
        $nErr = @($res | Where-Object { $_.Status -eq 'ERROR' }).Count
        $nSkip = @($res | Where-Object { $_.Status -eq 'SKIP' }).Count
        [void]$sb.Append('<div class="summary">')
        [void]$sb.Append(('<span class="badge b-ok">{0} réussie(s)</span>' -f $nOk))
        if ($nWarn -gt 0) { [void]$sb.Append(('<span class="badge b-warn">{0} avertissement(s)</span>' -f $nWarn)) }
        if ($nErr -gt 0) { [void]$sb.Append(('<span class="badge b-err">{0} échec(s)</span>' -f $nErr)) }
        if ($nSkip -gt 0) { [void]$sb.Append(('<span class="badge b-skip">{0} ignorée(s)</span>' -f $nSkip)) }
        [void]$sb.Append('</div><table><thead><tr><th>Heure</th><th>Étape</th><th>Opération</th><th>Résultat</th></tr></thead><tbody>')
        foreach ($r in ($res | Select-Object -First 400)) {
            $lab = $labels[[string]$r.Status]
            if (-not $lab) { $lab = @([string]$r.Status, 'b-skip') }
            $detail = ''
            if ($r.Detail) { $detail = '<small>{0}</small>' -f (ConvertTo-CbcHtmlText $r.Detail) }
            [void]$sb.Append(('<tr><td>{0}</td><td>{1}</td><td>{2}{3}</td><td><span class="badge {4}">{5}</span></td></tr>' -f
                    (ConvertTo-CbcHtmlText $r.Time), (ConvertTo-CbcHtmlText $r.Task), (ConvertTo-CbcHtmlText $r.Name), $detail, $lab[1], $lab[0]))
        }
        [void]$sb.Append('</tbody></table>')
    }
    [void]$sb.Append('</section>')

    # ---------- Détails techniques
    $kv = New-Object System.Collections.Generic.List[object]
    [void]$kv.Add(@('Nom du PC', $Info.ComputerName))
    [void]$kv.Add(@('Utilisateur', $Info.UserName))
    [void]$kv.Add(@('Fabricant et modèle', $device))
    [void]$kv.Add(@('BIOS', $Info.Bios))
    [void]$kv.Add(@('Processeur', (Join-CbcParts -Parts @($Info.Cpu, $Info.CpuDetail))))
    [void]$kv.Add(@('Mémoire vive', (Join-CbcParts -Parts @($Info.Ram, $Info.RamDetail))))
    foreach ($g in @($Info.Gpus)) {
        $line = [string]$g.Name
        if ($g.DriverVersion) { $line += ' : pilote {0}' -f $g.DriverVersion }
        if ($g.DriverDate) { $line += ' du {0}' -f $g.DriverDate }
        [void]$kv.Add(@('Carte graphique', $line))
    }
    [void]$kv.Add(@('Système', (Join-CbcParts -Parts @($Info.OsName, $Info.OsVersion, $Info.Architecture))))
    foreach ($d in @($Health.Disks)) {
        $label = ''
        if ($d.Label) { $label = ' « {0} »' -f $d.Label }
        [void]$kv.Add(@(('Disque {0}{1}' -f $d.Letter, $label), ('{0} Go libres sur {1} Go' -f $d.FreeGB, $d.SizeGB)))
    }
    if ($Health.LastBoot) { [void]$kv.Add(@('Dernier démarrage', $Health.LastBoot.ToString('dd/MM/yyyy à HH:mm'))) }
    if ($Health.LastUpdate) { [void]$kv.Add(@('Dernière mise à jour', ('{0} ({1})' -f $Health.LastUpdate.ToString('dd/MM/yyyy'), $Health.LastUpdateId))) }
    $avNames = @($Health.Antivirus | ForEach-Object { $_.Name }) -join ', '
    if ($avNames) { [void]$kv.Add(@('Antivirus détecté(s)', $avNames)) }
    [void]$kv.Add(@('Activation de Windows', $Info.Activation))
    [void]$sb.Append('<section><h2>Détails techniques</h2><table class="kv"><tbody>')
    foreach ($pair in $kv) {
        [void]$sb.Append(('<tr><td>{0}</td><td>{1}</td></tr>' -f (ConvertTo-CbcHtmlText $pair[0]), (ConvertTo-CbcHtmlText $pair[1])))
    }
    [void]$sb.Append('</tbody></table></section>')

    # ---------- Pied de page
    $contactParts = @()
    if ($Contact.email -and $Contact.email.label) { $contactParts += (ConvertTo-CbcHtmlText $Contact.email.label) }
    if ($Contact.instagram -and $Contact.instagram.label) { $contactParts += ('Instagram, Snapchat, TikTok : {0}' -f (ConvertTo-CbcHtmlText $Contact.instagram.label)) }
    if ($Contact.discord -and $Contact.discord.url) { $contactParts += ('Discord : {0}' -f (ConvertTo-CbcHtmlText ($Contact.discord.url -replace '^https?://', ''))) }
    [void]$sb.Append('<footer><div class="sign">')
    [void]$sb.Append(('<div><span>Intervention réalisée par</span><b>{0}</b></div>' -f (ConvertTo-CbcHtmlText $author)))
    [void]$sb.Append('<div><span>Signature du client</span><div class="signbox"></div></div></div>')
    [void]$sb.Append(('<div class="contact"><b>Click by Chris</b> &middot; {0}</div>' -f ($contactParts -join ' &middot; ')))
    [void]$sb.Append(('<div class="fine">Rapport généré le {0} par {1} {2}, directement sur ce PC : aucune donnée n&#39;a été envoyée sur Internet.</div>' -f
            $stamp, (ConvertTo-CbcHtmlText $toolName), (ConvertTo-CbcHtmlText $version)))
    [void]$sb.Append('</footer></main></body></html>')

    # ---------- Écriture du fichier
    [void][System.IO.Directory]::CreateDirectory($OutDir)
    $safe = ([string]$Info.ComputerName -replace '[\\/:*?"<>|\s]+', '_').Trim('_')
    if (-not $safe) { $safe = 'PC' }
    $path = Join-Path $OutDir ('Rapport_{0}_{1}.html' -f $safe, $now.ToString('yyyy-MM-dd_HH-mm-ss'))
    [System.IO.File]::WriteAllText($path, $sb.ToString(), (New-Object System.Text.UTF8Encoding($true)))
    return $path
}
