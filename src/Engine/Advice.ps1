# =====================================================================
#  Click by Chris Tools - Conseils pour ce PC
#  Transforme l'analyse du PC (Get-CbcSystemInfo) et le bilan de santé
#  (Get-CbcHealthInfo) en conseils : un niveau, un titre, le pourquoi
#  et, si possible, une action. Les textes, les seuils et les actions
#  sont dans config\conseils.json ; ici, seulement la logique (lecture
#  seule : rien n'est lancé).
#  Niveaux : urgent (à faire vite), conseil (conseillé), info (bon à
#  savoir), unknown (non vérifié), ok (tout va bien).
# =====================================================================

function Get-CbcAdviceRank {
    param([string]$Level)
    switch ($Level) {
        'urgent' { return 0 }
        'conseil' { return 1 }
        'info' { return 2 }
        'unknown' { return 3 }
        default { return 4 }
    }
}

# Libellés, couleurs et symboles d'un niveau (interface, rapport, demande d'aide)
function Get-CbcAdviceLevelInfo {
    param([string]$Level)
    switch ($Level) {
        'urgent' { return @{ Label = 'À faire vite'; Plural = 'à faire vite'; Color = '#F87171'; Emoji = '🔴'; Css = 'bad'; Icon = 'IcoAlertCircle' } }
        'conseil' { return @{ Label = 'Conseillé'; Plural = 'conseillés'; Color = '#FBBF24'; Emoji = '🟠'; Css = 'warn'; Icon = 'IcoAlert' } }
        'info' { return @{ Label = 'Bon à savoir'; Plural = 'bons à savoir'; Color = '#60A5FA'; Emoji = '🔵'; Css = 'tip'; Icon = 'IcoInfo' } }
        'unknown' { return @{ Label = 'Non vérifié'; Plural = 'non vérifiés'; Color = '#A1A1AA'; Emoji = '⚪'; Css = 'info'; Icon = 'IcoHelp' } }
        default { return @{ Label = 'Tout va bien'; Plural = 'points OK'; Color = '#34D399'; Emoji = '✅'; Css = 'ok'; Icon = 'IcoCheckCircle' } }
    }
}

# Remplace {cle} par la valeur mesurée
function Format-CbcAdviceText {
    param([string]$Text, [hashtable]$Values)
    $out = [string]$Text
    if ($Values) {
        foreach ($k in @($Values.Keys)) { $out = $out.Replace(('{' + $k + '}'), [string]$Values[$k]) }
    }
    # Une valeur vide ne doit pas laisser deux espaces de suite (« Windows 11  : »)
    return ($out -replace '\s{2,}', ' ').Trim()
}

function Get-CbcAdviceThreshold {
    param($Catalog, [string]$Name, [double]$Default)
    $value = Get-CbcProp (Get-CbcProp $Catalog 'thresholds' $null) $Name $null
    if ($null -eq $value) { return $Default }
    try { return [double]$value } catch { return $Default }
}

# Ajoute un résultat à partir de son entrée du catalogue (ignoré si l'entrée n'existe pas)
function Add-CbcAdviceItem {
    param($List, $Catalog, [string]$Id, [hashtable]$Values = @{}, [string]$Detail = '')
    $entry = $null
    foreach ($c in @(Get-CbcProp $Catalog 'checks' @())) {
        if ([string]$c.id -eq $Id) { $entry = $c; break }
    }
    if (-not $entry) { return }
    $level = [string](Get-CbcProp $entry 'level' 'info')
    [void]$List.Add([pscustomobject]@{
            Id     = $Id
            Level  = $level
            Rank   = (Get-CbcAdviceRank $level)
            Order  = $List.Count
            Title  = (Format-CbcAdviceText ([string](Get-CbcProp $entry 'title' $Id)) $Values)
            Why    = (Format-CbcAdviceText ([string](Get-CbcProp $entry 'why' '')) $Values)
            Fact   = (Format-CbcAdviceText ([string](Get-CbcProp $entry 'fact' '')) $Values)
            Tag    = [string](Get-CbcProp $entry 'tag' '')
            Detail = $Detail
            Action = (Get-CbcProp $entry 'action' $null)
        })
}

