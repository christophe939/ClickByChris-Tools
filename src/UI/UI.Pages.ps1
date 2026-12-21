# =====================================================================
#  Click by Chris Tools - Contenu dynamique des pages
#  Les listes (applis, runtimes, optimisations, raccourcis…) sont
#  générées à partir des fichiers JSON du dossier config\.
# =====================================================================

# ---------------------------------------------------------------------
#  ACCUEIL
# ---------------------------------------------------------------------
function Initialize-CbcHomePage {
    $ui = $Global:Cbc.UI
    $steps = @(
        'Scanner le PC et lire son résumé et ses conseils (bilan de santé)',
        'Choisir un profil PC (gamer, bureautique, famille…) ou cocher soi-même les éléments',
        'Installer les composants de compatibilité nécessaires',
        'Installer les applications essentielles',
        'Appliquer les optimisations Windows',
        'Créer la structure de dossiers personnalisée',
        'Créer les raccourcis pour un accès rapide',
        'Créer le rapport PC à remettre au client'
    )
    $items = @()
    for ($i = 0; $i -lt $steps.Count; $i++) {
        $items += [pscustomobject]@{ Number = ($i + 1); Text = ('Étape {0} : {1}' -f ($i + 1), $steps[$i]) }
    }
    $ui.HomeSteps.ItemsSource = $items
    $ui.HomeNotes.ItemsSource = @(
        "L'outil se lance automatiquement en administrateur (sauf en mode démo)",
        'Une connexion Internet est requise pour télécharger les applications',
        'Un point de restauration est créé avant les optimisations, et chaque réglage peut être annulé',
        "Consultez les logs pour suivre l'état de chaque opération"
    )
    foreach ($name in @('HomeCardInfo', 'HomeCardApps', 'HomeCardOptimize', 'HomeCardTools', 'HomeCardRuntimes')) {
        $ui[$name].Add_Click({ Show-CbcPage ([string]$this.Tag) })
    }
}

# ---------------------------------------------------------------------
#  INFOS PC
# ---------------------------------------------------------------------
function New-CbcInfoCard {
    param([string]$Label, [string]$Value, [string]$Detail, [string]$Icon, [string]$Gradient)
    $sp = New-Object System.Windows.Controls.StackPanel
    $tile = New-CbcIconTile -Icon $Icon -Gradient $Gradient -Size 44 -IconSize 20
    $tile.HorizontalAlignment = 'Left'
    [void]$sp.Children.Add($tile)
    $l = New-CbcText -Text $Label -Size 12.5 -Foreground 'TextSecondary'
    $l.Margin = New-CbcThickness 0 16 0 0
    [void]$sp.Children.Add($l)
    if ([string]::IsNullOrWhiteSpace($Value)) { $Value = '—' }
    $v = New-CbcText -Text $Value -Size 16 -Weight 'Bold' -Trim
    $v.Margin = New-CbcThickness 0 4 0 0
    $v.ToolTip = $Value
    [void]$sp.Children.Add($v)
    if ($Detail) {
        $d = New-CbcText -Text $Detail -Size 12 -Foreground 'TextMuted' -Trim
        $d.Margin = New-CbcThickness 0 3 0 0
        $d.ToolTip = $Detail
        [void]$sp.Children.Add($d)
    }
    $card = New-CbcCard -Child $sp -Padding 20
    $card.Margin = New-CbcThickness 0 0 14 14
    return $card
}

function Update-CbcInfoCards {
    $ui = $Global:Cbc.UI
    $i = $Global:Cbc.SystemInfo
    $ui.InfoCards.Children.Clear()
    if (-not $i) {
        foreach ($label in @('Nom du PC', 'Utilisateur', 'Processeur', 'Carte graphique')) {
            [void]$ui.InfoCards.Children.Add((New-CbcInfoCard -Label $label -Value 'Analyse en cours…' -Detail '' -Icon 'IcoScan' -Gradient 'GradSlate'))
        }
        return
    }
    $activationGradient = 'GradGreen'
    if ($i.Activation -ne 'Activé') { $activationGradient = 'GradAmber' }
    $mfrDetail = ''
    if ($i.Bios) { $mfrDetail = 'BIOS {0}' -f $i.Bios }
    $cards = @(
        @('Nom du PC', $i.ComputerName, '', 'IcoMonitor', 'GradViolet'),
        @('Utilisateur', $i.UserName, '', 'IcoUser', 'GradBlue'),
        @('Processeur', $i.Cpu, $i.CpuDetail, 'IcoCpu', 'GradOrange'),
        @('Carte graphique', $i.Gpu, $i.GpuDetail, 'IcoGpu', 'GradGreen'),
        @('Mémoire RAM', $i.Ram, $i.RamDetail, 'IcoMemory', 'GradPink'),
        @('Système', $i.OsName, '', 'IcoMonitor', 'GradBlue'),
        @('Version', $i.OsVersion, '', 'IcoTag', 'GradViolet'),
        @('Architecture', $i.Architecture, '', 'IcoCpu', 'GradTeal'),
        @('Fabricant / modèle', (('{0} {1}' -f $i.Manufacturer, $i.Model).Trim()), $mfrDetail, 'IcoFactory', 'GradAmber'),
        @('Disque système', $i.Storage, $i.StorageDetail, 'IcoDrive', 'GradSlate'),
        @('Activation Windows', $i.Activation, '', 'IcoKey', $activationGradient),
        @('Allumé depuis', $i.Uptime, '', 'IcoClock', 'GradBlue')
    )
    foreach ($c in $cards) {
        [void]$ui.InfoCards.Children.Add((New-CbcInfoCard -Label $c[0] -Value ([string]$c[1]) -Detail ([string]$c[2]) -Icon $c[3] -Gradient $c[4]))
    }
}

