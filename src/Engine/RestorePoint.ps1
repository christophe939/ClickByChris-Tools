# =====================================================================
#  Click by Chris Tools - Point de restauration
#  Passe par la classe CIM SystemRestore : fonctionne avec Windows
#  PowerShell 5.1 ET PowerShell 7 (Checkpoint-Computer n'existe pas en 7).
# =====================================================================

function New-CbcRestorePoint {
    param([string]$Description = 'Click by Chris Tools')
    $label = 'Point de restauration'
    if (Test-CbcDemo) {
        Write-CbcLog '[Démo] Création du point de restauration…'
        Invoke-CbcDemoDelay 900 1800
        Add-CbcResult $label 'OK' '[Démo] Point de restauration simulé'
        return $true
    }
    Write-CbcLog 'Création du point de restauration (cela peut prendre une minute)…'
    $key = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
    $previous = $null
    $hadValue = $false
    try {
        # 1. Activer la protection du système sur le disque Windows
        try {
            $null = Invoke-CimMethod -Namespace 'root/default' -ClassName 'SystemRestore' -MethodName 'Enable' `
                -Arguments @{ Drive = ('{0}\' -f $env:SystemDrive); WaitTillEnabled = $true } -ErrorAction Stop
        }
        catch { Write-CbcLog ('Activation de la protection système : {0}' -f $_.Exception.Message) 'WARN' }

        # 2. Windows n'autorise qu'un point toutes les 24 h : on lève la limite le temps de la création
        $current = Get-ItemProperty -Path $key -Name 'SystemRestorePointCreationFrequency' -ErrorAction SilentlyContinue
        if ($current) { $hadValue = $true; $previous = $current.SystemRestorePointCreationFrequency }
        if (-not (Test-Path -LiteralPath $key)) { New-Item -Path $key -Force | Out-Null }
        New-ItemProperty -LiteralPath $key -Name 'SystemRestorePointCreationFrequency' -Value 0 -PropertyType DWord -Force | Out-Null

        # 3. Création (type 12 = modification des paramètres, 100 = début de changement)
        $result = Invoke-CimMethod -Namespace 'root/default' -ClassName 'SystemRestore' -MethodName 'CreateRestorePoint' `
            -Arguments @{ Description = $Description; RestorePointType = [uint32]12; EventType = [uint32]100 } -ErrorAction Stop
        $code = [int]$result.ReturnValue
        if ($code -eq 0) {
            Add-CbcResult $label 'OK' ('Créé : « {0} »' -f $Description)
            return $true
        }
        Add-CbcResult $label 'ERROR' ('Windows a refusé la création (code {0}). La protection du système est peut-être désactivée par une stratégie.' -f $code)
        return $false
    }
    catch {
        Add-CbcResult $label 'ERROR' $_.Exception.Message
        return $false
    }
    finally {
        try {
            if ($hadValue) {
                New-ItemProperty -LiteralPath $key -Name 'SystemRestorePointCreationFrequency' -Value $previous -PropertyType DWord -Force | Out-Null
            }
            else {
                Remove-ItemProperty -LiteralPath $key -Name 'SystemRestorePointCreationFrequency' -ErrorAction SilentlyContinue
            }
        }
        catch { }
    }
}
