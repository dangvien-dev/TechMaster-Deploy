function Set-DeployLanDiscoveryBusy($Window,[bool]$Busy) {
    $Window.FindName('Choices').IsEnabled=-not $Busy
    foreach($name in 'Refresh','Scan','Close'){$Window.FindName($name).IsEnabled=-not $Busy}
    $Window.FindName('CancelScan').IsEnabled=$Busy
}
# Text for the progress line from the table the worker fills in (Phase, ProbesDone, ProbesTotal, HostsDetected, ElapsedMs).
function Format-DeployLanProgress($State) {
    if(-not $State){return 'Chưa quét.'}
    $limits=Get-DeployLanDiscoveryLimits
    $what=if([string]$State['Phase'] -ceq 'Icmp'){'Đang thử ping bổ sung'}else{'Đang thử cổng TCP'}
    $what+': '+[int]$State['ProbesDone']+'/'+[int]$State['ProbesTotal']+' lần thử, '+[int]$State['HostsDetected']+' địa chỉ có phản hồi, '+[Math]::Floor([int]$State['ElapsedMs']/1000)+'/'+($limits.OverallTimeoutMs/1000)+' giây.'
}
function Update-DeployLanDiscoveryPlan($Window) {
    $entry=$Window.FindName('Interfaces').SelectedItem;$info=$Window.FindName('PlanInfo');$scan=$Window.FindName('Scan')
    if(-not $entry){$info.Text='Không có card mạng nào đang hoạt động và có địa chỉ IPv4.';$scan.IsEnabled=$false;return}
    try{$plan=Get-DeployLanScanPlan $entry @($Window.Tag.Locals)}
    catch{$info.Text=$_.Exception.GetBaseException().Message;$scan.IsEnabled=$false;return}
    $info.Text=$plan.Message;$scan.IsEnabled=[bool]$plan.Allowed
    if(-not $plan.Allowed){Set-DeployNotice ($Window.FindName('Status')) $plan.Message 'Attention'}
}
function Set-DeployLanDiscoveryInterfaces($Window) {
    $combo=$Window.FindName('Interfaces');$previous=if($combo.SelectedItem){[string]$combo.SelectedItem.Id}else{''}
    $entries=@();$problem=''
    try{$entries=@(Get-DeployLanInterfaces)}catch{$problem=$_.Exception.GetBaseException().Message}
    $Window.Tag.Locals=@($entries | ForEach-Object {[string]$_.Address})
    $combo.ItemsSource=$entries
    $match=@($entries | Where-Object {[string]$_.Id -ceq $previous} | Select-Object -First 1)
    $combo.SelectedItem=if($match.Count){$match[0]}elseif($entries.Count){$entries[0]}else{$null}
    if($problem){Set-DeployNotice ($Window.FindName('Status')) ('Chưa đọc được danh sách card mạng: '+$problem) 'Error'}
    elseif(-not $entries.Count){Set-DeployNotice ($Window.FindName('Status')) 'Không có card mạng nào đang hoạt động và có địa chỉ IPv4. Kiểm tra cáp mạng / Wi-Fi rồi bấm Làm mới danh sách.' 'Attention'}
    Update-DeployLanDiscoveryPlan $Window
}
function Start-DeployLanDiscoveryTask($Window) {
    $view=$Window.Tag;if($view.Job){return}
    $status=$Window.FindName('Status');$entry=$Window.FindName('Interfaces').SelectedItem
    if(-not $entry){Set-DeployNotice $status 'Chọn card mạng cần quét.' 'Attention';return}
    try{$plan=Get-DeployLanScanPlan $entry @($view.Locals)}catch{Set-DeployNotice $status $_.Exception.GetBaseException().Message 'Error';return}
    if(-not $plan.Allowed){Set-DeployNotice $status $plan.Message 'Attention';return}
    $view.Cts=New-Object Threading.CancellationTokenSource
    $view.State=[hashtable]::Synchronized(@{Phase='Tcp';ProbesTotal=([int]$plan.TargetCount*@(Get-DeployLanServicePorts).Count);ProbesDone=0;HostsDetected=0;ElapsedMs=0})
    $Window.FindName('Results').ItemsSource=$null;$Window.FindName('Notes').Text='';$Window.FindName('Log').Text=''
    $Window.FindName('Progress').Value=0;$Window.FindName('ProgressText').Text=(Format-DeployLanProgress $view.State)
    Set-DeployLanDiscoveryBusy $Window $true
    Set-DeployNotice $status ('Đang quét '+$plan.Subnet.Cidr+' qua '+$entry.Name+'…') 'Working'
    try{
        $view.Job=Start-DeployWork @'
param($core,$entry,$locals,$state,$token)
$ErrorActionPreference='Stop'
. $core
$log=Get-DeployWindowsToolsLog 'LanDiscovery'
Start-DeployLanDiscoveryRun $entry $locals $state $token $log
'@ @((Join-Path $PSScriptRoot 'LanDiscovery.Core.ps1'),$entry,@($view.Locals),$view.State,$view.Cts.Token)
        $view.Timer.Start()
    }catch{
        $view.Job=$null;$view.Cts.Dispose();$view.Cts=$null;$view.State=$null
        Set-DeployLanDiscoveryBusy $Window $false
        Set-DeployNotice $status $_.Exception.GetBaseException().Message 'Error'
    }
}
# Cancel is cooperative: the scan stops scheduling probes and ends within one probe timeout. The shared worker cancellation is not used.
function Request-DeployLanDiscoveryCancel($Window) {
    $view=$Window.Tag
    if(-not $view.Job -or -not $view.Cts){return}
    $view.Cts.Cancel()
    $Window.FindName('CancelScan').IsEnabled=$false
    Set-DeployNotice ($Window.FindName('Status')) 'Đang huỷ: không tạo thêm kết nối thử, chờ các kết nối đang chạy kết thúc…' 'Working'
}
# One timer step: show progress while the worker runs; when it has finished, show its result and unlock the window.
function Step-DeployLanDiscovery($Window,$Timer) {
    $view=$Window.Tag;$job=$view.Job
    if($view.State){
        $total=[Math]::Max(1,[int]$view.State['ProbesTotal'])
        $Window.FindName('Progress').Value=[Math]::Min(100,100*[int]$view.State['ProbesDone']/$total)
        $Window.FindName('ProgressText').Text=(Format-DeployLanProgress $view.State)
    }
    if(-not $job -or -not $job.Async.IsCompleted){return}
    $Timer.Stop();$view.Job=$null
    # Where the scan really got to; 100 % is only for a scan that completed.
    $reached=if($view.State){[Math]::Min(100,100*[int]$view.State['ProbesDone']/[Math]::Max(1,[int]$view.State['ProbesTotal']))}else{0}
    try{
        $r=@(Receive-DeployWork $job)[-1]
        if($r.Result){
            $Window.FindName('Results').ItemsSource=@($r.Result.Hosts)
            $Window.FindName('Notes').Text=((@($r.Result.Notes) | ForEach-Object {'• '+$_}) -join "`n")
            $Window.FindName('Progress').Value=$(if([string]$r.Result.Outcome -ceq 'Completed'){100}else{$reached})
        }
        if($r.Log){$Window.FindName('Log').Text='Nhật ký: '+$r.Log}
        $Window.FindName('ProgressText').Text=$r.Message
        Set-DeployNotice ($Window.FindName('Status')) $r.Message $r.Kind
    }catch{Set-DeployNotice ($Window.FindName('Status')) $_.Exception.GetBaseException().Message 'Error'}
    finally{
        if($view.Cts){$view.Cts.Dispose();$view.Cts=$null}
        $view.State=$null
        Set-DeployLanDiscoveryBusy $Window $false
        Update-DeployLanDiscoveryPlan $Window
    }
}
function New-DeployLanDiscoveryWindow($Owner=$null) {
    $window=Import-DeployWindow (Join-Path $PSScriptRoot 'LanDiscoveryWindow.xml')
    $window.Tag=@{Job=$null;Timer=$null;Cts=$null;State=$null;Locals=@()}
    Set-DeployLanDiscoveryBusy $window $false
    $window.FindName('CancelScan').IsEnabled=$false
    $timer=New-DeployTimer 200 {param($sender,$event)Step-DeployLanDiscovery $sender.Tag $sender}
    $timer.Tag=$window;$window.Tag.Timer=$timer
    $window.FindName('Interfaces').Add_SelectionChanged({param($sender,$event)$owner=[Windows.Window]::GetWindow($sender);if($owner -and -not $owner.Tag.Job){Update-DeployLanDiscoveryPlan $owner}})
    $window.FindName('Refresh').Add_Click({param($sender,$event)Set-DeployLanDiscoveryInterfaces ([Windows.Window]::GetWindow($sender))})
    $window.FindName('Scan').Add_Click({param($sender,$event)Start-DeployLanDiscoveryTask ([Windows.Window]::GetWindow($sender))})
    $window.FindName('CancelScan').Add_Click({param($sender,$event)Request-DeployLanDiscoveryCancel ([Windows.Window]::GetWindow($sender))})
    $window.FindName('Close').Add_Click({param($sender,$event)[Windows.Window]::GetWindow($sender).Close()})
    $window.Add_Closing({param($sender,$event)if($sender.Tag.Job){$event.Cancel=$true}})
    $window.Add_Closed({param($sender,$event)$sender.Tag.Timer.Stop();$sender.Tag.Timer.Tag=$null;if($sender.Tag.Cts){$sender.Tag.Cts.Dispose();$sender.Tag.Cts=$null}})
    Set-DeployLanDiscoveryInterfaces $window
    if($Owner -and $Owner.IsVisible){$window.Owner=$Owner;$window.WindowStartupLocation='CenterOwner'}
    return $window
}
function Show-DeployLanDiscovery($Owner=$null){$view=New-DeployLanDiscoveryWindow $Owner;[void]$view.ShowDialog()}
