# =====================================================================
#  Click by Chris Tools - Journal, résultats et progression
#  Les messages passent par une file partagée ($CbcSync.LogQueue) :
#  le fil de travail écrit, l'interface lit et affiche (sans blocage).
# =====================================================================

function Write-CbcLog {
    param(
        [Parameter(Position = 0)][string]$Message,
        [Parameter(Position = 1)][ValidateSet('INFO', 'OK', 'WARN', 'ERROR')][string]$Level = 'INFO'
    )
    if ([string]::IsNullOrWhiteSpace($Message)) { return }
    $entry = [pscustomobject]@{
        Time    = (Get-Date).ToString('HH:mm:ss')
        Level   = $Level
        Message = $Message.Trim()
    }
    $CbcSync.LogQueue.Enqueue($entry)
}

# Enregistre le résultat d'une action (affiché dans le résumé de fin)
function Add-CbcResult {
    param(
        [Parameter(Position = 0)][string]$Name,
        [Parameter(Position = 1)][ValidateSet('OK', 'WARN', 'ERROR', 'SKIP')][string]$Status,
        [Parameter(Position = 2)][string]$Detail = ''
    )
    [void]$CbcSync.Results.Add([pscustomobject]@{
        Time   = (Get-Date).ToString('HH:mm:ss')
        Status = $Status
        Name   = $Name
        Detail = $Detail
    })
    $level = 'INFO'
    if ($Status -eq 'OK') { $level = 'OK' }
    elseif ($Status -eq 'WARN') { $level = 'WARN' }
    elseif ($Status -eq 'ERROR') { $level = 'ERROR' }
    if ($Detail) { Write-CbcLog ('{0} : {1}' -f $Name, $Detail) $level }
    else { Write-CbcLog $Name $level }
}

# Progression : une étape de TOUT FAIRE occupe une « tranche » de la barre
function Set-CbcProgress {
    param([int]$Percent, [string]$Text = '')
    $base = [int]$CbcSync.ProgressBase
    $span = [int]$CbcSync.ProgressSpan
    if ($span -le 0) { $span = 100 }
    $clamped = [Math]::Max(0, [Math]::Min(100, $Percent))
    $value = $base + [int]($clamped * $span / 100)
    $CbcSync.Progress = [Math]::Min(100, $value)
    if ($Text) { $CbcSync.ProgressText = $Text }
}

function Test-CbcCancel {
    return [bool]$CbcSync.Cancel
}
