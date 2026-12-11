param([string]$Path = '', [switch]$ValidateOnly)
# Office Rescue Phase 1 window. Diagnosis runs in a background runspace (Start-DeployWork) and is
# read-only; the only file this window writes is the report, under %LOCALAPPDATA%, never the source.
$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'App/Wpf.Runtime.ps1')
. (Join-Path $PSScriptRoot 'Office-Rescue.Core.ps1')
$rescueWindow = Import-DeployWindow (Join-Path $PSScriptRoot 'Office-Rescue.xml')
$script:rescue = @{ Job = $null; Report = $null; ReportText = ''; CloseRequested = $false; Progress = [hashtable]::Synchronized(@{ Stage = '' }); ExitCode = 0 }
function Get-RescueControl([string]$Name) { $rescueWindow.FindName($Name) }
if ($Path) { (Get-RescueControl 'FilePath').Text = $Path }

function Set-RescueBusy([bool]$Busy) {
    foreach ($name in 'Browse', 'Inspect', 'FilePath') { (Get-RescueControl $name).IsEnabled = -not $Busy }
    (Get-RescueControl 'Cancel').IsEnabled = $Busy
    foreach ($name in 'CopyReport', 'SaveReport') { (Get-RescueControl $name).IsEnabled = (-not $Busy) -and [bool]$script:rescue.ReportText }
    (Get-RescueControl 'Progress').IsIndeterminate = $Busy
}

function Start-RescueInspection {
    if ($script:rescue.Job) { return }
    $target = ([string](Get-RescueControl 'FilePath').Text).Trim().Trim('"')
    if (-not $target) { Set-DeployNotice (Get-RescueControl 'Status') 'Chọn hoặc dán đường dẫn tài liệu trước.' 'Attention'; return }
    $script:rescue.Report = $null; $script:rescue.ReportText = ''
    (Get-RescueControl 'Report').Text = ''; (Get-RescueControl 'Verdict').Text = 'Đang kiểm tra…'
    $script:rescue.Progress.Stage = 'Đang chuẩn bị…'
    Set-RescueBusy $true
    Set-DeployNotice (Get-RescueControl 'Status') 'Đang kiểm tra (chỉ đọc)…' 'Working'
    $script:rescue.Job = Start-DeployWork @'
param($directory, $path, $progress)
$ErrorActionPreference = 'Stop'
. (Join-Path $directory 'Office-Rescue.Engine.ps1')
Invoke-OfficeRescueDiagnosis -Path $path -Progress $progress
'@ @($PSScriptRoot, $target, $script:rescue.Progress)
    $rescueTimer.Start()
}

function Show-RescueReport($Report) {
    $script:rescue.Report = $Report
    $script:rescue.ReportText = Format-OfficeRescueReport $Report
    (Get-RescueControl 'Report').Text = $script:rescue.ReportText
    (Get-RescueControl 'Verdict').Text = Get-OfficeRescueVerdictText $Report.Classification
    $kind = switch ($Report.Classification) { 'MALICIOUS' { 'Error' } 'SUSPICIOUS' { 'Attention' } 'CLEAN' { 'Success' } default { 'Info' } }
    Set-DeployNotice (Get-RescueControl 'Status') ('Đã kiểm tra xong: {0}. Tệp gốc không bị thay đổi bởi công cụ.' -f $Report.Classification) $kind
}

$rescueTimer = New-DeployTimer 200 {
    $job = $script:rescue.Job
    if (-not $job) { $rescueTimer.Stop(); return }
    if (-not $job.Async.IsCompleted) {
        if ($script:rescue.Progress.Stage) { (Get-RescueControl 'Status').Text = $script:rescue.Progress.Stage }
        return
    }
    $rescueTimer.Stop(); $script:rescue.Job = $null
    try {
        $result = @(Receive-DeployWork $job)
        if ($job.Cancelled) { (Get-RescueControl 'Verdict').Text = 'Đã huỷ.'; Set-DeployNotice (Get-RescueControl 'Status') 'Đã huỷ kiểm tra. Không có thay đổi nào trên tệp.' 'Info' }
        elseif ($result.Count) { Show-RescueReport $result[-1] }
        else { throw 'Không nhận được kết quả kiểm tra.' }
    } catch {
        if ($job.Cancelled) { (Get-RescueControl 'Verdict').Text = 'Đã huỷ.'; Set-DeployNotice (Get-RescueControl 'Status') 'Đã huỷ kiểm tra. Không có thay đổi nào trên tệp.' 'Info' }
        else { $script:rescue.ExitCode = 1; (Get-RescueControl 'Verdict').Text = 'Lỗi khi kiểm tra.'; Set-DeployNotice (Get-RescueControl 'Status') $_.Exception.GetBaseException().Message 'Error' }
    } finally {
        Set-RescueBusy $false
        if ($script:rescue.CloseRequested) { $rescueWindow.Close() }
    }
}

