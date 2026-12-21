# =====================================================================
#  Click by Chris Tools - Mon matériel
#  Relevé détaillé (lecture seule) pour conseiller selon le modèle :
#  processeur (débloqué ou non, socket), carte mère (chipset), barrettes
#  de mémoire (canaux, vitesse réelle / prévue), cartes graphiques (mémoire
#  vidéo, Resizable BAR), écrans (fréquence réglée / maximale) et réglages
#  Windows utiles en jeu. Rien n'est modifié : les conseils et les
#  compatibilités sont dans config\materiel.json et l'interface.
# =====================================================================

# Modes d'affichage (fréquence actuelle et maximale) : API Windows EnumDisplaySettings
function Initialize-CbcDisplayApi {
    if ('CbcDisplayApi' -as [type]) { return $true }
    try {
        Add-Type -Language CSharp -ErrorAction Stop -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class CbcDisplayApi {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct DISPLAY_DEVICE {
        public int cb;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string DeviceName;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceString;
        public int StateFlags;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceID;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceKey;
    }
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct DEVMODE {
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName;
        public short dmSpecVersion; public short dmDriverVersion; public short dmSize; public short dmDriverExtra; public int dmFields;
        public int dmPositionX; public int dmPositionY; public int dmDisplayOrientation; public int dmDisplayFixedOutput;
        public short dmColor; public short dmDuplex; public short dmYResolution; public short dmTTOption; public short dmCollate;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
        public short dmLogPixels; public int dmBitsPerPel; public int dmPelsWidth; public int dmPelsHeight;
        public int dmDisplayFlags; public int dmDisplayFrequency;
        public int dmICMMethod; public int dmICMIntent; public int dmMediaType; public int dmDitherType;
        public int dmReserved1; public int dmReserved2; public int dmPanningWidth; public int dmPanningHeight;
    }
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern bool EnumDisplayDevices(string lpDevice, uint iDevNum, ref DISPLAY_DEVICE lpDisplayDevice, uint dwFlags);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern bool EnumDisplaySettings(string deviceName, int modeNum, ref DEVMODE devMode);

    // Une ligne par écran allumé : nom|carte|principal|largeur|hauteur|Hz|Hz max à cette résolution|largeur max|hauteur max
    public static string[] Describe() {
        List<string> lines = new List<string>();
        DISPLAY_DEVICE dev = new DISPLAY_DEVICE();
        dev.cb = Marshal.SizeOf(typeof(DISPLAY_DEVICE));
        for (uint i = 0; EnumDisplayDevices(null, i, ref dev, 0); i++) {
            if ((dev.StateFlags & 1) != 0) {
                DEVMODE cur = new DEVMODE();
                cur.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
                if (EnumDisplaySettings(dev.DeviceName, -1, ref cur)) {
                    int maxHz = cur.dmDisplayFrequency, maxW = cur.dmPelsWidth, maxH = cur.dmPelsHeight;
                    DEVMODE mode = new DEVMODE();
                    mode.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
                    for (int m = 0; EnumDisplaySettings(dev.DeviceName, m, ref mode); m++) {
                        if (mode.dmPelsWidth == cur.dmPelsWidth && mode.dmPelsHeight == cur.dmPelsHeight && mode.dmDisplayFrequency > maxHz) { maxHz = mode.dmDisplayFrequency; }
                        if ((long)mode.dmPelsWidth * mode.dmPelsHeight > (long)maxW * maxH) { maxW = mode.dmPelsWidth; maxH = mode.dmPelsHeight; }
                        mode = new DEVMODE();
                        mode.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
                    }
                    lines.Add(string.Join("|", new string[] { dev.DeviceName, dev.DeviceString, ((dev.StateFlags & 4) != 0) ? "1" : "0",
                        cur.dmPelsWidth.ToString(), cur.dmPelsHeight.ToString(), cur.dmDisplayFrequency.ToString(), maxHz.ToString(), maxW.ToString(), maxH.ToString() }));
                }
            }
            dev = new DISPLAY_DEVICE();
            dev.cb = Marshal.SizeOf(typeof(DISPLAY_DEVICE));
        }
        return lines.ToArray();
    }
}
'@
        return $true
    }
    catch {
        Write-CbcLog ('Écrans : relevé des fréquences impossible ({0})' -f $_.Exception.Message) 'WARN'
        return $false
    }
}

