# Network printers without switching off Windows printing protections.
# - A printer with its own LAN port is added on a Standard TCP/IP port: no spooler RPC between computers.
# - A printer shared from another computer is connected with an account that has a password (saved once in
#   Credential Manager) and a driver installed by an administrator beforehand, so Point and Print never has
#   to download one for a standard user.
# - The only registry change offered is the client RPC transport for printing (named pipes instead of TCP),
#   for Windows 11 22H2+ connecting to older print servers; it keeps authentication and is undone with a backup.
# Settings that remove protections (RpcAuthnLevelPrivacyEnabled=0, RestrictDriverInstallationToAdministrators=0,
# insecure guest logons, blank passwords) are never written.
. (Join-Path $PSScriptRoot 'Windows.Tools.ps1')
. (Join-Path $PSScriptRoot 'LanConnect.Core.ps1')
. (Join-Path $PSScriptRoot 'Defaults.Core.ps1')
$script:DeployPrinterRpcKey='SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC'
$script:DeployPrinterRpcValue='RpcUseNamedPipeProtocol'
$script:DeployPrinterClassGuid='{4d36e979-e325-11ce-bfc1-08002be10318}'

# ---------- Input ----------
function ConvertFrom-DeployPrinterAddress([string]$Value) {
    $address=([string]$Value).Trim()
    if($address -match '^(?i)(https?|ipp)://'){throw 'Chỉ nhập IP hoặc tên máy in, không kèm http:// (ví dụ 192.168.1.50).'}
    if(-not $address){throw 'Nhập địa chỉ IP của máy in (xem trên màn hình máy in hoặc trang cấu hình mạng in ra từ máy).'}
    if($address -match '^\d{1,3}(\.\d{1,3}){3}$'){
        foreach($part in $address.Split('.')){if([int]$part -gt 255){throw ('Địa chỉ IP không hợp lệ: '+$address)}}
        if($address -match '^(0|127|255)\.' -or $address -eq '0.0.0.0'){throw ('Địa chỉ IP không dùng được cho máy in: '+$address)}
        return $address
    }
    if($address -match '^[\d.]+$'){throw ('Địa chỉ IP không hợp lệ: '+$address+'. IP có dạng 192.168.1.50.')}
    if($address.Length -gt 253 -or $address -notmatch '^[A-Za-z0-9]([A-Za-z0-9-]{0,62})(\.[A-Za-z0-9]([A-Za-z0-9-]{0,62}))*$'){throw ('Địa chỉ không hợp lệ: '+$address+'. Nhập IP (192.168.1.50) hoặc tên máy in trong mạng.')}
    return $address
}
function ConvertFrom-DeployPrinterPortNumber($Value) {
    $text=([string]$Value).Trim()
    if(-not $text){return 9100}
    $number=0
    if(-not [int]::TryParse($text,[ref]$number) -or $number -lt 1 -or $number -gt 65535){throw ('Cổng không hợp lệ: '+$text+'. Máy in mạng thường dùng 9100 (RAW).')}
    return $number
}
function Assert-DeployPrinterName([string]$Name) {
    $value=([string]$Name).Trim()
    if(-not $value){throw 'Nhập tên máy in hiển thị trên máy này.'}
    if($value.Length -gt 200 -or $value -match '[\\,!]' -or $value -match '[\x00-\x1f]'){throw 'Tên máy in không được chứa \ , ! và tối đa 200 ký tự.'}
    return $value
}
function ConvertFrom-DeployPrinterShare([string]$Path) {
    $target=ConvertFrom-DeployShareUnc $Path
    if($target.Unc -cne ('\\'+$target.Server+'\'+$target.Share)){throw 'Nhập đường dẫn máy in dạng \\TÊN-MÁY\TênMáyIn, không có thư mục con.'}
    # B04-AC01: system shares (IPC$, ADMIN$, print$ driver share, drive shares C$...) are not printer shares.
    if($target.Share -match '^(?i)(IPC|ADMIN|PRINT)\$$' -or $target.Share -match '^(?i)[A-Z]\$$'){throw ('\\'+$target.Server+'\'+$target.Share+' là thư mục hệ thống, không phải máy in chia sẻ. Nhập tên chia sẻ của máy in (Printer properties → Sharing).')}
    [pscustomobject]@{Server=$target.Server;Share=$target.Share;Path=$target.Unc}
}
# B04-AC03: a printer account needs a name and a password; Guest is never used.
function Assert-DeployPrinterAccount([string]$User) {
    $value=([string]$User).Trim()
    if(-not $value){throw 'Nhập tài khoản trên máy chủ in (ví dụ print).'}
    if($value -match '^(?i)(.+\\)?guest$'){throw 'App không dùng tài khoản Guest. Nhập tài khoản có mật khẩu trên máy chủ in (ví dụ print).'}
    return $value
}
function Get-DeployPrinterPortName([string]$Address,[int]$Port) {
    if($Port -eq 9100){return ('IP_'+$Address)}
    return ('IP_'+$Address+'_'+$Port)
}

# ---------- Thin wrappers (mocked in tests) ----------
function Get-DeployCurrentUserName {[Security.Principal.WindowsIdentity]::GetCurrent().Name}
function Test-DeployPrinterAdmin {([Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)}
function Test-DeployTcpPort([string]$HostName,[int]$Port,[int]$TimeoutMs=1500) {
    $client=New-Object Net.Sockets.TcpClient
    try{
        $async=$client.BeginConnect($HostName,$Port,$null,$null)
        if(-not $async.AsyncWaitHandle.WaitOne($TimeoutMs)){return $false}
        $client.EndConnect($async);return $true
    }catch{return $false}finally{$client.Close()}
}
function Test-DeployPing([string]$HostName) {
    $ping=New-Object Net.NetworkInformation.Ping
    try{return ($ping.Send($HostName,1000).Status -eq 'Success')}catch{return $false}finally{$ping.Dispose()}
}
function Test-DeployServerLogon([string]$Server,[string]$User,[Security.SecureString]$Password) {
    Initialize-DeployConnectNative
    [TechMaster.LanConnectNative]::TestConnection(('\\'+$Server+'\IPC$'),$User,$Password,0)
}
# Opens \\server\IPC$ with the account (nothing saved) so the next call to the server runs as that account.
function Open-DeployServerSession([string]$Server,[string]$User,[Security.SecureString]$Password) {
    Initialize-DeployConnectNative
    [int][TechMaster.LanConnectNative]::OpenConnection(('\\'+$Server+'\IPC$'),$User,$Password)
}
# B04-F1: whether \\server\IPC$ is already connected in this logon session, before the app opens one.
# Present / Absent are proved by NetUseEnum; Unknown carries its Win32 code. Only an Absent one may be opened, then closed.
function Get-DeployServerSessionState([string]$Server) {
    Initialize-DeployConnectNative
    $r=[int][TechMaster.LanConnectNative]::ConnectionState(('\\'+$Server+'\IPC$'))
    if($r -eq 1){return [pscustomobject]@{State='Present';Code=0}}
    if($r -eq 0){return [pscustomobject]@{State='Absent';Code=0}}
    [pscustomobject]@{State='Unknown';Code=-$r}
}
# Returns the Win32 result of the non-forced close; Get-DeployPrinterSessionCloseCheck classifies it.
function Close-DeployServerSession([string]$Server) {
    Initialize-DeployConnectNative
    [int][TechMaster.LanConnectNative]::CloseConnection(('\\'+$Server+'\IPC$'))
}
function Get-DeploySpoolerState {try{[string](Get-Service -Name Spooler -ErrorAction Stop).Status}catch{''}}
function Restart-DeployPrintSpooler {Restart-Service -Name Spooler -Force -ErrorAction Stop}
function Get-DeployPrinterArchitecture {
    $arch=[string]$env:PROCESSOR_ARCHITEW6432
    if(-not $arch){$arch=[string]$env:PROCESSOR_ARCHITECTURE}
    switch -Regex ($arch){'ARM64'{return 'arm64'}'AMD64|IA64'{return 'amd64'}default{return 'x86'}}
}
function Get-DeployPrinterEnvironment([string]$Architecture) {
    switch($Architecture){'arm64'{'Windows ARM64'}'amd64'{'Windows x64'}default{'Windows NT x86'}}
}
function Get-DeployInstalledPrinterDrivers {
    $environment=Get-DeployPrinterEnvironment (Get-DeployPrinterArchitecture)
    @(Get-PrinterDriver -ErrorAction Stop | Where-Object {[string]$_.PrinterEnvironment -eq $environment} | ForEach-Object {[string]$_.Name} | Sort-Object -Unique)
}
function Get-DeployRemotePrinterList([string]$Server) {@(Get-Printer -ComputerName $Server -ErrorAction Stop)}
# B04-AC05: the server query is judged on its own. Found / NotFound only when the list was read; any exception is Failed with
# its Win32 code and a kind (Rpc, Access, Network, Query), so a query problem is never reported as a missing share.
function Get-DeployRemoteQueryKind([int]$Code) {
    if($Code -eq 5){return 'Access'}
    if($Code -in 1722,1726,1727,1753,1702,1717,1825){return 'Rpc'}
    if($Code -in 53,64,67,121,1231,1232){return 'Network'}
    return 'Query'
}
function Get-DeployRemotePrinterInfo([string]$Server,[string]$Share) {
    $list=$null
    try{$list=@(Get-DeployRemotePrinterList $Server)}
    catch{
        $code=Get-DeployPrinterErrorCode $_
        return [pscustomobject]@{Status='Failed';Driver='';Name='';Code=$code;Kind=(Get-DeployRemoteQueryKind $code);Error=$_.Exception.GetBaseException().Message}
    }
    # B04 R1-02: the share name decides. The display name is used only for a row that has no share name at all; a row whose
    # share name is set and different is another printer, never this one. More than one candidate is Failed, not a guess.
    $found=@($list | Where-Object {[string]$_.ShareName -ieq $Share})
    if(-not $found.Count){$found=@($list | Where-Object {[string]::IsNullOrWhiteSpace([string]$_.ShareName) -and [string]$_.Name -ieq $Share})}
    if(-not $found.Count){return [pscustomobject]@{Status='NotFound';Driver='';Name='';Code=0;Kind='';Error=''}}
    if($found.Count -gt 1){return [pscustomobject]@{Status='Failed';Driver='';Name='';Code=0;Kind='Query';Error=('máy chủ trả về '+$found.Count+' máy in khớp tên '+$Share+'; không chọn thay người dùng')}}
    $drivers=@($found | ForEach-Object {[string]$_.DriverName} | Sort-Object -Unique)
    if($drivers.Count -ne 1 -or -not $drivers[0]){return [pscustomobject]@{Status='Failed';Driver='';Name='';Code=0;Kind='Query';Error=('máy chủ trả về máy in '+$Share+' không có tên driver')}}
    [pscustomobject]@{Status='Found';Driver=$drivers[0];Name=[string]$found[0].Name;Code=0;Kind='';Error=''}
}
function Get-DeployRemoteQueryText([string]$Server,[string]$Share,$Info) {
    switch([string]$Info.Status){
        'Found' {return ('Máy chủ dùng driver: '+$Info.Driver+'.')}
        'NotFound' {return ('Đọc được danh sách máy in của '+$Server+' nhưng không có máy in chia sẻ tên '+$Share+'. Kiểm tra tên chia sẻ (Printer properties → Sharing).')}
    }
    $label=if([int]$Info.Code){' ('+(Format-DeployPrinterCode ([int]$Info.Code))+')'}else{''}
    $why=switch([string]$Info.Kind){'Access'{'tài khoản chưa có quyền đọc máy in trên máy chủ'}'Rpc'{'lỗi RPC khi hỏi Print Spooler của máy chủ'}'Network'{'mất kết nối mạng tới máy chủ'}default{'lỗi khi đọc danh sách máy in'}}
    return ('Chưa đọc được máy in trên '+$Server+$label+': '+$why+' – '+$Info.Error+'. Chưa kết luận được máy in '+$Share+' có tồn tại hay không.')
}
# Windows may list a connection as \\server\share or \\server\<printer name on the server>; both are this connection.
function Find-DeploySharedPrinterConnection($Target,[string]$RemoteName='') {
    $alias=if($RemoteName){'\\'+$Target.Server+'\'+$RemoteName}else{''}
    @(Get-Printer -ErrorAction Stop | Where-Object {
        $name=[string]$_.Name
        $name -ieq $Target.Path -or ($alias -and $name -ieq $alias) -or ([string]$_.Type -eq 'Connection' -and ([string]$_.ComputerName).TrimStart('\') -ieq $Target.Server -and [string]$_.ShareName -ieq $Target.Share)
    })
}
function Invoke-DeployPnputil([string[]]$Arguments) {
    $system=Join-Path $env:WINDIR 'System32'
    if([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess){$system=Join-Path $env:WINDIR 'Sysnative'}
    $start=New-Object Diagnostics.ProcessStartInfo
    $start.FileName=Join-Path $system 'pnputil.exe'
    $start.Arguments=(@($Arguments | ForEach-Object {'"'+([string]$_).Replace('"','')+'"'}) -join ' ')
    $start.UseShellExecute=$false;$start.CreateNoWindow=$true;$start.RedirectStandardOutput=$true;$start.RedirectStandardError=$true
    $process=New-Object Diagnostics.Process;$process.StartInfo=$start
    try{
        if(-not $process.Start()){throw 'Không chạy được pnputil.'}
        $output=$process.StandardOutput.ReadToEndAsync();$errors=$process.StandardError.ReadToEndAsync()
        $process.WaitForExit()
        [pscustomobject]@{ExitCode=$process.ExitCode;Output=([string]$output.Result+[string]$errors.Result).Trim()}
    }finally{$process.Dispose()}
}
function Invoke-DeployPrinterTestPage([string]$Name) {
    $escaped=$Name.Replace('\','\\').Replace("'","\'")
    $printer=@(Get-CimInstance Win32_Printer -Filter ("Name='"+$escaped+"'") -ErrorAction Stop)
    if($printer.Count -ne 1){throw 'Không tìm thấy hàng đợi để in trang thử.'}
    $result=Invoke-CimMethod -InputObject $printer[0] -MethodName PrintTestPage -ErrorAction Stop
    if($null -ne $result.ReturnValue -and [int]$result.ReturnValue -ne 0){throw ('Windows báo lỗi khi gửi trang thử (mã '+$result.ReturnValue+').')}
}
function Get-DeployPrinterRpcBackupPath {
    $dir=Join-Path $env:LOCALAPPDATA 'TechMaster Deploy\Windows Tools'
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    Join-Path $dir 'PrinterRpc-backup.json'
}
# 64-bit view, so a 32-bit host process still reads and writes the key the 64-bit spooler uses.
function Open-DeployPrinterPolicyRoot {
    $view=if([Environment]::Is64BitOperatingSystem){[Microsoft.Win32.RegistryView]::Registry64}else{[Microsoft.Win32.RegistryView]::Registry32}
    [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine,$view)
}
function Get-DeployPrinterRpcSetting {
    $root=Open-DeployPrinterPolicyRoot
    $key=$null
    try{$key=$root.OpenSubKey($script:DeployPrinterRpcKey)}finally{if(-not $key){$root.Dispose()}}
    if(-not $key){return [pscustomobject]@{Present=$false;Value=$null;Kind=''}}
    try{
        $present=$script:DeployPrinterRpcValue -in @($key.GetValueNames())
        [pscustomobject]@{Present=[bool]$present;Value=$(if($present){$key.GetValue($script:DeployPrinterRpcValue)}else{$null});Kind=$(if($present){[string]$key.GetValueKind($script:DeployPrinterRpcValue)}else{''})}
    }finally{$key.Dispose();$root.Dispose()}
}
function Set-DeployPrinterRpcSetting($State) {
    $root=Open-DeployPrinterPolicyRoot;$key=$null
    try{
        if($State.Present){
            $key=$root.CreateSubKey($script:DeployPrinterRpcKey)
            $key.SetValue($script:DeployPrinterRpcValue,[int]$State.Value,[Microsoft.Win32.RegistryValueKind]::DWord);$key.Flush()
        }else{
            $key=$root.OpenSubKey($script:DeployPrinterRpcKey,$true)
            if($key){$key.DeleteValue($script:DeployPrinterRpcValue,$false)}
        }
    }finally{if($key){$key.Dispose()};$root.Dispose()}
}

# ---------- Error codes ----------
# Windows reports printer connection failures as Win32 codes inside CIM / COM exceptions or in the message text.
function Get-DeployPrinterErrorCode($Failure) {
    $item=$Failure
    if($item -is [Management.Automation.ErrorRecord]){$item=$item.Exception}
    $depth=0
    while($item -and $depth -lt 6){
        $depth++
        $data=$null;try{$data=$item.ErrorData}catch{}
        if($data){
            foreach($name in @('error_Code')){
                $value=$null
                try{if($data.CimInstanceProperties){$property=$data.CimInstanceProperties[$name];if($property){$value=$property.Value}}}catch{}
                if($null -eq $value){try{$value=$data.$name}catch{}}
                $parsed=0L
                if($null -ne $value -and [long]::TryParse([string]$value,[ref]$parsed) -and $parsed -gt 0){return [int]($parsed -band 0xFFFF)}
            }
        }
        $message='';try{$message=[string]$item.Message}catch{}
        $match=[regex]::Match($message,'0x([0-9A-Fa-f]{8})')
        if($match.Success){
            $value=[Convert]::ToInt64($match.Groups[1].Value,16)
            $high=($value -shr 16) -band 0xFFFF
            if($high -eq 0x8007 -or $high -eq 0){return [int]($value -band 0xFFFF)}
        }
        if($item -is [ComponentModel.Win32Exception] -and $item.NativeErrorCode -gt 0){return [int]$item.NativeErrorCode}
        $hresult=0;try{$hresult=[int]$item.HResult}catch{}
        if((($hresult -shr 16) -band 0xFFFF) -eq 0x8007){return [int]($hresult -band 0xFFFF)}
        $next=$null;try{$next=$item.InnerException}catch{}
        $item=$next
    }
    return 0
}
function Format-DeployPrinterCode([int]$Code) {'0x'+$Code.ToString('x8')}
function Get-DeployPrinterObservedData($Context) {
    $seen=@()
    if($Context -and $Context.RemoteDriver){$seen+=('driver máy chủ '+$Context.RemoteDriver)}elseif($Context -and $Context.RemoteQuery){$seen+=('driver máy chủ chưa đọc được ('+$Context.RemoteQuery+')')}
    if($Context -and $Context.RemoteDriver){$seen+=$(if($Context.LocalDriver){'máy này đã có driver cùng tên'}else{'máy này chưa có driver cùng tên'})}
    if($Context -and [int]$Context.Build){$seen+=('Windows build '+[int]$Context.Build+$(if($Context.Architecture){' '+$Context.Architecture}else{''}))}
    if($Context){$seen+=$(if($Context.RpcNamedPipes){'RPC qua named pipes'}else{'RPC mặc định'})}
    return $seen
}
function Get-DeployPrinterErrorText([int]$Code,$Context=$null) {
    $label=Format-DeployPrinterCode $Code
    $modern=$Context -and [int]$Context.Build -ge 22621
    $rpcOff=$Context -and -not $Context.RpcNamedPipes
    $remoteName=if($Context -and $Context.RemoteDriver){' ('+$Context.RemoteDriver+')'}else{''}
    $driverHint=' Bấm Chọn thư mục driver…, chọn bộ driver của hãng có đúng model máy chủ đang dùng'+$remoteName+' để app cài bằng quyền Administrator, rồi kết nối lại.'
    $ipHint=' Nếu máy in có cổng LAN (photocopy), dùng Thêm máy in theo IP: không cần lấy driver qua máy chủ.'
    switch($Code){
        283 {
            $text='Máy chủ in yêu cầu mã hoá kết nối in (bản vá bảo mật PrintNightmare) nhưng kết nối từ máy này không đạt ('+$label+'). Cập nhật Windows trên cả hai máy rồi thử lại.'
            if($modern -and $rpcOff){$text+=' Máy này là Windows 11 22H2 trở lên: nếu máy chủ là Windows 10 / bản cũ, thử Chế độ tương thích RPC ở dưới.'}
            $text+=' Không tắt RpcAuthnLevelPrivacyEnabled trên máy chủ; nếu máy in có cổng LAN, thêm theo IP để không phụ thuộc máy chủ.'
            return $text
        }
        1801 {
            $text='Máy chủ không mở được máy in này ('+$label+'). Kiểm tra tên chia sẻ của máy in trên máy chủ (Printer properties → Sharing).'
            if($modern -and $rpcOff){$text+=' Máy này là Windows 11 22H2 trở lên, lỗi này hay gặp khi máy chủ không nhận RPC qua TCP: thử Chế độ tương thích RPC ở dưới.'}
            return $text
        }
        3019 {
            if(-not $Context -or -not $Context.LocalDriver){return ('Máy này cần driver của máy in trước khi kết nối ('+$label+').'+$driverHint)}
            # The driver with the same name is already here, so installing it again is not the next step. The root cause stays UNVERIFIED (#81).
            return ('Windows không lấy được driver từ máy chủ ('+$label+') dù máy này đã có driver cùng tên. Chỉ từ mã này chưa xác định được nguyên nhân. Dữ liệu quan sát: '+(@(Get-DeployPrinterObservedData $Context) -join '; ')+'. Bước kiểm tra tiếp theo: đối chiếu phiên bản driver trên hai máy; xem chính sách Point and Print của máy này (chỉ xem, không nới lỏng); nếu vẫn lỗi, gửi nhật ký.'+$ipHint)
        }
        1003 {
            # B04-AC07: 0x000003eb is a symptom; its root cause stays UNVERIFIED. Show what was observed and what to check next.
            $seen=@(Get-DeployPrinterObservedData $Context)
            $text='Windows không hoàn tất kết nối ('+$label+'). Chỉ từ mã này chưa xác định được nguyên nhân.'
            if($seen.Count){$text+=' Dữ liệu quan sát: '+($seen -join '; ')+'.'}
            $text+=' Bước kiểm tra tiếp theo:'
            if($Context -and $Context.RemoteDriver -and -not $Context.LocalDriver){$text+=' cài sẵn đúng driver '+$Context.RemoteDriver+' trên máy này (Chọn thư mục driver…) rồi kết nối lại;'}
            elseif($Context -and $Context.LocalDriver){$text+=' khởi động lại Print Spooler trên cả hai máy (hoặc khởi động lại máy chủ in) rồi thử lại;'}
            else{$text+=' bấm Kiểm tra kết nối để đọc driver máy chủ, cài đúng driver đó (Chọn thư mục driver…) rồi kết nối lại;'}
            return ($text+' nếu vẫn lỗi, gửi nhật ký.'+$ipHint)
        }
        3020 {return ('Driver trên máy chủ chưa có bản cho Windows 64-bit / kiến trúc của máy này ('+$label+').'+$driverHint)}
        1797 {return ('Driver máy in không xác định được ('+$label+').'+$driverHint)}
        126 {return ('Driver trên máy này không nạp được ('+$label+'): thường do driver 32/64-bit không khớp hoặc cài dở. Cài lại driver từ thư mục của hãng.')}
        1722 {return ('Máy chủ in không trả lời ('+$label+'). Kiểm tra máy chủ đang bật, dịch vụ Print Spooler đang chạy và tường lửa cho phép File and Printer Sharing trong mạng Private.')}
        1726 {return ('Kết nối RPC tới máy chủ in bị ngắt ('+$label+'). Khởi động lại Print Spooler trên máy chủ rồi thử lại.')}
        5 {return ('Tài khoản không có quyền dùng máy in này ('+$label+'). Trên máy chủ, mở Printer properties → Security, cho tài khoản (ví dụ print) hoặc nhóm Users quyền Print.')}
        2 {return ('Không tìm thấy máy in trên máy chủ ('+$label+'). Kiểm tra tên chia sẻ và máy in vẫn đang được chia sẻ.')}
        64 {return ('Mất kết nối mạng tới máy chủ trong lúc kết nối ('+$label+'). Kiểm tra dây mạng / Wi-Fi rồi thử lại.')}
        1219 {return (Get-DeployShareLogonError 1219)}
        1272 {return (Get-DeployShareLogonError 1272)}
        1326 {return (Get-DeployShareLogonError 1326)}
        53 {return (Get-DeployShareLogonError 53)}
    }
    if($Code -le 0){return 'Windows chưa kết nối được máy in và không trả mã lỗi. Xem nhật ký.'}
    return ('Windows chưa kết nối được máy in ('+$label+'): '+([ComponentModel.Win32Exception]::new($Code)).Message)
}

# ---------- Driver packages ----------
function Remove-DeployInfComment([string]$Line) {
    $quoted=$false
    for($i=0;$i -lt $Line.Length;$i++){
        $char=$Line[$i]
        if($char -eq '"'){$quoted=-not $quoted}elseif($char -eq ';' -and -not $quoted){return $Line.Substring(0,$i)}
    }
    return $Line
}
function Resolve-DeployInfString([string]$Value,$Strings) {
    $text=$Value.Trim()
    $token=[regex]::Match($text,'^%([^%]+)%$')
    if($token.Success){
        $key=$token.Groups[1].Value.ToLowerInvariant()
        if($Strings.ContainsKey($key)){$text=[string]$Strings[$key]}
    }
    if($text.Length -ge 2 -and $text.StartsWith('"') -and $text.EndsWith('"')){$text=$text.Substring(1,$text.Length-2)}
    return $text.Replace('""','"').Trim()
}
# INF files are ANSI, UTF-8 (with or without BOM), or UTF-16 LE/BE (with or without BOM).
function Read-DeployInfText([string]$Path) {
    [byte[]]$bytes=[IO.File]::ReadAllBytes($Path)
    if($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF){return [Text.Encoding]::UTF8.GetString($bytes,3,$bytes.Length-3)}
    if($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE){return [Text.Encoding]::Unicode.GetString($bytes,2,$bytes.Length-2)}
    if($bytes.Length -ge 2 -and $bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF){return [Text.Encoding]::BigEndianUnicode.GetString($bytes,2,$bytes.Length-2)}
    if($bytes.Length -ge 4 -and $bytes[1] -eq 0 -and $bytes[3] -eq 0 -and ($bytes[0] -ne 0 -or $bytes[2] -ne 0)){return [Text.Encoding]::Unicode.GetString($bytes)}
    if($bytes.Length -ge 4 -and $bytes[0] -eq 0 -and $bytes[2] -eq 0 -and ($bytes[1] -ne 0 -or $bytes[3] -ne 0)){return [Text.Encoding]::BigEndianUnicode.GetString($bytes)}
    foreach($b in $bytes){
        if($b -ge 0x80){
            try{return [Text.UTF8Encoding]::new($false,$true).GetString($bytes)}catch{break}
        }
    }
    return [Text.Encoding]::Default.GetString($bytes)
}
function Get-DeployPrinterOsVersion {
    $os=Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $version=[version][string]$os.Version
    [pscustomobject]@{Major=$version.Major;Minor=$version.Minor;Build=$version.Build;ProductType=[int]$os.ProductType;SuiteMask=[int]$os.SuiteMask}
}
# nt[arch][.[major][.[minor][.[producttype][.[suitemask][.build]]]]]. Returns the rank of a decoration that applies to
# this Windows, or $null. The build number only limits the exact major.minor it names.
function Get-DeployInfDecorationRank([string]$Decoration,[string]$Architecture,$Os) {
    $parts=$Decoration.Split('.')
    if($parts.Count -gt 6){return $null}
    $kind=$parts[0].ToLowerInvariant()
    if($kind -ne 'nt' -and $kind -ne ('nt'+$Architecture)){return $null}
    $n=@(0,0,0,0,0)
    for($i=1;$i -lt $parts.Count;$i++){
        $text=$parts[$i].Trim()
        if(-not $text){continue}
        try{$n[$i-1]=if($text -match '^(?i)0x[0-9a-f]+$'){[Convert]::ToInt32($text,16)}else{[int]::Parse($text)}}catch{return $null}
    }
    $major,$minor,$product,$suite,$build=$n
    if($major -gt $Os.Major -or ($major -eq $Os.Major -and $minor -gt $Os.Minor)){return $null}
    if($major -eq $Os.Major -and $minor -eq $Os.Minor -and $build -gt $Os.Build){return $null}
    if($product -and $product -ne $Os.ProductType){return $null}
    if($suite -and ($Os.SuiteMask -band $suite) -ne $suite){return $null}
    # Closest match first: processor, OS version, build, then product type and suite.
    '{0}.{1:D6}.{2:D6}.{3:D10}.{4}.{5}' -f [int]($kind -ne 'nt'),$major,$minor,$build,[int][bool]$product,[int][bool]$suite
}
# Printer models an INF installs for this processor: the names Add-PrinterDriver / a print server use.
function Get-DeployPrinterInfModels([string]$Text,[string]$Architecture='',$Os=$null) {
    if(-not $Architecture){$Architecture=Get-DeployPrinterArchitecture}
    $sections=@{};$current=''
    foreach($raw in ($Text -split '\r?\n')){
        $line=(Remove-DeployInfComment $raw).Trim()
        if(-not $line){continue}
        $header=[regex]::Match($line,'^\[([^\]]+)\]$')
        if($header.Success){$current=$header.Groups[1].Value.Trim().ToLowerInvariant();if(-not $sections.ContainsKey($current)){$sections[$current]=New-Object Collections.ArrayList};continue}
        if($current){[void]$sections[$current].Add($line)}
    }
    if(-not $sections.ContainsKey('version') -or -not $sections.ContainsKey('manufacturer')){return @()}
    $hasClass=$false;$classOk=$false;$hasGuid=$false;$guidOk=$false
    foreach($line in $sections['version']){
        if($line -match '^(?i)Class\s*=\s*(.+)$'){
            $hasClass=$true
            $val=$Matches[1].Trim().Trim('"').Trim()
            if($val -ieq 'Printer'){$classOk=$true}
        }
        if($line -match '^(?i)ClassGuid\s*=\s*(.+)$'){
            $hasGuid=$true
            $val=$Matches[1].Trim().Trim('"').Trim().ToLowerInvariant()
            if($val -eq $script:DeployPrinterClassGuid){$guidOk=$true}
        }
    }
    if(-not ($classOk -or $guidOk) -or ($hasClass -and -not $classOk) -or ($hasGuid -and -not $guidOk)){return @()}
    $strings=@{}
    if($sections.ContainsKey('strings')){
        foreach($line in $sections['strings']){
            $pair=$line.Split('=',2)
            if($pair.Count -eq 2){$strings[$pair[0].Trim().ToLowerInvariant()]=(Resolve-DeployInfString $pair[1] @{})}
        }
    }
    if(-not $Os){$Os=Get-DeployPrinterOsVersion}
    $models=New-Object Collections.ArrayList;$seen=@{}
    foreach($line in $sections['manufacturer']){
        $pair=$line.Split('=',2)
        if($pair.Count -ne 2){continue}
        $vendor=Resolve-DeployInfString $pair[0] $strings
        $parts=@($pair[1].Split(',') | ForEach-Object {$_.Trim()})
        $base=$parts[0].ToLowerInvariant()
        if(-not $base){continue}
        $names=@()
        if($parts.Count -eq 1){$names=@($base)}
        # Windows uses at most one decorated Models section per Manufacturer line.
        $bestRank=''
        foreach($decoration in @($parts | Select-Object -Skip 1)){
            $rank=Get-DeployInfDecorationRank $decoration $Architecture $Os
            if($rank -and [string]::CompareOrdinal($rank,$bestRank) -gt 0){$bestRank=$rank;$names=@($base+'.'+$decoration.ToLowerInvariant())}
        }
        foreach($name in $names){
            if(-not $sections.ContainsKey($name)){continue}
            foreach($entry in $sections[$name]){
                $model=$entry.Split('=',2)
                if($model.Count -ne 2){continue}
                $display=Resolve-DeployInfString $model[0] $strings
                if(-not $display -or $seen.ContainsKey($display.ToLowerInvariant())){continue}
                $seen[$display.ToLowerInvariant()]=$true
                [void]$models.Add([pscustomobject]@{Model=$display;Manufacturer=$vendor})
            }
        }
    }
    @($models | Sort-Object Model)
}
function Get-DeployPrinterDriverPackages([string]$Folder,[string]$Architecture='',[int]$MaxFiles=2000,[switch]$IncludeDiagnostics) {
    $root=Get-Item -LiteralPath $Folder -ErrorAction Stop
    if($root.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Chọn thư mục thật chứa driver đã giải nén (có file .inf), không dùng junction / symlink.'}
    $packages=New-Object Collections.ArrayList
    $unreadablePaths=New-Object Collections.ArrayList
    $unreadableInfs=New-Object Collections.ArrayList
    $skippedReparse=New-Object Collections.ArrayList
    # Read once: a failure here stops the scan instead of marking every INF unreadable.
    $os=Get-DeployPrinterOsVersion
    if(-not $root.PSIsContainer){
        if($root.Extension -ine '.inf'){throw 'Chọn thư mục thật chứa driver đã giải nén hoặc file .inf.'}
        try{
            $models=@(Get-DeployPrinterInfModels ((Read-DeployInfText $root.FullName)) $Architecture $os)
            foreach($model in $models){[void]$packages.Add([pscustomobject]@{Model=$model.Model;Manufacturer=$model.Manufacturer;Inf=$root.FullName})}
        }catch{[void]$unreadableInfs.Add($root.FullName)}
    }else{
        $queue=New-Object Collections.Queue;$queue.Enqueue($root.FullName)
        $count=0
        while($queue.Count){
            $dir=$queue.Dequeue()
            $children=$null
            try{$children=@(Get-ChildItem -LiteralPath $dir -Force -ErrorAction Stop)}
            catch{[void]$unreadablePaths.Add($dir);continue}
            foreach($item in $children){
                if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){[void]$skippedReparse.Add($item.FullName);continue}
                if($item.PSIsContainer){$queue.Enqueue($item.FullName);continue}
                if($item.Extension -ine '.inf'){continue}
                $count++
                if($count -gt $MaxFiles){throw ('Thư mục có hơn '+$MaxFiles+' file .inf. Chọn thư mục driver của đúng model máy in.')}
                $models=@()
                try{$models=@(Get-DeployPrinterInfModels ((Read-DeployInfText $item.FullName)) $Architecture $os)}
                catch{[void]$unreadableInfs.Add($item.FullName);continue}
                foreach($model in $models){[void]$packages.Add([pscustomobject]@{Model=$model.Model;Manufacturer=$model.Manufacturer;Inf=$item.FullName})}
            }
        }
    }
    $sorted=@($packages | Sort-Object Model,Inf)
    if($IncludeDiagnostics){
        return [pscustomobject]@{
            Packages=$sorted
            UnreadablePaths=@($unreadablePaths)
            UnreadableInfs=@($unreadableInfs)
            SkippedReparse=@($skippedReparse)
            Incomplete=($unreadablePaths.Count -gt 0 -or $unreadableInfs.Count -gt 0)
        }
    }
    return $sorted
}
function Install-DeployPrinterDriver([string]$Model,[string]$InfPath,[string]$LogPath) {
    if(-not (Test-DeployPrinterAdmin)){throw 'Mở TechMaster Deploy bằng quyền Administrator để cài driver.'}
    $spooler=Get-DeploySpoolerState
    if($spooler -ine 'Running'){throw ('Print Spooler chưa chạy hoặc không đọc được trạng thái ('+$(if($spooler){$spooler}else{'không xác định'})+'); chưa cài driver.')}
    if(@(Get-DeployInstalledPrinterDrivers) -ccontains $Model){
        Write-DeployWindowsToolsLog $LogPath 'driver-present' @{Model=$Model;State='Verified'}
        return [pscustomobject]@{Installed=$false;Ready=$true;RebootRequired=$false;State='Verified';States=@('Verified');Model=$Model;Inf='';Hash='';PnputilExitCode=$null;Message=('Driver '+$Model+' đã có trên máy.')}
    }
    if(-not $InfPath){throw ('Máy này chưa có driver '+$Model+'. Bấm Chọn thư mục driver… và chọn bộ driver đã giải nén của hãng.')}
    if(-not (Test-Path -LiteralPath $InfPath -PathType Leaf)){throw ('Không còn file driver: '+$InfPath+'. Chọn lại thư mục driver.')}
    $infItem=Get-Item -LiteralPath $InfPath -ErrorAction Stop
    if($infItem.Attributes -band [IO.FileAttributes]::ReparsePoint){throw ('Không dùng file .inf dạng symlink / reparse point: '+$InfPath)}
    $models=@(Get-DeployPrinterInfModels ((Read-DeployInfText $InfPath)))
    if(@($models | ForEach-Object {$_.Model}) -cnotcontains $Model){throw ('File '+[IO.Path]::GetFileName($InfPath)+' không có model '+$Model+' cho Windows của máy này. Chọn đúng bộ driver.')}
    $hash=(Get-FileHash -LiteralPath $InfPath -Algorithm SHA256).Hash
    Write-DeployWindowsToolsLog $LogPath 'driver-add-request' @{Model=$Model;Inf=$InfPath;Hash=$hash;State='Requested'}
    if((Get-FileHash -LiteralPath $InfPath -Algorithm SHA256).Hash -cne $hash){throw 'File .inf đã thay đổi sau khi kiểm tra SHA-256. Quét lại thư mục driver trước khi cài.'}
    $result=Invoke-DeployPnputil @('/add-driver',$InfPath)
    Write-DeployWindowsToolsLog $LogPath 'driver-pnputil' @{Model=$Model;Inf=$InfPath;Hash=$hash;ExitCode=$result.ExitCode;Output=$result.Output}
    # Only 0 and 3010 mean the package was staged. 259 is ERROR_NO_MORE_ITEMS, not success (B05-R2-01).
    if($result.ExitCode -notin 0,3010){throw ('Windows chưa nhận gói driver (pnputil mã '+$result.ExitCode+'). Driver cần có chữ ký số hợp lệ và đúng kiến trúc; tải lại bộ driver của hãng. Xem nhật ký.')}
    $rebootRequired=($result.ExitCode -eq 3010)
    Write-DeployWindowsToolsLog $LogPath 'driver-staged' @{Model=$Model;Inf=$InfPath;Hash=$hash;State='Staged';ExitCode=$result.ExitCode;RebootRequired=$rebootRequired}
    try{
        Add-PrinterDriver -Name $Model -ErrorAction Stop
    }catch{
        $err=$_.Exception.GetBaseException().Message
        Write-DeployWindowsToolsLog $LogPath 'driver-register-failed' @{Model=$Model;Inf=$InfPath;Hash=$hash;State='Staged';RebootRequired=$rebootRequired;Error=$err}
        throw ('Gói driver đã stage vào Driver Store nhưng đăng ký Print Spooler thất bại ('+$err+'). Gói đã stage được giữ nguyên (không tự xoá).' + $(if($rebootRequired){' Windows yêu cầu khởi động lại.'}else{''}))
    }
    Write-DeployWindowsToolsLog $LogPath 'driver-registered' @{Model=$Model;Inf=$InfPath;Hash=$hash;State='Registered';RebootRequired=$rebootRequired}
    $environment=Get-DeployPrinterEnvironment (Get-DeployPrinterArchitecture)
    if(@(Get-DeployInstalledPrinterDrivers) -cnotcontains $Model){
        Write-DeployWindowsToolsLog $LogPath 'driver-verify-failed' @{Model=$Model;Inf=$InfPath;Hash=$hash;State='Registered';RebootRequired=$rebootRequired}
        throw ('Windows chưa xác nhận driver '+$Model+' ('+$environment+') đã cài trong Print Spooler. Driver đã đăng ký được giữ nguyên (không tự xoá).')
    }
    Write-DeployWindowsToolsLog $LogPath 'driver-installed' @{Model=$Model;Inf=$InfPath;Hash=$hash;State='Verified';ExitCode=$result.ExitCode;RebootRequired=$rebootRequired}
    $msg='Đã cài và xác minh driver '+$Model+' (quyền Administrator, driver có chữ ký).'
    if($rebootRequired){$msg+=' Windows báo cần khởi động lại (mã 3010; app không tự khởi động lại).'}
    [pscustomobject]@{Installed=$true;Ready=$true;RebootRequired=$rebootRequired;State='Verified';States=@('Staged','Registered','Verified');Model=$Model;Inf=$InfPath;Hash=$hash;PnputilExitCode=$result.ExitCode;Message=$msg}
}

# ---------- RPC compatibility ----------
function Get-DeployPrinterRpcView {
    $build=0;try{$build=[int](Get-DeployWindowsToolsIdentity).Build}catch{}
    $setting=Get-DeployPrinterRpcSetting
    $enabled=$setting.Present -and [string]$setting.Kind -eq 'DWord' -and [int]$setting.Value -eq 1
    $backup=Test-Path -LiteralPath (Get-DeployPrinterRpcBackupPath)
    if($build -lt 22621){$text='Máy này là Windows 10 / Windows 11 trước 22H2 (build '+$build+'): đã kết nối qua named pipes, không cần chế độ này.'}
    elseif($enabled){$text='Đang bật: máy này kết nối máy chủ in qua RPC named pipes'+$(if($backup){' (app đã bật, có bản sao lưu để hoàn tác).'}else{' (do chính sách / người khác đặt).'})}
    elseif($setting.Present){$text='Đang đặt RPC qua TCP theo chính sách ('+[string]$setting.Value+').'}
    else{$text='Mặc định Windows 11 22H2+: kết nối máy chủ in qua RPC over TCP (build '+$build+').'}
    [pscustomobject]@{Build=$build;Enabled=[bool]$enabled;Setting=$setting;HasBackup=[bool]$backup;CanEnable=($build -ge 22621 -and -not $enabled);CanUndo=[bool]$backup;Text=$text}
}
function Set-DeployPrinterRpcCompatibility([bool]$Enable,[string]$LogPath) {
    if(-not (Test-DeployPrinterAdmin)){throw 'Mở TechMaster Deploy bằng quyền Administrator để đổi cách kết nối máy chủ in.'}
    $view=Get-DeployPrinterRpcView
    $backupPath=Get-DeployPrinterRpcBackupPath
    Write-DeployWindowsToolsLog $LogPath 'rpc-request' @{Enable=$Enable;Before=$view.Setting;Build=$view.Build;HasBackup=$view.HasBackup}
    if($Enable){
        if($view.Build -lt 22621){return [pscustomobject]@{Message=$view.Text;Kind='Info';Log=$LogPath}}
        if($view.Enabled){return [pscustomobject]@{Message='Chế độ tương thích RPC đã bật; không ghi lại.';Kind='Info';Log=$LogPath}}
        if($view.Setting.Present -and [string]$view.Setting.Kind -ne 'DWord'){throw 'Giá trị RpcUseNamedPipeProtocol đang có kiểu khác DWORD; chưa ghi đè. Kiểm tra Group Policy của máy.'}
        if(-not $view.HasBackup){
            [IO.File]::WriteAllText($backupPath,(([pscustomobject]@{Present=$view.Setting.Present;Value=$view.Setting.Value;Time=(Get-Date).ToString('o')}) | ConvertTo-Json -Compress),[Text.UTF8Encoding]::new($false))
            Write-DeployWindowsToolsLog $LogPath 'rpc-backup' @{Path=$backupPath;State=$view.Setting}
        }
        Set-DeployPrinterRpcSetting ([pscustomobject]@{Present=$true;Value=1})
        $after=Get-DeployPrinterRpcSetting
        if(-not $after.Present -or [int]$after.Value -ne 1){throw 'Windows chưa xác nhận thiết lập RPC.'}
        $message='✓ Đã bật: máy này kết nối máy chủ in qua RPC named pipes (vẫn xác thực tài khoản và mã hoá như trước). Không thay đổi bảo mật của máy chủ in.'
    }else{
        if(-not $view.HasBackup){return [pscustomobject]@{Message='Chưa có bản sao lưu do app tạo; không hoàn tác thiết lập do chính sách / người khác đặt.';Kind='Info';Log=$LogPath}}
        $saved=[IO.File]::ReadAllText($backupPath) | ConvertFrom-Json
        $state=[pscustomobject]@{Present=[bool]$saved.Present;Value=$(if($saved.Present){[int]$saved.Value}else{$null})}
        Set-DeployPrinterRpcSetting $state
        $after=Get-DeployPrinterRpcSetting
        if([bool]$after.Present -ne $state.Present -or ($state.Present -and [int]$after.Value -ne $state.Value)){throw 'Windows chưa xác nhận đã khôi phục thiết lập RPC.'}
        Remove-Item -LiteralPath $backupPath -Force
        $message='✓ Đã hoàn tác: khôi phục cách kết nối máy chủ in như trước khi app bật.'
    }
    Write-DeployWindowsToolsLog $LogPath 'rpc-after' (Get-DeployPrinterRpcSetting)
    try{Restart-DeployPrintSpooler;$message+=' Đã khởi động lại Print Spooler; thử kết nối máy in lại.';$kind='Success'}
    catch{$message+=' Chưa khởi động lại được Print Spooler ('+$_.Exception.GetBaseException().Message+'); khởi động lại máy để áp dụng.';$kind='Attention'}
    Write-DeployWindowsToolsLog $LogPath 'rpc-done' @{Enable=$Enable;Kind=$kind}
    [pscustomobject]@{Message=$message;Kind=$kind;Log=$LogPath}
}

# ---------- Diagnosis (read-only) ----------
function New-DeployPrinterCheck([ValidateSet('Ok','Fail','Warn','Info')][string]$State,[string]$Text) {[pscustomobject]@{State=$State;Text=$Text}}
function Format-DeployPrinterDiagnosis($Checks) {
    $marks=@{Ok='✓';Fail='✗';Warn='!';Info='–'}
    $states=@($Checks | ForEach-Object {$_.State})
    $kind=if($states -contains 'Fail'){'Error'}elseif($states -contains 'Warn'){'Attention'}else{'Success'}
    [pscustomobject]@{Message=(@($Checks | ForEach-Object {$marks[$_.State]+' '+$_.Text}) -join "`n");Kind=$kind}
}
function Get-DeployIpPrinterDiagnosis([string]$Address,$Port) {
    $checks=@()
    $host_=ConvertFrom-DeployPrinterAddress $Address
    $number=ConvertFrom-DeployPrinterPortNumber $Port
    $ping=Test-DeployPing $host_
    $checks+=if($ping){New-DeployPrinterCheck Ok ('Máy in '+$host_+' trả lời ping.')}else{New-DeployPrinterCheck Info ('Máy in '+$host_+' không trả lời ping (nhiều máy in tắt ping; xem kết quả cổng in).')}
    $raw=Test-DeployTcpPort $host_ $number
    $checks+=if($raw){New-DeployPrinterCheck Ok ('Cổng in '+$number+' mở: in trực tiếp qua TCP/IP được, không cần máy chủ in.')}else{New-DeployPrinterCheck Fail ('Chưa kết nối được cổng '+$number+'. Kiểm tra máy in bật, cùng lớp mạng với máy này (IP 192.168.x.y cùng x), IP trên máy in đúng.')}
    $web=Test-DeployTcpPort $host_ 80 800
    if($web){$checks+=New-DeployPrinterCheck Info ('Trang cấu hình máy in: http://'+$host_+' (đổi IP tĩnh, bật Scan to folder ở đây).')}
    $portName=Get-DeployPrinterPortName $host_ $number
    try{
        $existing=@(Get-PrinterPort -ErrorAction Stop | Where-Object {[string]$_.Name -ieq $portName -or [string]$_.PrinterHostAddress -ieq $host_})
        $queues=@(Get-Printer -ErrorAction Stop | Where-Object {$existing.Name -contains [string]$_.PortName})
        if($queues.Count){$checks+=New-DeployPrinterCheck Info ('Máy này đã có máy in dùng địa chỉ này: '+(@($queues | ForEach-Object {$_.Name}) -join ', ')+'.')}
    }catch{$checks+=New-DeployPrinterCheck Warn ('Không đọc được danh sách máy in: '+$_.Exception.GetBaseException().Message)}
    $spooler=Get-DeploySpoolerState
    if($spooler -ne 'Running'){$checks+=New-DeployPrinterCheck Fail ('Dịch vụ Print Spooler trên máy này đang '+$(if($spooler){$spooler}else{'không đọc được'})+'.')}
    $checks
}
# B04-AC04: the non-forced close of a check session is judged by the same contract as the logon test: 0 / 2250 closed or nothing
# left to close; 2401 / 2404 the connection is still used (mapped drive, open files) and was not dropped; any other code is a failure.
function Get-DeployPrinterSessionCloseCheck([string]$Server,$Code) {
    if($null -eq $Code){return (New-DeployPrinterCheck Fail ('Không đọc được kết quả đóng phiên kiểm tra tới '+$Server+'.'))}
    switch([int]$Code){
        0 {return (New-DeployPrinterCheck Info ('Đã đóng phiên kiểm tra tới '+$Server+'.'))}
        2250 {return (New-DeployPrinterCheck Info ('Phiên kiểm tra tới '+$Server+' không còn mở (2250).'))}
        {$_ -in 2401,2404} {return (New-DeployPrinterCheck Warn ('Kết nối tới '+$Server+' vẫn đang được dùng (ổ đĩa mạng / tệp đang mở, mã '+[int]$Code+'): app không ép ngắt nên kết nối đó vẫn còn.'))}
    }
    return (New-DeployPrinterCheck Fail ('Windows không đóng được phiên kiểm tra tới '+$Server+' (mã '+[int]$Code+': '+([ComponentModel.Win32Exception]::new([int]$Code)).Message+'). Đăng xuất rồi đăng nhập lại Windows để đóng kết nối đó.'))
}
function Get-DeploySharePrinterDiagnosis([string]$Path,[string]$Account='',[Security.SecureString]$Password=$null) {
    $checks=@()
    # B04-AC01: a malformed path stops here, before any network call.
    $target=ConvertFrom-DeployPrinterShare $Path
    $server=$target.Server
    # B04-AC02: each signal is reported on its own. Ping is information only; an open port proves only a TCP answer.
    $ping=Test-DeployPing $server
    $checks+=if($ping){New-DeployPrinterCheck Ok ('Máy chủ '+$server+' trả lời ping.')}else{New-DeployPrinterCheck Info ('Máy chủ '+$server+' không trả lời ping (chưa kết luận máy chủ tắt: tường lửa có thể chặn ping).')}
    $smb=Test-DeployTcpPort $server 445
    $checks+=if($smb){New-DeployPrinterCheck Ok 'Cổng 445 (SMB, chia sẻ file và máy in) có trả lời TCP (chưa chứng tỏ máy in chia sẻ tồn tại).'}else{New-DeployPrinterCheck Fail ('Không vào được cổng 445 (SMB) của '+$server+'. Kiểm tra máy chủ bật, cùng mạng, tường lửa cho phép File and Printer Sharing trong mạng Private.')}
    $rpc=Test-DeployTcpPort $server 135
    $checks+=if($rpc){New-DeployPrinterCheck Ok 'Cổng 135 (RPC) có trả lời TCP (chưa chứng tỏ dịch vụ in RPC hoạt động đầy đủ).'}else{New-DeployPrinterCheck Warn 'Cổng 135 (RPC) đóng: Windows 11 22H2+ kết nối máy chủ in qua RPC over TCP sẽ lỗi (thường 0x00000709 / 0x000006ba). Mở tường lửa trên máy chủ, hoặc dùng Chế độ tương thích RPC.'}
    $saved='';try{$saved=[string](Get-DeployShareCredentialUser $server)}catch{$checks+=New-DeployPrinterCheck Warn ('Không đọc được mật khẩu đã lưu cho '+$server+': '+$_.Exception.GetBaseException().Message)}
    $user=([string]$Account).Trim();$session=$false;$loggedOn=$false
    if($Password -and $Password.Length -gt 0){
        # Typed password: log on for this check only; nothing is saved until Kết nối máy in.
        $accountProblem='';try{$user=Assert-DeployPrinterAccount $user}catch{$accountProblem=$_.Exception.Message}
        if($accountProblem){$checks+=New-DeployPrinterCheck Fail ($accountProblem+' Chưa thử đăng nhập.')}
        elseif(-not $smb){$checks+=New-DeployPrinterCheck Info 'Chưa thử mật khẩu và chưa đọc máy chủ vì không vào được cổng 445.'}
        else{
            # B04 R1-01: record whether \\server\IPC$ existed before; only a session proved new is closed afterwards.
            $before=$null;try{$before=Get-DeployServerSessionState $server}catch{$before=[pscustomobject]@{State='Unknown';Code=(Get-DeployPrinterErrorCode $_)}}
            # B04-F1-AC03/AC04: connecting again to a Present session would raise its reference count, so only an Absent one is opened.
            if([string]$before.State -ceq 'Present'){
                $loggedOn=$true
                $checks+=New-DeployPrinterCheck Warn ('PRE_EXISTING / VALIDATION_SKIPPED: Windows đã có sẵn kết nối \\'+$server+'\IPC$ trong phiên đăng nhập này. Mật khẩu vừa nhập chưa được kiểm tra và không được lưu. Máy chủ được đọc bằng kết nối có sẵn; app không đóng kết nối đó.')
            }elseif([string]$before.State -ceq 'Absent'){
                $code=[int](Open-DeployServerSession $server $user $Password)
                if($code -eq 0){
                    $loggedOn=$true;$session=$true
                    $checks+=New-DeployPrinterCheck Ok ('Đăng nhập '+$server+' bằng '+$user+' thành công (chưa lưu; bấm Kết nối máy in để lưu).')
                }
                else{$checks+=New-DeployPrinterCheck Fail (Get-DeployPrinterLogonError $server $code)}
            }else{
                $checks+=New-DeployPrinterCheck Fail ('OWNERSHIP_UNKNOWN / VALIDATION_SKIPPED: không xác định được kết nối \\'+$server+'\IPC$ có sẵn hay không (mã '+[int]$before.Code+'). Chưa thử mật khẩu, chưa đọc máy chủ, chưa lưu gì; app không thay đổi kết nối nào.')
            }
        }
    }elseif($saved){
        $savedProblem='';try{[void](Assert-DeployPrinterAccount $saved)}catch{$savedProblem=$_.Exception.Message}
        if($savedProblem){$checks+=New-DeployPrinterCheck Fail ('Mật khẩu đã lưu cho '+$server+' thuộc tài khoản '+$saved+': '+$savedProblem+' Chưa đọc máy chủ.')}
        else{
        $checks+=New-DeployPrinterCheck Ok ('Đã lưu mật khẩu cho '+$server+' (tài khoản '+$saved+').')
        $loggedOn=[bool]$smb
        if(-not $smb){$checks+=New-DeployPrinterCheck Info 'Chưa đọc máy chủ vì không vào được cổng 445.'}
        else{
            # B04-F1-AC03: the query would use this logon session's connection, so an Unknown state is not queried. Present may be.
            $before=$null;try{$before=Get-DeployServerSessionState $server}catch{$before=[pscustomobject]@{State='Unknown';Code=(Get-DeployPrinterErrorCode $_)}}
            if([string]$before.State -cnotin 'Present','Absent'){
                $loggedOn=$false
                $checks+=New-DeployPrinterCheck Fail ('OWNERSHIP_UNKNOWN / VALIDATION_SKIPPED: không xác định được kết nối \\'+$server+'\IPC$ có sẵn hay không (mã '+[int]$before.Code+'). Chưa đọc máy chủ; mật khẩu đã lưu được giữ nguyên, app không thay đổi kết nối nào.')
            }
        }
        }
    }
    else{$checks+=New-DeployPrinterCheck Info ('Nhập mật khẩu tài khoản trên máy chủ (ví dụ print) rồi bấm Kiểm tra kết nối để thử đăng nhập và đọc driver máy chủ; app không lưu ở bước kiểm tra, không dùng Guest.')}
    $info=$null;$closeCode=$null;$closeError=''
    try{
        if($loggedOn){$info=Get-DeployRemotePrinterInfo $server $target.Share}
    }finally{
        if($session){try{$closeCode=Close-DeployServerSession $server}catch{$closeError=$_.Exception.GetBaseException().Message}}
    }
    if($info){
        $state=switch([string]$info.Status){'Found'{'Ok'}default{'Warn'}}
        $checks+=New-DeployPrinterCheck $state (Get-DeployRemoteQueryText $server $target.Share $info)
    }
    if($session){
        $checks+=if($closeError){New-DeployPrinterCheck Fail ('Lỗi khi đóng phiên kiểm tra tới '+$server+': '+$closeError)}else{Get-DeployPrinterSessionCloseCheck $server $closeCode}
    }
    $local=@();$localProblem=''
    try{$local=@(Get-DeployInstalledPrinterDrivers)}catch{$localProblem=$_.Exception.GetBaseException().Message}
    $arch=Get-DeployPrinterArchitecture
    if($info -and $info.Status -eq 'Found'){
        $remote=[string]$info.Driver
        $checks+=if($localProblem){New-DeployPrinterCheck Warn ('Không đọc được driver trên máy này: '+$localProblem)}
            elseif($local -ccontains $remote){New-DeployPrinterCheck Ok ('Máy này đã có driver cùng tên ('+(Get-DeployPrinterEnvironment $arch)+'): kết nối không cần tải driver.')}
            else{New-DeployPrinterCheck Warn ('Máy này chưa có driver '+$remote+' ('+(Get-DeployPrinterEnvironment $arch)+'). Windows sẽ thử lấy driver từ máy chủ; nếu lỗi (0x00000bcb / 0x000003eb), bấm Chọn thư mục driver… và chọn bộ driver có đúng model này.')}
    }
    $view=Get-DeployPrinterRpcView
    $checks+=New-DeployPrinterCheck $(if($view.Build -ge 22621 -and -not $view.Enabled -and -not $rpc){'Warn'}else{'Info'}) ('Cách kết nối máy chủ in: '+$view.Text)
    try{
        $existing=@(Find-DeploySharedPrinterConnection $target $(if($info){[string]$info.Name}else{''}))
        if($existing.Count){$checks+=New-DeployPrinterCheck Info ('Tài khoản này đã kết nối '+$target.Path+' ('+(@($existing | ForEach-Object {$_.Name}) -join ', ')+').')}
    }catch{$checks+=New-DeployPrinterCheck Warn ('Không đọc được danh sách máy in trên máy này: '+$_.Exception.GetBaseException().Message)}
    $spooler=Get-DeploySpoolerState
    if($spooler -ne 'Running'){$checks+=New-DeployPrinterCheck Fail ('Dịch vụ Print Spooler trên máy này đang '+$(if($spooler){$spooler}else{'không đọc được'})+'.')}
    $checks
}

# ---------- Account test ----------
# The logon and the closing of the test connection are judged separately. A successful logon goes on only when the close
# returned 0, 2250 (nothing left to close), 2401 (open files) or 2404 (device in use); the last two mean Windows did not
# finish the disconnect and are never recorded as success. Any other result, or none, stops before anything is saved.
function Get-DeployPrinterLogonDecision($Test) {
    $logon=[int]$Test.LogonCode
    $cleanup=$null;$class='NOT_ATTEMPTED'
    $ownership=0;$preExisting=$false
    if($null -ne $Test){
        if($Test.PSObject.Properties['OwnershipCode']){$ownership=[int]$Test.OwnershipCode}
        if($Test.PSObject.Properties['PreExisting']){$preExisting=[bool]$Test.PreExisting}
    }
    # B04-F1-AC03: a Present or Unknown IPC$ session means no logon was tried, so nothing may be saved or set up.
    if($preExisting -or $ownership){
        $class=if($preExisting){'VALIDATION_SKIPPED/PRE_EXISTING'}else{'VALIDATION_SKIPPED/OWNERSHIP_UNKNOWN'}
        return [pscustomobject]@{LogonAttempted=$false;LogonCode=$null;CleanupCode=$null;CleanupClass=$class;OwnershipCode=$ownership;SaveCredential=$false;ContinueSetup=$false}
    }
    if($Test.CleanupAttempted){
        $cleanup=[int]$Test.CleanupCode
        $class=switch($cleanup){0{'SUCCESS'}2250{'NO_ACTIVE_CONNECTION'}2401{'ATTENTION/OPEN_FILES'}2404{'ATTENTION/DEVICE_IN_USE'}default{'FAILURE/UNCLASSIFIED'}}
    }
    $go=$logon -eq 0 -and $class -cin 'SUCCESS','NO_ACTIVE_CONNECTION','ATTENTION/OPEN_FILES','ATTENTION/DEVICE_IN_USE'
    [pscustomobject]@{LogonAttempted=$true;LogonCode=$logon;CleanupCode=$cleanup;CleanupClass=$class;OwnershipCode=0;SaveCredential=$go;ContinueSetup=$go}
}
# B04-F1 Case D: 1219 means this computer already uses other credentials for the same server, for example through another share
# while IPC$ is absent. It says nothing about the typed password, and the app changes no existing connection to get around it.
function Get-DeployPrinterLogonError([string]$Server,[int]$Code) {
    if($Code -ne 1219){return (Get-DeployShareLogonError $Code)}
    return ('Xung đột tài khoản trên cùng máy chủ (1219): Windows đang có kết nối khác tới '+$Server+' bằng thông tin đăng nhập khác (ví dụ ổ đĩa mạng hoặc tệp đang mở ở một thư mục chia sẻ khác), nên chưa kiểm tra được mật khẩu vừa nhập. Chưa lưu mật khẩu, chưa cài driver, chưa thêm máy in; app giữ nguyên các kết nối hiện có. Chỉ khi chắc chắn kết nối đó không còn được dùng, ngắt nó bằng công cụ thông thường của Windows rồi thử lại.')
}
# B04-F1 amendment A: what Apply says when IPC$ is not Absent, for a typed or a saved password.
function Get-DeployPrinterSessionBlockError([string]$Server,[bool]$Present,[int]$Code,[bool]$Typed) {
    $account=if($Typed){' Tài khoản và mật khẩu vừa nhập CHƯA được kiểm tra và lần này KHÔNG được lưu.'}else{' Mật khẩu đã lưu cho '+$Server+' CHƯA được kiểm tra; app giữ nguyên, không sửa, không xoá.'}
    $notDone=$account+' Chưa cài driver, chưa thêm máy in.'
    if($Present){
        return ('PRE_EXISTING / VALIDATION_SKIPPED: Windows đã có sẵn một kết nối SMB tới máy chủ '+$Server+' trong phiên đăng nhập Windows này.'+$notDone+' Bạn có thể đóng các ứng dụng / tệp đang dùng thư mục chia sẻ trên máy chủ đó; chỉ khi chắc chắn kết nối không còn được dùng, ngắt kết nối hiện có bằng công cụ thông thường của Windows rồi thử lại. App không tự đóng kết nối đó.')
    }
    return ('OWNERSHIP_UNKNOWN / VALIDATION_SKIPPED: không xác định được máy này đã có kết nối SMB tới máy chủ '+$Server+' hay chưa (mã '+$Code+').'+$notDone+' App không tự đóng hay thay đổi kết nối nào. Thử lại; nếu vẫn lỗi, đăng xuất rồi đăng nhập lại Windows.')
}
function Get-DeployPrinterCleanupError([string]$Server,$Code) {
    $detail=if($null -eq $Code){'không có mã đóng kết nối'}else{'mã '+[int]$Code+': '+([ComponentModel.Win32Exception]::new([int]$Code)).Message}
    return ('Đăng nhập thử vào '+$Server+' thành công nhưng Windows không đóng được kết nối thử ('+$detail+'). Chưa lưu gì và chưa kết nối máy in; mật khẩu đã lưu trước đó (nếu có) được giữ nguyên. Thử lại; nếu vẫn lỗi, đăng xuất rồi đăng nhập lại Windows để đóng kết nối đó.')
}

# ---------- Changes ----------
function Complete-DeployPrinterSetup([string]$Name,[bool]$A4,[bool]$Default,[bool]$TestPage,[string]$LogPath) {
    $lines=@();$problems=@()
    if($A4 -or $Default){
        try{
            $r=Set-DeployPrinterDefaults $Name $A4 $Default $LogPath
            foreach($line in @(([string]$r.Message) -split "`n" | Where-Object {$_})){if($r.Kind -eq 'Success'){$lines+=('✓ '+$line)}else{$problems+=$line}}
        }catch{$problems+=$_.Exception.GetBaseException().Message}
    }
    if($TestPage){
        try{Invoke-DeployPrinterTestPage $Name;$lines+='✓ Đã gửi trang in thử; kiểm tra giấy ra ở máy in.';Write-DeployWindowsToolsLog $LogPath 'test-page' $Name}
        catch{$problems+=('Trang in thử: '+$_.Exception.GetBaseException().Message)}
    }
    [pscustomobject]@{Lines=$lines;Problems=$problems}
}
# B03: Standard TCP/IP port + queue for a printer with its own LAN port. The driver must already be registered in
# the Print Spooler (Get-PrinterDriver); nothing here stages, installs or updates a driver. Every check that can
# refuse the request runs before the first port or queue is created, and nothing that already existed is changed.
# Get-PrinterPort exposes Protocol as an enum (text RAW / LPR); the native numeric form is 1 = RAW, 2 = LPR. Both are accepted;
# a missing, unreadable or any other value gives '' and is never treated as RAW.
function ConvertTo-DeployPrinterPortProtocol($Value) {
    if($null -eq $Value){return ''}
    $text=([string]$Value).Trim()
    if($text -ceq 'RAW' -or $text -ceq '1'){return 'RAW'}
    if($text -ceq 'LPR' -or $text -ceq '2'){return 'LPR'}
    return ''
}
function Get-DeployPrinterPortState([string]$PortName,[string]$HostAddress,[int]$Number) {
    $found=@(Get-PrinterPort -ErrorAction Stop | Where-Object {[string]$_.Name -ieq $PortName})
    if(-not $found.Count){return [pscustomobject]@{Exists=$false;Matches=$false;Detail=''}}
    $actualHost=[string]$found[0].PrinterHostAddress
    $actualNumber=0;[void][int]::TryParse([string]$found[0].PortNumber,[ref]$actualNumber)
    # B03 creates RAW ports with SNMP off. Reuse needs a positive reading of both; anything else (LPR, SNMP on, unreadable) is refused.
    $protocolRaw=[string]$found[0].Protocol
    $protocol=ConvertTo-DeployPrinterPortProtocol $found[0].Protocol
    $snmpValue=$found[0].SNMPEnabled
    $snmpKnown=$snmpValue -is [bool]
    $snmpText=if($snmpKnown){if($snmpValue){'SNMP bật'}else{'SNMP tắt'}}else{'SNMP không đọc được'}
    $same=$actualHost -ieq $HostAddress -and $actualNumber -eq $Number -and $protocol -ceq 'RAW' -and $snmpKnown -and -not $snmpValue
    [pscustomobject]@{Exists=$true;Matches=[bool]$same;Detail=('địa chỉ '+$(if($actualHost){$actualHost}else{'không đọc được'})+', cổng '+$(if($actualNumber){$actualNumber}else{'không đọc được'})+', giao thức '+$(if($protocol){$protocol}elseif($protocolRaw){'không xác định ('+$protocolRaw+')'}else{'không đọc được'})+', '+$snmpText)}
}
# A log that cannot be written must never stop a port or queue step or its rollback: the failure is collected and reported instead.
function Write-DeployPrinterLogSafe([string]$LogPath,[string]$Event,$Data,$Warnings) {
    try{Write-DeployWindowsToolsLog $LogPath $Event $Data}
    catch{if($null -ne $Warnings){[void]$Warnings.Add('Không ghi được nhật ký '+$Event+' ('+$_.Exception.GetBaseException().Message+')')}}
}
# Removes a port this run created, and only while no queue uses it. A skipped or failed removal is reported, never forced.
function Remove-DeployCreatedPrinterPort([string]$PortName,[string]$LogPath,$Warnings=$null) {
    $status='';$detail='';$users=$null
    try{$users=@(Get-Printer -ErrorAction Stop | Where-Object {[string]$_.PortName -ieq $PortName})}
    catch{$status='Failed';$detail='không kiểm tra được máy in nào đang dùng cổng '+$PortName+' ('+$_.Exception.GetBaseException().Message+'); không xoá, kiểm tra trong Print Management'}
    if(-not $status){
        if($users.Count){$status='SkippedInUse';$detail='cổng đang được máy in '+(@($users | ForEach-Object {$_.Name}) -join ', ')+' dùng nên không xoá'}
        else{
            try{Remove-PrinterPort -Name $PortName -ErrorAction Stop;$status='Succeeded';$detail='đã xoá cổng '+$PortName+' do lần chạy này tạo'}
            catch{$status='Failed';$detail='không xoá được cổng '+$PortName+' ('+$_.Exception.GetBaseException().Message+'); không ép xoá, kiểm tra trong Print Management'}
        }
    }
    Write-DeployPrinterLogSafe $LogPath 'port-rollback' @{Port=$PortName;Status=$status;Detail=$detail} $Warnings
    [pscustomobject]@{Status=$status;Detail=$detail}
}
function Add-DeployIpPrinter([string]$Address,$Port,[string]$Name,[string]$Driver,[bool]$A4,[bool]$Default,[bool]$TestPage,[string]$LogPath) {
    # ---- Preflight (read-only) ----
    if(-not (Test-DeployPrinterAdmin)){throw 'Mở TechMaster Deploy bằng quyền Administrator để thêm máy in.'}
    $host_=ConvertFrom-DeployPrinterAddress $Address
    $number=ConvertFrom-DeployPrinterPortNumber $Port
    $queue=Assert-DeployPrinterName $Name
    $model=([string]$Driver).Trim()
    if(-not $model){throw 'Chọn driver máy in đã đăng ký trong Print Spooler.'}
    $registered=@()
    try{$registered=@(Get-DeployInstalledPrinterDrivers)}catch{throw ('Không đọc được danh sách driver của Print Spooler ('+$_.Exception.GetBaseException().Message+'); chưa tạo cổng hay máy in nào.')}
    $driverName=[string]@($registered | Where-Object {[string]$_ -ieq $model})[0]
    if(-not $driverName){throw ('Driver '+$model+' chưa đăng ký trong Print Spooler của máy này. Bước này không cài driver; cài driver trước rồi thử lại. Chưa tạo cổng hay máy in nào.')}
    $portName=Get-DeployPrinterPortName $host_ $number
    $portState=Get-DeployPrinterPortState $portName $host_ $number
    if($portState.Exists -and -not $portState.Matches){throw ('Cổng '+$portName+' đã có nhưng trỏ tới '+$portState.Detail+', khác '+$host_+':'+$number+'; không ghi đè. Kiểm tra lại trong Print Management. Chưa tạo gì.')}
    $existing=@(Get-Printer -ErrorAction Stop | Where-Object {[string]$_.Name -ieq $queue})
    $reuseQueue=$false
    if($existing.Count){
        if([string]$existing[0].PortName -ieq $portName -and [string]$existing[0].DriverName -ieq $driverName){$reuseQueue=$true;$queue=[string]$existing[0].Name;$driverName=[string]$existing[0].DriverName}
        else{throw ('Tên '+$queue+' đã được máy in khác dùng (cổng '+$existing[0].PortName+', driver '+$existing[0].DriverName+'); không ghi đè. Đặt tên khác. Chưa tạo gì.')}
    }
    Write-DeployWindowsToolsLog $LogPath 'ip-request' @{Address=$host_;Port=$number;Name=$queue;Driver=$driverName;PortExists=$portState.Exists;QueueExists=$reuseQueue;A4=$A4;Default=$Default;TestPage=$TestPage}
    $lines=@();$problems=@();$logWarn=New-Object Collections.ArrayList
    # A failed probe means no TCP answer, not proof the printer is off; the queue is still created.
    $reachable=Test-DeployTcpPort $host_ $number
    Write-DeployWindowsToolsLog $LogPath 'ip-reachable' @{Address=$host_;Port=$number;Reachable=$reachable}
    if(-not $reachable){$problems+=('Không nhận được phản hồi TCP từ '+$host_+':'+$number+' (chưa kết luận máy in đang tắt: có thể máy in tắt, sai IP/cổng hoặc bị chặn); hàng đợi vẫn được tạo, in được khi máy in trả lời.')}
    # ---- Port and queue ----
    $createdPort=$false;$queueCreated=$false
    try{
        if($portState.Exists){$lines+=('✓ Dùng lại cổng TCP/IP '+$portName+' (cùng địa chỉ và cổng).')}
        else{
            Add-PrinterPort -Name $portName -PrinterHostAddress $host_ -PortNumber $number -ErrorAction Stop
            $createdPort=$true
            Write-DeployPrinterLogSafe $LogPath 'port-added' @{Port=$portName;Address=$host_;Number=$number} $logWarn
            $check=Get-DeployPrinterPortState $portName $host_ $number
            if(-not $check.Matches){throw ('Windows chưa xác nhận cổng '+$portName+' đúng '+$host_+':'+$number+'.')}
            $lines+=('✓ Đã tạo cổng Standard TCP/IP '+$portName+' (RAW '+$number+', không bật SNMP để tránh báo Offline sai).')
        }
        if($reuseQueue){$lines+=('✓ Máy in '+$queue+' đã có với cùng cổng và driver; không tạo lại.')}
        else{
            Add-Printer -Name $queue -DriverName $driverName -PortName $portName -ErrorAction Stop
            $queueCreated=$true
        }
    }catch{
        $primary=$_.Exception.GetBaseException().Message
        Write-DeployPrinterLogSafe $LogPath 'queue-failed' @{Name=$queue;Port=$portName;CreatedPort=$createdPort;Error=$primary} $logWarn
        $cleanup='Cổng '+$portName+' đã có từ trước: giữ nguyên.'
        if($createdPort){$cleanup='Dọn cổng: '+(Remove-DeployCreatedPrinterPort $portName $LogPath $logWarn).Detail+'.'}
        throw ('Không tạo được máy in '+$queue+': '+$primary+' '+$cleanup+$(if($logWarn.Count){' '+($logWarn -join '; ')+'.'}else{''}))
    }
    # ---- Read-back: the spooler must show this exact queue, driver and port ----
    $back=@(Get-Printer -ErrorAction Stop | Where-Object {[string]$_.Name -ieq $queue})
    if($back.Count -ne 1 -or [string]$back[0].Name -cne $queue -or [string]$back[0].DriverName -cne $driverName -or [string]$back[0].PortName -cne $portName){
        $seen=if($back.Count -eq 1){'tên '+$back[0].Name+', driver '+$back[0].DriverName+', cổng '+$back[0].PortName}else{'tìm thấy '+$back.Count+' máy in'}
        Write-DeployPrinterLogSafe $LogPath 'readback-mismatch' @{Name=$queue;Driver=$driverName;Port=$portName;Seen=$seen} $logWarn
        throw ('Windows chưa xác nhận máy in '+$queue+' đúng driver '+$driverName+' và cổng '+$portName+' ('+$seen+'). Không xoá gì; kiểm tra trong Print Management.')
    }
    if($queueCreated){Write-DeployPrinterLogSafe $LogPath 'printer-added' @{Name=$queue;Driver=$driverName;Port=$portName} $logWarn}
    if(-not $reuseQueue){$lines+=('✓ Đã thêm máy in '+$queue+' → '+$host_+' và xác nhận lại trong Print Spooler (driver '+$driverName+', cổng '+$portName+').')}
    $done=Complete-DeployPrinterSetup $queue $A4 $Default $TestPage $LogPath
    $lines+=$done.Lines;$problems+=$done.Problems;$problems+=@($logWarn)
    $lines+=@($problems | ForEach-Object {'✗ '+$_})
    if($problems.Count){$lines+='! Máy in '+$queue+' đã tạo và xác nhận được giữ lại; chỉ các mục ✗ ở trên chưa hoàn tất (thành công một phần).'}
    [pscustomobject]@{Message=($lines -join "`n");Kind=$(if($problems.Count){'Attention'}else{'Success'});Log=$LogPath}
}
function Get-DeployPrinterContext([string]$RemoteDriver='',[bool]$LocalDriver=$false,[string]$RemoteQuery='') {
    $arch='';try{$arch=Get-DeployPrinterArchitecture}catch{}
    $view=$null;try{$view=Get-DeployPrinterRpcView}catch{}
    if(-not $view){return [pscustomobject]@{Build=0;Architecture=$arch;RpcNamedPipes=$false;RemoteDriver=$RemoteDriver;LocalDriver=$LocalDriver;RemoteQuery=$RemoteQuery}}
    [pscustomobject]@{Build=$view.Build;Architecture=$arch;RpcNamedPipes=$view.Enabled;RemoteDriver=$RemoteDriver;LocalDriver=$LocalDriver;RemoteQuery=$RemoteQuery}
}
# B04-AC08: what this run changed and still keeps on the computer. Nothing here is rolled back: Credential Manager cannot return the
# old secret, and a driver or connection made by this run is kept.
function Get-DeploySharePartialText($Done) {
    $kept=@()
    if($Done.Credential){$kept+=$Done.Credential}
    if($Done.Driver){$kept+=$Done.Driver}
    if($Done.Connection){$kept+=$Done.Connection}
    if(-not $kept.Count){return 'Lần chạy này chưa thay đổi gì trên máy (chưa lưu mật khẩu, chưa cài driver, chưa kết nối máy in).'}
    return ('Đã hoàn thành và vẫn còn trên máy (app không hoàn tác): '+($kept -join '; ')+'.')
}
function New-DeploySharePrinterFailure($Lines,[string]$Failure,$Problems,$Done) {
    ((@($Lines)+@('✗ '+$Failure)+@($Problems | ForEach-Object {'✗ '+$_})+@('! '+(Get-DeploySharePartialText $Done))) -join "`n")
}
function Connect-DeploySharedPrinter([string]$Path,[string]$Account,[Security.SecureString]$Password,[string]$Driver,[string]$InfPath,[bool]$Default,[bool]$TestPage,[string]$LogPath) {
    # ---- Preflight (no network, nothing written) ----
    $target=ConvertFrom-DeployPrinterShare $Path
    if(-not (Test-DeployPrinterAdmin)){throw 'Mở TechMaster Deploy bằng quyền Administrator để cài driver và kết nối máy in.'}
    Assert-DeployConnectUser
    $user=([string]$Account).Trim()
    $hasPassword=$Password -and $Password.Length -gt 0
    if($hasPassword){$user=Assert-DeployPrinterAccount $user}
    $arch=Get-DeployPrinterArchitecture
    $build=0;try{$build=[int](Get-DeployPrinterRpcView).Build}catch{}
    Write-DeployWindowsToolsLog $LogPath 'share-request' @{Path=$target.Path;Server=$target.Server;Share=$target.Share;User=$user;NewPassword=[bool]$hasPassword;Driver=$Driver;Inf=$InfPath;Default=$Default;TestPage=$TestPage;Build=$build;Architecture=$arch}
    $lines=@();$problems=@();$done=[pscustomobject]@{Credential='';Driver='';Connection=''}
    # ---- SMB 445 (B04-AC02): no answer, no logon, nothing saved ----
    $smb=Test-DeployTcpPort $target.Server 445
    Write-DeployWindowsToolsLog $LogPath 'share-smb' @{Server=$target.Server;Port=445;Reachable=[bool]$smb}
    if(-not $smb){throw ('Không vào được cổng 445 (SMB) của '+$target.Server+'; chưa kết luận máy chủ đang tắt: tên máy / IP có thể sai, máy chưa cùng mạng hoặc tường lửa chặn File and Printer Sharing. Chưa thử đăng nhập, chưa lưu mật khẩu, chưa cài driver, chưa kết nối máy in.')}
    # ---- Session state (B04-F1-AC03): with a typed or a saved password, Apply goes on only when IPC$ is Absent ----
    $before=$null;try{$before=Get-DeployServerSessionState $target.Server}catch{$before=[pscustomobject]@{State='Unknown';Code=(Get-DeployPrinterErrorCode $_)}}
    Write-DeployWindowsToolsLog $LogPath 'session-gate' @{Stage='SessionGate';Server=$target.Server;CredentialSource=$(if($hasPassword){'Typed'}else{'Saved'});State=[string]$before.State;Code=[int]$before.Code}
    if([string]$before.State -cne 'Absent'){throw (Get-DeployPrinterSessionBlockError $target.Server ([string]$before.State -ceq 'Present') ([int]$before.Code) ([bool]$hasPassword))}
    # ---- Account (B04-AC03) ----
    if($hasPassword){
        $decision=Get-DeployPrinterLogonDecision (Test-DeployServerLogon $target.Server $user $Password)
        # Recorded before anything is saved; a log that cannot be written stops the flow here.
        Write-DeployWindowsToolsLog $LogPath 'logon-test' @{Stage='Logon';Server=$target.Server;User=$user;LogonAttempted=$decision.LogonAttempted;LogonCode=$decision.LogonCode;CleanupCode=$decision.CleanupCode;CleanupClass=$decision.CleanupClass;OwnershipCode=$decision.OwnershipCode;SaveCredential=$decision.SaveCredential;ContinueSetup=$decision.ContinueSetup}
        # The native gate checks the state again right before connecting.
        if(-not $decision.LogonAttempted){throw (Get-DeployPrinterSessionBlockError $target.Server ($decision.CleanupClass -ceq 'VALIDATION_SKIPPED/PRE_EXISTING') $decision.OwnershipCode $true)}
        if($decision.LogonCode -ne 0){throw (Get-DeployPrinterLogonError $target.Server $decision.LogonCode)}
        if(-not $decision.SaveCredential){throw (Get-DeployPrinterCleanupError $target.Server $decision.CleanupCode)}
        $previous='';try{$previous=[string](Get-DeployShareCredentialUser $target.Server)}catch{}
        Save-DeployShareCredential $target.Server $user $Password
        if([string](Get-DeployShareCredentialUser $target.Server) -cne $user){throw ('Windows chưa xác nhận mật khẩu đã lưu cho '+$target.Server+'; chưa cài driver, chưa kết nối máy in. Mật khẩu cũ (nếu có) không đọc lại được nên không khôi phục được; kiểm tra Credential Manager.')}
        $done.Credential='mật khẩu '+$user+' cho '+$target.Server+' trong Credential Manager'+$(if($previous){' (thay cho tài khoản đã lưu '+$previous+')'}else{''})
        $lines+=('✓ Đăng nhập '+$target.Server+' bằng '+$user+' thành công; đã lưu mật khẩu vào Credential Manager của '+(Get-DeployCurrentUserName)+'.')
        if($decision.CleanupClass -like 'ATTENTION/*'){$lines+=('! Kết nối thử tới '+$target.Server+' vẫn đang được dùng bởi ổ đĩa mạng / tệp đang mở (mã '+$decision.CleanupCode+'); app không ép ngắt nên kết nối đó vẫn còn.')}
        # The save is already verified and is not rolled back (the old password cannot be restored). A record that
        # cannot be written is reported to the user instead of aborting a setup that is partly done.
        try{Write-DeployWindowsToolsLog $LogPath 'credential-saved' @{Server=$target.Server;User=$user;Replaced=$previous}}
        catch{$problems+=('Không ghi được nhật ký lưu mật khẩu ('+$_.Exception.GetBaseException().Message+'). Mật khẩu mới đã lưu và được giữ, không hoàn tác; việc kết nối máy in vẫn tiếp tục.')}
    }else{
        $saved=[string](Get-DeployShareCredentialUser $target.Server)
        if(-not $saved){throw ('Chưa có mật khẩu đã lưu cho '+$target.Server+'. Nhập tài khoản có mật khẩu trên máy chủ (ví dụ print, tạo ở Mạng LAN & chia sẻ → Tài khoản chia sẻ LAN). App không kết nối kiểu Guest / không mật khẩu.')}
        # B04 R1-03: the saved account obeys the same rule as a typed one; a saved Guest is not used and nothing is changed.
        try{[void](Assert-DeployPrinterAccount $saved)}catch{throw ('Mật khẩu đã lưu cho '+$target.Server+' thuộc tài khoản '+$saved+': '+$_.Exception.Message+' Chưa đọc máy chủ, chưa lưu, chưa kết nối máy in.')}
        $lines+=('✓ Dùng mật khẩu đã lưu cho '+$target.Server+' (tài khoản '+$saved+').')
    }
    # ---- Server printer and driver (B04-AC05) ----
    $info=Get-DeployRemotePrinterInfo $target.Server $target.Share
    Write-DeployWindowsToolsLog $LogPath 'remote-query' @{Server=$target.Server;Share=$target.Share;Status=$info.Status;Driver=$info.Driver;Name=$info.Name;Code=$(if($info.Code){Format-DeployPrinterCode $info.Code}else{''});Kind=$info.Kind;Error=$info.Error}
    $queryText=Get-DeployRemoteQueryText $target.Server $target.Share $info
    if($info.Status -eq 'NotFound'){throw (New-DeploySharePrinterFailure $lines $queryText $problems $done)}
    $remote=[string]$info.Driver
    if($remote){$lines+=('✓ Máy chủ dùng driver '+$remote+'.')}else{$lines+=('! '+$queryText)}
    $model=([string]$Driver).Trim()
    if($remote -and $model -and $model -cne $remote){throw (New-DeploySharePrinterFailure $lines ('Máy chủ dùng driver '+$remote+', khác driver đã chọn ('+$model+'). Kết nối máy in share cần đúng tên driver như máy chủ: chọn Tự động hoặc model '+$remote+'. Chưa cài driver, chưa kết nối máy in.') $problems $done)}
    if(-not $model){$model=$remote}
    $installed=@()
    try{$installed=@(Get-DeployInstalledPrinterDrivers)}catch{throw (New-DeploySharePrinterFailure $lines ('Không đọc được danh sách driver của Print Spooler ('+$_.Exception.GetBaseException().Message+'); chưa cài driver, chưa kết nối máy in.') $problems $done)}
    $hasLocal=$false
    if($model){
        if($installed -ccontains $model){$hasLocal=$true;$lines+=('✓ Máy này đã có driver '+$model+'.')}
        elseif($InfPath){
            # A driver is installed only when it is the one the server was read to use (B04-AC05); never on a guess.
            if(-not $remote){throw (New-DeploySharePrinterFailure $lines ('Chưa đọc được driver trên máy chủ nên không xác minh được '+$model+' là driver máy chủ dùng; app không cài driver theo phỏng đoán. Bấm Kiểm tra kết nối, khắc phục lỗi đọc máy chủ rồi thử lại. Chưa cài driver, chưa kết nối máy in.') $problems $done)}
            try{$driverResult=Install-DeployPrinterDriver $model $InfPath $LogPath}
            catch{
                $why=$_.Exception.GetBaseException().Message
                Write-DeployWindowsToolsLog $LogPath 'share-driver-failed' @{Stage='DriverInstall';Driver=$model;Inf=$InfPath;Error=$why}
                throw (New-DeploySharePrinterFailure $lines ('Bước cài driver (B05): '+$why+' Chưa kết nối máy in.') $problems $done)
            }
            $hasLocal=$true
            if($driverResult.Installed){$done.Driver='driver '+$model+' đã cài bằng quyền Administrator'}
            $lines+=('✓ '+$driverResult.Message)
        }else{$lines+=('– Máy này chưa có driver '+$model+'; Windows lấy driver từ máy chủ bằng quyền Administrator của app.')}
    }
    # ---- Connection (B04-AC06): read back exactly one connection; an existing one is never replaced ----
    $existing=@(Find-DeploySharedPrinterConnection $target $info.Name)
    if($existing.Count -gt 1){throw (New-DeploySharePrinterFailure $lines ('Máy này đã có '+$existing.Count+' máy in trỏ tới '+$target.Path+' ('+(@($existing | ForEach-Object {$_.Name}) -join ', ')+'); app không xoá hay tạo thêm. Kiểm tra trong Printers & scanners.') $problems $done)}
    if($existing.Count -eq 1){$lines+=('✓ Tài khoản này đã kết nối '+$target.Path+' ('+$existing[0].Name+'); không tạo lại.')}
    else{
        try{Add-Printer -ConnectionName $target.Path -ErrorAction Stop}
        catch{
            $code=Get-DeployPrinterErrorCode $_
            $context=Get-DeployPrinterContext $remote $hasLocal $(if($info.Status -eq 'Failed'){[string]$info.Kind+$(if($info.Code){' '+(Format-DeployPrinterCode $info.Code)}else{''})}else{''})
            Write-DeployWindowsToolsLog $LogPath 'connect-failed' @{Stage='AddPrinter';Path=$target.Path;Code=$code;Hex=(Format-DeployPrinterCode $code);Error=$_.Exception.GetBaseException().Message;Smb=[bool]$smb;RemoteQuery=$info.Status;RemoteQueryCode=$info.Code;RemoteDriver=$remote;LocalDriver=$hasLocal;Build=$context.Build;Architecture=$context.Architecture;RpcNamedPipes=$context.RpcNamedPipes}
            # Keep what already worked (password, driver) on screen above the failure.
            throw (New-DeploySharePrinterFailure $lines ('Bước kết nối máy in (Add-Printer): '+(Get-DeployPrinterErrorText $code $context)) $problems $done)
        }
        $back=@(Find-DeploySharedPrinterConnection $target $info.Name)
        if($back.Count -ne 1){
            Write-DeployWindowsToolsLog $LogPath 'connect-readback-mismatch' @{Stage='ReadBack';Path=$target.Path;Found=@($back | ForEach-Object {[string]$_.Name})}
            $done.Connection='kết nối '+$target.Path+' có thể đã được Windows tạo'
            throw (New-DeploySharePrinterFailure $lines ('Windows chưa xác nhận đúng một kết nối '+$target.Path+' (tìm thấy '+$back.Count+'). Không xoá gì; kiểm tra trong Printers & scanners.') $problems $done)
        }
        $done.Connection='kết nối '+$back[0].Name
        Write-DeployWindowsToolsLog $LogPath 'connected' @{Path=$target.Path;Name=[string]$back[0].Name}
        $lines+=('✓ Đã kết nối '+$target.Path+' cho tài khoản Windows đang dùng máy.')
    }
    # Windows keeps its own spelling of the connection name; later steps match the queue exactly.
    $queue=[string]@(Find-DeploySharedPrinterConnection $target $info.Name)[0].Name
    $done2=Complete-DeployPrinterSetup $queue $false $Default $TestPage $LogPath
    $lines+=$done2.Lines;$problems+=$done2.Problems
    $lines+=@($problems | ForEach-Object {'✗ '+$_})
    if($problems.Count){$lines+=('! Máy in '+$queue+' đã kết nối và xác nhận được giữ lại; chỉ các mục ✗ ở trên chưa hoàn tất (thành công một phần).')}
    [pscustomobject]@{Message=($lines -join "`n");Kind=$(if($problems.Count){'Attention'}else{'Success'});Log=$LogPath}
}

# ---------- Worker entry ----------
function Invoke-DeployPrinterConnectAction([ValidateSet('Inspect','Scan','InstallDriver','Diagnose','Apply','RpcEnable','RpcUndo')][string]$Action,$Payload,[string]$LogPath) {
    switch($Action){
        'Inspect' {
            $drivers=@();$problem=''
            try{$drivers=@(Get-DeployInstalledPrinterDrivers)}catch{$problem=$_.Exception.GetBaseException().Message}
            return [pscustomobject]@{Message=$(if($problem){'Không đọc được danh sách driver: '+$problem}else{''});Kind=$(if($problem){'Attention'}else{'Info'});Drivers=$drivers;Rpc=(Get-DeployPrinterRpcView);Log=''}
        }
        'Scan' {
            $scan=Get-DeployPrinterDriverPackages ([string]$Payload.Folder) -IncludeDiagnostics
            $packages=@($scan.Packages)
            Write-DeployWindowsToolsLog $LogPath 'scan' @{Folder=[string]$Payload.Folder;Models=$packages.Count;UnreadablePaths=$scan.UnreadablePaths.Count;UnreadableInfs=$scan.UnreadableInfs.Count;SkippedReparse=$scan.SkippedReparse.Count;Incomplete=$scan.Incomplete}
            $message=if($scan.Incomplete -and -not $packages.Count){
                'Quét chưa đầy đủ ('+($scan.UnreadablePaths.Count+$scan.UnreadableInfs.Count)+' đường dẫn / tệp .inf không đọc được); chưa thể kết luận thư mục không có driver. Kiểm tra quyền truy cập hoặc chọn đúng thư mục model.'
            }elseif($scan.Incomplete){
                'Tìm thấy '+$packages.Count+' model máy in, nhưng có '+($scan.UnreadablePaths.Count+$scan.UnreadableInfs.Count)+' đường dẫn / tệp .inf không đọc được (quét chưa đầy đủ). Chọn đúng model hoặc kiểm tra lại thư mục.'
            }elseif($packages.Count){
                'Tìm thấy '+$packages.Count+' model máy in trong thư mục driver. Chọn đúng model trong danh sách Driver.'
            }else{
                'Không có driver máy in cho Windows của máy này trong thư mục đã chọn. Giải nén bộ driver của hãng (file .exe / .zip) rồi chọn thư mục có file .inf.'
            }
            $kind=if($scan.Incomplete){'Attention'}elseif($packages.Count){'Success'}else{'Attention'}
            return [pscustomobject]@{Message=$message;Kind=$kind;Packages=$packages;Incomplete=$scan.Incomplete;UnreadablePaths=$scan.UnreadablePaths;UnreadableInfs=$scan.UnreadableInfs;Log=$LogPath}
        }
        'InstallDriver' {
            $r=Install-DeployPrinterDriver ([string]$Payload.Driver) ([string]$Payload.Inf) $LogPath
            $drivers=@();try{$drivers=@(Get-DeployInstalledPrinterDrivers)}catch{}
            return [pscustomobject]@{Message=$r.Message;Kind=$(if($r.RebootRequired){'Attention'}else{'Success'});Drivers=$drivers;InstalledModel=[string]$Payload.Driver;Ready=$r.Ready;RebootRequired=$r.RebootRequired;Log=$LogPath}
        }
        'Diagnose' {
            $checks=if($Payload.Mode -eq 'Ip'){Get-DeployIpPrinterDiagnosis $Payload.Address $Payload.Port}else{Get-DeploySharePrinterDiagnosis $Payload.Path ([string]$Payload.Account) $Payload.Password}
            Write-DeployWindowsToolsLog $LogPath 'diagnosis' @{Mode=$Payload.Mode;Checks=@($checks)}
            $view=Format-DeployPrinterDiagnosis $checks
            return [pscustomobject]@{Message=$view.Message;Kind=$view.Kind;Log=$LogPath}
        }
        'Apply' {
            $result=if($Payload.Mode -eq 'Ip'){Add-DeployIpPrinter $Payload.Address $Payload.Port $Payload.Name $Payload.Driver ([bool]$Payload.A4) ([bool]$Payload.Default) ([bool]$Payload.TestPage) $LogPath}
                else{Connect-DeploySharedPrinter $Payload.Path $Payload.Account $Payload.Password $Payload.Driver $Payload.Inf ([bool]$Payload.Default) ([bool]$Payload.TestPage) $LogPath}
            $drivers=@();try{$drivers=@(Get-DeployInstalledPrinterDrivers)}catch{}
            return [pscustomobject]@{Message=$result.Message;Kind=$result.Kind;Drivers=$drivers;Log=$LogPath}
        }
        'RpcEnable' {$r=Set-DeployPrinterRpcCompatibility $true $LogPath;return [pscustomobject]@{Message=$r.Message;Kind=$r.Kind;Rpc=(Get-DeployPrinterRpcView);Log=$LogPath}}
        'RpcUndo' {$r=Set-DeployPrinterRpcCompatibility $false $LogPath;return [pscustomobject]@{Message=$r.Message;Kind=$r.Kind;Rpc=(Get-DeployPrinterRpcView);Log=$LogPath}}
    }
}
