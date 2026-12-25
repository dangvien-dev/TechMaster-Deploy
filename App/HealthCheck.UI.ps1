# T1-1 (issue 116) window of the read-only health check. The worker never touches a control: a timer shows the items it has finished.
function Set-DeployHealthBusy($Window,[bool]$Busy) {
    $Window.FindName('Run').IsEnabled=-not $Busy
    $Window.FindName('Copy').IsEnabled=-not $Busy -and [bool]$Window.Tag.Result
}
function Show-DeployHealthItems($Window) {
    $view=$Window.Tag;if(-not $view.State){return}
    $items=$view.State.Items.ToArray()
    if($items.Count -eq $view.Shown){return}
    $view.Shown=$items.Count
    $Window.FindName('Results').ItemsSource=@(Get-DeployHealthSorted $items | ForEach-Object {[pscustomobject]@{Title=$_.Title;Result=(Get-DeployHealthStateText $_);Detail=$_.Detail;Advice=$_.Advice}})
}
function Start-DeployHealthTask($Window) {
    $view=$Window.Tag;if($view.Job){return}
    $view.State=New-DeployHealthState;$view.Shown=0;$view.Result=$null
    $Window.FindName('Results').ItemsSource=$null;$Window.FindName('Log').Text=''
    Set-DeployHealthBusy $Window $true
    Set-DeployNotice ($Window.FindName('Status')) 'Đang khám máy…' 'Working'
    try{
        $view.Job=Start-DeployWork @'
param($core,$state)
$ErrorActionPreference='Stop'
. $core
Start-DeployHealthRun $state
'@ @((Join-Path $PSScriptRoot 'HealthCheck.Core.ps1'),$view.State)
        $view.Timer.Start()
    }catch{
        $view.Job=$null
        Set-DeployHealthBusy $Window $false
        Set-DeployNotice ($Window.FindName('Status')) $_.Exception.GetBaseException().Message 'Error'
    }
}
# One timer step: show what is finished; when the worker has ended, release it once, show the summary and close if that was asked for.
function Step-DeployHealthCheck($Window,$Timer) {
    $view=$Window.Tag;$job=$view.Job
    if(-not $job){return}
    Show-DeployHealthItems $Window
    if(-not $job.Async.IsCompleted){
        $current=[string]$view.State.Current
        if($current -and -not $view.Closing){Set-DeployNotice ($Window.FindName('Status')) ('Đang đọc: '+$current+'…') 'Working'}
        return
    }
    $Timer.Stop();$view.Job=$null
    try{
        $r=@(Receive-DeployWork $job)[-1]
        Show-DeployHealthItems $Window
        $view.Result=[pscustomobject]@{Items=$view.State.Items.ToArray();Summary=$r.Summary;Time=(Get-Date)}
        Set-DeployNotice ($Window.FindName('Status')) $r.Summary.Text $r.Summary.Kind
        $Window.FindName('Log').Text=if($r.LogProblem){'Không ghi được nhật ký; kết quả trên màn hình vẫn đầy đủ.'}else{'Nhật ký: '+$r.Log}
    }catch{Set-DeployNotice ($Window.FindName('Status')) $_.Exception.GetBaseException().Message 'Error'}
    finally{Set-DeployHealthBusy $Window $false}
    if($view.Closing){$Window.Close()}
}
function Set-DeployHealthClipboard([string]$Text) {[Windows.Clipboard]::SetText($Text)}
function Copy-DeployHealthResult($Window) {
    $result=$Window.Tag.Result;if(-not $result){return}
    try{
        Set-DeployHealthClipboard (Format-DeployHealthText $result.Items $result.Summary $result.Time $env:COMPUTERNAME)
        Set-DeployNotice ($Window.FindName('Status')) ('Đã sao chép kết quả. '+$result.Summary.Text) $result.Summary.Kind
    }catch{Set-DeployNotice ($Window.FindName('Status')) 'Chưa sao chép được vì ứng dụng khác đang giữ clipboard. Bấm Sao chép kết quả để thử lại.' 'Attention'}
}
function New-DeployHealthWindow($Owner=$null) {
    $window=Import-DeployWindow (Join-Path $PSScriptRoot 'HealthCheckWindow.xml')
    $window.Tag=@{Job=$null;Timer=$null;State=$null;Shown=0;Result=$null;Closing=$false}
    $window.FindName('Notes').Text=Get-DeployHealthNote
    $timer=New-DeployTimer 200 {param($sender,$event)Step-DeployHealthCheck $sender.Tag $sender}
    $timer.Tag=$window;$window.Tag.Timer=$timer
    $window.FindName('Run').Add_Click({param($sender,$event)Start-DeployHealthTask ([Windows.Window]::GetWindow($sender))})
    $window.FindName('Copy').Add_Click({param($sender,$event)Copy-DeployHealthResult ([Windows.Window]::GetWindow($sender))})
    $window.FindName('Close').Add_Click({param($sender,$event)[Windows.Window]::GetWindow($sender).Close()})
    $window.Add_Loaded({param($sender,$event)Start-DeployHealthTask $sender})
    # Closing while a source is being read: no new source starts and the window closes when the current one ends, within its own time limit.
    $window.Add_Closing({param($sender,$event)
        $view=$sender.Tag;if(-not $view.Job){return}
        $event.Cancel=$true;$view.Closing=$true;$view.State.Cancel=$true
        $sender.FindName('Close').IsEnabled=$false
        Set-DeployNotice ($sender.FindName('Status')) 'Đang dừng: chờ mục đang đọc kết thúc rồi tự đóng…' 'Working'
    })
    $window.Add_Closed({param($sender,$event)$sender.Tag.Timer.Stop();$sender.Tag.Timer.Tag=$null})
    if($Owner -and $Owner.IsVisible){$window.Owner=$Owner;$window.WindowStartupLocation='CenterOwner'}
    return $window
}
function Show-DeployHealthCheck($Owner=$null){$view=New-DeployHealthWindow $Owner;[void]$view.ShowDialog()}
