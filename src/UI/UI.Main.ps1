# =====================================================================
#  Click by Chris Tools - Chargement de la fenêtre et démarrage
# =====================================================================

function Get-CbcText {
    param([string]$Path)
    return [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
}

# Assemble MainWindow.xaml + Theme.xaml + Pages\*.xaml puis charge la fenêtre
function Import-CbcWindow {
    $uiDir = Join-Path $Global:Cbc.Root 'src\UI'
    $xaml = Get-CbcText (Join-Path $uiDir 'MainWindow.xaml')
    $xaml = $xaml.Replace('<!--THEME-->', (Get-CbcText (Join-Path $uiDir 'Theme.xaml')))
    foreach ($page in $Global:Cbc.PageNames) {
        $file = Join-Path $uiDir ('Pages\{0}.xaml' -f $page)
        $xaml = $xaml.Replace(('<!--PAGE:{0}-->' -f $page), (Get-CbcText $file))
    }
    $doc = New-Object System.Xml.XmlDocument
    $doc.LoadXml($xaml)
    $reader = New-Object System.Xml.XmlNodeReader($doc)
    try {
        $window = [System.Windows.Markup.XamlReader]::Load($reader)
    }
    catch {
        $debugFile = Join-Path $Global:Cbc.Root 'Logs\interface_assemblee.xaml'
        try { [System.IO.File]::WriteAllText($debugFile, $xaml, [System.Text.Encoding]::UTF8) } catch { }
        $inner = $_.Exception
        while ($inner.InnerException) { $inner = $inner.InnerException }
        throw ("Erreur dans l'interface (XAML) : {0}`n`nDétail : {1}`n`nFichier assemblé : {2}" -f $_.Exception.Message, $inner.Message, $debugFile)
    }

    # Récupère tous les éléments nommés (x:Name) dans $Global:Cbc.UI
    $ns = New-Object System.Xml.XmlNamespaceManager($doc.NameTable)
    $ns.AddNamespace('x', 'http://schemas.microsoft.com/winfx/2006/xaml')
    foreach ($node in $doc.SelectNodes('//*[@x:Name]', $ns)) {
        $name = $node.GetAttribute('Name', 'http://schemas.microsoft.com/winfx/2006/xaml')
        $element = $window.FindName($name)
        if ($element) { $Global:Cbc.UI[$name] = $element }
    }
    return $window
}

# Cadre de fenêtre personnalisé (barre du haut déplaçable, bords redimensionnables)
function Set-CbcWindowChrome {
    param([double]$ResizeBorder = 6)
    $chrome = New-Object System.Windows.Shell.WindowChrome
    $chrome.CaptionHeight = 38
    $chrome.ResizeBorderThickness = New-Object System.Windows.Thickness($ResizeBorder)
    $chrome.GlassFrameThickness = New-Object System.Windows.Thickness(0)
    $chrome.CornerRadius = New-Object System.Windows.CornerRadius(0)
    $chrome.UseAeroCaptionButtons = $false
    [System.Windows.Shell.WindowChrome]::SetWindowChrome($Global:Cbc.Window, $chrome)
}

# Fenêtre sans bordure Windows (comme les maquettes), avec repli automatique
function Initialize-CbcChrome {
    $win = $Global:Cbc.Window
    $ui = $Global:Cbc.UI
    $Global:Cbc.HasChrome = $false
    try {
        $win.WindowStyle = 'None'
        Set-CbcWindowChrome -ResizeBorder 6
        foreach ($b in @($ui.BtnMin, $ui.BtnMax, $ui.BtnClose, $ui.NavWelcome)) {
            [System.Windows.Shell.WindowChrome]::SetIsHitTestVisibleInChrome($b, $true)
        }
        $Global:Cbc.HasChrome = $true
        $ui.CaptionButtons.Visibility = 'Visible'
        $ui.BtnMin.Add_Click({ $Global:Cbc.Window.WindowState = 'Minimized' })
        $ui.BtnMax.Add_Click({ Set-CbcFullScreen (-not $Global:Cbc.IsFullScreen) })
        $ui.BtnClose.Add_Click({ $Global:Cbc.Window.Close() })
    }
    catch {
        $win.WindowStyle = 'SingleBorderWindow'
        $ui.CaptionButtons.Visibility = 'Collapsed'
    }
    $win.Add_StateChanged({ Update-CbcWindowState })
}

# Plein écran : la fenêtre couvre tout l'écran, barre des tâches comprise.
# Windows agrandit une fenêtre sans bordure ni cadre redimensionnable sur tout
# le moniteur ; en mode fenêtré, elle redevient redimensionnable.
function Set-CbcFullScreen {
    param([bool]$Enabled)
    $win = $Global:Cbc.Window
    $Global:Cbc.ChangingState = $true
    try {
        $Global:Cbc.IsFullScreen = $Enabled
        $win.WindowState = 'Normal'
        if ($Global:Cbc.HasChrome) {
            if ($Enabled) {
                Set-CbcWindowChrome -ResizeBorder 0
                $win.ResizeMode = 'CanMinimize'
            }
            else {
                $win.ResizeMode = 'CanResize'
                Set-CbcWindowChrome -ResizeBorder 6
            }
        }
        if ($Enabled) { $win.WindowState = 'Maximized' }
    }
    catch { Write-CbcLog ('Changement de mode d''affichage impossible : {0}' -f $_.Exception.Message) 'WARN' }
    finally { $Global:Cbc.ChangingState = $false }
    Update-CbcWindowState
}

function Update-CbcWindowState {
    $win = $Global:Cbc.Window
    $ui = $Global:Cbc.UI
    if (-not $Global:Cbc.ChangingState) {
        # Agrandie ou restaurée par Windows (double-clic sur la barre du haut, Win+Haut, Win+Bas…)
        $state = [string]$win.WindowState
        if ($state -eq 'Maximized' -and -not $Global:Cbc.IsFullScreen) {
            [void]$win.Dispatcher.BeginInvoke([Action]{ Set-CbcFullScreen $true })
        }
        elseif ($state -eq 'Normal' -and $Global:Cbc.IsFullScreen) {
            [void]$win.Dispatcher.BeginInvoke([Action]{ Set-CbcFullScreen $false })
        }
    }
    if ($Global:Cbc.IsFullScreen) {
        $ui.MaxIcon.Tag = Get-CbcResource 'IcoRestoreWin'
        $ui.BtnMax.ToolTip = 'Mode fenêtré (F11)'
    }
    else {
        $ui.MaxIcon.Tag = Get-CbcResource 'IcoMaximize'
        $ui.BtnMax.ToolTip = 'Plein écran (F11)'
    }
    # Une fenêtre redimensionnable agrandie déborde de quelques pixels de l'écran
    $margin = 0
    if ($win.WindowState -eq 'Maximized' -and $win.ResizeMode -eq 'CanResize') { $margin = 7 }
    $ui.RootGrid.Margin = New-Object System.Windows.Thickness($margin)
}

function Set-CbcImage {
    param($ImageControl, [string]$Path)
    if (-not $ImageControl -or -not (Test-Path -LiteralPath $Path)) { return }
    try {
        $bmp = New-Object System.Windows.Media.Imaging.BitmapImage
        $bmp.BeginInit()
        $bmp.UriSource = New-Object System.Uri($Path)
        $bmp.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        $bmp.EndInit()
        $bmp.Freeze()
        $ImageControl.Source = $bmp
    }
    catch { }
}

function Import-CbcConfiguration {
    $cfg = Join-Path $Global:Cbc.Root 'config'
    $Global:Cbc.Settings = Read-CbcJson (Join-Path $cfg 'settings.json')
    $Global:Cbc.Catalogs = @{
        Apps      = Read-CbcJson (Join-Path $cfg 'apps.json')
        Runtimes  = Read-CbcJson (Join-Path $cfg 'runtimes.json')
        Tweaks    = Read-CbcJson (Join-Path $cfg 'tweaks.json')
        Structure = Read-CbcJson (Join-Path $cfg 'structure.json')
        Shortcuts = Read-CbcJson (Join-Path $cfg 'shortcuts.json')
        Drivers   = Read-CbcJson (Join-Path $cfg 'drivers.json')
        Troubleshoot = Read-CbcJson (Join-Path $cfg 'troubleshoot.json')
        Profiles  = Read-CbcJson (Join-Path $cfg 'profiles.json')
        Advice    = Read-CbcJson (Join-Path $cfg 'conseils.json')
        Crash     = Read-CbcJson (Join-Path $cfg 'plantages.json')
        Hardware  = Read-CbcJson (Join-Path $cfg 'materiel.json')
        Guide     = Read-CbcJson (Join-Path $cfg 'guide.json')
    }
    $Global:Cbc.Paths = @{
        AppRoot   = [string]$Global:Cbc.Settings.paths.AppRoot
        AdminRoot = [string]$Global:Cbc.Settings.paths.AdminRoot
    }
    # Réglages personnels : chemins (page Outils > Sauvegarder) et choix des statistiques anonymes
    $Global:Cbc.StatsConsent = $null
    $userFile = Join-Path $cfg 'settings.user.json'
    if (Test-Path -LiteralPath $userFile) {
        try {
            $user = Read-CbcJson $userFile
            $userPaths = Get-CbcProp $user 'paths' $null
            $appRoot = [string](Get-CbcProp $userPaths 'AppRoot' '')
            $adminRoot = [string](Get-CbcProp $userPaths 'AdminRoot' '')
            if ($appRoot) { $Global:Cbc.Paths.AppRoot = $appRoot }
            if ($adminRoot) { $Global:Cbc.Paths.AdminRoot = $adminRoot }
            $stats = Get-CbcProp (Get-CbcProp $user 'privacy' $null) 'stats' $null
            if ($null -ne $stats) { $Global:Cbc.StatsConsent = [bool]$stats }
        }
        catch { }
    }
}

function Start-CbcApplication {
    Import-CbcConfiguration
    $window = Import-CbcWindow
    $Global:Cbc.Window = $window
    $ui = $Global:Cbc.UI

    # Taille adaptée à l'écran
    $area = [System.Windows.SystemParameters]::WorkArea
    if ($window.Width -gt $area.Width * 0.95) { $window.Width = [Math]::Floor($area.Width * 0.95) }
    if ($window.Height -gt $area.Height * 0.95) { $window.Height = [Math]::Floor($area.Height * 0.95) }
    if ($window.MinWidth -gt $window.Width) { $window.MinWidth = $window.Width }
    if ($window.MinHeight -gt $window.Height) { $window.MinHeight = $window.Height }

    # Une erreur dans un bouton ne doit jamais fermer l'application
    $window.Dispatcher.Add_UnhandledException({
        param($sender, $e)
        try { Write-CbcLog ('Erreur dans l''interface : {0}' -f $e.Exception.Message) 'ERROR' } catch { }
        $e.Handled = $true
    })

    Initialize-CbcChrome
    # Plein écran au démarrage (réglable : config\settings.json > window > startFullScreen)
    $startFull = Get-CbcProp (Get-CbcProp $Global:Cbc.Settings 'window' $null) 'startFullScreen' $true
    if (@('false', '0', 'non', 'no') -notcontains ([string]$startFull).Trim()) { Set-CbcFullScreen $true }
    else { Update-CbcWindowState }
    $logo = Join-Path $Global:Cbc.Root 'assets\logo.png'
    $icon = Join-Path $Global:Cbc.Root 'assets\icon.png'
    if (-not (Test-Path -LiteralPath $icon)) { $icon = $logo }
    Set-CbcImage $ui.LogoImage $icon
    Set-CbcImage $ui.ContactLogo $logo
    try { $window.Icon = [System.Windows.Media.Imaging.BitmapFrame]::Create((New-Object System.Uri($icon))) } catch { }

    $version = [string]$Global:Cbc.Settings.app.version
    $ui.VersionText.Text = ('Version {0}' -f $version)
    $ui.CopyrightText.Text = ('© {0} ClickByChris' -f $Global:Cbc.Settings.app.year)
    $window.Title = 'Click by Chris Tools'
    if ($Global:Cbc.Demo) {
        $ui.DemoBadge.Visibility = 'Visible'
        $ui.HomeDemoBanner.Visibility = 'Visible'
        $window.Title = 'Click by Chris Tools - Mode démo'
    }

    Initialize-CbcLogs
    Initialize-CbcHomePage
    Update-CbcInfoCards
    Initialize-CbcAppsPage
    Initialize-CbcRuntimesPage
    Initialize-CbcOptimizePage
    Initialize-CbcDriversPage
    Initialize-CbcTroubleshootPage
    Initialize-CbcCrashPage
    Initialize-CbcToolsPage
    Initialize-CbcShortcutsPage
    Initialize-CbcProfilesPage
    Initialize-CbcAdvicePage
    Initialize-CbcHardwarePage
    Initialize-CbcCarnetPage
    Initialize-CbcContactPage
    Initialize-CbcWelcomePage
    Initialize-CbcSplash
    Initialize-CbcGuide
    Register-CbcEvents
    Initialize-CbcRunspace
    Start-CbcPump
    Show-CbcPage 'Welcome'

    Write-CbcLog ('Click by Chris Tools {0} démarré' -f $version)
    if ($Global:Cbc.Demo) { Write-CbcLog 'Mode démo : les actions sont simulées, rien ne sera modifié sur ce PC' 'WARN' }
    Write-CbcLog ('PowerShell {0} - administrateur : {1}' -f $PSVersionTable.PSVersion, (Test-CbcAdmin))

    $window.Add_ContentRendered({
        Hide-CbcConsole
        # Animation de démarrage « Le yin et le yang » (avec son bruitage), puis l'onglet Click by Chris Tools
        Start-CbcSplash
        # L'analyse du PC tourne pendant l'animation ; ses résultats s'affichent à la fin
        Invoke-CbcScan
        # Premier lancement : guide de démarrage, après l'animation (ensuite : « Revoir le guide » ou F1)
        Start-CbcTutorialLater
    })
    $window.Add_Closing({
        param($sender, $e)
        if ($Global:CbcSync.Busy) {
            $answer = [System.Windows.MessageBox]::Show($Global:Cbc.Window,
                "Une opération est en cours. Voulez-vous vraiment quitter ?`n`nElle sera interrompue après l'étape en cours.",
                'Click by Chris Tools', 'YesNo', 'Warning')
            if ($answer -ne 'Yes') { $e.Cancel = $true; return }
            $Global:CbcSync.Cancel = $true
        }
    })

    [void]$window.ShowDialog()

    # Nettoyage
    try { $Global:Cbc.PumpTimer.Stop() } catch { }
    if ($Global:Cbc.Task) { try { $Global:Cbc.Task.PS.Stop() } catch { } }
    try { $Global:Cbc.Runspace.Close() } catch { }
}

# Masque la console PowerShell une fois l'interface affichée,
# sauf si elle est partagée avec un terminal déjà ouvert (lancement manuel, Launch_Debug.cmd)
function Hide-CbcConsole {
    try {
        if (-not ('CbcInterop.Native' -as [type])) {
            Add-Type -Name 'Native' -Namespace 'CbcInterop' -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern System.IntPtr GetConsoleWindow();
[DllImport("kernel32.dll")] public static extern uint GetConsoleProcessList(uint[] processList, uint processCount);
[DllImport("user32.dll")] public static extern bool ShowWindow(System.IntPtr hWnd, int nCmdShow);
'@ -ErrorAction Stop
        }
        $processIds = New-Object 'uint32[]' 16
        $attached = [CbcInterop.Native]::GetConsoleProcessList($processIds, [uint32]$processIds.Length)
        if ($attached -gt 1) { return }
        $handle = [CbcInterop.Native]::GetConsoleWindow()
        if ($handle -ne [System.IntPtr]::Zero) { [void][CbcInterop.Native]::ShowWindow($handle, 0) }
    }
    catch { }
}
