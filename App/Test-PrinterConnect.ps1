# Printer cmdlets, pnputil, network probes, Credential Manager, registry and Print Spooler are mocked; INF parsing reads real files in a temporary folder.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'PrinterConnect.Core.ps1')
# B2-04: the real interactive-user guard, kept before the mocks below replace it, to prove the shared-printer flow honours it.
$realConnectGuard=${function:Assert-DeployConnectUser}
# B05-R1-02: the INF OS decorations are resolved against a fixed Windows, not the machine running the tests.
$script:os=[pscustomobject]@{Major=10;Minor=0;Build=22631;ProductType=1;SuiteMask=256}
function Get-DeployPrinterOsVersion {$script:os}
$checks=0
function Assert($c,$m){if(-not $c){throw "FAIL: $m"};$script:checks++}
function Throws([scriptblock]$action,$m,$pattern=''){$failed=$false;$text='';try{& $action | Out-Null}catch{$failed=$true;$text=$_.Exception.GetBaseException().Message};Assert ($failed -and (-not $pattern -or $text -match $pattern)) "$m ($text)"}
$temp=Join-Path ([IO.Path]::GetTempPath()) ('tm-printer-'+[guid]::NewGuid().ToString('N'));New-Item -ItemType Directory $temp | Out-Null
try{
    $log=Join-Path $temp 'printer.jsonl'
    # ---------- Input ----------
    Assert ((ConvertFrom-DeployPrinterAddress ' 192.168.1.50 ') -ceq '192.168.1.50' -and (ConvertFrom-DeployPrinterAddress 'NPI1A2B3C') -ceq 'NPI1A2B3C') 'IP and printer host names are accepted and trimmed'
    Throws {ConvertFrom-DeployPrinterAddress '192.168.1.300'} 'An IP octet above 255 is refused' 'không hợp lệ'
    Throws {ConvertFrom-DeployPrinterAddress 'http://192.168.1.50'} 'A web address is refused with guidance' 'http://'
    Throws {ConvertFrom-DeployPrinterAddress '127.0.0.1'} 'Loopback is refused' 'không dùng được'
    Throws {ConvertFrom-DeployPrinterAddress '192.168.1'} 'An incomplete IP is not taken for a host name' 'IP có dạng'
    Throws {ConvertFrom-DeployPrinterAddress ''} 'An empty address is refused' 'Nhập địa chỉ IP'
    Assert ((ConvertFrom-DeployPrinterPortNumber '') -eq 9100 -and (ConvertFrom-DeployPrinterPortNumber ' 515 ') -eq 515) 'Port defaults to RAW 9100'
    Throws {ConvertFrom-DeployPrinterPortNumber '70000'} 'An out-of-range port is refused' 'Cổng không hợp lệ'
    Assert ((Get-DeployPrinterPortName '192.168.1.50' 9100) -ceq 'IP_192.168.1.50' -and (Get-DeployPrinterPortName '192.168.1.50' 515) -ceq 'IP_192.168.1.50_515') 'Port names follow the Windows IP_ convention'
    $share=ConvertFrom-DeployPrinterShare ' //KE-TOAN/Canon2900 '
    Assert ($share.Server -ceq 'KE-TOAN' -and $share.Share -ceq 'Canon2900' -and $share.Path -ceq '\\KE-TOAN\Canon2900') 'A shared printer path is normalised'
    Throws {ConvertFrom-DeployPrinterShare '\\KE-TOAN\Canon2900\sub'} 'A printer path with a subfolder is refused' 'không có thư mục con'
    Throws {Assert-DeployPrinterName 'A\B'} 'A printer name with a backslash is refused' 'không được chứa'

    # ---------- Error codes ----------
    Assert ((Get-DeployPrinterErrorCode ([ComponentModel.Win32Exception]::new(1801))) -eq 1801) 'A Win32 exception gives its code'
    Assert ((Get-DeployPrinterErrorCode ([Exception]::new('Operation failed with error 0x0000011b.'))) -eq 283) 'A code written in the message is read (0x0000011b)'
    Assert ((Get-DeployPrinterErrorCode ([Runtime.InteropServices.COMException]::new('x',[int]0x80070BCB))) -eq 3019) 'A Win32 HRESULT gives its code (0x00000bcb)'
    Assert ((Get-DeployPrinterErrorCode ([pscustomobject]@{Message='Access';ErrorData=[pscustomobject]@{error_Code=5}})) -eq 5) 'CIM error data gives its code'
    $record=$null;try{throw [ComponentModel.Win32Exception]::new(1722)}catch{$record=$_}
    Assert ((Get-DeployPrinterErrorCode $record) -eq 1722) 'An error record is unwrapped'
    Assert ((Get-DeployPrinterErrorCode ([Exception]::new('outer',[ComponentModel.Win32Exception]::new(1801)))) -eq 1801) 'Inner exceptions are searched'
    Assert ((Get-DeployPrinterErrorCode ([Exception]::new('no code'))) -eq 0) 'Unknown failures give 0'
    $modern=[pscustomobject]@{Build=22631;RpcNamedPipes=$false};$old=[pscustomobject]@{Build=19045;RpcNamedPipes=$false}
    $text=Get-DeployPrinterErrorText 283 $modern
    Assert ($text -match '0x0000011b' -and $text -match 'Chế độ tương thích RPC' -and $text -match 'Không tắt RpcAuthnLevelPrivacyEnabled' -and $text -match 'theo IP') '0x0000011b explains the cause, suggests the client-side mode and warns against disabling the server protection'
    Assert (-not ((Get-DeployPrinterErrorText 283 $old) -match 'Chế độ tương thích')) 'The RPC mode is not suggested on Windows 10'
    Assert ((Get-DeployPrinterErrorText 1801 $modern) -match '0x00000709' -and (Get-DeployPrinterErrorText 1801 ([pscustomobject]@{Build=22631;RpcNamedPipes=$true})) -notmatch 'Chế độ tương thích') '0x00000709 suggests the RPC mode only while it is off'
    Assert ((Get-DeployPrinterErrorText 3019 $modern) -match '0x00000bcb' -and (Get-DeployPrinterErrorText 3019 $modern) -match 'thư mục driver') '0x00000bcb leads to installing the driver as administrator'
    # T0-2 (#81): 0x00000bcb with the driver already installed must not ask for the same driver again.
    $noDriver='Máy này cần driver của máy in trước khi kết nối (0x00000bcb). Bấm Chọn thư mục driver…, chọn bộ driver của hãng có đúng model máy chủ đang dùng (Canon LBP2900) để app cài bằng quyền Administrator, rồi kết nối lại.'
    Assert ((Get-DeployPrinterErrorText 3019 ([pscustomobject]@{Build=26200;Architecture='amd64';RpcNamedPipes=$true;RemoteDriver='Canon LBP2900';LocalDriver=$false;RemoteQuery='Found'})) -ceq $noDriver -and (Get-DeployPrinterErrorText 3019) -ceq $noDriver.Replace(' (Canon LBP2900)','')) '0x00000bcb without the local driver, or without data, keeps its exact message'
    $text=Get-DeployPrinterErrorText 3019 ([pscustomobject]@{Build=26200;Architecture='amd64';RpcNamedPipes=$true;RemoteDriver='Canon LBP2900';LocalDriver=$true;RemoteQuery='Found'})
    Assert ($text -match '0x00000bcb' -and $text -match 'dù máy này đã có driver cùng tên' -and $text -match 'chưa xác định được nguyên nhân' -and $text -match 'driver máy chủ Canon LBP2900' -and $text -match 'Windows build 26200' -and $text -match 'RPC qua named pipes' -and $text -match 'đối chiếu phiên bản driver' -and $text -match 'chỉ xem, không nới lỏng' -and $text -match 'theo IP') "0x00000bcb with the driver installed shows the observed data and the next checks ($text)"
    Assert ($text -notmatch 'Chọn thư mục driver|cần driver của máy in') '0x00000bcb with the driver installed does not ask for the driver again'
    Assert ((Get-DeployPrinterErrorText 1326) -match 'Sai tài khoản' -and (Get-DeployPrinterErrorText 1272) -match 'Guest' -and (Get-DeployPrinterErrorText 4321) -match '0x000010e1') 'Logon codes reuse the LAN messages; others show their hex code'

    # ---------- INF ----------
    $inf=@'
[Version]
Signature="$Windows NT$"
Class=Printer ; printers
ClassGuid={4D36E979-E325-11CE-BFC1-08002BE10318}
[Manufacturer]
%TOSHIBA%=TOSHIBA,NTamd64,NTx86
"Canon"=CANON,NTamd64.10.0
[TOSHIBA.NTamd64]
"TOSHIBA Universal Printer 2" = UNI2, USBPRINT\TOSHIBAUNI2
%ESTUDIO% = ES2010, WSDPRINT\TOSHIBAES2010 ; comment
"TOSHIBA Universal Printer 2" = UNI2, LPTENUM\TOSHIBAUNI2
[TOSHIBA.NTx86]
"TOSHIBA x86 Only" = X86
[CANON.NTamd64.10.0]
"Canon LBP2900; Series" = LBP
[Strings]
TOSHIBA="Toshiba"
ESTUDIO="TOSHIBA e-STUDIO2010AC PCL6"
'@
    $models=@(Get-DeployPrinterInfModels $inf 'amd64')
    Assert (($models.Model -join '|') -ceq 'Canon LBP2900; Series|TOSHIBA e-STUDIO2010AC PCL6|TOSHIBA Universal Printer 2') "x64 models are read once each, with strings resolved and ; inside quotes kept ($($models.Model -join '|'))"
    Assert ((@($models | Where-Object {$_.Model -like 'TOSHIBA e-*'})[0].Manufacturer) -ceq 'Toshiba') 'Manufacturer names are resolved'
    Assert ((@(Get-DeployPrinterInfModels $inf 'x86').Model -join '|') -ceq 'TOSHIBA x86 Only') 'Only sections for the processor of this computer are used'
    Assert (@(Get-DeployPrinterInfModels ($inf -replace 'Class=Printer ; printers','Class=Net' -replace 'ClassGuid=\{4D36E979[^}]+\}','ClassGuid={4d36e972-e325-11ce-bfc1-08002be10318}') 'amd64').Count -eq 0) 'Non-printer INFs give no model'
    Assert (@(Get-DeployPrinterInfModels ($inf -replace 'Class=Printer ; printers','') 'amd64').Count -eq 3) 'The printer ClassGuid alone identifies a printer INF'
    $kho=Join-Path $temp 'KhoDriver';New-Item -ItemType Directory (Join-Path $kho 'Toshiba\x64') -Force | Out-Null;New-Item -ItemType Directory (Join-Path $kho 'Net') -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path $kho 'Toshiba\x64\esf6u.inf'),$inf,[Text.UnicodeEncoding]::new($false,$true))
    [IO.File]::WriteAllText((Join-Path $kho 'Net\nic.inf'),"[Version]`r`nClass=Net`r`n[Manufacturer]`r`nIntel=INTEL`r`n[INTEL]`r`n""Intel NIC""=X")
    [IO.File]::WriteAllText((Join-Path $kho 'readme.txt'),'x')
    $packages=@(Get-DeployPrinterDriverPackages $kho 'amd64')
    Assert ($packages.Count -eq 3 -and @($packages | Where-Object {$_.Inf -notlike '*esf6u.inf'}).Count -eq 0) 'A driver folder is searched recursively; UTF-16 INFs are read and network drivers ignored'
    Throws {Get-DeployPrinterDriverPackages (Join-Path $temp 'missing')} 'A missing folder is reported'
    Throws {Get-DeployPrinterDriverPackages $kho 'amd64' 0} 'Folders with too many INF files are refused' 'hơn 0'

    # ---------- Mocks ----------
    $script:calls=New-Object Collections.ArrayList
    $script:admin=$true;$script:tcp=@{};$script:ping=$true
    $script:drivers=New-Object Collections.ArrayList;[void]$script:drivers.Add('Microsoft Print To PDF')
    $script:ports=New-Object Collections.ArrayList;$script:printers=New-Object Collections.ArrayList
    $script:pnpExit=0;$script:remoteDriver='';$script:logon=0;$script:cleanup=0;$script:creds=@{};$script:connectFailure=$null
    $script:rpc=[pscustomobject]@{Present=$false;Value=$null;Kind=''};$script:build=22631;$script:rpcBackup=Join-Path $temp 'rpc-backup.json';$script:spoolerRestarts=0;$script:spoolerFail=$false
    $script:spoolerState='Running';$script:addDriverFail='';$script:skipRegisterDriver=$false
    function Test-DeployPrinterAdmin {$script:admin}
    function Test-DeployTcpPort([string]$HostName,[int]$Port,[int]$TimeoutMs=1500){$key=$HostName+':'+$Port;if($script:tcp.ContainsKey($key)){$script:tcp[$key]}else{$false}}
    function Test-DeployPing([string]$HostName){$script:pings++;$script:ping}
    function Get-DeploySpoolerState {$script:spoolerState}
    function Get-PrinterDriver {@($script:drivers | ForEach-Object {[pscustomobject]@{Name=$_;PrinterEnvironment='Windows x64'}})}
    function Get-DeployPrinterArchitecture {'amd64'}
    function Invoke-DeployPnputil([string[]]$Arguments){[void]$script:calls.Add('pnputil:'+($Arguments -join ' '));[pscustomobject]@{ExitCode=$script:pnpExit;Output='ok'}}
    function Add-PrinterDriver([string]$Name){[void]$script:calls.Add('driver:'+$Name);if($script:addDriverFail){throw $script:addDriverFail};if(-not $script:skipRegisterDriver){[void]$script:drivers.Add($Name)}}
    function Get-PrinterPort {@($script:ports)}
    function Add-PrinterPort([string]$Name,[string]$PrinterHostAddress,[int]$PortNumber){[void]$script:calls.Add('port:'+$Name+':'+$PortNumber);if($script:addPortFail){throw $script:addPortFail};[void]$script:ports.Add([pscustomobject]@{Name=$Name;PrinterHostAddress=$PrinterHostAddress;PortNumber=$PortNumber;Protocol='RAW';SNMPEnabled=$false})}
    function Remove-PrinterPort([string]$Name){[void]$script:calls.Add('unport:'+$Name);if($script:removePortFail){throw $script:removePortFail};DropPort $Name}
    function Get-Printer {@($script:printers)}
    function Add-Printer([string]$Name,[string]$DriverName,[string]$PortName,[string]$ConnectionName){
        if($ConnectionName){
            [void]$script:calls.Add('connect:'+$ConnectionName)
            if($script:connectFailure){throw $script:connectFailure}
            if($script:connectNoop){return}
            [void]$script:printers.Add([pscustomobject]@{Name=$ConnectionName.ToUpperInvariant();PortName='';DriverName=$script:remoteDriver;Type='Connection'})
        }else{
            [void]$script:calls.Add('printer:'+$Name)
            if($script:addPrinterRace){[void]$script:printers.Add([pscustomobject]@{Name='Intruder';PortName=$PortName;DriverName=$DriverName;Type='Local'})}
            if($script:addPrinterFail){throw $script:addPrinterFail}
            [void]$script:printers.Add([pscustomobject]@{Name=$Name;PortName=$PortName;DriverName=$(if($script:wrongDriverQueue){'Wrong Driver'}else{$DriverName});Type='Local'})
        }
    }
    function Set-DeployPrinterDefaults([string]$Name,[bool]$A4,[bool]$Default,[string]$LogPath){[void]$script:calls.Add('defaults:'+$Name+':'+$A4+':'+$Default);if($script:defaultsFail){throw $script:defaultsFail};[pscustomobject]@{Message='Đã áp dụng.';Kind='Success'}}
    function Invoke-DeployPrinterTestPage([string]$Name){[void]$script:calls.Add('testpage:'+$Name);if($script:testPageFail){throw $script:testPageFail}}
    function Assert-DeployConnectUser {}
    # Same shape as the native result: the test connection is only closed after a successful logon.
    function Test-DeployServerLogon([string]$Server,[string]$User,[Security.SecureString]$Password){[void]$script:calls.Add('logon:'+$Server+':'+$User);Assert ($Password -is [Security.SecureString]) 'The logon test receives the password only as SecureString';$attempted=-not $script:logonPreExisting -and -not $script:logonOwnership;$code=$(if($attempted){[int]$script:logon}else{-1});$owned=$attempted -and $code -eq 0;[pscustomobject]@{LogonAttempted=$attempted;LogonCode=$code;CleanupAttempted=$owned;CleanupCode=$(if($owned){[int]$script:cleanup}else{0});PreExisting=[bool]$script:logonPreExisting;OwnershipCode=[int]$script:logonOwnership}}
    $script:logonPreExisting=$false;$script:logonOwnership=0;$script:sessionState='Absent';$script:sessionStateCode=0
    # B04 R1-01: the pre-call state of \\server\IPC$ in this logon session.
    function Get-DeployServerSessionState([string]$Server){[void]$script:calls.Add('state:'+$Server);if($script:sessionState -ceq 'Throw'){throw [ComponentModel.Win32Exception]::new(2138)};[pscustomobject]@{State=$script:sessionState;Code=[int]$script:sessionStateCode}}
    function Save-DeployShareCredential([string]$Server,[string]$User,[Security.SecureString]$Password){[void]$script:calls.Add('save:'+$Server+':'+$User);$script:creds[$Server]=$User}
    function Get-DeployShareCredentialUser([string]$Server){if($script:creds.ContainsKey($Server)){$script:creds[$Server]}else{$null}}
    # B04: the server list, as Get-Printer -ComputerName returns it; an empty driver means the share is not on the server.
    function Get-DeployRemotePrinterList([string]$Server){if($script:trackRemote){[void]$script:calls.Add('remote:'+$Server)};if($script:remoteFail){throw $script:remoteFail};if($null -ne $script:remoteList){return @($script:remoteList)};if($script:remoteDriver){@([pscustomobject]@{Name=$script:remotePrinterName;ShareName='Canon2900';DriverName=$script:remoteDriver})}else{@([pscustomobject]@{Name='Other';ShareName='Other';DriverName='X'})}}
    $script:sessionCode=0;$script:remoteFail='';$script:trackRemote=$false;$script:remoteList=$null;$script:remotePrinterName='Canon2900';$script:closeCode=0;$script:closeThrows='';$script:pings=0;$script:connectNoop=$false
    function Get-DeployCurrentUserName {'TEST\user'}
    function Open-DeployServerSession([string]$Server,[string]$User,[Security.SecureString]$Password){[void]$script:calls.Add('open:'+$Server+':'+$User);Assert ($Password -is [Security.SecureString]) 'The check receives the password only as SecureString';$script:sessionCode}
    function Close-DeployServerSession([string]$Server){[void]$script:calls.Add('close:'+$Server);if($script:closeThrows){throw $script:closeThrows};$script:closeCode}
    function Get-DeployWindowsToolsIdentity {[pscustomobject]@{Build=$script:build;Ubr=1;Sid='S-1-5-21-1';User='TEST\user';Session=1}}
    function Get-DeployPrinterRpcSetting {$script:rpc}
    function Set-DeployPrinterRpcSetting($State){[void]$script:calls.Add('rpc:'+$State.Present+':'+$State.Value);$script:rpc=[pscustomobject]@{Present=[bool]$State.Present;Value=$(if($State.Present){[int]$State.Value}else{$null});Kind=$(if($State.Present){'DWord'}else{''})}}
    function Get-DeployPrinterRpcBackupPath {$script:rpcBackup}
    function Restart-DeployPrintSpooler {if($script:spoolerFail){throw 'access denied'};$script:spoolerRestarts++}
    function DropPort([string]$Name){foreach($item in @($script:ports | Where-Object {$_.Name -ieq $Name})){$script:ports.Remove($item)}}
    function Since([int]$from){@($script:calls | Select-Object -Skip $from)}

    # ---------- Add by IP (B03) ----------
    $script:addPortFail='';$script:addPrinterFail='';$script:addPrinterRace=$false;$script:removePortFail='';$script:wrongDriverQueue=$false;$script:defaultsFail='';$script:testPageFail=''
    function Snap {(@($script:ports | ForEach-Object {$_.Name+'>'+$_.PrinterHostAddress+':'+$_.PortNumber}) -join ';')+'/'+(@($script:printers | ForEach-Object {$_.Name+'>'+$_.PortName+'>'+$_.DriverName}) -join ';')+'/'+(@($script:drivers) -join ';')}
    function Mutations([int]$from){@(Since $from | Where-Object {$_ -match '^(port|printer|driver|pnputil|unport|defaults|testpage):'})}
    $script:tcp['192.168.1.50:9100']=$true
    $driverModel='Microsoft Print To PDF'
    # AC01 preflight: every refusal happens before anything is created.
    $bad=@(
        @('invalid IP',{Add-DeployIpPrinter '192.168.1.300' 9100 'Q' $driverModel $false $false $false $log},'không hợp lệ'),
        @('invalid host name',{Add-DeployIpPrinter 'bad_host!' 9100 'Q' $driverModel $false $false $false $log},'không hợp lệ'),
        @('empty address',{Add-DeployIpPrinter '' 9100 'Q' $driverModel $false $false $false $log},'Nhập địa chỉ IP'),
        @('port 0',{Add-DeployIpPrinter '192.168.1.50' 0 'Q' $driverModel $false $false $false $log},'Cổng không hợp lệ'),
        @('port 70000',{Add-DeployIpPrinter '192.168.1.50' 70000 'Q' $driverModel $false $false $false $log},'Cổng không hợp lệ'),
        @('port text',{Add-DeployIpPrinter '192.168.1.50' 'abc' 'Q' $driverModel $false $false $false $log},'Cổng không hợp lệ'),
        @('empty queue name',{Add-DeployIpPrinter '192.168.1.50' 9100 '  ' $driverModel $false $false $false $log},'Nhập tên máy in'),
        @('queue name with backslash',{Add-DeployIpPrinter '192.168.1.50' 9100 'A\B' $driverModel $false $false $false $log},'không được chứa'),
        @('empty driver',{Add-DeployIpPrinter '192.168.1.50' 9100 'Q' '' $false $false $false $log},'Chọn driver'),
        @('driver not registered in the spooler',{Add-DeployIpPrinter '192.168.1.50' 9100 'Q' 'Driver chưa đăng ký' $false $false $false $log},'chưa đăng ký trong Print Spooler')
    )
    foreach($case in $bad){
        $snap=Snap;$from=$script:calls.Count
        Throws $case[1] ('B03-AC01 '+$case[0]+' is refused') $case[2]
        Assert ((Snap) -ceq $snap -and (Since $from).Count -eq 0) ('B03-AC01 '+$case[0]+': no port, queue or driver is created or changed and no optional step runs')
    }
    $script:admin=$false;$snap=Snap;$from=$script:calls.Count
    Throws {Add-DeployIpPrinter '192.168.1.50' 9100 'Q' $driverModel $false $false $false $log} 'B03-AC01 without Administrator the request is refused' 'Administrator'
    Assert ((Snap) -ceq $snap -and (Since $from).Count -eq 0) 'B03-AC01 nothing runs without Administrator'
    $script:admin=$true
    function Get-PrinterDriver {throw 'Print Spooler unavailable (mock)'}
    $snap=Snap
    Throws {Add-DeployIpPrinter '192.168.1.50' 9100 'Q' $driverModel $false $false $false $log} 'B03-AC01 a driver list that cannot be read is refused' 'Không đọc được danh sách driver'
    Assert ((Snap) -ceq $snap) 'B03-AC01 nothing is created when the driver list cannot be read'
    function Get-PrinterDriver {@($script:drivers | ForEach-Object {[pscustomobject]@{Name=$_;PrinterEnvironment='Windows x64'}})}
    $source=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'PrinterConnect.Core.ps1'))
    $ipSource=$source.Substring($source.IndexOf('function Add-DeployIpPrinter'),$source.IndexOf('function Get-DeployPrinterContext')-$source.IndexOf('function Add-DeployIpPrinter'))
    Assert ($ipSource -notmatch 'Add-PrinterDriver|Install-DeployPrinterDriver|Invoke-DeployPnputil|Get-DeployPrinterInfModels' -and $source -notmatch 'Remove-Printer\s|Remove-PrinterDriver') 'B03-AC09 the IP flow never installs a driver and the module never removes a queue or driver'

    # New port and queue, then A4 / default / test page; read-back succeeds (AC02, AC04).
    $from=$script:calls.Count
    $r=Add-DeployIpPrinter '192.168.1.50' '' 'Photocopy tầng 2' $driverModel $true $true $true $log
    $order=@(Since $from)
    Assert ($r.Kind -eq 'Success' -and ($order -join '|') -ceq 'port:IP_192.168.1.50:9100|printer:Photocopy tầng 2|defaults:Photocopy tầng 2:True:True|testpage:Photocopy tầng 2') "B03-AC02/04 a new port and queue are created in order, then A4 / default / test page ($($order -join '|'))"
    Assert ($r.Message -match 'Standard TCP/IP' -and $r.Message -match 'SNMP' -and $r.Message -match 'xác nhận lại trong Print Spooler') 'B03-AC04 the result says the queue was read back from the spooler'
    # Idempotence (AC08).
    $snap=Snap;$from=$script:calls.Count
    $r=Add-DeployIpPrinter '192.168.1.50' 9100 'Photocopy tầng 2' $driverModel $false $false $false $log
    Assert ($r.Kind -eq 'Success' -and (Snap) -ceq $snap -and (Since $from).Count -eq 0 -and $r.Message -match 'Dùng lại cổng' -and $r.Message -match 'không tạo lại') 'B03-AC08 a repeated request reuses the port and queue and creates nothing'
    $r=Add-DeployIpPrinter '192.168.1.50' 9100 'photocopy tầng 2' $driverModel $false $false $false $log
    Assert ($r.Kind -eq 'Success' -and (Snap) -ceq $snap) 'B03-AC08 an existing queue is matched regardless of name case, with no duplicate'
    # Existing port reused when it matches, queue created on it.
    [void]$script:ports.Add([pscustomobject]@{Name='IP_192.168.1.55';PrinterHostAddress='192.168.1.55';PortNumber=9100;Protocol='RAW';SNMPEnabled=$false});$script:tcp['192.168.1.55:9100']=$true
    $from=$script:calls.Count
    $r=Add-DeployIpPrinter '192.168.1.55' 9100 'Kho' $driverModel $false $false $false $log
    Assert ($r.Kind -eq 'Success' -and ((Mutations $from) -join '|') -ceq 'printer:Kho' -and @($script:ports | Where-Object {$_.Name -eq 'IP_192.168.1.55'}).Count -eq 1) 'B03-AC02 a matching existing port is reused, not recreated'
    # Conflicting ports (AC02, AC09): refused before any mutation, port untouched.
    foreach($conflict in @(@('another address','192.168.1.99',9100),@('another TCP port','192.168.1.60',9101),@('unreadable port number','192.168.1.60',0))){
        $script:ports.Clear();[void]$script:ports.Add([pscustomobject]@{Name='IP_192.168.1.60';PrinterHostAddress=$conflict[1];PortNumber=$conflict[2];Protocol='RAW';SNMPEnabled=$false})
        $snap=Snap;$from=$script:calls.Count
        Throws {Add-DeployIpPrinter '192.168.1.60' 9100 'Ricoh' $driverModel $true $true $true $log} ('B03-AC02 a port with the same name but '+$conflict[0]+' is not overwritten') 'không ghi đè'
        Assert ((Snap) -ceq $snap -and (Since $from).Count -eq 0) ('B03-AC02/09 '+$conflict[0]+': no port, queue or optional step is touched')
    }
    # B03-R2-F01: the native numeric RAW (1, as number, byte, text) is a RAW port and is reused like the enum text; SNMP must still be off.
    foreach($raw in @(1,[uint16]1,[byte]1,'1','RAW')){
        $script:ports.Add([pscustomobject]@{Name='IP_192.168.1.62';PrinterHostAddress='192.168.1.62';PortNumber=9100;Protocol=$raw;SNMPEnabled=$false}) | Out-Null
        $script:tcp['192.168.1.62:9100']=$true;$from=$script:calls.Count
        $r=Add-DeployIpPrinter '192.168.1.62' 9100 'Numeric RAW' $driverModel $false $false $false $log
        Assert ($r.Kind -eq 'Success' -and $r.Message -match 'Dùng lại cổng' -and ((Mutations $from) -join '|') -ceq 'printer:Numeric RAW' -and @($script:ports | Where-Object {$_.Name -eq 'IP_192.168.1.62'}).Count -eq 1) ("B03-R2-F01 an existing port with Protocol "+$raw.GetType().Name+" '"+$raw+"' is reused as RAW")
        $script:printers.Clear();DropPort 'IP_192.168.1.62'
    }
    $script:ports.Add([pscustomobject]@{Name='IP_192.168.1.62';PrinterHostAddress='192.168.1.62';PortNumber=9100;Protocol=1;SNMPEnabled=$true}) | Out-Null
    Throws {Add-DeployIpPrinter '192.168.1.62' 9100 'Numeric RAW' $driverModel $false $false $false $log} 'B03-R2-F01 numeric RAW with SNMP on is still refused' 'SNMP bật'
    DropPort 'IP_192.168.1.62'
    Assert ((ConvertTo-DeployPrinterPortProtocol 1) -ceq 'RAW' -and (ConvertTo-DeployPrinterPortProtocol 2) -ceq 'LPR' -and (ConvertTo-DeployPrinterPortProtocol 'RAW') -ceq 'RAW' -and (ConvertTo-DeployPrinterPortProtocol 'LPR') -ceq 'LPR' -and (ConvertTo-DeployPrinterPortProtocol 3) -ceq '' -and (ConvertTo-DeployPrinterPortProtocol $null) -ceq '' -and (ConvertTo-DeployPrinterPortProtocol '') -ceq '' -and (ConvertTo-DeployPrinterPortProtocol 'Raw') -ceq '') 'B03-R2-F01 the protocol normalisation accepts only RAW/1 and LPR/2'
    $script:ports.Clear();[void]$script:ports.Add([pscustomobject]@{Name='IP_192.168.1.50';PrinterHostAddress='192.168.1.50';PortNumber=9100;Protocol='RAW';SNMPEnabled=$false});[void]$script:ports.Add([pscustomobject]@{Name='IP_192.168.1.55';PrinterHostAddress='192.168.1.55';PortNumber=9100;Protocol='RAW';SNMPEnabled=$false})
    # B03-F01: reuse needs RAW protocol and SNMP off, read positively; LPR, SNMP on or unreadable properties are refused untouched.
    foreach($odd in @(
        @('LPR protocol',[pscustomobject]@{Name='IP_192.168.1.61';PrinterHostAddress='192.168.1.61';PortNumber=9100;Protocol='LPR';SNMPEnabled=$false},'giao thức LPR'),
        @('SNMP enabled',[pscustomobject]@{Name='IP_192.168.1.61';PrinterHostAddress='192.168.1.61';PortNumber=9100;Protocol='RAW';SNMPEnabled=$true},'SNMP bật'),
        @('SNMP unreadable',[pscustomobject]@{Name='IP_192.168.1.61';PrinterHostAddress='192.168.1.61';PortNumber=9100;Protocol='RAW';SNMPEnabled=$null},'SNMP không đọc được'),
        @('SNMP property missing',[pscustomobject]@{Name='IP_192.168.1.61';PrinterHostAddress='192.168.1.61';PortNumber=9100;Protocol='RAW'},'SNMP không đọc được'),
        @('LPR numeric 2',[pscustomobject]@{Name='IP_192.168.1.61';PrinterHostAddress='192.168.1.61';PortNumber=9100;Protocol=2;SNMPEnabled=$false},'giao thức LPR'),
        @('LPR numeric text "2"',[pscustomobject]@{Name='IP_192.168.1.61';PrinterHostAddress='192.168.1.61';PortNumber=9100;Protocol='2';SNMPEnabled=$false},'giao thức LPR'),
        @('unknown numeric 7',[pscustomobject]@{Name='IP_192.168.1.61';PrinterHostAddress='192.168.1.61';PortNumber=9100;Protocol=7;SNMPEnabled=$false},'giao thức không xác định \(7\)'),
        @('zero',[pscustomobject]@{Name='IP_192.168.1.61';PrinterHostAddress='192.168.1.61';PortNumber=9100;Protocol=0;SNMPEnabled=$false},'giao thức không xác định \(0\)'),
        @('unknown text',[pscustomobject]@{Name='IP_192.168.1.61';PrinterHostAddress='192.168.1.61';PortNumber=9100;Protocol='raw';SNMPEnabled=$false},'giao thức không xác định \(raw\)'),
        @('protocol null',[pscustomobject]@{Name='IP_192.168.1.61';PrinterHostAddress='192.168.1.61';PortNumber=9100;Protocol=$null;SNMPEnabled=$false},'giao thức không đọc được'),
        @('protocol unreadable',[pscustomobject]@{Name='IP_192.168.1.61';PrinterHostAddress='192.168.1.61';PortNumber=9100;SNMPEnabled=$false},'giao thức không đọc được')
    )){
        $script:ports.Add($odd[1]) | Out-Null
        $snap=Snap;$from=$script:calls.Count
        Throws {Add-DeployIpPrinter '192.168.1.61' 9100 'Odd port' $driverModel $true $true $true $log} ('B03-F01 an existing port with the right address and number but '+$odd[0]+' is refused') ('không ghi đè.*'+$odd[2]+'|'+$odd[2]+'.*không ghi đè')
        Assert ((Snap) -ceq $snap -and (Since $from).Count -eq 0) ('B03-F01 '+$odd[0]+': the port is not overwritten and no queue or optional step is created')
        DropPort 'IP_192.168.1.61'
    }
    # Queue conflicts (AC03, AC09): refused before the port is created.
    foreach($conflict in @(@('another driver','Photocopy tầng 2','IP_192.168.1.50','Microsoft Print To PDF2'),@('another port','Photocopy tầng 2','IP_192.168.1.55','Microsoft Print To PDF'))){
        [void]$script:drivers.Add('Microsoft Print To PDF2');$script:printers.Clear();[void]$script:printers.Add([pscustomobject]@{Name=$conflict[1];PortName=$conflict[2];DriverName=$conflict[3];Type='Local'})
        DropPort 'IP_192.168.1.58'
        $snap=Snap;$from=$script:calls.Count
        Throws {Add-DeployIpPrinter '192.168.1.50' 9100 'Photocopy tầng 2' 'Microsoft Print To PDF' $true $true $true $log} ('B03-AC03 a queue name used with '+$conflict[0]+' is refused') 'Đặt tên khác'
        Assert ((Snap) -ceq $snap -and (Since $from).Count -eq 0) ('B03-AC03/09 '+$conflict[0]+': the existing queue is unchanged and nothing new is created')
    }
    $script:printers.Clear()
    $snap=Snap;$from=$script:calls.Count
    [void]$script:printers.Add([pscustomobject]@{Name='Kế toán';PortName='IP_192.168.1.77';DriverName='Microsoft Print To PDF';Type='Local'})
    Throws {Add-DeployIpPrinter '192.168.1.78' 9100 'Kế toán' $driverModel $false $false $false $log} 'B03-AC03 a conflicting queue is refused before its new port is created' 'Đặt tên khác'
    Assert (@($script:ports | Where-Object {$_.Name -eq 'IP_192.168.1.78'}).Count -eq 0 -and (Mutations $from).Count -eq 0) 'B03-AC03 no port is left behind by a refused queue'
    $script:printers.Clear()
    # TCP probe failure is a warning, not a verdict (AC05).
    $from=$script:calls.Count
    $r=Add-DeployIpPrinter '192.168.1.70' 9100 'Canon tắt' $driverModel $false $false $false $log
    Assert ($r.Kind -eq 'Attention' -and $r.Message -match 'Không nhận được phản hồi TCP từ 192.168.1.70:9100' -and $r.Message -match 'chưa kết luận máy in đang tắt' -and $r.Message -notmatch 'đang tắt;' -and @($script:printers | Where-Object {$_.Name -eq 'Canon tắt'}).Count -eq 1) 'B03-AC05 a failed TCP probe is a warning with the queue still created'
    Assert ((Mutations $from) -join '|' -ceq 'port:IP_192.168.1.70:9100|printer:Canon tắt') 'B03-AC05 the failed probe does not stop the port or queue'
    # Queue creation failure with a new port: rollback of that port only (AC06).
    $script:addPrinterFail='spooler refused the queue';$snap=Snap;$from=$script:calls.Count
    $text='';try{Add-DeployIpPrinter '192.168.1.81' 9100 'Mới' $driverModel $true $true $true $log}catch{$text=$_.Exception.GetBaseException().Message}
    $mut=(Mutations $from) -join '|'
    Assert ($text -match 'spooler refused the queue' -and $text -match 'đã xoá cổng IP_192.168.1.81' -and $mut -ceq 'port:IP_192.168.1.81:9100|printer:Mới|unport:IP_192.168.1.81') "B03-AC06 a failed queue removes only the port this run created ($text | $mut)"
    Assert ((Snap) -ceq $snap) 'B03-AC06/09 afterwards the spooler holds exactly what it held before'
    $ev=@([IO.File]::ReadAllLines($log) | Where-Object {$_} | ForEach-Object {$_ | ConvertFrom-Json} | Where-Object {$_.Event -eq 'port-rollback'})[-1]
    Assert ($ev.Data.Status -ceq 'Succeeded') 'B03-AC06 the rollback is logged as succeeded'
    # Rollback blocked because another queue now uses the port.
    $script:addPrinterRace=$true;$snap=Snap;$from=$script:calls.Count
    $text='';try{Add-DeployIpPrinter '192.168.1.82' 9100 'Race' $driverModel $false $false $false $log}catch{$text=$_.Exception.GetBaseException().Message}
    Assert ($text -match 'spooler refused the queue' -and $text -match 'không xoá' -and $text -match 'Intruder' -and ((Mutations $from) -join '|') -ceq 'port:IP_192.168.1.82:9100|printer:Race' -and @($script:ports | Where-Object {$_.Name -eq 'IP_192.168.1.82'}).Count -eq 1) "B03-AC06 a port that another queue now uses is kept, with both errors reported ($text)"
    $ev=@([IO.File]::ReadAllLines($log) | Where-Object {$_} | ForEach-Object {$_ | ConvertFrom-Json} | Where-Object {$_.Event -eq 'port-rollback'})[-1]
    Assert ($ev.Data.Status -ceq 'SkippedInUse') 'B03-AC06 the skipped-in-use rollback is logged'
    $script:addPrinterRace=$false;$script:printers.Clear();DropPort 'IP_192.168.1.82'
    # Port removal itself fails: stop, do not force, keep both errors.
    $script:removePortFail='access denied (mock)';$from=$script:calls.Count
    $text='';try{Add-DeployIpPrinter '192.168.1.83' 9100 'Fail' $driverModel $false $false $false $log}catch{$text=$_.Exception.GetBaseException().Message}
    Assert ($text -match 'spooler refused the queue' -and $text -match 'không xoá được cổng IP_192.168.1.83' -and $text -match 'access denied \(mock\)' -and $text -match 'không ép xoá' -and ((Mutations $from) -join '|') -ceq 'port:IP_192.168.1.83:9100|printer:Fail|unport:IP_192.168.1.83') "B03-AC06 a failing port removal is reported and not retried or forced ($text)"
    $ev=@([IO.File]::ReadAllLines($log) | Where-Object {$_} | ForEach-Object {$_ | ConvertFrom-Json} | Where-Object {$_.Event -eq 'port-rollback'})[-1]
    Assert ($ev.Data.Status -ceq 'Failed') 'B03-AC06 the failed rollback is logged'
    $script:removePortFail='';DropPort 'IP_192.168.1.83'
    # An existing (reused) port is never rolled back when the queue fails.
    [void]$script:ports.Add([pscustomobject]@{Name='IP_192.168.1.84';PrinterHostAddress='192.168.1.84';PortNumber=9100;Protocol='RAW';SNMPEnabled=$false});$from=$script:calls.Count
    $text='';try{Add-DeployIpPrinter '192.168.1.84' 9100 'Old port' $driverModel $false $false $false $log}catch{$text=$_.Exception.GetBaseException().Message}
    Assert ($text -match 'đã có từ trước: giữ nguyên' -and (Mutations $from) -join '|' -ceq 'printer:Old port' -and @($script:ports | Where-Object {$_.Name -eq 'IP_192.168.1.84'}).Count -eq 1) 'B03-AC06/09 a pre-existing port survives a failed queue'
    $script:addPrinterFail=''
    # B03-F02: a log that cannot be written never blocks a step, the primary error or the rollback.
    $ipOriginalLog=${function:Write-DeployWindowsToolsLog}
    function Use-FailingLog([string]$EventName){Set-Item Function:Write-DeployWindowsToolsLog ([scriptblock]::Create('param([string]$Path,[string]$Event,$Data) if($Event -eq "'+$EventName+'"){throw "disk full ('+$EventName+')"};& $script:ipOriginalLog $Path $Event $Data'))}
    $script:ipOriginalLog=$ipOriginalLog
    try{
        # Queue created, only the record of it fails: the valid queue stays, no rollback, reported as Attention.
        foreach($ev in 'port-added','printer-added'){
            Use-FailingLog $ev;$from=$script:calls.Count
            $r=$null;$failure=''
            try{$r=Add-DeployIpPrinter '192.168.1.101' 9100 ('Log '+$ev) $driverModel $false $false $false $log}catch{$failure=$_.Exception.GetBaseException().Message}
            Assert (-not $failure -and $r.Kind -eq 'Attention' -and $r.Message -match ('Không ghi được nhật ký '+$ev) -and $r.Message -match 'disk full') "B03-F02 a failing '$ev' record does not abort the setup and is reported ($failure)"
            Assert (@($script:printers | Where-Object {$_.Name -eq ('Log '+$ev)}).Count -eq 1 -and @(Since $from | Where-Object {$_ -like 'unport:*'}).Count -eq 0) "B03-F02 a failing '$ev' record keeps the valid queue and does not roll back"
            Set-Item Function:Write-DeployWindowsToolsLog $ipOriginalLog;$script:printers.Clear();DropPort 'IP_192.168.1.101'
        }
        # Queue creation fails and a record fails too: the primary error and the rollback outcome both survive.
        $script:addPrinterFail='spooler refused the queue'
        foreach($ev in 'port-added','queue-failed','port-rollback'){
            Use-FailingLog $ev;$from=$script:calls.Count
            $text='';try{[void](Add-DeployIpPrinter '192.168.1.102' 9100 'Log fail' $driverModel $false $false $false $log)}catch{$text=$_.Exception.GetBaseException().Message}
            Assert ($text -match 'spooler refused the queue' -and $text -match 'đã xoá cổng IP_192.168.1.102' -and $text -match ('Không ghi được nhật ký '+$ev) -and @($script:ports | Where-Object {$_.Name -eq 'IP_192.168.1.102'}).Count -eq 0 -and ((Mutations $from) -join '|') -ceq 'port:IP_192.168.1.102:9100|printer:Log fail|unport:IP_192.168.1.102') "B03-F02 a failing '$ev' record: primary error kept, rollback still runs and is reported ($text)"
            Set-Item Function:Write-DeployWindowsToolsLog $ipOriginalLog
        }
        # Rollback skipped (in use) while the record fails: still skipped, still reported, port kept.
        $script:addPrinterRace=$true;Use-FailingLog 'queue-failed'
        $text='';try{[void](Add-DeployIpPrinter '192.168.1.103' 9100 'Log race' $driverModel $false $false $false $log)}catch{$text=$_.Exception.GetBaseException().Message}
        Assert ($text -match 'spooler refused the queue' -and $text -match 'không xoá' -and $text -match 'Intruder' -and @($script:ports | Where-Object {$_.Name -eq 'IP_192.168.1.103'}).Count -eq 1) 'B03-F02 a failing record does not turn a skipped rollback into a deletion'
        $script:addPrinterRace=$false;$script:addPrinterFail='';Set-Item Function:Write-DeployWindowsToolsLog $ipOriginalLog
    }finally{Set-Item Function:Write-DeployWindowsToolsLog $ipOriginalLog;$script:addPrinterFail='';$script:addPrinterRace=$false;$script:printers.Clear();foreach($n in '192.168.1.101','192.168.1.102','192.168.1.103'){DropPort ('IP_'+$n)}}
    # Port creation failure: nothing to roll back, nothing left.
    $script:addPortFail='port refused';$snap=Snap;$from=$script:calls.Count
    $text='';try{Add-DeployIpPrinter '192.168.1.85' 9100 'NoPort' $driverModel $false $false $false $log}catch{$text=$_.Exception.GetBaseException().Message}
    Assert ($text -match 'port refused' -and (Snap) -ceq $snap -and ((Mutations $from) -join '|') -ceq 'port:IP_192.168.1.85:9100') 'B03-AC06 a failed port creation leaves nothing and attempts no removal'
    $script:addPortFail=''
    # Read-back mismatch (AC04): the queue exists with another driver; reported, nothing deleted.
    [void]$script:drivers.Add('Wrong Driver');$script:wrongDriverQueue=$true;$from=$script:calls.Count
    Throws {Add-DeployIpPrinter '192.168.1.86' 9100 'Mismatch' $driverModel $true $true $true $log} 'B03-AC04 a queue that does not read back with the requested driver is an error' 'chưa xác nhận máy in Mismatch'
    Assert (((Mutations $from) -join '|') -ceq 'port:IP_192.168.1.86:9100|printer:Mismatch' -and @($script:printers | Where-Object {$_.Name -eq 'Mismatch'}).Count -eq 1) 'B03-AC04 a mismatch runs no optional step and deletes nothing'
    $script:wrongDriverQueue=$false;$script:printers.Clear()
    # Optional-step failures after a verified queue keep the queue and report partial success (AC07).
    foreach($failure in @(@('A4/default step','defaultsFail','A4 mock failure','A4 mock failure','Mix1','192.168.1.91'),@('test page','testPageFail','paper jam mock','Trang in thử: paper jam mock','Mix2','192.168.1.92'))){
        Set-Variable -Scope Script -Name $failure[1] -Value $failure[2]
        $from=$script:calls.Count
        $r=Add-DeployIpPrinter $failure[5] 9100 $failure[4] $driverModel $true $true $true $log
        Assert ($r.Kind -eq 'Attention' -and $r.Message -match [regex]::Escape('✗ '+$failure[3]) -and $r.Message -match 'thành công một phần' -and @($script:printers | Where-Object {$_.Name -eq $failure[4] -and $_.DriverName -eq $driverModel}).Count -eq 1 -and @($script:ports | Where-Object {$_.Name -eq ('IP_'+$failure[5])}).Count -eq 1) ('B03-AC07 '+$failure[0]+' failing keeps the verified queue and port and reports Attention')
        Assert (@(Since $from | Where-Object {$_ -like 'unport:*'}).Count -eq 0) ('B03-AC07 '+$failure[0]+' failing triggers no rollback')
        Set-Variable -Scope Script -Name $failure[1] -Value ''
    }
    # Pre-existing resources are untouched by a request that does not involve them (AC09).
    $pre=Snap
    $r=Add-DeployIpPrinter '192.168.1.93' 9100 'Another' $driverModel $false $false $false $log
    Assert ((Snap).StartsWith($pre.Split('/')[0]) -and ((Snap).Split('/')[1]).StartsWith($pre.Split('/')[1]) -and ((Snap).Split('/')[2]) -ceq $pre.Split('/')[2]) 'B03-AC09 unrelated ports, queues and drivers are unchanged by a new request'
    $script:printers.Clear()

    $infPath=Join-Path $kho 'Toshiba\x64\esf6u.inf'
    # ---------- Shared printer ----------
    $script:tcp['KE-TOAN:445']=$true
    $secret='Print@2026'
    $password=ConvertTo-SecureString $secret -AsPlainText -Force
    $script:remoteDriver='Canon LBP2900; Series';$before=$script:calls.Count
    $r=Connect-DeploySharedPrinter '\\KE-TOAN\Canon2900' 'print' $password '' '' $true $true $log
    $steps=@(Since $before)
    Assert ($r.Kind -eq 'Success' -and ($steps -join '|') -ceq 'state:KE-TOAN|logon:KE-TOAN:print|save:KE-TOAN:print|connect:\\KE-TOAN\Canon2900|defaults:\\KE-TOAN\CANON2900:False:True|testpage:\\KE-TOAN\CANON2900') "The account is tested on the server, saved, then the printer is connected; later steps use the queue name Windows keeps ($($steps -join '|'))"
    Assert ($r.Message -match 'lấy driver từ máy chủ bằng quyền Administrator') 'A driver the server provides is downloaded by the elevated app'
    $before=$script:calls.Count
    $r=Connect-DeploySharedPrinter '\\ke-toan\canon2900' '' (New-Object Security.SecureString) '' '' $false $false $log
    Assert ($r.Kind -eq 'Success' -and (@(Since $before) -join '|') -ceq 'state:ke-toan' -and $r.Message -match 'mật khẩu đã lưu' -and $r.Message -match 'đã kết nối') 'Without a password the saved one is used; an existing connection is matched case-insensitively'
    $script:printers.Clear();$script:logon=1326;$before=$script:calls.Count
    Throws {Connect-DeploySharedPrinter '\\KE-TOAN\Canon2900' 'print' $password '' '' $false $false $log} 'A wrong password is reported' 'Sai tài khoản hoặc mật khẩu'
    Assert (@(Since $before | Where-Object {$_ -like 'save:*' -or $_ -like 'connect:*'}).Count -eq 0) 'A failed logon saves nothing and does not connect'
    $script:logon=0;$script:creds.Clear()
    Throws {Connect-DeploySharedPrinter '\\KE-TOAN\Canon2900' '' (New-Object Security.SecureString) '' '' $false $false $log} 'No password and nothing saved is refused without falling back to Guest' 'Guest'
    Throws {Connect-DeploySharedPrinter '\\KE-TOAN\Canon2900' 'print' $password 'TOSHIBA Universal Printer 2' $infPath $false $false $log} 'A driver other than the server driver is refused' 'đúng tên driver'
    $script:drivers.Remove('Canon LBP2900; Series');$before=$script:calls.Count
    $r=Connect-DeploySharedPrinter '\\KE-TOAN\Canon2900' 'print' $password '' $infPath $false $false $log
    Assert ($r.Kind -eq 'Success' -and @(Since $before | Where-Object {$_ -like 'driver:*'})[0] -ceq 'driver:Canon LBP2900; Series' -and (Since $before).IndexOf('driver:Canon LBP2900; Series') -lt (Since $before).IndexOf('connect:\\KE-TOAN\Canon2900')) 'The server driver is installed from the folder before connecting (avoids 0x00000bcb)'
    $script:printers.Clear()
    $script:connectFailure=[Exception]::new('Add-Printer failed',[ComponentModel.Win32Exception]::new(1801))
    Throws {Connect-DeploySharedPrinter '\\KE-TOAN\Canon2900' 'print' $password '' '' $false $false $log} '0x00000709 on Windows 11 22H2+ is explained with the RPC mode' 'Chế độ tương thích RPC'
    $script:connectFailure=[Exception]::new('Operation could not be completed (error 0x0000011b).')
    Throws {Connect-DeploySharedPrinter '\\KE-TOAN\Canon2900' 'print' $password '' '' $false $false $log} '0x0000011b is explained without disabling protections' 'Không tắt RpcAuthnLevelPrivacyEnabled'
    # 0x000003eb (1003): seen on a real Windows 10 client when the driver could not come from the server.
    $script:drivers.Remove('Canon LBP2900; Series')
    $script:connectFailure=[Exception]::new('Add-Printer failed',[ComponentModel.Win32Exception]::new(1003))
    $text='';try{Connect-DeploySharedPrinter '\\KE-TOAN\Canon2900' 'print' $password '' '' $false $false $log}catch{$text=$_.Exception.GetBaseException().Message}
    Assert ($text -match '✓ Đăng nhập KE-TOAN' -and $text -match '✓ Máy chủ dùng driver Canon LBP2900; Series' -and $text -match '✗ Bước kết nối máy in \(Add-Printer\): Windows không hoàn tất kết nối \(0x000003eb\)' -and $text -match 'chưa xác định được nguyên nhân' -and $text -match 'Dữ liệu quan sát: driver máy chủ Canon LBP2900; Series; máy này chưa có driver cùng tên; Windows build 22631 amd64; RPC mặc định' -and $text -match 'cài sẵn đúng driver Canon LBP2900; Series' -and $text -match 'Thêm máy in theo IP') "B04-AC07 0x000003eb keeps the steps that worked, shows the observed data and the next check ($text)"
    Assert ($text -notmatch 'thường do|không cài được driver' -and $text -match '! Đã hoàn thành và vẫn còn trên máy \(app không hoàn tác\): mật khẩu print cho KE-TOAN') "B04-AC07/AC08 0x000003eb claims no root cause and says the saved password is kept ($text)"
    [void]$script:drivers.Add('Canon LBP2900; Series')
    $text='';try{Connect-DeploySharedPrinter '\\KE-TOAN\Canon2900' 'print' $password '' '' $false $false $log}catch{$text=$_.Exception.GetBaseException().Message}
    Assert ($text -match 'máy này đã có driver cùng tên' -and $text -match 'Print Spooler' -and $text -notmatch 'thường do') '0x000003eb with the driver already installed points to the spoolers instead'
    Assert ((Get-DeployPrinterErrorText 1003) -match '0x000003eb' -and (Get-DeployPrinterErrorText 1003) -match 'thư mục driver' -and (Get-DeployPrinterErrorText 1003) -match 'chưa xác định được nguyên nhân') '0x000003eb without context gives the next check without a cause'
    $script:connectFailure=$null
    Assert (-not ([IO.File]::ReadAllText($log).Contains($secret))) 'The password never reaches the log'

    # ---------- Closing the account test connection ----------
    # The logon result and the cleanup result stay separate: only 0, 2250, 2401 and 2404 let a successful logon go on.
    $cleanupLog=Join-Path $temp 'cleanup.jsonl'
    function Connect-WithResult([int]$Logon,[int]$Cleanup){
        $script:logon=$Logon;$script:cleanup=$Cleanup;$script:connectFailure=$null;$script:printers.Clear()
        $script:creds.Clear();$script:creds['KE-TOAN']='tai-khoan-cu'
        if(Test-Path -LiteralPath $cleanupLog){Remove-Item -LiteralPath $cleanupLog}
        $from=$script:calls.Count;$result=$null;$failure=''
        try{$result=Connect-DeploySharedPrinter '\\KE-TOAN\Canon2900' 'print' $password '' '' $false $false $cleanupLog}catch{$failure=$_.Exception.GetBaseException().Message}
        $events=@([IO.File]::ReadAllLines($cleanupLog) | Where-Object {$_} | ForEach-Object {$_ | ConvertFrom-Json})
        [pscustomobject]@{Result=$result;Failure=$failure;Calls=(@(Since $from) -join '|');Saved=$script:creds['KE-TOAN'];Test=@($events | Where-Object {$_.Event -eq 'logon-test'});Order=(@($events | ForEach-Object {$_.Event}) -join '|');Text=[IO.File]::ReadAllText($cleanupLog)}
    }
    $script:trackRemote=$true
    $allowed=[ordered]@{0='SUCCESS';2250='NO_ACTIVE_CONNECTION';2401='ATTENTION/OPEN_FILES';2404='ATTENTION/DEVICE_IN_USE'}
    foreach($pair in $allowed.GetEnumerator()){
        $cleanupCode=[int]$pair.Key;$run=Connect-WithResult 0 $cleanupCode
        Assert (-not $run.Failure -and $run.Result.Kind -eq 'Success' -and $run.Saved -ceq 'print' -and $run.Calls -ceq 'state:KE-TOAN|logon:KE-TOAN:print|save:KE-TOAN:print|remote:KE-TOAN|connect:\\KE-TOAN\Canon2900') "Cleanup $cleanupCode saves the password and connects the printer ($($run.Calls)) $($run.Failure)"
        $d=$run.Test[0].Data
        Assert ($run.Test.Count -eq 1 -and $d.LogonCode -eq 0 -and $null -ne $d.CleanupCode -and $d.CleanupCode -eq $cleanupCode -and $d.CleanupClass -ceq $pair.Value -and $d.SaveCredential -eq $true -and $d.ContinueSetup -eq $true) "The log keeps cleanup code $cleanupCode as $($pair.Value) with both decisions"
        Assert ($run.Order -ceq 'share-request|share-smb|session-gate|logon-test|credential-saved|remote-query|connected') "The log follows the real order for cleanup ${cleanupCode}: SMB, test, save, query, connect ($($run.Order))"
        $inUse=$run.Result.Message -match 'vẫn đang được dùng bởi ổ đĩa mạng / tệp đang mở \(mã '+$cleanupCode+'\)'
        Assert ($(if($cleanupCode -in 2401,2404){$inUse -and $run.Result.Message -match 'không ép ngắt'}else{-not $inUse})) "B04-AC03 cleanup $cleanupCode is shown as a connection still in use only for 2401 / 2404, never as a clean disconnect"
        Assert (-not $run.Text.Contains($secret)) "The password is not logged for cleanup $cleanupCode"
    }
    foreach($cleanupCode in 5,999,1205,1206,1208,1219){
        $run=Connect-WithResult 0 $cleanupCode
        Assert ($run.Failure -match 'thành công nhưng' -and $run.Failure -match ('mã '+$cleanupCode+':') -and $run.Failure -match 'Chưa lưu' -and $run.Failure -notmatch 'Sai tài khoản|Sai mật khẩu') "Cleanup $cleanupCode is reported as a failed close, not as a failed logon ($($run.Failure))"
        Assert ($run.Saved -ceq 'tai-khoan-cu' -and $run.Calls -ceq 'state:KE-TOAN|logon:KE-TOAN:print') "Cleanup $cleanupCode stops before saving, querying or connecting; the saved account is unchanged ($($run.Calls))"
        $d=$run.Test[0].Data
        Assert ($run.Order -ceq 'share-request|share-smb|session-gate|logon-test' -and $d.LogonCode -eq 0 -and $d.CleanupCode -eq $cleanupCode -and $d.CleanupClass -ceq 'FAILURE/UNCLASSIFIED' -and $d.SaveCredential -eq $false -and $d.ContinueSetup -eq $false) "Cleanup $cleanupCode is logged as unclassified with its Win32 code ($($run.Order))"
        Assert (-not $run.Text.Contains($secret)) "The password is not logged for cleanup $cleanupCode"
    }
    $run=Connect-WithResult 1326 0
    Assert ($run.Failure -match 'Sai tài khoản hoặc mật khẩu' -and $run.Saved -ceq 'tai-khoan-cu' -and $run.Calls -ceq 'state:KE-TOAN|logon:KE-TOAN:print') "A failed logon saves nothing and keeps the saved account ($($run.Calls))"
    $d=$run.Test[0].Data
    Assert ($run.Order -ceq 'share-request|share-smb|session-gate|logon-test' -and $d.LogonCode -eq 1326 -and $d.PSObject.Properties['CleanupCode'] -and $null -eq $d.CleanupCode -and $d.CleanupClass -ceq 'NOT_ATTEMPTED' -and $d.SaveCredential -eq $false -and $d.ContinueSetup -eq $false) 'A failed logon is logged with its code and no invented cleanup result'
    $d=Get-DeployPrinterLogonDecision ([pscustomobject]@{LogonCode=1326;CleanupAttempted=$true;CleanupCode=2250})
    Assert ($d.CleanupCode -eq 2250 -and $d.CleanupClass -ceq 'NO_ACTIVE_CONNECTION' -and -not $d.SaveCredential -and -not $d.ContinueSetup) 'A benign cleanup never turns a failed logon into success; a cleanup code that was reported is kept'
    $d=Get-DeployPrinterLogonDecision ([pscustomobject]@{LogonCode=0;CleanupAttempted=$false;CleanupCode=0})
    Assert (-not $d.SaveCredential -and -not $d.ContinueSetup -and -not (Get-DeployPrinterLogonDecision $null).SaveCredential) 'A missing cleanup result stops the flow'
    $originalLog=${function:Write-DeployWindowsToolsLog}
    $script:logon=0;$script:cleanup=0;$script:printers.Clear();$script:creds.Clear();$script:creds['KE-TOAN']='tai-khoan-cu';$before=$script:calls.Count
    try{
        function Write-DeployWindowsToolsLog([string]$Path,[string]$Event,$Data){if($Event -eq 'logon-test'){throw 'disk full'}}
        Throws {Connect-DeploySharedPrinter '\\KE-TOAN\Canon2900' 'print' $password '' '' $false $false $cleanupLog} 'A log that cannot be written is not swallowed' 'disk full'
    }finally{Set-Item Function:Write-DeployWindowsToolsLog $originalLog}
    Assert ($script:creds['KE-TOAN'] -ceq 'tai-khoan-cu' -and (@(Since $before) -join '|') -ceq 'state:KE-TOAN|logon:KE-TOAN:print') 'Without the record of the decision nothing is saved or connected'
    # The record of a save that already happened is secondary: Credential Manager was verified, so the save is kept
    # (no rollback is claimed), setup continues, and the missing record is shown to the user.
    $script:logon=0;$script:cleanup=0;$script:printers.Clear();$script:creds.Clear();$script:creds['KE-TOAN']='tai-khoan-cu';$before=$script:calls.Count
    if(Test-Path -LiteralPath $cleanupLog){Remove-Item -LiteralPath $cleanupLog}
    $result=$null;$failure=''
    try{
        function Write-DeployWindowsToolsLog([string]$Path,[string]$Event,$Data){if($Event -eq 'credential-saved'){throw 'disk full'};& $originalLog $Path $Event $Data}
        try{$result=Connect-DeploySharedPrinter '\\KE-TOAN\Canon2900' 'print' $password '' '' $false $false $cleanupLog}catch{$failure=$_.Exception.GetBaseException().Message}
    }finally{Set-Item Function:Write-DeployWindowsToolsLog $originalLog}
    Assert (-not $failure -and $result.Kind -ceq 'Attention') "A failed credential-saved record does not abort setup but is reported as Attention ($failure)"
    Assert ($result.Message -match 'nhật ký' -and $result.Message -match 'disk full' -and $result.Message -match 'không hoàn tác' -and $result.Message -match 'Đã kết nối') 'The message says the record is missing, why, that the save was kept and that the printer was connected'
    Assert ($script:creds['KE-TOAN'] -ceq 'print' -and (@(Since $before) -join '|') -ceq 'state:KE-TOAN|logon:KE-TOAN:print|save:KE-TOAN:print|remote:KE-TOAN|connect:\\KE-TOAN\Canon2900') 'The verified credential stays and the printer connects'
    Assert (-not $result.Message.Contains($secret) -and -not [IO.File]::ReadAllText($cleanupLog).Contains($secret)) 'The password is in neither the message nor the log'
    # Same missing record, but Add-Printer then fails: the final error must carry both the connect failure and the record warning.
    $script:logon=0;$script:cleanup=0;$script:printers.Clear();$script:creds.Clear();$script:creds['KE-TOAN']='tai-khoan-cu';$before=$script:calls.Count
    $script:connectFailure=[Exception]::new('Add-Printer failed',[ComponentModel.Win32Exception]::new(1003))
    if(Test-Path -LiteralPath $cleanupLog){Remove-Item -LiteralPath $cleanupLog}
    $failure=''
    try{
        function Write-DeployWindowsToolsLog([string]$Path,[string]$Event,$Data){if($Event -eq 'credential-saved'){throw 'disk full'};& $originalLog $Path $Event $Data}
        try{[void](Connect-DeploySharedPrinter '\\KE-TOAN\Canon2900' 'print' $password '' '' $false $false $cleanupLog)}catch{$failure=$_.Exception.GetBaseException().Message}
    }finally{Set-Item Function:Write-DeployWindowsToolsLog $originalLog;$script:connectFailure=$null}
    Assert ($failure -match '0x000003eb' -and $failure -match 'Đã lưu mật khẩu|đã lưu mật khẩu') 'A connect failure after a verified save still shows the connect error and the saved password'
    Assert ($failure -match 'nhật ký' -and $failure -match 'disk full' -and $failure -match 'không hoàn tác') "The same final error warns that the record could not be written and that nothing was rolled back ($failure)"
    Assert ($script:creds['KE-TOAN'] -ceq 'print') 'The verified credential is not rolled back when the connect fails'
    Assert (-not $failure.Contains($secret) -and -not [IO.File]::ReadAllText($cleanupLog).Contains($secret)) 'The password is in neither the final error nor the log'
    $script:cleanup=0;$script:trackRemote=$false;$script:printers.Clear();$script:creds.Clear()

    # ---------- B2-04 interactive-user guard (real guard, mocked Explorer owner and WTS session user) ----------
    # When the guard fails, nothing the flow could change on this computer may happen: no logon test, credential save, server query, driver staging, printer connection, default or test page.
    $mockConnectGuard=${function:Assert-DeployConnectUser}
    $mySid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value;$otherSid='S-1-5-21-1-2-3-4444'
    $script:explorerFails=$false;$script:explorerSid=$mySid;$script:wtsThrows=$false;$script:wtsAsked=0
    $script:wtsUser=[pscustomobject]@{Status='NoUser';SessionId=0;ConnectState=-1;Account='';Sid='';Win32Error=0;Detail='mock'}
    function Get-DeployDesktopUserSid {if($script:explorerFails){throw 'Access denied (mock Explorer owner)'};$script:explorerSid}
    function Get-DeployWtsSessionUser([int]$SessionId){$script:wtsAsked++;if($script:wtsThrows){throw 'WTS call failed (mock)'};$script:wtsUser}
    $guardLog=Join-Path $temp 'guard.jsonl'
    function Start-GuardCase([string]$Explorer,[string]$Status='NoUser',[string]$Sid='') {
        $script:explorerFails=($Explorer -ceq 'throws');$script:explorerSid=$(if($Explorer -ceq 'empty'){''}elseif($Explorer -ceq 'other'){$otherSid}else{$mySid})
        $script:wtsThrows=($Status -ceq 'throws');$script:wtsAsked=0
        $script:wtsUser=[pscustomobject]@{Status=$Status;SessionId=0;ConnectState=0;Account='PC\wts';Sid=$Sid;Win32Error=0;Detail=''}
        $script:logon=0;$script:cleanup=0;$script:connectFailure=$null;$script:remoteDriver='Canon LBP2900; Series'
        $script:printers.Clear();$script:creds.Clear();$script:creds['KE-TOAN']='tai-khoan-cu';$script:calls.Clear();$script:drivers.Remove('Canon LBP2900; Series')
        if(Test-Path -LiteralPath $guardLog){Remove-Item -LiteralPath $guardLog}
    }
    # Every side effect of the full flow would show up here: staging, driver, logon test, save, server query, connect, defaults, test page.
    function Invoke-GuardedPrinter {
        $text='';$result=$null
        try{$result=Connect-DeploySharedPrinter '\\KE-TOAN\Canon2900' 'print' $password 'Canon LBP2900; Series' $infPath $true $true $guardLog}catch{$text=$_.Exception.GetBaseException().Message}
        [pscustomobject]@{Result=$result;Failure=$text;Calls=(@($script:calls) -join '|')}
    }
    Set-Item Function:Assert-DeployConnectUser $realConnectGuard
    try{
        Start-GuardCase 'ok'
        $run=Invoke-GuardedPrinter
        Assert (-not $run.Failure -and $run.Result.Kind -eq 'Success' -and $script:wtsAsked -eq 0 -and $run.Calls -match 'logon:KE-TOAN:print\|save:KE-TOAN:print' -and $run.Calls -match 'connect:\\\\KE-TOAN\\Canon2900') "AC01: Explorer owner equals this account: the printer flow runs and WTS is not consulted ($($run.Failure))"
        Start-GuardCase 'throws' 'Ok' $mySid
        $run=Invoke-GuardedPrinter
        Assert (-not $run.Failure -and $run.Result.Kind -eq 'Success' -and $script:wtsAsked -eq 1 -and $script:creds['KE-TOAN'] -ceq 'print') "AC02: Explorer throws, WTS names this account: the printer flow runs ($($run.Failure))"
        Start-GuardCase 'empty' 'Ok' $mySid
        $run=Invoke-GuardedPrinter
        Assert (-not $run.Failure -and $run.Result.Kind -eq 'Success' -and $script:wtsAsked -eq 1) "AC02: Explorer has no readable owner, WTS names this account: the printer flow runs ($($run.Failure))"

        $cases=@(
            @('Explorer owner is another user','other','NoUser','','không có tác dụng'),
            @('Explorer throws, WTS names another user','throws','Ok',$otherSid,'không có tác dụng'),
            @('Explorer empty, WTS names another user','empty','Ok',$otherSid,'không có tác dụng'),
            @('Explorer throws, WTS user name or domain unavailable','throws','NoUser','','Không xác định được'),
            @('Explorer empty, WTS session disconnected','empty','NotActive','','Không xác định được'),
            @('Explorer throws, WTS session invalid','throws','InvalidSession','','Không xác định được'),
            @('Explorer empty, SID translation failed','empty','TranslateFailed','','Không xác định được'),
            @('Explorer throws, WTS API failed','throws','ApiFailed','','Không xác định được'),
            @('Explorer empty, the WTS call throws','empty','throws','','Không xác định được'),
            @('Explorer throws, WTS Ok without a SID','throws','Ok','','Không xác định được'),
            @('Explorer empty, WTS Ok with a malformed SID','empty','Ok','S-1-5','Không xác định được')
        )
        foreach($case in $cases){
            Start-GuardCase $case[1] $case[2] $case[3]
            $run=Invoke-GuardedPrinter
            Assert ($run.Failure -match $case[4] -and -not $run.Result) ($case[0]+': the shared-printer flow is refused ('+$run.Failure+')')
            Assert ($run.Calls -ceq '') ($case[0]+': no logon test, credential save, server query, driver staging, printer connection, default or test page ('+$run.Calls+')')
            Assert ($script:creds['KE-TOAN'] -ceq 'tai-khoan-cu' -and $script:printers.Count -eq 0 -and $script:drivers -notcontains 'Canon LBP2900; Series') ($case[0]+': the saved credential is unchanged and no printer or driver was added')
            Assert (-not (Test-Path -LiteralPath $guardLog)) ($case[0]+': the flow wrote nothing to its log, so no request or decision was recorded')
        }
        # Same refusal, without a typed password (the saved one would otherwise be used): still nothing happens.
        Start-GuardCase 'throws' 'NoUser'
        Throws {Connect-DeploySharedPrinter '\\KE-TOAN\Canon2900' '' (New-Object Security.SecureString) '' '' $true $true $guardLog} 'The saved password is not used either when the interactive user is unknown' 'Không xác định được'
        Assert ($script:calls.Count -eq 0 -and -not (Test-Path -LiteralPath $guardLog)) 'No server query, connection or log entry follows that refusal'
    }finally{Set-Item Function:Assert-DeployConnectUser $mockConnectGuard;$script:calls.Clear();$script:printers.Clear();$script:creds.Clear()}

    # ---------- RPC compatibility ----------
    $view=Get-DeployPrinterRpcView
    Assert ($view.CanEnable -and -not $view.CanUndo -and $view.Text -match 'RPC over TCP') 'Windows 11 22H2+ without the setting can enable the mode'
    $script:spoolerRestarts=0
    $r=Set-DeployPrinterRpcCompatibility $true $log
    Assert ($r.Kind -eq 'Success' -and $script:rpc.Present -and $script:rpc.Value -eq 1 -and (Test-Path -LiteralPath $script:rpcBackup) -and $script:spoolerRestarts -eq 1 -and $r.Message -match 'không tắt|Không thay đổi bảo mật') 'Enabling backs up, writes RpcUseNamedPipeProtocol=1 and restarts the spooler'
    $saved=[IO.File]::ReadAllText($script:rpcBackup) | ConvertFrom-Json
    Assert ($saved.Present -eq $false) 'The backup records that the value did not exist'
    $view=Get-DeployPrinterRpcView
    Assert ($view.Enabled -and -not $view.CanEnable -and $view.CanUndo -and $view.Text -match 'app đã bật') 'The window shows the mode as enabled by the app'
    $r=Set-DeployPrinterRpcCompatibility $true $log
    Assert ($r.Kind -eq 'Info' -and $script:spoolerRestarts -eq 1) 'Enabling twice changes nothing'
    $r=Set-DeployPrinterRpcCompatibility $false $log
    Assert ($r.Kind -eq 'Success' -and -not $script:rpc.Present -and -not (Test-Path -LiteralPath $script:rpcBackup) -and $script:spoolerRestarts -eq 2) 'Undo removes the value the app added and the backup'
    $r=Set-DeployPrinterRpcCompatibility $false $log
    Assert ($r.Kind -eq 'Info' -and $r.Message -match 'Chưa có bản sao lưu') 'Undo without the app backup leaves policy settings alone'
    $script:rpc=[pscustomobject]@{Present=$true;Value=0;Kind='DWord'}
    [void](Set-DeployPrinterRpcCompatibility $true $log);[void](Set-DeployPrinterRpcCompatibility $false $log)
    Assert ($script:rpc.Present -and $script:rpc.Value -eq 0) 'An earlier explicit value is restored by undo'
    $script:rpc=[pscustomobject]@{Present=$true;Value='1';Kind='String'}
    Throws {Set-DeployPrinterRpcCompatibility $true $log} 'A value of another type is not overwritten' 'DWORD'
    $script:rpc=[pscustomobject]@{Present=$false;Value=$null;Kind=''};$script:build=19045;$before=$script:calls.Count
    $r=Set-DeployPrinterRpcCompatibility $true $log
    Assert ($r.Kind -eq 'Info' -and (Since $before).Count -eq 0 -and -not (Get-DeployPrinterRpcView).CanEnable) 'Windows 10 already uses named pipes; nothing is written'
    $script:build=22631;$script:spoolerFail=$true
    $r=Set-DeployPrinterRpcCompatibility $true $log
    Assert ($r.Kind -eq 'Attention' -and $r.Message -match 'khởi động lại máy') 'A spooler that cannot restart is reported'
    $script:spoolerFail=$false;[void](Set-DeployPrinterRpcCompatibility $false $log)
    $script:admin=$false
    Throws {Set-DeployPrinterRpcCompatibility $true $log} 'Changing RPC requires Administrator' 'Administrator'
    $script:admin=$true
    $source=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'PrinterConnect.Core.ps1'))
    Assert ([regex]::Matches($source,'\.SetValue\(').Count -eq 1 -and $source -match 'SetValue\(\$script:DeployPrinterRpcValue' -and $source -notmatch 'AllowInsecureGuestAuth' -and $source -notmatch 'LimitBlankPasswordUse') 'The only registry value the module writes is RpcUseNamedPipeProtocol; no protection is switched off'

    # ---------- Diagnosis ----------
    [void]$script:printers.Add([pscustomobject]@{Name='Photocopy tầng 2';PortName='IP_192.168.1.50';DriverName='TOSHIBA e-STUDIO2010AC PCL6';Type='Local'})
    $script:tcp=@{'192.168.1.50:9100'=$true;'192.168.1.50:80'=$true}
    $d=Format-DeployPrinterDiagnosis (Get-DeployIpPrinterDiagnosis '192.168.1.50' '')
    Assert ($d.Kind -eq 'Success' -and $d.Message -match '✓ Cổng in 9100 mở' -and $d.Message -match 'http://192.168.1.50' -and $d.Message -match 'Photocopy tầng 2') 'IP diagnosis shows the open print port, web page and existing queue'
    $script:tcp=@{};$script:ping=$false
    $d=Format-DeployPrinterDiagnosis (Get-DeployIpPrinterDiagnosis '192.168.1.80' 9100)
    Assert ($d.Kind -eq 'Error' -and $d.Message -match '✗ Chưa kết nối được cổng 9100' -and $d.Message -match '– Máy in 192.168.1.80 không trả lời ping') 'A closed print port is a failure; no ping is only information'
    $script:trackRemote=$true
    $script:tcp=@{'KE-TOAN:445'=$true;'KE-TOAN:135'=$true};$script:ping=$true;$script:creds.Clear();$script:drivers.Remove('Canon LBP2900; Series');$before=$script:calls.Count
    $d=Format-DeployPrinterDiagnosis (Get-DeploySharePrinterDiagnosis '\\KE-TOAN\Canon2900')
    Assert ($d.Kind -eq 'Success' -and $d.Message -match '– Nhập mật khẩu' -and $d.Message -match 'không dùng Guest' -and $d.Message -notmatch '!' -and (Since $before).Count -eq 0) 'A first check without a password is not a warning when the network is fine, and the server is not queried'
    $empty=New-Object Security.SecureString
    $d=Format-DeployPrinterDiagnosis (Get-DeploySharePrinterDiagnosis '\\KE-TOAN\Canon2900' 'print' $password)
    $steps=@(Since $before)
    Assert ($d.Message -match '✓ Đăng nhập KE-TOAN bằng print thành công \(chưa lưu' -and $d.Message -match '✓ Máy chủ dùng driver: Canon LBP2900; Series' -and $d.Message -match '! Máy này chưa có driver Canon LBP2900; Series' -and $d.Message -match '0x000003eb') 'A typed password is tried and the server driver is compared with this computer'
    Assert (($steps -join '|') -ceq 'state:KE-TOAN|open:KE-TOAN:print|remote:KE-TOAN|close:KE-TOAN' -and $script:creds.Count -eq 0) "The check opens a session, reads the driver, closes the session and saves nothing ($($steps -join '|'))"
    $script:sessionCode=1326;$before=$script:calls.Count
    $d=Format-DeployPrinterDiagnosis (Get-DeploySharePrinterDiagnosis '\\KE-TOAN\Canon2900' 'print' $password)
    Assert ($d.Kind -eq 'Error' -and $d.Message -match '✗ Sai tài khoản hoặc mật khẩu' -and @(Since $before | Where-Object {$_ -like 'remote:*' -or $_ -like 'close:*'}).Count -eq 0) 'A wrong typed password is a failure; the server is not queried further'
    $script:sessionCode=0;$script:remoteDriver=''
    $d=Format-DeployPrinterDiagnosis (Get-DeploySharePrinterDiagnosis '\\KE-TOAN\Canon2900' 'print' $password)
    Assert ($d.Kind -eq 'Attention' -and $d.Message -match '! Đọc được danh sách máy in của KE-TOAN nhưng không có máy in chia sẻ tên Canon2900') 'A share name the server does not have is reported'
    $script:remoteFail='The RPC server is unavailable';$before=$script:calls.Count
    $d=Format-DeployPrinterDiagnosis (Get-DeploySharePrinterDiagnosis '\\KE-TOAN\Canon2900' 'print' $password)
    Assert ($d.Message -match '! Chưa đọc được máy in trên KE-TOAN: .*The RPC server is unavailable' -and $d.Message -match 'Chưa kết luận được máy in Canon2900 có tồn tại' -and $d.Message -notmatch 'không có máy in chia sẻ tên' -and @(Since $before | Where-Object {$_ -like 'close:*'}).Count -eq 1) 'B04-AC02 a failed read is not reported as a missing share and still closes the session'
    $script:remoteFail='';$script:remoteDriver='Canon LBP2900; Series';[void]$script:drivers.Add('Canon LBP2900; Series')
    $d=Format-DeployPrinterDiagnosis (Get-DeploySharePrinterDiagnosis '\\KE-TOAN\Canon2900' 'print' $empty)
    Assert ($d.Kind -eq 'Success' -and $d.Message -match '– Nhập mật khẩu') 'An empty password box is treated as no password'
    $script:creds['KE-TOAN']='print';$before=$script:calls.Count
    $d=Format-DeployPrinterDiagnosis (Get-DeploySharePrinterDiagnosis '\\KE-TOAN\Canon2900')
    Assert ($d.Kind -eq 'Success' -and $d.Message -match '✓ Đã lưu mật khẩu' -and $d.Message -match '✓ Máy này đã có driver cùng tên' -and @(Since $before | Where-Object {$_ -like 'open:*'}).Count -eq 0) 'A saved password is used without opening a session'
    $script:tcp=@{'KE-TOAN:445'=$true};$script:creds.Clear()
    $d=Format-DeployPrinterDiagnosis (Get-DeploySharePrinterDiagnosis '\\KE-TOAN\Canon2900')
    Assert ($d.Kind -eq 'Attention' -and $d.Message -match '! Cổng 135' -and $d.Message -match '! Cách kết nối máy chủ in') 'Closed RPC on Windows 11 22H2+ points to the RPC mode'
    $script:tcp=@{};$before=$script:calls.Count
    $d=Format-DeployPrinterDiagnosis (Get-DeploySharePrinterDiagnosis '\\KE-TOAN\Canon2900' 'print' $password)
    Assert ($d.Kind -eq 'Error' -and $d.Message -match '✗ Không vào được cổng 445' -and $d.Message -match 'Chưa thử mật khẩu' -and (Since $before).Count -eq 0) 'An unreachable server is a failure; no logon or driver query is tried'
    $script:tcp=@{'KE-TOAN:445'=$true;'KE-TOAN:135'=$true}
    $r=Invoke-DeployPrinterConnectAction 'Diagnose' @{Mode='Share';Path='\\KE-TOAN\Canon2900';Account='print';Password=$password} $log
    Assert ($r.Kind -eq 'Success' -and $r.Message -match 'Đăng nhập KE-TOAN bằng print') 'The worker passes the typed account and password to the share check'
    $r=Invoke-DeployPrinterConnectAction 'Diagnose' @{Mode='Ip';Address='192.168.1.80';Port=9100} $log
    Assert ($r.Kind -eq 'Error' -and $r.Log -eq $log) 'The worker routes diagnosis by mode'
    $r=Invoke-DeployPrinterConnectAction 'Scan' @{Folder=$kho} $log
    Assert ($r.Kind -eq 'Success' -and @($r.Packages).Count -eq 3) 'The worker scans a driver folder'
    $r=Invoke-DeployPrinterConnectAction 'Inspect' $null $log
    Assert (@($r.Drivers) -contains 'Microsoft Print To PDF' -and $r.Rpc.Build -eq 22631) 'Inspect returns installed drivers and the RPC state'

    # ---------- B04 Shared printer: UNC, authentication, diagnosis (failure-injection) ----------
    $b04Log=Join-Path $temp 'b04.jsonl'
    function Reset-B04 {
        $script:tcp=@{'KE-TOAN:445'=$true;'KE-TOAN:135'=$true};$script:ping=$true;$script:pings=0
        $script:logon=0;$script:cleanup=0;$script:sessionCode=0;$script:closeCode=0;$script:closeThrows=''
        $script:remoteFail='';$script:remoteList=$null;$script:remoteDriver='Canon LBP2900; Series';$script:remotePrinterName='Canon2900'
        $script:connectFailure=$null;$script:connectNoop=$false;$script:trackRemote=$true
        $script:logonPreExisting=$false;$script:logonOwnership=0;$script:sessionState='Absent';$script:sessionStateCode=0
        $script:printers.Clear();$script:creds.Clear();$script:creds['KE-TOAN']='tai-khoan-cu';$script:calls.Clear()
        while($script:drivers -contains 'Canon LBP2900; Series'){$script:drivers.Remove('Canon LBP2900; Series')}
        if(Test-Path -LiteralPath $b04Log){Remove-Item -LiteralPath $b04Log}
    }
    function Apply-B04([string]$Path='\\KE-TOAN\Canon2900',[string]$User='print',$Pass=$password,[string]$Model='',[string]$Inf=''){
        $result=$null;$failure=''
        try{$result=Connect-DeploySharedPrinter $Path $User $Pass $Model $Inf $false $false $b04Log}catch{$failure=$_.Exception.GetBaseException().Message}
        $text=if(Test-Path -LiteralPath $b04Log){[IO.File]::ReadAllText($b04Log)}else{''}
        $events=@($text -split "`n" | Where-Object {$_.Trim()} | ForEach-Object {$_ | ConvertFrom-Json})
        [pscustomobject]@{Result=$result;Failure=$failure;Calls=(@($script:calls) -join '|');Saved=$script:creds['KE-TOAN'];Events=$events;Order=(@($events | ForEach-Object {$_.Event}) -join '|');Log=$text}
    }
    function Diagnose-B04([string]$User='print',$Pass=$password){Format-DeployPrinterDiagnosis (Get-DeploySharePrinterDiagnosis '\\KE-TOAN\Canon2900' $User $Pass)}
    $forbidden='^(logon|save|remote|open|pnputil|driver|connect|defaults|testpage):'

    # AC01 UNC preflight
    foreach($bad in '\\KE-TOAN','KE-TOAN\Canon2900','\\KE-TOAN\Canon2900\sub','\\KE-TOAN\IPC$','\\KE-TOAN\print$','\\KE-TOAN\ADMIN$','\\KE-TOAN\C$','\\KE:TOAN\Canon','\\KE-TOAN\..'){
        Reset-B04
        $run=Apply-B04 $bad
        Assert ($run.Failure -and $run.Calls -ceq '' -and $run.Saved -ceq 'tai-khoan-cu' -and -not $run.Log -and $script:pings -eq 0) "B04-AC01 Apply refuses $bad before any network, credential, driver or connect step ($($run.Failure)) [$($run.Calls)]"
        $failed=$false;try{[void](Get-DeploySharePrinterDiagnosis $bad 'print' $password)}catch{$failed=$true}
        Assert ($failed -and $script:pings -eq 0 -and $script:calls.Count -eq 0) "B04-AC01 Diagnose refuses $bad before ping, SMB or logon"
    }
    Assert ((ConvertFrom-DeployPrinterShare '\\KE-TOAN\Ke$toan').Share -ceq 'Ke$toan') 'B04-AC01 a hidden printer share that is not a system share is accepted'

    # AC02 diagnosis semantics
    Reset-B04;$script:ping=$false
    $d=Diagnose-B04
    Assert ($d.Message -match '– Máy chủ KE-TOAN không trả lời ping \(chưa kết luận máy chủ tắt' -and $d.Message -match '✓ Đăng nhập KE-TOAN' -and ($script:calls -join '|') -ceq 'state:KE-TOAN|open:KE-TOAN:print|remote:KE-TOAN|close:KE-TOAN') "B04-AC02 no ping is information only; SMB open still allows the logon and query ($($script:calls -join '|'))"
    Assert ($d.Message -match 'chưa chứng tỏ máy in chia sẻ tồn tại' -and $d.Message -match 'chưa chứng tỏ dịch vụ in RPC hoạt động đầy đủ') 'B04-AC02 open 445 / 135 are not taken as proof of the share or of RPC printing'
    Reset-B04;$script:tcp=@{'KE-TOAN:135'=$true};$script:creds['KE-TOAN']='print'
    $d=Diagnose-B04 '' $null
    Assert ($d.Kind -eq 'Error' -and $d.Message -match '✗ Không vào được cổng 445' -and $d.Message -match 'Chưa đọc máy chủ vì không vào được cổng 445' -and $script:calls.Count -eq 0) 'B04-AC02 SMB closed: the saved account is not used to query the server'
    Reset-B04;$script:tcp=@{'KE-TOAN:445'=$true}
    $d=Diagnose-B04
    Assert ($d.Message -match '! Cổng 135' -and $d.Message -match '✓ Máy chủ dùng driver: Canon LBP2900; Series') 'B04-AC02 RPC 135 closed is reported on its own; the query result stays separate'
    Reset-B04;$script:remoteFail=[Exception]::new('Get-Printer failed',[ComponentModel.Win32Exception]::new(1722))
    $d=Diagnose-B04
    Assert ($d.Message -match '! Chưa đọc được máy in trên KE-TOAN \(0x000006ba\): lỗi RPC' -and $d.Message -notmatch 'không có máy in chia sẻ tên') 'B04-AC02 an RPC query error (0x6ba) is not reported as a missing share'
    Reset-B04;$script:remoteFail=[Exception]::new('Get-Printer failed',[ComponentModel.Win32Exception]::new(5))
    $d=Diagnose-B04
    Assert ($d.Message -match '\(0x00000005\): tài khoản chưa có quyền' -and $d.Message -notmatch 'không có máy in chia sẻ tên') 'B04-AC02 an access error on the query is reported as permissions'
    Reset-B04;$script:remoteList=@([pscustomobject]@{Name='A';ShareName='Canon2900';DriverName='D1'},[pscustomobject]@{Name='B';ShareName='Canon2900';DriverName='D2'})
    $info=Get-DeployRemotePrinterInfo 'KE-TOAN' 'Canon2900'
    Assert ($info.Status -ceq 'Failed' -and $info.Kind -ceq 'Query' -and -not $info.Driver) 'B04-AC05 two matching printers with different drivers are not resolved to one of them'
    $script:remoteList=@([pscustomobject]@{Name='Canon2900';ShareName='Khac';DriverName='D9'},[pscustomobject]@{Name='May in tang 2';ShareName='Canon2900';DriverName='D1'})
    $info=Get-DeployRemotePrinterInfo 'KE-TOAN' 'Canon2900'
    Assert ($info.Status -ceq 'Found' -and $info.Driver -ceq 'D1' -and $info.Name -ceq 'May in tang 2') 'B04-AC05 the share name wins over a printer that only has the same display name'

    # AC03 authentication safety
    Reset-B04
    $run=Apply-B04 -User 'Guest'
    Assert ($run.Failure -match 'Guest' -and $run.Calls -ceq '' -and $run.Saved -ceq 'tai-khoan-cu') "B04-AC03 the Guest account is refused before the logon ($($run.Calls))"
    $run=Apply-B04 -User 'KE-TOAN\guest'
    Assert ($run.Failure -match 'Guest' -and $run.Calls -ceq '') 'B04-AC03 a domain-qualified Guest is refused too'
    $run=Apply-B04 -User ''
    Assert ($run.Failure -match 'Nhập tài khoản' -and $run.Calls -ceq '' -and -not $run.Log) 'B04-AC03 a password without an account is refused before anything is logged or tried'
    Reset-B04;$script:creds.Clear()
    $run=Apply-B04 -User '' -Pass (New-Object Security.SecureString)
    Assert ($run.Failure -match 'Guest' -and $run.Calls -ceq 'state:KE-TOAN' -and $script:creds.Count -eq 0) 'B04-AC03 blank password with nothing saved: no credential write, no connect'
    Reset-B04
    $d=Diagnose-B04 ''
    Assert ($d.Kind -eq 'Error' -and $d.Message -match 'Nhập tài khoản' -and $d.Message -match 'Chưa thử đăng nhập' -and $script:calls.Count -eq 0) 'B04-AC03 Diagnose with a password but no account does not log on as the current user'
    $d=Diagnose-B04 'guest'
    Assert ($d.Message -match 'Guest' -and $script:calls.Count -eq 0) 'B04-AC03 Diagnose refuses Guest'
    $d=Diagnose-B04
    Assert ($script:creds['KE-TOAN'] -ceq 'tai-khoan-cu' -and @($script:calls | Where-Object {$_ -like 'save:*'}).Count -eq 0) 'B04-AC03 Diagnose saves no credential'
    Reset-B04;$script:logon=1326
    $run=Apply-B04
    Assert ($run.Calls -ceq 'state:KE-TOAN|logon:KE-TOAN:print' -and $run.Saved -ceq 'tai-khoan-cu') 'B04-AC03 a wrong password reaches neither the credential write nor Add-Printer'

    # AC04 session cleanup (Diagnose)
    foreach($pair in @(@(0,'– Đã đóng phiên kiểm tra'),@(2250,'– Phiên kiểm tra tới KE-TOAN không còn mở'),@(2401,'! Kết nối tới KE-TOAN vẫn đang được dùng'),@(2404,'! Kết nối tới KE-TOAN vẫn đang được dùng'),@(5,'✗ Windows không đóng được phiên kiểm tra'),@(1205,'✗ Windows không đóng được phiên kiểm tra'))){
        Reset-B04;$script:closeCode=$pair[0]
        $d=Diagnose-B04
        Assert ($d.Message -match [regex]::Escape($pair[1]) -and ($script:calls -join '|') -ceq 'state:KE-TOAN|open:KE-TOAN:print|remote:KE-TOAN|close:KE-TOAN') "B04-AC04 close code $($pair[0]) is classified and shown ($($d.Message))"
        if($pair[0] -in 5,1205){Assert ($d.Kind -eq 'Error') "B04-AC04 close code $($pair[0]) is a failure"}
    }
    Reset-B04;$script:closeThrows='native failure (mock)'
    $d=Diagnose-B04
    Assert ($d.Kind -eq 'Error' -and $d.Message -match '✗ Lỗi khi đóng phiên kiểm tra tới KE-TOAN: native failure') 'B04-AC04 an exception while closing is kept, not swallowed'
    Reset-B04;$script:remoteFail='boom';$script:closeCode=2401
    $d=Diagnose-B04
    Assert ($d.Message -match 'boom' -and $d.Message -match 'vẫn đang được dùng' -and @($script:calls | Where-Object {$_ -like 'close:*'}).Count -eq 1) 'B04-AC04 a failed query still closes the session and keeps both results'
    Reset-B04;$script:sessionCode=1219
    $d=Diagnose-B04
    Assert (@($script:calls | Where-Object {$_ -like 'close:*' -or $_ -like 'remote:*'}).Count -eq 0 -and $d.Message -match '1219') 'B04-AC04 a session that did not open is not closed or used'
    $r=Invoke-DeployPrinterConnectAction 'Diagnose' @{Mode='Share';Path='\\KE-TOAN\Canon2900';Account='print';Password=$password} $b04Log
    Assert (-not [IO.File]::ReadAllText($b04Log).Contains($secret)) 'B04-AC09 the diagnosis log holds no password'

    # ---------- B04 R1-01 / R1-02 / R1-03 (Architect review round 1) ----------
    # B04-F1-AC03/AC04 Diagnose: a Present IPC$ session is queried as it is; no logon, no close, however often it is checked.
    Reset-B04;$script:sessionState='Present'
    foreach($round in 1,2,3){
        $script:calls.Clear()
        $d=Diagnose-B04
        Assert (($script:calls -join '|') -ceq 'state:KE-TOAN|remote:KE-TOAN') "B04-F1-AC04 round ${round}: a Present session gets no logon and no close ($($script:calls -join '|'))"
    }
    Assert ($d.Message -match 'PRE_EXISTING / VALIDATION_SKIPPED' -and $d.Message -match 'chưa được kiểm tra' -and $d.Message -match 'không được lưu' -and $d.Message -notmatch 'Đăng nhập KE-TOAN bằng print thành công' -and $d.Message -match '✓ Máy chủ dùng driver' -and $d.Kind -eq 'Attention' -and $script:creds['KE-TOAN'] -ceq 'tai-khoan-cu') "B04-F1-AC03 Present: the typed password is reported as not tested and not saved ($($d.Message))"
    # B04-F1-AC03 Diagnose: an unknown state fails closed, with its code, before the remote query.
    Reset-B04;$script:sessionState='Unknown';$script:sessionStateCode=2138
    $d=Diagnose-B04
    Assert (($script:calls -join '|') -ceq 'state:KE-TOAN' -and $d.Message -match 'OWNERSHIP_UNKNOWN / VALIDATION_SKIPPED' -and $d.Message -match 'mã 2138' -and $d.Kind -eq 'Error') "B04-F1-AC03 Unknown: no logon, no remote query, no close; the pre-check code is shown ($($script:calls -join '|'))"
    Reset-B04;$script:sessionState='Throw'
    $d=Diagnose-B04
    Assert (($script:calls -join '|') -ceq 'state:KE-TOAN' -and $d.Message -match 'OWNERSHIP_UNKNOWN' -and $d.Message -match 'mã 2138' -and $d.Kind -eq 'Error') 'B04-F1-AC03 a failing pre-check is an unknown state and fails closed'
    $r=Invoke-DeployPrinterConnectAction 'Diagnose' @{Mode='Share';Path='\\KE-TOAN\Canon2900';Account='print';Password=$password} $b04Log
    Assert (-not [IO.File]::ReadAllText($b04Log).Contains($secret) -and -not $r.Message.Contains($secret)) 'B04-F1-AC03 the skipped check puts no password in the log or the message'
    # B04-F1-AC03: Diagnose with the saved password queries a Present or Absent session and fails closed on an Unknown one.
    foreach($state in 'Present','Absent'){
        Reset-B04;$script:sessionState=$state;$script:creds['KE-TOAN']='print'
        $d=Diagnose-B04 '' $null
        Assert (($script:calls -join '|') -ceq 'state:KE-TOAN|remote:KE-TOAN' -and $d.Message -match '✓ Máy chủ dùng driver' -and $d.Message -notmatch 'OWNERSHIP_UNKNOWN' -and $script:creds['KE-TOAN'] -ceq 'print') "B04-F1-AC03 saved password, ${state}: queried without a logon or a close ($($script:calls -join '|'))"
    }
    foreach($state in 'Unknown','Throw'){
        Reset-B04;$script:sessionState=$state;$script:sessionStateCode=2138;$script:creds['KE-TOAN']='print'
        $d=Diagnose-B04 '' $null
        Assert (($script:calls -join '|') -ceq 'state:KE-TOAN' -and $d.Kind -eq 'Error' -and $d.Message -match 'OWNERSHIP_UNKNOWN / VALIDATION_SKIPPED' -and $d.Message -match 'mã 2138' -and $d.Message -notmatch 'Máy chủ dùng driver' -and $script:creds['KE-TOAN'] -ceq 'print') "B04-F1-AC03 saved password, ${state}: no logon, no remote query, the saved password is kept ($($script:calls -join '|'))"
    }
    # Case D: IPC$ absent but another share of the same server is connected with other credentials.
    Reset-B04;$script:sessionCode=1219
    $d=Diagnose-B04
    Assert (($script:calls -join '|') -ceq 'state:KE-TOAN|open:KE-TOAN:print' -and $d.Message -match 'Xung đột tài khoản' -and $d.Message -match '1219' -and $d.Message -notmatch 'Sai tài khoản|Kiểm tra lại mật khẩu') "B04-F1 Case D Diagnose reports a same-server credential conflict, not a wrong password ($($d.Message))"
    Reset-B04;$script:sessionState='Absent';$script:closeCode=2401
    $d=Diagnose-B04
    Assert (($script:calls -join '|') -ceq 'state:KE-TOAN|open:KE-TOAN:print|remote:KE-TOAN|close:KE-TOAN' -and $d.Message -match 'vẫn đang được dùng' -and $d.Message -match 'không ép ngắt') 'B04-R1-01 no prior session: the app closes its own session, non-forced, and 2401 stays a non-forced outcome'
    # B04-F1 Apply: a skipped logon never saves and never continues.
    $pre=Get-DeployPrinterLogonDecision ([pscustomobject]@{LogonAttempted=$false;LogonCode=-1;CleanupAttempted=$false;CleanupCode=0;PreExisting=$true;OwnershipCode=0})
    Assert ($pre.CleanupClass -ceq 'VALIDATION_SKIPPED/PRE_EXISTING' -and -not $pre.SaveCredential -and -not $pre.ContinueSetup -and -not $pre.LogonAttempted -and $null -eq $pre.LogonCode -and $null -eq $pre.CleanupCode) 'B04-F1-AC03 a Present session stops before the credential write'
    $unk=Get-DeployPrinterLogonDecision ([pscustomobject]@{LogonAttempted=$false;LogonCode=-1;CleanupAttempted=$false;CleanupCode=0;PreExisting=$false;OwnershipCode=2138})
    Assert ($unk.CleanupClass -ceq 'VALIDATION_SKIPPED/OWNERSHIP_UNKNOWN' -and $unk.OwnershipCode -eq 2138 -and -not $unk.SaveCredential -and -not $unk.ContinueSetup) 'B04-F1-AC03 an unknown state stops before the credential write and keeps its code'
    $legacy=Get-DeployPrinterLogonDecision ([pscustomobject]@{LogonCode=0;CleanupAttempted=$true;CleanupCode=0})
    Assert ($legacy.CleanupClass -ceq 'SUCCESS' -and $legacy.SaveCredential) 'B04-R1-01 a result without ownership fields keeps the old classification'
    # B04-F1-AC03 (Architect R1-01): the state gate comes before both credential sources.
    $noPass=New-Object Security.SecureString
    foreach($case in @(@('Present',0,'PRE_EXISTING / VALIDATION_SKIPPED'),@('Unknown',2138,'OWNERSHIP_UNKNOWN / VALIDATION_SKIPPED'),@('Throw',2138,'OWNERSHIP_UNKNOWN / VALIDATION_SKIPPED'))){
        foreach($typed in $true,$false){
            Reset-B04;$script:sessionState=$case[0];$script:sessionStateCode=$case[1];$script:creds['KE-TOAN']='print'
            $label=$case[0]+$(if($typed){' typed password'}else{' saved password'})
            foreach($round in 1,2){
                $script:calls.Clear()
                $run=if($typed){Apply-B04 -Model 'Canon LBP2900; Series' -Inf $infPath}else{Apply-B04 -User '' -Pass $noPass -Model 'Canon LBP2900; Series' -Inf $infPath}
                Assert ($run.Failure -and $run.Calls -ceq 'state:KE-TOAN' -and $run.Saved -ceq 'print' -and $script:printers.Count -eq 0 -and $script:drivers -notcontains 'Canon LBP2900; Series') "B04-F1-AC03 $label round ${round}: no logon, credential write, remote query, driver or Add-Printer ($($run.Calls)) ($($run.Failure))"
            }
            Assert ($run.Failure -match [regex]::Escape($case[2]) -and $run.Failure -match 'CHƯA được kiểm tra' -and $run.Failure -match 'Chưa cài driver, chưa thêm máy in' -and $run.Failure -match 'không tự đóng' -and $run.Failure -notmatch 'force|/delete|ép ngắt') "B04-F1-AC03 $label message states what was not done ($($run.Failure))"
            if($typed){Assert ($run.Failure -match 'vừa nhập' -and $run.Failure -match 'KHÔNG được lưu') "B04-F1-AC03 $label says the typed password is not saved"}
            else{Assert ($run.Failure -match 'Mật khẩu đã lưu cho KE-TOAN' -and $run.Failure -match 'không sửa, không xoá' -and $run.Failure -notmatch 'vừa nhập') "B04-F1-AC03 $label says the saved password is left as it is ($($run.Failure))"}
            $g=@($run.Events | Where-Object {$_.Event -eq 'session-gate'})[-1].Data
            Assert ($g.Stage -ceq 'SessionGate' -and $g.State -ceq $(if($case[0] -ceq 'Present'){'Present'}else{'Unknown'}) -and $g.Code -eq $case[1] -and $g.CredentialSource -ceq $(if($typed){'Typed'}else{'Saved'}) -and -not ($run.Order -match 'logon-test|remote-query|credential-saved') -and -not $run.Log.Contains($secret) -and -not $run.Failure.Contains($secret)) "B04-F1-AC03 $label logs the gate without the password"
            if($case[1]){Assert ($run.Failure -match 'mã 2138') "B04-F1-AC03 $label shows the pre-check code"}
        }
    }
    Reset-B04;$script:sessionState='Present'
    $run=Apply-B04
    Assert ($run.Failure -match 'đóng các ứng dụng / tệp' -and $run.Failure -match 'chỉ khi chắc chắn' -and $run.Failure -match 'công cụ thông thường của Windows') 'B04-F1 amendment A: the user is told how to retry safely'
    # Absent keeps the saved-password path: no extra logon, no credential write.
    Reset-B04;$script:creds['KE-TOAN']='print'
    $run=Apply-B04 -User '' -Pass $noPass
    Assert (-not $run.Failure -and $run.Calls -ceq 'state:KE-TOAN|remote:KE-TOAN|connect:\\KE-TOAN\Canon2900' -and $run.Saved -ceq 'print') "B04-F1-AC03 Absent: the saved password is used as before ($($run.Calls)) ($($run.Failure))"
    # The native gate still stops a session that appears between the app's check and the logon.
    Reset-B04;$script:logonPreExisting=$true
    $run=Apply-B04 -Model 'Canon LBP2900; Series' -Inf $infPath
    $t=@($run.Events | Where-Object {$_.Event -eq 'logon-test'})[0].Data
    Assert ($run.Calls -ceq 'state:KE-TOAN|logon:KE-TOAN:print' -and $run.Saved -ceq 'tai-khoan-cu' -and -not $t.LogonAttempted -and -not $t.SaveCredential -and $run.Failure -match 'PRE_EXISTING / VALIDATION_SKIPPED') "B04-F1-AC03 a skipped native logon saves nothing ($($run.Calls))"
    # Case D Apply: 1219 is a credential conflict; nothing is written and the raw code is logged.
    Reset-B04;$script:logon=1219
    $run=Apply-B04 -Model 'Canon LBP2900; Series' -Inf $infPath
    $t=@($run.Events | Where-Object {$_.Event -eq 'logon-test'})[0].Data
    Assert ($run.Calls -ceq 'state:KE-TOAN|logon:KE-TOAN:print' -and $run.Saved -ceq 'tai-khoan-cu' -and $run.Failure -match 'Xung đột tài khoản' -and $run.Failure -match '1219' -and $run.Failure -notmatch 'Sai tài khoản|Kiểm tra lại mật khẩu|không phản hồi|không có máy in' -and $t.LogonCode -eq 1219 -and $t.Stage -ceq 'Logon' -and -not $run.Log.Contains($secret)) "B04-F1 Case D Apply: 1219 stops before every side effect ($($run.Failure))"
    # B04-F1-AC04 native gate: the only place that adds and closes the test connection runs for an Absent session only.
    Initialize-DeployConnectNative
    foreach($state in 1,-2138,-5){
        $script:nativeRuns=0
        $gate=[TechMaster.LanConnectNative]::ServerLogonWhenAbsent($state,[Func[TechMaster.ServerLogonTestResult]]{$script:nativeRuns++;[TechMaster.LanConnectNative]::ToServerTestResult(0,0)})
        Assert ($script:nativeRuns -eq 0 -and -not $gate.LogonAttempted -and $gate.LogonCode -ne 0 -and -not $gate.CleanupAttempted -and $gate.PreExisting -eq ($state -eq 1) -and $gate.OwnershipCode -eq $(if($state -lt 0){-$state}else{0})) "B04-F1-AC04 state ${state}: no native add or close, and the result is not a success"
    }
    foreach($pair in @(@(0,0),@(0,2250),@(0,2401),@(0,2404),@(0,5),@(1219,0),@(1326,0))){
        $script:nativeRuns=0;$script:pair=$pair
        $gate=[TechMaster.LanConnectNative]::ServerLogonWhenAbsent(0,[Func[TechMaster.ServerLogonTestResult]]{$script:nativeRuns++;[TechMaster.LanConnectNative]::ToServerTestResult($script:pair[0],$script:pair[1])})
        Assert ($script:nativeRuns -eq 1 -and $gate.LogonAttempted -and $gate.LogonCode -eq $pair[0] -and $gate.CleanupCode -eq $pair[1] -and $gate.CleanupAttempted -eq ($pair[0] -eq 0)) "B04-F1-AC04 Absent runs the logon once and keeps both codes ($($pair[0]) / $($pair[1]))"
    }
    Assert ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'LanConnect.Native.cs')) -match 'return ServerLogonWhenAbsent\(state,') 'B04-F1-AC04 the server logon test goes through the gate'
    if([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT){
        Initialize-DeployConnectNative
        $state=[TechMaster.LanConnectNative]::ConnectionState('\\techmaster-no-such-host-b04\IPC$')
        Assert ($state -eq 0 -or $state -lt 0) "B04-R1-01 the native pre-check reports a name that is not connected as absent or unknown, never present ($state)"
    }

    # R1-02 share name decides; display-name fallback only without a share name.
    Reset-B04;$script:remoteList=@([pscustomobject]@{Name='Canon2900';ShareName='Other';DriverName='Driver-D'})
    $info=Get-DeployRemotePrinterInfo 'KE-TOAN' 'Canon2900'
    Assert ($info.Status -ceq 'NotFound' -and -not $info.Driver) 'B04-R1-02 a single row whose share name is set and different is not the requested printer'
    $script:remoteList=@([pscustomobject]@{Name='Canon2900';ShareName='';DriverName='Driver-E'})
    $info=Get-DeployRemotePrinterInfo 'KE-TOAN' 'Canon2900'
    Assert ($info.Status -ceq 'Found' -and $info.Driver -ceq 'Driver-E') 'B04-R1-02 the display name is used when the row has no share name'
    $script:remoteList=@([pscustomobject]@{Name='Canon2900';ShareName='';DriverName='D1'},[pscustomobject]@{Name='Canon2900';ShareName=$null;DriverName='D1'})
    $info=Get-DeployRemotePrinterInfo 'KE-TOAN' 'Canon2900'
    Assert ($info.Status -ceq 'Failed' -and $info.Kind -ceq 'Query' -and -not $info.Driver) 'B04-R1-02 two display-name candidates are ambiguous, even with the same driver'
    $script:remoteList=@([pscustomobject]@{Name='A';ShareName='Canon2900';DriverName='D1'},[pscustomobject]@{Name='B';ShareName='canon2900';DriverName='D1'})
    $info=Get-DeployRemotePrinterInfo 'KE-TOAN' 'Canon2900'
    Assert ($info.Status -ceq 'Failed' -and -not $info.Driver) 'B04-R1-02 two share-name candidates are ambiguous'
    Reset-B04;$script:remoteList=@([pscustomobject]@{Name='Canon2900';ShareName='Other';DriverName='Canon LBP2900; Series'})
    $run=Apply-B04 -Model 'Canon LBP2900; Series' -Inf $infPath
    Assert ($run.Failure -match 'không có máy in chia sẻ tên Canon2900' -and @($script:calls | Where-Object {$_ -match '^(pnputil|driver|connect):'}).Count -eq 0) 'B04-R1-02 Apply: a display-name-only match never feeds the B05 install or Add-Printer'

    # R1-03 a saved Guest is refused in Diagnose and Apply.
    foreach($guest in 'Guest','KE-TOAN\guest'){
        Reset-B04;$script:creds['KE-TOAN']=$guest
        $d=Diagnose-B04 '' $null
        Assert ($d.Kind -eq 'Error' -and $d.Message -match ('Mật khẩu đã lưu cho KE-TOAN thuộc tài khoản '+[regex]::Escape($guest)) -and $d.Message -match 'Guest' -and $script:calls.Count -eq 0) "B04-R1-03 Diagnose refuses a saved $guest before any server query ($($script:calls -join '|'))"
        $run=Apply-B04 -User '' -Pass (New-Object Security.SecureString)
        Assert ($run.Failure -match 'Guest' -and $run.Failure -match 'Chưa đọc máy chủ, chưa lưu, chưa kết nối máy in' -and $run.Calls -ceq 'state:KE-TOAN' -and $run.Saved -ceq $guest -and -not ($run.Order -match 'remote-query|connected|credential-saved')) "B04-R1-03 Apply refuses a saved ${guest}: no remote query, credential write or Add-Printer ($($run.Calls))"
    }

    # AC05 server driver
    Reset-B04;$script:remoteDriver=''
    $run=Apply-B04
    Assert ($run.Failure -match 'không có máy in chia sẻ tên Canon2900' -and $run.Calls -ceq 'state:KE-TOAN|logon:KE-TOAN:print|save:KE-TOAN:print|remote:KE-TOAN' -and $run.Failure -match '! Đã hoàn thành và vẫn còn trên máy \(app không hoàn tác\): mật khẩu print cho KE-TOAN') "B04-AC05/AC08 share not on the server: stop before driver and Add-Printer; the saved password is reported as kept ($($run.Failure))"
    Reset-B04;$script:remoteFail=[Exception]::new('x',[ComponentModel.Win32Exception]::new(1722))
    $run=Apply-B04 -Model 'Canon LBP2900; Series' -Inf $infPath
    Assert ($run.Failure -match 'không cài driver theo phỏng đoán' -and @($script:calls | Where-Object {$_ -match '^(pnputil|driver|connect):'}).Count -eq 0 -and $script:drivers -notcontains 'Canon LBP2900; Series') "B04-AC05 an unread server driver is never replaced by a guessed install ($($run.Calls))"
    $q=@($run.Events | Where-Object {$_.Event -eq 'remote-query'})[0].Data
    Assert ($q.Status -ceq 'Failed' -and $q.Code -ceq '0x000006ba' -and $q.Kind -ceq 'Rpc') 'B04-AC09 the query failure is logged with its stage code and kind'
    Reset-B04;$script:remoteFail=[Exception]::new('x',[ComponentModel.Win32Exception]::new(1722))
    $run=Apply-B04
    Assert (-not $run.Failure -and $run.Result.Message -match '! Chưa đọc được máy in trên KE-TOAN \(0x000006ba\)' -and $run.Calls -match 'connect:') "B04-AC05 without a driver choice the connection is still tried and the unread query is shown ($($run.Failure))"
    Reset-B04
    $run=Apply-B04 -Model 'TOSHIBA Universal Printer 2' -Inf $infPath
    Assert ($run.Failure -match 'khác driver đã chọn' -and @($script:calls | Where-Object {$_ -match '^(pnputil|driver|connect):'}).Count -eq 0 -and $run.Failure -match 'mật khẩu print cho KE-TOAN') 'B04-AC05 a driver other than the server driver is refused before install and connect'
    Reset-B04;$script:pnpExit=259
    $run=Apply-B04 -Inf $infPath
    Assert ($run.Failure -match 'Bước cài driver \(B05\)' -and $run.Failure -match 'pnputil mã 259' -and @($script:calls | Where-Object {$_ -like 'connect:*'}).Count -eq 0) "B04-AC05 the B05 install API decides; its failure stops before Add-Printer ($($run.Failure))"
    $script:pnpExit=0

    # AC06 connect / read-back / idempotence
    Reset-B04;[void]$script:drivers.Add('Canon LBP2900; Series')
    $run=Apply-B04
    $first=$script:printers.Count
    $script:calls.Clear()
    $again=Apply-B04
    Assert ($first -eq 1 -and $script:printers.Count -eq 1 -and @($script:calls | Where-Object {$_ -like 'connect:*'}).Count -eq 0 -and $again.Result.Message -match 'không tạo lại' -and @($script:calls | Where-Object {$_ -match '^(pnputil|driver):'}).Count -eq 0) 'B04-AC06 a second run creates no duplicate connection and installs nothing'
    Reset-B04;$script:remotePrinterName='Canon LBP2900 (tang 2)'
    [void]$script:printers.Add([pscustomobject]@{Name='\\KE-TOAN\Canon LBP2900 (tang 2)';PortName='';DriverName='Canon LBP2900; Series';Type='Connection'})
    $run=Apply-B04
    Assert (-not $run.Failure -and @($script:calls | Where-Object {$_ -like 'connect:*'}).Count -eq 0 -and $script:printers.Count -eq 1) 'B04-AC06 a connection Windows lists under the server printer name counts as existing'
    Reset-B04
    [void]$script:printers.Add([pscustomobject]@{Name='\\KE-TOAN\Canon2900';Type='Connection'});[void]$script:printers.Add([pscustomobject]@{Name='\\KE-TOAN\Khac';Type='Connection';ComputerName='\\KE-TOAN';ShareName='Canon2900'})
    $run=Apply-B04
    Assert ($run.Failure -match 'đã có 2 máy in' -and @($script:calls | Where-Object {$_ -like 'connect:*'}).Count -eq 0 -and $script:printers.Count -eq 2) 'B04-AC06 two existing connections are neither removed nor added to'
    Reset-B04;$script:connectNoop=$true
    $run=Apply-B04
    Assert ($run.Failure -match 'chưa xác nhận đúng một kết nối' -and $run.Failure -match 'Không xoá gì' -and $run.Order -match 'connect-readback-mismatch$') "B04-AC06 Add-Printer without a read-back is not success ($($run.Failure))"

    # AC07 stage-specific errors
    foreach($pair in @(@(1801,'0x00000709'),@(283,'0x0000011b'),@(1003,'0x000003eb'))){
        Reset-B04;$script:connectFailure=[Exception]::new('Add-Printer failed',[ComponentModel.Win32Exception]::new($pair[0]))
        $run=Apply-B04
        $e=@($run.Events | Where-Object {$_.Event -eq 'connect-failed'})[0].Data
        Assert ($run.Failure -match ('Bước kết nối máy in \(Add-Printer\): .*'+$pair[1]) -and $e.Stage -ceq 'AddPrinter' -and $e.Hex -ceq $pair[1] -and $e.Code -eq $pair[0] -and $e.Build -eq 22631 -and $e.Architecture -ceq 'amd64' -and $e.RemoteQuery -ceq 'Found' -and $e.RemoteDriver -ceq 'Canon LBP2900; Series' -and $e.Smb -eq $true) "B04-AC07 $($pair[1]) is tied to the Add-Printer stage with the environment in the log"
        Assert (-not $run.Log.Contains($secret) -and -not $run.Failure.Contains($secret)) "B04-AC09 $($pair[1]): the password is in neither the log nor the message"
    }

    # T0-2 (#81): the whole message of a run must not contradict itself when the client already has the server driver.
    Reset-B04;[void]$script:drivers.Add('Canon LBP2900; Series');$script:connectFailure=[Exception]::new('Add-Printer failed',[ComponentModel.Win32Exception]::new(3019))
    $run=Apply-B04
    $e=@($run.Events | Where-Object {$_.Event -eq 'connect-failed'})[0].Data
    Assert ($e.Hex -ceq '0x00000bcb' -and $run.Failure -match 'Bước kết nối máy in \(Add-Printer\): .*0x00000bcb' -and $run.Failure -match 'đã có driver cùng tên' -and $run.Failure -notmatch 'Chọn thư mục driver|cần driver của máy in|chưa có driver') "0x00000bcb end to end with the driver already installed ($($run.Failure))"

    # AC08 partial side effects
    Reset-B04;$script:connectFailure=[Exception]::new('Add-Printer failed',[ComponentModel.Win32Exception]::new(1003))
    $run=Apply-B04 -Inf $infPath
    Assert ($run.Failure -match 'mật khẩu print cho KE-TOAN trong Credential Manager \(thay cho tài khoản đã lưu tai-khoan-cu\)' -and $run.Failure -match 'driver Canon LBP2900; Series đã cài' -and $run.Failure -match 'app không hoàn tác' -and $run.Saved -ceq 'print' -and $script:drivers -contains 'Canon LBP2900; Series' -and @($script:calls | Where-Object {$_ -match '^(unport|undriver|delete):'}).Count -eq 0) "B04-AC08 credential and driver done before a failed Add-Printer are reported as kept, nothing is rolled back ($($run.Failure))"
    Reset-B04;$script:creds['KE-TOAN']='print';$script:connectFailure=[Exception]::new('Add-Printer failed',[ComponentModel.Win32Exception]::new(1801))
    $run=Apply-B04 -User '' -Pass (New-Object Security.SecureString)
    Assert ($run.Failure -match 'Lần chạy này chưa thay đổi gì trên máy' -and $run.Calls -notmatch 'save:') 'B04-AC08 with the saved password and no driver install, a failure says nothing was changed'

    # AC09 boundary
    $source=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'PrinterConnect.Core.ps1'))
    Assert ($source -notmatch 'Remove-Printer\s' -and $source -notmatch 'Remove-PrinterDriver' -and $source -notmatch 'Remove-DeployShareCredential' -and $source -notmatch "['`"]RpcAuthnLevelPrivacyEnabled['`"]") 'B04-AC08/AC09 the shared-printer flow deletes no printer, driver or credential and touches no RPC security value'
    $native=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'LanConnect.Native.cs'))
    Assert ($native -match 'WNetCancelConnection2W\(unc, 0, false\)' -and $native -notmatch 'WNetCancelConnection2W\(unc, 0, true\)' -and $native -match 'TestConnectionCore\(unc, userName, password, resourceType, false, state==0, out cancelResult\)' -and $native -match 'if\(result==0 && closeAfter\) cancelResult=WNetCancelConnection2W\(unc, 0, forceDisconnect\)' -and $native -match 'String\.Equals\(item\.Remote, unc, StringComparison\.OrdinalIgnoreCase\)') 'B04-AC03/AC04/R1-01 the server logon test is never forced and closes only a connection proved absent before it'
    $script:trackRemote=$false;$script:calls.Clear();$script:printers.Clear();$script:creds.Clear();$script:tcp=@{}

    # ---------- B05 Driver Detection & Installation (failure-injection) ----------
    Assert (@(Get-DeployPrinterInfModels ($inf -replace 'ClassGuid=\{4D36E979[^}]+\}','ClassGuid={4d36e972-e325-11ce-bfc1-08002be10318}') 'amd64').Count -eq 0) 'B05-AC02 mismatched Class=Printer with non-printer ClassGuid is rejected'
    $utf8NoBomPath=Join-Path $temp 'utf8-nobom.inf'
    [IO.File]::WriteAllBytes($utf8NoBomPath,[Text.UTF8Encoding]::new($false).GetBytes(($inf -replace 'Canon LBP2900; Series','Máy in Tiếng Việt')))
    Assert (@(Get-DeployPrinterInfModels (Read-DeployInfText $utf8NoBomPath) 'amd64' | Where-Object {$_.Model -ceq 'Máy in Tiếng Việt'}).Count -eq 1) 'B05-AC02 UTF-8 without BOM INF is decoded accurately'
    $utf16BePath=Join-Path $temp 'utf16be-nobom.inf'
    [IO.File]::WriteAllBytes($utf16BePath,[Text.Encoding]::BigEndianUnicode.GetBytes($inf))
    Assert (@(Get-DeployPrinterInfModels (Read-DeployInfText $utf16BePath) 'amd64').Count -eq 3) 'B05-AC02 UTF-16 BE without BOM INF is decoded accurately'

    $badScanDir=Join-Path $temp 'BadScan'
    New-Item -ItemType Directory $badScanDir -Force | Out-Null
    [IO.File]::WriteAllBytes((Join-Path $badScanDir 'locked.inf'),[byte[]]@(0x41,0x42))
    $lockStream=[IO.File]::Open((Join-Path $badScanDir 'locked.inf'),'Open','ReadWrite','None')
    try{
        $scanDiag=Get-DeployPrinterDriverPackages $badScanDir 'amd64' -IncludeDiagnostics
        Assert ($scanDiag.Incomplete -and $scanDiag.UnreadableInfs.Count -eq 1 -and $scanDiag.Packages.Count -eq 0) 'B05-AC03 unreadable INF is recorded in diagnostics'
        $scanRes=Invoke-DeployPrinterConnectAction 'Scan' @{Folder=$badScanDir} $log
        Assert ($scanRes.Kind -eq 'Attention' -and $scanRes.Incomplete -and $scanRes.Message -match 'Quét chưa đầy đủ' -and $scanRes.Message -notmatch 'Không có driver máy in') 'B05-AC03 incomplete scan never reports no driver found'
    }finally{$lockStream.Dispose()}

    $esfInf=Join-Path $kho 'Toshiba\x64\esf6u.inf'
    $script:drivers.Remove('TOSHIBA e-STUDIO2010AC PCL6')
    $script:admin=$false
    Throws {Install-DeployPrinterDriver 'TOSHIBA e-STUDIO2010AC PCL6' $esfInf $log} 'B05-AC05 driver install refuses non-admin' 'Administrator'
    $script:admin=$true;$script:spoolerState='Stopped'
    Throws {Install-DeployPrinterDriver 'TOSHIBA e-STUDIO2010AC PCL6' $esfInf $log} 'B05-AC06 driver install fails closed when Print Spooler is stopped' 'Print Spooler'
    $script:spoolerState='Running'
    Throws {Install-DeployPrinterDriver 'TOSHIBA x86 Only' $esfInf $log} 'B05-AC05 wrong architecture model is refused' 'không có model'
    $script:pnpExit=5;$before=$script:calls.Count
    Throws {Install-DeployPrinterDriver 'TOSHIBA e-STUDIO2010AC PCL6' $esfInf $log} 'B05-AC05 pnputil failure fails closed' 'pnputil mã 5'
    Assert (@(Since $before | Where-Object {$_ -like 'driver:*'}).Count -eq 0) 'B05-AC05 failed pnputil never calls Add-PrinterDriver'
    # ---------- B05-R2-01 (#74): only exit 0 and 3010 mean the package was staged ----------
    function Get-LogEvents([int]$From){@(Get-Content -LiteralPath $log -Encoding UTF8 -ErrorAction SilentlyContinue | Select-Object -Skip $From | Where-Object {$_} | ForEach-Object {($_ | ConvertFrom-Json)})}
    foreach($code in 259,1,5){
        $script:pnpExit=$code;$before=$script:calls.Count;$snap=Snap
        $lines=@(Get-Content -LiteralPath $log -Encoding UTF8 -ErrorAction SilentlyContinue).Count
        Throws {Invoke-DeployPrinterConnectAction 'InstallDriver' @{Driver='TOSHIBA e-STUDIO2010AC PCL6';Inf=$esfInf} $log} ('B05-R2-01 pnputil exit '+$code+' fails closed and names the code') ('pnputil mã '+$code)
        $events=@(Get-LogEvents $lines)
        $names=@($events | ForEach-Object {[string]$_.Event})
        Assert (@($events | Where-Object {$_.Event -eq 'driver-pnputil' -and [int]$_.Data.ExitCode -eq $code}).Count -eq 1) ('B05-R2-01 pnputil exit '+$code+' is still logged with its exit code')
        Assert (-not ($names | Where-Object {$_ -in 'driver-staged','driver-registered','driver-installed'})) ('B05-R2-01 pnputil exit '+$code+' records no Staged, Registered or Verified state: '+($names -join ','))
        Assert (@(Since $before | Where-Object {$_ -like 'driver:*'}).Count -eq 0 -and (Snap) -ceq $snap) ('B05-R2-01 pnputil exit '+$code+' never calls Add-PrinterDriver and leaves drivers, ports and queues unchanged')
    }
    $script:pnpExit=0;$script:addDriverFail='Spooler registration rejected';$before=$script:calls.Count
    Throws {Install-DeployPrinterDriver 'TOSHIBA e-STUDIO2010AC PCL6' $esfInf $log} 'B05-AC06 Add-PrinterDriver failure retains staged package without rollback' 'giữ nguyên'
    Assert (@(Since $before | Where-Object {$_ -like 'pnputil:*'}).Count -eq 1 -and $source -notmatch 'pnputil.*delete-driver') 'B05-AC06 no automatic pnputil /delete-driver rollback'
    $script:addDriverFail='';$script:skipRegisterDriver=$true
    Throws {Install-DeployPrinterDriver 'TOSHIBA e-STUDIO2010AC PCL6' $esfInf $log} 'B05-AC06 readback failure is caught and does not report ready' 'chưa xác nhận'
    $script:skipRegisterDriver=$false;$script:pnpExit=3010
    $r3010=Invoke-DeployPrinterConnectAction 'InstallDriver' @{Driver='TOSHIBA e-STUDIO2010AC PCL6';Inf=$esfInf} $log
    Assert ($r3010.Kind -eq 'Attention' -and $r3010.Ready -and $r3010.RebootRequired -and $r3010.InstalledModel -ceq 'TOSHIBA e-STUDIO2010AC PCL6' -and @($r3010.Drivers) -contains 'TOSHIBA e-STUDIO2010AC PCL6' -and $r3010.Message -match '3010') 'B05-AC06/AC07 InstallDriver records 3010 reboot-required without restarting and refreshes Drivers'
    $script:pnpExit=0
    $rIdem=Install-DeployPrinterDriver 'TOSHIBA e-STUDIO2010AC PCL6' $esfInf $log
    Assert (-not $rIdem.Installed -and $rIdem.Ready -and $rIdem.State -eq 'Verified') 'B05-AC06 installing an already-registered driver is idempotent'

    # ---------- B05-R1-02: one Models section per Manufacturer line, chosen by the Windows version ----------
    $osInf=@'