# ---------------------------------------------------------------------
#  APPLICATIONS
# ---------------------------------------------------------------------
function Initialize-CbcAppsPage {
    $ui = $Global:Cbc.UI
    $ui.AppsCards.Children.Clear()
    $ui.AppsChips.Children.Clear()
    $Global:Cbc.AppChecks.Clear()
    $Global:Cbc.AppCards = @()
    $Global:Cbc.AppsCategory = ''
    $categories = @($Global:Cbc.Catalogs.Apps.categories)
    $total = 0
    foreach ($cat in $categories) { $total += @($cat.apps).Count }
    [void]$ui.AppsChips.Children.Add((New-CbcFilterChip -Text ('Toutes ({0})' -f $total) -Tag '' -Checked $true))
    foreach ($cat in $categories) {
        # Colonnes automatiques : autant que la largeur de la fenêtre le permet
        $panel = New-Object System.Windows.Controls.WrapPanel
        $panel.Orientation = 'Horizontal'
        $panel.ItemWidth = 272
        $catChecks = New-Object System.Collections.ArrayList
        foreach ($app in @($cat.apps)) {
            $badges = @()
            if (Get-CbcProp $app 'asUser' $false) { $badges += @{ Text = 'Mode utilisateur'; Color = '#60A5FA' } }
            $cb = New-CbcCheckRow -Text $app.name -Checked ([bool](Get-CbcProp $app 'default' $false)) -Tag $app -Badges $badges -ToolTip (Get-CbcAppToolTip $app)
            $cb.Margin = New-CbcThickness 0 0 12 8
            $cb.Add_Checked({ Update-CbcAppsCount })
            $cb.Add_Unchecked({ Update-CbcAppsCount })
            [void]$panel.Children.Add($cb)
            [void]$catChecks.Add($cb)
            [void]$Global:Cbc.AppChecks.Add($cb)
        }
        $result = New-CbcCategoryCard -Title $cat.name -Icon $cat.icon -Gradient $cat.gradient -Body $panel `
            -LinkText 'Tout sélectionner' -LinkTag $catChecks -OnLink { Switch-CbcGroupChecks $this.Tag $this }
        $Global:Cbc.AppCards += @{ Name = [string]$cat.name; Card = $result.Card; Checks = $catChecks }
        [void]$ui.AppsCards.Children.Add($result.Card)
        [void]$ui.AppsChips.Children.Add((New-CbcFilterChip -Text ('{0} ({1})' -f $cat.name, $catChecks.Count) -Tag ([string]$cat.name)))
    }
    Update-CbcAppsCount
}

# Puce de catégorie (une seule active à la fois)
function New-CbcFilterChip {
    param([string]$Text, [string]$Tag = '', [bool]$Checked = $false)
    $chip = New-Object System.Windows.Controls.RadioButton
    $chip.Style = Get-CbcResource 'FilterChip'
    $chip.GroupName = 'AppsCategory'
    $chip.Content = $Text
    $chip.Tag = $Tag
    $chip.IsChecked = $Checked
    $chip.Add_Checked({
        $Global:Cbc.AppsCategory = [string]$this.Tag
        Update-CbcAppsFilter
    })
    return $chip
}

# Info-bulle d'une application : description, source, licence, remarque
function Get-CbcAppToolTip {
    param($App)
    $lines = New-Object System.Collections.Generic.List[string]
    $desc = [string](Get-CbcProp $App 'desc' '')
    if ($desc) { $lines.Add($desc) }
    $pkg = Split-CbcPackageId ([string]$App.id)
    $source = 'winget'
    if ($pkg.Source -eq 'msstore') { $source = 'Microsoft Store' }
    $lines.Add(('{0} : {1}' -f $source, $pkg.Id))
    if (Get-CbcProp $App 'foss' $false) { $lines.Add('Logiciel libre (open source)') }
    $note = [string](Get-CbcProp $App 'note' '')
    if ($note) { $lines.Add($note) }
    return ($lines -join [Environment]::NewLine)
}

# Coche tout le groupe (ou décoche tout si tout est déjà coché)
function Switch-CbcGroupChecks {
    param($Checks, $LinkButton)
    $enabled = @($Checks | Where-Object { $_.IsEnabled -and $_.Visibility -eq 'Visible' })
    $allChecked = (@($enabled | Where-Object { $_.IsChecked -ne $true }).Count -eq 0)
    $Global:Cbc.SuspendAppsCount = $true
    try { foreach ($cb in $enabled) { $cb.IsChecked = (-not $allChecked) } }
    finally { $Global:Cbc.SuspendAppsCount = $false }
    Update-CbcAppsCount
    if ($LinkButton) {
        if ($allChecked) { $LinkButton.Content = 'Tout sélectionner' } else { $LinkButton.Content = 'Tout désélectionner' }
    }
}

# Coche ou décoche les applications affichées (filtre en cours)
function Set-CbcAppsChecked {
    param([bool]$Value)
    $Global:Cbc.SuspendAppsCount = $true
    try {
        foreach ($cb in $Global:Cbc.AppChecks) {
            if ($cb.Visibility -eq 'Visible') { $cb.IsChecked = $Value }
        }
    }
    finally { $Global:Cbc.SuspendAppsCount = $false }
    Update-CbcAppsCount
}

function Get-CbcSelectedApps {
    $selected = New-Object System.Collections.ArrayList
    foreach ($cb in $Global:Cbc.AppChecks) {
        if ($cb.IsChecked -eq $true) { [void]$selected.Add($cb.Tag) }
    }
    return $selected.ToArray()
}

function Update-CbcAppsCount {
    if ($Global:Cbc.SuspendAppsCount) { return }
    $n = @(Get-CbcSelectedApps).Count
    $word = 'sélectionnée'
    if ($n -gt 1) { $word = 'sélectionnées' }
    $Global:Cbc.UI.AppsSubtitle.Text = ('{0} applications disponibles · {1} {2}' -f $Global:Cbc.AppChecks.Count, $n, $word)
}

# Filtre combiné : catégorie active + recherche (nom et description)
function Update-CbcAppsFilter {
    $query = $Global:Cbc.UI.AppsSearch.Text.Trim().ToLowerInvariant()
    $category = [string]$Global:Cbc.AppsCategory
    foreach ($entry in $Global:Cbc.AppCards) {
        $visibleCount = 0
        $inCategory = (-not $category -or $entry.Name -eq $category)
        foreach ($cb in $entry.Checks) {
            $show = $inCategory
            if ($show -and $query) {
                $app = $cb.Tag
                $haystack = ('{0} {1}' -f $app.name, (Get-CbcProp $app 'desc' '')).ToLowerInvariant()
                $show = $haystack.Contains($query)
            }
            if ($show) { $cb.Visibility = 'Visible'; $visibleCount++ }
            else { $cb.Visibility = 'Collapsed' }
        }
        if ($visibleCount -gt 0) { $entry.Card.Visibility = 'Visible' } else { $entry.Card.Visibility = 'Collapsed' }
    }
}

# ---------------------------------------------------------------------
#  COMPATIBILITÉ
# ---------------------------------------------------------------------
function Initialize-CbcRuntimesPage {
    $ui = $Global:Cbc.UI
    $ui.RuntimeGroups.Children.Clear()
    $Global:Cbc.RuntimeChecks.Clear()
    foreach ($group in @($Global:Cbc.Catalogs.Runtimes.groups)) {
        $grid = New-Object System.Windows.Controls.Primitives.UniformGrid
        $grid.Columns = 3
        $grid.Margin = New-CbcThickness 0 0 -12 0
        foreach ($item in @($group.items)) {
            $badges = @()
            $badgeText = [string](Get-CbcProp $item 'badge' '')
            if ($badgeText) {
                $color = [string](Get-CbcProp $item 'badgeColor' '#22C55E')
                $badges += @{ Text = $badgeText; Color = $color }
            }
            $tip = [string](Get-CbcProp $item 'note' '')
            $ids = @(Get-CbcProp $item 'ids' @())
            if ($ids.Count -gt 0) {
                if ($tip) { $tip += [Environment]::NewLine }
                $tip += 'winget : ' + ($ids -join ', ')
            }
            $cb = New-CbcCheckRow -Text $item.name -Checked ([bool](Get-CbcProp $item 'default' $false)) -Tag $item -Badges $badges -ToolTip $tip
            $cb.Margin = New-CbcThickness 0 0 12 12
            $cb.Add_Checked({ Update-CbcRuntimesCount })
            $cb.Add_Unchecked({ Update-CbcRuntimesCount })
            [void]$grid.Children.Add($cb)
            [void]$Global:Cbc.RuntimeChecks.Add($cb)
        }
        $result = New-CbcCategoryCard -Title $group.name -Icon $group.icon -Gradient $group.gradient -Body $grid
        [void]$ui.RuntimeGroups.Children.Add($result.Card)
    }
    Update-CbcRuntimesCount
}

function Get-CbcSelectedRuntimes {
    return @($Global:Cbc.RuntimeChecks | Where-Object { $_.IsChecked -eq $true } | ForEach-Object { $_.Tag })
}

function Update-CbcRuntimesCount {
    $n = @(Get-CbcSelectedRuntimes).Count
    $word = 'sélectionné'
    if ($n -gt 1) { $word = 'sélectionnés' }
    $Global:Cbc.UI.RuntimesSubtitle.Text = ('Installez les runtimes nécessaires ({0} {1})' -f $n, $word)
}

# ---------------------------------------------------------------------
#  OPTIMISATION
# ---------------------------------------------------------------------
function Initialize-CbcOptimizePage {
    $ui = $Global:Cbc.UI
    $ui.OptTabs.Children.Clear()
    $Global:Cbc.TweakChecks.Clear()
    $Global:Cbc.TweakByProfile = @{}
    $Global:Cbc.Profiles = @{}
    $Global:Cbc.TweakStates = @{}
    $Global:Cbc.OptPcShown = ''
    foreach ($p in @($Global:Cbc.Catalogs.Tweaks.profiles)) {
        $Global:Cbc.Profiles[$p.key] = $p
        $Global:Cbc.TweakByProfile[$p.key] = New-Object System.Collections.ArrayList
        $content = New-Object System.Windows.Controls.StackPanel
        $content.HorizontalAlignment = 'Center'
        $tile = New-CbcIconTile -Icon $p.icon -Gradient $p.gradient -Size 50 -IconSize 24 -Radius 14
        $tile.HorizontalAlignment = 'Center'
        [void]$content.Children.Add($tile)
        $title = New-CbcText -Text $p.name -Size 16 -Weight 'Bold'
        $title.HorizontalAlignment = 'Center'
        $title.Margin = New-CbcThickness 0 14 0 0
        [void]$content.Children.Add($title)
        $sub = New-CbcText -Text $p.subtitle -Size 12.5 -Foreground 'TextSecondary' -Wrap
        $sub.HorizontalAlignment = 'Center'
        $sub.TextAlignment = 'Center'
        $sub.Margin = New-CbcThickness 0 6 0 0
        [void]$content.Children.Add($sub)
        $rb = New-Object System.Windows.Controls.RadioButton
        $rb.Style = Get-CbcResource 'TabCard'
        $rb.GroupName = 'OptProfiles'
        $rb.Tag = [string]$p.key
        $rb.Content = $content
        $rb.Margin = New-CbcThickness 0 0 16 0
        $rb.Add_Checked({ Show-CbcOptProfile ([string]$this.Tag) })
        [void]$ui.OptTabs.Children.Add($rb)
    }
    foreach ($t in @($Global:Cbc.Catalogs.Tweaks.tweaks)) {
        $badges = @()
        $risk = [string](Get-CbcProp $t 'risk' 'low')
        if ($risk -eq 'medium') { $badges += @{ Text = 'Risque modéré'; Color = '#F59E0B' } }
        if ($risk -eq 'high') { $badges += @{ Text = 'Risque élevé'; Color = '#EF4444' } }
        if (Get-CbcProp $t 'reboot' $false) { $badges += @{ Text = 'Redémarrage'; Color = '#60A5FA' } }
        if (Get-CbcProp $t 'laptopWarning' $false) { $badges += @{ Text = 'Déconseillé sur portable'; Color = '#F472B6' } }
        if (-not [bool](Get-CbcProp $t 'reversible' $true)) { $badges += @{ Text = 'Non annulable'; Color = '#EF4444' } }
        $cb = New-CbcCheckRow -Text $t.name -SubText $t.description -Checked ([bool](Get-CbcProp $t 'default' $false)) -Tag $t -Badges $badges
        $cb.Margin = New-CbcThickness 0 0 12 12
        $cb.VerticalAlignment = 'Stretch'
        $cb.Add_Checked({ Clear-CbcTweakGroup $this; Update-CbcOptCount })
        $cb.Add_Unchecked({ Update-CbcOptCount })
        [void]$Global:Cbc.TweakChecks.Add($cb)
        $key = [string]$t.profile
        if ($Global:Cbc.TweakByProfile.ContainsKey($key)) { [void]$Global:Cbc.TweakByProfile[$key].Add($cb) }
    }
    $first = $ui.OptTabs.Children[0]
    if ($first) { $first.IsChecked = $true }
    # Sélection de départ : sert à savoir si elle a été modifiée avant la fin de l'analyse
    $Global:Cbc.TweakDefaultKey = Get-CbcTweakSelectionKey
    Update-CbcUndoButton
    Update-CbcOptPcCard
}

function Show-CbcOptProfile {
    param([string]$Key)
    $ui = $Global:Cbc.UI
    $Global:Cbc.CurrentProfile = $Key
    $ui.OptOptions.Children.Clear()
    foreach ($cb in $Global:Cbc.TweakByProfile[$Key]) { [void]$ui.OptOptions.Children.Add($cb) }
    $p = $Global:Cbc.Profiles[$Key]
    $ui.OptHeaderTitle.Text = ('Options {0}' -f $p.name)
    $ui.OptHeaderTile.Background = ConvertTo-CbcBrush $p.gradient
    $ui.OptHeaderIcon.Tag = Get-CbcResource $p.icon
    Update-CbcOptCount
}

function Get-CbcSelectedTweaks {
    return @($Global:Cbc.TweakChecks | Where-Object { $_.IsChecked -eq $true } | ForEach-Object { $_.Tag })
}

function Update-CbcOptCount {
    $key = $Global:Cbc.CurrentProfile
    if (-not $key) { return }
    $n = @($Global:Cbc.TweakByProfile[$key] | Where-Object { $_.IsChecked -eq $true }).Count
    $total = @(Get-CbcSelectedTweaks).Count
    $word = 'option sélectionnée'
    if ($n -gt 1) { $word = 'options sélectionnées' }
    $Global:Cbc.UI.OptHeaderCount.Text = ('{0} {1} dans cette catégorie · {2} au total' -f $n, $word, $total)
    Update-CbcOptPcButton
}

function Update-CbcUndoButton {
    $count = 0
    if (-not $Global:Cbc.Demo) { try { $count = Get-CbcAppliedTweakCount } catch { $count = 0 } }
    if ($count -gt 0) { $Global:Cbc.UI.OptUndoText.Text = ('Annuler les modifications ({0})' -f $count) }
    else { $Global:Cbc.UI.OptUndoText.Text = 'Annuler les modifications' }
}

# Sur un portable, on décoche les réglages déconseillés
function Update-CbcLaptopDefaults {
    if (-not $Global:Cbc.IsLaptop) { return }
    foreach ($cb in $Global:Cbc.TweakChecks) {
        if (Get-CbcProp $cb.Tag 'laptopWarning' $false) { $cb.IsChecked = $false }
    }
}

# Identifiants cochés, triés (pour comparer deux sélections)
function Get-CbcTweakSelectionKey {
    return ((@(Get-CbcSelectedTweaks | ForEach-Object { [string]$_.id }) | Sort-Object) -join ',')
}

# Un seul plan d'alimentation à la fois : cocher l'un décoche l'autre (même « group »)
function Clear-CbcTweakGroup {
    param($CheckBox)
    if (-not $CheckBox -or -not $CheckBox.Tag) { return }
    $group = [string](Get-CbcProp $CheckBox.Tag 'group' '')
    if (-not $group) { return }
    foreach ($other in $Global:Cbc.TweakChecks) {
        if ([object]::ReferenceEquals($other, $CheckBox) -or $other.IsChecked -ne $true) { continue }
        if ([string](Get-CbcProp $other.Tag 'group' '') -eq $group) { $other.IsChecked = $false }
    }
}

# ---------- « Déjà activé » : état lu sur ce PC pendant l'analyse ----------
function Get-CbcTweakStateOf {
    param([string]$Id)
    $states = $Global:Cbc.TweakStates
    if ($null -eq $states -or -not $states.ContainsKey($Id)) { return '' }
    return [string]$states[$Id]
}

# Réglages de la liste déjà en place sur ce PC
function Get-CbcTweaksAlreadyOn {
    param([object[]]$Tweaks)
    $on = New-Object System.Collections.ArrayList
    foreach ($t in @($Tweaks)) {
        if ($t -and (Get-CbcTweakStateOf ([string]$t.id)) -eq 'on') { [void]$on.Add($t) }
    }
    return $on.ToArray()
}

# Badge à côté du nom du réglage : « Déjà activé », « Activé en partie » ou « Indisponible sur ce PC »
function Set-CbcTweakStateBadge {
    param($CheckBox, [string]$State)
    $panel = $CheckBox.Content
    if (-not ($panel -is [System.Windows.Controls.Panel]) -or $panel.Children.Count -eq 0) { return }
    $line = $panel.Children[0]
    if (-not ($line -is [System.Windows.Controls.WrapPanel])) { return }
    $old = @($line.Children | Where-Object { [string]$_.Tag -eq 'cbc-state' })
    foreach ($o in $old) { [void]$line.Children.Remove($o) }
    $text = ''
    $color = '#34D399'
    $tip = ''
    switch ($State) {
        'on' { $text = 'Déjà activé'; $tip = 'Ce réglage est déjà en place sur ce PC : « Appliquer » et TOUT FAIRE le passeront sans rien changer.' }
        'partial' { $text = 'Activé en partie'; $color = '#FBBF24'; $tip = 'Une partie de ce réglage est déjà en place : le reste sera appliqué.' }
        'na' { $text = 'Indisponible sur ce PC'; $color = '#A1A1AA'; $tip = "Ce réglage n'existe pas sur ce PC : il sera ignoré." }
    }
    if (-not $text) { return }
    $badge = New-CbcBadge -Text $text -Color $color
    $badge.Tag = 'cbc-state'
    $badge.ToolTip = $tip
    [void]$line.Children.Insert(1, $badge)
}

# Après l'analyse ou une optimisation : badges et carte « Optimisation intelligente »
function Update-CbcTweakStates {
    foreach ($cb in $Global:Cbc.TweakChecks) {
        Set-CbcTweakStateBadge -CheckBox $cb -State (Get-CbcTweakStateOf ([string]$cb.Tag.id))
    }
    Update-CbcOptPcCard
}

# Reprend l'état lu par une tâche de fond (analyse, optimisation, annulation, TOUT FAIRE)
function Receive-CbcTweakStates {
    $states = $Global:CbcSync.Data.TweakStates
    if ($states -is [hashtable]) { $Global:Cbc.TweakStates = $states }
    $Global:CbcSync.Data.TweakStates = $null
    $power = $Global:CbcSync.Data.PowerScheme
    if ($power -and $Global:Cbc.Health) {
        try { $Global:Cbc.Health.PowerScheme = $power } catch { }
    }
    $Global:CbcSync.Data.PowerScheme = $null
    Update-CbcTweakStates
}

# ---------- Optimisation intelligente : config PC fixe / PC portable ----------
function Get-CbcOptPcConfig {
    param([string]$Key = '')
    if (-not $Global:Cbc.SystemInfo) { return $null }
    return (Get-CbcPcConfig -Catalog $Global:Cbc.Catalogs.Tweaks -Info $Global:Cbc.SystemInfo -Key $Key)
}

# Bilan de la config conseillée pour ce PC (pour les conseils et le rapport)
function Get-CbcCurrentOptim {
    $config = Get-CbcOptPcConfig
    if (-not $config) { return $null }
    return (Get-CbcOptimSummary -Config $config -States $Global:Cbc.TweakStates -Tweaks @($Global:Cbc.Catalogs.Tweaks.tweaks))
}

function New-CbcOptChip {
    param([string]$Text, [string]$Color, [string]$ToolTip = '')
    $b = New-Object System.Windows.Controls.Border
    $b.CornerRadius = New-Object System.Windows.CornerRadius(9)
    $b.Padding = New-CbcThickness 10 3 10 4
    $b.Margin = New-CbcThickness 0 0 8 8
    $b.BorderThickness = New-Object System.Windows.Thickness(1)
    $b.Background = New-CbcAlphaBrush -Color $Color -Alpha 26
    $b.BorderBrush = New-CbcAlphaBrush -Color $Color -Alpha 90
    $b.Child = New-CbcText -Text $Text -Size 12 -Weight 'SemiBold' -Foreground $Color
    if ($ToolTip) { $b.ToolTip = $ToolTip }
    return $b
}

function Update-CbcOptPcCard {
    $ui = $Global:Cbc.UI
    if (-not $ui.ContainsKey('OptPcCard')) { return }
    $ui.OptPcChips.Children.Clear()
    $config = Get-CbcOptPcConfig -Key ([string]$Global:Cbc.OptPcShown)
    if (-not $config) {
        $ui.OptPcTitle.Text = 'Optimisation intelligente'
        $ui.OptPcSubtitle.Text = 'Analyse du PC en cours : le type de PC (fixe ou portable) va être détecté pour vous conseiller les bons réglages.'
        $ui.OptPcWhy.Visibility = 'Collapsed'
        $ui.OptPcStatus.Text = ''
        $ui.OptPcApply.IsEnabled = $false
        $ui.OptPcSwitch.IsEnabled = $false
        return
    }
    $ui.OptPcTile.Background = ConvertTo-CbcBrush $config.Gradient
    $ui.OptPcIcon.Tag = Get-CbcResource $config.Icon
    $detectedName = 'PC fixe'
    if ($Global:Cbc.IsLaptop) { $detectedName = 'PC portable' }
    if ($config.IsDetected) {
        $ui.OptPcTitle.Text = ('Config conseillée pour ce {0}' -f $config.Name)
        $ui.OptPcSubtitle.Text = ('Ce PC a été détecté comme un {0}. {1}' -f $detectedName, $config.Description)
    }
    else {
        $ui.OptPcTitle.Text = ('Config {0}' -f $config.Name)
        $ui.OptPcSubtitle.Text = ("Ce PC a été détecté comme un {0} : ce n'est pas la config conseillée pour lui. {1}" -f $detectedName, $config.Description)
    }
    $names = @{}
    foreach ($t in @($Global:Cbc.Catalogs.Tweaks.tweaks)) { $names[[string]$t.id] = [string]$t.name }
    $why = $config.Why
    if (@($config.ExtraIds).Count -gt 0) {
        $extraNames = New-Object System.Collections.Generic.List[string]
        foreach ($extraId in @($config.ExtraIds)) { if ($names.ContainsKey($extraId)) { [void]$extraNames.Add($names[$extraId]) } }
        $why = ('{0} En plus, car {1} : {2}.' -f $why, (@($config.Reasons) -join ' et '), ($extraNames -join ', '))
    }
    $ui.OptPcWhy.Text = $why
    $ui.OptPcWhy.Visibility = 'Visible'

    $known = ($Global:Cbc.TweakStates.Count -gt 0)
    $total = 0
    $done = 0
    foreach ($id in @($config.Ids)) {
        if (-not $names.ContainsKey($id)) { continue }
        $state = Get-CbcTweakStateOf $id
        if ($state -eq 'on') {
            $chip = New-CbcOptChip -Text ('✓ {0}' -f $names[$id]) -Color '#34D399' -ToolTip 'Déjà activé sur ce PC'
            $done++
            $total++
        }
        elseif ($state -eq 'na') {
            $chip = New-CbcOptChip -Text ('{0} (indisponible)' -f $names[$id]) -Color '#A1A1AA' -ToolTip "Ce réglage n'existe pas sur ce PC : il sera ignoré"
        }
        else {
            $chip = New-CbcOptChip -Text $names[$id] -Color '#60A5FA' -ToolTip 'À faire : pas encore en place sur ce PC'
            $total++
        }
        [void]$ui.OptPcChips.Children.Add($chip)
    }
    if ($known) {
        $todo = $total - $done
        if ($todo -le 0) { $ui.OptPcStatus.Text = ('✓ Les {0} réglages conseillés sont déjà en place sur ce PC.' -f $total) }
        else { $ui.OptPcStatus.Text = ('{0} · {1} déjà en place · {2} à faire (en bleu)' -f (Format-CbcCount $total 'réglage conseillé' 'réglages conseillés'), $done, $todo) }
    }
    else { $ui.OptPcStatus.Text = Format-CbcCount $total 'réglage conseillé' 'réglages conseillés' }
    if ($config.Key -eq 'laptop') { $ui.OptPcSwitch.Content = 'Voir la config PC fixe' }
    else { $ui.OptPcSwitch.Content = 'Voir la config PC portable' }
    $ui.OptPcApply.IsEnabled = $true
    $ui.OptPcSwitch.IsEnabled = $true
    Update-CbcOptPcButton
}

# Bouton « Cocher cette config » : indique si la config affichée est déjà cochée
function Update-CbcOptPcButton {
    $ui = $Global:Cbc.UI
    if (-not $ui.ContainsKey('OptPcApplyText')) { return }
    $config = Get-CbcOptPcConfig -Key ([string]$Global:Cbc.OptPcShown)
    if (-not $config) { return }
    $wanted = (@($config.Ids) | Sort-Object) -join ','
    if ((Get-CbcTweakSelectionKey) -eq $wanted) { $ui.OptPcApplyText.Text = 'Config cochée' }
    else { $ui.OptPcApplyText.Text = 'Cocher cette config' }
}

# « Cocher cette config » : les optimisations cochées deviennent exactement celles de la config
function Select-CbcOptPcConfig {
    param([switch]$Quiet)
    $config = Get-CbcOptPcConfig -Key ([string]$Global:Cbc.OptPcShown)
    if (-not $config) { Show-CbcToast "L'analyse du PC n'est pas encore terminée" 'warn'; return }
    $wanted = @{}
    foreach ($id in @($config.Ids)) { $wanted[$id] = $true }
    foreach ($cb in $Global:Cbc.TweakChecks) { $cb.IsChecked = $wanted.ContainsKey([string]$cb.Tag.id) }
    Update-CbcOptCount
    if ($Quiet) { return }
    $count = @($config.Ids).Count
    $already = 0
    foreach ($id in @($config.Ids)) { if ((Get-CbcTweakStateOf $id) -eq 'on') { $already++ } }
    $msg = ('Config {0} cochée : {1}' -f $config.Name, (Format-CbcCount $count 'optimisation' 'optimisations'))
    if ($already -gt 0) { $msg = ('{0}, dont {1} déjà en place' -f $msg, $already) }
    Show-CbcToast $msg
}

# Bascule entre la config PC fixe et la config PC portable (si la détection s'est trompée)
function Switch-CbcOptPcConfig {
    $current = [string]$Global:Cbc.OptPcShown
    if (-not $current) {
        $current = 'desktop'
        if ($Global:Cbc.IsLaptop) { $current = 'laptop' }
    }
    if ($current -eq 'laptop') { $Global:Cbc.OptPcShown = 'desktop' }
    else { $Global:Cbc.OptPcShown = 'laptop' }
    Update-CbcOptPcCard
}

# Première analyse terminée : si personne n'a touché aux optimisations cochées,
# on coche la config conseillée pour ce type de PC (sinon : ancienne règle portable).
function Set-CbcPcTypeDefaults {
    if ((Get-CbcTweakSelectionKey) -eq [string]$Global:Cbc.TweakDefaultKey -and (Get-CbcOptPcConfig)) {
        Select-CbcOptPcConfig -Quiet
        return
    }
    Update-CbcLaptopDefaults
}

# ---------------------------------------------------------------------
#  DRIVERS
# ---------------------------------------------------------------------
function Initialize-CbcDriversPage {
    $ui = $Global:Cbc.UI
    $ui.DriverCards.Children.Clear()
    $Global:Cbc.DriverCards = @{}
    foreach ($v in @($Global:Cbc.Catalogs.Drivers.vendors)) {
        $grid = New-Object System.Windows.Controls.Grid
        $c0 = New-Object System.Windows.Controls.ColumnDefinition
        $c0.Width = [System.Windows.GridLength]::Auto
        $c1 = New-Object System.Windows.Controls.ColumnDefinition
        [void]$grid.ColumnDefinitions.Add($c0)
        [void]$grid.ColumnDefinitions.Add($c1)
        $tile = New-CbcIconTile -Icon $v.icon -Gradient $v.gradient -Size 54 -IconSize 24 -Radius 14
        $tile.VerticalAlignment = 'Top'
        [void]$grid.Children.Add($tile)

        $sp = New-Object System.Windows.Controls.StackPanel
        $sp.Margin = New-CbcThickness 18 0 0 0
        [System.Windows.Controls.Grid]::SetColumn($sp, 1)
        $titleRow = New-Object System.Windows.Controls.StackPanel
        $titleRow.Orientation = 'Horizontal'
        [void]$titleRow.Children.Add((New-CbcText -Text $v.name -Size 17 -Weight 'Bold'))
        $ext = New-CbcIcon -Key 'IcoExternal' -Size 14 -Foreground '#A78BFA'
        $ext.Margin = New-CbcThickness 8 0 0 0
        [void]$titleRow.Children.Add($ext)
        [void]$sp.Children.Add($titleRow)
        $desc = New-CbcText -Text $v.description -Size 13 -Foreground 'TextSecondary' -Wrap
        $desc.Margin = New-CbcThickness 0 6 0 0
        [void]$sp.Children.Add($desc)
        $detect = New-Object System.Windows.Controls.StackPanel
        $detect.Margin = New-CbcThickness 0 10 0 0
        $detect.Visibility = 'Collapsed'
        [void]$sp.Children.Add($detect)
        $link = New-CbcButton -Text 'Ouvrir le site officiel' -Style 'LinkButton' -Icon 'IcoDownload' -IconSize 15
        $link.Margin = New-CbcThickness 0 12 0 0
        $link.HorizontalAlignment = 'Left'
        $link.Tag = [string]$v.url
        $link.Add_Click({ Open-CbcUrl ([string]$this.Tag) })
        [void]$sp.Children.Add($link)
        [void]$grid.Children.Add($sp)

        $card = New-CbcCard -Child $grid -Padding 22
        $card.Margin = New-CbcThickness 0 0 20 20
        [void]$ui.DriverCards.Children.Add($card)
        $Global:Cbc.DriverCards[[string]$v.key] = @{ Card = $card; Detect = $detect; Link = $link; Vendor = $v }
    }
}

function Add-CbcDetectLine {
    param($Panel, [string]$Text, [string]$Color = '#D4D4D8', [double]$Size = 12.5)
    $t = New-CbcText -Text $Text -Size $Size -Foreground $Color -Wrap
    $t.Margin = New-CbcThickness 0 2 0 0
    [void]$Panel.Children.Add($t)
}

function Update-CbcDriversDetection {
    $info = $Global:Cbc.SystemInfo
    if (-not $info) { return }
    $gpus = @($info.Gpus)
    $names = @($gpus | Where-Object { $_.Vendor -ne 'Microsoft' } | ForEach-Object { $_.Name })
    if ($names.Count -gt 0) { $Global:Cbc.UI.DriversSubtitle.Text = ('Carte(s) graphique(s) détectée(s) : {0}' -f ($names -join ' · ')) }
    foreach ($key in @($Global:Cbc.DriverCards.Keys)) {
        $entry = $Global:Cbc.DriverCards[$key]
        $panel = $entry.Detect
        $panel.Children.Clear()
        $panel.Visibility = 'Collapsed'
        $entry.Card.BorderBrush = Get-CbcResource 'CardBorder'
        $detectKey = [string]$entry.Vendor.detect
        if ($detectKey -eq 'OEM') {
            $label = ('{0} {1}' -f $info.Manufacturer, $info.Model).Trim()
            if ($label) {
                $badgeRow = New-Object System.Windows.Controls.StackPanel
                $badgeRow.Orientation = 'Horizontal'
                $b = New-CbcBadge -Text 'Détecté sur ce PC' -Color '#A78BFA'
                $b.Margin = New-CbcThickness 0 0 0 0
                [void]$badgeRow.Children.Add($b)
                [void]$panel.Children.Add($badgeRow)
                Add-CbcDetectLine -Panel $panel -Text $label
                $panel.Visibility = 'Visible'
            }
            $entry.Link.Tag = Get-CbcOemSupportUrl -Manufacturer $info.Manufacturer -Model $info.Model -Map $Global:Cbc.Catalogs.Drivers.oemSupport
            continue
        }
        if (-not $detectKey) { continue }
        $matched = @($gpus | Where-Object { $_.Vendor -eq $detectKey })
        if ($matched.Count -gt 0) {
            $badgeRow = New-Object System.Windows.Controls.StackPanel
            $badgeRow.Orientation = 'Horizontal'
            $b = New-CbcBadge -Text 'Détecté sur ce PC' -Color '#22C55E'
            $b.Margin = New-CbcThickness 0 0 0 0
            [void]$badgeRow.Children.Add($b)
            [void]$panel.Children.Add($badgeRow)
            foreach ($g in $matched) {
                $line = $g.Name
                if ($g.DriverVersion) { $line += (' — pilote {0}' -f $g.DriverVersion) }
                if ($g.DriverDate) { $line += (' du {0}' -f $g.DriverDate) }
                Add-CbcDetectLine -Panel $panel -Text $line
            }
            $panel.Visibility = 'Visible'
            $entry.Card.BorderBrush = Get-CbcBrush '#668B5CF6'
        }
    }
}

# ---------------------------------------------------------------------
#  OUTILS / STRUCTURE
# ---------------------------------------------------------------------
function Initialize-CbcToolsPage {
    $ui = $Global:Cbc.UI
    $ui.ToolsAppRoot.Text = Resolve-CbcPath $Global:Cbc.Paths.AppRoot
    $ui.ToolsAdminRoot.Text = Resolve-CbcPath $Global:Cbc.Paths.AdminRoot
    foreach ($r in @($Global:Cbc.Catalogs.Structure.roots)) {
        if ($r.key -eq 'AppRoot') { $ui.ToolsAppDesc.Text = $r.description }
        if ($r.key -eq 'AdminRoot') { $ui.ToolsAdminDesc.Text = $r.description }
    }
    Update-CbcToolsTrees
    $ui.ToolsQuick.Children.Clear()
    foreach ($tool in @($Global:Cbc.Settings.quickTools)) {
        $btn = New-CbcButton -Text $tool.label -Style 'GhostButton' -Icon $tool.icon -IconSize 16
        $btn.HorizontalContentAlignment = 'Left'
        $btn.Margin = New-CbcThickness 0 0 10 10
        $btn.Padding = New-CbcThickness 14 11 14 11
        $btn.Tag = [string]$tool.file
        $btn.ToolTip = [string]$tool.file
        $btn.Add_Click({
            $file = [string]$this.Tag
            if (Test-CbcDemo) { Show-CbcToast ('[Démo] Ouverture de {0}' -f $file) 'info'; return }
            try { Start-Process $file; Write-CbcLog ('Outil ouvert : {0}' -f $file) }
            catch { Show-CbcToast ("Impossible d'ouvrir {0}" -f $file) 'error' }
        })
        [void]$ui.ToolsQuick.Children.Add($btn)
    }
}

function New-CbcTreeRow {
    param([string]$Text, [bool]$IsRoot = $false)
    $row = New-Object System.Windows.Controls.Border
    $row.CornerRadius = New-Object System.Windows.CornerRadius(8)
    $row.Background = Get-CbcBrush '#08FFFFFF'
    $row.Padding = New-CbcThickness 10 7 10 7
    $row.Margin = New-CbcThickness 0 0 0 6
    if (-not $IsRoot) { $row.Margin = New-CbcThickness 22 0 0 6 }
    $sp = New-Object System.Windows.Controls.StackPanel
    $sp.Orientation = 'Horizontal'
    [void]$sp.Children.Add((New-CbcIcon -Key 'IcoFolder' -Size 15 -Foreground '#A78BFA'))
    $label = $Text
    if (-not $IsRoot) { $label = '└─ ' + $Text }
    $t = New-CbcText -Text $label -Size 12.5 -Foreground '#E4E4E7' -Trim
    $t.FontFamily = New-Object System.Windows.Media.FontFamily('Cascadia Mono, Consolas')
    $t.Margin = New-CbcThickness 10 0 0 0
    [void]$sp.Children.Add($t)
    $row.Child = $sp
    return $row
}

function Update-CbcToolsTrees {
    $ui = $Global:Cbc.UI
    foreach ($r in @($Global:Cbc.Catalogs.Structure.roots)) {
        $panel = $null
        $path = ''
        if ($r.key -eq 'AppRoot') { $panel = $ui.ToolsTreeApp; $path = $ui.ToolsAppRoot.Text }
        elseif ($r.key -eq 'AdminRoot') { $panel = $ui.ToolsTreeAdmin; $path = $ui.ToolsAdminRoot.Text }
        if (-not $panel) { continue }
        $panel.Children.Clear()
        [void]$panel.Children.Add((New-CbcTreeRow -Text $path -IsRoot $true))
        foreach ($f in @($r.folders)) { [void]$panel.Children.Add((New-CbcTreeRow -Text $f)) }
    }
}

function Get-CbcStructureRoots {
    $ui = $Global:Cbc.UI
    $roots = @()
    foreach ($r in @($Global:Cbc.Catalogs.Structure.roots)) {
        $text = ''
        if ($r.key -eq 'AppRoot') { $text = $ui.ToolsAppRoot.Text }
        elseif ($r.key -eq 'AdminRoot') { $text = $ui.ToolsAdminRoot.Text }
        $roots += @{ Key = [string]$r.key; Path = (Resolve-CbcPath $text.Trim()); Folders = @($r.folders) }
    }
    return $roots
}

function Select-CbcFolder {
    param($TextBox)
    try {
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = 'Choisissez un dossier'
        if ($TextBox.Text -and (Test-Path -LiteralPath $TextBox.Text)) { $dlg.SelectedPath = $TextBox.Text }
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { $TextBox.Text = $dlg.SelectedPath }
    }
    catch { Show-CbcToast "Impossible d'ouvrir le sélecteur de dossier" 'error' }
}

function Save-CbcUserPaths {
    $ui = $Global:Cbc.UI
    $Global:Cbc.Paths.AppRoot = $ui.ToolsAppRoot.Text.Trim()
    $Global:Cbc.Paths.AdminRoot = $ui.ToolsAdminRoot.Text.Trim()
    $file = Join-Path $Global:Cbc.Root 'config\settings.user.json'
    try {
        Save-CbcUserSetting -Section 'paths' -Value @{ AppRoot = $Global:Cbc.Paths.AppRoot; AdminRoot = $Global:Cbc.Paths.AdminRoot }
        Write-CbcLog ('Paramètres enregistrés : {0}' -f $file) 'OK'
        Show-CbcToast 'Paramètres enregistrés'
    }
    catch { Show-CbcToast ("Enregistrement impossible : {0}" -f $_.Exception.Message) 'error' }
}

function Reset-CbcUserPaths {
    $ui = $Global:Cbc.UI
    $ui.ToolsAppRoot.Text = Resolve-CbcPath ([string]$Global:Cbc.Settings.paths.AppRoot)
    $ui.ToolsAdminRoot.Text = Resolve-CbcPath ([string]$Global:Cbc.Settings.paths.AdminRoot)
    Show-CbcToast 'Chemins par défaut rétablis (pensez à sauvegarder)' 'info'
}

# ---------------------------------------------------------------------
#  RACCOURCIS
# ---------------------------------------------------------------------
function Initialize-CbcShortcutsPage {
    $ui = $Global:Cbc.UI
    $ui.ShortcutGroups.Children.Clear()
    $Global:Cbc.ShortcutChecks.Clear()
    foreach ($cat in @($Global:Cbc.Catalogs.Shortcuts.categories)) {
        $grid = New-Object System.Windows.Controls.Primitives.UniformGrid
        $grid.Columns = 3
        $grid.Margin = New-CbcThickness 0 0 -12 0
        $catChecks = New-Object System.Collections.ArrayList
        foreach ($app in @($cat.apps)) {
            $cb = New-CbcCheckRow -Text $app.name -Checked $false -Tag $app
            $cb.Margin = New-CbcThickness 0 0 12 12
            $cb.Add_Checked({ Update-CbcShortcutsCount })
            $cb.Add_Unchecked({ Update-CbcShortcutsCount })
            [void]$grid.Children.Add($cb)
            [void]$catChecks.Add($cb)
            [void]$Global:Cbc.ShortcutChecks.Add($cb)
        }
        $result = New-CbcCategoryCard -Title $cat.name -Icon $cat.icon -Gradient $cat.gradient -Body $grid `
            -LinkText 'Tout sélectionner' -LinkTag $catChecks -OnLink { Switch-CbcGroupChecks $this.Tag $this }
        [void]$ui.ShortcutGroups.Children.Add($result.Card)
    }
    Update-CbcShortcutsDetection
}

