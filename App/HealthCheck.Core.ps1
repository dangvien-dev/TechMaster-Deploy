# T1-1 (issue 116) computer health check, read-only. Reading Windows and judging what was read are separate: the judge functions take plain values.
# Invariant: missing data never means good data. A value that is absent, invalid, unknown or not read in time becomes Unknown, never Ok.
# Every threshold is a screening limit chosen for TechMaster Deploy, not a Microsoft or manufacturer standard.
# It changes no setting. It writes one log and one temporary folder for the battery report. That folder is removed and checked; a failed cleanup is shown, never hidden.
# Private data: serial numbers, PNP instance IDs, user names and exception text never enter Raw, the log or the copied text.
. (Join-Path $PSScriptRoot 'Windows.Tools.ps1')
$script:DeployHealthLimits=[pscustomobject]@{CimSeconds=15;BatterySeconds=20;WearPercent=80;SystemFreePercent=10;SystemFreeBytes=15GB;OtherFreePercent=5;BatteryReplacePercent=40;BatteryWatchPercent=60;DeviceNames=5}
$script:DeployHealthGroups='Disk','Volume','Battery','Memory','Device'

# ---------- Values ----------
# A whole number of zero or more, or $null. Zero stays zero: whether zero is valid is decided field by field.
function ConvertTo-DeployHealthNumber($Value) {
    $number=[uint64]0
    if($null -ne $Value -and [uint64]::TryParse([string]$Value,[Globalization.NumberStyles]::None,[Globalization.CultureInfo]::InvariantCulture,[ref]$number)){return $number}
    return $null
}
function Format-DeployHealthSize($Bytes) {[string][Math]::Round([double]$Bytes/1GB)}
function New-DeployHealthItem([string]$Id,[string]$Group,[string]$Title,[ValidateSet('Ok','Warning','Error','Info','Unknown')][string]$State,[string]$Detail,[string]$Advice='',$Raw=$null) {
    if($null -eq $Raw){$Raw=[ordered]@{}}
    [pscustomobject]@{Id=$Id;Group=$Group;Title=$Title;State=$State;Detail=$Detail;Advice=$Advice;Raw=$Raw}
}
# Why a source was not read. Exception text is dropped, and so is the error id, because PowerShell can copy the text into it.
# WMI reports an expired OperationTimeoutSec as HRESULT 0x40004 (WBEM_S_TIMEDOUT), seen on Windows 11 build 26200.
function Get-DeployHealthFailure($Record) {
    $exception=$Record.Exception;$base=$exception.GetBaseException()
    $late=([string]$Record.FullyQualifiedErrorId).StartsWith('HRESULT 0x40004') -or $base -is [TimeoutException]
    [pscustomobject]@{Reason=$(if($late){'TimedOut'}else{'QueryFailed'});Type=$base.GetType().Name;HResult=('0x{0:X8}' -f $base.HResult)}
}

