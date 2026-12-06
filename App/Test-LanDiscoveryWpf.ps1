# B01 LAN discovery window: interface list, plan text and the over-cap skip, worker arguments, busy lock, cancel, progress, result display
# and a real background worker that stays off the UI thread and stops on cancel. The shared worker and its cancellation are only used, never changed.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Wpf.Runtime.ps1')
. (Join-Path $PSScriptRoot 'LanDiscovery.Core.ps1')
. (Join-Path $PSScriptRoot 'LanDiscovery.UI.ps1')
$checks=0
function Assert($c,$m){if(-not $c){throw "FAIL: $m"};$script:checks++}
function Click($window,$name){$window.FindName($name).RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))}
function Reset-Window($window){$window.Tag.Timer.Stop();$window.Tag.Job=$null;if($window.Tag.Cts){$window.Tag.Cts.Dispose();$window.Tag.Cts=$null};$window.Tag.State=$null;Set-DeployLanDiscoveryBusy $window $false}
function Get-DeployLanRawAdapters {
    @([pscustomobject]@{Name='Corporate';Description='WAN Miniport (PPP)';Type='Ppp';Status='Up';Index=21;Addresses=@([pscustomobject]@{Address='10.8.0.2';PrefixLength=16})},
      [pscustomobject]@{Name='Ethernet';Description='Realtek PCIe GbE Family Controller';Type='Ethernet';Status='Up';Index=12;Addresses=@([pscustomobject]@{Address='192.168.1.20';PrefixLength=24})})
}
$originalWorker=${function:Start-DeployWork}
$originalReceive=${function:Receive-DeployWork}
$originalCancel=${function:Request-DeployWorkCancel}
function Start-DeployWork([string]$code,[object[]]$arguments){$script:captured=@{Code=$code;Args=$arguments};@{Async=[pscustomobject]@{IsCompleted=$false};Cancelled=$false}}
function Request-DeployWorkCancel($work){$script:sharedCancelCalled=$true}
$script:sharedCancelCalled=$false;$script:captured=$null
$window=New-DeployLanDiscoveryWindow
try{
    $combo=$window.FindName('Interfaces')
    Assert ($combo.Items.Count -eq 2 -and $combo.SelectedItem.Name -ceq 'Ethernet' -and $combo.Items[1].Name -ceq 'Corporate') 'Both active interfaces are listed, the physical one first and selected'
    Assert ($window.FindName('Scan').IsEnabled -and $window.FindName('PlanInfo').Text -match '253 địa chỉ' -and $window.FindName('PlanInfo').Text -match '192\.168\.1\.0/24' -and $window.FindName('PlanInfo').Text -match '16 kết nối' -and $window.FindName('PlanInfo').Text -match '500 ms' -and $window.FindName('PlanInfo').Text -match '45 giây') 'The selected interface shows its subnet, its target count and the limits'
    Assert (-not $window.FindName('CancelScan').IsEnabled -and $window.FindName('Close').IsEnabled -and $window.FindName('Refresh').IsEnabled) 'Idle: cancel is off, close and refresh are on'
    $combo.SelectedIndex=1
    Assert (-not $window.FindName('Scan').IsEnabled -and $window.FindName('PlanInfo').Text -match 'vượt giới hạn 256' -and $window.FindName('PlanInfo').Text -match 'bỏ qua toàn bộ' -and $window.FindName('Status').Text -match 'không quét một phần') 'A /16 interface is explained and cannot be scanned: no partial scan'
    $script:captured=$null
    Click $window 'Scan'
    Assert ($null -eq $script:captured -and -not $window.Tag.Job) 'Even a forced click on an over-cap interface starts no worker'
    foreach($scale in 1.0,1.25,1.5){
        $size=[Windows.Size]::new((1024/$scale),(768/$scale))
        $window.Content.Measure($size);$window.Content.Arrange([Windows.Rect]::new($size));$window.UpdateLayout()
        Assert ($window.FindName('Scan').ActualHeight -gt 0 -and $window.FindName('CancelScan').ActualHeight -gt 0 -and $window.FindName('Interfaces').ActualWidth -gt 100 -and $window.FindName('Results').ActualWidth -gt 200 -and $window.FindName('Progress').ActualWidth -gt 100) "The discovery window is laid out at $scale"
    }
    $combo.SelectedIndex=0
    Assert ($window.FindName('Scan').IsEnabled) 'Choosing the /24 interface enables Scan again'

    Click $window 'Scan'
    $a=$script:captured.Args
    Assert ($window.Tag.Job -and $a[1].Address -ceq '192.168.1.20' -and $a[1].PrefixLength -eq 24 -and (@($a[2]) -join ',') -ceq '192.168.1.20,10.8.0.2' -and $a[3] -is [hashtable] -and $a[3]['ProbesTotal'] -eq 1012 -and $a[4] -is [Threading.CancellationToken] -and -not $a[4].IsCancellationRequested) 'Scan sends only the selected interface, this computer''s addresses, a progress table and a live cancellation token'
    Assert ($script:captured.Code -match 'Start-DeployLanDiscoveryRun' -and $script:captured.Code -notmatch '(?i)password|credential|securestring') 'The worker script only runs the discovery job and carries no credential'
    Assert (-not $window.FindName('Choices').IsEnabled -and -not $window.FindName('Scan').IsEnabled -and -not $window.FindName('Close').IsEnabled -and -not $window.FindName('Refresh').IsEnabled -and $window.FindName('CancelScan').IsEnabled -and $window.FindName('ProgressText').Text -match '0/1012') 'While scanning the window is locked and only Cancel is available'
    $script:captured=$null
    Click $window 'Scan'
    Assert ($null -eq $script:captured) 'A second Scan while one runs starts nothing'
    $window.Tag.State['ProbesDone']=506;$window.Tag.State['HostsDetected']=3;$window.Tag.State['ElapsedMs']=17400
    Step-DeployLanDiscovery $window $window.Tag.Timer
    Assert ([Math]::Abs($window.FindName('Progress').Value-50) -lt 0.1 -and $window.FindName('ProgressText').Text -match '506/1012' -and $window.FindName('ProgressText').Text -match '3 địa chỉ có phản hồi' -and $window.FindName('ProgressText').Text -match '17/45 giây' -and $window.Tag.Job) 'The progress bar and text follow the progress table while the worker runs'
    $token=$a[4]
    Click $window 'CancelScan'
    Assert ($token.IsCancellationRequested -and -not $window.FindName('CancelScan').IsEnabled -and $window.FindName('Status').Text -match 'Đang huỷ' -and $window.Tag.Job -and -not $script:sharedCancelCalled -and -not $window.Tag.Job.Cancelled) 'Cancel signals the scan''s own token; the shared worker cancellation is not touched'

    # The worker finishes: results, notes and unlock.
    $result=[pscustomobject]@{Outcome='Completed';Hosts=@([pscustomobject]@{Address='192.168.1.10';Interface='Ethernet';Services='SMB (TCP 445)';Evidence='TCP mở: 445'},[pscustomobject]@{Address='192.168.1.11';Interface='Ethernet';Services='In RAW (TCP 9100)';Evidence='TCP mở: 9100'});Notes=@(Get-DeployLanInterpretationNotes)}
    function Receive-DeployWork($work){@([pscustomobject]@{Result=$result;Message='Đã thử 253 địa chỉ: 2 địa chỉ có phản hồi.';Kind='Success';Log='C:\log.jsonl'})}
    $window.Tag.Job=@{Async=[pscustomobject]@{IsCompleted=$true}}
    Step-DeployLanDiscovery $window $window.Tag.Timer
    Assert (@($window.FindName('Results').ItemsSource).Count -eq 2 -and $window.FindName('Notes').Text -match 'chưa chứng tỏ có thư mục chia sẻ' -and $window.FindName('Notes').Text -match 'chưa xác định model' -and $window.FindName('Log').Text -match 'log.jsonl' -and $window.FindName('Status').Text -match '2 địa chỉ') 'A finished scan shows its hosts, the interpretation notes and the log path'
    Assert ($window.FindName('Choices').IsEnabled -and $window.FindName('Scan').IsEnabled -and $window.FindName('Close').IsEnabled -and -not $window.FindName('CancelScan').IsEnabled -and -not $window.Tag.Job -and -not $window.Tag.Cts) 'After the scan the window is unlocked and the token is released'
    foreach($stop in 'Cancelled','DeadlineReached'){
        $partial=[pscustomobject]@{Outcome=$stop;Hosts=@();Notes=@(Get-DeployLanInterpretationNotes)}
        $window.Tag.State=[hashtable]::Synchronized(@{Phase='Tcp';ProbesTotal=1012;ProbesDone=506;HostsDetected=0;ElapsedMs=1000})
        $window.Tag.Cts=New-Object Threading.CancellationTokenSource
        function Receive-DeployWork($work){@([pscustomobject]@{Result=$partial;Message='Một phần.';Kind='Attention';Log=''})}
        $window.Tag.Job=@{Async=[pscustomobject]@{IsCompleted=$true}}
        Step-DeployLanDiscovery $window $window.Tag.Timer
        Assert ([Math]::Abs($window.FindName('Progress').Value-50) -lt 0.1) "A $stop scan keeps the progress it reached (50 %), not 100 %"
    }
    $window.Tag.State=[hashtable]::Synchronized(@{Phase='Tcp';ProbesTotal=1012;ProbesDone=1012;HostsDetected=0;ElapsedMs=1000})
    function Receive-DeployWork($work){@([pscustomobject]@{Result=$result;Message='Xong.';Kind='Success';Log=''})}
    $window.Tag.Job=@{Async=[pscustomobject]@{IsCompleted=$true}}
    Step-DeployLanDiscovery $window $window.Tag.Timer
    Assert ($window.FindName('Progress').Value -eq 100) 'A completed scan shows 100 %'
    function Receive-DeployWork($work){throw 'worker failed'}
    $window.Tag.Job=@{Async=[pscustomobject]@{IsCompleted=$true}}
    Step-DeployLanDiscovery $window $window.Tag.Timer
    Assert ($window.FindName('Status').Text -match 'worker failed' -and $window.FindName('Scan').IsEnabled -and -not $window.Tag.Job) 'A failed worker is shown as an error and the window unlocks'
    Reset-Window $window

    # A real background worker: it must not block the calling thread, report progress, and stop quickly when cancelled.
    Set-Item Function:Start-DeployWork $originalWorker;Set-Item Function:Receive-DeployWork $originalReceive;Set-Item Function:Request-DeployWorkCancel $originalCancel
    $entry=[pscustomobject]@{Name='Lab';Address='192.168.1.17';PrefixLength=28}
    $state=[hashtable]::Synchronized(@{ProbesTotal=0;ProbesDone=0;HostsDetected=0;ElapsedMs=0;Phase='Tcp'})
    $cts=New-Object Threading.CancellationTokenSource
    $code=@'
param($core,$entry,$locals,$state,$token)
$ErrorActionPreference='Stop'
. $core
function Start-DeployLanTcpProbe([string]$Address,[int]$Port){[pscustomobject]@{Kind='Tcp';Address=$Address;Port=$Port;Task=([Threading.Tasks.TaskCompletionSource[object]]::new()).Task;Handle=$null}}
function Start-DeployLanPingProbe([string]$Address,[int]$TimeoutMs){[pscustomobject]@{Kind='Ping';Address=$Address;Port=0;Task=([Threading.Tasks.TaskCompletionSource[object]]::new()).Task;Handle=$null}}
$plan=Get-DeployLanScanPlan $entry $locals
Invoke-DeployLanDiscovery $plan -CancelToken $token -State $state
'@
    $clock=[Diagnostics.Stopwatch]::StartNew()
    $job=Start-DeployWork $code @((Join-Path $PSScriptRoot 'LanDiscovery.Core.ps1'),$entry,@('192.168.1.17'),$state,$cts.Token)
    $startedIn=$clock.ElapsedMilliseconds
    Assert ($startedIn -lt 1500 -and -not $job.Async.IsCompleted) "Starting the worker returns at once while the scan runs ($startedIn ms)"
    $seen=@{};$until=$clock.ElapsedMilliseconds+1100
    while($clock.ElapsedMilliseconds -lt $until){$seen[[int]$state['ProbesDone']]=$true;Start-Sleep -Milliseconds 25}
    Assert ($seen.Count -ge 2 -and [int]$state['ProbesTotal'] -eq 13*4 -and [int]$state['ElapsedMs'] -gt 300 -and -not $job.Async.IsCompleted) 'The calling thread stays free to read progress while the scan runs in the background'
    $cancelAt=$clock.ElapsedMilliseconds;$cts.Cancel()
    while(-not $job.Async.IsCompleted -and $clock.ElapsedMilliseconds -lt $cancelAt+3000){Start-Sleep -Milliseconds 5}
    $stopIn=$clock.ElapsedMilliseconds-$cancelAt
    Assert ($job.Async.IsCompleted -and $stopIn -le 500) "Cancel ends the real background scan within one probe timeout ($stopIn ms)"
    $r=@(Receive-DeployWork $job)[-1]
    Assert ($r.Outcome -ceq 'Cancelled' -and $r.ProbesStarted -lt 52 -and $r.ProbesStarted -eq $r.ProbesCompleted+$r.ProbesAbandoned -and -not $job.Cancelled -and $r.TargetCount -eq 13) 'The cancelled scan reports Cancelled with every started probe accounted for, did not run to the end and used no shared worker cancel'
    $cts.Dispose()
}finally{
    Set-Item Function:Start-DeployWork $originalWorker;Set-Item Function:Receive-DeployWork $originalReceive;Set-Item Function:Request-DeployWorkCancel $originalCancel
    $window.Tag.Job=$null;$window.Close();$window.Tag.Timer.Stop()
}
Write-Host "PASS: $checks native LAN discovery window assertions; interface list, over-cap skip, worker arguments, busy lock, own cancellation token, progress, result display and a real background worker that stays off the UI thread and stops on cancel."
