# =====================================================================
#  Click by Chris Tools - Demande d'aide (tickets) et statistiques anonymes
#  Tout passe par le relais Click by Chris (Cloudflare), qui transmet au
#  serveur Discord : config\settings.json > support > relayUrl.
#  Les statistiques ne partent qu'avec l'accord de l'utilisateur et ne
#  contiennent ni nom, ni nom du PC, ni fichier. Envois sans attente :
#  l'interface ne se fige jamais, même sans connexion.
# =====================================================================

# ---------- Réglages de l'utilisateur (config\settings.user.json) ----------
function Get-CbcUserSettings {
    $data = @{}
    $file = Join-Path $Global:Cbc.Root 'config\settings.user.json'
    if (Test-Path -LiteralPath $file) {
        try {
            $obj = Read-CbcJson $file
            if ($obj) { foreach ($p in $obj.PSObject.Properties) { $data[$p.Name] = $p.Value } }
        }
        catch { }
    }
    return $data
}

# Met à jour une seule section sans effacer les autres (chemins, confidentialité…)
function Save-CbcUserSetting {
    param([string]$Section, $Value)
    $data = Get-CbcUserSettings
    $data[$Section] = $Value
    Save-CbcJson -Object $data -Path (Join-Path $Global:Cbc.Root 'config\settings.user.json')
}

# ---------- Relais ----------
function Get-CbcRelayUrl {
    $support = Get-CbcProp $Global:Cbc.Settings 'support' $null
    $url = ([string](Get-CbcProp $support 'relayUrl' '')).Trim()
    if ($url -notmatch '^https://\S+$') { return '' }
    return $url.TrimEnd('/')
}

function Get-CbcAppInfo {
    return [ordered]@{ version = [string]$Global:Cbc.Settings.app.version; demo = [bool]$Global:Cbc.Demo }
}

function Get-CbcHttpClient {
    if ($null -eq $Global:Cbc.Http) {
        Add-Type -AssemblyName System.Net.Http
        try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
        $client = New-Object System.Net.Http.HttpClient
        $client.Timeout = [TimeSpan]::FromSeconds(20)
        $agent = 'ClickByChris-Tools/{0}' -f $Global:Cbc.Settings.app.version
        [void]$client.DefaultRequestHeaders.TryAddWithoutValidation('User-Agent', $agent)
        [void]$client.DefaultRequestHeaders.TryAddWithoutValidation('X-CBC-Client', $agent)
        $Global:Cbc.Http = $client
    }
    return $Global:Cbc.Http
}

# Envoi sans attente : renvoie la tâche .NET, ou $null si le relais n'est pas configuré
function Send-CbcRelay {
    param([System.Collections.IDictionary]$Payload)
    $url = Get-CbcRelayUrl
    if (-not $url) { return $null }
    $client = Get-CbcHttpClient   # charge aussi System.Net.Http, nécessaire pour StringContent
    $json = ConvertTo-Json -InputObject $Payload -Depth 6 -Compress
    $content = New-Object System.Net.Http.StringContent($json, [System.Text.Encoding]::UTF8, 'application/json')
    return $client.PostAsync($url, $content)
}

# Résultat d'une tâche terminée : Ok, Status (code HTTP) et Data (réponse JSON)
function Read-CbcRelayResult {
    param($Task)
    $result = @{ Ok = $false; Status = 0; Data = $null }
    try {
        if ($Task.IsFaulted -or $Task.IsCanceled) { return $result }
        $resp = $Task.Result
        $result.Status = [int]$resp.StatusCode
        $text = $resp.Content.ReadAsStringAsync().Result
        try { $result.Data = $text | ConvertFrom-Json } catch { }
        $result.Ok = [bool]$resp.IsSuccessStatusCode
    }
    catch { }
    return $result
}

# Surveille une tâche réseau sans bloquer l'interface, puis appelle $OnDone avec le résultat
function Watch-CbcRelayTask {
    param($Task, [scriptblock]$OnDone)
    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(250)
    $timer.Tag = @{ Task = $Task; OnDone = $OnDone }
    $timer.Add_Tick({
            param($sender, $e)
            $state = $sender.Tag
            if (-not $state.Task.IsCompleted) { return }
            [void]$sender.Stop()
            $res = Read-CbcRelayResult $state.Task
            try { [void](& $state.OnDone $res) }
            catch { Write-CbcLog ('Erreur interface : {0}' -f $_.Exception.Message) 'ERROR' }
        })
    [void]$timer.Start()
}

