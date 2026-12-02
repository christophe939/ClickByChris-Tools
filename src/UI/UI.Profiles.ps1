# =====================================================================
#  Click by Chris Tools - Profils PC
#  Un profil coche d'un coup les applications, les composants de
#  compatibilité et les optimisations adaptés à un usage (PC gamer,
#  bureautique…). Il ne contient que des identifiants du catalogue :
#  il ne peut rien installer ni exécuter d'autre que ce que proposent
#  déjà les pages.
#  - profils prêts à l'emploi : config\profiles.json
#  - profils personnels : un fichier .json par profil dans
#    Documents\Click by Chris\Profils (dossier Profils de l'outil en
#    mode démo, comme les rapports)
# =====================================================================

# ---------- Fichiers ----------
function Get-CbcProfilesDir {
    $dir = Join-Path $Global:Cbc.Root 'Profils'
    if (-not $Global:Cbc.Demo) {
        $docs = [Environment]::GetFolderPath('MyDocuments')
        if ($docs) { $dir = Join-Path $docs 'Click by Chris\Profils' }
    }
    return $dir
}

# Identifiant d'un composant de compatibilité (clé « key » de runtimes.json)
function Get-CbcRuntimeKey {
    param($Item)
    return [string](Get-CbcProp $Item 'key' '')
}

function Get-CbcSelectedRuntimeKeys {
    $keys = New-Object System.Collections.Generic.List[string]
    foreach ($item in @(Get-CbcSelectedRuntimes)) {
        $k = Get-CbcRuntimeKey $item
        if ($k) { [void]$keys.Add($k) }
    }
    return $keys.ToArray()
}

# Nom de fichier sans caractères interdits par Windows
function Get-CbcSafeFileName {
    param([string]$Name)
    $safe = ($Name -replace '[\\/:*?"<>|\x00-\x1F]+', ' ') -replace '\s{2,}', ' '
    $safe = $safe.Trim().Trim('.').Trim()
    if ($safe.Length -gt 60) { $safe = $safe.Substring(0, 60).Trim() }
    if (-not $safe) { $safe = 'Profil' }
    if ($safe -match '^(CON|PRN|AUX|NUL|COM\d|LPT\d)$') { $safe = 'Profil {0}' -f $safe }
    return $safe
}

function Get-CbcUserProfilePath {
    param([string]$Name, [switch]$KeepBoth)
    $dir = Get-CbcProfilesDir
    $base = Get-CbcSafeFileName $Name
    $path = Join-Path $dir ('{0}.json' -f $base)
    if ($KeepBoth) {
        $n = 2
        while ((Test-Path -LiteralPath $path) -and $n -lt 100) {
            $path = Join-Path $dir ('{0} ({1}).json' -f $base, $n)
            $n++
        }
    }
    return $path
}

# « 1 application », « 3 applications »
function Format-CbcCount {
    param([int]$Count, [string]$Singular, [string]$Plural)
    if ($Count -gt 1) { return ('{0} {1}' -f $Count, $Plural) }
    return ('{0} {1}' -f $Count, $Singular)
}

# « 6 applications · 11 composants · 8 réglages »
function Format-CbcProfileCounts {
    param([int]$Apps, [int]$Runtimes, [int]$Tweaks)
    $parts = @(
        (Format-CbcCount $Apps 'application' 'applications'),
        (Format-CbcCount $Runtimes 'composant' 'composants'),
        (Format-CbcCount $Tweaks 'réglage' 'réglages')
    )
    return ($parts -join ' · ')
}

# Les premiers éléments d'une liste, puis « … et N autres »
function Join-CbcShortList {
    param([object[]]$Items, [int]$Max = 10)
    $all = @($Items | Where-Object { $_ })
    $text = (@($all | Select-Object -First $Max) -join ', ')
    if ($all.Count -gt $Max) { $text = ('{0}… et {1} autre(s)' -f $text, ($all.Count - $Max)) }
    return $text
}

