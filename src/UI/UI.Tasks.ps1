# =====================================================================
#  Click by Chris Tools - Exécution en arrière-plan
#  Les tâches tournent dans un « runspace » séparé : l'interface ne gèle
#  jamais. Un minuteur (120 ms) affiche les logs et la progression.
# =====================================================================

function Initialize-CbcRunspace {
    $rs = [runspacefactory]::CreateRunspace()
    $rs.ApartmentState = 'STA'
    $rs.ThreadOptions = 'ReuseThread'
    $rs.Open()
    $rs.SessionStateProxy.SetVariable('CbcSync', $Global:CbcSync)
    $Global:Cbc.Runspace = $rs
    $files = @()
    $files += @(Get-ChildItem -Path (Join-Path $Global:Cbc.Root 'src\Core') -Filter '*.ps1' | Sort-Object Name | ForEach-Object { $_.FullName })
    $files += @(Get-ChildItem -Path (Join-Path $Global:Cbc.Root 'src\Engine') -Filter '*.ps1' | Sort-Object Name | ForEach-Object { $_.FullName })
    $Global:Cbc.EngineFiles = $files
}

# Script d'amorçage exécuté dans le runspace pour chaque tâche
$Global:CbcBootScript = @'
param($EngineFiles, $TaskScript, $TaskArgs)
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
foreach ($f in $EngineFiles) { . $f }
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch { }
$sb = [scriptblock]::Create($TaskScript)
try { & $sb @TaskArgs }
catch {
    Write-CbcLog ('Erreur inattendue : {0}' -f $_.Exception.Message) 'ERROR'
    Add-CbcResult 'Tâche' 'ERROR' $_.Exception.Message
}
'@

function Start-CbcTask {
    param(
        [string]$Title,
        [string]$Script,
        [hashtable]$Arguments = @{},
        [scriptblock]$OnComplete = $null,
        [switch]$Silent,
        [switch]$ShowLogs,
        # Carnet d'entretien : action notée à la fin de la tâche (+ étapes de TOUT FAIRE)
        [string]$CarnetKey = '',
        [string[]]$CarnetAlso = @()
    )
    if ($Global:CbcSync.Busy) {
        Show-CbcToast 'Une opération est déjà en cours, patientez…' 'warn'
        return
    }
    $Global:CbcSync.Busy = $true
    $Global:CbcSync.Cancel = $false
    $Global:CbcSync.Results.Clear()
    $Global:CbcSync.Progress = 0
    $Global:CbcSync.ProgressBase = 0
    $Global:CbcSync.ProgressSpan = 100
    $Global:CbcSync.ProgressText = $Title

    $ps = [powershell]::Create()
    $ps.Runspace = $Global:Cbc.Runspace
    [void]$ps.AddScript($Global:CbcBootScript)
    [void]$ps.AddArgument($Global:Cbc.EngineFiles)
    [void]$ps.AddArgument($Script)
    [void]$ps.AddArgument($Arguments)
    $handle = $ps.BeginInvoke()

    $Global:Cbc.Task = @{ PS = $ps; Handle = $handle; Title = $Title; OnComplete = $OnComplete; Silent = [bool]$Silent; Started = (Get-Date)
        CarnetKey = $CarnetKey; CarnetAlso = @($CarnetAlso) }
    Set-CbcBusyUi $true
    if (-not $Silent) { Write-CbcLog ('▶ {0}' -f $Title) }
    if ($ShowLogs) { Show-CbcPage 'Logs' }
}

function Set-CbcBusyUi {
    param([bool]$Busy)
    $ui = $Global:Cbc.UI
    foreach ($name in $Global:Cbc.ActionButtons) {
        if ($ui.ContainsKey($name)) { $ui[$name].IsEnabled = (-not $Busy) }
    }
    foreach ($group in @($Global:Cbc.DynamicButtons.Values)) {
        foreach ($button in @($group)) { if ($button) { $button.IsEnabled = (-not $Busy) } }
    }
    $vis = 'Collapsed'
    if ($Busy) { $vis = 'Visible' }
    $ui.TaskProgress.Visibility = $vis
    $ui.TaskStatusPanel.Visibility = $vis
    $ui.BtnStop.Visibility = $vis
    if (-not $Busy) { $ui.TaskProgress.Value = 0 }
}

function Start-CbcPump {
    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(120)
    $timer.Add_Tick({ Invoke-CbcPump })
    $timer.Start()
    $Global:Cbc.PumpTimer = $timer
}

function Invoke-CbcPump {
    try {
        Receive-CbcLogs
        $task = $Global:Cbc.Task
        if ($task) {
            $ui = $Global:Cbc.UI
            $ui.TaskProgress.Value = [double]$Global:CbcSync.Progress
            $ui.TaskStatusText.Text = [string]$Global:CbcSync.ProgressText
            if ($task.Handle.IsCompleted) { Complete-CbcTask }
        }
    }
    catch { }
}

