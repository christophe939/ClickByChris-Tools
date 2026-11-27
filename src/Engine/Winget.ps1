# =====================================================================
#  Click by Chris Tools - Installation via winget
#  On se fie au CODE RETOUR de winget (et pas au texte, qui change
#  selon la langue de Windows). Un seul appel par application.
# =====================================================================

# Codes retour winget utiles (valeurs décimales des HRESULT 0x8A15xxxx)
$script:CbcWingetCodes = @{
    (0)           = 'OK'
    (-1978335189) = 'UPTODATE'   # 0x8A15002B : aucune mise à jour disponible
    (-1978335135) = 'UPTODATE'   # 0x8A150061 : paquet déjà installé
    (-1978334963) = 'UPTODATE'   # 0x8A15010D : une autre version est déjà installée
    (-1978335212) = 'NOTFOUND'   # 0x8A150014 : aucun paquet trouvé
    (-1978334967) = 'REBOOT'     # 0x8A150109 : redémarrage nécessaire pour terminer
    (-1978334966) = 'REBOOT'     # 0x8A15010A : redémarrage nécessaire avant installation
    (-1978334975) = 'INUSE'      # 0x8A150101 : application en cours d'utilisation
    (3010)        = 'REBOOT'
    (1641)        = 'REBOOT'
}

function Get-CbcWingetVersion {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { return $null }
    try {
        $v = (& winget --version 2>$null | Out-String).Trim()
        if ($v) { return $v }
    }
    catch { }
    return $null
}

function Test-CbcWingetNoise {
    param([string]$Line)
    if ([string]::IsNullOrWhiteSpace($Line)) { return $true }
    if ($Line -match '[▀-▟]') { return $true }          # barres de progression
    if ($Line -match '^[\s\-\\\|/]+$') { return $true }           # spinner
    if ($Line -match '\d+(\.\d+)?\s*(KB|MB|GB|Ko|Mo|Go)\s*/') { return $true }
    if ($Line -match '^\s*\d{1,3}\s*%\s*$') { return $true }
    if ($Line -match 'Γû|ΓÇ') { return $true }                    # caractères mal décodés
    return $false
}

# « msstore:9NT1R1C2HH7J » -> paquet du Microsoft Store ; sinon dépôt winget
function Split-CbcPackageId {
    param([string]$Id)
    if ($Id -match '^msstore:(.+)$') { return @{ Id = $Matches[1]; Source = 'msstore' } }
    return @{ Id = $Id; Source = 'winget' }
}

# Lance winget, affiche les lignes utiles dans le journal et interprète le code retour
function Invoke-CbcWinget {
    param([string[]]$Arguments)
    $result = @{ Code = $null; Kind = 'ERROR'; LastLine = ''; Duration = ''; Error = '' }
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $lastLines = New-Object System.Collections.Generic.List[string]
    try {
        & winget @Arguments 2>&1 | ForEach-Object {
            $line = ([string]$_).Trim()
            if (-not (Test-CbcWingetNoise $line)) {
                $lastLines.Add($line)
                if ($lastLines.Count -gt 6) { $lastLines.RemoveAt(0) }
                Write-CbcLog ('   {0}' -f $line)
            }
        }
        $result.Code = $LASTEXITCODE
    }
    catch {
        $result.Error = $_.Exception.Message
        return $result
    }
    $watch.Stop()
    $result.Duration = '{0} s' -f [int]$watch.Elapsed.TotalSeconds
    if ($lastLines.Count -gt 0) { $result.LastLine = $lastLines[$lastLines.Count - 1] }
    if ($null -ne $result.Code -and $script:CbcWingetCodes.ContainsKey([int]$result.Code)) {
        $result.Kind = $script:CbcWingetCodes[[int]$result.Code]
    }
    return $result
}

function Format-CbcWingetFailure {
    param($Result)
    if ($Result.Error) { return $Result.Error }
    $hint = ''
    if ($Result.LastLine) { $hint = ' - ' + $Result.LastLine }
    return ('Échec (code 0x{0:X8}){1}' -f [int]$Result.Code, $hint)
}

function Install-CbcWingetPackage {
    param(
        [Parameter(Mandatory = $true)][string]$Id,
        [string]$Name = '',
        [string[]]$FallbackIds = @(),
        [switch]$AsUser,
        [string]$DetectPath = ''
    )
    if (-not $Name) { $Name = $Id }

    if (Test-CbcDemo) {
        Write-CbcLog ('[Démo] winget install --id {0}' -f $Id)
        Invoke-CbcDemoDelay 400 1200
        Add-CbcResult $Name 'OK' '[Démo] Installation simulée'
        return $true
    }

    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Add-CbcResult $Name 'ERROR' "winget introuvable : utilisez « Réinstaller WinGet » dans la page Dépannage"
        return $false
    }

    # Certains installateurs (ex. Spotify) refusent les droits administrateur :
    # on les lance via l'Explorateur, qui les exécute avec les droits normaux.
    if ($AsUser -and (Test-CbcAdmin)) {
        return (Install-CbcWingetAsUser -Id $Id -Name $Name -DetectPath $DetectPath)
    }

    $ids = @($Id) + @($FallbackIds | Where-Object { $_ })
    foreach ($rawId in $ids) {
        $pkg = Split-CbcPackageId $rawId
        Write-CbcLog ('winget install --id {0} ({1})' -f $pkg.Id, $pkg.Source)
        $r = Invoke-CbcWinget @('install', '--id', $pkg.Id, '--exact', '--source', $pkg.Source, '--silent',
            '--accept-package-agreements', '--accept-source-agreements')
        if ($r.Kind -eq 'NOTFOUND' -and $rawId -ne $ids[-1]) {
            Write-CbcLog ('Identifiant {0} introuvable, essai suivant…' -f $pkg.Id) 'WARN'
            continue
        }
        switch ($r.Kind) {
            'OK' { Add-CbcResult $Name 'OK' ('Installé ou mis à jour ({0})' -f $r.Duration); return $true }
            'UPTODATE' { Add-CbcResult $Name 'OK' 'Déjà installé et à jour'; return $true }
            'REBOOT' { Add-CbcResult $Name 'WARN' 'Installé : un redémarrage est nécessaire pour terminer'; return $true }
            'INUSE' { Add-CbcResult $Name 'WARN' "L'application est ouverte : fermez-la puis relancez l'installation"; return $false }
            'NOTFOUND' { Add-CbcResult $Name 'ERROR' ('Paquet introuvable ({0})' -f $pkg.Id); return $false }
        }
        Add-CbcResult $Name 'ERROR' (Format-CbcWingetFailure $r)
        return $false
    }
    return $false
}