function Save-RescueReport {
    if (-not $script:rescue.Report) { return }
    $folder = Join-Path $env:LOCALAPPDATA 'TechMaster Deploy\Office Rescue'
    $base = Join-Path $folder ('Report_' + (Get-Date -Format 'yyyyMMdd_HHmmss') + '_' + [guid]::NewGuid().ToString('N').Substring(0, 6))
    $source = [string]$script:rescue.Report.File.Path
    foreach ($candidate in ($base + '.txt'), ($base + '.json')) {
        if ($source -and [string]::Equals([IO.Path]::GetFullPath($candidate), [IO.Path]::GetFullPath($source), [StringComparison]::OrdinalIgnoreCase)) { throw 'Đường dẫn báo cáo trùng tệp gốc.' }
    }
    New-Item -ItemType Directory -Path $folder -Force | Out-Null
    $encoding = New-Object Text.UTF8Encoding($true)
    [IO.File]::WriteAllText($base + '.txt', $script:rescue.ReportText, $encoding)
    [IO.File]::WriteAllText($base + '.json', ($script:rescue.Report | ConvertTo-Json -Depth 6), $encoding)
    return $base + '.txt'
}

(Get-RescueControl 'Browse').Add_Click({
    $picked = Select-DeployFile 'Chọn tài liệu Word / Excel cần kiểm tra' 'Tài liệu Word / Excel|*.doc;*.docx;*.docm;*.dot;*.dotx;*.dotm;*.xls;*.xlsx;*.xlsm;*.xlt;*.xltx;*.xltm|Tất cả tệp|*.*'
    if ($picked) { (Get-RescueControl 'FilePath').Text = $picked; Set-DeployNotice (Get-RescueControl 'Status') 'Bấm Kiểm tra để phân tích (chỉ đọc).' 'Info' }
})
(Get-RescueControl 'Inspect').Add_Click({ Start-RescueInspection })
(Get-RescueControl 'Cancel').Add_Click({ Request-DeployWorkCancel $script:rescue.Job; Set-DeployNotice (Get-RescueControl 'Status') 'Đang huỷ…' 'Working' })
(Get-RescueControl 'CopyReport').Add_Click({ if ($script:rescue.ReportText) { [Windows.Clipboard]::SetText($script:rescue.ReportText); Set-DeployNotice (Get-RescueControl 'Status') 'Đã sao chép báo cáo.' 'Success' } })
(Get-RescueControl 'SaveReport').Add_Click({
    try { $saved = Save-RescueReport; if ($saved) { Set-DeployNotice (Get-RescueControl 'Status') ('Đã lưu báo cáo: ' + $saved) 'Success' } }
    catch { Set-DeployNotice (Get-RescueControl 'Status') ('Không lưu được báo cáo: ' + $_.Exception.GetBaseException().Message) 'Error' }
})
(Get-RescueControl 'Close').Add_Click({ $rescueWindow.Close() })
$rescueWindow.Add_Closing({
    param($sender, $event)
    if ($script:rescue.Job) { $event.Cancel = $true; $script:rescue.CloseRequested = $true; Request-DeployWorkCancel $script:rescue.Job; Set-DeployNotice (Get-RescueControl 'Status') 'Đang huỷ kiểm tra trước khi đóng…' 'Working' }
})
Set-RescueBusy $false
if ($ValidateOnly) { return $rescueWindow }
try { [void]$rescueWindow.ShowDialog() } finally { $rescueTimer.Stop() }
exit $script:rescue.ExitCode
