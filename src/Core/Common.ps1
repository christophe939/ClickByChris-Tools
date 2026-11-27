# =====================================================================
#  Click by Chris Tools - Fonctions communes
#  Chargé dans l'interface ET dans le fil de travail en arrière-plan.
#  Dépend de la variable partagée $CbcSync (hashtable synchronisée).
# =====================================================================

function Get-CbcPath {
    param([string]$Relative)
    return (Join-Path $CbcSync.Root $Relative)
}

function Read-CbcJson {
    param([Parameter(Mandatory = $true)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { throw "Fichier introuvable : $Path" }
    $raw = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
    return ($raw | ConvertFrom-Json)
}

function Save-CbcJson {
    param([Parameter(Mandatory = $true)]$Object, [Parameter(Mandatory = $true)][string]$Path)
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $json = $Object | ConvertTo-Json -Depth 10
    [System.IO.File]::WriteAllText($Path, $json, (New-Object System.Text.UTF8Encoding($false)))
}

# Lecture sûre d'une propriété optionnelle (objets JSON ou hashtables)
function Get-CbcProp {
    param($Object, [string]$Name, $Default = $null)
    if ($null -eq $Object) { return $Default }
    if ($Object -is [System.Collections.IDictionary]) {
        if ($Object.Contains($Name) -and $null -ne $Object[$Name]) { return $Object[$Name] }
        return $Default
    }
    $p = $Object.PSObject.Properties[$Name]
    if ($p -and $null -ne $p.Value) { return $p.Value }
    return $Default
}

# Remplace les jetons {Desktop}, {ProgramFiles}… et les %VARIABLES%
function Resolve-CbcPath {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return $Path }
    $map = @{
        '{Desktop}'         = [Environment]::GetFolderPath('Desktop')
        '{ProgramFiles}'    = $env:ProgramFiles
        '{ProgramFilesX86}' = ${env:ProgramFiles(x86)}
        '{LocalAppData}'    = $env:LOCALAPPDATA
        '{AppData}'         = $env:APPDATA
        '{ProgramData}'     = $env:ProgramData
        '{Programs}'        = [Environment]::GetFolderPath('Programs')
        '{CommonPrograms}'  = [Environment]::GetFolderPath('CommonPrograms')
        '{UserProfile}'     = $env:USERPROFILE
        '{SystemDrive}'     = $env:SystemDrive
    }
    $result = $Path
    foreach ($key in $map.Keys) {
        if ($map[$key]) { $result = $result.Replace($key, $map[$key]) }
    }
    return [Environment]::ExpandEnvironmentVariables($result)
}

function Test-CbcAdmin {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = New-Object Security.Principal.WindowsPrincipal($id)
        return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    }
    catch { return $false }
}

# Petite pause aléatoire pour simuler une action en mode démo
function Invoke-CbcDemoDelay {
    param([int]$Min = 250, [int]$Max = 900)
    Start-Sleep -Milliseconds (Get-Random -Minimum $Min -Maximum $Max)
}

function Test-CbcDemo {
    return [bool]$CbcSync.Demo
}

# Type du disque qui contient Windows (SSD / NVMe / HDD)
function Get-CbcSystemDiskType {
    $result = @{ IsSsd = $false; Media = ''; Bus = '' }
    try {
        $letter = $env:SystemDrive.TrimEnd(':')
        $part = Get-Partition -DriveLetter $letter -ErrorAction Stop
        $disk = Get-Disk -Number $part.DiskNumber -ErrorAction Stop
        $physical = Get-PhysicalDisk -ErrorAction Stop |
            Where-Object { [string]$_.DeviceId -eq [string]$disk.Number } |
            Select-Object -First 1
        $media = ''
        if ($physical) { $media = [string]$physical.MediaType }
        $bus = [string]$disk.BusType
        $result.Media = $media
        $result.Bus = $bus
        $result.IsSsd = (($media -eq 'SSD') -or ($bus -eq 'NVMe'))
    }
    catch { }
    return $result
}