# ---------- Judging ----------
function Get-DeployHealthDiskKind($Disk) {
    $media=ConvertTo-DeployHealthNumber $Disk.MediaType;$bus=ConvertTo-DeployHealthNumber $Disk.BusType
    if($media -eq 4 -or $bus -eq 17){return 'SSD'}
    if($media -eq 3){return 'HDD'}
    return ''
}
# Wear is the used share of the estimated life. Hard disks also return 0, so 0 is never read as "not worn".
function Get-DeployHealthWearText([string]$Kind,$Wear) {
    if($Kind -ceq 'HDD'){return 'Windows chưa cung cấp chỉ số hao mòn phù hợp cho loại ổ này'}
    if($Kind -cne 'SSD'){return 'Không xác định được loại ổ nên không đánh giá hao mòn'}
    if($null -eq $Wear){return 'Không có số liệu hao mòn'}
    if($Wear -eq 0){return 'Ổ báo chỉ số hao mòn 0; chưa đủ căn cứ kết luận ổ chưa hao mòn'}
    return ('Hao mòn '+$Wear+'%')
}
# $Counter: Found and the counter values, or $null when $Failure says why the counter query did not finish. The first matching row of the issue 116 table wins.
function Get-DeployHealthDiskItem($Disk,$Counter,$Failure=$null) {
    $limits=$script:DeployHealthLimits
    $health=ConvertTo-DeployHealthNumber $Disk.HealthStatus
    $codes=@(@($Disk.OperationalStatus) | Where-Object {$null -ne $_} | ForEach-Object {ConvertTo-DeployHealthNumber $_})
    $kind=Get-DeployHealthDiskKind $Disk
    $found=-not $Failure -and $Counter -and $Counter.Found
    $read=$null;$write=$null;$wear=$null;$temperature=$null;$maximum=$null;$hours=$null
    if($found){
        $read=ConvertTo-DeployHealthNumber $Counter.ReadErrorsUncorrected;$write=ConvertTo-DeployHealthNumber $Counter.WriteErrorsUncorrected
        $temperature=ConvertTo-DeployHealthNumber $Counter.Temperature;$maximum=ConvertTo-DeployHealthNumber $Counter.TemperatureMax;$hours=ConvertTo-DeployHealthNumber $Counter.PowerOnHours
        if($kind -ceq 'SSD'){$wear=ConvertTo-DeployHealthNumber $Counter.Wear}
    }
    $good=$health -eq 0 -and $null -ne $health -and $codes.Count -and -not @($codes | Where-Object {$_ -ne 2}).Count
    $state='Unknown';$reason='UnknownCode';$advice='';$backup='Sao lưu dữ liệu trước khi làm việc khác trên máy này.'
    if($health -eq 2 -or @($codes | Where-Object {$_ -in 5,6,7,0xD004,0xD007}).Count){$state='Error';$text='Windows báo ổ có lỗi';$advice=$backup}
    elseif($health -eq 1 -or @($codes | Where-Object {$_ -in 3,4}).Count){$state='Warning';$text='Windows cảnh báo về ổ này';$advice=$backup}
    elseif($read -gt 0 -or $write -gt 0){$state='Warning';$text='Phát hiện lỗi đọc/ghi chưa sửa được';$advice=$backup}
    elseif($null -ne $wear -and $wear -ge $limits.WearPercent){$state='Warning';$text='Ổ đã hao mòn nhiều';$advice=$backup}
    elseif($temperature -gt 0 -and $maximum -gt 0 -and $temperature -ge $maximum){$state='Warning';$text='Nhiệt độ chạm mức tối đa của ổ';$advice='Kiểm tra quạt và khe thoát nhiệt.'}
    elseif(-not $good){$text='Không xác định được trạng thái ổ'}
    elseif($Failure){$text='Không đọc được bộ đếm lỗi của ổ';$reason=$Failure.Reason}
    elseif($null -eq $read -or $null -eq $write){$text='Windows chưa báo lỗi; ổ không cung cấp đủ số liệu';$reason='NotProvided';$advice='Muốn biết tình trạng thật của ổ, dùng phần mềm đọc SMART.'}
    else{$state='Ok';$text='Đủ số liệu, chưa phát hiện dấu hiệu bất thường'}
    $size=ConvertTo-DeployHealthNumber $Disk.Size
    $label=$(if($kind){$kind}else{'Ổ chưa rõ loại'});if($size){$label+=' '+(Format-DeployHealthSize $size)+' GB'}
    $parts=@($text,$label)
    if($found){
        $parts+=Get-DeployHealthWearText $kind $wear
        if($temperature -gt 0){$parts+=[string]$temperature+' °C'}
        if($hours -gt 0){$parts+='đã chạy '+$hours+' giờ'}
    }
    $raw=[ordered]@{Index=[string]$Disk.Index;MediaType=(ConvertTo-DeployHealthNumber $Disk.MediaType);BusType=(ConvertTo-DeployHealthNumber $Disk.BusType);Size=$size;HealthStatus=$health;OperationalStatus=$codes;ReadErrorsUncorrected=$read;WriteErrorsUncorrected=$write;Wear=$wear;Temperature=$temperature;TemperatureMax=$maximum;PowerOnHours=$hours}
    if($state -ceq 'Unknown'){$raw.Reason=$reason}
    New-DeployHealthItem ('disk-'+$Disk.Index) 'Disk' ('Ổ cứng '+$Disk.Index) $state ($parts -join ' · ') $advice $raw
}
# $Mapped: drive letters that have a physical partition, or $null when $Failure says why that list was not read. DriveType 3 also covers virtual drives (seen in the survey).
function Get-DeployHealthVolumeItem($Volume,[string]$SystemDrive,$Mapped,$Failure=$null) {
    $limits=$script:DeployHealthLimits
    $letter=[string]$Volume.Letter;$size=ConvertTo-DeployHealthNumber $Volume.Size;$free=ConvertTo-DeployHealthNumber $Volume.FreeSpace;$system=$letter -eq $SystemDrive
    $raw=[ordered]@{Letter=$letter;Size=$size;FreeSpace=$free}
    $id='volume-'+$letter.TrimEnd(':');$title='Ổ '+$letter
    if(-not $system -and $Failure){$raw.Reason=$Failure.Reason;return New-DeployHealthItem $id 'Volume' $title 'Unknown' 'Không đọc được danh sách phân vùng nên chưa đánh giá dung lượng' '' $raw}
    if(-not $system -and @($Mapped) -notcontains $letter){return New-DeployHealthItem $id 'Volume' $title 'Info' 'Ổ ảo hoặc không xác định được ổ vật lý; không đánh giá dung lượng' '' $raw}
    if(-not $size -or $null -eq $free){$raw.Reason='NotProvided';return New-DeployHealthItem $id 'Volume' $title 'Unknown' 'Không đọc được dung lượng' '' $raw}
    $percent=100*[double]$free/[double]$size
    $low=if($system){$percent -lt $limits.SystemFreePercent -or $free -lt $limits.SystemFreeBytes}else{$percent -lt $limits.OtherFreePercent}
    $detail='trống '+(Format-DeployHealthSize $free)+'/'+(Format-DeployHealthSize $size)+' GB ('+[Math]::Floor($percent)+'%)'
    New-DeployHealthItem $id 'Volume' $title $(if($low){'Warning'}else{'Ok'}) $detail $(if($low){'Dọn bớt hoặc chuyển dữ liệu sang ổ khác.'}else{''}) $raw
}
function Get-DeployHealthBatteryItems($Batteries) {
    $limits=$script:DeployHealthLimits;$list=@($Batteries | Where-Object {$_})
    if(-not $list.Count){return New-DeployHealthItem 'battery' 'Battery' 'Pin' 'Info' 'Máy không có pin'}
    $number=0
    foreach($battery in $list){
        $number++;$title=if($list.Count -gt 1){'Pin '+$number}else{'Pin'}
        $design=ConvertTo-DeployHealthNumber $battery.DesignCapacity;$full=ConvertTo-DeployHealthNumber $battery.FullChargeCapacity;$cycles=ConvertTo-DeployHealthNumber $battery.CycleCount
        $raw=[ordered]@{DesignCapacity=$design;FullChargeCapacity=$full;CycleCount=$cycles}
        if(-not $design -or -not $full){$raw.Reason='NotProvided';New-DeployHealthItem ('battery-'+$number) 'Battery' $title 'Unknown' 'Pin không cung cấp đủ dung lượng thiết kế và dung lượng hiện tại' '' $raw;continue}
        $percent=100*[double]$full/[double]$design;if($percent -gt 100){$percent=100};$state='Warning';$prefix='';$shown=[Math]::Floor($percent)
        if($percent -lt $limits.BatteryReplacePercent){$advice='Pin đã chai nhiều; nên thay pin.'}
        elseif($percent -lt $limits.BatteryWatchPercent){$advice='Theo dõi: pin đã chai.'}
        else{$state='Info';$advice='';$prefix='Chưa chạm ngưỡng cảnh báo của công cụ · ';$shown=[Math]::Round($percent)}
        New-DeployHealthItem ('battery-'+$number) 'Battery' $title $state ($prefix+'còn '+$shown+'% so với thiết kế'+$(if($cycles){' · '+$cycles+' chu kỳ'}else{''})) $advice $raw
    }
}
function Get-DeployHealthMemoryItem($Memory) {
    $sticks=@($Memory.Sticks | Where-Object {$_});$slots=ConvertTo-DeployHealthNumber $Memory.Slots
    $sizes=@($sticks | ForEach-Object {$n=ConvertTo-DeployHealthNumber $_.Capacity;if($n){$n}});$speeds=@($sticks | ForEach-Object {$n=ConvertTo-DeployHealthNumber $_.Speed;if($n){$n}} | Select-Object -Unique);$running=@($sticks | ForEach-Object {$n=ConvertTo-DeployHealthNumber $_.Configured;if($n){$n}} | Select-Object -Unique)
    $raw=[ordered]@{Capacities=$sizes;Speeds=$speeds;ConfiguredSpeeds=$running;Modules=$sticks.Count;Slots=$slots}
    if(-not $sticks.Count){$raw.Reason='NotProvided';return New-DeployHealthItem 'memory' 'Memory' 'RAM' 'Unknown' 'Windows không trả thông tin RAM' '' $raw}
    $total=0;foreach($n in $sizes){$total+=[double]$n}
    $parts=@($(if($sizes.Count -eq $sticks.Count){(Format-DeployHealthSize $total)+' GB'}else{'dung lượng không rõ'}))
    $parts+=if($slots){[string]$sticks.Count+'/'+$slots+' khe (theo BIOS)'}else{[string]$sticks.Count+' thanh, số khe không rõ'}
    $speed=if($speeds.Count){'tốc độ '+($speeds -join ' / ')+' MT/s'}else{'tốc độ không rõ'}
    if($running.Count -and ($running -join '/') -ne ($speeds -join '/')){$speed+=', đang chạy '+($running -join ' / ')+' MT/s'}
    New-DeployHealthItem 'memory' 'Memory' 'RAM' 'Info' (($parts+$speed) -join ' · ') '' $raw
}
# $Devices.Codes: error code -> number of devices, -1 when the code was not readable. Names go to the screen only, never to Raw or the log.
# 22, 45 and 47 (disabled, not connected, waiting for removal) are not faults here; Fix Driver skips them when it installs too.
function Get-DeployHealthDeviceItem($Devices) {
    $total=0;$faults=0;$idle=0;$blind=0;$codes=[ordered]@{}
    foreach($key in @($Devices.Codes.Keys | Sort-Object {[int]$_})){
        $count=[int]$Devices.Codes[$key];$code=[int]$key;$total+=$count;$codes[[string]$key]=$count
        if($code -lt 0){$blind+=$count}elseif($code -in 22,45,47){$idle+=$count}elseif($code -gt 0){$faults+=$count}
    }
    $raw=[ordered]@{Codes=$codes};$state='Ok';$advice='';$parts=@()
    if($faults){
        $names=@($Devices.Names | Select-Object -First $script:DeployHealthLimits.DeviceNames)
        $state='Warning';$advice='Mở Fix Driver để xem mã lỗi và cài driver.'
        $parts+=[string]$faults+' thiết bị báo lỗi: '+($names -join '; ')+$(if($faults -gt $names.Count){'; và '+($faults-$names.Count)+' thiết bị khác'}else{''})
    }elseif($blind -or -not $total){$state='Unknown';$raw.Reason=$(if($blind){'UnknownCode'}else{'NotProvided'})}
    else{$parts+='Không có thiết bị báo lỗi'}
    if($blind){$parts+=[string]$blind+' thiết bị không đọc được trạng thái'}
    if(-not $total){$parts+='Không đọc được danh sách thiết bị'}
    if($idle){$parts+=[string]$idle+' thiết bị đang tắt hoặc không còn kết nối (mã 22, 45, 47)'}
    if($total){$parts+='đã đọc '+$total+' thiết bị'}
    New-DeployHealthItem 'devices' 'Device' 'Thiết bị' $state ($parts -join ' · ') $advice $raw
}