# Tous les conseils pour ce PC, du plus important au moins important
function Get-CbcAdvice {
    param($Info, $Health, $Catalog, $Optim = $null)
    $list = New-Object System.Collections.ArrayList
    if (-not $Info -or -not $Catalog) { return $list.ToArray() }
    $now = Get-Date
    $hasHealth = ($null -ne $Health)

    # ---------- Disques ----------
    if ($hasHealth) {
        $disks = @(Get-CbcProp $Health 'Disks' @())
        $sys = $null
        foreach ($d in $disks) { if ([string]$d.Letter -eq $env:SystemDrive) { $sys = $d } }
        if ($sys) {
            $values = @{ letter = $sys.Letter; free = $sys.FreeGB; size = $sys.SizeGB; pct = $sys.FreePct }
            if ($sys.FreePct -lt (Get-CbcAdviceThreshold $Catalog 'diskCriticalPct' 10)) { Add-CbcAdviceItem $list $Catalog 'disk-critical' $values }
            elseif ($sys.FreePct -lt (Get-CbcAdviceThreshold $Catalog 'diskLowPct' 20)) { Add-CbcAdviceItem $list $Catalog 'disk-low' $values }
            else { Add-CbcAdviceItem $list $Catalog 'disk-ok' $values }
        }
        $otherPct = Get-CbcAdviceThreshold $Catalog 'otherDiskPct' 10
        foreach ($d in $disks) {
            if ([string]$d.Letter -eq $env:SystemDrive -or $d.FreePct -ge $otherPct) { continue }
            $detail = ''
            if ($d.Label) { $detail = 'Nom du disque : {0}.' -f $d.Label }
            Add-CbcAdviceItem $list $Catalog 'disk-other-full' @{ letter = $d.Letter; free = $d.FreeGB; size = $d.SizeGB; pct = $d.FreePct } $detail
        }
    }
    if (Get-CbcProp $Info 'SystemDiskIsSsd' $false) { Add-CbcAdviceItem $list $Catalog 'ssd-ok' }
    elseif ([string](Get-CbcProp $Info 'StorageDetail' '') -match 'HDD') { Add-CbcAdviceItem $list $Catalog 'hdd' }
    if ($hasHealth) {
        $physical = @(Get-CbcProp $Health 'PhysicalDisks' @())
        $failing = @($physical | Where-Object { $_.Health -eq 'Unhealthy' })
        $warning = @($physical | Where-Object { $_.Health -eq 'Warning' })
        if ($failing.Count -gt 0) { Add-CbcAdviceItem $list $Catalog 'disk-failing' @{ name = (@($failing | ForEach-Object { [string]$_.Name }) -join ', ') } }
        elseif ($warning.Count -gt 0) { Add-CbcAdviceItem $list $Catalog 'disk-warning' @{ name = (@($warning | ForEach-Object { [string]$_.Name }) -join ', ') } }
        elseif (@($physical | Where-Object { $_.Health -eq 'Healthy' }).Count -gt 0) { Add-CbcAdviceItem $list $Catalog 'disk-health-ok' }
    }

    # ---------- Sécurité ----------
    if ($hasHealth) {
        if (-not (Get-CbcProp $Health 'AntivirusChecked' $false)) { Add-CbcAdviceItem $list $Catalog 'antivirus-unknown' }
        else {
            $on = @(@(Get-CbcProp $Health 'Antivirus' @()) | Where-Object { $_.Enabled })
            $names = (@($on | ForEach-Object { [string]$_.Name }) -join ', ')
            if ($on.Count -eq 0) { Add-CbcAdviceItem $list $Catalog 'antivirus-off' }
            elseif (@($on | Where-Object { -not $_.UpToDate }).Count -gt 0) { Add-CbcAdviceItem $list $Catalog 'antivirus-outdated' @{ names = $names } }
            else { Add-CbcAdviceItem $list $Catalog 'antivirus-ok' @{ names = $names } }
        }
        if (Get-CbcProp $Health 'FirewallChecked' $false) {
            $off = @(Get-CbcProp $Health 'FirewallOff' @())
            $third = @(Get-CbcProp $Health 'FirewallThirdParty' @())
            if ($off.Count -eq 0) { Add-CbcAdviceItem $list $Catalog 'firewall-ok' @{ names = 'Pare-feu Windows' } }
            elseif ($third.Count -gt 0) { Add-CbcAdviceItem $list $Catalog 'firewall-ok' @{ names = ($third -join ', ') } }
            else { Add-CbcAdviceItem $list $Catalog 'firewall-off' @{ profiles = ($off -join ', ') } }
        }
    }

    # ---------- Windows ----------
    if ($hasHealth) {
        $last = Get-CbcProp $Health 'LastUpdate' $null
        if ($last -is [datetime]) {
            $days = [int][Math]::Floor(($now - $last).TotalDays)
            $values = @{ date = $last.ToString('dd/MM/yyyy'); days = $days }
            if ($days -gt (Get-CbcAdviceThreshold $Catalog 'updatesVeryLateDays' 90)) { Add-CbcAdviceItem $list $Catalog 'updates-very-late' $values }
            elseif ($days -gt (Get-CbcAdviceThreshold $Catalog 'updatesLateDays' 45)) { Add-CbcAdviceItem $list $Catalog 'updates-late' $values }
            else { Add-CbcAdviceItem $list $Catalog 'updates-ok' $values }
        }
        else { Add-CbcAdviceItem $list $Catalog 'updates-unknown' }
    }
    $osName = [string](Get-CbcProp $Info 'OsName' '')
    $display = [string](Get-CbcProp $Info 'OsDisplayVersion' '')
    $ended = @(Get-CbcProp $Catalog 'win11EndedVersions' @())
    if ($osName -match 'Windows 10' -and $osName -notmatch 'LTSC|LTSB|IoT') { Add-CbcAdviceItem $list $Catalog 'windows10' @{ os = $osName } }
    elseif ($osName -match 'Windows 11' -and $display -and ($ended -contains $display) -and $osName -notmatch 'Entreprise|Enterprise|ducation|IoT|LTSC') {
        Add-CbcAdviceItem $list $Catalog 'win11-old' @{ os = $osName; version = $display }
    }
    elseif ($osName -match 'Windows 1[01]') { Add-CbcAdviceItem $list $Catalog 'windows-ok' @{ os = $osName; version = $display } }
    $act = [string](Get-CbcProp $Info 'Activation' '')
    if ($act -eq 'Activé') { Add-CbcAdviceItem $list $Catalog 'activation-ok' }
    elseif (-not $act -or $act -eq 'Inconnu') { Add-CbcAdviceItem $list $Catalog 'activation-unknown' }
    else { Add-CbcAdviceItem $list $Catalog 'activation' @{ state = $act } }
    if ($hasHealth) {
        if (Get-CbcProp $Health 'RebootPending' $false) { Add-CbcAdviceItem $list $Catalog 'reboot-pending' }
        else { Add-CbcAdviceItem $list $Catalog 'reboot-ok' }
        $boot = Get-CbcProp $Health 'LastBoot' $null
        if ($boot -is [datetime]) {
            $upDays = [int][Math]::Floor(($now - $boot).TotalDays)
            if ($upDays -ge (Get-CbcAdviceThreshold $Catalog 'uptimeDays' 7)) { Add-CbcAdviceItem $list $Catalog 'uptime-long' @{ days = $upDays } }
            else { Add-CbcAdviceItem $list $Catalog 'uptime-ok' @{ date = $boot.ToString('dd/MM/yyyy à HH:mm') } }
        }
        if (Get-CbcProp $Health 'RestorePointChecked' $false) {
            $rp = Get-CbcProp $Health 'LastRestorePoint' $null
            if ($rp -is [datetime]) {
                $rpDays = [int][Math]::Floor(($now - $rp).TotalDays)
                $values = @{ date = $rp.ToString('dd/MM/yyyy'); days = $rpDays }
                if ($rpDays -gt (Get-CbcAdviceThreshold $Catalog 'restorePointDays' 30)) { Add-CbcAdviceItem $list $Catalog 'restore-old' $values }
                else { Add-CbcAdviceItem $list $Catalog 'restore-ok' $values }
            }
            else { Add-CbcAdviceItem $list $Catalog 'restore-none' }
        }
        if (Get-CbcProp $Health 'StartupChecked' $false) {
            $count = [int](Get-CbcProp $Health 'StartupCount' 0)
            if ($count -gt (Get-CbcAdviceThreshold $Catalog 'startupMax' 10)) {
                $startupNames = @(Get-CbcProp $Health 'StartupNames' @())
                $detail = 'Au démarrage : {0}.' -f (@($startupNames | Select-Object -First 15) -join ', ')
                Add-CbcAdviceItem $list $Catalog 'startup-many' @{ count = $count } $detail
            }
            else { Add-CbcAdviceItem $list $Catalog 'startup-ok' @{ count = $count } }
        }
    }

    # ---------- Prêt en cas de panne (src\Engine\Rescue.ps1) ----------
    $ready = $null
    if ($hasHealth) { $ready = Get-CbcProp $Health 'Ready' $null }
    if ($ready) {
        $letter = $env:SystemDrive
        if (-not [bool](Get-CbcProp $ready 'Admin' $false)) { Add-CbcAdviceItem $list $Catalog 'ready-unknown' }
        else {
            switch ([string]$ready.SysProtect) {
                'on' { Add-CbcAdviceItem $list $Catalog 'sysprotect-ok' @{ letter = $letter } }
                'off' { Add-CbcAdviceItem $list $Catalog 'sysprotect-off' @{ letter = $letter } }
                'policy' { Add-CbcAdviceItem $list $Catalog 'sysprotect-policy' @{ letter = $letter } }
            }
            switch ([string]$ready.WinRe) {
                'on' { Add-CbcAdviceItem $list $Catalog 'winre-ok' }
                'off' { Add-CbcAdviceItem $list $Catalog 'winre-off' }
            }
            $bitlocker = [string]$ready.BitLocker
            if ($bitlocker -eq 'off') { Add-CbcAdviceItem $list $Catalog 'bitlocker-off' @{ letter = $letter } }
            elseif ($bitlocker -eq 'paused') { Add-CbcAdviceItem $list $Catalog 'bitlocker-paused' @{ letter = $letter } }
            elseif ($bitlocker -eq 'on' -or $bitlocker -eq 'progress') {
                $detail = ''
                if (-not [bool]$ready.BitLockerRecovery) { $detail = "Aucune clé de récupération n'a été trouvée sur ce PC : ajoutez-en une (Panneau de configuration > Chiffrement de lecteur BitLocker > Sauvegarder votre clé de récupération)." }
                Add-CbcAdviceItem $list $Catalog 'bitlocker-on' @{ letter = $letter } $detail
            }
        }
        # Lisibles sans les droits administrateur
        if ([string]$ready.RegBackup -eq 'on') {
            $when = 'la première copie sera faite pendant la nuit'
            if ($ready.RegBackupDate -is [datetime]) { $when = 'dernière copie le {0}' -f $ready.RegBackupDate.ToString('dd/MM/yyyy') }
            Add-CbcAdviceItem $list $Catalog 'regbackup-ok' @{ when = $when }
        }
        else { Add-CbcAdviceItem $list $Catalog 'regbackup-off' }
        if ($ready.RescueKey -is [datetime]) {
            Add-CbcAdviceItem $list $Catalog 'rescuekey-ok' @{ date = $ready.RescueKey.ToString('dd/MM/yyyy'); when = (Format-CbcAgo $ready.RescueKey) }
        }
        else { Add-CbcAdviceItem $list $Catalog 'rescuekey-none' }
    }

    # ---------- Plantages récents et mises à jour en pause (page « Après une panne ») ----------
    if ($hasHealth) {
        $crash = Get-CbcProp $Health 'Crashes' $null
        if ($crash -and [bool](Get-CbcProp $crash 'Checked' $false)) {
            $crashDays = [int](Get-CbcProp $crash 'Days' 30)
            $lastCrash = Get-CbcProp $crash 'Last' $null
            $lastText = ''
            if ($lastCrash -is [datetime]) { $lastText = $lastCrash.ToString('dd/MM/yyyy') }
            $bsod = [int](Get-CbcProp $crash 'Bsod' 0)
            $powerLoss = [int](Get-CbcProp $crash 'Power' 0)
            $diskErrors = [int](Get-CbcProp $crash 'Disk' 0)
            if ($bsod -ge 3) { Add-CbcAdviceItem $list $Catalog 'crash-bsod-many' @{ count = $bsod; days = $crashDays; date = $lastText } }
            elseif ($bsod -gt 0) { Add-CbcAdviceItem $list $Catalog 'crash-bsod' @{ count = $bsod; days = $crashDays; date = $lastText } }
            if ($powerLoss -gt 0) { Add-CbcAdviceItem $list $Catalog 'crash-power' @{ count = $powerLoss; days = $crashDays } }
            if ($diskErrors -gt 0) { Add-CbcAdviceItem $list $Catalog 'crash-disk' @{ count = $diskErrors; days = $crashDays } }
            if (($bsod + $powerLoss + $diskErrors) -eq 0) { Add-CbcAdviceItem $list $Catalog 'crash-ok' @{ days = $crashDays } }
        }
        $pausedUntil = Get-CbcProp $Health 'UpdatesPausedUntil' $null
        if ($pausedUntil -is [datetime]) { Add-CbcAdviceItem $list $Catalog 'updates-paused' @{ date = $pausedUntil.ToString('dd/MM/yyyy') } }
    }

    # ---------- Matériel ----------
    $ramGb = 0
    $m = [regex]::Match([string](Get-CbcProp $Info 'Ram' ''), '^\d+')
    if ($m.Success) { $ramGb = [int]$m.Value }
    if ($ramGb -gt 0) {
        $values = @{ ram = [string]$Info.Ram }
        if ($ramGb -lt (Get-CbcAdviceThreshold $Catalog 'ramMinGb' 8)) { Add-CbcAdviceItem $list $Catalog 'ram-low' $values }
        else { Add-CbcAdviceItem $list $Catalog 'ram-ok' $values }
    }
    if ($hasHealth) {
        $battery = Get-CbcProp $Health 'BatteryHealth' $null
        if ($null -ne $battery) {
            $pct = [int]$battery
            if ($pct -lt (Get-CbcAdviceThreshold $Catalog 'batteryWornPct' 60)) { Add-CbcAdviceItem $list $Catalog 'battery-worn' @{ pct = $pct } }
            elseif ($pct -lt (Get-CbcAdviceThreshold $Catalog 'batteryLowPct' 80)) { Add-CbcAdviceItem $list $Catalog 'battery-low' @{ pct = $pct } }
            else { Add-CbcAdviceItem $list $Catalog 'battery-ok' @{ pct = $pct } }
        }
    }
    $gpu = @(Get-CbcProp $Info 'Gpus' @()) | Select-Object -First 1
    if ($gpu) {
        $gpuName = [string]$gpu.Name
        if ($gpuName -match 'Basic Display|affichage de base') { Add-CbcAdviceItem $list $Catalog 'gpu-no-driver' @{ gpu = $gpuName } }
        elseif ($gpu.DriverDate) {
            try {
                $driverDate = [datetime]::ParseExact([string]$gpu.DriverDate, 'dd/MM/yyyy', [Globalization.CultureInfo]::InvariantCulture)
                $values = @{ gpu = $gpuName; date = [string]$gpu.DriverDate }
                if (($now - $driverDate).TotalDays -gt (Get-CbcAdviceThreshold $Catalog 'gpuDriverOldDays' 365)) { Add-CbcAdviceItem $list $Catalog 'gpu-driver-old' $values }
                else { Add-CbcAdviceItem $list $Catalog 'gpu-driver-ok' $values }
            }
            catch { }
        }
    }
    if ($hasHealth -and (Get-CbcProp $Health 'DevicesChecked' $false)) {
        $bad = @(Get-CbcProp $Health 'DeviceErrors' @())
        if ($bad.Count -gt 0) {
            $detail = 'Concerné(s) : {0}.' -f (@($bad | Select-Object -First 8) -join ', ')
            Add-CbcAdviceItem $list $Catalog 'devices-error' @{ count = $bad.Count } $detail
        }
        else { Add-CbcAdviceItem $list $Catalog 'devices-ok' }
    }

    # ---------- Écran et mémoire qui brident le matériel (page « Mon matériel ») ----------
    $hw = $null
    if ($hasHealth) { $hw = Get-CbcProp $Health 'Hardware' $null }
    if ($hw) {
        $dedicatedHw = @($hw.Gpus | Where-Object { -not $_.Integrated })
        if (-not [bool](Get-CbcProp $Info 'IsLaptop' $false) -and $dedicatedHw.Count -gt 0) {
            foreach ($d in @($hw.Displays | Where-Object { $_.Primary })) {
                $on = @($hw.Gpus | Where-Object { [string]$_.Name -eq [string]$d.Adapter }) | Select-Object -First 1
                if ($on -and [bool]$on.Integrated) { Add-CbcAdviceItem $list $Catalog 'screen-on-board' @{ gpu = [string]$dedicatedHw[0].Name } }
            }
        }
        foreach ($d in @($hw.Displays)) {
            if ([int]$d.MaxHz -ge [int]$d.Hz + 10 -and [int]$d.MaxHz -ge 75) {
                Add-CbcAdviceItem $list $Catalog 'screen-hz-low' @{ hz = $d.Hz; max = $d.MaxHz }
                break
            }
        }
        $ramHw = $hw.Ram
        $stickCount = @($ramHw.Sticks).Count
        if ([bool]$ramHw.Soldered) { $stickCount = 0 }
        if ($stickCount -eq 1 -and [int]$ramHw.Slots -ge 2) { Add-CbcAdviceItem $list $Catalog 'ram-single' @{ ram = ('{0} Go' -f @($ramHw.Sticks)[0].SizeGB) } }
        elseif ([bool]$ramHw.SameChannel) { Add-CbcAdviceItem $list $Catalog 'ram-same-channel' @{ count = $stickCount } }
        $laptopHw = [bool](Get-CbcProp $Info 'IsLaptop' $false)
        if (-not $laptopHw -and -not [bool]$ramHw.Soldered -and [int]$ramHw.Configured -gt 0 -and [int]$ramHw.Rated -gt [int]$ramHw.Configured + 100 -and -not (Test-CbcRamLocked -Cpu $hw.Cpu -Board $hw.Board)) {
            Add-CbcAdviceItem $list $Catalog 'ram-xmp' @{ hz = $ramHw.Configured; max = $ramHw.Rated }
        }
    }

    # ---------- Alimentation et optimisations ----------
    if ($hasHealth) {
        $power = Get-CbcProp $Health 'PowerScheme' $null
        if ($power -and $power.Guid) {
            $values = @{ plan = [string]$power.Name }
            $laptop = [bool](Get-CbcProp $Info 'IsLaptop' $false)
            if ($laptop -and [string]$power.Guid -eq (Get-CbcPowerSchemeGuid 'SCHEME_MIN')) { Add-CbcAdviceItem $list $Catalog 'power-laptop-high' $values }
            elseif (-not $laptop -and [string]$power.Guid -eq (Get-CbcPowerSchemeGuid 'SCHEME_MAX')) { Add-CbcAdviceItem $list $Catalog 'power-desktop-saver' $values }
            else { Add-CbcAdviceItem $list $Catalog 'power-ok' $values }
        }
    }
    # Config conseillée PC fixe / PC portable (page Optimisation)
    if ($Optim -and [int](Get-CbcProp $Optim 'Total' 0) -gt 0) {
        $total = [int]$Optim.Total
        $done = [int]$Optim.Done
        $values = @{ config = [string]$Optim.Name; total = $total; done = $done; todo = ($total - $done); names = (@($Optim.Missing) -join ', ') }
        if ($done -ge $total) { Add-CbcAdviceItem $list $Catalog 'optim-ok' $values }
        else { Add-CbcAdviceItem $list $Catalog 'optim-todo' $values }
    }

    return @($list | Sort-Object Rank, Order)
}

# Nombre de conseils par niveau
function Get-CbcAdviceCounts {
    param([object[]]$Advice)
    $counts = @{ urgent = 0; conseil = 0; info = 0; unknown = 0; ok = 0 }
    foreach ($a in @($Advice)) {
        $key = [string]$a.Level
        if (-not $counts.ContainsKey($key)) { $key = 'ok' }
        $counts[$key] = $counts[$key] + 1
    }
    return $counts
}
