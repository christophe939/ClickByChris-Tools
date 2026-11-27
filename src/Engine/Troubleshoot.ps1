# =====================================================================
#  Click by Chris Tools - Dépannage : réparations rapides et
#  fonctionnalités Windows.
#  Inspiré des « Fixes » et « Features » de WinUtil (Chris Titus Tech,
#  licence MIT), réécrit et limité aux opérations ciblées : la remise à
#  zéro de Windows Update ne supprime pas toutes les stratégies du PC.
# =====================================================================

# Lance un programme sans fenêtre et renvoie son code retour
function Invoke-CbcProcess {
    param([Parameter(Mandatory = $true)][string]$File, [string]$Arguments = '')
    $params = @{ FilePath = $File; WindowStyle = 'Hidden'; PassThru = $true }
    if ($Arguments) { $params.ArgumentList = $Arguments }
    $proc = Start-Process @params
    $null = $proc.Handle          # garde le handle : sinon ExitCode peut rester vide
    $proc.WaitForExit()
    return $proc.ExitCode
}

function Get-CbcSystemTool {
    param([string]$Name)
    return (Join-Path $env:WINDIR ('System32\{0}' -f $Name))
}

# Ouvre un fichier ou une adresse avec les droits normaux (via l'Explorateur)
function Start-CbcUserProcess {
    param([string]$Path)
    Start-Process -FilePath (Join-Path $env:WINDIR 'explorer.exe') -ArgumentList ('"{0}"' -f $Path)
}

function Invoke-CbcFix {
    param([Parameter(Mandatory = $true)][string]$Id, [string]$Name = '')
    if (-not $Name) { $Name = $Id }
    if (Test-CbcDemo) {
        Write-CbcLog ('[Démo] Réparation « {0} »' -f $Name)
        Invoke-CbcDemoDelay 800 2000
        Add-CbcResult $Name 'OK' '[Démo] Réparation simulée'
        return
    }
    Write-CbcLog ('Réparation : {0}' -f $Name)
    try {
        switch ($Id) {
            'repair' { Repair-CbcSystemFiles -Name $Name }
            'disk' { Test-CbcSystemDisk -Name $Name }
            'network' { Reset-CbcNetwork -Name $Name }
            'dns' { Clear-CbcDnsCache -Name $Name }
            'wureset' { Reset-CbcWindowsUpdate -Name $Name }
            'winget' { Repair-CbcWinget -Name $Name }
            'time' { Sync-CbcTime -Name $Name }
            'temp' { Clear-CbcTempFiles -Name $Name }
            'explorer' { Restart-CbcExplorer -Name $Name }
            'spooler' { Reset-CbcPrintSpooler -Name $Name }
            'store' { Reset-CbcStoreCache -Name $Name }
            'iconcache' { Reset-CbcIconCache -Name $Name }
            'battery' { New-CbcBatteryReport -Name $Name }
            'autologon' { Start-CbcAutologon -Name $Name }
            default { Add-CbcResult $Name 'ERROR' ('Réparation inconnue : {0}' -f $Id) }
        }
    }
    catch { Add-CbcResult $Name 'ERROR' $_.Exception.Message }
    Set-CbcProgress 100 'Terminé'
}