# ---------- Lecture et contrôle d'un profil ----------
# Profil normalisé (hashtable) à partir du catalogue, d'un fichier .json ou de la sélection.
# Seuls des identifiants courts sont gardés : un profil ne peut que cocher des cases.
function ConvertTo-CbcPcProfile {
    param($Data, [string]$Source = 'user', [string]$File = '')
    if ($null -eq $Data -or $Data -is [string] -or $Data -is [array] -or $Data -is [ValueType]) { return $null }
    $name = (([string](Get-CbcProp $Data 'name' '')) -replace '[\x00-\x1F]+', ' ').Trim()
    if (-not $name) { return $null }
    if ($name.Length -gt 60) { $name = $name.Substring(0, 60).Trim() }
    $desc = (([string](Get-CbcProp $Data 'description' '')) -replace '[\x00-\x1F]+', ' ').Trim()
    if ($desc.Length -gt 240) { $desc = $desc.Substring(0, 240).Trim() }
    $lists = @{}
    foreach ($key in @('apps', 'runtimes', 'tweaks')) {
        $values = New-Object System.Collections.Generic.List[string]
        foreach ($v in @(Get-CbcProp $Data $key @())) {
            if ($v -isnot [string]) { continue }
            $text = $v.Trim()
            if ($text -and $text.Length -le 120 -and $values.Count -lt 400 -and -not $values.Contains($text)) { [void]$values.Add($text) }
        }
        $lists[$key] = $values.ToArray()
    }
    $total = $lists['apps'].Count + $lists['runtimes'].Count + $lists['tweaks'].Count
    if ($total -eq 0) { return $null }
    $icon = [string](Get-CbcProp $Data 'icon' '')
    if ($icon -notmatch '^Ico\w+$' -or -not (Get-CbcResource $icon)) { $icon = 'IcoLayers' }
    $gradient = [string](Get-CbcProp $Data 'gradient' '')
    if ($gradient -notmatch '^(Grad\w+|AccentGradient)$' -or -not (Get-CbcResource $gradient)) { $gradient = 'AccentGradient' }
    $id = [string](Get-CbcProp $Data 'id' $name)
    if ($File) { $id = [System.IO.Path]::GetFileName($File) }
    return @{
        Id          = ('{0}:{1}' -f $Source, $id)
        Name        = $name
        Description = $desc
        Icon        = $icon
        Gradient    = $gradient
        Apps        = $lists['apps']
        Runtimes    = $lists['runtimes']
        Tweaks      = $lists['tweaks']
        Source      = $Source
        File        = $File
    }
}

# Contenu du fichier .json d'un profil (export, enregistrement)
function ConvertTo-CbcProfileFileData {
    param([hashtable]$PcProfile)
    return [ordered]@{
        format        = 'ClickByChris-Profil'
        formatVersion = 1
        name          = [string]$PcProfile.Name
        description   = [string]$PcProfile.Description
        tool          = ('{0} {1}' -f $Global:Cbc.Settings.app.name, $Global:Cbc.Settings.app.version)
        created       = (Get-Date).ToString('s')
        apps          = @($PcProfile.Apps)
        runtimes      = @($PcProfile.Runtimes)
        tweaks        = @($PcProfile.Tweaks)
    }
}

function Get-CbcBuiltInProfiles {
    $list = New-Object System.Collections.ArrayList
    foreach ($entry in @(Get-CbcProp $Global:Cbc.Catalogs.Profiles 'profiles' @())) {
        $p = ConvertTo-CbcPcProfile -Data $entry -Source 'builtin'
        if ($p) { [void]$list.Add($p) }
    }
    return $list.ToArray()
}

function Get-CbcUserProfiles {
    $list = New-Object System.Collections.ArrayList
    $dir = Get-CbcProfilesDir
    if (-not (Test-Path -LiteralPath $dir)) { return $list.ToArray() }
    $files = @(Get-ChildItem -LiteralPath $dir -Filter '*.json' -File -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -First 100)
    foreach ($f in $files) {
        try {
            if ($f.Length -gt 262144) { throw 'fichier trop gros' }
            $p = ConvertTo-CbcPcProfile -Data (Read-CbcJson $f.FullName) -Source 'user' -File $f.FullName
            if ($p) { [void]$list.Add($p) }
            else { Write-CbcLog ('Profil ignoré (contenu non reconnu) : {0}' -f $f.Name) 'WARN' }
        }
        catch { Write-CbcLog ('Profil illisible ignoré : {0} ({1})' -f $f.Name, $_.Exception.Message) 'WARN' }
    }
    return $list.ToArray()
}

# Noms lisibles des éléments d'un profil (et ceux qui n'existent pas dans cette version)
function Get-CbcProfileItemNames {
    param([hashtable]$PcProfile)
    $res = @{
        Apps       = New-Object System.Collections.ArrayList
        Runtimes   = New-Object System.Collections.ArrayList
        Tweaks     = New-Object System.Collections.ArrayList
        Unknown    = New-Object System.Collections.ArrayList
        LaptopWarn = New-Object System.Collections.ArrayList
    }
    foreach ($id in @($PcProfile.Apps)) {
        if ($Global:Cbc.AppNames.ContainsKey($id)) { [void]$res.Apps.Add([string]$Global:Cbc.AppNames[$id]) }
        else { [void]$res.Unknown.Add($id) }
    }
    $map = @{}
    foreach ($cb in $Global:Cbc.RuntimeChecks) {
        $k = Get-CbcRuntimeKey $cb.Tag
        if ($k) { $map[$k] = [string]$cb.Tag.name }
    }
    foreach ($k in @($PcProfile.Runtimes)) {
        if ($map.ContainsKey($k)) { [void]$res.Runtimes.Add($map[$k]) } else { [void]$res.Unknown.Add($k) }
    }
    $tweakMap = @{}
    foreach ($cb in $Global:Cbc.TweakChecks) { $tweakMap[[string]$cb.Tag.id] = $cb.Tag }
    foreach ($t in @($PcProfile.Tweaks)) {
        if (-not $tweakMap.ContainsKey($t)) { [void]$res.Unknown.Add($t); continue }
        $tweak = $tweakMap[$t]
        [void]$res.Tweaks.Add([string]$tweak.name)
        if (Get-CbcProp $tweak 'laptopWarning' $false) { [void]$res.LaptopWarn.Add([string]$tweak.name) }
    }
    return $res
}

