# =====================================================================
#  Click by Chris Tools - Analyse du PC (lecture seule)
# =====================================================================

function Get-CbcActivationStatus {
    try {
        $filter = "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL"
        $lic = Get-CimInstance -ClassName SoftwareLicensingProduct -Filter $filter -ErrorAction Stop | Select-Object -First 1
        if (-not $lic) { return 'Inconnu' }
        switch ([int]$lic.LicenseStatus) {
            0 { return 'Non activé' }
            1 { return 'Activé' }
            2 { return 'Période de grâce' }
            3 { return 'Période de grâce' }
            4 { return 'Non authentique' }
            5 { return 'Notification' }
            6 { return 'Période de grâce prolongée' }
            default { return 'Inconnu' }
        }
    }
    catch { return 'Inconnu' }
}

# PC portable ou fixe : d'abord le type de boîtier déclaré par le fabricant,
# puis la présence d'une batterie si le boîtier n'est pas reconnu
# (une batterie d'onduleur ne fait donc pas passer un PC fixe pour un portable).
function Test-CbcLaptop {
    $laptopTypes = @(8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32)
    $desktopTypes = @(3, 4, 5, 6, 7, 13, 15, 16, 17, 23, 24, 34, 35, 36)
    try {
        foreach ($enclosure in @(Get-CimInstance -ClassName Win32_SystemEnclosure -ErrorAction Stop)) {
            foreach ($type in @($enclosure.ChassisTypes)) {
                if ($laptopTypes -contains [int]$type) { return $true }
                if ($desktopTypes -contains [int]$type) { return $false }
            }
        }
    }
    catch { }
    $battery = @()
    try { $battery = @(Get-CimInstance -ClassName Win32_Battery -ErrorAction Stop) } catch { }
    return ($battery.Count -gt 0)
}