# ---------- Fichiers système : DISM puis SFC ----------
function Repair-CbcSystemFiles {
    param([string]$Name)
    Set-CbcProgress 5 "DISM : réparation de l'image Windows (peut être long)…"
    Write-CbcLog 'DISM /Online /Cleanup-Image /RestoreHealth'
    $dism = Invoke-CbcProcess -File (Get-CbcSystemTool 'dism.exe') -Arguments '/Online /Cleanup-Image /RestoreHealth'
    $warn = $false
    if ($dism -eq 0) { Write-CbcLog 'DISM : image Windows saine ou réparée' 'OK' }
    elseif ($dism -eq 3010) { Write-CbcLog 'DISM : réparation faite, redémarrage nécessaire' 'WARN'; $warn = $true }
    else { Write-CbcLog ('DISM a échoué (code 0x{0:X8}) : vérifiez la connexion Internet' -f $dism) 'WARN'; $warn = $true }
    if (Test-CbcCancel) { Add-CbcResult $Name 'SKIP' 'Arrêté après DISM'; return }

    Set-CbcProgress 55 'SFC : vérification des fichiers système…'
    Write-CbcLog 'sfc /scannow'
    $sfc = Invoke-CbcProcess -File (Get-CbcSystemTool 'sfc.exe') -Arguments '/scannow'
    if ($sfc -eq 0 -and -not $warn) {
        Add-CbcResult $Name 'OK' 'Image Windows et fichiers système vérifiés'
    }
    elseif ($sfc -eq 0) {
        Add-CbcResult $Name 'WARN' 'Fichiers système vérifiés ; voir le journal pour DISM'
    }
    else {
        Add-CbcResult $Name 'WARN' ('SFC terminé avec le code {0} : détails dans C:\Windows\Logs\CBS\CBS.log' -f $sfc)
    }
}

# ---------- Disque système : analyse en ligne ----------
function Test-CbcSystemDisk {
    param([string]$Name)
    $drive = $env:SystemDrive
    Set-CbcProgress 10 ('Analyse du disque {0}…' -f $drive)
    Write-CbcLog ('chkdsk {0} /scan' -f $drive)
    $code = Invoke-CbcProcess -File (Get-CbcSystemTool 'chkdsk.exe') -Arguments ('{0} /scan' -f $drive)
    if ($null -eq $code) { Add-CbcResult $Name 'ERROR' "chkdsk n'a pas pu être lancé"; return }
    if ($code -eq 0) { Add-CbcResult $Name 'OK' 'Aucune erreur trouvée'; return }
    if ($code -eq 1) { Add-CbcResult $Name 'OK' 'Des erreurs ont été trouvées et corrigées'; return }
    if ($code -eq 2) { Add-CbcResult $Name 'OK' 'Analyse terminée'; return }
    $mark = Invoke-CbcProcess -File (Get-CbcSystemTool 'fsutil.exe') -Arguments ('dirty set {0}' -f $drive)
    if ($mark -eq 0) { Add-CbcResult $Name 'WARN' 'Des erreurs demandent une réparation : elle aura lieu au prochain redémarrage' }
    else { Add-CbcResult $Name 'WARN' ('Des erreurs ont été détectées (code {0}) : lancez « chkdsk {1} /f » puis redémarrez' -f $code, $drive) }
}

# ---------- Réseau ----------
function Reset-CbcNetwork {
    param([string]$Name)
    $steps = @(
        @{ File = 'netsh.exe'; Arguments = 'winsock reset'; Label = 'Winsock' },
        @{ File = 'netsh.exe'; Arguments = 'int ip reset'; Label = 'TCP/IP (IPv4)' },
        @{ File = 'netsh.exe'; Arguments = 'int ipv6 reset'; Label = 'TCP/IP (IPv6)' },
        @{ File = 'netsh.exe'; Arguments = 'winhttp reset proxy'; Label = 'Proxy WinHTTP' },
        @{ File = 'ipconfig.exe'; Arguments = '/flushdns'; Label = 'Cache DNS' }
    )
    $i = 0
    foreach ($step in $steps) {
        $i++
        Set-CbcProgress ([int]($i * 100 / ($steps.Count + 1))) ('Réinitialisation : {0}' -f $step.Label)
        $code = Invoke-CbcProcess -File (Get-CbcSystemTool $step.File) -Arguments $step.Arguments
        if ($code -eq 0) { Write-CbcLog ('{0} réinitialisé' -f $step.Label) 'OK' }
        else { Write-CbcLog ('{0} : terminé avec le code {1}' -f $step.Label, $code) 'WARN' }
    }
    Add-CbcResult $Name 'WARN' 'Réseau réinitialisé : redémarrez le PC pour terminer'
}