function Complete-CbcTask {
    $task = $Global:Cbc.Task
    $Global:Cbc.Task = $null
    try { [void]$task.PS.EndInvoke($task.Handle) }
    catch { Write-CbcLog ('Erreur : {0}' -f $_.Exception.Message) 'ERROR' }
    try {
        foreach ($err in $task.PS.Streams.Error) { Write-CbcLog ([string]$err) 'WARN' }
    }
    catch { }
    try { $task.PS.Dispose() } catch { }
    Receive-CbcLogs
    $Global:CbcSync.Busy = $false
    Set-CbcBusyUi $false
    # Résultats gardés pour le rapport PC de la session (sauf ceux du rapport lui-même)
    try {
        $kept = @()
        if ([string]$task.Title -ne 'Rapport PC') { $kept = @($Global:CbcSync.Results.ToArray()) }
        foreach ($r in $kept) {
            [void]$Global:Cbc.SessionResults.Add([pscustomobject]@{
                    Task   = [string]$task.Title
                    Time   = $r.Time
                    Status = $r.Status
                    Name   = $r.Name
                    Detail = $r.Detail
                })
        }
    }
    catch { }
    # Carnet d'entretien (« la dernière fois que ça a été fait »)
    try { Add-CbcCarnetFromTask -Task $task -Results @($Global:CbcSync.Results.ToArray()) }
    catch { Write-CbcLog ("Carnet d'entretien : {0}" -f $_.Exception.Message) 'WARN' }
    # Statistiques anonymes (seulement avec l'accord de l'utilisateur)
    try { Send-CbcUsageTask -Title ([string]$task.Title) -Results @($Global:CbcSync.Results.ToArray()) -Started $task.Started } catch { }
    if ($task.OnComplete) {
        try { & $task.OnComplete }
        catch { Write-CbcLog ('Erreur interface : {0}' -f $_.Exception.Message) 'ERROR' }
    }
    if (-not $task.Silent) { Show-CbcSummary -Title $task.Title }
}