function Get-CbcSystemInfo {
    $cs = $null; $os = $null; $cpu = $null; $bios = $null; $cv = $null
    try { $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop } catch { }
    try { $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop } catch { }
    try { $cpu = Get-CimInstance -ClassName Win32_Processor -ErrorAction Stop | Select-Object -First 1 } catch { }
    try { $bios = Get-CimInstance -ClassName Win32_BIOS -ErrorAction Stop } catch { }
    try { $cv = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop } catch { }

    $info = [ordered]@{}
    $info.ComputerName = $env:COMPUTERNAME
    $info.UserName = $env:USERNAME

    # Processeur
    $info.Cpu = 'Inconnu'
    $info.CpuDetail = ''
    if ($cpu) {
        $info.Cpu = ([string]$cpu.Name -replace '\s+', ' ').Trim()
        $info.CpuDetail = '{0} cœurs / {1} threads' -f $cpu.NumberOfCores, $cpu.NumberOfLogicalProcessors
    }

    # Carte graphique (la carte dédiée en priorité)
    $gpus = @(Get-CbcGpuInfo)
    $info.Gpus = $gpus
    $info.Gpu = 'Inconnue'
    $info.GpuDetail = ''
    if ($gpus.Count -gt 0) {
        $info.Gpu = $gpus[0].Name
        if ($gpus[0].DriverVersion) {
            $info.GpuDetail = 'Pilote {0}' -f $gpus[0].DriverVersion
            if ($gpus[0].DriverDate) { $info.GpuDetail += ' du {0}' -f $gpus[0].DriverDate }
        }
    }

    # Mémoire
    $mem = @()
    try { $mem = @(Get-CimInstance -ClassName Win32_PhysicalMemory -ErrorAction Stop) } catch { }
    $totalBytes = 0
    foreach ($m in $mem) { $totalBytes += [double]$m.Capacity }
    if ($totalBytes -le 0 -and $cs) { $totalBytes = [double]$cs.TotalPhysicalMemory }
    $ramType = ''
    $speed = 0
    if ($mem.Count -gt 0) {
        switch ([int]$mem[0].SMBIOSMemoryType) {
            20 { $ramType = 'DDR' }
            21 { $ramType = 'DDR2' }
            24 { $ramType = 'DDR3' }
            26 { $ramType = 'DDR4' }
            29 { $ramType = 'LPDDR3' }
            30 { $ramType = 'LPDDR4' }
            34 { $ramType = 'DDR5' }
            35 { $ramType = 'LPDDR5' }
        }
        $speed = [int]$mem[0].ConfiguredClockSpeed
        if ($speed -le 0) { $speed = [int]$mem[0].Speed }
    }
    $info.Ram = ('{0} Go {1}' -f [Math]::Round($totalBytes / 1GB), $ramType).Trim()
    $info.RamDetail = ''
    if ($mem.Count -gt 0) {
        $info.RamDetail = '{0} barrette(s)' -f $mem.Count
        if ($speed -gt 0) { $info.RamDetail += ' · {0} MT/s' -f $speed }
    }

    # Windows
    $info.OsName = 'Windows'
    if ($os) { $info.OsName = ([string]$os.Caption -replace '^Microsoft\s+', '').Trim() }
    $display = ''
    $build = ''
    if ($cv) {
        $display = [string](Get-CbcProp $cv 'DisplayVersion' (Get-CbcProp $cv 'ReleaseId' ''))
        $build = '{0}.{1}' -f (Get-CbcProp $cv 'CurrentBuild' ''), (Get-CbcProp $cv 'UBR' 0)
    }
    elseif ($os) { $build = [string]$os.BuildNumber }
    if ($display) { $info.OsVersion = '{0} (Build {1})' -f $display, $build }
    else { $info.OsVersion = 'Build {0}' -f $build }
    $info.OsDisplayVersion = $display
    $info.OsBuild = $build

    $arch = $env:PROCESSOR_ARCHITEW6432
    if (-not $arch) { $arch = $env:PROCESSOR_ARCHITECTURE }
    switch ($arch) {
        'AMD64' { $info.Architecture = 'x64 (64 bits)' }
        'ARM64' { $info.Architecture = 'ARM64' }
        'x86'   { $info.Architecture = 'x86 (32 bits)' }
        default { $info.Architecture = [string]$arch }
    }

    # Fabricant / modèle (carte mère si PC monté)
    $manufacturer = ''
    $model = ''
    if ($cs) { $manufacturer = [string]$cs.Manufacturer; $model = [string]$cs.Model }
    if ($manufacturer -match 'To Be Filled|System manufacturer|Default string|O\.E\.M') {
        try {
            $board = Get-CimInstance -ClassName Win32_BaseBoard -ErrorAction Stop
            $manufacturer = [string]$board.Manufacturer
            $model = [string]$board.Product
        }
        catch { }
    }
    $info.Manufacturer = $manufacturer.Trim()
    $info.Model = $model.Trim()
    $info.Bios = ''
    if ($bios) {
        $info.Bios = [string]$bios.SMBIOSBIOSVersion
        if ($bios.ReleaseDate) { try { $info.Bios += ' ({0})' -f ([datetime]$bios.ReleaseDate).ToString('dd/MM/yyyy') } catch { } }
    }

    # Disque système
    $info.Storage = 'Inconnu'
    $info.StorageDetail = ''
    try {
        $ld = Get-CimInstance -ClassName Win32_LogicalDisk -Filter ("DeviceID='{0}'" -f $env:SystemDrive) -ErrorAction Stop
        if ($ld) {
            $info.Storage = '{0} Go libres sur {1} Go' -f [Math]::Round($ld.FreeSpace / 1GB), [Math]::Round($ld.Size / 1GB)
        }
    }
    catch { }
    $disk = Get-CbcSystemDiskType
    $info.SystemDiskIsSsd = $disk.IsSsd
    $kind = @()
    if ($disk.Media -and $disk.Media -ne 'Unspecified') { $kind += $disk.Media }
    if ($disk.Bus) { $kind += $disk.Bus }
    $info.StorageDetail = ('{0} · {1}' -f $env:SystemDrive, ($kind -join ' ')).Trim(' ', '·')

    # Divers
    $info.Uptime = ''
    if ($os -and $os.LastBootUpTime) {
        $span = (Get-Date) - $os.LastBootUpTime
        $info.Uptime = '{0} j {1} h {2} min' -f $span.Days, $span.Hours, $span.Minutes
    }
    $info.Activation = Get-CbcActivationStatus
    $info.IsLaptop = Test-CbcLaptop
    if ($info.IsLaptop) { $info.PcType = 'PC portable' } else { $info.PcType = 'PC fixe' }

    return [pscustomobject]$info
}

# Version texte (pour « Copier le rapport »)
function Format-CbcSystemReport {
    param($Info)
    if (-not $Info) { return '' }
    $lines = @(
        'Click by Chris Tools - Rapport PC'
        ('Date          : {0}' -f (Get-Date -Format 'dd/MM/yyyy HH:mm'))
        ('Nom du PC     : {0}' -f $Info.ComputerName)
        ('Fabricant     : {0} {1}' -f $Info.Manufacturer, $Info.Model)
        ('Type de PC    : {0}' -f $Info.PcType)
        ('Processeur    : {0} ({1})' -f $Info.Cpu, $Info.CpuDetail)
        ('Carte graph.  : {0} {1}' -f $Info.Gpu, $Info.GpuDetail)
        ('Mémoire       : {0} {1}' -f $Info.Ram, $Info.RamDetail)
        ('Système       : {0} - {1} - {2}' -f $Info.OsName, $Info.OsVersion, $Info.Architecture)
        ('Stockage      : {0} ({1})' -f $Info.Storage, $Info.StorageDetail)
        ('Activation    : {0}' -f $Info.Activation)
        ('BIOS          : {0}' -f $Info.Bios)
        ('Allumé depuis : {0}' -f $Info.Uptime)
    )
    return ($lines -join [Environment]::NewLine)
}