function Clear-CbcDnsCache {
    param([string]$Name)
    $code = Invoke-CbcProcess -File (Get-CbcSystemTool 'ipconfig.exe') -Arguments '/flushdns'
    try { Clear-DnsClientCache -ErrorAction Stop } catch { }
    if ($code -eq 0) { Add-CbcResult $Name 'OK' 'Cache DNS vidé' }
    else { Add-CbcResult $Name 'WARN' ('ipconfig /flushdns : code {0}' -f $code) }
}

# ---------- Windows Update ----------
function Reset-CbcWindowsUpdate {
    param([string]$Name)
    $services = @('BITS', 'wuauserv', 'appidsvc', 'cryptsvc')
    Set-CbcProgress 5 'Arrêt des services Windows Update…'
    foreach ($svc in $services) {
        try { Stop-Service -Name $svc -Force -ErrorAction Stop; Write-CbcLog ('Service {0} arrêté' -f $svc) }
        catch { Write-CbcLog ('Service {0} : {1}' -f $svc, $_.Exception.Message) 'WARN' }
    }

    Set-CbcProgress 25 'Nettoyage du cache des mises à jour…'
    Remove-Item -Path (Join-Path $env:ALLUSERSPROFILE 'Microsoft\Network\Downloader\qmgr*.dat') -Force -ErrorAction SilentlyContinue
    $download = Join-Path $env:WINDIR 'SoftwareDistribution\Download'
    $old = Join-Path $env:WINDIR 'SoftwareDistribution\Download.bak'
    if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Recurse -Force -ErrorAction SilentlyContinue }
    if (Test-Path -LiteralPath $download) {
        try {
            Rename-Item -LiteralPath $download -NewName 'Download.bak' -ErrorAction Stop
            Write-CbcLog 'Cache des téléchargements vidé (SoftwareDistribution\Download)' 'OK'
        }
        catch { Write-CbcLog ('Cache des téléchargements : {0}' -f $_.Exception.Message) 'WARN' }
    }
    Remove-Item -LiteralPath (Join-Path $env:WINDIR 'WindowsUpdate.log') -Force -ErrorAction SilentlyContinue

    Set-CbcProgress 45 'Suppression des réglages qui bloquent les mises à jour…'
    $policy = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
    $blocking = @(
        @{ Path = ('{0}\AU' -f $policy); Names = @('NoAutoUpdate') },
        @{ Path = $policy; Names = @('DisableWindowsUpdateAccess') },
        @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config'; Names = @('DODownloadMode') },
        @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate'; Names = @('AccountDomainSid', 'PingID', 'SusClientId') }
    )
    foreach ($entry in $blocking) {
        foreach ($valueName in $entry.Names) {
            Remove-ItemProperty -Path $entry.Path -Name $valueName -ErrorAction SilentlyContinue
        }
    }
    $au = Get-ItemProperty -Path ('{0}\AU' -f $policy) -ErrorAction SilentlyContinue
    if ($au -and $au.PSObject.Properties['AUOptions'] -and [int]$au.AUOptions -eq 1) {
        Remove-ItemProperty -Path ('{0}\AU' -f $policy) -Name 'AUOptions' -ErrorAction SilentlyContinue
    }
    # Serveur WSUS factice (astuce de blocage) : supprimé ; un vrai serveur d'entreprise est conservé
    $wu = Get-ItemProperty -Path $policy -ErrorAction SilentlyContinue
    if ($wu -and $wu.PSObject.Properties['WUServer']) {
        if ([string]$wu.WUServer -match 'localhost|127\.0\.0\.1') {
            foreach ($valueName in @('WUServer', 'WUStatusServer')) { Remove-ItemProperty -Path $policy -Name $valueName -ErrorAction SilentlyContinue }
            Remove-ItemProperty -Path ('{0}\AU' -f $policy) -Name 'UseWUServer' -ErrorAction SilentlyContinue
            Write-CbcLog 'Serveur de mises à jour factice supprimé' 'OK'
        }
        else { Write-CbcLog ('Serveur WSUS d''entreprise conservé : {0}' -f $wu.WUServer) 'WARN' }
    }

    Set-CbcProgress 65 'Redémarrage des services…'
    $startup = @{ BITS = 'Manual'; wuauserv = 'Manual'; CryptSvc = 'Automatic'; UsoSvc = 'Automatic' }
    foreach ($svc in $startup.Keys) {
        try { Set-Service -Name $svc -StartupType $startup[$svc] -ErrorAction Stop } catch { Write-CbcLog ('Démarrage de {0} : {1}' -f $svc, $_.Exception.Message) 'WARN' }
    }
    foreach ($svc in $services) {
        try { Start-Service -Name $svc -ErrorAction Stop } catch { Write-CbcLog ('Service {0} : {1}' -f $svc, $_.Exception.Message) 'WARN' }
    }
    try { Get-BitsTransfer -AllUsers -ErrorAction Stop | Remove-BitsTransfer -ErrorAction SilentlyContinue } catch { }

    Set-CbcProgress 85 'Nouvelle recherche de mises à jour…'
    try { (New-Object -ComObject Microsoft.Update.AutoUpdate).DetectNow() } catch { }
    $uso = Get-CbcSystemTool 'UsoClient.exe'
    if (Test-Path -LiteralPath $uso) { [void](Invoke-CbcProcess -File $uso -Arguments 'StartScan') }
    Add-CbcResult $Name 'WARN' 'Windows Update réinitialisé : redémarrez puis relancez une recherche de mises à jour'
}

