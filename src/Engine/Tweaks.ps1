# =====================================================================
#  Click by Chris Tools - Optimisations avec annulation
#  Avant chaque modification, l'état d'origine est sauvegardé dans
#  %ProgramData%\ClickByChris\tweaks-backup.json : « Annuler » le remet.
# =====================================================================

function Get-CbcBackupPath {
    $dir = Join-Path $env:ProgramData 'ClickByChris'
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    return (Join-Path $dir 'tweaks-backup.json')
}

function Read-CbcTweakBackup {
    $result = @{}
    $path = Get-CbcBackupPath
    if (Test-Path -LiteralPath $path) {
        try {
            $data = Read-CbcJson $path
            foreach ($p in $data.PSObject.Properties) { $result[$p.Name] = $p.Value }
        }
        catch { Write-CbcLog ('Sauvegarde des réglages illisible : {0}' -f $_.Exception.Message) 'WARN' }
    }
    return $result
}

function Save-CbcTweakBackup {
    param([hashtable]$Backup)
    Save-CbcJson -Object $Backup -Path (Get-CbcBackupPath)
}

function Get-CbcAppliedTweakCount {
    return @((Read-CbcTweakBackup).Keys).Count
}

# ---------- Registre ----------
function Get-CbcRegistryState {
    param([string]$Path, [string]$Name)
    $state = @{ type = 'registry'; path = $Path; name = $Name; existed = $false; value = $null; kind = $null }
    try {
        if (Test-Path -LiteralPath $Path) {
            $key = Get-Item -LiteralPath $Path -ErrorAction Stop
            if ($key.GetValueNames() -contains $Name) {
                $state.existed = $true
                $state.kind = $key.GetValueKind($Name).ToString()
                $state.value = $key.GetValue($Name, $null, 'DoNotExpandEnvironmentNames')
            }
        }
    }
    catch { }
    return $state
}

function Set-CbcRegistryValue {
    param([string]$Path, [string]$Name, $Value, [string]$Kind = 'DWord')
    if (-not (Test-Path -LiteralPath $Path)) { New-Item -Path $Path -Force | Out-Null }
    $typed = $Value
    switch ($Kind) {
        'DWord'       { $typed = [int]$Value }
        'QWord'       { $typed = [long]$Value }
        'Binary'      { $typed = [byte[]]@($Value) }
        'MultiString' { $typed = [string[]]@($Value) }
        default       { $typed = [string]$Value }
    }
    New-ItemProperty -LiteralPath $Path -Name $Name -Value $typed -PropertyType $Kind -Force | Out-Null
}

# ---------- Services ----------
function Get-CbcServiceState {
    param([string]$Name)
    $svc = Get-CimInstance -ClassName Win32_Service -Filter ("Name='{0}'" -f $Name) -ErrorAction SilentlyContinue
    if (-not $svc) { return $null }
    $startup = 'Manual'
    switch ([string]$svc.StartMode) {
        'Auto'     { $startup = 'Automatic' }
        'Manual'   { $startup = 'Manual' }
        'Disabled' { $startup = 'Disabled' }
    }
    if ($startup -eq 'Automatic') {
        $delayed = Get-ItemProperty -Path ('HKLM:\SYSTEM\CurrentControlSet\Services\{0}' -f $Name) -Name 'DelayedAutostart' -ErrorAction SilentlyContinue
        if ($delayed -and $delayed.DelayedAutostart -eq 1) { $startup = 'AutomaticDelayed' }
    }
    return @{ type = 'service'; name = $Name; startup = $startup; wasRunning = ([string]$svc.State -eq 'Running') }
}

function Set-CbcServiceStartup {
    param([string]$Name, [string]$Startup)
    if ($Startup -eq 'AutomaticDelayed') {
        & sc.exe config $Name start= delayed-auto | Out-Null
    }
    else {
        Set-Service -Name $Name -StartupType $Startup -ErrorAction Stop
    }
}