function Get-CbcProfileCountText {
    param([hashtable]$PcProfile)
    $nApps = @($PcProfile.Apps).Count
    $nRuntimes = @($PcProfile.Runtimes).Count
    $nTweaks = @($PcProfile.Tweaks).Count
    return (Format-CbcProfileCounts -Apps $nApps -Runtimes $nRuntimes -Tweaks $nTweaks)
}

# Les premières applications du profil, pour la carte
function Get-CbcProfilePreview {
    param([hashtable]$PcProfile)
    $names = New-Object System.Collections.Generic.List[string]
    foreach ($id in @($PcProfile.Apps)) {
        if ($Global:Cbc.AppNames.ContainsKey($id)) { [void]$names.Add([string]$Global:Cbc.AppNames[$id]) }
        if ($names.Count -ge 4) { break }
    }
    if ($names.Count -eq 0) { return '' }
    $text = $names -join ', '
    if (@($PcProfile.Apps).Count -gt $names.Count) { $text = $text + '…' }
    return $text
}

# ---------- Sélection ----------
# Empreinte de la sélection actuelle : sert à savoir si elle a changé depuis le choix du profil
function Get-CbcSelectionSignature {
    $apps = @(Get-CbcSelectedApps | ForEach-Object { ([string]$_.id).ToLowerInvariant() } | Sort-Object)
    $runtimes = @(Get-CbcSelectedRuntimeKeys | Sort-Object)
    $tweaks = @(Get-CbcSelectedTweaks | ForEach-Object { [string]$_.id } | Sort-Object)
    return ('{0}|{1}|{2}' -f ($apps -join ','), ($runtimes -join ','), ($tweaks -join ','))
}

# Nom du profil choisi pour les logs et le rapport (« personnalisé » si la sélection a changé depuis)
function Get-CbcActiveProfileLabel {
    $active = $Global:Cbc.ActiveProfile
    if (-not $active) { return '' }
    if ((Get-CbcSelectionSignature) -eq [string]$active.Signature) { return [string]$active.Name }
    return ('{0} (personnalisé)' -f $active.Name)
}

# Coche les éléments du profil : la sélection précédente est remplacée.
# Sur un PC portable, les réglages déconseillés sur portable restent décochés.
function Set-CbcProfileSelection {
    param([hashtable]$PcProfile)
    $res = @{
        Apps          = New-Object System.Collections.ArrayList
        Runtimes      = New-Object System.Collections.ArrayList
        Tweaks        = New-Object System.Collections.ArrayList
        Unknown       = New-Object System.Collections.ArrayList
        LaptopSkipped = New-Object System.Collections.ArrayList
    }

    # Applications (identifiant winget ou Microsoft Store)
    $wanted = @{}
    foreach ($id in @($PcProfile.Apps)) { $wanted[$id] = $false }
    $Global:Cbc.SuspendAppsCount = $true
    try {
        foreach ($cb in $Global:Cbc.AppChecks) {
            $appId = [string]$cb.Tag.id
            $on = $wanted.ContainsKey($appId)
            if ($on) { $wanted[$appId] = $true; [void]$res.Apps.Add([string]$cb.Tag.name) }
            $cb.IsChecked = $on
        }
    }
    finally { $Global:Cbc.SuspendAppsCount = $false }
    foreach ($id in @($wanted.Keys)) { if (-not $wanted[$id]) { [void]$res.Unknown.Add($id) } }
    Update-CbcAppsCount

    # Composants de compatibilité
    $wanted = @{}
    foreach ($k in @($PcProfile.Runtimes)) { $wanted[$k] = $false }
    foreach ($cb in $Global:Cbc.RuntimeChecks) {
        $key = Get-CbcRuntimeKey $cb.Tag
        $on = [bool]($key -and $wanted.ContainsKey($key))
        if ($on) { $wanted[$key] = $true; [void]$res.Runtimes.Add([string]$cb.Tag.name) }
        $cb.IsChecked = $on
    }
    foreach ($k in @($wanted.Keys)) { if (-not $wanted[$k]) { [void]$res.Unknown.Add($k) } }

    # Optimisations
    $wanted = @{}
    foreach ($t in @($PcProfile.Tweaks)) { $wanted[$t] = $false }
    foreach ($cb in $Global:Cbc.TweakChecks) {
        $tweakId = [string]$cb.Tag.id
        $on = $wanted.ContainsKey($tweakId)
        if ($on) {
            $wanted[$tweakId] = $true
            if ($Global:Cbc.IsLaptop -and (Get-CbcProp $cb.Tag 'laptopWarning' $false)) {
                [void]$res.LaptopSkipped.Add([string]$cb.Tag.name)
                $on = $false
            }
            else { [void]$res.Tweaks.Add([string]$cb.Tag.name) }
        }
        $cb.IsChecked = $on
    }
    foreach ($t in @($wanted.Keys)) { if (-not $wanted[$t]) { [void]$res.Unknown.Add($t) } }
    Update-CbcOptCount
    return $res
}

