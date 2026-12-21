# =====================================================================
#  Click by Chris Tools - Actions (confirmation puis tâche de fond)
# =====================================================================

# Scripts exécutés dans le fil de travail (texte, recompilé là-bas)
$Global:CbcScripts = @{
    Scan = @'
param($Tweaks)
Write-CbcLog 'Analyse du PC en cours…'
$info = Get-CbcSystemInfo
$CbcSync.Data.SystemInfo = $info
Write-CbcLog 'Bilan de santé du PC…'
$CbcSync.Data.Health = Get-CbcHealthInfo -HasBattery ([bool]$info.IsLaptop)
Write-CbcLog 'Réglages déjà en place sur ce PC…'
Save-CbcTweakStatesForUi -Tweaks $Tweaks
Write-CbcLog "Carnet d'entretien : dates notées par Windows…"
$CbcSync.Data.WinCarnet = $null
try { $CbcSync.Data.WinCarnet = @(Get-CbcWindowsCarnet -Health $CbcSync.Data.Health) }
catch { Write-CbcLog ("Carnet d'entretien : {0}" -f $_.Exception.Message) 'WARN' }
$w = Get-CbcWingetVersion
if ($w) { Write-CbcLog ('winget détecté : {0}' -f $w) 'OK' }
else { Write-CbcLog "winget introuvable : l'installation d'applications ne fonctionnera pas (installez « App Installer » depuis le Microsoft Store)" 'WARN' }
Write-CbcLog 'Informations PC récupérées' 'OK'
'@
    Apps = @'
param($Apps)
Install-CbcApps -Apps $Apps
'@
    Uninstall = @'
param($Apps)
Uninstall-CbcApps -Apps $Apps
'@
    UpgradeAll = @'
Update-CbcAllApps
'@
    Fix = @'
param($Id, $Name)
Invoke-CbcFix -Id $Id -Name $Name
'@
    Features = @'
param($Items)
Enable-CbcFeatures -Items $Items
'@
    Runtimes = @'
param($Items)
Install-CbcRuntimes -Items $Items
'@
    Tweaks = @'
param($Tweaks, $WithRestorePoint, $AllTweaks)
$restoreOk = $false
if ($WithRestorePoint) { $restoreOk = [bool](New-CbcRestorePoint -Description 'ClickByChris - avant optimisation') }
Invoke-CbcTweaks -Tweaks $Tweaks -HasRestorePoint $restoreOk
Save-CbcTweakStatesForUi -Tweaks $AllTweaks
'@
    Undo = @'
param($AllTweaks)
Undo-CbcTweaks
Save-CbcTweakStatesForUi -Tweaks $AllTweaks
'@
    Structure = @'
param($Roots, $Links)
New-CbcStructure -Roots $Roots -Links $Links
'@
    Shortcuts = @'
param($Apps, $Destination)
New-CbcAppShortcuts -Apps $Apps -Destination $Destination
'@
    Restore = @'
[void](New-CbcRestorePoint -Description 'ClickByChris - point manuel')
'@
    RunAll = @'
param($Plan, $Payload)
Invoke-CbcRunAll -Plan $Plan -Payload $Payload
if ($Plan.Tweaks) { Save-CbcTweakStatesForUi -Tweaks $Payload.AllTweaks }
'@
}

# ---------------------------------------------------------------------
#  Navigation
# ---------------------------------------------------------------------
function Show-CbcPage {
    param([string]$Name)
    $ui = $Global:Cbc.UI
    if (-not $ui.ContainsKey(('Page{0}' -f $Name))) { return }
    foreach ($p in $Global:Cbc.PageNames) {
        $page = $ui[('Page{0}' -f $p)]
        if ($p -eq $Name) { $page.Visibility = 'Visible' } else { $page.Visibility = 'Collapsed' }
    }
    $Global:Cbc.CurrentPage = $Name
    $nav = $ui[('Nav{0}' -f $Name)]
    if ($nav -and $nav.IsChecked -ne $true) { $nav.IsChecked = $true }
    # Profil choisi : indique s'il a été modifié depuis dans les pages
    if ($Name -eq 'Profiles') { Update-CbcProfilesActive }
    # Clés USB branchées (carte « Prêt en cas de panne »)
    if ($Name -eq 'Troubleshoot') { Update-CbcUsbList }
    # Halo du logo de la page de bienvenue : seulement quand elle est affichée
    if ($Name -eq 'Welcome') { Start-CbcWelcomeGlow } else { Stop-CbcWelcomeGlow }
    # Page « Après une panne » : première analyse à la première ouverture
    if ($Name -eq 'Crash' -and -not $Global:Cbc.CrashScanned) { Invoke-CbcCrashScan -Auto }
    if ($Name -eq 'Logs' -and $Global:Cbc.Logs.Count -gt 0) {
        try { $ui.LogList.ScrollIntoView($Global:Cbc.Logs[$Global:Cbc.Logs.Count - 1]) } catch { }
    }
}