# Écrans allumés : définition et fréquence réglées, fréquence maximale possible
function Get-CbcDisplays {
    $list = New-Object System.Collections.ArrayList
    if (-not (Initialize-CbcDisplayApi)) { return $list.ToArray() }
    $lines = @()
    try { $lines = @([CbcDisplayApi]::Describe()) } catch { return $list.ToArray() }
    foreach ($line in $lines) {
        $p = ([string]$line).Split('|')
        if ($p.Count -lt 9) { continue }
        [void]$list.Add([pscustomobject]@{
                Device    = $p[0]
                Adapter   = $p[1]
                Primary   = ($p[2] -eq '1')
                Width     = [int]$p[3]
                Height    = [int]$p[4]
                Hz        = [int]$p[5]
                MaxHz     = [int]$p[6]
                MaxWidth  = [int]$p[7]
                MaxHeight = [int]$p[8]
            })
    }
    return @($list | Sort-Object { -not $_.Primary }, Device)
}

# Noms des écrans branchés (EDID), par exemple « VG24VQR »
function Get-CbcMonitorNames {
    $names = New-Object System.Collections.Generic.List[string]
    try {
        foreach ($m in @(Get-CimInstance -Namespace 'root/wmi' -ClassName WmiMonitorID -ErrorAction Stop)) {
            $chars = @($m.UserFriendlyName | Where-Object { $_ -gt 0 })
            $name = ''
            if ($chars.Count -gt 0) { $name = (-join ($chars | ForEach-Object { [char][int]$_ })).Trim() }
            if ($name) { [void]$names.Add($name) }
        }
    }
    catch { }
    return $names.ToArray()
}

# Vitesse prévue d'une barrette, d'après sa référence (ex. F4-3600C16, CMK16GX4M2B3200C16, KF436C17)
function Get-CbcRamRatedSpeed {
    param([string]$PartNumber)
    $part = ([string]$PartNumber).Trim().ToUpper()
    if (-not $part) { return 0 }
    $m = [regex]::Match($part, '^KF(4|5)(\d{2})')
    if ($m.Success) { return [int]$m.Groups[2].Value * 100 }
    $m = [regex]::Match($part, '^KVR(\d{2})')
    if ($m.Success) { return [int]$m.Groups[1].Value * 100 }
    foreach ($c in [regex]::Matches($part, '(?<!\d)(\d{4})(?!\d)')) {
        $v = [int]$c.Groups[1].Value
        if ($v -ge 2133 -and $v -le 9600) { return $v }
    }
    return 0
}

# Vitesse en MT/s : certains BIOS donnent la fréquence en MHz (la moitié de la vitesse réelle)
function ConvertTo-CbcMtps {
    param([int]$Value, [string]$Type, [int]$Reference = 0)
    if ($Value -le 0) { return 0 }
    $below = @{ DDR3 = 800; DDR4 = 1601; LPDDR4 = 2134; DDR5 = 3201; LPDDR5 = 3201 }
    if ($Type -and $below.ContainsKey($Type) -and $Value -lt [int]$below[$Type]) { return $Value * 2 }
    if ($Reference -gt 0 -and [Math]::Abs($Value * 2 - $Reference) -le 100) { return $Value * 2 }
    return $Value
}

