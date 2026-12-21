# =====================================================================
#  Click by Chris Tools - Page « Mon matériel » (interface)
#  Vérifications pour jouer et travailler confortablement, puis une carte
#  par composant : processeur, carte graphique, mémoire, écran, avec ce
#  qui est compatible pour l'améliorer. Relevé : src\Engine\Hardware.ps1
#  (pendant l'analyse du PC) ; textes : config\materiel.json.
#  L'outil explique et vérifie, il ne modifie jamais le matériel.
# =====================================================================

function Initialize-CbcHardwarePage {
    $Global:Cbc.UI.HardwareSections.Children.Clear()
    [void]$Global:Cbc.UI.HardwareSections.Children.Add((New-CbcNote -Text "Analyse du PC en cours… Les conseils pour ce matériel s'afficheront ici." -Color '#60A5FA' -Icon 'IcoInfo'))
}

# Ligne de vérification (même présentation que « Prêt en cas de panne »)
function New-CbcCheckItem {
    param([string]$State, [string]$Title, [string]$Text, [string]$Label = '', [string]$Url = '', [string]$Page = '')
    return [pscustomobject]@{ State = $State; Title = $Title; Text = $Text; Label = $Label; Url = $Url; Page = $Page; Ids = @() }
}

# Famille de la carte graphique dans le catalogue (DLSS, FSR, XeSS…)
function Get-CbcGpuFamily {
    param([string]$Name)
    foreach ($f in @(Get-CbcProp $Global:Cbc.Catalogs.Hardware 'gpuFamilies' @())) {
        try { if ($Name -match [string]$f.match) { return $f } } catch { }
    }
    return $null
}

function Get-CbcSocketText {
    param([string]$Socket)
    if (-not $Socket) { return '' }
    foreach ($s in @(Get-CbcProp $Global:Cbc.Catalogs.Hardware 'sockets' @())) {
        try { if ($Socket -match [string]$s.match) { return [string]$s.text } } catch { }
    }
    return ''
}