# ---------- Alimentation ----------
function Get-CbcActivePowerScheme {
    $out = (& powercfg.exe /getactivescheme 2>$null | Out-String)
    if ($out -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})') { return $Matches[1] }
    return $null
}

# ---------- Application d'un réglage ----------
function Invoke-CbcTweakAction {
    param($Action, [System.Collections.ArrayList]$States)
    switch ([string]$Action.type) {
        'registry' {
            [void]$States.Add((Get-CbcRegistryState -Path $Action.path -Name $Action.name))
            Set-CbcRegistryValue -Path $Action.path -Name $Action.name -Value $Action.value -Kind ([string](Get-CbcProp $Action 'kind' 'DWord'))
        }
        'service' {
            $st = Get-CbcServiceState -Name $Action.name
            if ($null -eq $st) {
                Write-CbcLog ('Service {0} absent sur ce PC : ignoré' -f $Action.name)
            }
            else {
                [void]$States.Add($st)
                if ([bool](Get-CbcProp $Action 'stop' $false)) { Stop-Service -Name $Action.name -Force -ErrorAction SilentlyContinue }
                Set-CbcServiceStartup -Name $Action.name -Startup $Action.startup
            }
        }
        'powerplan' {
            [void]$States.Add(@{ type = 'powerplan'; guid = (Get-CbcActivePowerScheme) })
            & powercfg.exe /setactive $Action.scheme | Out-Null
            if ($LASTEXITCODE -ne 0) { throw ("Plan d'alimentation indisponible sur ce PC (code {0})" -f $LASTEXITCODE) }
        }
        'command' {
            [void]$States.Add(@{ type = 'command'; file = $Action.file; undo = @($Action.undo) })
            $cmdArgs = @($Action.apply)
            & $Action.file @cmdArgs | Out-Null
            if ($LASTEXITCODE -ne 0) { throw ('{0} a échoué (code {1})' -f $Action.file, $LASTEXITCODE) }
        }
        'process' {
            Stop-Process -Name $Action.name -Force -ErrorAction SilentlyContinue
        }
        'appx' {
            foreach ($pkg in @($Action.packages)) {
                $found = @(Get-AppxPackage -Name $pkg -ErrorAction SilentlyContinue)
                foreach ($f in $found) {
                    Remove-AppxPackage -Package $f.PackageFullName -ErrorAction Stop
                    Write-CbcLog ('   Application supprimée : {0}' -f $pkg)
                }
            }
        }
        default { throw ("Type d'action inconnu : {0}" -f $Action.type) }
    }
}

function Invoke-CbcTweaks {
    param([object[]]$Tweaks, [bool]$HasRestorePoint = $true)
    $list = @($Tweaks | Where-Object { $_ })
    if ($list.Count -eq 0) {
        Add-CbcResult 'Optimisations' 'SKIP' 'Aucune optimisation sélectionnée'
        return
    }
    $backup = @{}
    if (-not (Test-CbcDemo)) { $backup = Read-CbcTweakBackup }
    $total = $list.Count
    $i = 0
    foreach ($t in $list) {
        $i++
        Set-CbcProgress ([int](($i - 1) * 100 / $total)) ('Optimisation : {0}' -f $t.name)
        if (Test-CbcCancel) { Add-CbcResult $t.name 'SKIP' "Annulé par l'utilisateur"; continue }

        $reversible = [bool](Get-CbcProp $t 'reversible' $true)
        if (-not $reversible -and -not $HasRestorePoint) {
            Add-CbcResult $t.name 'SKIP' "Ignoré : ce réglage n'est pas annulable et aucun point de restauration n'a pu être créé"
            continue
        }
        $condition = [string](Get-CbcProp $t 'condition' '')
        if ($condition -eq 'systemDriveSsd') {
            $disk = Get-CbcSystemDiskType
            if (-not $disk.IsSsd) { Add-CbcResult $t.name 'SKIP' 'Windows est sur un disque dur : réglage inutile'; continue }
        }
        if (Test-CbcDemo) {
            Invoke-CbcDemoDelay 200 600
            Add-CbcResult $t.name 'OK' '[Démo] Réglage simulé'
            continue
        }

        $states = New-Object System.Collections.ArrayList
        $errors = @()
        foreach ($a in @($t.actions)) {
            try { Invoke-CbcTweakAction -Action $a -States $states }
            catch { $errors += $_.Exception.Message }
        }

        if ($reversible -and $states.Count -gt 0 -and -not $backup.ContainsKey($t.id)) {
            $backup[$t.id] = @{ name = $t.name; appliedAt = (Get-Date).ToString('s'); states = @($states) }
            try { Save-CbcTweakBackup -Backup $backup } catch { Write-CbcLog ('Sauvegarde impossible : {0}' -f $_.Exception.Message) 'WARN' }
        }

        $reboot = [bool](Get-CbcProp $t 'reboot' $false)
        if ($errors.Count -eq 0) {
            $detail = 'Appliqué'
            if ($reboot) { $detail = 'Appliqué (redémarrage nécessaire)' }
            if (-not $reversible) { $detail += ' - non annulable' }
            Add-CbcResult $t.name 'OK' $detail
        }
        elseif ($errors.Count -lt @($t.actions).Count) {
            Add-CbcResult $t.name 'WARN' ('Appliqué en partie : {0}' -f ($errors -join ' | '))
        }
        else {
            Add-CbcResult $t.name 'ERROR' ($errors -join ' | ')
        }
    }
    Set-CbcProgress 100 'Optimisations terminées'
}

