# =====================================================================
#  Click by Chris Tools - Mises à jour de Windows (après une panne)
#  - historique des mises à jour, avec les dates et les échecs ;
#  - pause d'une semaine (comme Paramètres > Windows Update), et reprise ;
#  - désinstallation de la dernière mise à jour cumulative (DISM), quand
#    les problèmes ont commencé juste après elle.
# =====================================================================

function Get-CbcUpdatesKey {
    return 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'
}

# Historique de Windows Update, du plus récent au plus ancien
function Get-CbcUpdateHistory {
    param([int]$Max = 200)
    $list = New-Object System.Collections.ArrayList
    try {
        $session = New-Object -ComObject 'Microsoft.Update.Session'
        $searcher = $session.CreateUpdateSearcher()
        $total = [int]$searcher.GetTotalHistoryCount()
        if ($total -le 0) { return $list.ToArray() }
        $entries = $searcher.QueryHistory(0, [Math]::Min($total, $Max))
        foreach ($e in $entries) {
            $title = [string]$e.Title
            if (-not $title) { continue }
            $date = $null
            try { $date = ([datetime]::SpecifyKind([datetime]$e.Date, [System.DateTimeKind]::Utc)).ToLocalTime() } catch { continue }
            if ($date.Year -le 2000) { continue }
            # Définitions de Microsoft Defender : plusieurs par jour, rangées à part
            $definition = ($title -match 'KB2267602|KB2461484|KB915597|Security Intelligence|Intelligence de sécurité|veille de sécurité')
            [void]$list.Add([pscustomobject]@{
                    Date       = $date
                    Title      = $title
                    Kb         = [regex]::Match($title, 'KB\d{6,8}').Value
                    Result     = [int]$e.ResultCode
                    Operation  = [int]$e.Operation
                    HResult    = ('0x{0:X8}' -f [int]$e.HResult)
                    Definition = $definition
                })
        }
    }
    catch { Write-CbcLog ('Historique des mises à jour : {0}' -f $_.Exception.Message) 'WARN' }
    return @($list | Sort-Object Date -Descending)
}

# « Installée », « Échec »… (ResultCode de Windows Update)
function Get-CbcUpdateResultText {
    param([int]$Result, [int]$Operation = 1)
    if ($Operation -eq 2) {
        if (@(2, 3) -contains $Result) { return 'Désinstallée' }
        return 'Désinstallation ratée'
    }
    switch ($Result) {
        1 { return 'En cours' }
        2 { return 'Installée' }
        3 { return 'Installée (avec erreurs)' }
        4 { return 'Échec' }
        5 { return 'Annulée' }
    }
    return 'Inconnu'
}

# Date de fin de la pause des mises à jour, ou $null si elles ne sont pas en pause
function Get-CbcUpdatesPause {
    $props = Get-ItemProperty -LiteralPath (Get-CbcUpdatesKey) -ErrorAction SilentlyContinue
    $text = [string](Get-CbcProp $props 'PauseUpdatesExpiryTime' '')
    if (-not $text) { return $null }
    $parsed = [datetime]::MinValue
    $styles = [System.Globalization.DateTimeStyles]::AssumeUniversal -bor [System.Globalization.DateTimeStyles]::AdjustToUniversal
    if (-not [datetime]::TryParse($text, [System.Globalization.CultureInfo]::InvariantCulture, $styles, [ref]$parsed)) { return $null }
    $local = ([datetime]::SpecifyKind($parsed, [System.DateTimeKind]::Utc)).ToLocalTime()
    if ($local -le (Get-Date)) { return $null }
    return $local
}

# Pause de quelques jours, comme « Suspendre pendant 1 semaine » dans Windows Update
function Set-CbcUpdatesPause {
    param([int]$Days = 7, [string]$Name = 'Pause des mises à jour')
    if (Test-CbcDemo) {
        Write-CbcLog ('[Démo] Mises à jour en pause {0} jours' -f $Days)
        Invoke-CbcDemoDelay 400 900
        Add-CbcResult $Name 'OK' ('[Démo] Pause simulée jusqu''au {0}' -f (Get-Date).AddDays($Days).ToString('dd/MM/yyyy'))
        return
    }
    $key = Get-CbcUpdatesKey
    if (-not (Test-Path -LiteralPath $key)) { [void](New-Item -Path $key -Force) }
    $now = (Get-Date).ToUniversalTime()
    $format = 'yyyy-MM-ddTHH:mm:ssZ'
    $culture = [System.Globalization.CultureInfo]::InvariantCulture
    $start = $now.ToString($format, $culture)
    $end = $now.AddDays($Days).ToString($format, $culture)
    $values = @(
        @('PauseUpdatesStartTime', $start), @('PauseUpdatesExpiryTime', $end),
        @('PauseFeatureUpdatesStartTime', $start), @('PauseFeatureUpdatesEndTime', $end),
        @('PauseQualityUpdatesStartTime', $start), @('PauseQualityUpdatesEndTime', $end)
    )
    foreach ($v in $values) {
        New-ItemProperty -LiteralPath $key -Name $v[0] -Value $v[1] -PropertyType String -Force | Out-Null
    }
    $until = Get-CbcUpdatesPause
    if ($until) { Add-CbcResult $Name 'OK' ('Mises à jour en pause jusqu''au {0}' -f $until.ToString('dd/MM/yyyy')) }
    else { Add-CbcResult $Name 'WARN' 'Pause demandée, mais Windows ne la confirme pas : vérifiez dans Paramètres > Windows Update' }
}

