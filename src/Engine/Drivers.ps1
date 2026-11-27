# =====================================================================
#  Click by Chris Tools - Détection des cartes graphiques et du fabricant
# =====================================================================

function Get-CbcGpuInfo {
    $list = @()
    $controllers = @()
    try { $controllers = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction Stop) } catch { }
    foreach ($c in $controllers) {
        $pnp = [string]$c.PNPDeviceID
        $name = [string]$c.Name
        $vendor = 'Autre'
        if ($pnp -match 'VEN_10DE') { $vendor = 'NVIDIA' }
        elseif ($pnp -match 'VEN_1002|VEN_1022') { $vendor = 'AMD' }
        elseif ($pnp -match 'VEN_8086') { $vendor = 'Intel' }
        elseif ($pnp -match 'VEN_1414') { $vendor = 'Microsoft' }
        elseif ($name -match 'NVIDIA|GeForce|Quadro') { $vendor = 'NVIDIA' }
        elseif ($name -match 'AMD|Radeon') { $vendor = 'AMD' }
        elseif ($name -match 'Intel') { $vendor = 'Intel' }

        $priority = 9
        if ($vendor -eq 'NVIDIA') { $priority = 1 }
        elseif ($vendor -eq 'AMD') { $priority = 2 }
        elseif ($vendor -eq 'Intel') { $priority = 3 }

        $date = ''
        if ($c.DriverDate) { try { $date = ([datetime]$c.DriverDate).ToString('dd/MM/yyyy') } catch { } }

        $list += [pscustomobject]@{
            Name          = $name.Trim()
            Vendor        = $vendor
            DriverVersion = [string]$c.DriverVersion
            DriverDate    = $date
            Priority      = $priority
        }
    }
    return @($list | Sort-Object Priority)
}

# Page support du fabricant (ou recherche Google en dernier recours)
function Get-CbcOemSupportUrl {
    param([string]$Manufacturer, [string]$Model, $Map)
    foreach ($m in @($Map)) {
        if ($Manufacturer -match $m.match) { return [string]$m.url }
    }
    $query = ('{0} {1} pilotes' -f $Manufacturer, $Model).Trim()
    if (-not $query -or $query -eq 'pilotes') { $query = 'pilotes PC Windows' }
    return ('https://www.google.com/search?q={0}' -f [uri]::EscapeDataString($query))
}
