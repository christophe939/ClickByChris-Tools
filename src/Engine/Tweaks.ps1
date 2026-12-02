# =====================================================================
#  Click by Chris Tools - Optimisations avec annulation
#  Avant chaque modification, l'état d'origine est sauvegardé dans
#  %ProgramData%\ClickByChris\tweaks-backup.json : « Annuler » le remet.
#  L'état actuel de chaque réglage est lu (« Déjà activé ») : un réglage
#  déjà en place n'est pas réappliqué. Les configs conseillées PC fixe /
#  PC portable sont décrites dans config\tweaks.json (« pcConfigs »).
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

# GUID d'un plan (alias de powercfg comme SCHEME_MIN, ou GUID direct), en minuscules
function Get-CbcPowerSchemeGuid {
    param([string]$Scheme)
    $key = ([string]$Scheme).Trim().ToUpperInvariant()
    if ($key -eq 'SCHEME_MIN') { return '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c' }
    if ($key -eq 'SCHEME_MAX') { return 'a1841308-3541-4fab-bc81-f71556f20b4a' }
    if ($key -eq 'SCHEME_BALANCED') { return '381b4222-f694-41f0-9685-ff5bb260df2e' }
    if ($key -match '^[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}$') { return $key.ToLowerInvariant() }
    return ''
}

# Plans d'alimentation présents sur ce PC (certains PC récents n'ont que « Utilisation normale »)
function Get-CbcPowerSchemeList {
    $out = (& powercfg.exe /list 2>$null | Out-String)
    $found = New-Object System.Collections.Generic.List[string]
    foreach ($m in [regex]::Matches($out, '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}')) {
        [void]$found.Add($m.Value.ToLowerInvariant())
    }
    return $found.ToArray()
}

# Plan actif : GUID et nom (les plans de Windows sont nommés ici, sans dépendre de la langue)
function Get-CbcPowerSchemeInfo {
    $out = (& powercfg.exe /getactivescheme 2>$null | Out-String)
    $m = [regex]::Match($out, '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})(\s*\(([^)]*)\))?')
    if (-not $m.Success) { return $null }
    $guid = $m.Groups[1].Value.ToLowerInvariant()
    $known = @{
        '381b4222-f694-41f0-9685-ff5bb260df2e' = 'Utilisation normale'
        '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c' = 'Performances élevées'
        'a1841308-3541-4fab-bc81-f71556f20b4a' = "Économies d'énergie"
        'e9a42b02-d5df-448d-aa00-03f14749eb61' = 'Performances optimales'
    }
    $name = $m.Groups[3].Value.Trim()
    if ($known.ContainsKey($guid)) { $name = $known[$guid] }
    if (-not $name) { $name = 'Plan personnalisé' }
    return [pscustomobject]@{ Guid = $guid; Name = $name }
}

# ---------- État actuel : réglage déjà en place ? ----------
# Chaque action répond 'yes' (déjà comme voulu), 'no', 'skip' (rien à vérifier)
# ou 'na' (impossible sur ce PC, ex. plan d'alimentation absent).
# Une action peut porter un « check » : ce qui est lu à la place de l'action
# (ex. powercfg /hibernate off se vérifie dans le registre).
function Test-CbcTweakAction {
    param($Action, [hashtable]$Context)
    $check = Get-CbcProp $Action 'check' $null
    if ($check) { $Action = $check }
    switch ([string]$Action.type) {
        'registry' {
            $st = Get-CbcRegistryState -Path $Action.path -Name $Action.name
            $current = $st.value
            if (-not $st.existed) {
                # Valeur absente : Windows applique sa valeur par défaut (si on la connaît)
                $current = Get-CbcProp $Action 'ifMissing' $null
                if ($null -eq $current) { return 'no' }
            }
            $kind = [string](Get-CbcProp $Action 'kind' 'DWord')
            if ($kind -eq 'DWord' -or $kind -eq 'QWord') {
                try { if ([long]$current -eq [long]$Action.value) { return 'yes' } } catch { }
                return 'no'
            }
            if ([string]$current -eq [string]$Action.value) { return 'yes' }
            return 'no'
        }
        'service' {
            $st = Get-CbcServiceState -Name $Action.name
            if ($null -eq $st) { return 'skip' }
            if ([string]$st.startup -eq [string]$Action.startup) { return 'yes' }
            return 'no'
        }
        'powerplan' {
            $target = Get-CbcPowerSchemeGuid ([string]$Action.scheme)
            if (-not $target) { return 'skip' }
            $schemes = $null
            if ($Context) { $schemes = $Context.Schemes }
            if ($null -eq $schemes) { $schemes = @(Get-CbcPowerSchemeList) }
            if (@($schemes).Count -gt 0 -and @($schemes) -notcontains $target) { return 'na' }
            $active = $null
            if ($Context) { $active = $Context.Power }
            if (-not $active) { $active = Get-CbcActivePowerScheme }
            if ($active -and ([string]$active).ToLowerInvariant() -eq $target) { return 'yes' }
            return 'no'
        }
        'appx' {
            $installed = $null
            if ($Context) { $installed = $Context.Appx }
            if ($null -eq $installed) { return 'skip' }
            foreach ($pkg in @($Action.packages)) { if (@($installed) -contains [string]$pkg) { return 'no' } }
            return 'yes'
        }
    }
    return 'skip'
}