# ---------- WinGet ----------
function Repair-CbcWinget {
    param([string]$Name)
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    Set-CbcProgress 10 'Installation du fournisseur NuGet…'
    Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force -Scope AllUsers -ErrorAction Stop | Out-Null
    Set-CbcProgress 35 'Installation du module Microsoft.WinGet.Client…'
    Install-Module -Name Microsoft.WinGet.Client -Force -Scope AllUsers -AllowClobber -Repository PSGallery -ErrorAction Stop | Out-Null
    Import-Module Microsoft.WinGet.Client -Force -ErrorAction Stop
    Set-CbcProgress 60 'Réparation de WinGet…'
    Repair-WinGetPackageManager -AllUsers -ErrorAction Stop | Out-Null
    $version = Get-CbcWingetVersion
    if ($version) { Add-CbcResult $Name 'OK' ('WinGet fonctionne (version {0})' -f $version) }
    else { Add-CbcResult $Name 'WARN' "Réparation terminée : relancez l'outil si winget reste introuvable" }
}

# ---------- Heure ----------
function Sync-CbcTime {
    param([string]$Name)
    Start-Service -Name w32time -ErrorAction SilentlyContinue
    $w32tm = Get-CbcSystemTool 'w32tm.exe'
    [void](Invoke-CbcProcess -File $w32tm -Arguments '/config /manualpeerlist:"pool.ntp.org,0x8 time.windows.com,0x8" /syncfromflags:manual /update')
    Restart-Service -Name w32time -Force -ErrorAction SilentlyContinue
    $code = Invoke-CbcProcess -File $w32tm -Arguments '/resync /force'
    if ($code -eq 0) { Add-CbcResult $Name 'OK' 'Horloge synchronisée (pool.ntp.org)' }
    else { Add-CbcResult $Name 'WARN' ('Synchronisation demandée (code {0}) : vérifiez la connexion Internet' -f $code) }
}

