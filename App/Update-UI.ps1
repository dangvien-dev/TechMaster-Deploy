# Main WPF window's updater integration and close handshake.
$script:updateProcess = $null; $script:updateCloseRequest = $null
function Set-DeployUpdateBusy([bool]$busy) {
    $form.IsEnabled = $true
    $tabs.IsEnabled = -not $busy; $header.IsEnabled = $true; $btnRefresh.IsEnabled = -not $busy; $Navigation.IsEnabled = -not $busy
}
function Show-DeployUpdater {
    if (-not $script:updateProcess) { return }
    try {
        $script:updateProcess.Refresh()
        if ($script:updateProcess.HasExited) { Update-DeployUpdaterState; return }
        $handle=$script:updateProcess.MainWindowHandle
        if ($handle -ne [IntPtr]::Zero) { [void][TechMaster.DesktopIdentity]::ActivateWindow($handle) }
        else { Set-Status 'Đang mở cập nhật. Bạn có thể bấm Cập nhật để gọi lại cửa sổ.' }
    } catch { Set-Status 'Chưa gọi lại được cửa sổ cập nhật. Dùng Alt + Tab để kiểm tra.' }
}
function Update-DeployUpdaterState {
    if (-not $script:updateProcess) { return }
    if ($script:updateProcess.HasExited) {
        $updateTimer.Stop(); $script:updateProcess.Dispose(); $script:updateProcess = $null
        if ($script:updateCloseRequest -and (Test-Path -LiteralPath $script:updateCloseRequest -PathType Leaf)) { Remove-Item -LiteralPath $script:updateCloseRequest -Force -ErrorAction SilentlyContinue }
        $script:updateCloseRequest = $null
        Set-DeployUpdateBusy $false
        Request-DeployUpdateNotification
        $form.Activate() | Out-Null; Set-Status 'Đã đóng cửa sổ cập nhật.'
        return
    }
    if ($script:updateCloseRequest) {
        $statePath=Join-Path (Split-Path -Parent $script:updateCloseRequest) 'window-state.json'
        try {
            if(Test-Path -LiteralPath $statePath){
                $state=[IO.File]::ReadAllText($statePath)|ConvertFrom-Json
                if($state.state -eq 'Latest'){Set-DeployUpdateAvailability $false}
                elseif($state.state -in 'Available','Ready'){Set-DeployUpdateAvailability $true}
                if($state.message){Set-Status ($state.message+' · Bấm Cập nhật để mở lại cửa sổ.')}
            }
        } catch {}
    }
    if ($script:updateCloseRequest -and (Test-Path -LiteralPath $script:updateCloseRequest -PathType Leaf)) {
        try { $request = [IO.File]::ReadAllText($script:updateCloseRequest) } catch [IO.IOException] { return }
        if ($request -ceq 'close') { $updateTimer.Stop(); $script:updateClosing = $true; $form.Close() }
    }
}
$updateTimer = New-DeployTimer 300 { Update-DeployUpdaterState }
function Start-DeployUpdater([string]$mode, [string]$zipPath = '') {
    if($script:updateProcess){Show-DeployUpdater;return}
    if (($script:desktopProcess -and -not $script:desktopProcess.HasExited) -or $script:officeRun -or $script:basicAppRun -or $script:mediaDownload -or $script:uiWork -or $script:updateProcess -or ($script:updateInline -and $script:updateInline.Job)) {
        Show-DeployMessage 'Chờ các thao tác đang chạy kết thúc rồi cập nhật.' 'Cập nhật'
        return
    }
    Stop-DeployUpdateProbe
    try {
        $runner = Join-Path $env:LOCALAPPDATA ('TechMaster Deploy/Update Runner/' + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $runner -Force -ErrorAction Stop | Out-Null
        foreach ($file in 'Update.Core.ps1', 'Update-App.ps1', 'Update.Engine.ps1', 'Wpf.Runtime.ps1', 'UpdaterWindow.xml', 'ConfirmWindow.xml', 'DesktopIdentity.cs', 'TechMaster.ico') {
            Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination $runner -ErrorAction Stop
        }
        $script:updateCloseRequest = Join-Path $runner 'close.request'
        $command = "& '{0}' -Root '{1}' -Mode {2} -ParentId {3} -CloseRequestPath '{4}'" -f (Join-Path $runner 'Update-App.ps1').Replace("'", "''"), $Root.Replace("'", "''"), $mode, $PID, $script:updateCloseRequest.Replace("'", "''")
        if ($zipPath) { $command += " -PackagePath '{0}'" -f $zipPath.Replace("'", "''") }
        $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($command))
        $powerShell = Join-Path $env:SystemRoot 'System32/WindowsPowerShell/v1.0/powershell.exe'
        $script:updateProcess = Start-Process -FilePath $powerShell -ArgumentList ('-NoLogo -NoProfile -STA -ExecutionPolicy Bypass -EncodedCommand ' + $encoded) -WorkingDirectory $runner -WindowStyle Hidden -PassThru -ErrorAction Stop
        try { $null = $script:updateProcess.Handle } catch [InvalidOperationException] {}
        Set-DeployUpdateBusy $true; Set-Status 'Tiếp tục trong cửa sổ cập nhật.'; $updateTimer.Start()
    } catch {
        $script:updateCloseRequest = $null; Set-DeployUpdateBusy $false
        Show-DeployMessage $_.Exception.Message 'Không mở được cập nhật' 'Error'
    }
}
# Inline (in-window) update steps. Only read-only engine operations run in this process:
# Check, History and RollbackInfo. Download/Prepare, Apply and Rollback stay in the separate
# updater process (Update-App.ps1), which owns package verification, explicit confirmation,
# backup, the close handshake and relaunch. Inline state lives in script variables and the
# page's own controls, so navigating to another page and back keeps it.
$script:updateInline = @{ Job = $null; Work = ''; Operation = ''; State = 'Idle' }
function Get-DeployUpdateInlineView([string]$state) {
    switch ($state) {
        'Checking'      { return @{ heading = 'Đang xử lý'; kind = 'Working'; busy = $true; action = '' } }
        'Latest'        { return @{ heading = 'Đã kiểm tra'; kind = 'Success'; busy = $false; action = '' } }
        'Available'     { return @{ heading = 'Có bản cập nhật mới'; kind = 'Info'; busy = $false; action = 'Online'; label = 'Mở cửa sổ cập nhật để tải và cài đặt…'; hint = ' Việc tải, kiểm tra gói và cài đặt (có xác nhận) tiếp tục trong cửa sổ cập nhật.' } }
        'RollbackReady' { return @{ heading = 'Khôi phục phiên bản'; kind = 'Info'; busy = $false; action = 'Rollback'; label = 'Mở cửa sổ cập nhật để khôi phục…'; hint = ' Việc khôi phục cần xác nhận trong cửa sổ cập nhật.' } }
        'History'       { return @{ heading = 'Lịch sử cập nhật'; kind = 'Info'; busy = $false; action = '' } }
        'Error'         { return @{ heading = 'Chưa hoàn tất'; kind = 'Error'; busy = $false; action = '' } }
        default         { return @{ heading = 'Sẵn sàng'; kind = 'Info'; busy = $false; action = '' } }
    }
}
function Set-DeployUpdateInlineView([string]$state, [string]$message, [string]$current = '', $newVersion = $null, [string]$kind = '') {
    $script:updateInline.State = $state
    $view = Get-DeployUpdateInlineView $state
    $updInline.Visibility = 'Visible'
    $updHeading.Text = $view.heading
    if ($current) { $updCurrent.Text = $current }
    if ($null -ne $newVersion) { $updNew.Text = [string]$newVersion }
    Set-DeployNotice $updMessage ($message + $view.hint) $(if ($kind) { $kind } else { $view.kind })
    $updProgress.IsIndeterminate = $view.busy
    if (-not $view.busy) { $updProgress.Value = 0 }
    $updContinue.Tag = $view.action
    if ($view.action) { $updContinue.Content = $view.label; $updContinue.Visibility = 'Visible' } else { $updContinue.Visibility = 'Collapsed' }
    $updHistoryBox.Visibility = if ($state -eq 'History') { 'Visible' } else { 'Collapsed' }
    foreach ($button in $checkUpdate, $localUpdate, $historyUpdate, $rollbackUpdate) { $button.IsEnabled = -not $view.busy }
}
function Remove-DeployUpdateInlineWork {
    $work = [string]$script:updateInline.Work; $script:updateInline.Work = ''
    if (-not $work) { return }
    try {
        # Remove only the private directory this inline step created.
        $base = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'TechMaster Deploy/Update Inline'))
        $full = [IO.Path]::GetFullPath($work)
        if ($full.StartsWith($base + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase) -and (Test-Path -LiteralPath $full)) {
            Remove-Item -LiteralPath $full -Recurse -Force -ErrorAction SilentlyContinue
        }
    } catch {}
}
function Start-DeployUpdateInline([ValidateSet('Check', 'History', 'RollbackInfo')][string]$operation) {
    if ($script:updateProcess) { Show-DeployUpdater; return }
    if ($script:updateInline.Job) { return }
    try {
        $work = Join-Path $env:LOCALAPPDATA ('TechMaster Deploy/Update Inline/' + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $work -Force -ErrorAction Stop | Out-Null
        $script:updateInline.Work = $work; $script:updateInline.Operation = $operation
        # The progress bar is indeterminate: it shows "processing", not a download percentage.
        $startMessage = switch ($operation) { 'Check' { 'Đang kiểm tra phiên bản mới (chỉ xử lý, chưa tải gói cập nhật)…' } 'History' { 'Đang đọc lịch sử cập nhật…' } default { 'Đang đọc thông tin khôi phục…' } }
        if ($operation -eq 'Check') { Set-DeployUpdateInlineView 'Checking' $startMessage '' '–' } else { Set-DeployUpdateInlineView 'Checking' $startMessage }
        $script:updateInline.Job = Start-DeployWork @'
param($directory, $operation, $root, $work)
$ErrorActionPreference = 'Stop'
. (Join-Path $directory 'Update.Core.ps1')
. (Join-Path $directory 'Update.Engine.ps1')
$result = Invoke-DeployUpdateTask -Operation $operation -Root $root -Work $work -Release $null
[pscustomobject]@{ Result = $result; Current = (Get-DeployVersion $root).ToString() }
'@ @($PSScriptRoot, $operation, $Root, $work)
        $updateInlineTimer.Start()
    } catch {
        Remove-DeployUpdateInlineWork
        Set-DeployUpdateInlineView 'Error' $_.Exception.GetBaseException().Message
    }
}
function Update-DeployUpdateInline {
    $job = $script:updateInline.Job
    if (-not $job -or -not $job.Async.IsCompleted) { return }
    $updateInlineTimer.Stop(); $script:updateInline.Job = $null
    $operation = [string]$script:updateInline.Operation
    try {
        $items = @(Receive-DeployWork $job)
        if ($job.Cancelled) { Set-DeployUpdateInlineView 'Idle' 'Đã huỷ. Ứng dụng hiện tại được giữ nguyên.' }
        else {
            $result = $items[-1].Result; $current = [string]$items[-1].Current; $message = [string]$result.message
            switch ([string]$result.state) {
                'Available' {
                    $version = [string]$result.release.version
                    Set-DeployUpdateInlineView 'Available' $message $current $version
                    if ($operation -eq 'Check') { Set-DeployUpdateAvailability $true $version }
                }
                'Latest' {
                    if ($operation -eq 'Check') { Set-DeployUpdateInlineView 'Latest' $message $current '–'; Set-DeployUpdateAvailability $false }
                    else { Set-DeployUpdateInlineView 'Latest' $message $current $null 'Info' }
                }
                'RollbackReady' { Set-DeployUpdateInlineView 'RollbackReady' $message $current }
                'History' { $updHistory.ItemsSource = @($result.rows); Set-DeployUpdateInlineView 'History' $message $current }
                default { Set-DeployUpdateInlineView 'Error' 'Chưa nhận được kết quả hợp lệ từ bước kiểm tra.' $current }
            }
        }
    } catch {
        if ($job.Cancelled) { Set-DeployUpdateInlineView 'Idle' 'Đã huỷ. Ứng dụng hiện tại được giữ nguyên.' }
        else { Set-DeployUpdateInlineView 'Error' $_.Exception.GetBaseException().Message }
    } finally { Remove-DeployUpdateInlineWork }
}
function Stop-DeployUpdateInline {
    # Called when the main window closes, so the timer-driven Update-DeployUpdateInline will
    # not run again. Cancel the worker, wait (bounded) until it has really stopped, then
    # release its pipeline/runspace and remove only this step's own directory. If the worker
    # has not stopped in time, leave both its runspace and its directory alone: deleting a
    # directory under a live writer is worse than a small leftover folder.
    $updateInlineTimer.Stop()
    $job = $script:updateInline.Job
    if (-not $job) { return }
    $script:updateInline.Job = $null
    Request-DeployWorkCancel $job
    $stopped = $job.Async.IsCompleted
    if (-not $stopped) { $stopped = $job.Async.AsyncWaitHandle.WaitOne(3000) }
    if (-not $stopped) { return }
    # EndInvoke reports the stop we requested (PipelineStoppedException); Receive-DeployWork
    # disposes the pipeline and runspace in its finally block either way.
    try { $null = Receive-DeployWork $job } catch { if (-not $job.Cancelled) { throw } }
    Remove-DeployUpdateInlineWork
}
$updateInlineTimer = New-DeployTimer 200 { Update-DeployUpdateInline }
$form.Add_Closed({ Stop-DeployUpdateInline })
Bind-Click 'checkUpdate' { Start-DeployUpdateInline 'Check' }
Bind-Click 'localUpdate' { Start-DeployUpdater 'Local' }
Bind-Click 'historyUpdate' { Start-DeployUpdateInline 'History' }
Bind-Click 'rollbackUpdate' { Start-DeployUpdateInline 'RollbackInfo' }
Bind-Click 'updContinue' { $mode = [string]$updContinue.Tag; if ($mode -in 'Online', 'Rollback') { Start-DeployUpdater $mode } }
Bind-Click 'changeLogUpdate' { Show-DeployChangeLog $Root $form }
