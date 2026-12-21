#Requires -Version 5.1
<#
    Click by Chris Tools - V2
    Préparer, optimiser et dépanner un PC Windows.

    Lancement normal  : Launch_ClickByChris.cmd  (droits administrateur)
    Mode démo         : Launch_Demo.cmd          (rien n'est modifié)

    Projet : https://github.com/christophe939/ClickByChris-Tools
#>
[CmdletBinding()]
param(
    [switch]$Demo
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$CbcRootPath = Split-Path -Parent $PSCommandPath

function Show-CbcFatalError {
    param([string]$Message)
    try {
        $logDir = Join-Path $CbcRootPath 'Logs'
        if (-not (Test-Path -LiteralPath $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
        $file = Join-Path $logDir ('crash_{0}.log' -f (Get-Date -Format 'yyyyMMdd_HHmmss'))
        Set-Content -LiteralPath $file -Value $Message -Encoding UTF8
        $Message = $Message + "`n`nDétails enregistrés dans : " + $file
    }
    catch { }
    try {
        Add-Type -AssemblyName PresentationFramework -ErrorAction Stop
        [void][System.Windows.MessageBox]::Show($Message, 'Click by Chris Tools', 'OK', 'Error')
    }
    catch {
        Write-Host $Message -ForegroundColor Red
        Read-Host 'Appuyez sur Entrée pour fermer'
    }
}

function Test-CbcStartAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($id)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# --- Relance : droits administrateur (mode normal) et mode STA (obligatoire pour WPF)
$relaunch = ''
if (-not $Demo -and -not (Test-CbcStartAdmin)) { $relaunch = 'admin' }
elseif ([System.Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') { $relaunch = 'sta' }

if ($relaunch) {
    $winPs = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-WindowStyle', 'Hidden', '-File', ('"{0}"' -f $PSCommandPath))
    if ($Demo) { $argList += '-Demo' }
    try {
        if ($relaunch -eq 'admin') {
            Start-Process -FilePath $winPs -ArgumentList $argList -Verb RunAs -WindowStyle Hidden | Out-Null
        }
        else {
            Start-Process -FilePath $winPs -ArgumentList $argList -WindowStyle Hidden | Out-Null
        }
    }
    catch {
        Show-CbcFatalError "Les droits administrateur sont nécessaires pour modifier le PC.`n`nPour découvrir l'interface sans rien modifier, lancez plutôt Launch_Demo.cmd."
    }
    exit
}

# --- Démarrage
try {
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Xaml
    Add-Type -AssemblyName System.Windows.Forms

    # État partagé entre l'interface et le fil de travail
    $Global:CbcSync = [hashtable]::Synchronized(@{
            Root         = $CbcRootPath
            Demo         = [bool]$Demo
            LogQueue     = New-Object 'System.Collections.Concurrent.ConcurrentQueue[object]'
            Results      = [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList))
            Data         = [hashtable]::Synchronized(@{})
            Busy         = $false
            Cancel       = $false
            Progress     = 0
            ProgressBase = 0
            ProgressSpan = 100
            ProgressText = ''
        })

    # État de l'interface
    $Global:Cbc = @{
        Root           = $CbcRootPath
        Demo           = [bool]$Demo
        UI             = @{}
        BrushCache     = @{}
        PageNames      = @('Welcome', 'Home', 'Info', 'Hardware', 'Advice', 'Carnet', 'Profiles', 'Apps', 'Runtimes', 'Optimize', 'Drivers', 'Troubleshoot', 'Crash', 'Tools', 'Shortcuts', 'Contact', 'Logs')
        ActionButtons  = @('BtnScan', 'BtnApps', 'BtnRuntimes', 'BtnOptimize', 'BtnStructure', 'BtnShortcuts', 'BtnRestore', 'BtnRunAll',
            'HomeRunAll', 'InfoRefresh', 'AppsInstall', 'AppsUninstall', 'AppsUpgradeAll', 'RuntimesInstall', 'OptApply', 'OptUndo', 'ToolsCreate', 'ShortCreate',
            'BtnReport', 'InfoReport', 'CrashRefresh', 'HardwareRefresh')
        AppChecks      = New-Object System.Collections.ArrayList
        RuntimeChecks  = New-Object System.Collections.ArrayList
        TweakChecks    = New-Object System.Collections.ArrayList
        ShortcutChecks = New-Object System.Collections.ArrayList
        FeatureChecks  = New-Object System.Collections.ArrayList
        SessionResults = New-Object System.Collections.ArrayList
        DynamicButtons = @{}
        LogFilters     = @{ INFO = $true; WARN = $true; ERROR = $true; OK = $true }
        LogCounts      = @{ INFO = 0; WARN = 0; ERROR = 0; OK = 0 }
        CurrentPage    = 'Home'
        SystemInfo     = $null
        IsLaptop       = $false
        Task           = $null
        IsFullScreen   = $false
        ChangingState  = $false
        HasChrome      = $false
    }
    # Le moteur utilise $CbcSync : on l'expose aussi sous ce nom dans l'interface
    $CbcSync = $Global:CbcSync

    # Chargement des modules (moteur + interface)
    $moduleFiles = @()
    $moduleFiles += @(Get-ChildItem -Path (Join-Path $CbcRootPath 'src\Core') -Filter '*.ps1' | Sort-Object Name)
    $moduleFiles += @(Get-ChildItem -Path (Join-Path $CbcRootPath 'src\Engine') -Filter '*.ps1' | Sort-Object Name)
    $moduleFiles += @(Get-ChildItem -Path (Join-Path $CbcRootPath 'src\UI') -Filter '*.ps1' | Sort-Object Name)
    foreach ($file in $moduleFiles) { . $file.FullName }

    $ErrorActionPreference = 'Continue'
    Start-CbcApplication
}
catch {
    Show-CbcFatalError ("Erreur au démarrage de Click by Chris Tools :`n`n{0}`n`n{1}" -f $_.Exception.Message, $_.ScriptStackTrace)
}