# Ligne « interrupteur » pour les dialogues
function New-CbcSwitchRow {
    param([string]$Title, [string]$Description = '', [bool]$Checked = $true)
    $border = New-Object System.Windows.Controls.Border
    $border.CornerRadius = New-Object System.Windows.CornerRadius(12)
    $border.Background = Get-CbcBrush '#0AFFFFFF'
    $border.BorderBrush = Get-CbcBrush '#17FFFFFF'
    $border.BorderThickness = New-Object System.Windows.Thickness(1)
    $border.Padding = New-CbcThickness 16 12 16 12
    $border.Margin = New-CbcThickness 0 0 0 10
    $grid = New-Object System.Windows.Controls.Grid
    $c0 = New-Object System.Windows.Controls.ColumnDefinition
    $c1 = New-Object System.Windows.Controls.ColumnDefinition
    $c1.Width = [System.Windows.GridLength]::Auto
    [void]$grid.ColumnDefinitions.Add($c0)
    [void]$grid.ColumnDefinitions.Add($c1)
    $text = New-Object System.Windows.Controls.StackPanel
    [void]$text.Children.Add((New-CbcText -Text $Title -Size 14 -Weight 'SemiBold' -Wrap))
    if ($Description) {
        $d = New-CbcText -Text $Description -Size 12.5 -Foreground '#9A9AA6' -Wrap
        $d.Margin = New-CbcThickness 0 3 0 0
        [void]$text.Children.Add($d)
    }
    [void]$grid.Children.Add($text)
    $toggle = New-Object System.Windows.Controls.CheckBox
    $toggle.Style = Get-CbcResource 'SwitchToggle'
    $toggle.IsChecked = $Checked
    $toggle.Margin = New-CbcThickness 16 0 0 0
    [System.Windows.Controls.Grid]::SetColumn($toggle, 1)
    [void]$grid.Children.Add($toggle)
    $border.Child = $grid
    return @{ Row = $border; Switch = $toggle }
}

function New-CbcNote {
    param([string]$Text, [string]$Color = '#F59E0B', [string]$Icon = 'IcoInfo')
    $c = [System.Windows.Media.ColorConverter]::ConvertFromString($Color)
    $b = New-Object System.Windows.Controls.Border
    $b.CornerRadius = New-Object System.Windows.CornerRadius(10)
    $b.Background = New-Object System.Windows.Media.SolidColorBrush([System.Windows.Media.Color]::FromArgb(26, $c.R, $c.G, $c.B))
    $b.BorderBrush = New-Object System.Windows.Media.SolidColorBrush([System.Windows.Media.Color]::FromArgb(80, $c.R, $c.G, $c.B))
    $b.BorderThickness = New-Object System.Windows.Thickness(1)
    $b.Padding = New-CbcThickness 14 10 14 10
    $b.Margin = New-CbcThickness 0 6 0 0
    $sp = New-Object System.Windows.Controls.StackPanel
    $sp.Orientation = 'Horizontal'
    [void]$sp.Children.Add((New-CbcIcon -Key $Icon -Size 16 -Foreground $Color))
    $t = New-CbcText -Text $Text -Size 12.5 -Foreground '#E4E4E7' -Wrap
    $t.Margin = New-CbcThickness 10 0 0 0
    $t.MaxWidth = 620
    [void]$sp.Children.Add($t)
    $b.Child = $sp
    return $b
}

# ---------------------------------------------------------------------
#  Actions
# ---------------------------------------------------------------------
function Invoke-CbcScan {
    Start-CbcTask -Title 'Analyse du PC' -Script $Global:CbcScripts.Scan -Arguments @{ Tweaks = @($Global:Cbc.Catalogs.Tweaks.tweaks) } -Silent -OnComplete {
        # Pendant l'animation de démarrage, les pages se remplissent juste après (l'animation reste fluide)
        if (Test-CbcSplashRunning) { $Global:Cbc.Splash.Pending = $true }
        else { Receive-CbcScan }
    }
}

# Résultats de l'analyse du PC : infos, pilotes, optimisation, carnet, conseils
function Receive-CbcScan {
    $Global:Cbc.SystemInfo = $Global:CbcSync.Data.SystemInfo
    $Global:Cbc.Health = $Global:CbcSync.Data.Health
    if ($Global:Cbc.SystemInfo) { $Global:Cbc.IsLaptop = [bool]$Global:Cbc.SystemInfo.IsLaptop }
    Update-CbcInfoCards
    Update-CbcDriversDetection
    # Réglages déjà en place + config conseillée PC fixe / portable (page Optimisation)
    try { Receive-CbcTweakStates } catch { Write-CbcLog ('Optimisation intelligente : {0}' -f $_.Exception.Message) 'WARN' }
    # Carnet d'entretien : dates notées par Windows
    $Global:Cbc.WinCarnet = $Global:CbcSync.Data.WinCarnet
    try { Update-CbcCarnetViews } catch { Write-CbcLog ("Carnet d'entretien : {0}" -f $_.Exception.Message) 'WARN' }
    if (-not $Global:Cbc.LaptopDefaultsApplied) {
        Set-CbcPcTypeDefaults
        $Global:Cbc.LaptopDefaultsApplied = $true
    }
    # Résumé du PC et conseils (accueil et page Conseils)
    try { Update-CbcAdvice } catch { Write-CbcLog ('Conseils : {0}' -f $_.Exception.Message) 'WARN' }
    Show-CbcToast 'Informations PC récupérées'
    # Premier lancement : accord pour les statistiques anonymes (si le relais est configuré)
    try { Invoke-CbcSupportStartup } catch { Write-CbcLog ('Statistiques : {0}' -f $_.Exception.Message) 'WARN' }
    # Page « Après une panne » ouverte pendant l'analyse : elle se lance maintenant
    if ($Global:Cbc.CurrentPage -eq 'Crash' -and -not $Global:Cbc.CrashScanned) { Invoke-CbcCrashScan -Auto }
}

function Invoke-CbcInstallApps {
    $apps = @(Get-CbcSelectedApps)
    if ($apps.Count -eq 0) { Show-CbcToast 'Aucune application cochée' 'warn'; Show-CbcPage 'Apps'; return }
    $list = New-CbcBulletList -Items @($apps | ForEach-Object { [string]$_.name })
    $msg = "{0} application(s) vont être installées (ou mises à jour) avec winget. Comptez quelques minutes selon la connexion." -f $apps.Count
    Show-CbcDialog -Title 'Installer les applications' -Message $msg -Icon 'IcoPackage' -Gradient 'GradBlue' -Content @($list) `
        -PrimaryText 'Installer' -OnPrimary {
        Start-CbcTask -Title 'Installation des applications' -CarnetKey 'apps' -Script $Global:CbcScripts.Apps -Arguments @{ Apps = @(Get-CbcSelectedApps) } -ShowLogs `
            -OnComplete { Update-CbcShortcutsDetection }
    }
}