# Retire de la description d'une erreur ce qui pourrait identifier la personne
function Hide-CbcPersonalText {
    param([string]$Text)
    $t = [string]$Text
    if ($env:USERPROFILE) { $t = $t -replace [regex]::Escape($env:USERPROFILE), '%USERPROFILE%' }
    if ($env:USERNAME -and $env:USERNAME.Length -ge 3) { $t = $t -replace [regex]::Escape($env:USERNAME), '<utilisateur>' }
    if ($env:COMPUTERNAME) { $t = $t -replace [regex]::Escape($env:COMPUTERNAME), '<PC>' }
    return $t
}

# ---------- Page Contact / Aide ----------
function Initialize-CbcSupport {
    $ui = $Global:Cbc.UI
    $support = Get-CbcProp $Global:Cbc.Settings 'support' $null
    $cats = @(Get-CbcProp $support 'ticketCategories' @())
    if ($cats.Count -eq 0) { $cats = @('PC lent', 'Virus ou publicités', 'Windows ou mises à jour', 'Logiciels', 'Matériel', 'Internet ou Wi-Fi', 'Autre') }
    [void]$ui.TicketCategories.Children.Clear()
    foreach ($c in $cats) {
        $rb = New-Object System.Windows.Controls.RadioButton
        $rb.Style = Get-CbcResource 'FilterChip'
        $rb.GroupName = 'TicketCategory'
        $rb.Content = [string]$c
        [void]$ui.TicketCategories.Children.Add($rb)
    }
    $ui.TicketSend.Add_Click({ Send-CbcTicket })

    # Interrupteur des statistiques : visible seulement si le relais est configuré
    if (Get-CbcRelayUrl) {
        $ui.StatsCard.Visibility = 'Visible'
        $ui.StatsSwitch.IsChecked = ($Global:Cbc.StatsConsent -eq $true)
    }
    else { $ui.StatsCard.Visibility = 'Collapsed' }
    $ui.StatsSwitch.Add_Click({ Set-CbcStatsConsent ($this.IsChecked -eq $true) })
}

function Get-CbcTicketCategory {
    foreach ($rb in $Global:Cbc.UI.TicketCategories.Children) {
        if ($rb.IsChecked -eq $true) { return [string]$rb.Content }
    }
    return ''
}

# Infos du PC jointes à la demande (jamais le nom du PC ni le nom d'utilisateur)
function Get-CbcTicketPcInfo {
    $i = $Global:Cbc.SystemInfo
    $pc = [ordered]@{}
    if ($i) {
        $pc.windows = Join-CbcParts -Parts @($i.OsName, $i.OsVersion)
        $pc.device = ('{0} {1}' -f $i.Manufacturer, $i.Model).Trim()
        if ($i.IsLaptop) { $pc.type = 'PC portable' } else { $pc.type = 'PC fixe' }
        $pc.cpu = [string]$i.Cpu
        $pc.ram = [string]$i.Ram
        $pc.gpu = [string]$i.Gpu
        $pc.storage = Join-CbcParts -Parts @($i.Storage, $i.StorageDetail)
    }
    # Bilan de santé et conseils (problèmes seulement, sans nom)
    $checks = @()
    try { $checks = @(Get-CbcAdviceTicketLines) } catch { $checks = @() }
    # Carnet d'entretien : dernier passage de l'outil sur ce PC
    try { $checks += (Get-CbcCarnetTicketLine) } catch { }
    if ($checks.Count -gt 0) { $pc.checks = [string[]]$checks }
    $errors = New-Object System.Collections.Generic.List[string]
    foreach ($r in @($Global:Cbc.SessionResults.ToArray())) {
        if (@('ERROR', 'WARN') -notcontains [string]$r.Status) { continue }
        $line = Join-CbcParts -Parts @($r.Task, $r.Name, $r.Detail)
        [void]$errors.Add((Hide-CbcPersonalText $line))
    }
    if ($errors.Count -gt 0) {
        $skip = [Math]::Max(0, $errors.Count - 8)
        [string[]]$last = @($errors | Select-Object -Skip $skip)
        $pc.errors = $last
    }
    return $pc
}