# ---------- Reading Windows ----------
# The Storage module replaces HealthStatus and OperationalStatus with display text once it is loaded; CimInstanceProperties keeps the numbers.
function Get-DeployHealthCimValue($Item,[string]$Name) {
    $property=$Item.CimInstanceProperties[$Name]
    if($null -ne $property){return $property.Value}
}
function Get-DeployHealthDisks {
    foreach($cim in @(Get-CimInstance -Namespace 'root/Microsoft/Windows/Storage' -ClassName MSFT_PhysicalDisk -OperationTimeoutSec $script:DeployHealthLimits.CimSeconds -ErrorAction Stop)){
        [pscustomobject]@{Cim=$cim;Index=[string](Get-DeployHealthCimValue $cim 'DeviceId');MediaType=(Get-DeployHealthCimValue $cim 'MediaType');BusType=(Get-DeployHealthCimValue $cim 'BusType');Size=(Get-DeployHealthCimValue $cim 'Size');HealthStatus=(Get-DeployHealthCimValue $cim 'HealthStatus');OperationalStatus=@(Get-DeployHealthCimValue $cim 'OperationalStatus')}
    }
}
function Get-DeployHealthDiskCounter($Disk) {
    $records=@(Get-CimAssociatedInstance -InputObject $Disk.Cim -ResultClassName MSFT_StorageReliabilityCounter -OperationTimeoutSec $script:DeployHealthLimits.CimSeconds -ErrorAction Stop)
    $counter=[ordered]@{Found=[bool]$records.Count}
    foreach($name in 'ReadErrorsUncorrected','WriteErrorsUncorrected','Wear','Temperature','TemperatureMax','PowerOnHours'){$counter[$name]=if($records.Count){Get-DeployHealthCimValue $records[0] $name}else{$null}}
    [pscustomobject]$counter
}
function Read-DeployHealthVolumes {
    $seconds=$script:DeployHealthLimits.CimSeconds;$mapped=$null;$failure=$null
    $volumes=@(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' -OperationTimeoutSec $seconds -ErrorAction Stop | ForEach-Object {[pscustomobject]@{Letter=[string]$_.DeviceID;Size=$_.Size;FreeSpace=$_.FreeSpace}})
    if(-not $volumes.Count){throw 'No fixed drive was returned.'}
    try{$mapped=@(Get-CimInstance Win32_LogicalDiskToPartition -OperationTimeoutSec $seconds -ErrorAction Stop | ForEach-Object {[string]$_.Dependent.DeviceID})}catch{$failure=Get-DeployHealthFailure $_}
    foreach($volume in $volumes){Get-DeployHealthVolumeItem $volume $env:SystemDrive $mapped $failure}
}
function Read-DeployHealthMemory {
    $seconds=$script:DeployHealthLimits.CimSeconds
    $sticks=@(Get-CimInstance Win32_PhysicalMemory -OperationTimeoutSec $seconds -ErrorAction Stop | ForEach-Object {[pscustomobject]@{Capacity=$_.Capacity;Speed=$_.Speed;Configured=$_.ConfiguredClockSpeed}})
    # Use 3 is system memory; other arrays are caches or video memory. Without the slot count the modules are still shown.
    $slots=$null
    try{foreach($array in @(Get-CimInstance Win32_PhysicalMemoryArray -OperationTimeoutSec $seconds -ErrorAction Stop | Where-Object {$_.Use -eq 3})){$slots=[int]$slots+[int]$array.MemoryDevices}}catch{$slots=$null}
    Get-DeployHealthMemoryItem ([pscustomobject]@{Sticks=$sticks;Slots=$slots})
}
# The Fix Driver module is loaded inside this function only, so its functions do not reach the rest of the app.
function Read-DeployHealthDevices {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'FixClone/DriverFix.Core.ps1')
    $snapshot=Get-DriverFixSnapshot
    $codes=@{};$names=New-Object Collections.ArrayList
    foreach($device in $snapshot.All){
        $code=[int]$device.ErrorCode;$codes[[string]$code]=1+[int]$codes[[string]$code]
        # Fix Driver puts the instance ID in place of an empty name; that ID can hold a serial number.
        if($code -gt 0 -and $code -notin 22,45,47){[void]$names.Add($(if([string]$device.Name -ceq [string]$device.InstanceId){'Thiết bị không có tên'}else{[string]$device.Name}))}
    }
    Get-DeployHealthDeviceItem ([pscustomobject]@{Codes=$codes;Names=$names.ToArray()})
}
# Runs one process with a hard limit. Only the process started here is ever stopped.
function Invoke-DeployHealthProcess([string]$File,[string]$Arguments,[int]$Seconds) {
    $info=New-Object Diagnostics.ProcessStartInfo
    $info.FileName=$File;$info.Arguments=$Arguments;$info.UseShellExecute=$false;$info.CreateNoWindow=$true;$info.RedirectStandardOutput=$true;$info.RedirectStandardError=$true
    $process=[Diagnostics.Process]::Start($info)
    try{
        # Both streams are drained so a full pipe cannot block the process; their text is not used.
        $output=$process.StandardOutput.ReadToEndAsync();$errors=$process.StandardError.ReadToEndAsync()
        $late=-not $process.WaitForExit($Seconds*1000);$stopped=$true
        if($late){try{$process.Kill()}catch{};$stopped=$process.WaitForExit(5000)}
        # A broken pipe must not hide whether the process has stopped.
        try{[void][Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]@($output,$errors),2000)}catch{}
        [pscustomobject]@{TimedOut=$late;Stopped=$stopped;ExitCode=$(if($stopped){$process.ExitCode}else{$null})}
    }finally{$process.Dispose()}
}
function Invoke-DeployHealthPowercfg([string]$OutFile,[int]$Seconds) {
    Invoke-DeployHealthProcess (Join-Path ([Environment]::SystemDirectory) 'powercfg.exe') ('/batteryreport /output "'+$OutFile+'" /xml') $Seconds
}
# powercfg also succeeds on a computer without a battery and writes an empty list, so the Battery elements are counted. The report holds serial numbers: only three fields are read.
# $Cleanup receives what really happened, also when reading fails: the report can hold serial numbers, so "removed" is only said after looking (F-06).
function New-DeployHealthCleanup {@{Used=$false;Stopped=$true;Removed=$true;Name=''}}
function Remove-DeployHealthFolder([string]$Folder) {
    for($try=0;$try -lt 5;$try++){
        if($try){Start-Sleep -Milliseconds 200}
        try{
            if(-not (Test-Path -LiteralPath $Folder -ErrorAction Stop)){return $true}
            Remove-Item -LiteralPath $Folder -Recurse -Force -ErrorAction SilentlyContinue
        }catch{}
    }
    try{return -not (Test-Path -LiteralPath $Folder -ErrorAction Stop)}catch{return $false}
}
function Get-DeployHealthCleanupItem($Cleanup) {
    $what=@();if(-not $Cleanup.Stopped){$what+='chưa dừng được powercfg'};if(-not $Cleanup.Removed){$what+='chưa xóa được báo cáo pin tạm'}
    $advice=if($Cleanup.Stopped){'Xóa thư mục %TEMP%\'+$Cleanup.Name+'; báo cáo trong đó có số serial của pin.'}else{'Khởi động lại máy rồi xóa thư mục %TEMP%\'+$Cleanup.Name+' nếu còn; báo cáo trong đó có số serial của pin.'}
    New-DeployHealthItem 'battery-cleanup' 'Battery' 'Tệp tạm' 'Warning' ('Dọn dẹp chưa hoàn tất: '+($what -join '; ')) $advice ([ordered]@{ProcessStopped=[bool]$Cleanup.Stopped;FolderRemoved=[bool]$Cleanup.Removed})
}
function Read-DeployHealthBatteries($Cleanup=(New-DeployHealthCleanup)) {
    $folder=Join-Path ([IO.Path]::GetTempPath()) ('TechMaster-Health-'+[guid]::NewGuid().ToString('N'))
    $Cleanup.Used=$true;$Cleanup.Name=Split-Path -Leaf $folder
    try{
        New-Item -ItemType Directory -Path $folder -ErrorAction Stop | Out-Null
        $file=Join-Path $folder 'battery.xml'
        $run=Invoke-DeployHealthPowercfg $file $script:DeployHealthLimits.BatterySeconds
        $Cleanup.Stopped=[bool]$run.Stopped
        if($run.TimedOut){throw [TimeoutException]::new('The battery report took too long.')}
        if($run.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $file)){throw 'The battery report was not created.'}
        $xml=New-Object Xml.XmlDocument;$xml.XmlResolver=$null;$xml.Load($file)
        $root=$xml.SelectSingleNode("/*[local-name()='BatteryReport']/*[local-name()='Batteries']")
        if(-not $root){throw 'The battery report has another format.'}
        $batteries=@(foreach($node in @($root.SelectNodes("*[local-name()='Battery']"))){
            $values=[ordered]@{}
            foreach($name in 'DesignCapacity','FullChargeCapacity','CycleCount'){$field=$node.SelectSingleNode("*[local-name()='$name']");$values[$name]=if($field){$field.InnerText}else{$null}}
            [pscustomobject]$values
        })
        Get-DeployHealthBatteryItems $batteries
    }finally{$Cleanup.Removed=[bool](Remove-DeployHealthFolder $folder)}
}