# Fabricant d'une barrette : Windows donne parfois un code JEDEC (80AD000080AD = SK hynix)
function Get-CbcRamBrand {
    param([string]$Manufacturer)
    $m = ([string]$Manufacturer).Trim()
    if (-not $m -or $m -match '^(unknown|undefined|0+|not available)$') { return '' }
    if ($m -match '^[0-9A-Fa-f]{4,}$') {
        $codes = @{ '80AD' = 'SK hynix'; '80CE' = 'Samsung'; '802C' = 'Micron'; '859B' = 'Crucial'; '0198' = 'Kingston'; '8098' = 'Kingston'; '029E' = 'Corsair'; '829E' = 'Corsair'; '04CD' = 'G.Skill'; '84CD' = 'G.Skill'; '04CB' = 'ADATA'; '84CB' = 'ADATA'; '0443' = 'Ramaxel'; '8551' = 'Qimonda' }
        $key = $m.Substring(0, 4).ToUpper()
        if ($codes.ContainsKey($key)) { return $codes[$key] }
        return ''
    }
    return $m
}

# Cartes mères Intel qui bloquent la mémoire à la vitesse officielle du processeur (pas de profil XMP)
function Test-CbcRamLocked {
    param($Cpu, $Board)
    if ([string](Get-CbcProp $Cpu 'Vendor' '') -ne 'Intel') { return $false }
    $chip = ([string](Get-CbcProp $Board 'Chipset' '')) -replace '[EIM]$', ''
    if ($chip -match '^(H110|B150|H170|Q150|Q170|B250|H270|Q250|Q270|H310|B360|B365|H370|Q370|H410|B460|H470|Q470|H510|H610)$') { return $true }
    # Processeur de 10e génération sur B560 / H570 : mémoire bloquée aussi
    return ($chip -match '^(B560|H570)$' -and [int](Get-CbcProp $Cpu 'Gen' 0) -eq 10)
}

# Barrettes de mémoire, emplacements, canaux et vitesse
function Get-CbcRamDetails {
    $r = [ordered]@{ Sticks = @(); Slots = 0; Type = ''; FormFactor = ''; TotalGB = 0; Configured = 0; Rated = 0; Smbios = 0; SameChannel = $false; Mixed = $false; Soldered = $false }
    $sticks = @()
    try { $sticks = @(Get-CimInstance -ClassName Win32_PhysicalMemory -ErrorAction Stop) } catch { }
    try {
        $array = Get-CimInstance -ClassName Win32_PhysicalMemoryArray -ErrorAction Stop | Where-Object { [int]$_.Use -eq 3 } | Select-Object -First 1
        if ($array) { $r.Slots = [int]$array.MemoryDevices }
    }
    catch { }
    $list = New-Object System.Collections.ArrayList
    foreach ($s in $sticks) {
        $type = ''
        switch ([int]$s.SMBIOSMemoryType) {
            24 { $type = 'DDR3' }
            26 { $type = 'DDR4' }
            30 { $type = 'LPDDR4' }
            34 { $type = 'DDR5' }
            35 { $type = 'LPDDR5' }
        }
        $form = ''
        switch ([int]$s.FormFactor) {
            8 { $form = 'DIMM' }
            12 { $form = 'SO-DIMM' }
        }
        $locator = ('{0} {1}' -f $s.DeviceLocator, $s.BankLabel).Trim()
        $channel = ''
        $m = [regex]::Match($locator, '(?i)(?:channel|chan)\s*([A-D])\b')
        if (-not $m.Success) { $m = [regex]::Match($locator, '(?i)\bDIMM[_ ]?([A-D])\d') }
        if (-not $m.Success) { $m = [regex]::Match($locator, '(?i)\bDDR\d?_([A-D])\d') }
        if ($m.Success) { $channel = $m.Groups[1].Value.ToUpper() }
        $part = ([string]$s.PartNumber).Trim()
        $speed = ConvertTo-CbcMtps -Value ([int]$s.Speed) -Type $type
        $configured = ConvertTo-CbcMtps -Value ([int]$s.ConfiguredClockSpeed) -Type $type -Reference $speed
        [void]$list.Add([pscustomobject]@{
                SizeGB     = [Math]::Round([double]$s.Capacity / 1GB)
                Type       = $type
                FormFactor = $form
                Speed      = $speed
                Configured = $configured
                Rated      = (Get-CbcRamRatedSpeed $part)
                Brand      = (Get-CbcRamBrand ([string]$s.Manufacturer))
                Part       = $part
                Slot       = $locator
                Channel    = $channel
            })
    }
    $r.Sticks = $list.ToArray()
    if ($list.Count -gt 0) {
        $first = $list[0]
        $r.Type = [string]$first.Type
        $r.FormFactor = [string]$first.FormFactor
        $r.TotalGB = [int](($list | Measure-Object -Property SizeGB -Sum).Sum)
        $r.Configured = [int](($list | Measure-Object -Property Configured -Minimum).Minimum)
        $r.Smbios = [int](($list | Measure-Object -Property Speed -Maximum).Maximum)
        $r.Rated = [int](($list | Measure-Object -Property Rated -Minimum).Minimum)
        $channels = @($list | Where-Object { $_.Channel } | ForEach-Object { $_.Channel } | Select-Object -Unique)
        $r.SameChannel = ($list.Count -ge 2 -and @($list | Where-Object { $_.Channel }).Count -eq $list.Count -and $channels.Count -eq 1)
        $sizes = @($list | ForEach-Object { $_.SizeGB } | Select-Object -Unique)
        $parts = @($list | ForEach-Object { $_.Part } | Select-Object -Unique)
        $r.Mixed = ($sizes.Count -gt 1 -or $parts.Count -gt 1)
        # LPDDR : puces soudées à la carte mère (Windows les liste comme des barrettes)
        $r.Soldered = ([string]$r.Type -match '^LP')
    }
    if ($r.Slots -lt $list.Count) { $r.Slots = $list.Count }
    return [pscustomobject]$r
}

