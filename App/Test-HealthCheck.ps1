# T1-1 (issue 116) computer health check: every rule row and threshold, zero and empty values, error and timeout isolation, private data and the time limit of the
# battery report process. CIM and powercfg are mocked; the process limit is tested with a real child process started here.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'HealthCheck.Core.ps1')
$checks=0
function Assert($c,$m){if(-not $c){throw "FAIL: $m"};$script:checks++}
$temp=Join-Path ([IO.Path]::GetTempPath()) ('tm-health-'+[guid]::NewGuid().ToString('N'));New-Item -ItemType Directory $temp | Out-Null
$secrets='SERIAL-SECRET','USBSTOR\DISK&VEN','C:\Users\khach','loi rieng tu'
function New-Disk($Health=0,$Operational=@(2),$Media=4,$Bus=11,$Size=256GB){[pscustomobject]@{Index='0';MediaType=$Media;BusType=$Bus;Size=$Size;HealthStatus=$Health;OperationalStatus=$Operational}}
function New-Counter($Read=0,$Write=0,$Wear=$null,$Temperature=$null,$Max=$null,$Hours=$null){[pscustomobject]@{Found=$true;ReadErrorsUncorrected=$Read;WriteErrorsUncorrected=$Write;Wear=$Wear;Temperature=$Temperature;TemperatureMax=$Max;PowerOnHours=$Hours}}
function Judge($Disk,$Counter,$Failure=$null){Get-DeployHealthDiskItem $Disk $Counter $Failure}
$failed=[pscustomobject]@{Reason='QueryFailed';Type='CimException';HResult='0x80131500'};$late=[pscustomobject]@{Reason='TimedOut';Type='CimException';HResult='0x80131500'}
$calm='Windows chưa báo lỗi'
try{
    # ---------- Numbers ----------
    Assert ($null -eq (ConvertTo-DeployHealthNumber $null) -and $null -eq (ConvertTo-DeployHealthNumber '') -and $null -eq (ConvertTo-DeployHealthNumber 'abc') -and $null -eq (ConvertTo-DeployHealthNumber (-1)) -and (ConvertTo-DeployHealthNumber 0) -eq 0 -and $null -ne (ConvertTo-DeployHealthNumber 0) -and (ConvertTo-DeployHealthNumber '41900') -eq 41900 -and (ConvertTo-DeployHealthNumber ([uint64]1TB)) -eq 1TB) 'Zero is a number; empty, text and negative values are not'

    # ---------- Disk rows ----------
    foreach($case in @(@(2,@(2)),@(0,@(5)),@(0,@(6)),@(0,@(7)),@(0,@(2,0xD004)),@(5,@(0,0xD007)))){
        $i=Judge (New-Disk $case[0] $case[1]) (New-Counter)
        Assert ($i.State -ceq 'Error' -and $i.Detail -match 'Windows báo ổ có lỗi' -and $i.Advice -match 'Sao lưu') "Row 1: health $($case[0]) operational $($case[1] -join ',')"
    }
    foreach($case in @(@(1,@(2)),@(0,@(3)),@(0,@(2,4)))){
        $i=Judge (New-Disk $case[0] $case[1]) (New-Counter)
        Assert ($i.State -ceq 'Warning' -and $i.Detail -match 'Windows cảnh báo về ổ này' -and $i.Advice -match 'Sao lưu') "Row 2: health $($case[0]) operational $($case[1] -join ',')"
    }
    foreach($counter in (New-Counter 1 0),(New-Counter 0 1),(New-Counter 3 $null),(New-Counter $null 2)){
        $i=Judge (New-Disk) $counter
        Assert ($i.State -ceq 'Warning' -and $i.Detail -match 'Phát hiện lỗi đọc/ghi chưa sửa được' -and $i.Detail -notmatch $calm) 'Row 3: any readable uncorrected error counter above zero warns, even when the other is missing'
    }
    Assert ((Judge (New-Disk 5 @(0)) (New-Counter 3 0)).State -ceq 'Warning') 'A readable bad sign wins over an unknown status'
    Assert ((Judge (New-Disk 2 @(2)) (New-Counter 3 0 90)).State -ceq 'Error') 'The first matching row wins'
    Assert ((Judge (New-Disk) (New-Counter 0 0 79)).State -ceq 'Ok' -and (Judge (New-Disk) (New-Counter 0 0 79)).Detail -match 'Hao mòn 79%') 'Row 4: wear 79 is shown and does not warn'
    foreach($wear in 80,100,130){$i=Judge (New-Disk) (New-Counter 0 0 $wear);Assert ($i.State -ceq 'Warning' -and $i.Detail -match "Hao mòn $wear%") "Row 4: wear $wear warns"}
    Assert ((Judge (New-Disk) (New-Counter 0 0 5 69 70)).State -ceq 'Ok' -and (Judge (New-Disk) (New-Counter 0 0 5 70 70)).State -ceq 'Warning' -and (Judge (New-Disk) (New-Counter 0 0 5 70 70)).Detail -match 'Nhiệt độ chạm mức tối đa') 'Row 5: the temperature warns only from the maximum of the disk'
    Assert ((Judge (New-Disk) (New-Counter 0 0 5 60 0)).State -ceq 'Ok' -and (Judge (New-Disk) (New-Counter 0 0 5 0 0)).State -ceq 'Ok' -and (Judge (New-Disk) (New-Counter 0 0 5 0 0)).Detail -notmatch '°C') 'A zero temperature or maximum means the disk does not provide it'
    foreach($case in @(@(5,@(2)),@($null,@(2)),@(9,@(2)),@(0,@()),@(0,@(0)),@(0,@(1)),@(0,@(2,13)),@(0,$null))){
        $i=Judge (New-Disk $case[0] $case[1]) (New-Counter)
        Assert ($i.State -ceq 'Unknown' -and $i.Raw.Reason -ceq 'UnknownCode' -and $i.Detail -match 'Không xác định được trạng thái ổ' -and $i.Detail -notmatch $calm) "Row 7: health '$($case[0])' operational '$($case[1] -join ',')' is unknown, neither good nor bad"
    }
    foreach($failure in $failed,$late){
        $i=Judge (New-Disk) $null $failure
        Assert ($i.State -ceq 'Unknown' -and $i.Raw.Reason -ceq $failure.Reason -and $i.Detail -match 'Không đọc được bộ đếm lỗi của ổ' -and $i.Detail -notmatch $calm -and $i.Detail -notmatch 'ao mòn') "Row 8: a counter query that ended with $($failure.Reason) is not called healthy"
    }
    Assert ((Judge (New-Disk 2 @(2)) $null $late).State -ceq 'Error') 'A failed counter query does not hide a disk that Windows reports as bad'
    foreach($counter in (New-Counter $null $null),(New-Counter 0 $null),(New-Counter $null 0),([pscustomobject]@{Found=$false})){
        $i=Judge (New-Disk) $counter
        Assert ($i.State -ceq 'Unknown' -and $i.Raw.Reason -ceq 'NotProvided' -and $i.Detail -match 'Windows chưa báo lỗi; ổ không cung cấp đủ số liệu' -and $i.Advice -match 'SMART') 'Row 9: a missing uncorrected counter is never Ok'
    }
    $i=Judge (New-Disk) (New-Counter 0 0)
    Assert ($i.State -ceq 'Ok' -and $i.Detail -match 'Đủ số liệu, chưa phát hiện dấu hiệu bất thường' -and $i.Detail -match 'Không có số liệu hao mòn') 'Row 10: both counters at zero and a good status are Ok; missing wear is said, not replaced by 0'

    # ---------- Wear by disk type ----------
    $i=Judge (New-Disk 0 @(2) 3) (New-Counter 0 0 0)
    Assert ($i.State -ceq 'Ok' -and $i.Detail -match 'Windows chưa cung cấp chỉ số hao mòn phù hợp cho loại ổ này' -and $i.Detail -notmatch '0%' -and $null -eq $i.Raw.Wear) 'A hard disk with wear 0 never shows 0%'
    Assert ((Judge (New-Disk 0 @(2) 3) (New-Counter 0 0 95)).State -ceq 'Ok') 'Wear of a hard disk is not judged'
    $i=Judge (New-Disk 0 @(2) 0 7) (New-Counter 0 0 90)
    Assert ($i.State -ceq 'Ok' -and $i.Detail -match 'Không xác định được loại ổ nên không đánh giá hao mòn' -and $i.Detail -notmatch '90' -and $null -eq $i.Raw.Wear) 'Wear of an unknown disk type is neither shown nor judged'
    $i=Judge (New-Disk 0 @(2) 4) (New-Counter 0 0 0)
    Assert ($i.Detail -match 'chỉ số hao mòn 0; chưa đủ căn cứ' -and $i.Detail -notmatch '0%') 'SSD wear 0 is reported without calling the disk unworn'
    Assert ((Judge (New-Disk 0 @(2) 0 17) (New-Counter 0 0 85)).State -ceq 'Warning') 'An NVMe disk counts as an SSD even without a media type'

    # ---------- The four surveyed disks ----------
    $survey=@(
        (Judge (New-Disk 0 @(2) 3 11 1000204886016) (New-Counter 0 $null 0 35 0 16815)),(Judge (New-Disk 0 @(2) 4 11) (New-Counter $null $null 0 30 0 6107)),
        (Judge (New-Disk 0 @(2) 4 17) (New-Counter $null $null 0 39 90 $null)),(Judge (New-Disk 0 @(2) 0 7 31GB) (New-Counter $null $null 0 0 0 $null)))
    Assert (@($survey | Where-Object {$_.State -ceq 'Unknown' -and $_.Raw.Reason -ceq 'NotProvided' -and $_.Detail -match $calm -and $_.Detail -notmatch ' 0%'}).Count -eq 4) 'The four real disks of the survey all end in row 9'

    # ---------- Volumes ----------
    # A literal such as 100GB keeps its source text when it is passed as an argument; the cast gives the number that CIM returns.
    function Vol($Letter,$Size,$Free,$Mapped=@('C:','D:'),$Failure=$null){if($null -ne $Size){$Size=[uint64]$Size};if($null -ne $Free){$Free=[uint64]$Free};Get-DeployHealthVolumeItem ([pscustomobject]@{Letter=$Letter;Size=$Size;FreeSpace=$Free}) 'C:' $Mapped $Failure}
    Assert ((Vol 'C:' 1000GB 100GB).State -ceq 'Ok' -and (Vol 'C:' 1000GB (100GB-1)).State -ceq 'Warning') 'System drive: exactly 10 % is enough, just below warns'
    Assert ((Vol 'C:' 100GB 15GB).State -ceq 'Ok' -and (Vol 'C:' 100GB (15GB-1)).State -ceq 'Warning') 'System drive: exactly 15 GB is enough, just below warns'
    Assert ((Vol 'D:' 1000GB 50GB).State -ceq 'Ok' -and (Vol 'D:' 1000GB (50GB-1)).State -ceq 'Warning' -and (Vol 'D:' 100GB 6GB).State -ceq 'Ok') 'Other drives warn below 5 % only'
    Assert ((Vol 'C:' 237GB 17GB).State -ceq 'Warning' -and (Vol 'C:' 237GB 17GB).Detail -match '17/237 GB \(7%\)') 'The surveyed desktop system drive warns'
    Assert ((Vol 'D:' 100GB 0).State -ceq 'Warning' -and (Vol 'D:' 100GB 0).Detail -match 'trống 0/100 GB') 'A full drive is valid data and warns'
    foreach($bad in @(@(0,0),@($null,5),@(100GB,$null))){$i=Vol 'D:' $bad[0] $bad[1];Assert ($i.State -ceq 'Unknown' -and $i.Raw.Reason -ceq 'NotProvided') 'A zero size or a missing value is unknown'}
    $i=Vol 'G:' 159GB 1GB
    Assert ($i.State -ceq 'Info' -and $i.Detail -match 'Ổ ảo hoặc không xác định được ổ vật lý; không đánh giá dung lượng') 'A drive without a physical partition never warns'
    Assert ((Vol 'C:' 237GB 17GB $null $late).State -ceq 'Warning' -and (Vol 'D:' 100GB 1GB $null $late).State -ceq 'Unknown' -and (Vol 'D:' 100GB 1GB $null $late).Raw.Reason -ceq 'TimedOut') 'Without the partition list only the system drive is judged'

    # ---------- Battery ----------
    function Bat($Design,$Full,$Cycle='422'){@(Get-DeployHealthBatteryItems @([pscustomobject]@{DesignCapacity=$Design;FullChargeCapacity=$Full;CycleCount=$Cycle}))[0]}
    Assert ((Bat 1000 399).State -ceq 'Warning' -and (Bat 1000 399).Advice -match 'thay pin' -and (Bat 1000 400).State -ceq 'Warning' -and (Bat 1000 400).Advice -match 'Theo dõi' -and (Bat 1000 400).Advice -notmatch 'thay pin') 'Battery: below 40 % suggests a replacement, 40 % asks to watch it'
    Assert ((Bat 1000 599).State -ceq 'Warning' -and (Bat 1000 599).Detail -match '59%' -and (Bat 1000 600).State -ceq 'Info' -and (Bat 1000 600).Detail -match 'Chưa chạm ngưỡng cảnh báo của công cụ') 'Battery: 60 % is information, not a good verdict'
    Assert ((Bat '50500' '41900').State -ceq 'Info' -and (Bat '50500' '41900').Detail -match '83%' -and (Bat '50500' '41900').Detail -match '422 chu kỳ') 'The surveyed battery is 83 % and does not warn'
    Assert ((Bat 1000 1200).Detail -match '100%' -and (Bat 1000 1200).Detail -notmatch '120') 'A ratio above 100 % is shown as 100 %'
    foreach($bad in @(@(0,500),@(1000,0),@($null,500),@(1000,''),@('x',500))){$i=Bat $bad[0] $bad[1];Assert ($i.State -ceq 'Unknown' -and $i.Raw.Reason -ceq 'NotProvided') 'A missing or zero battery capacity is unknown'}
    $none=@(Get-DeployHealthBatteryItems @())
    Assert ($none.Count -eq 1 -and $none[0].State -ceq 'Info' -and $none[0].Detail -match 'không có pin') 'A desktop without a battery is information'
    $two=@(Get-DeployHealthBatteryItems @([pscustomobject]@{DesignCapacity=100;FullChargeCapacity=90;CycleCount=0},[pscustomobject]@{DesignCapacity=100;FullChargeCapacity=30;CycleCount=0}))
    Assert ($two.Count -eq 2 -and $two[0].Title -ceq 'Pin 1' -and $two[1].State -ceq 'Warning' -and $two[0].Detail -notmatch 'chu kỳ') 'Each battery has its own row; a zero cycle count is not shown'

    # ---------- Memory ----------
    $i=Get-DeployHealthMemoryItem ([pscustomobject]@{Sticks=@([pscustomobject]@{Capacity=8GB;Speed=2667;Configured=2400});Slots=2})
    Assert ($i.State -ceq 'Info' -and $i.Detail -match '8 GB' -and $i.Detail -match '1/2 khe \(theo BIOS\)' -and $i.Detail -match '2667' -and $i.Detail -match 'đang chạy 2400') 'Memory is information with size, slots as told by the BIOS and speed'
    $i=Get-DeployHealthMemoryItem ([pscustomobject]@{Sticks=@([pscustomobject]@{Capacity=0;Speed=0;Configured=$null});Slots=0})
    Assert ($i.State -ceq 'Info' -and $i.Detail -match 'dung lượng không rõ' -and $i.Detail -match 'tốc độ không rõ' -and $i.Detail -match 'số khe không rõ' -and $i.Detail -notmatch '0 GB') 'Zero memory values are said to be unknown'
    Assert ((Get-DeployHealthMemoryItem ([pscustomobject]@{Sticks=@();Slots=2})).State -ceq 'Unknown') 'No memory module at all is unknown'

    # ---------- Devices ----------
    function Dev($Codes,$Names=@()){Get-DeployHealthDeviceItem ([pscustomobject]@{Codes=$Codes;Names=$Names})}
    Assert ((Dev @{'0'=194}).State -ceq 'Ok' -and (Dev @{'0'=194}).Detail -match 'Không có thiết bị báo lỗi') 'All devices at code 0'
    $i=Dev @{'0'=100;'22'=2;'45'=1;'47'=1}
    Assert ($i.State -ceq 'Ok' -and $i.Detail -match '4 thiết bị đang tắt') 'Codes 22, 45 and 47 are information only'
    $i=Dev @{'0'=100;'28'=6;'-1'=1} @('A','B','C','D','E')
    Assert ($i.State -ceq 'Warning' -and $i.Detail -match '6 thiết bị báo lỗi: A; B; C; D; E; và 1 thiết bị khác' -and $i.Advice -match 'Fix Driver') 'Device errors win over unreadable codes; at most five names are listed'
    $i=Dev @{'0'=100;'-1'=2}
    Assert ($i.State -ceq 'Unknown' -and $i.Detail -match '2 thiết bị' -and (Dev @{}).State -ceq 'Unknown') 'An unreadable code or an empty list is never Ok'

    # ---------- Errors ----------
    $record=[Management.Automation.ErrorRecord]::new([Exception]::new('loi rieng tu'),'HRESULT 0x40004,Microsoft.Management.Infrastructure.CimCmdlets.GetCimInstanceCommand','NotSpecified',$null)
    $f=Get-DeployHealthFailure $record
    Assert ($f.Reason -ceq 'TimedOut' -and ($f | ConvertTo-Json) -notmatch 'rieng tu') 'HRESULT 0x40004 is a timeout and the message text is dropped'
    $record=[Management.Automation.ErrorRecord]::new([Exception]::new('loi rieng tu'),'loi rieng tu','NotSpecified',$null)
    Assert ((Get-DeployHealthFailure $record).Reason -ceq 'QueryFailed' -and ((Get-DeployHealthFailure $record) | ConvertTo-Json) -notmatch 'rieng tu') 'Another error is a failed query; an error id that repeats the message is dropped too'
    Assert ((Get-DeployHealthFailure ([Management.Automation.ErrorRecord]::new([TimeoutException]::new('x'),'x','NotSpecified',$null))).Reason -ceq 'TimedOut') 'The limit of the battery report is a timeout'

    # ---------- Summary ----------
    $bad=Judge (New-Disk 0 @(2)) (New-Counter 1 0);$quiet=$survey[0];$blind=Judge (New-Disk) $null $failed;$good=Judge (New-Disk) (New-Counter 0 0)
    $s=Get-DeployHealthSummary @($bad,$quiet,$quiet,$blind) $false
    Assert ($s.Kind -ceq 'Attention' -and $s.Text -match 'Có 1 mục cần xem' -and $s.Text -match '1 mục không đọc được' -and $s.Text -match '2 ổ không cung cấp đủ số liệu') 'The summary counts problems, failed reads and silent disks separately'
    $s=Get-DeployHealthSummary @($quiet,$good) $false
    Assert ($s.Kind -ceq 'Info' -and $s.Text -match 'Chưa thấy dấu hiệu bất thường trong các mục đọc được' -and $s.Text -match '1 ổ không cung cấp' -and $s.Text -notmatch 'máy tốt') 'No problem found is information, never a success verdict'
    Assert ((Get-DeployHealthSummary @((Judge (New-Disk 2) (New-Counter))) $false).Kind -ceq 'Error' -and (Get-DeployHealthSummary @($good) $true).Text -match 'Đã dừng' -and (Get-DeployHealthSummary @() $true).Text -notmatch 'Chưa thấy dấu hiệu') 'Errors are red; a stopped run says so and an empty one claims nothing'

    $s=Get-DeployHealthSummary @($blind,$quiet) $false
    Assert ($s.Text -notmatch 'Chưa thấy dấu hiệu' -and $s.Text -match 'Chưa đọc đủ dữ liệu để đánh giá' -and $s.Text -match '1 mục không đọc được' -and $s.Kind -ceq 'Attention' -and (Get-DeployHealthSummary @($quiet) $false).Text -notmatch 'Chưa thấy dấu hiệu') 'When nothing could be judged the summary does not say that nothing abnormal was seen'

    # ---------- Whole run with mocked Windows sources that carry private data ----------
    function New-Cim($Values){$p=@{};foreach($k in $Values.Keys){$p[$k]=[pscustomobject]@{Value=$Values[$k]}};$o=[pscustomobject]$Values;Add-Member -InputObject $o -NotePropertyName CimInstanceProperties -NotePropertyValue $p;$o}
    $script:fail='';$script:queries=New-Object Collections.ArrayList;$script:batteryMode='ok';$script:onQuery=$null
    function Get-CimInstance{
        param([Parameter(Position=0)][string]$ClassName,[string]$Namespace,[string]$Filter,[int]$OperationTimeoutSec)
        [void]$script:queries.Add($ClassName+':'+$OperationTimeoutSec)
        if($script:onQuery){& $script:onQuery $ClassName}
        if($script:fail -eq $ClassName){Write-Error -Exception ([Exception]::new('loi rieng tu C:\Users\khach')) -ErrorId 'HRESULT 0x40004' -ErrorAction Stop}
        switch($ClassName){
            'MSFT_PhysicalDisk' {
                New-Cim ([ordered]@{DeviceId='0';MediaType=[uint16]4;BusType=[uint16]17;Size=[uint64]256GB;HealthStatus=[uint16]0;OperationalStatus=[uint16[]]@(2);SerialNumber='SERIAL-SECRET';UniqueId='USBSTOR\DISK&VEN'})
                New-Cim ([ordered]@{DeviceId='1';MediaType=[uint16]3;BusType=[uint16]11;Size=[uint64]1TB;HealthStatus=[uint16]0;OperationalStatus=[uint16[]]@(2);SerialNumber='SERIAL-SECRET';UniqueId='x'})
            }
            'Win32_LogicalDisk' {[pscustomobject]@{DeviceID=$env:SystemDrive;Size=237GB;FreeSpace=100GB;VolumeSerialNumber='SERIAL-SECRET'};[pscustomobject]@{DeviceID='G:';Size=159GB;FreeSpace=1GB;VolumeSerialNumber='SERIAL-SECRET'}}
            'Win32_LogicalDiskToPartition' {[pscustomobject]@{Dependent=[pscustomobject]@{DeviceID=$env:SystemDrive}}}
            'Win32_PhysicalMemory' {[pscustomobject]@{Capacity=8GB;Speed=2667;ConfiguredClockSpeed=2400;SerialNumber='SERIAL-SECRET'}}
            'Win32_PhysicalMemoryArray' {[pscustomobject]@{Use=3;MemoryDevices=2}}
            'Win32_PnPEntity' {
                [pscustomobject]@{Name='USB Hub';PNPDeviceID='USBSTOR\DISK&VEN\1';ConfigManagerErrorCode=0}
                [pscustomobject]@{Name='';PNPDeviceID='USBSTOR\DISK&VEN\SERIAL-SECRET';ConfigManagerErrorCode=28}
                [pscustomobject]@{Name='Card mạng';PNPDeviceID='PCI\SERIAL-SECRET';ConfigManagerErrorCode=10}
            }
        }
    }
    function Get-CimAssociatedInstance{
        param($InputObject,[string]$ResultClassName,[int]$OperationTimeoutSec,$ErrorAction)
        [void]$script:queries.Add($ResultClassName+':'+$OperationTimeoutSec)
        if($script:fail -eq 'counter' -and $InputObject.DeviceId -eq '0'){Write-Error -Exception ([Exception]::new('loi rieng tu')) -ErrorId 'loi rieng tu' -ErrorAction Stop}
        New-Cim ([ordered]@{ReadErrorsUncorrected=[uint64]0;WriteErrorsUncorrected=[uint64]0;Wear=[byte]7;Temperature=[byte]39;TemperatureMax=[byte]90;PowerOnHours=$null;UniqueId='USBSTOR\DISK&VEN'})
    }
    $script:batteryFolders=New-Object Collections.ArrayList;$script:lockFile=$false;$script:lock=$null
    function Invoke-DeployHealthPowercfg([string]$OutFile,[int]$Seconds){
        [void]$script:batteryFolders.Add((Split-Path -Parent $OutFile))
        if($script:batteryMode -eq 'throw'){throw 'loi rieng tu'}
        if($script:batteryMode -eq 'alive'){[IO.File]::WriteAllText($OutFile,'<partial SERIAL-SECRET');return [pscustomobject]@{TimedOut=$true;Stopped=$false;ExitCode=$null}}
        if($script:lockFile){$script:lock=[IO.File]::Open((Join-Path (Split-Path -Parent $OutFile) 'held.tmp'),'Create','ReadWrite','None')}
        if($script:batteryMode -eq 'late'){[IO.File]::WriteAllText($OutFile,'<partial');return [pscustomobject]@{TimedOut=$true;Stopped=$true;ExitCode=$null}}
        if($script:batteryMode -eq 'exit'){return [pscustomobject]@{TimedOut=$false;Stopped=$true;ExitCode=1}}
        $body=if($script:batteryMode -eq 'none'){''}elseif($script:batteryMode -eq 'broken'){'<Battery>'}else{'<Battery><Id>SERIAL-SECRET</Id><Manufacturer>x</Manufacturer><SerialNumber>SERIAL-SECRET</SerialNumber><DesignCapacity>50500</DesignCapacity><FullChargeCapacity>41900</FullChargeCapacity><CycleCount>422</CycleCount></Battery>'}
        [IO.File]::WriteAllText($OutFile,'<?xml version="1.0"?><BatteryReport xmlns="http://schemas.microsoft.com/battery/2012"><SystemInformation><ComputerName>x</ComputerName></SystemInformation><Batteries>'+$body+'</Batteries></BatteryReport>')
        [pscustomobject]@{TimedOut=$false;Stopped=$true;ExitCode=0}
    }
    function Run-Health([string]$Fail='',[string]$Battery='ok'){
        $script:fail=$Fail;$script:batteryMode=$Battery;$script:queries.Clear();$script:batteryFolders.Clear()
        $log=Join-Path $temp ([guid]::NewGuid().ToString('N')+'.jsonl');$state=New-DeployHealthState
        $r=Start-DeployHealthRun $state $log
        [pscustomobject]@{Result=$r;Items=@($state.Items.ToArray());Log=[IO.File]::ReadAllText($log);State=$state}
    }
    function Assert-Private($Run,$Label){
        $copy=Format-DeployHealthText $Run.Items $Run.Result.Summary ([datetime]'2026-12-25T08:00:00') 'MAY-KHACH'
        $raw=($Run.Items | ForEach-Object {$_.Raw}) | ConvertTo-Json -Depth 6
        foreach($secret in $secrets){Assert (-not $Run.Log.Contains($secret) -and -not $Run.Log.Contains($secret.Replace('\','\\')) -and -not $copy.Contains($secret) -and -not $raw.Contains($secret.Replace('\','\\')) -and -not $raw.Contains($secret)) "${Label}: '$secret' is in neither the log, the copied text nor Raw"}
        Assert ($raw -notmatch 'Card mạng' -and $Run.Log -notmatch 'Card mạng') "${Label}: device names stay on screen"
        return
    }
    $run=Run-Health
    $by=@{};foreach($i in $run.Items){$by[$i.Id]=$i}
    Assert ($run.Items.Count -eq 7 -and $by['disk-0'].State -ceq 'Ok' -and $by['disk-1'].State -ceq 'Ok' -and $by['volume-G'].State -ceq 'Info' -and $by['battery-1'].State -ceq 'Info' -and $by['memory'].State -ceq 'Info' -and $by['devices'].State -ceq 'Warning') "A whole run gives one item per disk, drive, battery, memory and devices ($($by.Keys -join ','))"
    Assert ($by['devices'].Detail -match 'Thiết bị không có tên' -and $by['devices'].Detail -match 'Card mạng') 'A device without a name does not show its instance ID'
    Assert ((@($run.Items | ForEach-Object {($_.PSObject.Properties | ForEach-Object Name) -join ','} | Select-Object -Unique) -join '|') -ceq 'Id,Group,Title,State,Detail,Advice,Raw') 'Every item has the shared shape'
    Assert (@($script:queries | Where-Object {$_ -match ':0$'}).Count -eq 0 -and $script:queries -contains 'MSFT_StorageReliabilityCounter:15' -and $script:queries -contains 'Win32_PnPEntity:30' -and $script:queries.IndexOf('MSFT_PhysicalDisk:15') -gt $script:queries.IndexOf('Win32_PnPEntity:30')) 'Every query has its time limit and the physical disks are read last'
    Assert ($script:batteryFolders.Count -eq 1 -and -not (Test-Path -LiteralPath $script:batteryFolders[0])) 'The temporary battery report folder is removed'
    Assert-Private $run 'Normal run'
    $copy=Format-DeployHealthText $run.Items $run.Result.Summary ([datetime]'2026-12-25T08:00:00') 'MAY-KHACH'
    Assert ($copy -match 'MAY-KHACH' -and $copy -match '25/12/2026 08:00' -and $copy -match 'ngưỡng sàng lọc' -and @($run.Items | Where-Object {-not $copy.Contains($_.Title.TrimEnd(':')+': ')}).Count -eq 0) 'The copied text has the computer, the time, the threshold note and every item'
    Assert (-not $copy.Contains('::') -and $copy.Contains('Ổ '+$env:SystemDrive+' trống')) 'A drive letter is followed by one colon only (seen on a real desktop)'

    # ---------- One failing source does not stop the others ----------
    foreach($case in @(@('MSFT_PhysicalDisk','disk','Không đọc được thông tin ổ đĩa'),@('Win32_LogicalDisk','volume','Không đọc được'),@('Win32_PhysicalMemory','memory','Không đọc được'),@('Win32_PnPEntity','devices','Không đọc được'))){
        $run=Run-Health $case[0]
        $i=@($run.Items | Where-Object {$_.Id -ceq $case[1]})
        Assert ($i.Count -eq 1 -and $i[0].State -ceq 'Unknown' -and $i[0].Raw.Reason -ceq 'TimedOut' -and $i[0].Detail -match $case[2] -and $i[0].Detail -notmatch $calm) "$($case[0]) timing out gives one unknown item"
        Assert (@($run.Items | Select-Object -ExpandProperty Group -Unique).Count -eq 5 -and $run.Result.Summary.Text -match '1 mục không đọc được') "$($case[0]) timing out leaves the other four groups readable"
        Assert ((Get-DeployHealthStateText $i[0]) -match 'quá thời gian') 'A timeout is named in the result column'
        Assert-Private $run $case[0]
    }
    $run=Run-Health 'counter'
    Assert (@($run.Items | Where-Object {$_.Id -ceq 'disk-0'})[0].Detail -match 'Không đọc được bộ đếm lỗi của ổ' -and @($run.Items | Where-Object {$_.Id -ceq 'disk-1'})[0].State -ceq 'Ok') 'A counter that cannot be read affects its own disk only'
    Assert-Private $run 'Counter failure'
    $run=Run-Health 'Win32_LogicalDiskToPartition'
    Assert (@($run.Items | Where-Object {$_.Group -ceq 'Volume' -and $_.State -ceq 'Ok'}).Count -eq 1 -and @($run.Items | Where-Object {$_.Id -ceq 'volume-G'})[0].State -ceq 'Unknown') 'Without the partition list the system drive is still judged'
    foreach($mode in 'throw','late','exit','broken'){
        $run=Run-Health '' $mode
        $i=@($run.Items | Where-Object {$_.Group -ceq 'Battery'})
        Assert ($i.Count -eq 1 -and $i[0].State -ceq 'Unknown' -and $i[0].Raw.Reason -ceq $(if($mode -eq 'late'){'TimedOut'}else{'QueryFailed'}) -and -not (Test-Path -LiteralPath $script:batteryFolders[0]) -and $run.Items.Count -eq 7) "Battery report '$mode': unknown, folder removed, other items kept"
        Assert-Private $run "Battery $mode"
    }
    Assert (@((Run-Health '' 'none').Items | Where-Object {$_.Group -ceq 'Battery'})[0].Detail -match 'không có pin') 'powercfg succeeds with an empty list on a desktop: no battery, not an error'

    # ---------- F-06: the temporary report is only "cleaned" when the process has stopped and the folder is really gone ----------
    function Get-Cleanup($Run){@($Run.Log -split "`n" | Where-Object {$_ -match '"battery-cleanup"' -and $_ -match '"Event"'} | ForEach-Object {$_ | ConvertFrom-Json} | Where-Object {$_.Event -ceq 'battery-cleanup'})}
    function Assert-CleanupFailed($Run,[bool]$Stopped,[bool]$Removed,$Label){
        $log=@(Get-Cleanup $Run);$item=@($Run.Items | Where-Object {$_.Id -ceq 'battery-cleanup'})
        Assert ($log.Count -eq 1 -and $log[0].Data.Completed -eq $false -and $log[0].Data.ProcessStopped -eq $Stopped -and $log[0].Data.FolderRemoved -eq $Removed) "${Label}: the log says the cleanup did not complete, and which part"
        Assert ($item.Count -eq 1 -and $item[0].State -ceq 'Warning' -and $item[0].Group -ceq 'Battery' -and $item[0].Advice -match 'TechMaster-Health-' -and $item[0].Advice -match '%TEMP%' -and $Run.Result.Summary.Text -match 'mục cần xem' -and $Run.Result.Summary.Kind -ceq 'Attention') "${Label}: the technician sees it and what to delete"
        Assert (-not ($item[0].Detail+$item[0].Advice+$Run.Log).Contains([IO.Path]::GetTempPath().TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar+'TechMaster')) "${Label}: the full path, which can hold the account name, is not written"
        Assert-Private $Run $Label
    }
    $run=Run-Health
    Assert (@(Get-Cleanup $run).Count -eq 1 -and @(Get-Cleanup $run)[0].Data.Completed -eq $true -and @($run.Items | Where-Object {$_.Id -ceq 'battery-cleanup'}).Count -eq 0) 'A complete cleanup is logged as complete and adds no row'
    $run=Run-Health '' 'late'
    Assert (@(Get-Cleanup $run)[0].Data.Completed -eq $true -and @($run.Items | Where-Object {$_.Id -ceq 'battery-cleanup'}).Count -eq 0) 'A process that was stopped at its limit still ends in a complete cleanup'
    $run=Run-Health '' 'alive'
    Assert-CleanupFailed $run $false $true 'Process not stopped'
    Assert (@($run.Items | Where-Object {$_.Id -ceq 'battery'})[0].Raw.Reason -ceq 'TimedOut' -and $run.Items.Count -eq 8) 'Process not stopped: the battery stays unknown and the other sources are still read'
    # Failure injection: deleting does nothing and reports nothing, as with -ErrorAction SilentlyContinue on a held file.
    function Remove-Item{param([string]$LiteralPath,[switch]$Recurse,[switch]$Force,$ErrorAction)}
    try{
        $run=Run-Health;$left=$script:batteryFolders[0]
        Assert-CleanupFailed $run $true $false 'Folder not removed'
        Assert ((Test-Path -LiteralPath $left) -and @($run.Items | Where-Object {$_.Id -ceq 'battery-1'})[0].State -ceq 'Info') 'Folder not removed: the battery value that was read is kept beside the warning'
        $run2=Run-Health '' 'alive';$left2=$script:batteryFolders[0]
        Assert-CleanupFailed $run2 $false $false 'Neither stopped nor removed'
    }finally{Microsoft.PowerShell.Management\Remove-Item Function:Remove-Item}
    Remove-Item -LiteralPath $left,$left2 -Recurse -Force
    # The same with a real lock: Windows refuses to delete a file that is held open.
    if($env:OS -ceq 'Windows_NT'){
        $script:lockFile=$true
        try{$run=Run-Health;$left=$script:batteryFolders[0];Assert (Test-Path -LiteralPath $left) 'A held file really keeps the folder';Assert-CleanupFailed $run $true $false 'Held file'}
        finally{$script:lockFile=$false;if($script:lock){$script:lock.Dispose()}}
        Remove-Item -LiteralPath $left -Recurse -Force
    }

    # ---------- Cancel ----------
    $script:fail='';$script:batteryMode='ok';$script:queries.Clear();$state=New-DeployHealthState
    $script:onQuery={param($name)if($name -eq 'Win32_LogicalDisk'){$state.Cancel=$true}}
    $r=Start-DeployHealthRun $state (Join-Path $temp 'cancel.jsonl');$script:onQuery=$null
    Assert ($r.Cancelled -and $script:queries -notcontains 'Win32_PnPEntity:30' -and $script:queries -notcontains 'MSFT_PhysicalDisk:15' -and $r.Summary.Text -match 'Đã dừng') 'Cancel lets the current source finish and starts no other'
    $r=Start-DeployHealthRun (New-DeployHealthState) (Join-Path $temp 'missing/folder/log.jsonl')
    Assert ($r.LogProblem -and $r.Summary.Text) 'A log that cannot be written is reported and does not lose the results'

    # ---------- The process limit, with a real child process ----------
    $self=(Get-Process -Id $PID).Path;$pidFile=Join-Path $temp 'child.pid'
    $clock=[Diagnostics.Stopwatch]::StartNew()
    $p=Invoke-DeployHealthProcess $self ('-NoProfile -Command "[IO.File]::WriteAllText('''+$pidFile+''',[string]$PID);Start-Sleep -Seconds 60"') 5
    Assert ($p.TimedOut -and $p.Stopped -and $clock.Elapsed.TotalSeconds -lt 20) "A process that hangs is stopped at its limit ($([int]$clock.Elapsed.TotalSeconds) s)"
    if(Test-Path -LiteralPath $pidFile){Assert ($null -eq (Get-Process -Id ([int][IO.File]::ReadAllText($pidFile)) -ErrorAction SilentlyContinue)) 'The stopped process is gone'}
    $p=Invoke-DeployHealthProcess $self '-NoProfile -Command "exit 3"' 60
    Assert (-not $p.TimedOut -and $p.ExitCode -eq 3) 'A process that ends by itself returns its exit code'

    $source=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'HealthCheck.Core.ps1'))
    Assert ($source -notmatch '(?i)Set-ItemProperty|New-ItemProperty|Set-Service|Stop-Service|Restart-Service|pnputil|Repair-|Optimize-|Clear-Disk|Set-PhysicalDisk|Invoke-CimMethod|Set-CimInstance|Stop-Process') 'The core has no command that changes the computer'
    Assert ($source -match 'Get-DriverFixSnapshot' -and $source -notmatch 'Get-DriverFixScanSummary' -and $source -notmatch 'Get-CimInstance\s+Win32_PnPEntity') 'Devices come from the Fix Driver snapshot, with its own classification here'
    Write-Host "PASS: $checks computer health check assertions; ten disk rows, wear by disk type, surveyed hardware, drives, battery, memory, devices, timeouts, private data, cancel and the process limit."
}finally{Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue}