# ---------- Fichiers temporaires ----------
function Clear-CbcTempFiles {
    param([string]$Name)
    $count = 0
    $freed = [double]0
    foreach ($dir in @($env:TEMP, (Join-Path $env:WINDIR 'Temp')) | Select-Object -Unique) {
        if (-not $dir -or -not (Test-Path -LiteralPath $dir)) { continue }
        Set-CbcProgress 30 ('Nettoyage de {0}' -f $dir)
        foreach ($item in @(Get-ChildItem -LiteralPath $dir -Force -ErrorAction SilentlyContinue)) {
            $size = [double]0
            try {
                if ($item.PSIsContainer) {
                    $sum = (Get-ChildItem -LiteralPath $item.FullName -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
                    if ($sum) { $size = [double]$sum }
                }
                else { $size = [double]$item.Length }
            }
            catch { }
            try {
                Remove-Item -LiteralPath $item.FullName -Recurse -Force -ErrorAction Stop
                $count++
                $freed += $size
            }
            catch { }
        }
    }
    Add-CbcResult $Name 'OK' ('{0} élément(s) supprimé(s), {1:N0} Mo libérés' -f $count, ($freed / 1MB))
}

# ---------- Explorateur ----------
# Windows relance lui-même l'Explorateur (avec les droits normaux) quand il est arrêté
function Restart-CbcExplorer {
    param([string]$Name)
    Get-Process -Name explorer -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 3
    if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) {
        Start-Process -FilePath (Join-Path $env:WINDIR 'explorer.exe')
    }
    Add-CbcResult $Name 'OK' 'Explorateur redémarré'
}

function Reset-CbcPrintSpooler {
    param([string]$Name)
    Stop-Service -Name Spooler -Force -ErrorAction Stop
    $queue = Get-CbcSystemTool 'spool\PRINTERS'
    $removed = 0
    foreach ($file in @(Get-ChildItem -LiteralPath $queue -Force -ErrorAction SilentlyContinue)) {
        try { Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop; $removed++ } catch { }
    }
    Start-Service -Name Spooler -ErrorAction Stop
    Add-CbcResult $Name 'OK' ("File d'impression vidée ({0} fichier(s) supprimé(s))" -f $removed)
}

function Reset-CbcStoreCache {
    param([string]$Name)
    $code = Invoke-CbcProcess -File (Get-CbcSystemTool 'WSReset.exe')
    if ($code -eq 0) { Add-CbcResult $Name 'OK' 'Cache du Store vidé : le Store va s''ouvrir' }
    else { Add-CbcResult $Name 'WARN' ('WSReset terminé avec le code {0}' -f $code) }
}

function Reset-CbcIconCache {
    param([string]$Name)
    $dir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Explorer'
    Get-Process -Name explorer -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 500
    $removed = 0
    $files = @(Get-ChildItem -LiteralPath $dir -Filter 'iconcache_*.db' -Force -ErrorAction SilentlyContinue)
    $legacy = Join-Path $env:LOCALAPPDATA 'IconCache.db'
    if (Test-Path -LiteralPath $legacy) { $files += Get-Item -LiteralPath $legacy -Force }
    foreach ($file in $files) {
        try { Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop; $removed++ } catch { }
    }
    Start-Sleep -Seconds 2
    if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) {
        Start-Process -FilePath (Join-Path $env:WINDIR 'explorer.exe')
    }
    $ie4 = Get-CbcSystemTool 'ie4uinit.exe'
    if (Test-Path -LiteralPath $ie4) { [void](Invoke-CbcProcess -File $ie4 -Arguments '-show') }
    Add-CbcResult $Name 'OK' ('Cache des icônes reconstruit ({0} fichier(s) supprimé(s))' -f $removed)
}

function New-CbcBatteryReport {
    param([string]$Name)
    $desktop = [Environment]::GetFolderPath('Desktop')
    $out = Join-Path $desktop ('Rapport_batterie_{0}.html' -f (Get-Date -Format 'yyyyMMdd_HHmm'))
    $code = Invoke-CbcProcess -File (Get-CbcSystemTool 'powercfg.exe') -Arguments ('/batteryreport /output "{0}"' -f $out)
    if ($code -eq 0 -and (Test-Path -LiteralPath $out)) {
        Start-CbcUserProcess $out
        Add-CbcResult $Name 'OK' ('Rapport enregistré sur le Bureau : {0}' -f (Split-Path -Leaf $out))
    }
    else { Add-CbcResult $Name 'WARN' 'Aucune batterie détectée ou rapport impossible' }
}