# Vérifications : état réel du PC, avec un bouton quand Windows a le réglage
function Get-CbcHardwareChecks {
    $hw = Get-CbcProp $Global:Cbc.Health 'Hardware' $null
    $info = $Global:Cbc.SystemInfo
    $list = New-Object System.Collections.ArrayList
    if (-not $hw) { return $list.ToArray() }
    $laptop = [bool](Get-CbcProp $info 'IsLaptop' $false)

    # PC fixe : écran principal branché sur la carte mère alors qu'il y a une carte graphique (erreur très courante)
    $dedicated = @($hw.Gpus | Where-Object { -not $_.Integrated })
    if (-not $laptop -and $dedicated.Count -gt 0) {
        foreach ($d in @($hw.Displays | Where-Object { $_.Primary })) {
            $on = @($hw.Gpus | Where-Object { [string]$_.Name -eq [string]$d.Adapter }) | Select-Object -First 1
            if ($on -and [bool]$on.Integrated) {
                [void]$list.Add((New-CbcCheckItem 'todo' 'Branchement de l''écran' ('L''écran principal est branché sur la carte mère (puce {0}) alors que le PC a une carte graphique ({1}) : branchez-le sur une sortie de la carte graphique, les prises alignées à l''horizontale plus bas à l''arrière du boîtier. Sinon les jeux tournent moins bien.' -f $on.Name, $dedicated[0].Name)))
            }
        }
    }

    # Fréquence de chaque écran
    $n = 0
    foreach ($d in @($hw.Displays)) {
        $n++
        $title = "Fréquence de l'écran"
        if (@($hw.Displays).Count -gt 1) { $title = "Fréquence de l'écran {0}" -f $n }
        if ([int]$d.MaxHz -ge [int]$d.Hz + 10 -and [int]$d.MaxHz -ge 75) {
            $text = 'Réglé à {0} Hz alors qu''il peut afficher {1} Hz : l''image sera bien plus fluide (jeux, souris, défilement).' -f $d.Hz, $d.MaxHz
            if ($laptop) { $text = '{0} Sur batterie, certains PC portables passent exprès à {1} Hz pour économiser : vérifiez une fois branché.' -f $text, $d.Hz }
            [void]$list.Add((New-CbcCheckItem 'todo' $title $text 'Régler' 'ms-settings:display-advanced'))
        }
        else {
            [void]$list.Add((New-CbcCheckItem 'ok' $title ('{0} Hz en {1} × {2} : le maximum de l''écran à cette définition.' -f $d.Hz, $d.Width, $d.Height)))
        }
    }

    # Mémoire : double canal et vitesse
    $ram = $hw.Ram
    $sticks = @($ram.Sticks)
    if ([bool]$ram.Soldered) {
        [void]$list.Add((New-CbcCheckItem 'ok' 'Mémoire' ('{0} Go de {1} soudés à la carte mère, à {2} MT/s : déjà sur plusieurs canaux, rien à régler.' -f $ram.TotalGB, $ram.Type, $ram.Configured)))
    }
    elseif ($sticks.Count -eq 1 -and [int]$ram.Slots -ge 2) {
        [void]$list.Add((New-CbcCheckItem 'todo' 'Mémoire en double canal' ('Une seule barrette ({0} Go) : la mémoire travaille sur un seul canal. Une 2e barrette identique peut nettement améliorer les jeux (voir « Mémoire » plus bas).' -f $sticks[0].SizeGB)))
    }
    elseif ([bool]$ram.SameChannel) {
        [void]$list.Add((New-CbcCheckItem 'todo' 'Mémoire en double canal' ('Les {0} barrettes sont sur le même canal : placez-les dans les emplacements conseillés par le manuel de la carte mère (souvent A2 et B2).' -f $sticks.Count)))
    }
    elseif ($sticks.Count -ge 2) {
        [void]$list.Add((New-CbcCheckItem 'ok' 'Mémoire en double canal' ('{0} barrettes : la mémoire peut travailler sur deux canaux.' -f $sticks.Count)))
    }
    elseif ($sticks.Count -eq 1) {
        [void]$list.Add((New-CbcCheckItem 'info' 'Mémoire en double canal' 'Une seule barrette et pas d''autre emplacement trouvé : sur beaucoup de PC portables, une partie de la mémoire est soudée.'))
    }
    $configured = [int]$ram.Configured
    if ($configured -gt 0 -and -not [bool]$ram.Soldered) {
        if ([int]$ram.Rated -gt $configured + 100) {
            if ($laptop) {
                [void]$list.Add((New-CbcCheckItem 'info' 'Vitesse de la mémoire' ('{0} MT/s (barrettes prévues pour {1} MT/s) : sur un PC portable, la vitesse est fixée par le processeur et le BIOS. Rien à régler.' -f $configured, $ram.Rated)))
            }
            elseif (Test-CbcRamLocked -Cpu $hw.Cpu -Board $hw.Board) {
                [void]$list.Add((New-CbcCheckItem 'info' 'Vitesse de la mémoire' ('{0} MT/s (barrettes prévues pour {1} MT/s) : la carte mère {2} bloque la mémoire à la vitesse officielle du processeur, le profil XMP n''y est pas disponible. Rien à régler.' -f $configured, $ram.Rated, $hw.Board.Chipset)))
            }
            else {
                $text = '{0} MT/s alors que les barrettes sont prévues pour {1} MT/s : activez le profil XMP (Intel) ou EXPO (AMD) dans le BIOS.' -f $configured, $ram.Rated
                if ([bool]$hw.Board.Oem) { $text = '{0} MT/s alors que les barrettes sont prévues pour {1} MT/s : activez le profil XMP (Intel) ou EXPO (AMD) dans le BIOS, s''il le propose (souvent absent sur les PC de marque).' -f $configured, $ram.Rated }
                [void]$list.Add((New-CbcCheckItem 'todo' 'Vitesse de la mémoire' $text))
            }
        }
        elseif ([int]$ram.Smbios -gt 0 -and $configured -gt [int]$ram.Smbios + 100) {
            [void]$list.Add((New-CbcCheckItem 'ok' 'Vitesse de la mémoire' ('{0} MT/s : le profil XMP ou EXPO est activé.' -f $configured)))
        }
        else {
            [void]$list.Add((New-CbcCheckItem 'ok' 'Vitesse de la mémoire' ('{0} MT/s, la vitesse prévue pour ces barrettes.' -f $configured)))
        }
    }

    # Carte graphique dédiée : pilote, planification GPU, Resizable BAR
    $gpu = @($hw.Gpus | Where-Object { -not $_.Integrated }) | Select-Object -First 1
    $settings = $hw.Settings
    if ($gpu) {
        $age = $null
        if ([string]$gpu.DriverDate) {
            try { $age = ((Get-Date) - [datetime]::ParseExact([string]$gpu.DriverDate, 'dd/MM/yyyy', [Globalization.CultureInfo]::InvariantCulture)).TotalDays } catch { $age = $null }
        }
        if ($null -ne $age -and $age -gt 365) {
            [void]$list.Add((New-CbcCheckItem 'todo' 'Pilote de la carte graphique' ('Pilote du {0} : plus d''un an. Les nouveaux pilotes améliorent les jeux récents.' -f $gpu.DriverDate) 'Voir les pilotes' '' 'Drivers'))
        }
        elseif ($null -ne $age) {
            [void]$list.Add((New-CbcCheckItem 'ok' 'Pilote de la carte graphique' ('Pilote du {0}.' -f $gpu.DriverDate)))
        }
        $frameGen = ([string]$gpu.Name -match 'RTX\s*[45]0\d\d')
        switch ([string]$settings.Hags) {
            'on' { [void]$list.Add((New-CbcCheckItem 'ok' 'Planification GPU accélérée' 'Activée.')) }
            'off' {
                if ($frameGen) { [void]$list.Add((New-CbcCheckItem 'todo' 'Planification GPU accélérée' 'Désactivée : elle est nécessaire à la génération d''images DLSS de cette carte.' 'Ouvrir le réglage' 'ms-settings:display-advancedgraphics')) }
                else { [void]$list.Add((New-CbcCheckItem 'info' 'Planification GPU accélérée' 'Désactivée : facultative pour cette carte, à tester jeu par jeu.' 'Ouvrir le réglage' 'ms-settings:display-advancedgraphics')) }
            }
        }
        if ([string]$gpu.Vendor -eq 'NVIDIA' -and [string]$gpu.Name -match 'RTX\s*[345]0\d\d') {
            switch ([string]$gpu.ReBar) {
                'on' { [void]$list.Add((New-CbcCheckItem 'ok' 'Resizable BAR' 'Activé : la carte graphique accède à toute sa mémoire d''un coup.')) }
                'off' { [void]$list.Add((New-CbcCheckItem 'info' 'Resizable BAR' 'Désactivé : quelques % de plus dans certains jeux en l''activant dans le BIOS (Above 4G Decoding et Re-Size BAR Support), si le BIOS le permet.')) }
            }
        }
    }
    $maxHz = 0
    foreach ($d in @($hw.Displays)) { if ([int]$d.MaxHz -gt $maxHz) { $maxHz = [int]$d.MaxHz } }
    if ($maxHz -gt 60) {
        switch ([string]$settings.Vrr) {
            'on' { [void]$list.Add((New-CbcCheckItem 'ok' 'Fréquence variable (VRR)' 'Activée dans Windows : avec un écran G-SYNC ou FreeSync, les jeux restent fluides même quand les images par seconde varient.')) }
            'off' { [void]$list.Add((New-CbcCheckItem 'info' 'Fréquence variable (VRR)' 'Désactivée dans Windows : à activer si l''écran est G-SYNC ou FreeSync (à activer aussi dans le menu de l''écran et dans le logiciel de la carte graphique).' 'Ouvrir le réglage' 'ms-settings:display-advancedgraphics')) }
            default { [void]$list.Add((New-CbcCheckItem 'info' 'Fréquence variable (VRR)' 'Si l''écran est G-SYNC ou FreeSync : vérifiez qu''elle est activée dans Windows, dans le menu de l''écran et dans le logiciel de la carte graphique.' 'Ouvrir le réglage' 'ms-settings:display-advancedgraphics')) }
        }
    }

    # Windows : mode Jeu, alimentation, intégrité de la mémoire
    if ([string]$settings.GameMode -eq 'off') {
        [void]$list.Add((New-CbcCheckItem 'todo' 'Mode Jeu de Windows' 'Désactivé : Windows ne donne pas la priorité au jeu.' 'Voir l''optimisation' '' 'Optimize'))
    }
    else { [void]$list.Add((New-CbcCheckItem 'ok' 'Mode Jeu de Windows' 'Activé.')) }
    $power = Get-CbcProp $Global:Cbc.Health 'PowerScheme' $null
    if ($laptop) {
        [void]$list.Add((New-CbcCheckItem 'info' 'Alimentation du PC portable' 'Pour jouer : branchez le chargeur et choisissez le mode Performances dans l''utilitaire du fabricant (Armoury Crate, Lenovo Vantage, OMEN Gaming Hub, MSI Center…).'))
    }
    elseif ($power -and [string]$power.Guid -eq (Get-CbcPowerSchemeGuid 'SCHEME_MAX')) {
        [void]$list.Add((New-CbcCheckItem 'todo' "Plan d'alimentation" ('« {0} » bride le processeur sur ce PC fixe.' -f $power.Name) 'Voir l''optimisation' '' 'Optimize'))
    }
    elseif ($power -and $power.Name) {
        [void]$list.Add((New-CbcCheckItem 'ok' "Plan d'alimentation" ('« {0} ».' -f $power.Name)))
    }
    switch ([string]$settings.Hvci) {
        'on' { [void]$list.Add((New-CbcCheckItem 'ok' 'Intégrité de la mémoire' 'Activée : elle protège Windows contre des attaques, pour au plus quelques % de moins en jeu. Conseil : la laisser activée.' 'Voir le réglage' 'windowsdefender://coreisolation')) }
        'off' { [void]$list.Add((New-CbcCheckItem 'info' 'Intégrité de la mémoire' 'Désactivée : Windows est moins protégé contre certaines attaques. Conseil : la réactiver, sauf si un pilote ou un jeu précis l''empêche.' 'Voir le réglage' 'windowsdefender://coreisolation')) }
    }
    return $list.ToArray()
}