function Update-CbcShortcutsDetection {
    $found = 0
    foreach ($cb in $Global:Cbc.ShortcutChecks) {
        $target = Find-CbcShortcutTarget $cb.Tag
        if ($target) {
            $found++
            $cb.IsEnabled = $true
            $cb.Content = $cb.Tag.name
            $cb.ToolTip = $target.Path
        }
        else {
            $cb.IsChecked = $false
            $cb.IsEnabled = $false
            $sp = New-Object System.Windows.Controls.WrapPanel
            [void]$sp.Children.Add((New-CbcText -Text $cb.Tag.name -Size 13.5))
            [void]$sp.Children.Add((New-CbcBadge -Text 'Non installé' -Color '#71717A'))
            $cb.Content = $sp
            $cb.ToolTip = 'Application introuvable sur ce PC'
        }
    }
    $Global:Cbc.ShortcutsFound = $found
    Update-CbcShortcutsCount
}

function Get-CbcSelectedShortcuts {
    return @($Global:Cbc.ShortcutChecks | Where-Object { $_.IsChecked -eq $true -and $_.IsEnabled } | ForEach-Object { $_.Tag })
}

function Update-CbcShortcutsCount {
    $n = @(Get-CbcSelectedShortcuts).Count
    $word = 'sélectionné'
    if ($n -gt 1) { $word = 'sélectionnés' }
    $Global:Cbc.UI.ShortcutsSubtitle.Text = ('Créez des raccourcis vers les applications installées ({0} {1} · {2} appli(s) détectée(s))' -f $n, $word, [int]$Global:Cbc.ShortcutsFound)
}