# État d'un réglage : 'on' (déjà en place), 'partial', 'off', 'na' (indisponible) ou 'unknown'
function Get-CbcTweakState {
    param($Tweak, [hashtable]$Context = @{})
    $yes = 0
    $no = 0
    foreach ($a in @($Tweak.actions)) {
        $r = 'skip'
        try { $r = [string](Test-CbcTweakAction -Action $a -Context $Context) } catch { $r = 'skip' }
        if ($r -eq 'na') { return 'na' }
        if ($r -eq 'yes') { $yes++ }
        elseif ($r -eq 'no') { $no++ }
    }
    if (($yes + $no) -eq 0) { return 'unknown' }
    if ($no -eq 0) { return 'on' }
    if ($yes -gt 0) { return 'partial' }
    return 'off'
}

# Lectures communes à tous les réglages (powercfg et applis installées : une seule fois).
# -Live : le plan actif est relu à chaque fois (il change pendant les optimisations).
function New-CbcTweakContext {
    param([object[]]$Tweaks, [switch]$Live)
    $ctx = @{ Appx = $null; Schemes = $null; Power = $null }
    $needAppx = $false
    foreach ($t in @($Tweaks)) {
        foreach ($a in @($t.actions)) { if ([string]$a.type -eq 'appx') { $needAppx = $true } }
    }
    if ($needAppx) {
        try {
            $names = New-Object System.Collections.Generic.List[string]
            foreach ($pkg in @(Get-AppxPackage -ErrorAction Stop)) { [void]$names.Add([string]$pkg.Name) }
            $ctx.Appx = $names.ToArray()
        }
        catch { $ctx.Appx = $null }
    }
    try { $ctx.Schemes = @(Get-CbcPowerSchemeList) } catch { $ctx.Schemes = $null }
    if (-not $Live) {
        try { $ctx.Power = Get-CbcActivePowerScheme } catch { $ctx.Power = $null }
    }
    return $ctx
}

# État de tous les réglages du catalogue : id -> 'on' | 'partial' | 'off' | 'na' | 'unknown'
function Get-CbcTweakStates {
    param([object[]]$Tweaks)
    $states = @{}
    $list = @($Tweaks | Where-Object { $_ -and $_.id })
    if ($list.Count -eq 0) { return $states }
    $ctx = New-CbcTweakContext -Tweaks $list
    foreach ($t in $list) { $states[[string]$t.id] = Get-CbcTweakState -Tweak $t -Context $ctx }
    return $states
}

# Fin de tâche de fond : état des réglages et plan d'alimentation, repris par l'interface
function Save-CbcTweakStatesForUi {
    param([object[]]$Tweaks)
    try {
        $CbcSync.Data.TweakStates = Get-CbcTweakStates -Tweaks $Tweaks
        $CbcSync.Data.PowerScheme = Get-CbcPowerSchemeInfo
    }
    catch { Write-CbcLog ('Lecture des réglages déjà en place : {0}' -f $_.Exception.Message) 'WARN' }
}