# Autologon (Sysinternals) : téléchargé depuis le site officiel, signature vérifiée
function Start-CbcAutologon {
    param([string]$Name)
    $dir = Join-Path $env:ProgramData 'ClickByChris\Outils'
    if (-not (Test-Path -LiteralPath $dir)) { [void](New-Item -ItemType Directory -Path $dir -Force) }
    $exe = Join-Path $dir 'Autologon.exe'
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    Set-CbcProgress 30 "Téléchargement d'Autologon…"
    Invoke-WebRequest -Uri 'https://live.sysinternals.com/Autologon.exe' -OutFile $exe -UseBasicParsing -ErrorAction Stop
    $sig = Get-AuthenticodeSignature -FilePath $exe
    if ($sig.Status -ne 'Valid' -or -not $sig.SignerCertificate -or $sig.SignerCertificate.Subject -notmatch 'Microsoft') {
        Remove-Item -LiteralPath $exe -Force -ErrorAction SilentlyContinue
        Add-CbcResult $Name 'ERROR' 'Signature numérique invalide : fichier supprimé par sécurité'
        return
    }
    Start-Process -FilePath $exe -ArgumentList '/accepteula'
    Add-CbcResult $Name 'OK' 'Autologon est ouvert : saisissez le mot de passe puis cliquez sur « Enable »'
}

# ---------- Fonctionnalités Windows ----------
function Enable-CbcFeatures {
    param([object[]]$Items)
    $list = @($Items | Where-Object { $_ })
    if ($list.Count -eq 0) {
        Add-CbcResult 'Fonctionnalités Windows' 'SKIP' 'Aucune fonctionnalité sélectionnée'
        return
    }
    $i = 0
    foreach ($item in $list) {
        $i++
        $name = [string]$item.name
        if (Test-CbcCancel) { Add-CbcResult $name 'SKIP' "Annulé par l'utilisateur"; continue }
        Set-CbcProgress ([int](($i - 1) * 100 / $list.Count)) ('{0} ({1}/{2})' -f $name, $i, $list.Count)
        if (Test-CbcDemo) {
            Write-CbcLog ('[Démo] Activation de « {0} »' -f $name)
            Invoke-CbcDemoDelay 500 1400
            Add-CbcResult $name 'OK' '[Démo] Activation simulée'
            continue
        }
        $reboot = $false
        $failure = ''
        foreach ($feature in @(Get-CbcProp $item 'features' @())) {
            try {
                Write-CbcLog ('Activation de la fonctionnalité {0}' -f $feature)
                $state = Enable-WindowsOptionalFeature -Online -FeatureName $feature -All -NoRestart -ErrorAction Stop -WarningAction SilentlyContinue
                if ($state -and $state.RestartNeeded) { $reboot = $true }
            }
            catch {
                $failure = $_.Exception.Message
                Write-CbcLog ('{0} : {1}' -f $feature, $failure) 'WARN'
            }
        }
        $script = [string](Get-CbcProp $item 'script' '')
        if (-not $failure -and $script) {
            try { Invoke-CbcFeatureScript -Id $script }
            catch { $failure = $_.Exception.Message }
        }
        if ($failure) { Add-CbcResult $name 'ERROR' ('Échec : {0}' -f $failure) }
        elseif ($reboot) { Add-CbcResult $name 'WARN' 'Activé : redémarrez le PC pour terminer' }
        else { Add-CbcResult $name 'OK' 'Activé' }
    }
    Set-CbcProgress 100 'Fonctionnalités traitées'
}

