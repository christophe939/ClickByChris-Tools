# =====================================================================
#  Click by Chris Tools - Raccourcis vers les applications
# =====================================================================

# Renvoie @{ Kind = 'exe'|'lnk'; Path } ou $null si l'appli n'est pas trouvée
function Find-CbcShortcutTarget {
    param($App)
    foreach ($c in @(Get-CbcProp $App 'targets' @())) {
        $p = Resolve-CbcPath ([string]$c)
        if ($p -and (Test-Path -LiteralPath $p)) { return @{ Kind = 'exe'; Path = $p } }
    }
    foreach ($c in @(Get-CbcProp $App 'links' @())) {
        $p = Resolve-CbcPath ([string]$c)
        if ($p -and (Test-Path -LiteralPath $p)) { return @{ Kind = 'lnk'; Path = $p } }
    }
    return $null
}

function New-CbcShortcutFile {
    param([string]$Target, [string]$ShortcutPath, [string]$Arguments = '')
    $shell = New-Object -ComObject WScript.Shell
    $sc = $shell.CreateShortcut($ShortcutPath)
    $sc.TargetPath = $Target
    if ($Arguments) { $sc.Arguments = $Arguments }
    if (Test-Path -LiteralPath $Target -PathType Leaf) {
        $sc.WorkingDirectory = Split-Path -Parent $Target
        $sc.IconLocation = ('{0},0' -f $Target)
    }
    $sc.Save()
    [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($shell)
}

function New-CbcAppShortcuts {
    param([object[]]$Apps, [string]$Destination)
    $list = @($Apps | Where-Object { $_ })
    if ($list.Count -eq 0) {
        Add-CbcResult 'Raccourcis' 'SKIP' 'Aucun raccourci sélectionné'
        return
    }
    if (-not (Test-CbcDemo) -and -not (Test-Path -LiteralPath $Destination)) {
        New-Item -ItemType Directory -Path $Destination -Force | Out-Null
    }
    Write-CbcLog ('Destination des raccourcis : {0}' -f $Destination)
    $i = 0
    foreach ($app in $list) {
        $i++
        Set-CbcProgress ([int](($i - 1) * 100 / $list.Count)) ('Raccourci : {0}' -f $app.name)
        if (Test-CbcCancel) { Add-CbcResult $app.name 'SKIP' "Annulé par l'utilisateur"; continue }
        $target = Find-CbcShortcutTarget $app
        if (-not $target) { Add-CbcResult $app.name 'SKIP' 'Application non installée'; continue }
        $safeName = ([string]$app.name) -replace '[\\/:*?"<>|]', '-'
        $lnk = Join-Path $Destination ('{0}.lnk' -f $safeName)
        if (Test-CbcDemo) {
            Invoke-CbcDemoDelay 80 250
            Add-CbcResult $app.name 'OK' ('[Démo] Raccourci simulé vers {0}' -f $target.Path)
            continue
        }
        try {
            if ($target.Kind -eq 'lnk') { Copy-Item -LiteralPath $target.Path -Destination $lnk -Force -ErrorAction Stop }
            else { New-CbcShortcutFile -Target $target.Path -ShortcutPath $lnk }
            Add-CbcResult $app.name 'OK' 'Raccourci créé'
        }
        catch { Add-CbcResult $app.name 'ERROR' $_.Exception.Message }
    }
    Set-CbcProgress 100 'Raccourcis terminés'
}
