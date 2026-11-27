# =====================================================================
#  Click by Chris Tools - Structure de dossiers
# =====================================================================

function New-CbcUrlShortcut {
    param([string]$Url, [string]$Path)
    Set-Content -LiteralPath $Path -Value ("[InternetShortcut]`r`nURL={0}`r`n" -f $Url) -Encoding ASCII
}

# Roots : liste de @{ Key; Path; Folders }   Links : entrées de structure.json
function New-CbcStructure {
    param([object[]]$Roots, [object[]]$Links = @())
    $rootPaths = @{}
    foreach ($r in @($Roots)) { $rootPaths[[string]$r.Key] = [string]$r.Path }

    $i = 0
    $total = [Math]::Max(1, @($Roots).Count + 1)
    foreach ($r in @($Roots)) {
        $i++
        Set-CbcProgress ([int](($i - 1) * 100 / $total)) ('Structure : {0}' -f $r.Path)
        if ([string]::IsNullOrWhiteSpace($r.Path)) {
            Add-CbcResult ('Structure {0}' -f $r.Key) 'ERROR' 'Chemin vide'
            continue
        }
        $paths = @($r.Path) + @(@($r.Folders) | Where-Object { $_ } | ForEach-Object { Join-Path $r.Path $_ })
        if (Test-CbcDemo) {
            foreach ($p in $paths) { Write-CbcLog ('[Démo] Dossier : {0}' -f $p) }
            Invoke-CbcDemoDelay 200 500
            Add-CbcResult ('Structure {0}' -f $r.Key) 'OK' ('[Démo] {0} dossier(s) simulé(s)' -f $paths.Count)
            continue
        }
        $created = 0
        $existing = 0
        $failed = @()
        foreach ($p in $paths) {
            try {
                if (Test-Path -LiteralPath $p) { $existing++ }
                else {
                    New-Item -ItemType Directory -Path $p -Force -ErrorAction Stop | Out-Null
                    $created++
                    Write-CbcLog ('Dossier créé : {0}' -f $p) 'OK'
                }
            }
            catch { $failed += $p }
        }
        if ($failed.Count -gt 0) {
            Add-CbcResult ('Structure {0}' -f $r.Key) 'WARN' ('{0} créé(s), {1} en échec : {2}' -f $created, $failed.Count, ($failed -join ', '))
        }
        else {
            Add-CbcResult ('Structure {0}' -f $r.Key) 'OK' ('{0} dossier(s) créé(s), {1} déjà présent(s) - {2}' -f $created, $existing, $r.Path)
        }
    }

    # Raccourcis web et raccourci vers le dépôt
    Set-CbcProgress ([int](($total - 1) * 100 / $total)) 'Structure : raccourcis utiles'
    $done = 0
    foreach ($l in @($Links)) {
        $rootPath = $rootPaths[[string]$l.root]
        if (-not $rootPath) { continue }
        $folder = $rootPath
        if ($l.folder) { $folder = Join-Path $rootPath $l.folder }
        $safeName = ([string]$l.name) -replace '[\\/:*?"<>|]', '-'
        if (Test-CbcDemo) { $done++; continue }
        try {
            if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
            if ($l.type -eq 'folder') {
                $target = $rootPaths[[string]$l.target]
                if ($target -and (Test-Path -LiteralPath $target)) {
                    New-CbcShortcutFile -Target $target -ShortcutPath (Join-Path $folder ('{0}.lnk' -f $safeName))
                    $done++
                }
            }
            else {
                New-CbcUrlShortcut -Url $l.url -Path (Join-Path $folder ('{0}.url' -f $safeName))
                $done++
            }
        }
        catch { Write-CbcLog ('Raccourci {0} : {1}' -f $l.name, $_.Exception.Message) 'WARN' }
    }
    if (@($Links).Count -gt 0) {
        $detail = '{0} raccourci(s) utile(s) créé(s)' -f $done
        if (Test-CbcDemo) { $detail = '[Démo] {0} raccourci(s) simulé(s)' -f @($Links).Count }
        Add-CbcResult 'Raccourcis web' 'OK' $detail
    }
    Set-CbcProgress 100 'Structure terminée'
}