# ---------- Config conseillée selon le type de PC (fixe ou portable) ----------
# Les configs sont dans tweaks.json (« pcConfigs ») ; « extras » ajoute des réglages
# selon le PC (ex. moins de 8 Go de mémoire).
function Get-CbcPcConfig {
    param($Catalog, $Info, [string]$Key = '')
    $detected = 'desktop'
    if ([bool](Get-CbcProp $Info 'IsLaptop' $false)) { $detected = 'laptop' }
    $wanted = $Key
    if (-not $wanted) { $wanted = $detected }
    $config = $null
    foreach ($c in @(Get-CbcProp $Catalog 'pcConfigs' @())) { if ([string]$c.key -eq $wanted) { $config = $c } }
    if (-not $config) { return $null }
    $ramGb = 0
    $m = [regex]::Match([string](Get-CbcProp $Info 'Ram' ''), '^\d+')
    if ($m.Success) { $ramGb = [int]$m.Value }
    $ids = New-Object System.Collections.Generic.List[string]
    $extraIds = New-Object System.Collections.Generic.List[string]
    $reasons = New-Object System.Collections.Generic.List[string]
    foreach ($id in @($config.tweaks)) { if (-not $ids.Contains([string]$id)) { [void]$ids.Add([string]$id) } }
    foreach ($extra in @(Get-CbcProp $config 'extras' @())) {
        $below = [double](Get-CbcProp $extra 'ramBelowGb' 0)
        if ($below -le 0 -or $ramGb -le 0 -or $ramGb -ge $below) { continue }
        $extraId = [string]$extra.id
        if (-not $ids.Contains($extraId)) {
            [void]$ids.Add($extraId)
            [void]$extraIds.Add($extraId)
        }
        $reason = [string](Get-CbcProp $extra 'reason' '')
        if ($reason -and -not $reasons.Contains($reason)) { [void]$reasons.Add($reason) }
    }
    return [pscustomobject]@{
        Key         = $wanted
        Name        = [string]$config.name
        Icon        = [string](Get-CbcProp $config 'icon' 'IcoMonitor')
        Gradient    = [string](Get-CbcProp $config 'gradient' 'GradBlue')
        Description = [string](Get-CbcProp $config 'description' '')
        Why         = [string](Get-CbcProp $config 'why' '')
        Ids         = $ids.ToArray()
        ExtraIds    = $extraIds.ToArray()
        Reasons     = $reasons.ToArray()
        IsDetected  = ($wanted -eq $detected)
    }
}

# Bilan de la config conseillée : réglages déjà en place et restants
function Get-CbcOptimSummary {
    param($Config, [hashtable]$States, [object[]]$Tweaks)
    if (-not $Config -or -not $States -or $States.Count -eq 0) { return $null }
    $names = @{}
    foreach ($t in @($Tweaks)) { if ($t -and $t.id) { $names[[string]$t.id] = [string]$t.name } }
    $total = 0
    $done = 0
    $missing = New-Object System.Collections.Generic.List[string]
    foreach ($id in @($Config.Ids)) {
        if (-not $names.ContainsKey($id)) { continue }
        $state = [string]$States[$id]
        if ($state -eq 'na') { continue }
        $total++
        if ($state -eq 'on') { $done++ }
        else { [void]$missing.Add($names[$id]) }
    }
    return [pscustomobject]@{ Key = $Config.Key; Name = $Config.Name; Total = $total; Done = $done; Missing = $missing.ToArray() }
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
    $ctx = New-CbcTweakContext -Tweaks $list -Live
    $total = $list.Count
    $i = 0
    foreach ($t in $list) {
        $i++
        Set-CbcProgress ([int](($i - 1) * 100 / $total)) ('Optimisation : {0}' -f $t.name)
        if (Test-CbcCancel) { Add-CbcResult $t.name 'SKIP' "Annulé par l'utilisateur"; continue }

        # Déjà en place (par Windows, une autre personne ou un passage précédent) : rien à faire
        $state = 'unknown'
        try { $state = Get-CbcTweakState -Tweak $t -Context $ctx } catch { $state = 'unknown' }
        if ($state -eq 'on') { Add-CbcResult $t.name 'SKIP' 'Déjà activé sur ce PC : rien à changer'; continue }
        if ($state -eq 'na') { Add-CbcResult $t.name 'SKIP' "Ce plan d'alimentation n'existe pas sur ce PC (fréquent sur les PC récents en veille moderne)"; continue }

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