function Invoke-CbcUninstallApps {
    $apps = @(Get-CbcSelectedApps)
    if ($apps.Count -eq 0) { Show-CbcToast 'Cochez les applications à désinstaller' 'warn'; Show-CbcPage 'Apps'; return }
    $list = New-CbcBulletList -Items @($apps | ForEach-Object { [string]$_.name })
    $msg = "{0} application(s) vont être désinstallées avec winget. Celles qui ne sont pas installées seront simplement ignorées." -f $apps.Count
    Show-CbcDialog -Title 'Désinstaller les applications' -Message $msg -Icon 'IcoTrash' -Gradient 'GradRed' -Content @($list) `
        -PrimaryText 'Désinstaller' -OnPrimary {
        Start-CbcTask -Title 'Désinstallation des applications' -CarnetKey 'apps-remove' -Script $Global:CbcScripts.Uninstall -Arguments @{ Apps = @(Get-CbcSelectedApps) } -ShowLogs `
            -OnComplete { Update-CbcShortcutsDetection }
    }
}

function Invoke-CbcUpgradeAllApps {
    $msg = "Toutes les applications installées que winget sait mettre à jour vont l'être, y compris celles installées sans ClickByChris. Cela peut prendre plusieurs minutes."
    Show-CbcDialog -Title 'Tout mettre à jour' -Message $msg -Icon 'IcoRefresh' -Gradient 'GradBlue' `
        -PrimaryText 'Mettre à jour' -OnPrimary {
        Start-CbcTask -Title 'Mise à jour des applications' -CarnetKey 'updates' -Script $Global:CbcScripts.UpgradeAll -ShowLogs
    }
}

# ---------- Dépannage ----------
function Invoke-CbcRunFix {
    param($Fix)
    $msg = [string]$Fix.desc
    $duration = [string](Get-CbcProp $Fix 'duration' '')
    if ($duration) { $msg = ('{0}{1}{1}Durée estimée : {2}.' -f $msg, [Environment]::NewLine, $duration) }
    if (Get-CbcProp $Fix 'reboot' $false) { $msg = ('{0} Un redémarrage sera nécessaire ensuite.' -f $msg) }
    $Global:Cbc.PendingFix = $Fix
    Show-CbcDialog -Title ([string]$Fix.name) -Message $msg -Icon ([string]$Fix.icon) -Gradient ([string]$Fix.gradient) `
        -PrimaryText 'Lancer' -OnPrimary {
        $pending = $Global:Cbc.PendingFix
        Start-CbcTask -Title ([string]$pending.name) -CarnetKey ('fix:{0}' -f [string]$pending.id) -Script $Global:CbcScripts.Fix -Arguments @{ Id = [string]$pending.id; Name = [string]$pending.name } -ShowLogs
    }
}

function Invoke-CbcInstallFeatures {
    $items = @(Get-CbcSelectedFeatures)
    if ($items.Count -eq 0) { Show-CbcToast 'Cochez au moins une fonctionnalité' 'warn'; return }
    $list = New-CbcBulletList -Items @($items | ForEach-Object { [string]$_.name })
    $msg = "{0} fonctionnalité(s) vont être activées. Certaines demandent une connexion Internet ou un redémarrage." -f $items.Count
    Show-CbcDialog -Title 'Fonctionnalités Windows' -Message $msg -Icon 'IcoSparkle' -Gradient 'GradViolet' -Content @($list) `
        -PrimaryText 'Activer' -OnPrimary {
        Start-CbcTask -Title 'Fonctionnalités Windows' -CarnetKey 'features' -Script $Global:CbcScripts.Features -Arguments @{ Items = @(Get-CbcSelectedFeatures) } -ShowLogs
    }
}

function Install-CbcRemoteTool {
    param($Tool)
    $app = @{ name = [string]$Tool.name; id = [string]$Tool.package }
    Start-CbcTask -Title ('Installation de {0}' -f $Tool.name) -CarnetKey 'apps' -Script $Global:CbcScripts.Apps -Arguments @{ Apps = @($app) } -ShowLogs
}

# Ouvre l'outil s'il est installé (appli du Store, chemins connus, puis menu Démarrer)
function Open-CbcRemoteTool {
    param($Tool)
    $appx = [string](Get-CbcProp $Tool 'appx' '')
    if ($appx) {
        $package = $null
        try { $package = Get-AppxPackage -Name $appx -ErrorAction Stop | Select-Object -First 1 } catch { }
        if ($package) {
            Start-Process -FilePath (Join-Path $env:WINDIR 'explorer.exe') -ArgumentList ('shell:AppsFolder\{0}' -f [string]$Tool.appsFolder)
            return
        }
    }
    foreach ($raw in @(Get-CbcProp $Tool 'paths' @())) {
        $path = Resolve-CbcPath ([string]$raw)
        if ($path -and (Test-Path -LiteralPath $path)) { Start-CbcUserProcess $path; return }
    }
    $shortcut = Find-CbcStartMenuShortcut ([string]$Tool.name)
    if ($shortcut) { Start-CbcUserProcess $shortcut; return }
    Show-CbcToast ('{0} n''est pas installé : cliquez sur « Installer »' -f $Tool.name) 'warn'
}

function Find-CbcStartMenuShortcut {
    param([string]$Name)
    foreach ($token in @('{CommonPrograms}', '{Programs}')) {
        $root = Resolve-CbcPath $token
        if (-not $root -or -not (Test-Path -LiteralPath $root)) { continue }
        $hit = Get-ChildItem -LiteralPath $root -Filter '*.lnk' -Recurse -ErrorAction SilentlyContinue |
            Where-Object { $_.BaseName -like ('*{0}*' -f $Name) } | Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }
    return $null
}

function Open-CbcPanel {
    param($Panel)
    try {
        $arguments = [string](Get-CbcProp $Panel 'args' '')
        if ($arguments) { Start-Process -FilePath ([string]$Panel.file) -ArgumentList $arguments }
        else { Start-Process -FilePath ([string]$Panel.file) }
    }
    catch { Show-CbcToast ('Impossible d''ouvrir « {0} »' -f $Panel.name) 'error' }
}

function Invoke-CbcInstallRuntimes {
    $items = @(Get-CbcSelectedRuntimes)
    if ($items.Count -eq 0) { Show-CbcToast 'Aucun composant coché' 'warn'; Show-CbcPage 'Runtimes'; return }
    $list = New-CbcBulletList -Items @($items | ForEach-Object { [string]$_.name })
    $msg = '{0} composant(s) de compatibilité vont être installés.' -f $items.Count
    Show-CbcDialog -Title 'Installer la compatibilité' -Message $msg -Icon 'IcoShield' -Gradient 'GradRed' -Content @($list) `
        -PrimaryText 'Installer' -OnPrimary {
        Start-CbcTask -Title 'Installation de la compatibilité' -CarnetKey 'runtimes' -Script $Global:CbcScripts.Runtimes -Arguments @{ Items = @(Get-CbcSelectedRuntimes) } -ShowLogs
    }
}