function Get-CbcShortcutDestination {
    if ($Global:Cbc.UI.ShortDestAdmin.IsChecked -eq $true) {
        $admin = Resolve-CbcPath $Global:Cbc.UI.ToolsAdminRoot.Text.Trim()
        return (Join-Path $admin '8_Installation')
    }
    return [Environment]::GetFolderPath('Desktop')
}

# ---------------------------------------------------------------------
#  CONTACT
# ---------------------------------------------------------------------
function Initialize-CbcContactPage {
    $ui = $Global:Cbc.UI
    $c = $Global:Cbc.Settings.contact
    $ui.ContactAuthor.Text = [string]$c.author
    $ui.ContactRole.Text = [string]$c.role
    $ui.ContactBio.Text = [string]$c.bio
    $ui.ContactGithubLabel.Text = [string]$c.github.label
    $ui.ContactEmailLabel.Text = [string]$c.email.label
    $ui.ContactDiscordLabel.Text = [string]$c.discord.label
    $ui.ContactGithub.Tag = [string]$c.github.url
    $ui.ContactEmail.Tag = [string]$c.email.url
    $ui.ContactDiscord.Tag = [string]$c.discord.url
    foreach ($name in @('ContactGithub', 'ContactEmail', 'ContactDiscord')) {
        $ui[$name].Add_Click({ Open-CbcUrl ([string]$this.Tag) })
    }
    # Réseaux sociaux : une carte par réseau, masquée si absente des réglages
    $social = @(
        @{ Key = 'instagram'; Name = 'ContactInstagram' },
        @{ Key = 'snapchat'; Name = 'ContactSnapchat' },
        @{ Key = 'tiktok'; Name = 'ContactTiktok' },
        @{ Key = 'youtube'; Name = 'ContactYoutube' },
        @{ Key = 'facebook'; Name = 'ContactFacebook' },
        @{ Key = 'site'; Name = 'ContactSite' }
    )
    foreach ($s in $social) {
        $entry = $c.($s.Key)
        $btn = $ui[$s.Name]
        if ($null -eq $btn) { continue }
        if ($null -eq $entry -or -not $entry.url) {
            $btn.Visibility = 'Collapsed'
            continue
        }
        $ui[($s.Name + 'Label')].Text = [string]$entry.label
        $btn.Tag = [string]$entry.url
        $btn.Add_Click({ Open-CbcUrl ([string]$this.Tag) })
    }
    $ui.ContactFooterVersion.Text = ('{0} v{1}' -f $Global:Cbc.Settings.app.name, $Global:Cbc.Settings.app.version)
    $ui.ContactResources.Children.Clear()
    foreach ($r in @($Global:Cbc.Settings.resources)) {
        $sp = New-Object System.Windows.Controls.StackPanel
        [void]$sp.Children.Add((New-CbcIcon -Key $r.icon -Size 24 -Foreground '#A78BFA'))
        $row = New-Object System.Windows.Controls.StackPanel
        $row.Orientation = 'Horizontal'
        $row.Margin = New-CbcThickness 0 14 0 0
        [void]$row.Children.Add((New-CbcText -Text $r.title -Size 15.5 -Weight 'Bold'))
        $ext = New-CbcIcon -Key 'IcoExternal' -Size 13 -Foreground '#A78BFA'
        $ext.Margin = New-CbcThickness 8 0 0 0
        [void]$row.Children.Add($ext)
        [void]$sp.Children.Add($row)
        $d = New-CbcText -Text $r.description -Size 12.5 -Foreground 'TextSecondary' -Wrap
        $d.Margin = New-CbcThickness 0 6 0 0
        [void]$sp.Children.Add($d)
        $btn = New-Object System.Windows.Controls.Button
        $btn.Style = Get-CbcResource 'CardButton'
        $btn.Content = $sp
        $btn.Tag = [string]$r.url
        $btn.Margin = New-CbcThickness 0 0 18 0
        $btn.Add_Click({ Open-CbcUrl ([string]$this.Tag) })
        [void]$ui.ContactResources.Children.Add($btn)
    }
    Initialize-CbcSupport
}