# Conseils pour le processeur, selon le modèle et la carte mère
function Get-CbcCpuAdvice {
    param($Cpu, $Board, [bool]$Laptop)
    $tips = New-Object System.Collections.Generic.List[string]
    if (-not $Cpu -or -not $Cpu.Name) { return $tips.ToArray() }
    $chipset = [string]$Board.Chipset
    if ($Laptop -or [bool]$Cpu.Mobile) {
        [void]$tips.Add("Processeur de PC portable : pour jouer, branchez le chargeur et choisissez le mode Performances dans l'utilitaire du fabricant.")
        [void]$tips.Add('Au-delà de 90 °C, il ralentit pour se protéger : un nettoyage des ventilateurs (et un support ventilé) aide beaucoup.')
    }
    elseif ([string]$Cpu.Vendor -eq 'Intel') {
        if ([bool]$Cpu.Unlocked -and $chipset -match '^Z') { [void]$tips.Add(("Processeur débloqué (K) sur carte mère {0} : l'overclocking est possible dans le BIOS, avec un bon refroidissement. À faire pas à pas, en testant la stabilité." -f $chipset)) }
        elseif ([bool]$Cpu.Unlocked -and $chipset) { [void]$tips.Add(('Processeur débloqué (K), mais la carte mère {0} ne permet pas de l''overclocker (il faut un chipset Z) : il tourne déjà à sa vitesse prévue.' -f $chipset)) }
        elseif ([bool]$Cpu.Unlocked) { [void]$tips.Add('Processeur débloqué (K) : l''overclocking n''est possible qu''avec une carte mère à chipset Z (Z790, Z890…), à vérifier sur sa fiche.') }
        else { [void]$tips.Add('Processeur verrouillé (sans K) : pas d''overclocking possible. Pour qu''il garde sa vitesse maximale : un bon ventirad et le plan « Performances élevées » (page Optimisation).') }
        [void]$tips.Add('En jeu, en dessous de 85 °C c''est confortable ; vers 100 °C, il ralentit pour se protéger.')
        if (@(13, 14) -contains [int]$Cpu.Gen -and [string]$Cpu.Family -match 'i[579]' -and [string]$Cpu.Suffix -notmatch 'T') {
            [void]$tips.Add('Important : mettez le BIOS à jour (site du fabricant de la carte mère). Intel a corrigé un défaut qui peut abîmer avec le temps certains processeurs de 13e et 14e génération.')
        }
    }
    elseif ([string]$Cpu.Vendor -eq 'AMD') {
        if ([bool]$Cpu.X3D) { [void]$tips.Add('Processeur X3D, conçu pour le jeu : gardez les réglages d''origine et installez le pilote chipset AMD à jour (il répartit les jeux sur les bons cœurs).') }
        elseif ($chipset -match '^A\d') { [void]$tips.Add(('Carte mère {0} : l''overclocking du processeur n''y est pas prévu (PBO souvent absent ou limité). Il tourne à sa vitesse prévue, c''est très bien ainsi.' -f $chipset)) }
        else { [void]$tips.Add('Processeur débloqué : dans le BIOS, PBO (Precision Boost Overdrive) et Curve Optimizer peuvent gagner quelques % ou faire baisser la température. Réglages avancés, à faire pas à pas.') }
        [void]$tips.Add('Installez le pilote chipset AMD à jour (site d''AMD) : il améliore la gestion de l''énergie de Windows.')
    }
    if ([bool]$Board.Oem -and -not $Laptop) { [void]$tips.Add('PC de marque : son BIOS est souvent simplifié (pas d''overclocking, et parfois pas de profil XMP pour la mémoire).') }
    [void]$tips.Add('Pour voir les températures : HWiNFO (page Applications, catégorie Diagnostic matériel).')
    return $tips.ToArray()
}