# Processeur : marque, génération, débloqué ou non, socket
function Get-CbcCpuDetails {
    $c = [ordered]@{ Name = ''; Vendor = ''; Cores = 0; Threads = 0; MaxMHz = 0; Socket = ''; Family = ''; Number = ''; Suffix = ''; Gen = 0; Unlocked = $false; Mobile = $false; X3D = $false }
    $cpu = $null
    try { $cpu = Get-CimInstance -ClassName Win32_Processor -ErrorAction Stop | Select-Object -First 1 } catch { }
    if (-not $cpu) { return [pscustomobject]$c }
    $name = ([string]$cpu.Name -replace '\s+', ' ').Trim()
    $c.Name = $name
    $c.Cores = [int]$cpu.NumberOfCores
    $c.Threads = [int]$cpu.NumberOfLogicalProcessors
    $c.MaxMHz = [int]$cpu.MaxClockSpeed
    $c.Socket = ([string]$cpu.SocketDesignation).Trim()
    if ($name -match 'Intel') { $c.Vendor = 'Intel' } elseif ($name -match 'AMD|Ryzen') { $c.Vendor = 'AMD' }
    $m = [regex]::Match($name, '(?i)\bi([3579])-(\d{4,5})([A-Z]{0,3}\d?)\b')
    if ($m.Success) {
        $c.Family = 'Core i{0}' -f $m.Groups[1].Value
        $c.Number = $m.Groups[2].Value
        $c.Suffix = $m.Groups[3].Value.ToUpper()
        # 5 chiffres (10400F, 13700K) ou portables 10e à 13e génération à 4 chiffres (1165G7, 1260P) : 2 premiers chiffres
        if ($c.Number.Length -eq 5 -or $c.Number.StartsWith('1')) { $c.Gen = [int]$c.Number.Substring(0, 2) } else { $c.Gen = [int]$c.Number.Substring(0, 1) }
        $c.Unlocked = ($c.Suffix -match 'K')
        $c.Mobile = ($c.Suffix -match '^(U|H|HK|HQ|HS|HX|P|Y|G\d)$')
    }
    $m = [regex]::Match($name, '(?i)Core\(?T?M?\)? Ultra (\d) (\d{3})([A-Z]{0,2})')
    if ($m.Success) {
        $c.Family = 'Core Ultra {0}' -f $m.Groups[1].Value
        $c.Number = $m.Groups[2].Value
        $c.Suffix = $m.Groups[3].Value.ToUpper()
        $c.Gen = 100 + [int]$c.Number.Substring(0, 1)
        $c.Unlocked = ($c.Suffix -match 'K')
        $c.Mobile = ($c.Suffix -match '^(U|H|V|HX)$')
    }
    $m = [regex]::Match($name, '(?i)Ryzen (?:AI )?(\d)(?: PRO)? (\d{3,5})([A-Z0-9]*)')
    if ($m.Success) {
        $c.Family = 'Ryzen {0}' -f $m.Groups[1].Value
        $c.Number = $m.Groups[2].Value
        $c.Suffix = $m.Groups[3].Value.ToUpper()
        $c.Gen = [int]$c.Number.Substring(0, 1)
        $c.X3D = ($c.Suffix -match 'X3D')
        $c.Mobile = ($c.Suffix -match '^(U|H|HS|HX|HX3D)$')
        $c.Unlocked = (-not $c.Mobile)
    }
    return [pscustomobject]$c
}

