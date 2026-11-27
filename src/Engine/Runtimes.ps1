# =====================================================================
#  Click by Chris Tools - Composants de compatibilité
# =====================================================================

function Enable-CbcWindowsFeature {
    param([string]$Feature, [string]$Label)
    if (Test-CbcDemo) {
        Invoke-CbcDemoDelay 600 1400
        Add-CbcResult $Label 'OK' '[Démo] Activation simulée'
        return
    }
    try {
        $state = Get-WindowsOptionalFeature -Online -FeatureName $Feature -ErrorAction Stop
        if ([string]$state.State -eq 'Enabled') {
            Add-CbcResult $Label 'OK' 'Déjà activé'
            return
        }
    }
    catch { }
    Write-CbcLog ('Activation de la fonctionnalité Windows {0} (peut prendre plusieurs minutes)…' -f $Feature)
    $dism = Join-Path $env:WINDIR 'System32\dism.exe'
    $dismArgs = @('/Online', '/Enable-Feature', ('/FeatureName:{0}' -f $Feature), '/All', '/NoRestart', '/Quiet')
    $p = Start-Process -FilePath $dism -ArgumentList $dismArgs -Wait -PassThru -WindowStyle Hidden
    if ($p.ExitCode -eq 0) { Add-CbcResult $Label 'OK' 'Activé' }
    elseif ($p.ExitCode -eq 3010) { Add-CbcResult $Label 'WARN' 'Activé : redémarrage nécessaire' }
    else { Add-CbcResult $Label 'ERROR' ('DISM a échoué (code {0}). Vérifiez la connexion à Windows Update.' -f $p.ExitCode) }
}

function Install-CbcRuntimes {
    param([object[]]$Items)
    $list = @($Items | Where-Object { $_ })
    if ($list.Count -eq 0) {
        Add-CbcResult 'Compatibilité' 'SKIP' 'Aucun composant sélectionné'
        return
    }
    # On aplatit : un élément « x86 & x64 » = deux paquets
    $steps = New-Object System.Collections.ArrayList
    foreach ($item in $list) {
        $feature = [string](Get-CbcProp $item 'feature' '')
        if ($feature) {
            [void]$steps.Add(@{ Kind = 'feature'; Feature = $feature; Label = $item.name })
            continue
        }
        $ids = @(Get-CbcProp $item 'ids' @())
        foreach ($id in $ids) {
            $label = $item.name
            if ($ids.Count -gt 1) {
                $suffix = ($id -split '\.')[-1]
                $label = '{0} [{1}]' -f ($item.name -replace '\s*\(.*\)\s*$', ''), $suffix
            }
            [void]$steps.Add(@{ Kind = 'winget'; Id = $id; Label = $label })
        }
    }
    $total = $steps.Count
    $i = 0
    foreach ($s in $steps) {
        $i++
        if (Test-CbcCancel) {
            Add-CbcResult $s.Label 'SKIP' "Annulé par l'utilisateur"
            continue
        }
        Set-CbcProgress ([int](($i - 1) * 100 / $total)) ('Compatibilité : {0} ({1}/{2})' -f $s.Label, $i, $total)
        if ($s.Kind -eq 'feature') { Enable-CbcWindowsFeature -Feature $s.Feature -Label $s.Label }
        else { [void](Install-CbcWingetPackage -Id $s.Id -Name $s.Label) }
    }
    Set-CbcProgress 100 'Composants de compatibilité terminés'
}