# Texte d'une carte : plusieurs paragraphes
function New-CbcParagraphs {
    param([string[]]$Lines, [string]$Color = '#D4D4D8')
    $sp = New-Object System.Windows.Controls.StackPanel
    foreach ($l in @($Lines | Where-Object { $_ })) {
        $row = New-Object System.Windows.Controls.Grid
        $row.Margin = New-CbcThickness 0 3 0 5
        $c0 = New-Object System.Windows.Controls.ColumnDefinition
        $c0.Width = New-Object System.Windows.GridLength(20)
        $c1 = New-Object System.Windows.Controls.ColumnDefinition
        [void]$row.ColumnDefinitions.Add($c0)
        [void]$row.ColumnDefinitions.Add($c1)
        $dot = New-Object System.Windows.Shapes.Ellipse
        $dot.Width = 6
        $dot.Height = 6
        $dot.Fill = Get-CbcBrush '#A78BFA'
        $dot.VerticalAlignment = 'Top'
        $dot.Margin = New-CbcThickness 2 7 0 0
        [void]$row.Children.Add($dot)
        $t = New-CbcText -Text $l -Size 13 -Foreground $Color -Wrap
        $t.VerticalAlignment = 'Top'
        [System.Windows.Controls.Grid]::SetColumn($t, 1)
        [void]$row.Children.Add($t)
        [void]$sp.Children.Add($row)
    }
    return $sp
}