[Version]
Class=Printer
[Manufacturer]
"ACME"=ACME,NTamd64.10.0,NTamd64.10.0...22000,NTamd64.10.0...26100,NTamd64.11.0
"SKU"=SKU,NTamd64.10.0,NTamd64.10.0.3
"SUITE"=SUITE,NTamd64.10.0..0x80
"OLD"=OLD,NTamd64.6.3...99999
"BAD"=BAD,NTamd64.abc
[ACME.NTamd64.10.0]
"ACME Win10"=A
[ACME.NTamd64.10.0...22000]
"ACME 22000"=A
[ACME.NTamd64.10.0...26100]
"ACME 26100"=A
[ACME.NTamd64.11.0]
"ACME Future"=A
[SKU.NTamd64.10.0]
"SKU Any"=A
[SKU.NTamd64.10.0.3]
"SKU Server"=A
[SUITE.NTamd64.10.0..0x80]
"SUITE Datacenter"=A
[OLD.NTamd64.6.3...99999]
"OLD 6.3"=A
[BAD.NTamd64.abc]
"BAD Model"=A
'@
    $cases=@(
        @(10,0,19045,1,256,'ACME Win10|OLD 6.3|SKU Any'),
        @(10,0,22631,1,256,'ACME 22000|OLD 6.3|SKU Any'),
        @(10,0,26100,3,128,'ACME 26100|OLD 6.3|SKU Server|SUITE Datacenter'),
        @(11,0,100,1,128,'ACME Future|OLD 6.3|SKU Any|SUITE Datacenter'),
        @(6,1,7601,1,256,'')
    )
    foreach($case in $cases){
        $os=[pscustomobject]@{Major=$case[0];Minor=$case[1];Build=$case[2];ProductType=$case[3];SuiteMask=$case[4]}
        $expected=$case[5]
        $got=@(Get-DeployPrinterInfModels $osInf 'amd64' $os).Model -join '|'
        Assert ($got -ceq $expected) ('B05-R1-02 Windows '+$os.Major+'.'+$os.Minor+'.'+$os.Build+' type '+$os.ProductType+' lists ['+$expected+'], got ['+$got+']')
    }
    $osPath=Join-Path $temp 'os.inf';[IO.File]::WriteAllText($osPath,$osInf)
    $before=$script:calls.Count
    Throws {Install-DeployPrinterDriver 'ACME 26100' $osPath $log} 'B05-R1-02 a model for another Windows build is not installed' 'không có model'
    Assert ((Since $before).Count -eq 0) 'B05-R1-02 the refusal runs no pnputil or Add-PrinterDriver'

    # ---------- B05-R1-03: only the exact PrinterEnvironment counts as registered ----------
    $script:driverEnv=''
    function Get-PrinterDriver {@($script:drivers | ForEach-Object {[pscustomobject]@{Name=$_;PrinterEnvironment=$script:driverEnv}})}
    foreach($wrong in '','Windows NT x86'){
        $script:driverEnv=$wrong;$label=$(if($wrong){$wrong}else{'(empty)'})
        Assert (@(Get-DeployInstalledPrinterDrivers).Count -eq 0) ('B05-R1-03 PrinterEnvironment '+$label+' is not listed as installed')
        $before=$script:calls.Count
        Throws {Install-DeployPrinterDriver 'TOSHIBA e-STUDIO2010AC PCL6' $esfInf $log} ('B05-R1-03 PrinterEnvironment '+$label+' skips neither the install nor the readback') 'chưa xác nhận'
        Assert (@(Since $before | Where-Object {$_ -like 'pnputil:*'}).Count -eq 1) ('B05-R1-03 PrinterEnvironment '+$label+' is not taken by the already-installed fast path')
        $snap=Snap;$before=$script:calls.Count
        Throws {Add-DeployIpPrinter '192.168.1.50' 9100 'Env check' $driverModel $false $false $false $log} ('B05-R1-03 PrinterEnvironment '+$label+' cannot back an IP queue') 'chưa đăng ký trong Print Spooler'
        Assert ((Snap) -ceq $snap -and (Since $before).Count -eq 0) ('B05-R1-03 PrinterEnvironment '+$label+' creates no port or queue')
    }
    $script:driverEnv='Windows x64'
    $exact=Install-DeployPrinterDriver 'TOSHIBA e-STUDIO2010AC PCL6' $esfInf $log
    Assert ($exact.Ready -and $exact.State -eq 'Verified' -and @(Get-DeployInstalledPrinterDrivers) -ccontains 'TOSHIBA e-STUDIO2010AC PCL6') 'B05-R1-03 the exact PrinterEnvironment is accepted'
    Write-Host "PASS: $checks network printer assertions; B04 shared printer (UNC preflight, SMB/RPC, account, session close, server driver, read-back, stage errors, partial state); input, Win32 codes 0x11b / 0x709 / 0xbcb, INF models, TCP/IP add, shared connection with saved password, driver from folder, RPC mode with backup / undo, diagnosis."
}finally{if(Test-Path $temp){Remove-Item -LiteralPath $temp -Recurse -Force}}
