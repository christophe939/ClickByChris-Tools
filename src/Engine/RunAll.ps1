# =====================================================================
#  Click by Chris Tools - Assistant TOUT FAIRE
#  Plan    : @{ RestorePoint; Structure; Apps; Runtimes; Tweaks; Shortcuts } (booléens)
#  Payload : @{ Roots; Links; Apps; Runtimes; Tweaks; Shortcuts; ShortcutDestination; ProfileName }
# =====================================================================

function Invoke-CbcRunAll {
    param([hashtable]$Plan, [hashtable]$Payload)
    $order = @(
        @{ Key = 'RestorePoint'; Label = 'Point de restauration' },
        @{ Key = 'Structure'; Label = 'Structure de dossiers' },
        @{ Key = 'Runtimes'; Label = 'Composants de compatibilité' },
        @{ Key = 'Apps'; Label = 'Applications' },
        @{ Key = 'Tweaks'; Label = 'Optimisations' },
        @{ Key = 'Shortcuts'; Label = 'Raccourcis' }
    )
    $steps = @($order | Where-Object { [bool]$Plan[$_.Key] })
    if ($steps.Count -eq 0) {
        Add-CbcResult 'TOUT FAIRE' 'SKIP' 'Aucune étape sélectionnée'
        return
    }
    $profileName = [string]$Payload.ProfileName
    if ($profileName) { Write-CbcLog ('Profil PC : {0}' -f $profileName) }
    $restoreOk = $false
    $n = $steps.Count
    $idx = 0
    foreach ($s in $steps) {
        if (Test-CbcCancel) {
            Add-CbcResult $s.Label 'SKIP' "Annulé par l'utilisateur"
            continue
        }
        $CbcSync.ProgressBase = [int]($idx * 100 / $n)
        $CbcSync.ProgressSpan = [int](100 / $n)
        $idx++
        Write-CbcLog ('===== Étape {0}/{1} : {2} =====' -f $idx, $n, $s.Label)
        switch ($s.Key) {
            'RestorePoint' { $restoreOk = [bool](New-CbcRestorePoint -Description 'ClickByChris - avant TOUT FAIRE') }
            'Structure'    { New-CbcStructure -Roots $Payload.Roots -Links $Payload.Links }
            'Runtimes'     { Install-CbcRuntimes -Items $Payload.Runtimes }
            'Apps'         { Install-CbcApps -Apps $Payload.Apps }
            'Tweaks'       { Invoke-CbcTweaks -Tweaks $Payload.Tweaks -HasRestorePoint $restoreOk }
            'Shortcuts'    { New-CbcAppShortcuts -Apps $Payload.Shortcuts -Destination $Payload.ShortcutDestination }
        }
    }
    $CbcSync.ProgressBase = 0
    $CbcSync.ProgressSpan = 100
    Set-CbcProgress 100 'TOUT FAIRE terminé'
}
