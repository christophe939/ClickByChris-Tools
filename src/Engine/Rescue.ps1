# =====================================================================
#  Click by Chris Tools - Prêt en cas de panne et clé de secours
#  - Get-CbcReadyInfo : ce qui aidera le jour où Windows ne démarre plus
#    (protection du système, menu de récupération, copie du registre,
#    BitLocker, clé de secours). Lecture seule, pendant l'analyse du PC.
#  - Invoke-CbcReady : met en place ce qui manque (avec accord).
#  - New-CbcRescueKey : copie le menu de secours (dossier secours\) sur
#    une clé USB, sans l'effacer.
# =====================================================================

# Protection du système (points de restauration) sur le disque Windows :
# on | off | policy (interdite par une stratégie) | unknown
function Get-CbcSysProtectState {
    if (-not (Test-CbcAdmin)) { return 'unknown' }
    $policy = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore' -ErrorAction SilentlyContinue
    if ([int](Get-CbcProp $policy 'DisableSR' 0) -eq 1) { return 'policy' }
    # Volumes protégés : liste tenue par Windows (\\?\Volume{…}\:(C%3A))
    $guid = ''
    try {
        $vol = Get-CimInstance -ClassName Win32_Volume -Filter ("DriveLetter='{0}'" -f $env:SystemDrive) -ErrorAction Stop | Select-Object -First 1
        if ($vol) { $guid = [regex]::Match([string]$vol.DeviceID, '\{[0-9A-Fa-f-]{36}\}').Value }
    }
    catch { }
    $clients = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SPP\Clients' -ErrorAction SilentlyContinue
    $entries = Get-CbcProp $clients '{09F7EDC5-294E-4180-AF6A-FB0E6A0E9513}' $null
    if ($null -ne $entries) {
        $letter = [regex]::Escape($env:SystemDrive.TrimEnd(':'))
        foreach ($entry in @($entries)) {
            $text = [string]$entry
            if ($guid -and $text.IndexOf($guid, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { return 'on' }
            if ($text -match ('(?i)\(\s*{0}(:|%3A)' -f $letter)) { return 'on' }
        }
        return 'off'
    }
    $restore = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' -ErrorAction SilentlyContinue
    $interval = Get-CbcProp $restore 'RPSessionInterval' $null
    if ($null -eq $interval) { return 'unknown' }
    if ([int]$interval -eq 0) { return 'off' }
    return 'on'
}

# Menu de récupération de Windows (WinRE) : on | off | unknown
function Get-CbcWinReState {
    if (-not (Test-CbcAdmin)) { return 'unknown' }
    $state = 'unknown'
    $exe = Get-CbcSystemTool 'ReAgentc.exe'
    if (Test-Path -LiteralPath $exe) {
        try {
            $lines = @(& $exe /info 2>&1 | ForEach-Object { [string]$_ })
            foreach ($line in $lines) {
                if ($line -notmatch 'Windows RE' -or $line -notmatch ':') { continue }
                $value = $line.Substring($line.LastIndexOf(':') + 1).Trim()
                # « Disabled » ou « Désactivé » d'abord : « Désactivé » contient « activé »
                if ($value -match '(?i)^(disabled|d\S{0,2}sactiv)') { $state = 'off'; break }
                if ($value -match '(?i)^(enabled|activ)') { $state = 'on'; break }
            }
        }
        catch { }
    }
    if ($state -ne 'unknown') { return $state }
    # Repli : ReAgent.xml (InstallState 1 = menu de récupération installé)
    $xmlPath = Join-Path $env:WINDIR 'System32\Recovery\ReAgent.xml'
    if (-not (Test-Path -LiteralPath $xmlPath)) { return $state }
    try {
        $doc = New-Object System.Xml.XmlDocument
        [void]$doc.Load($xmlPath)
        $node = $doc.SelectSingleNode('//InstallState')
        if ($node -and $node.Attributes['state']) {
            if ([string]$node.Attributes['state'].Value -eq '1') { $state = 'on' } else { $state = 'off' }
        }
    }
    catch { }
    return $state
}

# BitLocker sur le disque Windows : off | on | paused | progress | unknown,
# et présence d'une clé de récupération (48 chiffres)
function Get-CbcBitLockerState {
    $r = @{ State = 'unknown'; HasRecovery = $false }
    if (-not (Test-CbcAdmin)) { return $r }
    try {
        $vol = Get-CimInstance -Namespace 'root/CIMV2/Security/MicrosoftVolumeEncryption' -ClassName Win32_EncryptableVolume `
            -Filter ("DriveLetter='{0}'" -f $env:SystemDrive) -ErrorAction Stop | Select-Object -First 1
        if (-not $vol) { $r.State = 'off'; return $r }
        $conversion = Invoke-CimMethod -InputObject $vol -MethodName 'GetConversionStatus' -ErrorAction Stop
        $protection = Invoke-CimMethod -InputObject $vol -MethodName 'GetProtectionStatus' -ErrorAction Stop
        $status = [int]$conversion.ConversionStatus
        if ($status -eq 0) { $r.State = 'off'; return $r }
        if ($status -eq 1 -and [int]$protection.ProtectionStatus -eq 1) { $r.State = 'on' }
        elseif ($status -eq 1) { $r.State = 'paused' }
        else { $r.State = 'progress' }
        $protectors = Invoke-CimMethod -InputObject $vol -MethodName 'GetKeyProtectors' -Arguments @{ KeyProtectorType = [uint32]3 } -ErrorAction Stop
        $r.HasRecovery = (@($protectors.VolumeKeyProtectorID | Where-Object { $_ }).Count -gt 0)
    }
    catch {
        # Pas de BitLocker sur ce Windows (classe ou espace de noms absent)
        $code = [string](Get-CbcProp $_.Exception 'NativeErrorCode' '')
        if ($code -match 'InvalidNamespace|InvalidClass|NotFound') { $r.State = 'off' }
    }
    return $r
}

# Copie automatique du registre : réglage et date de la dernière copie (RegBack)
function Get-CbcRegBackupState {
    $r = @{ State = 'off'; Date = $null }
    $cm = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Configuration Manager' -ErrorAction SilentlyContinue
    if ([int](Get-CbcProp $cm 'EnablePeriodicBackup' 0) -eq 1) { $r.State = 'on' }
    try {
        $item = Get-Item -LiteralPath (Join-Path $env:WINDIR 'System32\config\RegBack\SYSTEM') -Force -ErrorAction Stop
        if ($item.Length -gt 0) { $r.Date = $item.LastWriteTime }
    }
    catch { }
    return $r
}

# Dernier point de restauration (lisible seulement en administrateur)
function Get-CbcLastRestorePointInfo {
    $r = @{ Checked = $false; Date = $null }
    if (-not (Test-CbcAdmin)) { return $r }
    try {
        $points = @(Get-ComputerRestorePoint -ErrorAction Stop)
        $r.Checked = $true
        $last = $points | Sort-Object { [int64]$_.SequenceNumber } | Select-Object -Last 1
        if ($last) { $r.Date = [System.Management.ManagementDateTimeConverter]::ToDateTime([string]$last.CreationTime) }
    }
    catch { $r.Checked = $false }
    return $r
}

# Date de la dernière clé de secours préparée sur ce PC (carnet d'entretien)
function Get-CbcRescueKeyDate {
    try {
        foreach ($e in @(Read-CbcCarnet)) {
            if ([string]$e.Key -ne 'rescue-key') { continue }
            if (@('OK', 'WARN') -contains [string]$e.Status) { return $e.Date }
            # Erreur sur la clé BitLocker seulement : le menu de secours, lui, est prêt
            foreach ($line in @($e.Items)) { if ([string]$line -like '✓ Clé de secours*') { return $e.Date } }
        }
    }
    catch { }
    return $null
}

# Tout ce qui aidera si Windows ne démarre plus (lecture seule)
function Get-CbcReadyInfo {
    param($Restore = $null)
    if (-not $Restore) { $Restore = Get-CbcLastRestorePointInfo }
    $protect = Get-CbcSysProtectState
    # Couper la protection supprime les points : s'il y en a, elle est active
    if ($protect -eq 'off' -and $Restore.Date) { $protect = 'on' }
    $bitlocker = Get-CbcBitLockerState
    $regbackup = Get-CbcRegBackupState
    return [pscustomobject]@{
        Admin             = (Test-CbcAdmin)
        SysProtect        = $protect
        WinRe             = (Get-CbcWinReState)
        BitLocker         = [string]$bitlocker.State
        BitLockerRecovery = [bool]$bitlocker.HasRecovery
        RegBackup         = [string]$regbackup.State
        RegBackupDate     = $regbackup.Date
        RescueKey         = (Get-CbcRescueKeyDate)
        RestoreChecked    = [bool]$Restore.Checked
        LastRestorePoint  = $Restore.Date
    }
}

# ---------------------------------------------------------------------
#  Mise en place (tâche « Prêt en cas de panne »)
# ---------------------------------------------------------------------
function Invoke-CbcReady {
    param([object[]]$Items)
    $list = @($Items | Where-Object { $_ })
    if ($list.Count -eq 0) {
        Add-CbcResult 'Prêt en cas de panne' 'SKIP' 'Rien à préparer'
        return
    }
    $i = 0
    foreach ($item in $list) {
        $i++
        $id = [string](Get-CbcProp $item 'id' '')
        $name = [string](Get-CbcProp $item 'name' $id)
        if (Test-CbcCancel) { Add-CbcResult $name 'SKIP' "Annulé par l'utilisateur"; continue }
        Set-CbcProgress ([int](($i - 1) * 90 / $list.Count)) ('{0} ({1}/{2})' -f $name, $i, $list.Count)
        if ((Test-CbcDemo) -and $id -ne 'restorepoint') {
            Write-CbcLog ('[Démo] {0}' -f $name)
            Invoke-CbcDemoDelay 600 1500
            Add-CbcResult $name 'OK' '[Démo] Simulé'
            continue
        }
        try {
            switch ($id) {
                'sysprotect' { Enable-CbcSystemProtection -Name $name }
                'restorepoint' { [void](New-CbcRestorePoint -Description 'ClickByChris - prêt en cas de panne') }
                'winre' { Enable-CbcWinRe -Name $name }
                'regbackup' { Enable-CbcRegBackup -Name $name }
                default { Add-CbcResult $name 'ERROR' ('Préparation inconnue : {0}' -f $id) }
            }
        }
        catch { Add-CbcResult $name 'ERROR' $_.Exception.Message }
    }
    Set-CbcProgress 95 'Vérification…'
    try { $CbcSync.Data.Ready = Get-CbcReadyInfo } catch { $CbcSync.Data.Ready = $null }
    Set-CbcProgress 100 'Terminé'
}

function Enable-CbcSystemProtection {
    param([string]$Name = 'Protection du système')
    if ((Get-CbcSysProtectState) -eq 'policy') {
        Add-CbcResult $Name 'ERROR' "Interdite par une stratégie du PC (PC d'entreprise, ou réglage d'un logiciel d'optimisation)"
        return
    }
    $drive = '{0}\' -f $env:SystemDrive
    Write-CbcLog ('Activation de la protection du système sur {0}' -f $env:SystemDrive)
    $code = -1
    try {
        $result = Invoke-CimMethod -Namespace 'root/default' -ClassName 'SystemRestore' -MethodName 'Enable' `
            -Arguments @{ Drive = $drive; WaitTillEnabled = $true } -ErrorAction Stop
        $code = [int]$result.ReturnValue
    }
    catch { Write-CbcLog ('Protection du système : {0}' -f $_.Exception.Message) 'WARN' }
    if ($code -ne 0) {
        try {
            Enable-ComputerRestore -Drive $drive -ErrorAction Stop
            $code = 0
        }
        catch { Write-CbcLog ('Enable-ComputerRestore : {0}' -f $_.Exception.Message) 'WARN' }
    }
    if ($code -ne 0) {
        Add-CbcResult $Name 'ERROR' "Windows a refusé l'activation (détails dans les logs)"
        return
    }
    Set-CbcShadowStorageMin -Percent 5
    Add-CbcResult $Name 'OK' ('Activée sur {0} : Windows peut créer des points de restauration' -f $env:SystemDrive)
}

# Place réservée aux points de restauration : au moins Percent % du disque
# (Windows met parfois 1 à 3 % : les points disparaissent vite). Jamais réduite.
function Set-CbcShadowStorageMin {
    param([int]$Percent = 5)
    try {
        $vol = Get-CimInstance -ClassName Win32_Volume -Filter ("DriveLetter='{0}'" -f $env:SystemDrive) -ErrorAction Stop | Select-Object -First 1
        if (-not $vol -or [double]$vol.Capacity -le 0) { return }
        $want = [double]$vol.Capacity * $Percent / 100
        $storage = $null
        foreach ($s in @(Get-CimInstance -ClassName Win32_ShadowStorage -ErrorAction Stop)) {
            if ([string](Get-CbcProp $s.Volume 'DeviceID' '') -eq [string]$vol.DeviceID) { $storage = $s }
        }
        if ($storage -and [double]$storage.MaxSpace -ge $want) { return }
        $code = Invoke-CbcProcess -File (Get-CbcSystemTool 'vssadmin.exe') -Arguments ('Resize ShadowStorage /For={0} /On={0} /MaxSize={1}%' -f $env:SystemDrive, $Percent)
        if ($code -eq 0) { Write-CbcLog ('Place réservée aux points de restauration : {0} % du disque' -f $Percent) 'OK' }
    }
    catch { }
}

function Enable-CbcWinRe {
    param([string]$Name = 'Menu de récupération de Windows')
    if ((Get-CbcWinReState) -eq 'on') {
        Add-CbcResult $Name 'OK' 'Déjà activé'
        return
    }
    $code = Invoke-CbcProcess -File (Get-CbcSystemTool 'ReAgentc.exe') -Arguments '/enable'
    if ((Get-CbcWinReState) -eq 'on') {
        Add-CbcResult $Name 'OK' "Activé : il s'ouvrira si Windows ne démarre plus"
        return
    }
    Add-CbcResult $Name 'WARN' ("Activation impossible (code {0}) : le fichier Winre.wim manque sans doute. Une clé de récupération Windows (page Dépannage) peut le remplacer." -f $code)
}

function Enable-CbcRegBackup {
    param([string]$Name = 'Copie automatique du registre')
    Invoke-CbcFeatureScript -Id 'regbackup'
    # Première copie tout de suite (tâche RegIdleBackup de Windows)
    $code = Invoke-CbcProcess -File (Get-CbcSystemTool 'schtasks.exe') -Arguments '/run /i /tn "\Microsoft\Windows\Registry\RegIdleBackup"'
    if ($code -eq 0) { Add-CbcResult $Name 'OK' 'Activée : une copie est faite maintenant, puis chaque jour' }
    else { Add-CbcResult $Name 'OK' 'Activée : la première copie sera faite cette nuit' }
}

# ---------------------------------------------------------------------
#  Clé de secours USB
# ---------------------------------------------------------------------
# Lettres des disques branchés en USB (disques externes vus comme « fixes »)
function Get-CbcUsbLetters {
    $usb = @{}
    try {
        foreach ($disk in @(Get-Disk -ErrorAction Stop)) {
            if ([string]$disk.BusType -ne 'USB') { continue }
            foreach ($part in @(Get-Partition -DiskNumber $disk.Number -ErrorAction SilentlyContinue)) {
                $c = [char]$part.DriveLetter
                if ([int]$c -eq 0) { continue }
                $usb[('{0}:' -f $c)] = ([string]$disk.FriendlyName).Trim()
            }
        }
    }
    catch { }
    return $usb
}

# Clés et disques USB branchés (sans le disque de Windows)
function Get-CbcUsbDrives {
    $logical = @(Get-CimInstance -ClassName Win32_LogicalDisk -ErrorAction SilentlyContinue)
    $usb = @{}
    $otherFixed = @($logical | Where-Object { [int]$_.DriveType -eq 3 -and ([string]$_.DeviceID).ToUpper() -ne $env:SystemDrive.ToUpper() })
    if ($otherFixed.Count -gt 0) {
        $usb = Get-CbcUsbLetters
    }
    $list = New-Object System.Collections.ArrayList
    foreach ($ld in $logical) {
        $letter = ([string]$ld.DeviceID).ToUpper()
        if (-not $letter -or $letter -eq $env:SystemDrive.ToUpper()) { continue }
        $type = [int]$ld.DriveType
        if (-not ($type -eq 2 -or ($type -eq 3 -and $usb.ContainsKey($letter)))) { continue }
        $size = [double]$ld.Size
        if ($size -le 0) { continue }
        $version = ''
        $script = Join-Path ('{0}\' -f $letter) 'SECOURS.cmd'
        if (Test-Path -LiteralPath $script) { $version = Get-CbcRescueScriptVersion -Path $script }
        [void]$list.Add([pscustomobject]@{
                Letter     = $letter
                Label      = ([string]$ld.VolumeName).Trim()
                Model      = [string]$usb[$letter]
                FileSystem = [string]$ld.FileSystem
                SizeGB     = [Math]::Round($size / 1GB, 1)
                FreeGB     = [Math]::Round([double]$ld.FreeSpace / 1GB, 1)
                KeyVersion = $version
            })
    }
    return $list.ToArray()
}

# Version du menu de secours (ligne « set "CBC_VERSION=1.0" »)
function Get-CbcRescueScriptVersion {
    param([string]$Path)
    try {
        foreach ($line in @(Get-Content -LiteralPath $Path -TotalCount 40 -ErrorAction Stop)) {
            $m = [regex]::Match([string]$line, '^set "CBC_VERSION=([0-9.]+)"')
            if ($m.Success) { return $m.Groups[1].Value }
        }
    }
    catch { }
    return '?'
}

function New-CbcRescueKey {
    param([string]$Drive, [string]$PcLabel = '', [string]$OsLabel = '', [string]$AppLabel = 'Click by Chris Tools', [bool]$SaveBitLocker = $false)
    $name = 'Clé de secours'
    $letter = ([string]$Drive).Trim().TrimEnd('\').ToUpper()
    if ($letter -notmatch '^[A-Z]:$' -or $letter -eq $env:SystemDrive.ToUpper()) {
        Add-CbcResult $name 'ERROR' ('Lecteur refusé : {0}' -f $letter)
        return
    }
    $source = Get-CbcPath 'secours'
    $files = @('SECOURS.cmd', 'LISEZ-MOI.txt')
    foreach ($f in $files) {
        if (-not (Test-Path -LiteralPath (Join-Path $source $f))) {
            Add-CbcResult $name 'ERROR' ("Fichier manquant dans l'outil : secours\{0} (retéléchargez l'outil)" -f $f)
            return
        }
    }
    $version = Get-CbcRescueScriptVersion -Path (Join-Path $source 'SECOURS.cmd')
    if (Test-CbcDemo) {
        Write-CbcLog ('[Démo] Préparation de la clé de secours sur {0}' -f $letter)
        Invoke-CbcDemoDelay 900 1800
        Add-CbcResult $name 'OK' ('[Démo] Clé de secours v{0} simulée sur {1}' -f $version, $letter)
        return
    }
    $root = '{0}\' -f $letter
    if (-not (Test-Path -LiteralPath $root)) {
        Add-CbcResult $name 'ERROR' ("La clé {0} n'est plus branchée" -f $letter)
        return
    }

    Set-CbcProgress 15 ('Copie du menu de secours sur {0}…' -f $letter)
    $data = Join-Path $root 'ClickByChris-Secours'
    try {
        foreach ($f in $files) {
            Copy-Item -LiteralPath (Join-Path $source $f) -Destination (Join-Path $root $f) -Force -ErrorAction Stop
        }
        if (-not (Test-Path -LiteralPath $data)) { [void](New-Item -ItemType Directory -Path $data -Force -ErrorAction Stop) }
    }
    catch {
        Add-CbcResult $name 'ERROR' ("Copie impossible sur {0} (clé pleine ou protégée en écriture ?) : {1}" -f $letter, $_.Exception.Message)
        return
    }

    # Fiche du PC : aide à reconnaître les disques dans le menu de récupération
    Set-CbcProgress 45 'Fiche du PC…'
    $lines = New-Object System.Collections.Generic.List[string]
    [void]$lines.Add('Clé de secours Click by Chris')
    [void]$lines.Add(('Préparée le {0} avec {1}' -f (Get-Date -Format 'dd/MM/yyyy à HH:mm'), $AppLabel))
    [void]$lines.Add(('Menu de secours : version {0}' -f $version))
    [void]$lines.Add('')
    if ($PcLabel) { [void]$lines.Add(('PC : {0}' -f $PcLabel)) }
    if ($OsLabel) { [void]$lines.Add(('Windows : {0}' -f $OsLabel)) }
    [void]$lines.Add('')
    [void]$lines.Add('Disques de ce PC (dans le menu de récupération, les lettres peuvent changer : repérez-vous à la taille) :')
    try {
        foreach ($ld in @(Get-CimInstance -ClassName Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction Stop)) {
            if ([double]$ld.Size -le 0) { continue }
            $mark = ''
            if ([string]$ld.DeviceID -eq $env:SystemDrive) { $mark = '  <- Windows' }
            [void]$lines.Add(('  {0}  {1} Go  {2}{3}' -f $ld.DeviceID, [Math]::Round([double]$ld.Size / 1GB), $ld.FileSystem, $mark))
        }
    }
    catch { }
    try { [System.IO.File]::WriteAllLines((Join-Path $data 'cle-preparee.txt'), $lines.ToArray(), (New-Object System.Text.UTF8Encoding($true))) }
    catch { Write-CbcLog ('Fiche du PC non écrite : {0}' -f $_.Exception.Message) 'WARN' }

    # Nom de la clé, seulement si elle n'en a pas (repérable dans le menu de récupération)
    $fileSystem = ''
    try {
        $ld = Get-CimInstance -ClassName Win32_LogicalDisk -Filter ("DeviceID='{0}'" -f $letter) -ErrorAction Stop | Select-Object -First 1
        $fileSystem = [string]$ld.FileSystem
        if (-not ([string]$ld.VolumeName).Trim()) {
            $code = Invoke-CbcProcess -File (Get-CbcSystemTool 'label.exe') -Arguments ('{0} CBC-SECOURS' -f $letter)
            if ($code -eq 0) { Write-CbcLog ('Clé {0} nommée CBC-SECOURS' -f $letter) 'OK' }
        }
    }
    catch { }

    # Clé de récupération BitLocker (seulement si l'utilisateur l'a demandé)
    if ($SaveBitLocker) {
        Set-CbcProgress 70 'Clé de récupération BitLocker…'
        try {
            $count = Save-CbcBitLockerKeyFile -Root $root -PcLabel $PcLabel
            if ($count -gt 0) { Add-CbcResult 'Clé de récupération BitLocker' 'OK' 'Enregistrée sur la clé USB (dossier BitLocker) : rangez la clé USB en lieu sûr' }
            else { Add-CbcResult 'Clé de récupération BitLocker' 'WARN' 'Aucune clé de récupération trouvée sur ce PC' }
        }
        catch { Add-CbcResult 'Clé de récupération BitLocker' 'ERROR' $_.Exception.Message }
    }

    Set-CbcProgress 90 'Vérification…'
    $copied = Get-CbcRescueScriptVersion -Path (Join-Path $root 'SECOURS.cmd')
    if ($copied -ne $version) {
        Add-CbcResult $name 'ERROR' ('La copie sur {0} a échoué : vérifiez que la clé n''est pas pleine ou protégée en écriture' -f $letter)
        return
    }
    $detail = 'Menu de secours v{0} prêt sur {1}' -f $version, $letter
    if ($fileSystem -eq 'FAT32') { $detail = '{0} (clé en FAT32 : les fichiers de plus de 4 Go ne pourront pas y être sauvegardés)' -f $detail }
    Add-CbcResult $name 'OK' $detail
    Set-CbcProgress 100 'Clé prête'
}

# Enregistre les clés de récupération BitLocker du disque Windows sur la clé USB
# (fichier texte lu par SECOURS.cmd pour déverrouiller le disque). Jamais dans les logs.
function Save-CbcBitLockerKeyFile {
    param([string]$Root, [string]$PcLabel = '')
    $vol = Get-CimInstance -Namespace 'root/CIMV2/Security/MicrosoftVolumeEncryption' -ClassName Win32_EncryptableVolume `
        -Filter ("DriveLetter='{0}'" -f $env:SystemDrive) -ErrorAction Stop | Select-Object -First 1
    if (-not $vol) { return 0 }
    $protectors = Invoke-CimMethod -InputObject $vol -MethodName 'GetKeyProtectors' -Arguments @{ KeyProtectorType = [uint32]3 } -ErrorAction Stop
    $dir = Join-Path $Root 'BitLocker'
    $count = 0
    foreach ($id in @($protectors.VolumeKeyProtectorID | Where-Object { $_ })) {
        $secret = Invoke-CimMethod -InputObject $vol -MethodName 'GetKeyProtectorNumericalPassword' -Arguments @{ VolumeKeyProtectorID = [string]$id } -ErrorAction Stop
        $password = [string]$secret.NumericalPassword
        if ($password -notmatch '^\d{6}(-\d{6}){7}$') { continue }
        if (-not (Test-Path -LiteralPath $dir)) { [void](New-Item -ItemType Directory -Path $dir -Force) }
        $short = ([string]$id).Trim('{', '}').Split('-')[0].ToUpper()
        $text = @(
            'CLE DE RECUPERATION BITLOCKER - Click by Chris',
            '',
            ('Disque : {0} (Windows)' -f $env:SystemDrive),
            ('PC : {0}' -f $PcLabel),
            ('Identifiant de la cle : {0}' -f $short),
            ('Identifiant complet : {0}' -f $id),
            ('Enregistree le : {0}' -f (Get-Date -Format 'dd/MM/yyyy HH:mm')),
            '',
            'La ligne suivante sert au menu de secours (SECOURS.cmd) :',
            ('CLE={0}' -f $password),
            '',
            'A GARDER EN LIEU SUR : avec cette cle USB et le PC, on peut lire',
            'tous les fichiers du disque. Ne la rangez pas avec le PC.'
        )
        $file = Join-Path $dir ('Cle-BitLocker-{0}-{1}.txt' -f $env:SystemDrive.TrimEnd(':'), $short)
        [System.IO.File]::WriteAllLines($file, [string[]]$text, (New-Object System.Text.ASCIIEncoding))
        $count++
    }
    return $count
}