function Clear-CbcUpdatesPause {
    param([string]$Name = 'Reprise des mises à jour')
    if (Test-CbcDemo) {
        Write-CbcLog '[Démo] Reprise des mises à jour'
        Add-CbcResult $Name 'OK' '[Démo] Reprise simulée'
        return
    }
    $key = Get-CbcUpdatesKey
    foreach ($n in @('PauseUpdatesStartTime', 'PauseUpdatesExpiryTime', 'PauseFeatureUpdatesStartTime', 'PauseFeatureUpdatesEndTime',
            'PauseQualityUpdatesStartTime', 'PauseQualityUpdatesEndTime')) {
        Remove-ItemProperty -LiteralPath $key -Name $n -ErrorAction SilentlyContinue
    }
    # Nouvelle recherche de mises à jour
    $uso = Get-CbcSystemTool 'UsoClient.exe'
    if (Test-Path -LiteralPath $uso) { [void](Invoke-CbcProcess -File $uso -Arguments 'StartScan') }
    Add-CbcResult $Name 'OK' 'Les mises à jour reprennent : Windows va en chercher de nouvelles'
}

# Dernière mise à jour cumulative installée (paquet RollupFix, désinstallable avec DISM)
function Get-CbcLastCumulativeUpdate {
    param([object[]]$History = @())
    if (Test-CbcDemo) {
        return [pscustomobject]@{ PackageName = 'Package_for_RollupFix~31bf3856ad364e35~amd64~~26100.9999.1.1'; Version = '26100.9999'
            InstallTime = (Get-Date).AddDays(-2); Title = '[Démo] Mise à jour cumulative pour Windows 11'; Kb = 'KB0000000'
        }
    }
    $all = @(Get-WindowsPackage -Online -ErrorAction Stop)
    $packages = @($all | Where-Object { [string]$_.PackageName -like 'Package_for_RollupFix*' -and [string]$_.PackageState -eq 'Installed' })
    if ($packages.Count -eq 0) { return $null }
    $last = $packages | Sort-Object { [string]$_.PackageName } | Select-Object -Last 1
    $withTime = @($packages | Where-Object { $_.InstallTime -is [datetime] })
    if ($withTime.Count -gt 0) { $last = $withTime | Sort-Object InstallTime | Select-Object -Last 1 }
    $version = [regex]::Match([string]$last.PackageName, '~~(\d+\.\d+)').Groups[1].Value
    # Titre et numéro KB d'après l'historique de Windows Update (même numéro de version)
    $title = ''
    $kb = ''
    if ($version) {
        $match = @($History | Where-Object { $_ -and [string]$_.Title -like ('*{0}*' -f $version) }) | Select-Object -First 1
        if ($match) { $title = [string]$match.Title; $kb = [string]$match.Kb }
    }
    $time = $null
    if ($last.InstallTime -is [datetime]) { $time = $last.InstallTime }
    return [pscustomobject]@{ PackageName = [string]$last.PackageName; Version = $version; InstallTime = $time; Title = $title; Kb = $kb }
}

# Désinstalle la dernière mise à jour cumulative (puis pause d'une semaine si demandé)
function Remove-CbcLastUpdate {
    param([string]$PackageName, [string]$Label = '', [bool]$Pause = $true)
    $name = 'Désinstallation de la mise à jour'
    if ($PackageName -notlike 'Package_for_RollupFix*') {
        Add-CbcResult $name 'ERROR' ('Paquet refusé : {0}' -f $PackageName)
        return
    }
    if (Test-CbcDemo) {
        Write-CbcLog ('[Démo] Désinstallation de {0}' -f $PackageName)
        Invoke-CbcDemoDelay 1500 3000
        Add-CbcResult $name 'OK' '[Démo] Désinstallation simulée'
        if ($Pause) { Set-CbcUpdatesPause -Days 7 }
        return
    }
    Set-CbcProgress 10 'Désinstallation de la mise à jour (10 à 30 minutes, ne pas éteindre le PC)…'
    Write-CbcLog ('Remove-WindowsPackage {0}' -f $PackageName)
    try {
        $result = Remove-WindowsPackage -Online -PackageName $PackageName -NoRestart -ErrorAction Stop -WarningAction SilentlyContinue
        $detail = 'Mise à jour désinstallée'
        if ($Label) { $detail = '{0} : {1}' -f $detail, $Label }
        if ($result -and $result.RestartNeeded) { Add-CbcResult $name 'WARN' ('{0}. Redémarrez le PC pour terminer.' -f $detail) }
        else { Add-CbcResult $name 'OK' $detail }
    }
    catch {
        Add-CbcResult $name 'ERROR' ("Windows a refusé : {0}. Autre solution : Paramètres > Windows Update > Historique > Désinstaller des mises à jour, ou le menu de récupération (Désinstaller des mises à jour)." -f $_.Exception.Message)
        return
    }
    Set-CbcProgress 90 'Pause des mises à jour…'
    if ($Pause) { Set-CbcUpdatesPause -Days 7 }
    Set-CbcProgress 100 'Terminé'
}