# ---------------------------------------------------------------------
#  DÉPANNAGE
# ---------------------------------------------------------------------
function Initialize-CbcTroubleshootPage {
    $ui = $Global:Cbc.UI
    $cfg = $Global:Cbc.Catalogs.Troubleshoot
    $ui.TroubleSections.Children.Clear()
    $Global:Cbc.FeatureChecks.Clear()
    $Global:Cbc.DynamicButtons['Troubleshoot'] = New-Object System.Collections.ArrayList
    if (-not $cfg) { return }

    # Prêt en cas de panne et clé de secours (src\UI\UI.Rescue.ps1)
    [void]$ui.TroubleSections.Children.Add((New-CbcReadySection))

    # Assistance à distance
    $remote = New-Object System.Windows.Controls.StackPanel
    [void]$remote.Children.Add((New-CbcText -Text ([string]$cfg.remoteHelp) -Size 13 -Foreground '#A1A1AA' -Wrap))
    $tools = New-Object System.Windows.Controls.WrapPanel
    $tools.Margin = New-CbcThickness 0 16 0 0
    $tools.ItemWidth = 340
    foreach ($tool in @($cfg.remote)) {
        $open = New-CbcButton -Text 'Ouvrir' -Style 'PillButton' -Icon 'IcoPlay' -IconSize 13
        $open.Tag = $tool
        $open.Add_Click({ Open-CbcRemoteTool $this.Tag })
        $install = New-CbcButton -Text 'Installer' -Style 'PillButton' -Icon 'IcoDownload' -IconSize 13
        $install.Tag = $tool
        $install.Add_Click({ Install-CbcRemoteTool $this.Tag })
        [void]$Global:Cbc.DynamicButtons['Troubleshoot'].Add($install)
        [void]$tools.Children.Add((New-CbcActionCard -Icon ([string]$tool.icon) -Gradient ([string]$tool.gradient) -Title ([string]$tool.name) -Description ([string]$tool.desc) -Buttons @($open, $install)))
    }
    [void]$remote.Children.Add($tools)
    $card = New-CbcCategoryCard -Title 'Assistance à distance' -Icon 'IcoChat' -Gradient 'GradBlue' -Body $remote
    [void]$ui.TroubleSections.Children.Add($card.Card)

    # Réparations rapides (avec « Dernière fois », tiré du carnet d'entretien)
    $Global:Cbc.FixLastTexts = @{}
    $fixes = New-Object System.Windows.Controls.WrapPanel
    $fixes.ItemWidth = 340
    foreach ($fix in @($cfg.fixes)) {
        $run = New-CbcButton -Text 'Lancer' -Style 'PillButton' -Icon 'IcoPlay' -IconSize 13
        $run.Tag = $fix
        $run.Add_Click({ Invoke-CbcRunFix $this.Tag })
        [void]$Global:Cbc.DynamicButtons['Troubleshoot'].Add($run)
        $meta = [string](Get-CbcProp $fix 'duration' '')
        if (Get-CbcProp $fix 'reboot' $false) { $meta = ('{0} · redémarrage' -f $meta) }
        $last = New-CbcText -Text '' -Size 11.5 -Foreground 'TextMuted' -Wrap
        $last.Margin = New-CbcThickness 0 6 0 0
        $Global:Cbc.FixLastTexts[[string]$fix.id] = $last
        [void]$fixes.Children.Add((New-CbcActionCard -Icon ([string]$fix.icon) -Gradient ([string]$fix.gradient) -Title ([string]$fix.name) -Description ([string]$fix.desc) -Buttons @($run) -Meta $meta -Extra $last))
    }
    $card = New-CbcCategoryCard -Title 'Réparations rapides' -Icon 'IcoLifebuoy' -Gradient 'GradRed' -Body $fixes
    [void]$ui.TroubleSections.Children.Add($card.Card)

    # Outils et panneaux Windows
    $panels = New-Object System.Windows.Controls.WrapPanel
    foreach ($panel in @($cfg.panels)) {
        $btn = New-CbcButton -Text ([string]$panel.name) -Style 'PillButton' -Icon ([string]$panel.icon) -IconSize 14
        $btn.Tag = $panel
        $btn.Margin = New-CbcThickness 0 0 10 10
        $btn.Add_Click({ Open-CbcPanel $this.Tag })
        [void]$panels.Children.Add($btn)
    }
    $card = New-CbcCategoryCard -Title 'Outils et panneaux Windows' -Icon 'IcoToolbox' -Gradient 'GradSlate' -Body $panels
    [void]$ui.TroubleSections.Children.Add($card.Card)

    # Fonctionnalités Windows
    $featureBody = New-Object System.Windows.Controls.StackPanel
    $featureList = New-Object System.Windows.Controls.WrapPanel
    $featureList.ItemWidth = 420
    foreach ($feature in @($cfg.features)) {
        $cb = New-CbcCheckRow -Text ([string]$feature.name) -SubText ([string]$feature.desc) -Tag $feature
        $cb.Margin = New-CbcThickness 0 0 16 12
        [void]$featureList.Children.Add($cb)
        [void]$Global:Cbc.FeatureChecks.Add($cb)
    }
    [void]$featureBody.Children.Add($featureList)
    $activate = New-CbcButton -Text 'Activer la sélection' -Style 'PrimaryButton' -Icon 'IcoCheck'
    $activate.HorizontalAlignment = 'Left'
    $activate.Margin = New-CbcThickness 0 6 0 0
    $activate.Add_Click({ Invoke-CbcInstallFeatures })
    [void]$Global:Cbc.DynamicButtons['Troubleshoot'].Add($activate)
    [void]$featureBody.Children.Add($activate)
    $card = New-CbcCategoryCard -Title 'Fonctionnalités Windows' -Icon 'IcoSparkle' -Gradient 'GradViolet' -Body $featureBody
    [void]$ui.TroubleSections.Children.Add($card.Card)
}