# Ligne « libellé : valeur » (la valeur passe à la ligne si elle est longue)
function New-CbcHwLine {
    param([string]$Label, [string]$Value)
    $grid = New-Object System.Windows.Controls.Grid
    $grid.Margin = New-CbcThickness 0 0 0 7
    $c0 = New-Object System.Windows.Controls.ColumnDefinition
    $c0.Width = New-Object System.Windows.GridLength(170)
    $c1 = New-Object System.Windows.Controls.ColumnDefinition
    [void]$grid.ColumnDefinitions.Add($c0)
    [void]$grid.ColumnDefinitions.Add($c1)
    $l = New-CbcText -Text $Label -Size 12.5 -Foreground 'TextMuted' -Wrap
    $l.VerticalAlignment = 'Top'
    [void]$grid.Children.Add($l)
    $shown = $Value
    if (-not $shown) { $shown = 'Inconnu' }
    $v = New-CbcText -Text $shown -Size 13 -Weight 'SemiBold' -Wrap
    $v.VerticalAlignment = 'Top'
    [System.Windows.Controls.Grid]::SetColumn($v, 1)
    [void]$grid.Children.Add($v)
    return $grid
}

# Sous-titre dans une carte
function New-CbcSubTitle {
    param([string]$Text)
    $t = New-CbcText -Text $Text -Size 13.5 -Weight 'Bold'
    $t.Margin = New-CbcThickness 0 14 0 6
    return $t
}

# Carte Mémoire : chaque barrette et la barrette compatible à ajouter
function Add-CbcRamSticks {
    param($Body, $Ram, [bool]$Laptop, $Panel)
    $sticks = @($Ram.Sticks)
    [void]$Body.Children.Add((New-CbcHwLine -Label 'Emplacements' -Value ('{0} utilisé(s) sur {1}' -f $sticks.Count, [Math]::Max([int]$Ram.Slots, $sticks.Count))))
    $i = 0
    foreach ($s in $sticks) {
        $i++
        $speed = '{0} MT/s' -f $s.Configured
        if ([int]$s.Rated -gt 0) { $speed = '{0} (prévue pour {1})' -f $speed, $s.Rated }
        $value = Join-CbcParts -Parts @(('{0} Go' -f $s.SizeGB), $speed, [string]$s.Brand, [string]$s.Part, [string]$s.Slot)
        [void]$Body.Children.Add((New-CbcHwLine -Label ('Barrette {0}' -f $i) -Value $value))
    }
    $tips = New-Object System.Collections.Generic.List[string]
    $free = [int]$Ram.Slots - $sticks.Count
    $form = 'PC fixe (DIMM)'
    if ([string]$Ram.FormFactor -eq 'SO-DIMM' -or $Laptop) { $form = 'PC portable (SO-DIMM)' }
    $speedWanted = [int]$Ram.Configured
    if ([int]$Ram.Rated -gt $speedWanted) { $speedWanted = [int]$Ram.Rated }
    if ($sticks.Count -ge 1 -and $free -ge 1) {
        $same = $sticks[0]
        $ref = ''
        if ([string]$same.Part) { $ref = ', idéalement la même référence ({0})' -f $same.Part }
        $typeText = [string]$Ram.Type
        if (-not $typeText) { $typeText = 'même type' }
        $speedText = ''
        if ($speedWanted -gt 0) { $speedText = ' à {0} MT/s' -f $speedWanted }
        [void]$tips.Add(('Compatible : {0} Go de {1}{2}, format {3}{4}. {5} emplacement(s) libre(s).' -f $same.SizeGB, $typeText, $speedText, $form, $ref, $free))
    }
    if ($sticks.Count -eq 1 -and $free -ge 1) { [void]$tips.Add('Une 2e barrette identique fait passer la mémoire en double canal : c''est souvent l''amélioration la moins chère et la plus efficace pour les jeux.') }
    if ([bool]$Ram.Mixed) { [void]$tips.Add('Barrettes différentes : elles tournent toutes à la vitesse de la plus lente, et le double canal n''est pas toujours complet.') }
    if ($free -le 0 -and $sticks.Count -ge 1) { [void]$tips.Add('Tous les emplacements sont pris : pour plus de mémoire, il faut remplacer les barrettes par des plus grandes (par paire identique).') }
    if ($Laptop) { [void]$tips.Add('Sur beaucoup de PC portables récents, la mémoire est soudée en partie ou en totalité : vérifiez la fiche du modèle avant d''acheter.') }
    if ($tips.Count -gt 0) {
        [void]$Body.Children.Add((New-CbcSubTitle "Compatible pour l'améliorer"))
        [void]$Body.Children.Add((New-CbcParagraphs -Lines $tips.ToArray()))
    }
    $card = New-CbcCategoryCard -Title 'Mémoire (RAM)' -Icon 'IcoMemory' -Gradient 'GradTeal' -Body $Body
    [void]$Panel.Children.Add($card.Card)
}