# Version texte de la demande (copiée si l'envoi est impossible)
function Format-CbcTicketText {
    param($Ticket)
    $lines = New-Object System.Collections.Generic.List[string]
    [void]$lines.Add(('Demande d''aide - Click by Chris Tools {0}' -f $Global:Cbc.Settings.app.version))
    if ($Ticket.name) { [void]$lines.Add(('Nom : {0}' -f $Ticket.name)) }
    [void]$lines.Add(('Répondre à : {0}' -f $Ticket.contact))
    if ($Ticket.category) { [void]$lines.Add(('Problème : {0}' -f $Ticket.category)) }
    [void]$lines.Add('')
    [void]$lines.Add([string]$Ticket.message)
    $pc = $Ticket.pc
    if ($pc) {
        [void]$lines.Add('')
        [void]$lines.Add('Infos du PC :')
        foreach ($pair in @(@('Windows', $pc.windows), @('Appareil', $pc.device), @('Type', $pc.type), @('Processeur', $pc.cpu),
                @('Mémoire', $pc.ram), @('Carte graphique', $pc.gpu), @('Stockage', $pc.storage))) {
            if ($pair[1]) { [void]$lines.Add(('{0} : {1}' -f $pair[0], $pair[1])) }
        }
        $checkLines = @(@($pc.checks) | Where-Object { $_ })
        if ($checkLines.Count -gt 0) {
            [void]$lines.Add('Bilan de santé :')
            foreach ($check in $checkLines) { [void]$lines.Add([string]$check) }
        }
        foreach ($err in @($pc.errors)) { if ($err) { [void]$lines.Add(('Erreur : {0}' -f $err)) } }
    }
    return ($lines -join "`r`n")
}

function Set-CbcTicketSending {
    param([bool]$Sending)
    $ui = $Global:Cbc.UI
    $Global:Cbc.TicketSending = $Sending
    $ui.TicketSend.IsEnabled = (-not $Sending)
    if ($Sending) { $ui.TicketSendText.Text = 'Envoi en cours…' } else { $ui.TicketSendText.Text = 'Envoyer la demande' }
}

