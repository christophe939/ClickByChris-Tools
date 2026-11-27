# =====================================================================
#  Click by Chris Tools - Installation des applications
# =====================================================================

function Install-CbcApps {
    param([object[]]$Apps)
    $list = @($Apps | Where-Object { $_ })
    if ($list.Count -eq 0) {
        Add-CbcResult 'Applications' 'SKIP' 'Aucune application sélectionnée'
        return
    }
    $total = $list.Count
    $i = 0
    foreach ($app in $list) {
        $i++
        if (Test-CbcCancel) {
            Add-CbcResult $app.name 'SKIP' "Annulé par l'utilisateur"
            continue
        }
        Set-CbcProgress ([int](($i - 1) * 100 / $total)) ('Installation de {0} ({1}/{2})' -f $app.name, $i, $total)
        $fallback = @(Get-CbcProp $app 'fallbackIds' @())
        $asUser = [bool](Get-CbcProp $app 'asUser' $false)
        $detect = [string](Get-CbcProp $app 'detect' '')
        [void](Install-CbcWingetPackage -Id $app.id -Name $app.name -FallbackIds $fallback -AsUser:$asUser -DetectPath $detect)
    }
    Set-CbcProgress 100 'Installation des applications terminée'
}

function Uninstall-CbcApps {
    param([object[]]$Apps)
    $list = @($Apps | Where-Object { $_ })
    if ($list.Count -eq 0) {
        Add-CbcResult 'Applications' 'SKIP' 'Aucune application sélectionnée'
        return
    }
    $total = $list.Count
    $i = 0
    foreach ($app in $list) {
        $i++
        if (Test-CbcCancel) {
            Add-CbcResult $app.name 'SKIP' "Annulé par l'utilisateur"
            continue
        }
        Set-CbcProgress ([int](($i - 1) * 100 / $total)) ('Désinstallation de {0} ({1}/{2})' -f $app.name, $i, $total)
        [void](Uninstall-CbcWingetPackage -Id $app.id -Name $app.name)
    }
    Set-CbcProgress 100 'Désinstallation terminée'
}

function Update-CbcAllApps {
    Set-CbcProgress 5 'Recherche et installation des mises à jour…'
    Update-CbcAllWingetPackages
    Set-CbcProgress 100 'Mises à jour des applications terminées'
}
