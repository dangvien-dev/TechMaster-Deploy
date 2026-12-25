# T1-1 (issue 116) health check window: automatic start, one run at a time, items as they finish, copy, closing during a run, layout, and one real read-only run on this Windows.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Wpf.Runtime.ps1')
. (Join-Path $PSScriptRoot 'HealthCheck.Core.ps1')
. (Join-Path $PSScriptRoot 'HealthCheck.UI.ps1')
$checks=0
function Assert($c,$m){if(-not $c){throw "FAIL: $m"};$script:checks++}
function Click($window,$name){$window.FindName($name).RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))}
$originalWorker=${function:Start-DeployWork};$originalReceive=${function:Receive-DeployWork}
$script:starts=0;$script:captured=$null;$script:clip='';$script:clipFails=$false;$script:received=0
function Start-DeployWork([string]$code,[object[]]$arguments){$script:starts++;$script:captured=@{Code=$code;Args=$arguments};@{Async=[pscustomobject]@{IsCompleted=$false}}}
function Set-DeployHealthClipboard([string]$Text){if($script:clipFails){throw 'busy'};$script:clip=$Text}
$window=New-DeployHealthWindow;$closed=New-Object Collections.ArrayList
try{
    $view=$window.Tag
    Assert (-not $view.Job -and -not $window.FindName('Copy').IsEnabled -and $window.FindName('Notes').Text -match 'ngưỡng sàng lọc' -and $window.FindName('Notes').Text -match 'SMART') 'Before a run nothing can be copied and the limits of the tool are shown'
    foreach($scale in 1.0,1.5){
        $size=[Windows.Size]::new((1024/$scale),(768/$scale))
        $window.Content.Measure($size);$window.Content.Arrange([Windows.Rect]::new($size));$window.UpdateLayout()
        Assert ($window.FindName('Run').ActualHeight -gt 0 -and $window.FindName('Copy').ActualHeight -gt 0 -and $window.FindName('Results').ActualWidth -gt 300) "The window is laid out at $scale"
    }
    $window.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.FrameworkElement]::LoadedEvent))
    Assert ($script:starts -eq 1 -and $view.Job -and $script:captured.Args[1] -is [hashtable] -and $script:captured.Code -match 'Start-DeployHealthRun' -and -not $window.FindName('Run').IsEnabled) 'Opening the window starts one run'
    Click $window 'Run';Click $window 'Run';Start-DeployHealthTask $window
    Assert ($script:starts -eq 1) 'Repeated clicks do not start a second run'
    $view.State.Current='Pin'
    [void]$view.State.Items.Add((New-DeployHealthItem 'memory' 'Memory' 'RAM' 'Info' '8 GB'))
    Step-DeployHealthCheck $window $view.Timer
    Assert (@($window.FindName('Results').ItemsSource).Count -eq 1 -and $window.FindName('Status').Text -match 'Đang đọc: Pin' -and $view.Job) 'A finished item is shown while others are still being read'
    [void]$view.State.Items.Add((New-DeployHealthItem 'disk-0' 'Disk' 'Ổ cứng 0' 'Unknown' 'Windows chưa báo lỗi; ổ không cung cấp đủ số liệu' 'SMART' ([ordered]@{Reason='NotProvided'})))
    function Receive-DeployWork($work){$script:received++;[pscustomobject]@{Summary=(Get-DeployHealthSummary $script:current.Tag.State.Items.ToArray() $false);Cancelled=$false;Log='C:\log.jsonl';LogProblem=$false}}
    $script:current=$window;$view.Job.Async.IsCompleted=$true
    Step-DeployHealthCheck $window $view.Timer;Step-DeployHealthCheck $window $view.Timer
    $rows=@($window.FindName('Results').ItemsSource)
    Assert ($rows.Count -eq 2 -and $rows[0].Title -ceq 'Ổ cứng 0' -and $rows[0].Result -ceq '– Thiếu số liệu' -and $window.FindName('Status').Text -match '1 ổ không cung cấp' -and $window.FindName('Log').Text -match 'log.jsonl') 'The finished run shows disks first, the summary and the log'
    Assert ($script:received -eq 1 -and -not $view.Job -and $window.FindName('Run').IsEnabled -and $window.FindName('Copy').IsEnabled -and $window.IsLoaded -eq $false) 'The worker is released exactly once and the buttons are back'
    Click $window 'Copy'
    Assert ($script:clip -match 'KHÁM SỨC KHỎE MÁY' -and $script:clip.Contains($env:COMPUTERNAME) -and $script:clip -match 'Ổ cứng 0' -and $window.FindName('Status').Text -match 'Đã sao chép') 'Copy gives the whole result as text'
    $script:clipFails=$true;Click $window 'Copy'
    Assert ($window.FindName('Status').Text -match 'thử lại') 'A clipboard held by another app is explained'

    # A failed worker unlocks the window.
    Click $window 'Run'
    Assert ($script:starts -eq 2 -and -not $window.FindName('Copy').IsEnabled -and $null -eq $window.FindName('Results').ItemsSource) 'Running again clears the old result'
    function Receive-DeployWork($work){throw 'worker failed'}
    $view.Job.Async.IsCompleted=$true;Step-DeployHealthCheck $window $view.Timer
    Assert ($window.FindName('Status').Text -match 'worker failed' -and $window.FindName('Run').IsEnabled -and -not $window.FindName('Copy').IsEnabled -and -not $view.Job) 'A failed worker is shown and the window unlocks'
}finally{$window.Tag.Job=$null;$window.Close();$window.Tag.Timer.Stop()}