function Invoke-CbcApplyTweaks {
    $tweaks = @(Get-CbcSelectedTweaks)
    if ($tweaks.Count -eq 0) { Show-CbcToast 'Aucune optimisation cochée' 'warn'; Show-CbcPage 'Optimize'; return }
    $list = New-CbcBulletList -Items @($tweaks | ForEach-Object { [string]$_.name }) -Max 16
    $sw = New-CbcSwitchRow -Title 'Créer un point de restauration avant' -Description 'Recommandé : permet de revenir en arrière avec la restauration du système de Windows.' -Checked $true
    $Global:Cbc.TweakRestoreSwitch = $sw.Switch
    $content = @($list, (New-Object System.Windows.Controls.Border -Property @{ Height = 12 }), $sw.Row)
    if (@($tweaks | Where-Object { -not [bool](Get-CbcProp $_ 'reversible' $true) }).Count -gt 0) {
        $content += New-CbcNote -Text "Certains réglages ne sont pas annulables : ils ne seront appliqués que si le point de restauration a bien été créé." -Color '#F59E0B' -Icon 'IcoAlert'
    }
    $alreadyOn = @(Get-CbcTweaksAlreadyOn -Tweaks $tweaks)
    if ($alreadyOn.Count -gt 0) {
        $onNames = (@($alreadyOn | ForEach-Object { [string]$_.name }) -join ' · ')
        $content += New-CbcNote -Text ('Déjà en place sur ce PC, ils seront passés sans rien changer : {0}' -f $onNames) -Color '#34D399' -Icon 'IcoCheckCircle'
    }
    $msg = "{0} réglage(s) vont être appliqués. Chaque modification est sauvegardée et peut être annulée depuis la page Optimisation." -f $tweaks.Count
    Show-CbcDialog -Title 'Appliquer les optimisations' -Message $msg -Icon 'IcoZap' -Gradient 'GradOrange' -Content $content `
        -PrimaryText 'Appliquer' -OnPrimary {
        $withRp = ($Global:Cbc.TweakRestoreSwitch.IsChecked -eq $true)
        Start-CbcTask -Title 'Optimisation Windows' -CarnetKey 'tweaks' -Script $Global:CbcScripts.Tweaks `
            -Arguments @{ Tweaks = @(Get-CbcSelectedTweaks); WithRestorePoint = $withRp; AllTweaks = @($Global:Cbc.Catalogs.Tweaks.tweaks) } -ShowLogs `
            -OnComplete { Update-CbcUndoButton; Update-CbcAfterTweaks }
    }
}

function Invoke-CbcUndoTweaks {
    $names = @()
    if (-not $Global:Cbc.Demo) {
        $backup = Read-CbcTweakBackup
        foreach ($k in $backup.Keys) { $names += [string](Get-CbcProp $backup[$k] 'name' $k) }
        if ($names.Count -eq 0) { Show-CbcToast "Aucune modification de l'outil à annuler" 'info'; return }
    }
    else { $names = @('[Démo] Les réglages appliqués seraient listés ici') }
    $list = New-CbcBulletList -Items $names -Max 16
    Show-CbcDialog -Title 'Annuler les optimisations' -Message "Ces réglages vont être remis dans l'état où ils étaient avant le passage de l'outil :" `
        -Icon 'IcoUndo' -Gradient 'GradSlate' -Content @($list) -PrimaryText 'Tout annuler' -OnPrimary {
        Start-CbcTask -Title 'Annulation des optimisations' -CarnetKey 'tweaks-undo' -Script $Global:CbcScripts.Undo -Arguments @{ AllTweaks = @($Global:Cbc.Catalogs.Tweaks.tweaks) } -ShowLogs `
            -OnComplete { Update-CbcUndoButton; Update-CbcAfterTweaks }
    }
}

function Invoke-CbcCreateStructure {
    $roots = @(Get-CbcStructureRoots)
    foreach ($r in $roots) {
        if ([string]::IsNullOrWhiteSpace($r.Path) -or -not [System.IO.Path]::IsPathRooted($r.Path)) {
            Show-CbcToast ('Chemin invalide pour {0} : indiquez un chemin complet (ex. C:\Dossier)' -f $r.Key) 'error'
            Show-CbcPage 'Tools'
            return
        }
    }
    $items = @($roots | ForEach-Object { '{0}  ({1} sous-dossiers)' -f $_.Path, @($_.Folders).Count })
    $items += ('{0} raccourci(s) web utiles dans le dossier AdminRoot' -f @($Global:Cbc.Catalogs.Structure.links).Count)
    Show-CbcDialog -Title 'Créer la structure de dossiers' -Message 'Les dossiers suivants vont être créés (ceux qui existent déjà sont conservés) :' `
        -Icon 'IcoTree' -Gradient 'GradGreen' -Content @((New-CbcBulletList -Items $items)) -PrimaryText 'Créer' -OnPrimary {
        Start-CbcTask -Title 'Création de la structure' -CarnetKey 'structure' -Script $Global:CbcScripts.Structure `
            -Arguments @{ Roots = @(Get-CbcStructureRoots); Links = @($Global:Cbc.Catalogs.Structure.links) } -ShowLogs
    }
}

function Invoke-CbcCreateShortcuts {
    $apps = @(Get-CbcSelectedShortcuts)
    if ($apps.Count -eq 0) { Show-CbcToast 'Aucun raccourci coché (seules les applis installées sont proposées)' 'warn'; Show-CbcPage 'Shortcuts'; return }
    $dest = Get-CbcShortcutDestination
    $list = New-CbcBulletList -Items @($apps | ForEach-Object { [string]$_.name })
    Show-CbcDialog -Title 'Créer les raccourcis' -Message ('{0} raccourci(s) vont être créés dans : {1}' -f $apps.Count, $dest) `
        -Icon 'IcoLink' -Gradient 'GradViolet' -Content @($list) -PrimaryText 'Créer' -OnPrimary {
        Start-CbcTask -Title 'Création des raccourcis' -CarnetKey 'shortcuts' -Script $Global:CbcScripts.Shortcuts `
            -Arguments @{ Apps = @(Get-CbcSelectedShortcuts); Destination = (Get-CbcShortcutDestination) } -ShowLogs
    }
}

# Rapport PC en HTML (bilan de santé + opérations de la session)
$Global:CbcScripts.Report = @'
param($Info, $Results, $Contact, $App, $LogoPath, $OutDir, $Demo, $PcProfile, $AdviceCatalog, $Optim, $Carnet)
Write-CbcLog 'Création du rapport PC…'
Set-CbcProgress 15 'Bilan de santé du PC…'
$health = Get-CbcHealthInfo
Set-CbcProgress 75 'Écriture du rapport…'
$path = New-CbcHtmlReport -Info $Info -Health $health -Results $Results -Contact $Contact -App $App -LogoPath $LogoPath -OutDir $OutDir -Demo $Demo -PcProfile $PcProfile -AdviceCatalog $AdviceCatalog -Optim $Optim -Carnet $Carnet
$CbcSync.Data.ReportPath = $path
Write-CbcLog ('Rapport PC créé : {0}' -f $path) 'OK'
Add-CbcResult 'Rapport PC' 'OK' 'Rapport créé'
Set-CbcProgress 100 'Rapport prêt'
'@

function Invoke-CbcHtmlReport {
    if (-not $Global:Cbc.SystemInfo) { Show-CbcToast "L'analyse du PC n'est pas encore terminée" 'warn'; return }
    # Mode normal : dans Documents (facile à retrouver) ; mode démo : dans le dossier de l'outil
    $outDir = Join-Path $Global:Cbc.Root 'Rapports'
    if (-not $Global:Cbc.Demo) {
        $docs = [Environment]::GetFolderPath('MyDocuments')
        if ($docs) { $outDir = Join-Path $docs 'Click by Chris\Rapports' }
    }
    $Global:CbcSync.Data.ReportPath = ''
    $taskArgs = @{
        Info      = $Global:Cbc.SystemInfo
        Results   = @($Global:Cbc.SessionResults.ToArray())
        Contact   = $Global:Cbc.Settings.contact
        App       = $Global:Cbc.Settings.app
        LogoPath  = (Join-Path $Global:Cbc.Root 'assets\logo-noir.png')
        OutDir    = $outDir
        Demo      = [bool]$Global:Cbc.Demo
        PcProfile = [string]$Global:Cbc.ReportProfile
        AdviceCatalog = $Global:Cbc.Catalogs.Advice
        Optim     = (Get-CbcCurrentOptim)
        Carnet    = (Get-CbcCarnetReportData)
    }
    Start-CbcTask -Title 'Rapport PC' -CarnetKey 'report' -Script $Global:CbcScripts.Report -Arguments $taskArgs -Silent -OnComplete {
        $path = [string]$Global:CbcSync.Data.ReportPath
        if ($path -and (Test-Path -LiteralPath $path)) {
            $Global:Cbc.LastHtmlReport = $path
            Show-CbcToast 'Rapport PC créé : il s''ouvre dans le navigateur'
            Open-CbcUrl $path
        }
        else { Show-CbcToast "Le rapport n'a pas pu être créé (détails dans les logs)" 'error' }
    }
}

function Invoke-CbcRestorePoint {
    Show-CbcDialog -Title 'Point de restauration' -Message "Un point de restauration Windows va être créé. Il permet de remettre le système dans son état actuel en cas de problème (Panneau de configuration > Récupération)." `
        -Icon 'IcoRestore' -Gradient 'GradPink' -PrimaryText 'Créer' -OnPrimary {
        Start-CbcTask -Title 'Point de restauration' -CarnetKey 'restore' -Script $Global:CbcScripts.Restore -ShowLogs -OnComplete { Receive-CbcRestoreDone }
    }
}

# ---------------------------------------------------------------------
#  Assistant TOUT FAIRE
# ---------------------------------------------------------------------
function Get-CbcRunAllShortcuts {
    # Raccourcis cochés + ceux des applis qui vont être installées pendant TOUT FAIRE
    $selected = @(Get-CbcSelectedShortcuts)
    $appNames = @(Get-CbcSelectedApps | ForEach-Object { [string]$_.name })
    $extra = @()
    foreach ($cb in $Global:Cbc.ShortcutChecks) {
        if ($appNames -contains [string]$cb.Tag.name -and -not ($selected -contains $cb.Tag)) { $extra += $cb.Tag }
    }
    return @($selected + $extra)
}

# Après une optimisation, une annulation ou TOUT FAIRE : badges, carte et conseils à jour
function Update-CbcAfterTweaks {
    try { Receive-CbcTweakStates } catch { Write-CbcLog ('Optimisation intelligente : {0}' -f $_.Exception.Message) 'WARN' }
    if ($Global:Cbc.SystemInfo) {
        try { Update-CbcAdvice } catch { Write-CbcLog ('Conseils : {0}' -f $_.Exception.Message) 'WARN' }
    }
}

# Ligne « Appliquer les optimisations » du dialogue TOUT FAIRE
function Format-CbcRunAllTweaksText {
    param([object[]]$Tweaks)
    $count = @($Tweaks).Count
    $text = '{0} réglage(s) coché(s) dans la page Optimisation, tous annulables sauf mention contraire.' -f $count
    $on = @(Get-CbcTweaksAlreadyOn -Tweaks $Tweaks).Count
    if ($on -gt 0) { $text = '{0} réglage(s) coché(s) dans la page Optimisation, dont {1} déjà en place (passé(s) sans rien changer). Tous annulables sauf mention contraire.' -f $count, $on }
    return $text
}

function Show-CbcRunAllDialog {
    $apps = @(Get-CbcSelectedApps)
    $runtimes = @(Get-CbcSelectedRuntimes)
    $tweaks = @(Get-CbcSelectedTweaks)
    $shortcuts = @(Get-CbcRunAllShortcuts)
    $roots = @(Get-CbcStructureRoots)
    $defs = @(
        @{ Key = 'RestorePoint'; Title = 'Créer un point de restauration'; On = $true
           Desc = 'Sauvegarde système avant les modifications, pour pouvoir revenir en arrière si besoin.' },
        @{ Key = 'Structure'; Title = 'Créer la structure de dossiers'; On = $true
           Desc = ("Dépôt logiciels et dossier d'administration : {0}" -f (($roots | ForEach-Object { $_.Path }) -join '  ·  ')) },
        @{ Key = 'Runtimes'; Title = 'Installer les composants de compatibilité'; On = ($runtimes.Count -gt 0)
           Desc = ('{0} composant(s) coché(s) dans la page Compatibilité.' -f $runtimes.Count) },
        @{ Key = 'Apps'; Title = 'Installer les applications'; On = ($apps.Count -gt 0)
           Desc = ('{0} application(s) cochée(s) dans la page Applications.' -f $apps.Count) },
        @{ Key = 'Tweaks'; Title = 'Appliquer les optimisations'; On = ($tweaks.Count -gt 0)
           Desc = (Format-CbcRunAllTweaksText -Tweaks $tweaks) },
        @{ Key = 'Shortcuts'; Title = 'Créer les raccourcis'; On = ($shortcuts.Count -gt 0)
           Desc = ('{0} raccourci(s) vers les applications installées (Bureau ou dossier AdminRoot).' -f $shortcuts.Count) }
    )
    $Global:Cbc.RunAllSwitches = @{}
    $rows = @()
    foreach ($d in $defs) {
        $r = New-CbcSwitchRow -Title $d.Title -Description $d.Desc -Checked ([bool]$d.On)
        $Global:Cbc.RunAllSwitches[$d.Key] = $r.Switch
        $rows += $r.Row
    }
    $rows += New-CbcNote -Text 'Les drivers ne sont pas installés automatiquement : ils dépendent du matériel exact. Utilisez la page Drivers.' -Color '#F59E0B' -Icon 'IcoAlert'
    if ($Global:Cbc.Demo) { $rows += New-CbcNote -Text 'Mode démo : toutes les étapes seront simulées, rien ne sera modifié.' -Color '#A78BFA' -Icon 'IcoEye' }
    $intro = "Choisissez les étapes à exécuter. Chaque action est expliquée avant d'être lancée ; vous pourrez suivre la progression dans les logs."
    $profileLabel = Get-CbcActiveProfileLabel
    if ($profileLabel) { $intro = ('Profil PC : {0}. {1}' -f $profileLabel, $intro) }
    Show-CbcDialog -Title 'Assistant TOUT FAIRE' -Icon 'IcoSparkle' -Gradient 'AccentGradient' -Content $rows `
        -Message $intro -PrimaryText 'Lancer' -OnPrimary { Start-CbcRunAll }
}

function Start-CbcRunAll {
    $plan = @{}
    foreach ($k in @($Global:Cbc.RunAllSwitches.Keys)) { $plan[$k] = ($Global:Cbc.RunAllSwitches[$k].IsChecked -eq $true) }
    if (@($plan.Values | Where-Object { $_ }).Count -eq 0) { Show-CbcToast 'Aucune étape sélectionnée' 'warn'; return }
    # Profil PC choisi : noté dans les logs et dans le rapport PC
    $profileLabel = Get-CbcActiveProfileLabel
    if ($profileLabel -and ($plan.Apps -or $plan.Runtimes -or $plan.Tweaks)) { $Global:Cbc.ReportProfile = $profileLabel }
    $payload = @{
        ProfileName         = $profileLabel
        Roots               = @(Get-CbcStructureRoots)
        Links               = @($Global:Cbc.Catalogs.Structure.links)
        Apps                = @(Get-CbcSelectedApps)
        Runtimes            = @(Get-CbcSelectedRuntimes)
        Tweaks              = @(Get-CbcSelectedTweaks)
        AllTweaks           = @($Global:Cbc.Catalogs.Tweaks.tweaks)
        Shortcuts           = @(Get-CbcRunAllShortcuts)
        ShortcutDestination = (Get-CbcShortcutDestination)
    }
    # Carnet d'entretien : une ligne TOUT FAIRE + une par étape faite
    $stepKeys = @{ RestorePoint = 'restore'; Structure = 'structure'; Apps = 'apps'; Runtimes = 'runtimes'; Tweaks = 'tweaks'; Shortcuts = 'shortcuts' }
    $also = New-Object System.Collections.Generic.List[string]
    foreach ($k in @($plan.Keys)) { if ($plan[$k] -and $stepKeys.ContainsKey($k)) { [void]$also.Add($stepKeys[$k]) } }
    Start-CbcTask -Title 'TOUT FAIRE' -CarnetKey 'runall' -CarnetAlso $also.ToArray() -Script $Global:CbcScripts.RunAll -Arguments @{ Plan = $plan; Payload = $payload } -ShowLogs `
        -OnComplete { Update-CbcUndoButton; Update-CbcShortcutsDetection; Update-CbcAfterTweaks }
}

# ---------------------------------------------------------------------
#  Copier dans le presse-papiers
# ---------------------------------------------------------------------
function Copy-CbcText {
    param([string]$Text, [string]$Done = 'Copié dans le presse-papiers')
    try {
        [System.Windows.Clipboard]::SetText($Text)
        Show-CbcToast $Done
    }
    catch { Show-CbcToast 'Copie impossible' 'error' }
}

function Copy-CbcVisibleLogs {
    $lines = @()
    foreach ($item in $Global:Cbc.LogView) { $lines += ('[{0}] [{1}] {2}' -f $item.Time, $item.Level, $item.Message) }
    if ($lines.Count -eq 0) { Show-CbcToast 'Aucun log à copier' 'info'; return }
    Copy-CbcText -Text ($lines -join [Environment]::NewLine) -Done ('{0} ligne(s) copiée(s)' -f $lines.Count)
}

# ---------------------------------------------------------------------
#  Câblage des événements
# ---------------------------------------------------------------------
function Register-CbcEvents {
    $ui = $Global:Cbc.UI

    foreach ($p in $Global:Cbc.PageNames) {
        $ui[('Nav{0}' -f $p)].Add_Checked({ Show-CbcPage ($this.Name.Substring(3)) })
    }

    # Barre d'actions
    $ui.BtnScan.Add_Click({ Invoke-CbcScan })
    $ui.BtnApps.Add_Click({ Invoke-CbcInstallApps })
    $ui.BtnRuntimes.Add_Click({ Invoke-CbcInstallRuntimes })
    $ui.BtnOptimize.Add_Click({ Invoke-CbcApplyTweaks })
    $ui.BtnStructure.Add_Click({ Invoke-CbcCreateStructure })
    $ui.BtnShortcuts.Add_Click({ Invoke-CbcCreateShortcuts })
    $ui.BtnRestore.Add_Click({ Invoke-CbcRestorePoint })
    $ui.BtnReport.Add_Click({ Invoke-CbcHtmlReport })
    $ui.BtnRunAll.Add_Click({ Show-CbcRunAllDialog })
    $ui.BtnClearLogs.Add_Click({ Clear-CbcLogs; Show-CbcToast 'Logs vidés' 'info' })
    $ui.BtnStop.Add_Click({
        $Global:CbcSync.Cancel = $true
        $Global:Cbc.UI.BtnStop.IsEnabled = $false
        Write-CbcLog "Arrêt demandé : l'opération s'arrêtera après l'étape en cours" 'WARN'
    })

    # Accueil / Infos
    $ui.HomeRunAll.Add_Click({ Show-CbcRunAllDialog })
    $ui.HomeProfiles.Add_Click({ Show-CbcPage 'Profiles' })
    $ui.InfoRefresh.Add_Click({ Invoke-CbcScan })
    $ui.InfoReport.Add_Click({ Invoke-CbcHtmlReport })
    $ui.InfoCopy.Add_Click({
        if (-not $Global:Cbc.SystemInfo) { Show-CbcToast "L'analyse n'est pas encore terminée" 'warn'; return }
        Copy-CbcText -Text (Format-CbcSystemReport $Global:Cbc.SystemInfo) -Done 'Rapport PC copié dans le presse-papiers'
    })

    # Conseils et résumé du PC
    $ui.AdviceRefresh.Add_Click({ Invoke-CbcScan })
    $ui.CrashRefresh.Add_Click({ Invoke-CbcCrashScan })
    $ui.HardwareRefresh.Add_Click({ Invoke-CbcScan })
    $ui.CrashCopy.Add_Click({ Copy-CbcCrashSummary })
    $ui.AdviceCopy.Add_Click({ Copy-CbcPcSummary })
    $ui.AdviceReport.Add_Click({ Invoke-CbcHtmlReport })
    $ui.HomeSummaryAll.Add_Click({ Show-CbcPage 'Advice' })
    $ui.HomeSummaryCopy.Add_Click({ Copy-CbcPcSummary })
    $ui.HomeSummaryReport.Add_Click({ Invoke-CbcHtmlReport })
    $ui.HomeSummarySend.Add_Click({ Open-CbcSupportWithSummary })

    # Profils PC
    $ui.ProfilesSave.Add_Click({ Show-CbcSaveProfileDialog })
    $ui.ProfilesImport.Add_Click({ Import-CbcPcProfile })
    $ui.ProfilesOpenFolder.Add_Click({ Open-CbcProfilesFolder })

    # Applications
    $ui.AppsSearch.Add_TextChanged({
        # Une recherche porte sur toutes les catégories
        if ($Global:Cbc.UI.AppsSearch.Text.Trim() -and $Global:Cbc.AppsCategory -and $Global:Cbc.UI.AppsChips.Children.Count -gt 0) {
            $Global:Cbc.UI.AppsChips.Children[0].IsChecked = $true
        }
        Update-CbcAppsFilter
    })
    $ui.AppsSelectAll.Add_Click({ Set-CbcAppsChecked $true })
    $ui.AppsSelectNone.Add_Click({ Set-CbcAppsChecked $false })
    $ui.AppsInstall.Add_Click({ Invoke-CbcInstallApps })
    $ui.AppsUninstall.Add_Click({ Invoke-CbcUninstallApps })
    $ui.AppsUpgradeAll.Add_Click({ Invoke-CbcUpgradeAllApps })

    # Compatibilité
    $ui.RuntimesSelectAll.Add_Click({ foreach ($cb in $Global:Cbc.RuntimeChecks) { $cb.IsChecked = $true } })
    $ui.RuntimesSelectNone.Add_Click({ foreach ($cb in $Global:Cbc.RuntimeChecks) { $cb.IsChecked = $false } })
    $ui.RuntimesInstall.Add_Click({ Invoke-CbcInstallRuntimes })

    # Optimisation
    $ui.OptSelectAll.Add_Click({
        $list = $Global:Cbc.TweakByProfile[$Global:Cbc.CurrentProfile]
        $allChecked = (@($list | Where-Object { $_.IsChecked -ne $true }).Count -eq 0)
        foreach ($cb in $list) { $cb.IsChecked = (-not $allChecked) }
    })
    $ui.OptApply.Add_Click({ Invoke-CbcApplyTweaks })
    $ui.OptUndo.Add_Click({ Invoke-CbcUndoTweaks })
    $ui.OptPcApply.Add_Click({ Select-CbcOptPcConfig })
    $ui.OptPcSwitch.Add_Click({ Switch-CbcOptPcConfig })

    # Carnet d'entretien
    $ui.CarnetCopy.Add_Click({ Copy-CbcCarnet })
    $ui.CarnetClear.Add_Click({ Clear-CbcCarnetUi })

    # Drivers
    $ui.DriversWindowsUpdate.Add_Click({ Open-CbcUrl 'ms-settings:windowsupdate-optionalupdates' })

    # Outils
    $ui.ToolsAppRoot.Add_TextChanged({ Update-CbcToolsTrees })
    $ui.ToolsAdminRoot.Add_TextChanged({ Update-CbcToolsTrees })
    $ui.ToolsBrowseApp.Add_Click({ Select-CbcFolder $Global:Cbc.UI.ToolsAppRoot })
    $ui.ToolsBrowseAdmin.Add_Click({ Select-CbcFolder $Global:Cbc.UI.ToolsAdminRoot })
    $ui.ToolsSave.Add_Click({ Save-CbcUserPaths })
    $ui.ToolsReset.Add_Click({ Reset-CbcUserPaths })
    $ui.ToolsCreate.Add_Click({ Invoke-CbcCreateStructure })

    # Raccourcis
    $ui.ShortSelectAll.Add_Click({ foreach ($cb in $Global:Cbc.ShortcutChecks) { if ($cb.IsEnabled) { $cb.IsChecked = $true } } })
    $ui.ShortSelectNone.Add_Click({ foreach ($cb in $Global:Cbc.ShortcutChecks) { $cb.IsChecked = $false } })
    $ui.ShortCreate.Add_Click({ Invoke-CbcCreateShortcuts })
    $ui.ShortRefresh.Add_Click({ Update-CbcShortcutsDetection; Show-CbcToast 'Détection des applications mise à jour' 'info' })

    # Logs
    $ui.LogsOpen.Add_Click({ Open-CbcUrl $Global:Cbc.LogDir })
    $ui.LogsCopy.Add_Click({ Copy-CbcVisibleLogs })
    $ui.LogsClear.Add_Click({ Clear-CbcLogs })
    foreach ($lvl in @('INFO', 'WARN', 'ERROR', 'OK')) {
        $ui[('LogFilter{0}' -f $lvl)].Add_Click({
            $level = $this.Name.Substring(9)
            $Global:Cbc.LogFilters[$level] = ($this.IsChecked -eq $true)
            $Global:Cbc.LogView.Refresh()
        })
    }

    # Dialogue
    $ui.DialogPrimary.Add_Click({
        $callback = $Global:Cbc.DialogOnPrimary
        Hide-CbcDialog
        if ($callback) { & $callback }
    })
    $ui.DialogSecondary.Add_Click({
        $callback = $Global:Cbc.DialogOnSecondary
        Hide-CbcDialog
        if ($callback) { & $callback }
    })
    $Global:Cbc.Window.Add_PreviewKeyDown({
        param($sender, $e)
        # Animation de démarrage : n'importe quelle touche la passe
        if (Test-CbcSplashRunning) {
            Stop-CbcSplash
            $e.Handled = $true
        }
        # Guide de démarrage ouvert : Échap, flèches et Entrée le pilotent
        elseif ($Global:Cbc.UI.TutorialOverlay.Visibility -eq 'Visible' -and (Invoke-CbcTutorialKey -Key $e.Key)) {
            $e.Handled = $true
        }
        elseif ($e.Key -eq [System.Windows.Input.Key]::F1) {
            Show-CbcTutorial -Step 0
            $e.Handled = $true
        }
        elseif ($e.Key -eq [System.Windows.Input.Key]::Escape -and $Global:Cbc.UI.DialogOverlay.Visibility -eq 'Visible') {
            Hide-CbcDialog
            $e.Handled = $true
        }
        elseif ($e.Key -eq [System.Windows.Input.Key]::F11) {
            Set-CbcFullScreen (-not $Global:Cbc.IsFullScreen)
            $e.Handled = $true
        }
    })
}