function Send-CbcTicket {
    $ui = $Global:Cbc.UI
    if ($Global:Cbc.TicketSending) { return }
    $name = $ui.TicketName.Text.Trim()
    $contact = $ui.TicketContact.Text.Trim()
    $message = $ui.TicketMessage.Text.Trim()
    if ($message.Length -lt 10) {
        Show-CbcToast 'Décrivez le problème en quelques mots (10 caractères minimum)' 'warn'
        [void]$ui.TicketMessage.Focus()
        return
    }
    if (-not $contact) {
        Show-CbcToast 'Indiquez comment vous répondre : e-mail, pseudo Discord ou téléphone' 'warn'
        [void]$ui.TicketContact.Focus()
        return
    }
    $ticket = [ordered]@{ name = $name; contact = $contact; category = (Get-CbcTicketCategory); message = $message }
    if ($ui.TicketAttach.IsChecked -eq $true) { $ticket.pc = Get-CbcTicketPcInfo }
    $Global:Cbc.TicketPending = @{ Text = (Format-CbcTicketText -Ticket $ticket); Contact = $contact }

    $task = $null
    try { $task = Send-CbcRelay ([ordered]@{ type = 'ticket'; app = (Get-CbcAppInfo); ticket = $ticket }) }
    catch { Write-CbcLog ('Demande d''aide : {0}' -f $_.Exception.Message) 'WARN' }
    if ($null -eq $task) {
        if (Get-CbcRelayUrl) { Show-CbcTicketFallback 'error' } else { Show-CbcTicketFallback 'config' }
        return
    }
    Write-CbcLog 'Envoi de la demande d''aide…'
    Set-CbcTicketSending $true
    $onDone = {
        param($res)
        Set-CbcTicketSending $false
        if ($res.Ok -and $res.Data -and $res.Data.ok -eq $true) {
            $ref = [string]$res.Data.ref
            Write-CbcLog ('Demande d''aide envoyée : {0}' -f $ref) 'OK'
            $ui = $Global:Cbc.UI
            $ui.TicketMessage.Text = ''
            foreach ($rb in $ui.TicketCategories.Children) { $rb.IsChecked = $false }
            Show-CbcDialog -Title 'Demande envoyée' -Icon 'IcoCheckCircle' -Gradient 'GradGreen' -PrimaryText 'OK' -NoSecondary `
                -Message ("Votre demande {0} est bien arrivée chez Click by Chris.`n`nVous serez recontacté(e) ici : {1}." -f $ref, $Global:Cbc.TicketPending.Contact)
        }
        else {
            Write-CbcLog ('Demande d''aide non envoyée (code {0})' -f $res.Status) 'WARN'
            if ($res.Status -eq 429) { Show-CbcTicketFallback 'limit' } else { Show-CbcTicketFallback 'error' }
        }
    }
    Watch-CbcRelayTask -Task $task -OnDone $onDone
}

# Envoi impossible : la demande est copiée, et Discord ou l'e-mail sont proposés
function Show-CbcTicketFallback {
    param([string]$Reason)
    $text = [string]$Global:Cbc.TicketPending.Text
    $copied = $false
    try { [System.Windows.Clipboard]::SetText($text); $copied = $true } catch { }
    $why = "La demande n'a pas pu être envoyée (pas de connexion Internet ?)."
    if ($Reason -eq 'config') { $why = "L'envoi direct des demandes n'est pas encore activé dans cette version." }
    elseif ($Reason -eq 'limit') { $why = 'Trop de demandes ont été envoyées depuis cette connexion. Réessayez dans une heure.' }
    $next = 'Écrivez directement à Click by Chris sur Discord ou par e-mail.'
    if ($copied) { $next = 'Votre demande a été copiée : collez-la (Ctrl + V) dans un message Discord ou un e-mail à Click by Chris.' }
    Show-CbcDialog -Title "Envoi impossible pour l'instant" -Message ("{0}`n`n{1}" -f $why, $next) -Icon 'IcoAlertCircle' -Gradient 'GradAmber' `
        -PrimaryText 'Ouvrir Discord' -OnPrimary { Open-CbcUrl ([string]$Global:Cbc.Settings.contact.discord.url) } `
        -SecondaryText 'Envoyer par e-mail' -OnSecondary { Open-CbcTicketMail }
}

function Open-CbcTicketMail {
    $to = ([string]$Global:Cbc.Settings.contact.email.url) -replace '^mailto:', ''
    $body = [string]$Global:Cbc.TicketPending.Text
    if ($body.Length -gt 1500) { $body = $body.Substring(0, 1500) + '…' }
    $subject = [Uri]::EscapeDataString('Demande d''aide - Click by Chris Tools')
    Open-CbcUrl ('mailto:{0}?subject={1}&body={2}' -f $to, $subject, [Uri]::EscapeDataString($body))
}

# ---------- Statistiques anonymes (facultatives) ----------
function Test-CbcStatsEnabled {
    return (($Global:Cbc.StatsConsent -eq $true) -and [bool](Get-CbcRelayUrl))
}

function Set-CbcStatsConsent {
    param([bool]$Enabled)
    $Global:Cbc.StatsConsent = $Enabled
    try { Save-CbcUserSetting -Section 'privacy' -Value ([ordered]@{ stats = $Enabled; date = (Get-Date).ToString('yyyy-MM-dd') }) }
    catch { Write-CbcLog ('Choix des statistiques non enregistré : {0}' -f $_.Exception.Message) 'WARN' }
    $Global:Cbc.UI.StatsSwitch.IsChecked = $Enabled
    if ($Enabled) { Write-CbcLog 'Statistiques anonymes activées, merci !' 'OK' }
    else { Write-CbcLog 'Statistiques anonymes désactivées' }
}

# Au premier lancement (relais configuré) : on demande l'accord, une seule fois
function Show-CbcStatsConsent {
    $items = @(
        "La version de l'outil et le mode (normal ou démo)",
        'La version de Windows, le type de PC (portable ou fixe), le processeur, la mémoire et la carte graphique',
        'Le nom des opérations lancées (ex. « Installation des applications »), leur résultat et leur durée'
    )
    $note = New-CbcNote -Text "Jamais de nom, de nom du PC, de fichier ni d'adresse IP. Vous pouvez changer d'avis à tout moment dans la page Contact / Aide." -Color '#22C55E' -Icon 'IcoShield'
    Show-CbcDialog -Title 'Aider Click by Chris à améliorer l''outil ?' -Icon 'IcoActivity' -Gradient 'GradBlue' `
        -Message 'Avec votre accord, l''outil envoie ces statistiques anonymes à Click by Chris :' `
        -Content @((New-CbcBulletList -Items $items), $note) `
        -PrimaryText 'J''accepte' -OnPrimary { Set-CbcStatsConsent $true; Send-CbcUsageLaunch } `
        -SecondaryText 'Non merci' -OnSecondary { Set-CbcStatsConsent $false }
}

# Appelé après la première analyse du PC
function Invoke-CbcSupportStartup {
    if ($Global:Cbc.SupportStarted) { return }
    if (-not (Get-CbcRelayUrl)) { $Global:Cbc.SupportStarted = $true; return }
    if ($null -ne $Global:Cbc.StatsConsent) {
        $Global:Cbc.SupportStarted = $true
        if ($Global:Cbc.StatsConsent -eq $true) { Send-CbcUsageLaunch }
        return
    }
    # La question attend qu'aucune autre fenêtre, ni le guide de démarrage, ni opération ne soit en cours
    if ($Global:Cbc.UI.DialogOverlay.Visibility -eq 'Visible' -or $Global:Cbc.UI.TutorialOverlay.Visibility -eq 'Visible' -or (Test-CbcSplashRunning) -or $Global:CbcSync.Busy) {
        if ($null -eq $Global:Cbc.ConsentTimer) {
            $timer = New-Object System.Windows.Threading.DispatcherTimer
            $timer.Interval = [TimeSpan]::FromSeconds(2)
            $timer.Add_Tick({ Invoke-CbcSupportStartup })
            $Global:Cbc.ConsentTimer = $timer
            [void]$timer.Start()
        }
        return
    }
    if ($Global:Cbc.ConsentTimer) { [void]$Global:Cbc.ConsentTimer.Stop() }
    $Global:Cbc.SupportStarted = $true
    Show-CbcStatsConsent
}

function Send-CbcUsageLaunch {
    if (-not (Test-CbcStatsEnabled)) { return }
    $payload = [ordered]@{ type = 'stat'; app = (Get-CbcAppInfo); event = 'launch' }
    $i = $Global:Cbc.SystemInfo
    if ($i) {
        $payload.windows = Join-CbcParts -Parts @($i.OsName, $i.OsVersion)
        $payload.laptop = [bool]$i.IsLaptop
        $payload.cpu = [string]$i.Cpu
        $payload.ram = [string]$i.Ram
        $payload.gpu = [string]$i.Gpu
    }
    try { [void](Send-CbcRelay $payload) } catch { }
}

# Une ligne par opération terminée : nom, nombre de réussites/échecs, durée
function Send-CbcUsageTask {
    param([string]$Title, [object[]]$Results, $Started)
    if (-not (Test-CbcStatsEnabled)) { return }
    if ($Title -eq 'Analyse du PC') { return }
    $res = @($Results)
    $seconds = 0
    if ($Started -is [datetime]) { $seconds = [int]((Get-Date) - $Started).TotalSeconds }
    $payload = [ordered]@{
        type    = 'stat'
        app     = (Get-CbcAppInfo)
        event   = 'task'
        task    = $Title
        ok      = @($res | Where-Object { $_.Status -eq 'OK' }).Count
        warn    = @($res | Where-Object { $_.Status -eq 'WARN' }).Count
        error   = @($res | Where-Object { $_.Status -eq 'ERROR' }).Count
        skip    = @($res | Where-Object { $_.Status -eq 'SKIP' }).Count
        seconds = $seconds
    }
    try { [void](Send-CbcRelay $payload) } catch { }
}
