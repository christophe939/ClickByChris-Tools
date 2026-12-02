# =====================================================================
#  Click by Chris Tools - installation en une ligne
#
#    irm tinyurl.com/ClickByChrisTools | iex
#    irm https://raw.githubusercontent.com/christophe939/ClickByChris-Tools/main/install.ps1 | iex
#
#  Mode démo (rien n'est modifié) :
#    & ([scriptblock]::Create((irm tinyurl.com/ClickByChrisTools))) -Demo
#
#  1. télécharge la dernière version publiée dans les Releases GitHub et
#     vérifie son empreinte SHA-256 (sans version publiée : la version du
#     dépôt, branche main) ;
#  2. l'extrait ;
#  3. l'installe dans %LOCALAPPDATA%\ClickByChris-Tools (journaux,
#     réglages et profils personnels conservés lors d'une mise à jour) ;
#  4. ajoute « Click by Chris Tools » au menu Démarrer ;
#  5. lance l'outil (qui demande lui-même les droits administrateur).
# =====================================================================

$CbcInstallOptions = @($args)
& {
    param([object[]]$Options)
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'

    $repo = 'christophe939/ClickByChris-Tools'
    $assetUrl = 'https://github.com/{0}/releases/latest/download/ClickByChris-Tools.zip' -f $repo
    $archiveUrl = 'https://github.com/{0}/archive/refs/heads/main.zip' -f $repo
    $helpUrl = 'https://github.com/{0}#en-cas-de-problème' -f $repo
    $installDir = Join-Path $env:LOCALAPPDATA 'ClickByChris-Tools'
    $work = Join-Path $env:TEMP ('ClickByChris-install-{0}' -f [guid]::NewGuid().ToString('N'))
    $powershell = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $demo = ($Options -contains '-Demo') -or ($Options -contains '/Demo')

    Write-Host ''
    Write-Host '  Click by Chris Tools - installation' -ForegroundColor Magenta
    Write-Host '  -----------------------------------' -ForegroundColor DarkGray
    try {
        if ($PSVersionTable.PSVersion.Major -lt 5) { throw 'PowerShell 5.1 ou plus récent est nécessaire (Windows 10 ou 11).' }
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        New-Item -ItemType Directory -Path $work -Force | Out-Null
        $zip = Join-Path $work 'ClickByChris-Tools.zip'
        $hashFile = Join-Path $work 'ClickByChris-Tools.zip.sha256'

        Write-Host '  > Téléchargement de la dernière version…' -ForegroundColor Cyan
        $fromRelease = $true
        try {
            Invoke-WebRequest -Uri $assetUrl -OutFile $zip -UseBasicParsing
            Invoke-WebRequest -Uri ('{0}.sha256' -f $assetUrl) -OutFile $hashFile -UseBasicParsing
        }
        catch {
            $fromRelease = $false
        }
        if (-not $fromRelease) {
            # Pas encore de version publiée (ou pas joignable) : on prend la version du dépôt
            Write-Host '    (pas de version publiée : récupération de la version du dépôt)' -ForegroundColor DarkGray
            try {
                Invoke-WebRequest -Uri $archiveUrl -OutFile $zip -UseBasicParsing
            }
            catch {
                throw ('téléchargement impossible ({0}). Vérifiez la connexion Internet.' -f $_.Exception.Message)
            }
        }

        if ($fromRelease) {
            Write-Host "  > Vérification de l'empreinte SHA-256…" -ForegroundColor Cyan
            $expected = (([string](Get-Content -LiteralPath $hashFile -Raw)).Trim() -split '\s+')[0]
            $actual = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
            if (-not $expected -or $expected -ne $actual) {
                throw 'le fichier téléchargé ne correspond pas à son empreinte : installation annulée par sécurité.'
            }
        }

        Write-Host '  > Extraction…' -ForegroundColor Cyan
        $extract = Join-Path $work 'extract'
        Expand-Archive -LiteralPath $zip -DestinationPath $extract -Force
        $main = Get-ChildItem -LiteralPath $extract -Filter 'ClickByChris.ps1' -Recurse | Select-Object -First 1
        if (-not $main) { throw 'archive incomplète : ClickByChris.ps1 introuvable.' }

        Write-Host ('  > Installation dans {0}…' -f $installDir) -ForegroundColor Cyan
        if (Test-Path -LiteralPath $installDir) {
            # Mise à jour : on garde les journaux, les rapports, les profils du mode démo et les réglages personnels
            Get-ChildItem -LiteralPath $installDir -Force | Where-Object { $_.Name -notin @('Logs', 'config', 'Rapports', 'Profils') } | Remove-Item -Recurse -Force
            $config = Join-Path $installDir 'config'
            if (Test-Path -LiteralPath $config) {
                Get-ChildItem -LiteralPath $config -Force | Where-Object { $_.Name -ne 'settings.user.json' } | Remove-Item -Recurse -Force
            }
        }
        else {
            New-Item -ItemType Directory -Path $installDir -Force | Out-Null
        }
        $null = robocopy $main.DirectoryName $installDir /E /R:1 /W:1 /NFL /NDL /NJH /NJS /NP
        if ($LASTEXITCODE -ge 8) { throw ("copie impossible (code robocopy {0}) : fermez l'outil s'il est ouvert puis recommencez." -f $LASTEXITCODE) }
        Get-ChildItem -LiteralPath $installDir -Recurse -File | Unblock-File -ErrorAction SilentlyContinue

        $mainScript = Join-Path $installDir 'ClickByChris.ps1'
        $arguments = '-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "{0}"' -f $mainScript

        Write-Host '  > Raccourci dans le menu Démarrer…' -ForegroundColor Cyan
        try {
            $shell = New-Object -ComObject WScript.Shell
            $link = $shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Programs')) 'Click by Chris Tools.lnk'))
            $link.TargetPath = $powershell
            $link.Arguments = $arguments
            $link.WorkingDirectory = $installDir
            $link.IconLocation = '{0},0' -f $powershell
            $link.Description = 'Installer, optimiser et dépanner Windows'
            $link.Save()
        }
        catch {
            Write-Host '    (raccourci non créé, ce n''est pas grave)' -ForegroundColor DarkGray
        }

        Write-Host '  > Lancement…' -ForegroundColor Cyan
        if ($demo) { $arguments = '{0} -Demo' -f $arguments }
        Start-Process -FilePath $powershell -ArgumentList $arguments -WorkingDirectory $installDir

        Write-Host ''
        Write-Host "  C'est prêt ! L'outil s'ouvre dans sa propre fenêtre." -ForegroundColor Green
        if (-not $demo) { Write-Host "  Windows va demander l'autorisation administrateur : acceptez-la." -ForegroundColor Gray }
        Write-Host '  Pour le relancer plus tard : menu Démarrer > Click by Chris Tools' -ForegroundColor Gray
        Write-Host ''
    }
    catch {
        Write-Host ''
        Write-Host ('  ERREUR : {0}' -f $_.Exception.Message) -ForegroundColor Red
        Write-Host ('  Aide : {0}' -f $helpUrl) -ForegroundColor Yellow
        Write-Host ''
    }
    finally {
        Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
    }
} $CbcInstallOptions