# ---------- Run ----------
# Shared with the window: the worker adds finished items; the window only sets Cancel.
function New-DeployHealthState {[hashtable]::Synchronized(@{Items=[Collections.ArrayList]::Synchronized((New-Object Collections.ArrayList));Current='';Cancel=$false})}
function Get-DeployHealthSummary($Items,[bool]$Cancelled) {
    $list=@($Items | Where-Object {$_});$errors=@($list | Where-Object {$_.State -ceq 'Error'}).Count
    $problems=$errors+@($list | Where-Object {$_.State -ceq 'Warning'}).Count
    $silent=@($list | Where-Object {$_.State -ceq 'Unknown' -and $_.Group -ceq 'Disk' -and $_.Raw.Reason -ceq 'NotProvided'}).Count
    $unread=@($list | Where-Object {$_.State -ceq 'Unknown'}).Count-$silent
    $text=@()
    if($Cancelled){$text+='Đã dừng trước khi đọc hết.'}
    if($problems){$text+='Có '+$problems+' mục cần xem.'}elseif($list.Count -gt $silent+$unread){$text+='Chưa thấy dấu hiệu bất thường trong các mục đọc được.'}elseif($list.Count){$text+='Chưa đọc đủ dữ liệu để đánh giá.'}
    if($unread){$text+=[string]$unread+' mục không đọc được.'}
    if($silent){$text+=[string]$silent+' ổ không cung cấp đủ số liệu.'}
    [pscustomobject]@{Kind=$(if($errors){'Error'}elseif($problems -or $unread -or $Cancelled){'Attention'}else{'Info'});Text=($text -join ' ')}
}
function Start-DeployHealthRun($State,[string]$LogPath='') {
    $script:deployHealthLogProblem=$false
    if(-not $LogPath){try{$LogPath=Get-DeployWindowsToolsLog 'HealthCheck'}catch{$script:deployHealthLogProblem=$true}}
    $write={param($name,$data)if($LogPath){try{Write-DeployWindowsToolsLog $LogPath $name $data}catch{$script:deployHealthLogProblem=$true}}}
    $add={param($items,$source,$clock,$failure)
        foreach($item in @($items)){
            [void]$State.Items.Add($item)
            & $write 'item' ([ordered]@{Id=$item.Id;State=$item.State;Reason=$(if($item.State -ceq 'Unknown'){$item.Raw.Reason}else{$null});Source=$source;Ms=[int]$clock.ElapsedMilliseconds;ErrorType=$(if($failure){$failure.Type}else{$null});HResult=$(if($failure){$failure.HResult}else{$null})})
        }
    }
    & $write 'run-started' @{Version=1}
    $cleanup=New-DeployHealthCleanup
    # Quick sources first. Physical disks last: a failing disk is the most likely to use up its time limit.
    $steps=@(
        @{Id='memory';Group='Memory';Title='RAM';Source='Win32_PhysicalMemory';Text='Không đọc được thông tin RAM';Read={Read-DeployHealthMemory}},
        @{Id='volume';Group='Volume';Title='Phân vùng';Source='Win32_LogicalDisk';Text='Không đọc được dung lượng các ổ';Read={Read-DeployHealthVolumes}},
        @{Id='battery';Group='Battery';Title='Pin';Source='powercfg';Text='Không đọc được báo cáo pin';Read={Read-DeployHealthBatteries $cleanup}},
        @{Id='devices';Group='Device';Title='Thiết bị';Source='Win32_PnPEntity';Text='Không đọc được danh sách thiết bị';Read={Read-DeployHealthDevices}}
    )
    foreach($step in $steps){
        if($State.Cancel){break}
        $State.Current=$step.Title;$clock=[Diagnostics.Stopwatch]::StartNew()
        # Items are added only after the whole source was read, so a source that ends early leaves no partial result.
        try{$items=@(& $step.Read);& $add $items $step.Source $clock $null}
        catch{$failure=Get-DeployHealthFailure $_;& $add (New-DeployHealthItem $step.Id $step.Group $step.Title 'Unknown' $step.Text '' ([ordered]@{Reason=$failure.Reason})) $step.Source $clock $failure}
        # Reported beside the battery result, whether the report could be read or not. A process that is still running can write again, so both parts must hold.
        if($step.Id -ceq 'battery' -and $cleanup.Used){
            $clean=$cleanup.Stopped -and $cleanup.Removed
            & $write 'battery-cleanup' ([ordered]@{Completed=[bool]$clean;ProcessStopped=[bool]$cleanup.Stopped;FolderRemoved=[bool]$cleanup.Removed})
            if(-not $clean){& $add (Get-DeployHealthCleanupItem $cleanup) 'powercfg-cleanup' $clock $null}
        }
    }
    if(-not $State.Cancel){
        $State.Current='Ổ cứng';$clock=[Diagnostics.Stopwatch]::StartNew();$disks=@()
        try{$disks=@(Get-DeployHealthDisks);if(-not $disks.Count){throw 'No physical disk was returned.'}}
        catch{$disks=@();$failure=Get-DeployHealthFailure $_;& $add (New-DeployHealthItem 'disk' 'Disk' 'Ổ cứng' 'Unknown' 'Không đọc được thông tin ổ đĩa' '' ([ordered]@{Reason=$failure.Reason})) 'MSFT_PhysicalDisk' $clock $failure}
        foreach($disk in $disks){
            if($State.Cancel){break}
            $clock=[Diagnostics.Stopwatch]::StartNew();$counter=$null;$failure=$null
            try{$counter=Get-DeployHealthDiskCounter $disk}catch{$failure=Get-DeployHealthFailure $_}
            & $add (Get-DeployHealthDiskItem $disk $counter $failure) 'MSFT_StorageReliabilityCounter' $clock $failure
        }
    }
    $State.Current='';$cancelled=[bool]$State.Cancel;$summary=Get-DeployHealthSummary $State.Items.ToArray() $cancelled
    & $write 'run-finished' @{Cancelled=$cancelled;Items=$State.Items.Count}
    [pscustomobject]@{Summary=$summary;Cancelled=$cancelled;Log=$LogPath;LogProblem=[bool]$script:deployHealthLogProblem}
}