function Invoke-CbcFeatureScript {
    param([string]$Id)
    switch ($Id) {
        'nfs' {
            $nfsadmin = Get-CbcSystemTool 'nfsadmin.exe'
            [void](Invoke-CbcProcess -File $nfsadmin -Arguments 'client stop')
            $key = 'HKLM:\SOFTWARE\Microsoft\ClientForNFS\CurrentVersion\Default'
            if (-not (Test-Path -Path $key)) { [void](New-Item -Path $key -Force) }
            New-ItemProperty -Path $key -Name 'AnonymousUID' -PropertyType DWord -Value 0 -Force | Out-Null
            New-ItemProperty -Path $key -Name 'AnonymousGID' -PropertyType DWord -Value 0 -Force | Out-Null
            [void](Invoke-CbcProcess -File $nfsadmin -Arguments 'client start')
            [void](Invoke-CbcProcess -File $nfsadmin -Arguments 'client localhost config fileaccess=755 SecFlavors=+sys -krb5 -krb5i')
            Write-CbcLog 'Client NFS configuré' 'OK'
        }
        'ssh' { Enable-CbcSshServer }
        'regbackup' {
            $cm = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Configuration Manager'
            New-ItemProperty -Path $cm -Name 'EnablePeriodicBackup' -PropertyType DWord -Value 1 -Force | Out-Null
            New-ItemProperty -Path $cm -Name 'BackupCount' -PropertyType DWord -Value 2 -Force | Out-Null
            $action = New-ScheduledTaskAction -Execute 'schtasks.exe' -Argument '/run /i /tn "\Microsoft\Windows\Registry\RegIdleBackup"'
            $trigger = New-ScheduledTaskTrigger -Daily -At '00:30'
            Register-ScheduledTask -Action $action -Trigger $trigger -TaskName 'ClickByChris - Sauvegarde du registre' `
                -Description 'Copie quotidienne du registre (RegIdleBackup)' -User 'SYSTEM' -Force | Out-Null
            Write-CbcLog 'Sauvegarde du registre programmée chaque jour à 00:30' 'OK'
        }
        'f8on' {
            $code = Invoke-CbcProcess -File (Get-CbcSystemTool 'bcdedit.exe') -Arguments '/set {current} bootmenupolicy legacy'
            if ($code -ne 0) { throw ('bcdedit a échoué (code {0})' -f $code) }
        }
        'f8off' {
            $code = Invoke-CbcProcess -File (Get-CbcSystemTool 'bcdedit.exe') -Arguments '/set {current} bootmenupolicy standard'
            if ($code -ne 0) { throw ('bcdedit a échoué (code {0})' -f $code) }
        }
        default { throw ('Script inconnu : {0}' -f $Id) }
    }
}

function Enable-CbcSshServer {
    $cap = Get-WindowsCapability -Online -Name 'OpenSSH.Server*' -ErrorAction Stop | Select-Object -First 1
    if (-not $cap) { throw 'OpenSSH Server indisponible sur cette version de Windows' }
    if ($cap.State -ne 'Installed') {
        Write-CbcLog ('Installation de {0}…' -f $cap.Name)
        Add-WindowsCapability -Online -Name $cap.Name -ErrorAction Stop | Out-Null
    }
    Set-Service -Name sshd -StartupType Automatic -ErrorAction Stop
    Start-Service -Name sshd -ErrorAction Stop
    Set-Service -Name ssh-agent -StartupType Automatic -ErrorAction SilentlyContinue
    Start-Service -Name ssh-agent -ErrorAction SilentlyContinue
    if (Get-NetFirewallRule -Name 'sshd' -ErrorAction SilentlyContinue) {
        Set-NetFirewallRule -Name 'sshd' -Enabled True -ErrorAction SilentlyContinue
    }
    else {
        New-NetFirewallRule -Name 'sshd' -DisplayName 'OpenSSH Server (sshd)' -Enabled True -Direction Inbound -Protocol TCP -Action Allow -LocalPort 22 | Out-Null
    }
    Write-CbcLog 'Serveur OpenSSH actif sur le port 22' 'OK'
}