# Runs the dispatcher until the condition holds, so the real timer and the real worker do the work.
function Wait-Window([scriptblock]$Until,[int]$Seconds) {
    $clock=[Diagnostics.Stopwatch]::StartNew();$longest=0
    while(-not (& $Until) -and $clock.Elapsed.TotalSeconds -lt $Seconds){
        $step=[Diagnostics.Stopwatch]::StartNew()
        [void][Windows.Threading.Dispatcher]::CurrentDispatcher.Invoke([Windows.Threading.DispatcherPriority]::Background,[Action]{})
        if($step.ElapsedMilliseconds -gt $longest){$longest=$step.ElapsedMilliseconds}
        Start-Sleep -Milliseconds 20
    }
    $longest
}
Set-Item Function:Start-DeployWork $originalWorker;Set-Item Function:Receive-DeployWork $originalReceive
$tempRoot=[IO.Path]::GetTempPath();$before=@(Get-ChildItem -LiteralPath $tempRoot -Directory -Filter 'TechMaster-Health-*').Count

# One real run: real worker, real CIM and powercfg, read-only.
$window=New-DeployHealthWindow
$window.ShowInTaskbar=$false;$window.WindowStartupLocation='Manual';$window.Left=-20000;$window.Top=-20000
try{
    $clock=[Diagnostics.Stopwatch]::StartNew();$window.Show()
    Wait-Window {$window.Tag.Result -or ($window.IsLoaded -and -not $window.Tag.Job)} 150 | Out-Null
    $result=$window.Tag.Result
    Assert ($result) "The real run finished ($($window.FindName('Status').Text))"
    $items=@($result.Items)
    Assert (@($items | Select-Object -ExpandProperty Group -Unique).Count -eq 5) "The real run has all five groups ($(@($items | ForEach-Object {$_.Id+'='+$_.State}) -join ', '))"
    Assert (@($items | Where-Object {$_.Group -ceq 'Disk' -and $_.State -ceq 'Ok' -and ($_.Raw.ReadErrorsUncorrected -ne 0 -or $null -eq $_.Raw.ReadErrorsUncorrected -or $null -eq $_.Raw.WriteErrorsUncorrected)}).Count -eq 0) 'No real disk is Ok without both error counters'
    Assert (@(Get-ChildItem -LiteralPath $tempRoot -Directory -Filter 'TechMaster-Health-*').Count -eq $before) 'The real run leaves no temporary folder'
    $log=[string]$window.FindName('Log').Text -replace '^Nhật ký: ',''
    Assert (Test-Path -LiteralPath $log) 'The real run wrote its log'
    $text=[IO.File]::ReadAllText($log)
    Assert ($text -match '"battery-cleanup"' -and $text -match '"Completed":true') 'The real run confirms that the battery report process ended and its folder is gone'
    Assert ($text -match 'run-finished' -and $text -notmatch '(?i)PCI\\\\|USB\\\\|SWD\\\\|serial' -and -not $text.Contains($env:USERNAME+'\')) 'The real log has no instance ID, serial number or account name'
    foreach($line in @($text -split "`n" | Where-Object {$_ -match '"item"'})){$d=($line | ConvertFrom-Json).Data;Write-Host ('  '+$d.Id+' '+$d.State+' '+$d.Reason+' '+$d.Ms+' ms '+$d.ErrorType+' '+$d.HResult)}
    Write-Host "  Real run: $([int]$clock.Elapsed.TotalSeconds) s"
    Remove-Item -LiteralPath $log -Force
}finally{$window.Tag.Job=$null;$window.Close();$window.Tag.Timer.Stop()}

# Closing during a real run that is slow: the window asks the worker to stop, closes by itself and leaves nothing running.
function Start-DeployWork([string]$code,[object[]]$arguments) {
    $slow=$code.Replace('Start-DeployHealthRun $state',"function Read-DeployHealthMemory{Start-Sleep -Milliseconds 1500;New-DeployHealthItem 'memory' 'Memory' 'RAM' 'Info' 'x'}`nfunction Read-DeployHealthVolumes{throw 'must not run'}`nStart-DeployHealthRun `$state (Join-Path ([IO.Path]::GetTempPath()) ('tm-health-close-'+`$PID+'.jsonl'))")
    $script:slowJob=& $originalWorker $slow $arguments;$script:slowJob
}
$window=New-DeployHealthWindow
$window.ShowInTaskbar=$false;$window.WindowStartupLocation='Manual';$window.Left=-20000;$window.Top=-20000
$window.Add_Closed({[void]$closed.Add(1)})
try{
    $window.Show()
    # Close only once the worker is really inside its first source; closing earlier would rightly read nothing.
    Wait-Window {$window.Tag.State -and $window.Tag.State.Current -ceq 'RAM'} 20 | Out-Null
    Assert ($window.Tag.State.Current -ceq 'RAM' -and $window.Tag.Job) 'The slow first source is being read'
    $window.Close()
    Assert ($closed.Count -eq 0 -and $window.Tag.State.Cancel -and -not $window.FindName('Close').IsEnabled -and $window.FindName('Status').Text -match 'Đang dừng') 'Closing during a run asks the worker to stop and waits'
    $state=$window.Tag.State
    $longest=Wait-Window {$closed.Count} 20
    Assert ($closed.Count -eq 1 -and $longest -lt 1000) "The window closes by itself after the current source and stays responsive (longest step $longest ms)"
    Assert ($state.Items.Count -eq 1 -and $script:slowJob.Space.RunspaceStateInfo.State -in 'Closed','Closing' -and -not $window.Tag.Timer.IsEnabled) ('No later source ran, the runspace is closed and the timer has stopped (items '+$state.Items.Count+', runspace '+$script:slowJob.Space.RunspaceStateInfo.State+')')
}finally{
    $window.Tag.Job=$null;if(-not $closed.Count){$window.Close()};$window.Tag.Timer.Stop()
    Set-Item Function:Start-DeployWork $originalWorker
    Remove-Item -LiteralPath (Join-Path $tempRoot ('tm-health-close-'+$PID+'.jsonl')) -Force -ErrorAction SilentlyContinue
}
Write-Host "PASS: $checks health check window assertions; automatic start, single run, live items, copy, failure, a real read-only run and closing during a run."