# ---------- Text ----------
function Get-DeployHealthStateText($Item) {
    switch($Item.State){
        'Ok' {return '✓ Bình thường'}
        'Warning' {return '! Cảnh báo'}
        'Error' {return '✗ Lỗi'}
        'Info' {return '– Thông tin'}
    }
    return ('– Thiếu số liệu'+$(if($Item.Raw.Reason -ceq 'TimedOut'){' (quá thời gian)'}else{''}))
}
function Get-DeployHealthNote {'Các mức cảnh báo là ngưỡng sàng lọc của TechMaster Deploy, không phải tiêu chuẩn của Microsoft hay nhà sản xuất. Phần ổ cứng chỉ cho biết điều Windows báo, không thay phần mềm đọc SMART. Công cụ không kiểm tra lỗi RAM.'}
function Get-DeployHealthSorted($Items) {
    foreach($group in $script:DeployHealthGroups){@($Items | Where-Object {$_ -and $_.Group -ceq $group} | Sort-Object Id)}
}
function Format-DeployHealthText($Items,$Summary,[datetime]$Time,[string]$Computer) {
    $lines=@('KHÁM SỨC KHỎE MÁY – TechMaster Deploy',('Máy: '+$Computer),('Thời điểm: '+$Time.ToString('dd/MM/yyyy HH:mm',[Globalization.CultureInfo]::InvariantCulture)),$Summary.Text,'')
    foreach($item in @(Get-DeployHealthSorted $Items)){$lines+='['+(Get-DeployHealthStateText $item)+'] '+$item.Title.TrimEnd(':')+': '+$item.Detail+$(if($item.Advice){' → '+$item.Advice}else{''})}
    ($lines+''+(Get-DeployHealthNote)) -join "`r`n"
}