function Update-CbcHardwarePage {
    $panel = $Global:Cbc.UI.HardwareSections
    $panel.Children.Clear()
    $hw = Get-CbcProp $Global:Cbc.Health 'Hardware' $null
    $info = $Global:Cbc.SystemInfo
    if (-not $hw) {
        $text = "Analyse du PC en cours… Les conseils pour ce matériel s'afficheront ici."
        if ($Global:Cbc.AdviceTime) { $text = "Le relevé du matériel n'a pas abouti : cliquez sur « Réanalyser »." }
        [void]$panel.Children.Add((New-CbcNote -Text $text -Color '#60A5FA' -Icon 'IcoInfo'))
        return
    }
    $laptop = [bool](Get-CbcProp $info 'IsLaptop' $false)
    $maxHz = 0
    foreach ($d in @($hw.Displays)) { if ([int]$d.MaxHz -gt $maxHz) { $maxHz = [int]$d.MaxHz } }

    # 1. Vérifications
    $checks = @(Get-CbcHardwareChecks)
    $body = New-Object System.Windows.Controls.StackPanel
    $todo = @($checks | Where-Object { $_.State -eq 'todo' }).Count
    $summary = '✓ Tout ce qui a été vérifié est bien réglé.'
    $color = '#34D399'
    if ($todo -gt 0) { $summary = '{0} point(s) à régler pour profiter de tout le matériel.' -f $todo; $color = '#FBBF24' }
    $sum = New-CbcText -Text $summary -Size 13.5 -Weight 'SemiBold' -Foreground $color -Wrap
    $sum.Margin = New-CbcThickness 0 0 0 10
    [void]$body.Children.Add($sum)
    foreach ($c in $checks) { [void]$body.Children.Add((New-CbcReadyRow -Item $c)) }
    $card = New-CbcCategoryCard -Title 'Vérifications pour jouer et travailler confortablement' -Icon 'IcoCheckCircle' -Gradient 'GradGreen' -Body $body
    [void]$panel.Children.Add($card.Card)

    # 2. Processeur
    $cpu = $hw.Cpu
    $board = $hw.Board
    $body = New-Object System.Windows.Controls.StackPanel
    [void]$body.Children.Add((New-CbcHwLine -Label 'Modèle' -Value ([string]$cpu.Name)))
    [void]$body.Children.Add((New-CbcHwLine -Label 'Cœurs / threads' -Value ('{0} / {1}' -f $cpu.Cores, $cpu.Threads)))
    if ([int]$cpu.MaxMHz -gt 0) { [void]$body.Children.Add((New-CbcHwLine -Label 'Fréquence de base' -Value ('{0:N1} GHz' -f ([double]$cpu.MaxMHz / 1000)))) }
    if ([string]$cpu.Socket) { [void]$body.Children.Add((New-CbcHwLine -Label 'Socket' -Value ([string]$cpu.Socket))) }
    $boardText = ('{0} {1}' -f $board.Manufacturer, $board.Product).Trim()
    if ([string]$board.Chipset) { $boardText = '{0} (chipset {1})' -f $boardText, $board.Chipset }
    if ($boardText) { [void]$body.Children.Add((New-CbcHwLine -Label 'Carte mère' -Value $boardText)) }
    [void]$body.Children.Add((New-CbcSubTitle 'Bien régler ce processeur'))
    [void]$body.Children.Add((New-CbcParagraphs -Lines @(Get-CbcCpuAdvice -Cpu $cpu -Board $board -Laptop $laptop)))
    $socketText = Get-CbcSocketText ([string]$cpu.Socket)
    if ($socketText) {
        [void]$body.Children.Add((New-CbcSubTitle "Compatible pour l'améliorer"))
        [void]$body.Children.Add((New-CbcParagraphs -Lines @($socketText)))
    }
    $card = New-CbcCategoryCard -Title 'Processeur' -Icon 'IcoCpu' -Gradient 'GradBlue' -Body $body
    [void]$panel.Children.Add($card.Card)

    # 3. Carte(s) graphique(s)
    foreach ($g in @($hw.Gpus)) {
        $body = New-Object System.Windows.Controls.StackPanel
        [void]$body.Children.Add((New-CbcHwLine -Label 'Modèle' -Value ([string]$g.Name)))
        if ([int]$g.VramGB -gt 0) { [void]$body.Children.Add((New-CbcHwLine -Label 'Mémoire vidéo' -Value ('{0} Go' -f $g.VramGB))) }
        if ([string]$g.DriverVersion) { [void]$body.Children.Add((New-CbcHwLine -Label 'Pilote' -Value (Join-CbcParts -Parts @([string]$g.DriverVersion, [string]$g.DriverDate)))) }
        if ($null -ne $g.TempC) { [void]$body.Children.Add((New-CbcHwLine -Label 'Température' -Value ('{0} °C maintenant' -f $g.TempC))) }
        $family = Get-CbcGpuFamily ([string]$g.Name)
        if ($family) {
            [void]$body.Children.Add((New-CbcSubTitle ('{0} : ce qu''elle sait faire' -f $family.label)))
            [void]$body.Children.Add((New-CbcParagraphs -Lines @($family.features)))
        }
        $tips = New-Object System.Collections.Generic.List[string]
        if ($family -and [string]$family.tip) { [void]$tips.Add([string]$family.tip) }
        if ($maxHz -gt 75 -and -not [bool]$g.Integrated) {
            [void]$tips.Add(('Avec un écran G-SYNC ou FreeSync de {0} Hz : limitez les images par seconde à {1} (dans le jeu ou le logiciel de la carte) pour une image fluide sans déchirement.' -f $maxHz, ($maxHz - 3)))
        }
        if (-not [bool]$g.Integrated) {
            if ([bool]$g.Laptop) { [void]$tips.Add('Carte de PC portable : vérifiez que les jeux l''utilisent (Paramètres > Affichage > Graphiques) et, si l''utilitaire du fabricant le propose, activez le mode « GPU dédié » (MUX).') }
            else { [void]$tips.Add('Pour baisser la température et le bruit : un undervolt avec MSI Afterburner (page Applications, Diagnostic matériel) ou AMD Software (Réglage > Performances), souvent sans perte de performances. À faire pas à pas en testant la stabilité ; l''outil ne touche jamais à la carte.') }
        }
        if ($tips.Count -gt 0) {
            [void]$body.Children.Add((New-CbcSubTitle 'Conseils'))
            [void]$body.Children.Add((New-CbcParagraphs -Lines $tips.ToArray()))
        }
        $title = 'Carte graphique'
        if ([bool]$g.Integrated) { $title = 'Puce graphique intégrée' }
        $card = New-CbcCategoryCard -Title $title -Icon 'IcoGpu' -Gradient 'GradViolet' -Body $body
        [void]$panel.Children.Add($card.Card)
    }

    # 4. Mémoire
    $ram = $hw.Ram
    $sticks = @($ram.Sticks)
    $body = New-Object System.Windows.Controls.StackPanel
    [void]$body.Children.Add((New-CbcHwLine -Label 'Total' -Value (Join-CbcParts -Parts @(('{0} Go' -f $ram.TotalGB), [string]$ram.Type, [string]$ram.FormFactor))))
    if ([bool]$ram.Soldered) {
        [void]$body.Children.Add((New-CbcHwLine -Label 'Vitesse' -Value ('{0} MT/s' -f $ram.Configured)))
        [void]$body.Children.Add((New-CbcSubTitle "Compatible pour l'améliorer"))
        [void]$body.Children.Add((New-CbcParagraphs -Lines @('Mémoire soudée à la carte mère (LPDDR) : elle ne peut être ni changée ni complétée. Rapide et économe, elle travaille déjà sur plusieurs canaux.')))
        $card = New-CbcCategoryCard -Title 'Mémoire (RAM)' -Icon 'IcoMemory' -Gradient 'GradTeal' -Body $body
        [void]$panel.Children.Add($card.Card)
    }
    else { Add-CbcRamSticks -Body $body -Ram $ram -Laptop $laptop -Panel $panel }

    # 5. Écrans
    $displays = @($hw.Displays)
    if ($displays.Count -gt 0) {
        $body = New-Object System.Windows.Controls.StackPanel
        $names = @($hw.Monitors)
        $n = 0
        foreach ($d in $displays) {
            $n++
            $label = 'Écran {0}' -f $n
            if ($d.Primary) { $label = '{0} (principal)' -f $label }
            $value = '{0} × {1} à {2} Hz' -f $d.Width, $d.Height, $d.Hz
            if ([int]$d.MaxHz -gt [int]$d.Hz) { $value = '{0} (jusqu''à {1} Hz possible)' -f $value, $d.MaxHz }
            if ([int]$d.MaxWidth * [int]$d.MaxHeight -gt [int]$d.Width * [int]$d.Height) { $value = '{0} · définition maximale {1} × {2}' -f $value, $d.MaxWidth, $d.MaxHeight }
            if ($displays.Count -eq 1 -and $names.Count -eq 1) { $value = '{0} · {1}' -f $names[0], $value }
            [void]$body.Children.Add((New-CbcHwLine -Label $label -Value $value))
        }
        if ($displays.Count -gt 1 -and $names.Count -gt 0) { [void]$body.Children.Add((New-CbcHwLine -Label 'Modèles' -Value ($names -join ', '))) }
        $tips = @('La fréquence se règle dans Paramètres > Affichage > Affichage avancé. Si la valeur maximale n''apparaît pas : câble DisplayPort (ou HDMI 2.0 et plus) et écran branché sur la carte graphique, pas sur la carte mère.')
        $card = New-CbcCategoryCard -Title 'Écran' -Icon 'IcoMonitor' -Gradient 'GradSlate' -Body $body
        [void]$body.Children.Add((New-CbcSubTitle 'Conseil'))
        [void]$body.Children.Add((New-CbcParagraphs -Lines $tips))
        [void]$panel.Children.Add($card.Card)
    }

    # 6. Améliorer ce PC avec Click by Chris
    $body = New-Object System.Windows.Controls.StackPanel
    [void]$body.Children.Add((New-CbcText -Text ([string](Get-CbcProp $Global:Cbc.Catalogs.Hardware 'upgrade' '')) -Size 13 -Foreground '#D4D4D8' -Wrap))
    $first = New-Object System.Collections.Generic.List[string]
    if (-not (Get-CbcProp $info 'SystemDiskIsSsd' $false) -and [string](Get-CbcProp $info 'StorageDetail' '') -match 'HDD') { [void]$first.Add('Windows est sur un disque dur : passer à un SSD est l''amélioration la plus visible (démarrage et logiciels plusieurs fois plus rapides).') }
    if ([int]$ram.TotalGB -gt 0 -and [int]$ram.TotalGB -lt 16) { [void]$first.Add(('{0} Go de mémoire : passer à 16 Go rend le PC plus à l''aise avec les jeux récents et les nombreux onglets.' -f $ram.TotalGB)) }
    if ($first.Count -gt 0) {
        [void]$body.Children.Add((New-CbcSubTitle 'Par quoi commencer sur ce PC'))
        [void]$body.Children.Add((New-CbcParagraphs -Lines $first.ToArray()))
    }
    $checklist = @(Get-CbcProp $Global:Cbc.Catalogs.Hardware 'checklist' @())
    if ($checklist.Count -gt 0) {
        [void]$body.Children.Add((New-CbcSubTitle 'À vérifier avant d''acheter une pièce'))
        [void]$body.Children.Add((New-CbcParagraphs -Lines $checklist))
    }
    $ask = New-CbcButton -Text 'Demander conseil' -Style 'PrimaryButton' -Icon 'IcoChat'
    $ask.HorizontalAlignment = 'Left'
    $ask.Margin = New-CbcThickness 0 12 0 0
    $ask.Add_Click({ Open-CbcSupportWithSummary })
    [void]$body.Children.Add($ask)
    $card = New-CbcCategoryCard -Title 'Améliorer ce PC' -Icon 'IcoSparkle' -Gradient 'GradOrange' -Body $body
    [void]$panel.Children.Add($card.Card)
}