# ---------- Logs ----------
function Initialize-CbcLogs {
    $Global:Cbc.Logs = New-Object System.Collections.ObjectModel.ObservableCollection[object]
    $Global:Cbc.LogView = [System.Windows.Data.CollectionViewSource]::GetDefaultView($Global:Cbc.Logs)
    $Global:Cbc.LogView.Filter = {
        param($item)
        return [bool]$Global:Cbc.LogFilters[[string]$item.Level]
    }
    $Global:Cbc.UI.LogList.ItemsSource = $Global:Cbc.LogView
    $logDir = Join-Path $Global:Cbc.Root 'Logs'
    if (-not (Test-Path -LiteralPath $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
    $Global:Cbc.LogDir = $logDir
    $Global:Cbc.LogFile = Join-Path $logDir ('session_{0}.log' -f (Get-Date -Format 'yyyyMMdd_HHmmss'))
}

function Receive-CbcLogs {
    $entry = $null
    $count = 0
    $buffer = New-Object System.Text.StringBuilder
    while ($count -lt 500 -and $Global:CbcSync.LogQueue.TryDequeue([ref]$entry)) {
        $count++
        $item = [pscustomobject]@{
            Time     = $entry.Time
            Level    = $entry.Level
            LevelTag = ('[{0}]' -f $entry.Level)
            Message  = $entry.Message
        }
        $Global:Cbc.Logs.Add($item)
        $Global:Cbc.LogCounts[$entry.Level] = [int]$Global:Cbc.LogCounts[$entry.Level] + 1
        [void]$buffer.AppendLine(('[{0}] [{1}] {2}' -f $entry.Time, $entry.Level, $entry.Message))
    }
    if ($count -eq 0) { return }
    while ($Global:Cbc.Logs.Count -gt 3000) { $Global:Cbc.Logs.RemoveAt(0) }
    try { [System.IO.File]::AppendAllText($Global:Cbc.LogFile, $buffer.ToString(), [System.Text.Encoding]::UTF8) } catch { }
    Update-CbcLogCounters
    if ($Global:Cbc.CurrentPage -eq 'Logs' -and $Global:Cbc.Logs.Count -gt 0) {
        try { $Global:Cbc.UI.LogList.ScrollIntoView($Global:Cbc.Logs[$Global:Cbc.Logs.Count - 1]) } catch { }
    }
}

function Update-CbcLogCounters {
    $ui = $Global:Cbc.UI
    foreach ($lvl in @('INFO', 'WARN', 'ERROR', 'OK')) {
        $ui[('LogCount{0}' -f $lvl)].Text = [string]$Global:Cbc.LogCounts[$lvl]
    }
    $n = $Global:Cbc.Logs.Count
    $word = 'entrée'
    if ($n -gt 1) { $word = 'entrées' }
    $ui.LogsSubtitle.Text = ('Console en temps réel des opérations ({0} {1})' -f $n, $word)
}

function Clear-CbcLogs {
    $Global:Cbc.Logs.Clear()
    foreach ($lvl in @('INFO', 'WARN', 'ERROR', 'OK')) { $Global:Cbc.LogCounts[$lvl] = 0 }
    Update-CbcLogCounters
}

# ---------- Résumé de fin de tâche ----------
function Show-CbcSummary {
    param([string]$Title)
    $results = @($Global:CbcSync.Results.ToArray())
    if ($results.Count -eq 0) { return }
    $ok = @($results | Where-Object { $_.Status -eq 'OK' }).Count
    $warn = @($results | Where-Object { $_.Status -eq 'WARN' }).Count
    $err = @($results | Where-Object { $_.Status -eq 'ERROR' }).Count
    $skip = @($results | Where-Object { $_.Status -eq 'SKIP' }).Count

    # Rapport CSV (séparateur « ; » pour Excel en français)
    $csv = ''
    try {
        $safe = ($Title -replace '[^\w\-]+', '_').Trim('_')
        $csv = Join-Path $Global:Cbc.LogDir ('rapport_{0}_{1}.csv' -f $safe, (Get-Date -Format 'yyyyMMdd_HHmmss'))
        $results | Select-Object Time, Status, Name, Detail | Export-Csv -Path $csv -NoTypeInformation -Encoding UTF8 -Delimiter ';'
        $Global:Cbc.LastReport = $csv
    }
    catch { $csv = '' }

    $titleText = 'Terminé avec succès'
    $icon = 'IcoCheckCircle'
    $gradient = 'GradGreen'
    if ($err -gt 0) { $titleText = 'Terminé avec des erreurs'; $icon = 'IcoAlert'; $gradient = 'GradRed' }
    elseif ($warn -gt 0) { $titleText = 'Terminé avec des avertissements'; $icon = 'IcoAlert'; $gradient = 'GradAmber' }
    $message = ('{0} : {1} réussi(s), {2} avertissement(s), {3} erreur(s), {4} ignoré(s).' -f $Title, $ok, $warn, $err, $skip)

    $rows = New-Object System.Windows.Controls.StackPanel
    $statusMap = @{
        OK    = @('OK', '#22C55E')
        WARN  = @('AVERT.', '#F59E0B')
        ERROR = @('ERREUR', '#EF4444')
        SKIP  = @('IGNORÉ', '#A1A1AA')
    }
    foreach ($r in ($results | Select-Object -First 250)) {
        $grid = New-Object System.Windows.Controls.Grid
        $grid.Margin = New-CbcThickness 0 0 0 8
        $col0 = New-Object System.Windows.Controls.ColumnDefinition
        $col0.Width = New-Object System.Windows.GridLength(86)
        $col1 = New-Object System.Windows.Controls.ColumnDefinition
        [void]$grid.ColumnDefinitions.Add($col0)
        [void]$grid.ColumnDefinitions.Add($col1)
        $info = $statusMap[[string]$r.Status]
        $badge = New-CbcBadge -Text $info[0] -Color $info[1]
        $badge.Margin = New-CbcThickness 0 1 0 0
        $badge.HorizontalAlignment = 'Left'
        $badge.VerticalAlignment = 'Top'
        [void]$grid.Children.Add($badge)
        $txt = New-Object System.Windows.Controls.StackPanel
        [void]$txt.Children.Add((New-CbcText -Text ([string]$r.Name) -Size 13.5 -Weight 'SemiBold' -Wrap))
        if ($r.Detail) {
            $d = New-CbcText -Text ([string]$r.Detail) -Size 12 -Foreground '#9A9AA6' -Wrap
            $d.Margin = New-CbcThickness 0 2 0 0
            [void]$txt.Children.Add($d)
        }
        [System.Windows.Controls.Grid]::SetColumn($txt, 1)
        [void]$grid.Children.Add($txt)
        [void]$rows.Children.Add($grid)
    }

    $secondary = 'Fermer'
    $onSecondary = $null
    $primary = 'Voir les logs'
    $onPrimary = { Show-CbcPage 'Logs' }
    if ($csv) {
        $secondary = 'Ouvrir le rapport'
        $onSecondary = { if ($Global:Cbc.LastReport) { Open-CbcUrl $Global:Cbc.LastReport } }
        $primary = 'Fermer'
        $onPrimary = $null
    }
    Show-CbcDialog -Title $titleText -Message $message -Icon $icon -Gradient $gradient -Content @($rows) `
        -PrimaryText $primary -OnPrimary $onPrimary -SecondaryText $secondary -OnSecondary $onSecondary
}