function Install-CbcWingetAsUser {
    param([string]$Id, [string]$Name, [string]$DetectPath)
    $pkg = Split-CbcPackageId $Id
    $tmp = Join-Path $env:TEMP ('cbc_install_{0}.cmd' -f ([guid]::NewGuid().ToString('N')))
    $content = "@echo off`r`ntitle Installation de $Name`r`necho Installation de $Name en mode utilisateur...`r`n" +
        ('winget install --id {0} --exact --source {1} --silent --accept-package-agreements --accept-source-agreements' -f $pkg.Id, $pkg.Source) + "`r`n" +
        "timeout /t 3 >nul`r`n"
    Set-Content -Path $tmp -Value $content -Encoding ASCII
    Write-CbcLog ('{0} refuse les droits administrateur : installation lancée en mode utilisateur' -f $Name) 'WARN'
    Start-Process -FilePath (Join-Path $env:WINDIR 'explorer.exe') -ArgumentList ('"{0}"' -f $tmp)

    $target = Resolve-CbcPath $DetectPath
    if (-not $target) {
        Add-CbcResult $Name 'WARN' "Installation lancée dans une fenêtre séparée : vérifiez qu'elle se termine"
        return $true
    }
    $limit = (Get-Date).AddMinutes(4)
    while ((Get-Date) -lt $limit) {
        if (Test-CbcCancel) { break }
        if (Test-Path -LiteralPath $target) {
            Add-CbcResult $Name 'OK' 'Installé en mode utilisateur'
            return $true
        }
        Start-Sleep -Seconds 3
    }
    Add-CbcResult $Name 'WARN' "Installation lancée en mode utilisateur, mais non confirmée : vérifiez la fenêtre d'installation"
    return $false
}

function Uninstall-CbcWingetPackage {
    param([Parameter(Mandatory = $true)][string]$Id, [string]$Name = '')
    if (-not $Name) { $Name = $Id }
    $pkg = Split-CbcPackageId $Id
    if (Test-CbcDemo) {
        Write-CbcLog ('[Démo] winget uninstall --id {0}' -f $pkg.Id)
        Invoke-CbcDemoDelay 300 900
        Add-CbcResult $Name 'OK' '[Démo] Désinstallation simulée'
        return $true
    }
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Add-CbcResult $Name 'ERROR' 'winget introuvable'
        return $false
    }
    Write-CbcLog ('winget uninstall --id {0} ({1})' -f $pkg.Id, $pkg.Source)
    $r = Invoke-CbcWinget @('uninstall', '--id', $pkg.Id, '--exact', '--source', $pkg.Source, '--silent', '--accept-source-agreements')
    switch ($r.Kind) {
        'OK' { Add-CbcResult $Name 'OK' ('Désinstallé ({0})' -f $r.Duration); return $true }
        'NOTFOUND' { Add-CbcResult $Name 'SKIP' "N'était pas installé"; return $true }
        'REBOOT' { Add-CbcResult $Name 'WARN' 'Désinstallé : un redémarrage est nécessaire pour terminer'; return $true }
        'INUSE' { Add-CbcResult $Name 'WARN' "L'application est ouverte : fermez-la puis recommencez"; return $false }
    }
    Add-CbcResult $Name 'ERROR' (Format-CbcWingetFailure $r)
    return $false
}

# Met à jour toutes les applications connues de winget
function Update-CbcAllWingetPackages {
    if (Test-CbcDemo) {
        Write-CbcLog '[Démo] winget upgrade --all'
        Invoke-CbcDemoDelay 1500 3000
        Add-CbcResult 'Mises à jour des applications' 'OK' '[Démo] Mise à jour simulée'
        return
    }
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Add-CbcResult 'Mises à jour des applications' 'ERROR' 'winget introuvable'
        return
    }
    Write-CbcLog 'winget upgrade --all (cela peut prendre plusieurs minutes)'
    $r = Invoke-CbcWinget @('upgrade', '--all', '--silent', '--accept-package-agreements', '--accept-source-agreements')
    switch ($r.Kind) {
        'OK' { Add-CbcResult 'Mises à jour des applications' 'OK' ('Terminé ({0})' -f $r.Duration); return }
        'UPTODATE' { Add-CbcResult 'Mises à jour des applications' 'OK' 'Tout est déjà à jour'; return }
        'REBOOT' { Add-CbcResult 'Mises à jour des applications' 'WARN' 'Terminé : un redémarrage est nécessaire'; return }
    }
    Add-CbcResult 'Mises à jour des applications' 'WARN' ('Certaines mises à jour ont échoué : {0}' -f (Format-CbcWingetFailure $r))
}