# ---------- Page ----------
function Initialize-CbcProfilesPage {
    $Global:Cbc.ActiveProfile = $null
    $Global:Cbc.PendingProfile = $null
    $Global:Cbc.ReportProfile = ''
    $Global:Cbc.AppNames = @{}
    foreach ($cb in $Global:Cbc.AppChecks) { $Global:Cbc.AppNames[[string]$cb.Tag.id] = [string]$cb.Tag.name }
    $Global:Cbc.BuiltInProfiles = @(Get-CbcBuiltInProfiles)
    $Global:Cbc.UserProfiles = @()
    Update-CbcProfilesPage -Reload
}

function Update-CbcProfilesPage {
    param([switch]$Reload)
    $ui = $Global:Cbc.UI
    if ($Reload) { $Global:Cbc.UserProfiles = @(Get-CbcUserProfiles) }
    $activeId = ''
    if ($Global:Cbc.ActiveProfile) { $activeId = [string]$Global:Cbc.ActiveProfile.Id }

    $ui.ProfilesBuiltIn.Children.Clear()
    foreach ($p in @($Global:Cbc.BuiltInProfiles)) {
        [void]$ui.ProfilesBuiltIn.Children.Add((New-CbcProfileCard -PcProfile $p -IsActive ([string]$p.Id -eq $activeId)))
    }
    $ui.ProfilesUser.Children.Clear()
    $userCount = @($Global:Cbc.UserProfiles).Count
    foreach ($p in @($Global:Cbc.UserProfiles)) {
        [void]$ui.ProfilesUser.Children.Add((New-CbcProfileCard -PcProfile $p -IsActive ([string]$p.Id -eq $activeId)))
    }
    if ($userCount -gt 0) {
        $ui.ProfilesUser.Visibility = 'Visible'
        $ui.ProfilesUserEmpty.Visibility = 'Collapsed'
    }
    else {
        $ui.ProfilesUser.Visibility = 'Collapsed'
        $ui.ProfilesUserEmpty.Visibility = 'Visible'
    }
    $dir = Get-CbcProfilesDir
    $ui.ProfilesFolderText.Text = ('Enregistrés sur ce PC dans : {0}' -f $dir)
    $ui.ProfilesFolderText.ToolTip = $dir
    $builtInCount = @($Global:Cbc.BuiltInProfiles).Count
    $builtInText = Format-CbcCount $builtInCount 'profil prêt à l''emploi' 'profils prêts à l''emploi'
    $userText = Format-CbcCount $userCount 'profil personnel' 'profils personnels'
    $ui.ProfilesSubtitle.Text = ('Préparez un PC en un clic selon son usage ({0} · {1})' -f $builtInText, $userText)
    Update-CbcProfilesActive
}

function Update-CbcProfilesActive {
    $label = Get-CbcActiveProfileLabel
    if ($label) { $Global:Cbc.UI.ProfilesActive.Text = ('Profil choisi : {0}' -f $label) }
    else { $Global:Cbc.UI.ProfilesActive.Text = 'Aucun profil choisi pour l''instant : la sélection vient des cases cochées dans les pages.' }
}