# Petite carte : icône, titre, description, boutons et mention (durée…)
function New-CbcActionCard {
    param([string]$Icon, [string]$Gradient, [string]$Title, [string]$Description, [object[]]$Buttons = @(), [string]$Meta = '', [object]$Extra = $null)
    $border = New-Object System.Windows.Controls.Border
    $border.CornerRadius = New-Object System.Windows.CornerRadius(14)
    $border.Background = Get-CbcResource 'RowBg'
    $border.BorderBrush = Get-CbcResource 'RowBorder'
    $border.BorderThickness = New-Object System.Windows.Thickness(1)
    $border.Padding = New-CbcThickness 16 14 16 14
    $border.Margin = New-CbcThickness 0 0 14 14
    $grid = New-Object System.Windows.Controls.Grid
    $c0 = New-Object System.Windows.Controls.ColumnDefinition
    $c0.Width = [System.Windows.GridLength]::Auto
    $c1 = New-Object System.Windows.Controls.ColumnDefinition
    [void]$grid.ColumnDefinitions.Add($c0)
    [void]$grid.ColumnDefinitions.Add($c1)
    $tile = New-CbcIconTile -Icon $Icon -Gradient $Gradient -Size 40 -IconSize 19 -Radius 11
    $tile.VerticalAlignment = 'Top'
    [void]$grid.Children.Add($tile)
    $info = New-Object System.Windows.Controls.StackPanel
    $info.Margin = New-CbcThickness 14 0 0 0
    [System.Windows.Controls.Grid]::SetColumn($info, 1)
    [void]$info.Children.Add((New-CbcText -Text $Title -Size 14.5 -Weight 'SemiBold' -Wrap))
    $desc = New-CbcText -Text $Description -Size 12.5 -Foreground '#A1A1AA' -Wrap
    $desc.Margin = New-CbcThickness 0 4 0 0
    [void]$info.Children.Add($desc)
    if ($Extra) { [void]$info.Children.Add($Extra) }
    $row = New-Object System.Windows.Controls.WrapPanel
    $row.Margin = New-CbcThickness 0 12 0 0
    foreach ($button in @($Buttons)) {
        if (-not $button) { continue }
        $button.Margin = New-CbcThickness 0 0 8 0
        [void]$row.Children.Add($button)
    }
    if ($Meta) {
        $metaText = New-CbcText -Text $Meta -Size 12 -Foreground '#71717A'
        $metaText.Margin = New-CbcThickness 4 0 0 0
        [void]$row.Children.Add($metaText)
    }
    [void]$info.Children.Add($row)
    [void]$grid.Children.Add($info)
    $border.Child = $grid
    return $border
}

function Get-CbcSelectedFeatures {
    $selected = New-Object System.Collections.ArrayList
    foreach ($cb in $Global:Cbc.FeatureChecks) {
        if ($cb.IsChecked -eq $true) { [void]$selected.Add($cb.Tag) }
    }
    return $selected.ToArray()
}