# Carte mère : fabricant, modèle et chipset (Z790, B550…)
function Get-CbcBoardDetails {
    $b = [ordered]@{ Manufacturer = ''; Product = ''; Chipset = ''; Oem = $false }
    try {
        $board = Get-CimInstance -ClassName Win32_BaseBoard -ErrorAction Stop | Select-Object -First 1
        if ($board) {
            $b.Manufacturer = ([string]$board.Manufacturer).Trim()
            $b.Product = ([string]$board.Product).Trim()
        }
    }
    catch { }
    $m = [regex]::Match($b.Product, '(?i)\b([ABHQXZ]\d{3}[EIM]?)\b')
    if ($m.Success) { $b.Chipset = $m.Groups[1].Value.ToUpper() }
    # PC de marque : carte mère maison, BIOS souvent simplifié
    $b.Oem = (-not $b.Chipset -and $b.Manufacturer -match '(?i)HP|Hewlett|Dell|Lenovo|Acer|ASUSTeK|Medion|Fujitsu|Microsoft|Packard')
    return [pscustomobject]$b
}

# Mémoire vidéo réelle (WMI s'arrête à 4 Go) : clé du pilote dans le registre
function Get-CbcGpuMemoryMap {
    $map = @{}
    $root = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
    foreach ($k in @(Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue)) {
        if ($k.PSChildName -notmatch '^\d{4}$') { continue }
        $p = Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction SilentlyContinue
        $desc = [string](Get-CbcProp $p 'DriverDesc' '')
        $size = Get-CbcProp $p 'HardwareInformation.qwMemorySize' $null
        if (-not $desc -or $null -eq $size) { continue }
        try { $map[$desc] = [Math]::Round([double]([uint64]$size) / 1GB) } catch { }
    }
    return $map
}

# NVIDIA : Resizable BAR et température, avec l'outil du pilote (nvidia-smi)
function Get-CbcNvidiaState {
    $r = @{ ReBar = 'unknown'; TempC = $null }
    $exe = Get-CbcSystemTool 'nvidia-smi.exe'
    if (-not (Test-Path -LiteralPath $exe)) {
        $exe = Join-Path $env:ProgramFiles 'NVIDIA Corporation\NVSMI\nvidia-smi.exe'
        if (-not (Test-Path -LiteralPath $exe)) { return $r }
    }
    try {
        $lines = @(& $exe -q -d MEMORY,TEMPERATURE 2>&1 | ForEach-Object { [string]$_ })
        $section = ''
        $fb = 0
        $bar = 0
        foreach ($line in $lines) {
            if ($line -match 'FB Memory Usage') { $section = 'fb'; continue }
            if ($line -match 'BAR1 Memory Usage') { $section = 'bar'; continue }
            $m = [regex]::Match($line, '^\s*Total\s*:\s*(\d+)\s*MiB')
            if ($m.Success) {
                if ($section -eq 'fb' -and $fb -eq 0) { $fb = [int]$m.Groups[1].Value }
                elseif ($section -eq 'bar' -and $bar -eq 0) { $bar = [int]$m.Groups[1].Value }
            }
            $t = [regex]::Match($line, '^\s*GPU Current Temp\s*:\s*(\d+)\s*C')
            if ($t.Success -and $null -eq $r.TempC) { $r.TempC = [int]$t.Groups[1].Value }
        }
        if ($fb -gt 0 -and $bar -gt 0) {
            if ($bar -ge $fb) { $r.ReBar = 'on' } else { $r.ReBar = 'off' }
        }
    }
    catch { }
    return $r
}