# Carte d'un profil : icône, nom, description, contenu et boutons
function New-CbcProfileCard {
    param([hashtable]$PcProfile, [bool]$IsActive = $false)
    $border = New-Object System.Windows.Controls.Border
    $border.CornerRadius = New-Object System.Windows.CornerRadius(16)
    $border.BorderThickness = New-Object System.Windows.Thickness(1)
    $border.Padding = New-CbcThickness 18 16 18 16
    $border.Margin = New-CbcThickness 0 0 16 16
    if ($IsActive) {
        $border.Background = Get-CbcBrush '#1A8B5CF6'
        $border.BorderBrush = Get-CbcBrush '#B38B5CF6'
    }
    else {
        $border.Background = Get-CbcResource 'CardBg'
        $border.BorderBrush = Get-CbcResource 'CardBorder'
    }
    $dock = New-Object System.Windows.Controls.DockPanel
    $dock.LastChildFill = $true

    # Boutons en bas : alignés d'une carte à l'autre
    $buttons = New-Object System.Windows.Controls.WrapPanel
    $buttons.Margin = New-CbcThickness 0 14 0 0
    [System.Windows.Controls.DockPanel]::SetDock($buttons, [System.Windows.Controls.Dock]::Bottom)
    $choose = New-CbcButton -Text 'Choisir' -Style 'PillButton' -Icon 'IcoCheck' -IconSize 13
    $choose.Tag = $PcProfile
    $choose.ToolTip = 'Coche les éléments de ce profil dans les pages'
    $choose.Add_Click({ Select-CbcPcProfile $this.Tag })
    [void]$buttons.Children.Add($choose)
    $details = New-CbcButton -Text 'Détails' -Style 'LinkButton' -Icon 'IcoEye' -IconSize 14
    $details.Tag = $PcProfile
    $details.Margin = New-CbcThickness 16 0 0 0
    $details.ToolTip = 'Voir tout le contenu du profil'
    $details.Add_Click({ Show-CbcProfileDetails $this.Tag })
    [void]$buttons.Children.Add($details)
    $export = New-CbcButton -Text 'Exporter' -Style 'LinkButton' -Icon 'IcoDownload' -IconSize 14
    $export.Tag = $PcProfile
    $export.Margin = New-CbcThickness 14 0 0 0
    $export.ToolTip = 'Enregistrer ce profil dans un fichier .json, pour le garder ou le partager'
    $export.Add_Click({ Export-CbcPcProfile $this.Tag })
    [void]$buttons.Children.Add($export)
    if ([string]$PcProfile.Source -eq 'user') {
        $delete = New-CbcButton -Text 'Supprimer' -Style 'LinkButton' -Icon 'IcoTrash' -IconSize 14
        $delete.Tag = $PcProfile
        $delete.Margin = New-CbcThickness 14 0 0 0
        $delete.Foreground = Get-CbcBrush '#F87171'
        $delete.ToolTip = 'Supprimer ce profil de ce PC'
        $delete.Add_Click({ Remove-CbcPcProfile $this.Tag })
        [void]$buttons.Children.Add($delete)
    }
    [void]$dock.Children.Add($buttons)

    # Icône + textes
    $grid = New-Object System.Windows.Controls.Grid
    $c0 = New-Object System.Windows.Controls.ColumnDefinition
    $c0.Width = [System.Windows.GridLength]::Auto
    $c1 = New-Object System.Windows.Controls.ColumnDefinition
    [void]$grid.ColumnDefinitions.Add($c0)
    [void]$grid.ColumnDefinitions.Add($c1)
    $tile = New-CbcIconTile -Icon ([string]$PcProfile.Icon) -Gradient ([string]$PcProfile.Gradient) -Size 46 -IconSize 22 -Radius 13
    $tile.VerticalAlignment = 'Top'
    [void]$grid.Children.Add($tile)
    $info = New-Object System.Windows.Controls.StackPanel
    $info.Margin = New-CbcThickness 14 0 0 0
    [System.Windows.Controls.Grid]::SetColumn($info, 1)
    $titleRow = New-Object System.Windows.Controls.WrapPanel
    [void]$titleRow.Children.Add((New-CbcText -Text ([string]$PcProfile.Name) -Size 15.5 -Weight 'Bold'))
    if ($IsActive) { [void]$titleRow.Children.Add((New-CbcBadge -Text 'Choisi' -Color '#A78BFA')) }
    [void]$info.Children.Add($titleRow)
    $descText = [string]$PcProfile.Description
    if (-not $descText) { $descText = 'Profil personnel' }
    $desc = New-CbcText -Text $descText -Size 12.5 -Foreground '#A1A1AA' -Wrap
    $desc.Margin = New-CbcThickness 0 5 0 0
    [void]$info.Children.Add($desc)
    $meta = New-CbcText -Text (Get-CbcProfileCountText $PcProfile) -Size 12 -Weight 'SemiBold' -Foreground '#C4B5FD' -Wrap
    $meta.Margin = New-CbcThickness 0 10 0 0
    [void]$info.Children.Add($meta)
    $preview = Get-CbcProfilePreview $PcProfile
    if ($preview) {
        $previewText = New-CbcText -Text $preview -Size 12 -Foreground '#8E8E9A' -Wrap
        $previewText.Margin = New-CbcThickness 0 3 0 0
        [void]$info.Children.Add($previewText)
    }
    [void]$grid.Children.Add($info)
    [void]$dock.Children.Add($grid)
    $border.Child = $dock
    return $border
}

# Bloc « titre + éléments » pour les dialogues
function New-CbcProfileList {
    param([string]$Title, [object[]]$Items = @())
    $sp = New-Object System.Windows.Controls.StackPanel
    $sp.Margin = New-CbcThickness 0 0 0 14
    [void]$sp.Children.Add((New-CbcText -Text $Title -Size 13.5 -Weight 'SemiBold'))
    $all = @($Items | Where-Object { $_ })
    if ($all.Count -gt 0) {
        $list = New-CbcText -Text ($all -join '  ·  ') -Size 12.5 -Foreground '#A1A1AA' -Wrap
        $list.Margin = New-CbcThickness 0 4 0 0
        $list.LineHeight = 19
        [void]$sp.Children.Add($list)
    }
    return $sp
}