# ---------- Annulation ----------
function Undo-CbcTweaks {
    param([string[]]$Ids = @())
    if (Test-CbcDemo) {
        Invoke-CbcDemoDelay 500 1000
        Add-CbcResult 'Annulation des optimisations' 'OK' '[Démo] Annulation simulée'
        return
    }
    $backup = Read-CbcTweakBackup
    $keys = @($backup.Keys)
    if ($Ids.Count -gt 0) { $keys = @($Ids | Where-Object { $backup.ContainsKey($_) }) }
    if ($keys.Count -eq 0) {
        Add-CbcResult 'Annulation des optimisations' 'SKIP' "Aucune modification enregistrée à annuler"
        return
    }
    $i = 0
    foreach ($id in $keys) {
        $i++
        $entry = $backup[$id]
        $label = [string](Get-CbcProp $entry 'name' $id)
        Set-CbcProgress ([int](($i - 1) * 100 / $keys.Count)) ('Annulation : {0}' -f $label)
        $states = @(Get-CbcProp $entry 'states' @())
        $errors = @()
        for ($k = $states.Count - 1; $k -ge 0; $k--) {
            $s = $states[$k]
            try {
                switch ([string]$s.type) {
                    'registry' {
                        if ([bool]$s.existed) {
                            Set-CbcRegistryValue -Path $s.path -Name $s.name -Value $s.value -Kind ([string]$s.kind)
                        }
                        else {
                            Remove-ItemProperty -LiteralPath $s.path -Name $s.name -ErrorAction SilentlyContinue
                        }
                    }
                    'service' {
                        Set-CbcServiceStartup -Name $s.name -Startup $s.startup
                        if ([bool]$s.wasRunning) { Start-Service -Name $s.name -ErrorAction SilentlyContinue }
                    }
                    'powerplan' {
                        if ($s.guid) { & powercfg.exe /setactive $s.guid | Out-Null }
                    }
                    'command' {
                        $undoArgs = @($s.undo)
                        if ($undoArgs.Count -gt 0) { & $s.file @undoArgs | Out-Null }
                    }
                }
            }
            catch { $errors += $_.Exception.Message }
        }
        $backup.Remove($id)
        if ($errors.Count -eq 0) { Add-CbcResult $label 'OK' "Réglage remis à son état d'origine" }
        else { Add-CbcResult $label 'WARN' ('Annulé en partie : {0}' -f ($errors -join ' | ')) }
    }
    Save-CbcTweakBackup -Backup $backup
    Set-CbcProgress 100 'Annulation terminée'
}