# Cartes graphiques (dédiée d'abord) avec mémoire vidéo et état NVIDIA
function Get-CbcGpuDetails {
    $memory = Get-CbcGpuMemoryMap
    $list = New-Object System.Collections.ArrayList
    $nvidia = $null
    foreach ($g in @(Get-CbcGpuInfo)) {
        if ([string]$g.Vendor -eq 'Microsoft') { continue }
        $vram = 0
        if ($memory.ContainsKey([string]$g.Name)) { $vram = [int]$memory[[string]$g.Name] }
        $rebar = 'unknown'
        $temp = $null
        if ([string]$g.Vendor -eq 'NVIDIA') {
            if (-not $nvidia) { $nvidia = Get-CbcNvidiaState }
            $rebar = [string]$nvidia.ReBar
            $temp = $nvidia.TempC
        }
        $integrated = ([string]$g.Name -match '(?i)UHD|Iris|HD Graphics|Radeon\(TM\) Graphics|Radeon Graphics|Vega \d+ Graphics|Radeon(\(TM\))? \d{3,4}[MS]\b|Intel\(R\) Graphics|Arc(\(TM\))? Graphics|Arc(\(TM\))? (\d{3}V|B3\d\d)\b')
        [void]$list.Add([pscustomobject]@{
                Name          = [string]$g.Name
                Vendor        = [string]$g.Vendor
                DriverVersion = [string]$g.DriverVersion
                DriverDate    = [string]$g.DriverDate
                VramGB        = $vram
                ReBar         = $rebar
                TempC         = $temp
                Integrated    = $integrated
                Laptop        = ([string]$g.Name -match '(?i)Laptop|Max-Q|Mobile')
            })
    }
    return @($list | Sort-Object { $_.Integrated })
}

# Réglages Windows utiles en jeu (lecture seule)
function Get-CbcGamingSettings {
    $s = [ordered]@{ Hags = 'unknown'; Vrr = 'unknown'; GameMode = 'on'; Hvci = 'unknown' }
    $gfx = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -ErrorAction SilentlyContinue
    $hw = Get-CbcProp $gfx 'HwSchMode' $null
    if ($null -ne $hw) {
        if ([int]$hw -eq 2) { $s.Hags = 'on' } else { $s.Hags = 'off' }
    }
    $dx = Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences' -ErrorAction SilentlyContinue
    $global = [string](Get-CbcProp $dx 'DirectXUserGlobalSettings' '')
    if ($global -match 'VRROptimizeEnable=1') { $s.Vrr = 'on' }
    elseif ($global -match 'VRROptimizeEnable=0') { $s.Vrr = 'off' }
    $bar = Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\GameBar' -ErrorAction SilentlyContinue
    $auto = Get-CbcProp $bar 'AutoGameModeEnabled' $null
    if ($null -ne $auto -and [int]$auto -eq 0) { $s.GameMode = 'off' }
    $hvci = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' -ErrorAction SilentlyContinue
    $enabled = Get-CbcProp $hvci 'Enabled' $null
    if ($null -ne $enabled) {
        if ([int]$enabled -eq 1) { $s.Hvci = 'on' } else { $s.Hvci = 'off' }
    }
    return [pscustomobject]$s
}

# Relevé complet (pendant l'analyse du PC)
function Get-CbcHardwareInfo {
    $displays = @()
    try { $displays = @(Get-CbcDisplays) } catch { }
    return [pscustomobject]@{
        Cpu      = (Get-CbcCpuDetails)
        Board    = (Get-CbcBoardDetails)
        Ram      = (Get-CbcRamDetails)
        Gpus     = @(Get-CbcGpuDetails)
        Displays = $displays
        Monitors = @(Get-CbcMonitorNames)
        Settings = (Get-CbcGamingSettings)
    }
}