# ---------- Actions ----------
function Select-CbcPcProfile {
    param([hashtable]$PcProfile)
    if (-not $PcProfile) { return }
    $res = Set-CbcProfileSelection -PcProfile $PcProfile
    $Global:Cbc.ActiveProfile = @{ Id = [string]$PcProfile.Id; Name = [string]$PcProfile.Name; Signature = (Get-CbcSelectionSignature) }
    Update-CbcProfilesPage
    $nApps = $res.Apps.Count
    $nRuntimes = $res.Runtimes.Count
    $nTweaks = $res.Tweaks.Count
    $counts = Format-CbcProfileCounts -Apps $nApps -Runtimes $nRuntimes -Tweaks $nTweaks
    Write-CbcLog ('Profil PC choisi : {0} ({1})' -f $PcProfile.Name, $counts) 'OK'
    $content = @(
        (New-CbcProfileList -Title (Format-CbcCount $nApps 'application cochée' 'applications cochées') -Items @($res.Apps)),
        (New-CbcProfileList -Title (Format-CbcCount $nRuntimes 'composant de compatibilité' 'composants de compatibilité') -Items @($res.Runtimes)),
        (New-CbcProfileList -Title (Format-CbcCount $nTweaks 'optimisation' 'optimisations') -Items @($res.Tweaks))
    )
    if ($res.LaptopSkipped.Count -gt 0) {
        $content += New-CbcNote -Text ('PC portable : « {0} » n''a pas été coché, car déconseillé sur portable.' -f ($res.LaptopSkipped -join ' », « ')) -Color '#F472B6' -Icon 'IcoInfo'
    }
    if ($res.Unknown.Count -gt 0) {
        $content += New-CbcNote -Text ('Éléments absents de cette version de l''outil, ignorés : {0}' -f (Join-CbcShortList -Items @($res.Unknown))) -Color '#F59E0B' -Icon 'IcoAlert'
    }
    $msg = 'Les cases sont cochées dans les pages Applications, Compatibilité et Optimisation (la sélection précédente est remplacée). Vous pouvez les vérifier, ou lancer TOUT FAIRE maintenant.'
    Show-CbcDialog -Title ('Profil « {0} » choisi' -f $PcProfile.Name) -Message $msg -Icon ([string]$PcProfile.Icon) -Gradient ([string]$PcProfile.Gradient) `
        -Content $content -PrimaryText 'Lancer TOUT FAIRE' -OnPrimary { Show-CbcRunAllDialog } -SecondaryText 'Fermer'
}

function Show-CbcProfileDetails {
    param([hashtable]$PcProfile)
    if (-not $PcProfile) { return }
    $Global:Cbc.PendingProfile = $PcProfile
    $names = Get-CbcProfileItemNames -PcProfile $PcProfile
    $content = @(
        (New-CbcProfileList -Title (Format-CbcCount $names.Apps.Count 'application' 'applications') -Items @($names.Apps)),
        (New-CbcProfileList -Title (Format-CbcCount $names.Runtimes.Count 'composant de compatibilité' 'composants de compatibilité') -Items @($names.Runtimes)),
        (New-CbcProfileList -Title (Format-CbcCount $names.Tweaks.Count 'optimisation' 'optimisations') -Items @($names.Tweaks))
    )
    if ($Global:Cbc.IsLaptop -and $names.LaptopWarn.Count -gt 0) {
        $content += New-CbcNote -Text ('Sur ce PC portable, « {0} » ne sera pas coché (déconseillé sur portable).' -f ($names.LaptopWarn -join ' », « ')) -Color '#F472B6' -Icon 'IcoInfo'
    }
    if ($names.Unknown.Count -gt 0) {
        $content += New-CbcNote -Text ('Éléments absents de cette version de l''outil, ils seront ignorés : {0}' -f (Join-CbcShortList -Items @($names.Unknown))) -Color '#F59E0B' -Icon 'IcoAlert'
    }
    $msg = [string]$PcProfile.Description
    if (-not $msg) { $msg = 'Profil personnel.' }
    Show-CbcDialog -Title ([string]$PcProfile.Name) -Message $msg -Icon ([string]$PcProfile.Icon) -Gradient ([string]$PcProfile.Gradient) `
        -Content $content -PrimaryText 'Choisir ce profil' -OnPrimary { Select-CbcPcProfile $Global:Cbc.PendingProfile } -SecondaryText 'Fermer'
}

function Show-CbcSaveProfileDialog {
    param([string]$Name = '', [string]$Description = '')
    $apps = @(Get-CbcSelectedApps)
    $runtimes = @(Get-CbcSelectedRuntimes)
    $tweaks = @(Get-CbcSelectedTweaks)
    if (($apps.Count + $runtimes.Count + $tweaks.Count) -eq 0) {
        Show-CbcToast 'Rien n''est coché : cochez des applications, des composants ou des optimisations' 'warn'
        return
    }
    # Profil personnel déjà choisi : on propose son nom pour le mettre à jour
    $initialName = $Name
    $active = $Global:Cbc.ActiveProfile
    if (-not $initialName -and $active -and ([string]$active.Id).StartsWith('user:')) { $initialName = [string]$active.Name }

    $nameLabel = New-CbcText -Text 'Nom du profil' -Size 12.5 -Weight 'SemiBold' -Foreground 'TextSecondary'
    $nameBox = New-Object System.Windows.Controls.TextBox
    $nameBox.Style = Get-CbcResource 'Field'
    $nameBox.Tag = 'Ex. : PC de Julie, Pack client, PC du salon'
    $nameBox.MaxLength = 60
    $nameBox.Text = $initialName
    $nameBox.Margin = New-CbcThickness 0 6 0 14
    $descLabel = New-CbcText -Text 'Description (facultatif)' -Size 12.5 -Weight 'SemiBold' -Foreground 'TextSecondary'
    $descBox = New-Object System.Windows.Controls.TextBox
    $descBox.Style = Get-CbcResource 'Field'
    $descBox.Tag = 'À quoi sert ce profil ?'
    $descBox.MaxLength = 240
    $descBox.Text = $Description
    $descBox.Margin = New-CbcThickness 0 6 0 14
    $counts = Format-CbcProfileCounts -Apps $apps.Count -Runtimes $runtimes.Count -Tweaks $tweaks.Count
    $summary = New-CbcText -Text ('Contenu : {0}' -f $counts) -Size 12.5 -Weight 'SemiBold' -Foreground '#C4B5FD' -Wrap
    $Global:Cbc.ProfileNameBox = $nameBox
    $Global:Cbc.ProfileDescBox = $descBox
    $nameBox.Add_KeyDown({
            param($sender, $e)
            if ($e.Key -eq [System.Windows.Input.Key]::Enter) {
                $e.Handled = $true
                Hide-CbcDialog
                Save-CbcSelectionProfile
            }
        })
    $msg = 'Les cases cochées dans les pages Applications, Compatibilité et Optimisation sont enregistrées sur ce PC. Vous pourrez réutiliser ce profil, ou l''exporter pour le partager.'
    Show-CbcDialog -Title 'Enregistrer ma sélection' -Message $msg -Icon 'IcoSave' -Gradient 'AccentGradient' `
        -Content @($nameLabel, $nameBox, $descLabel, $descBox, $summary) -PrimaryText 'Enregistrer' -OnPrimary { Save-CbcSelectionProfile }
    [void]$Global:Cbc.Window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Input, [Action]{
            [void]$Global:Cbc.ProfileNameBox.Focus()
            $Global:Cbc.ProfileNameBox.SelectAll()
        })
}

function Save-CbcSelectionProfile {
    $name = ([string]$Global:Cbc.ProfileNameBox.Text).Trim()
    $desc = ([string]$Global:Cbc.ProfileDescBox.Text).Trim()
    if (-not $name) {
        Show-CbcToast 'Donnez un nom au profil' 'warn'
        Show-CbcSaveProfileDialog -Description $desc
        return
    }
    $data = @{
        name        = $name
        description = $desc
        apps        = @(Get-CbcSelectedApps | ForEach-Object { [string]$_.id })
        runtimes    = @(Get-CbcSelectedRuntimeKeys)
        tweaks      = @(Get-CbcSelectedTweaks | ForEach-Object { [string]$_.id })
    }
    $p = ConvertTo-CbcPcProfile -Data $data -Source 'user'
    if (-not $p) { Show-CbcToast 'Rien à enregistrer : cochez d''abord des éléments' 'warn'; return }
    try {
        $path = Get-CbcUserProfilePath -Name ([string]$p.Name)
        $existed = Test-Path -LiteralPath $path
        Save-CbcJson -Object (ConvertTo-CbcProfileFileData $p) -Path $path
        $Global:Cbc.ActiveProfile = @{ Id = ('user:{0}' -f [System.IO.Path]::GetFileName($path)); Name = [string]$p.Name; Signature = (Get-CbcSelectionSignature) }
        Update-CbcProfilesPage -Reload
        Write-CbcLog ('Profil enregistré : {0}' -f $path) 'OK'
        if ($existed) { Show-CbcToast ('Profil « {0} » mis à jour' -f $p.Name) }
        else { Show-CbcToast ('Profil « {0} » enregistré' -f $p.Name) }
    }
    catch { Show-CbcToast ('Enregistrement impossible : {0}' -f $_.Exception.Message) 'error' }
}

function Save-CbcUserProfileFile {
    param([hashtable]$PcProfile, [switch]$KeepBoth)
    if ($KeepBoth) { $path = Get-CbcUserProfilePath -Name ([string]$PcProfile.Name) -KeepBoth }
    else { $path = Get-CbcUserProfilePath -Name ([string]$PcProfile.Name) }
    Save-CbcJson -Object (ConvertTo-CbcProfileFileData $PcProfile) -Path $path
    return $path
}

function Export-CbcPcProfile {
    param([hashtable]$PcProfile)
    if (-not $PcProfile) { return }
    try {
        $dlg = New-Object Microsoft.Win32.SaveFileDialog
        $dlg.Title = 'Exporter le profil'
        $dlg.Filter = 'Profil Click by Chris (*.json)|*.json'
        $dlg.DefaultExt = '.json'
        $dlg.AddExtension = $true
        $dlg.OverwritePrompt = $true
        $dlg.FileName = ('{0}.json' -f (Get-CbcSafeFileName ([string]$PcProfile.Name)))
        $docs = [Environment]::GetFolderPath('MyDocuments')
        if ($docs) { $dlg.InitialDirectory = $docs }
        if ($dlg.ShowDialog($Global:Cbc.Window) -ne $true) { return }
        Save-CbcJson -Object (ConvertTo-CbcProfileFileData $PcProfile) -Path $dlg.FileName
        Write-CbcLog ('Profil exporté : {0}' -f $dlg.FileName) 'OK'
        Show-CbcToast ('Profil exporté : {0}' -f [System.IO.Path]::GetFileName($dlg.FileName))
    }
    catch { Show-CbcToast ('Export impossible : {0}' -f $_.Exception.Message) 'error' }
}

function Import-CbcPcProfile {
    $file = ''
    try {
        $dlg = New-Object Microsoft.Win32.OpenFileDialog
        $dlg.Title = 'Importer un profil Click by Chris'
        $dlg.Filter = 'Profil Click by Chris (*.json)|*.json|Tous les fichiers (*.*)|*.*'
        $dlg.Multiselect = $false
        $docs = [Environment]::GetFolderPath('MyDocuments')
        if ($docs) { $dlg.InitialDirectory = $docs }
        if ($dlg.ShowDialog($Global:Cbc.Window) -ne $true) { return }
        $file = [string]$dlg.FileName
    }
    catch { Show-CbcToast "Impossible d'ouvrir le sélecteur de fichier" 'error'; return }

    $data = $null
    try {
        $fileInfo = New-Object System.IO.FileInfo($file)
        if ($fileInfo.Length -gt 262144) { throw 'fichier trop gros' }
        $data = Read-CbcJson $file
    }
    catch { $data = $null }
    $p = ConvertTo-CbcPcProfile -Data $data -Source 'user'
    if (-not $p) {
        Show-CbcToast "Ce fichier n'est pas un profil Click by Chris valide" 'error'
        return
    }
    # Copie dans le dossier des profils (sans écraser un profil existant)
    $path = $file
    try {
        $dir = [System.IO.Path]::GetFullPath((Get-CbcProfilesDir)).TrimEnd('\')
        $from = [System.IO.Path]::GetFullPath((Split-Path -Parent $file)).TrimEnd('\')
        if (-not [string]::Equals($dir, $from, [System.StringComparison]::OrdinalIgnoreCase)) {
            $path = Save-CbcUserProfileFile -PcProfile $p -KeepBoth
        }
    }
    catch { Show-CbcToast ('Import impossible : {0}' -f $_.Exception.Message) 'error'; return }
    Write-CbcLog ('Profil importé : {0}' -f $p.Name) 'OK'
    Update-CbcProfilesPage -Reload
    $imported = @($Global:Cbc.UserProfiles | Where-Object { [string]$_.File -eq $path }) | Select-Object -First 1
    if (-not $imported) { $imported = $p }
    Show-CbcToast ('Profil « {0} » importé' -f $p.Name)
    Show-CbcProfileDetails $imported
}

function Remove-CbcPcProfile {
    param([hashtable]$PcProfile)
    if (-not $PcProfile -or -not $PcProfile.File) { return }
    $Global:Cbc.PendingProfile = $PcProfile
    $msg = 'Le profil « {0} » va être supprimé de ce PC. Pour le garder ailleurs, exportez-le avant.' -f $PcProfile.Name
    Show-CbcDialog -Title 'Supprimer le profil' -Message $msg -Icon 'IcoTrash' -Gradient 'GradRed' -PrimaryText 'Supprimer' -OnPrimary {
        $target = $Global:Cbc.PendingProfile
        try {
            Remove-Item -LiteralPath ([string]$target.File) -Force -ErrorAction Stop
            Write-CbcLog ('Profil supprimé : {0}' -f $target.Name) 'OK'
            Show-CbcToast ('Profil « {0} » supprimé' -f $target.Name) 'info'
        }
        catch { Show-CbcToast ('Suppression impossible : {0}' -f $_.Exception.Message) 'error' }
        Update-CbcProfilesPage -Reload
    }
}

function Open-CbcProfilesFolder {
    $dir = Get-CbcProfilesDir
    try { if (-not (Test-Path -LiteralPath $dir)) { [void][System.IO.Directory]::CreateDirectory($dir) } }
    catch { Show-CbcToast ('Dossier impossible à créer : {0}' -f $dir) 'error'; return }
    Open-CbcUrl $dir
}
