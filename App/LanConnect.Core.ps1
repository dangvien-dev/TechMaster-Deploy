# Client side of LAN sharing: test the account once, save it in Windows Credential Manager for the signed-in
# user, then add a desktop shortcut and, if asked, a drive letter Windows reconnects at sign-in. The user then
# opens the share without typing the password; the app never writes the password anywhere itself.
. (Join-Path $PSScriptRoot 'Windows.Tools.ps1')
function Initialize-DeployConnectNative {
    if(-not ('TechMaster.LanConnectNative' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'LanConnect.Native.cs')}
}
# Code = Win32 result of the logon (0 = success); CleanupProblem = 0, or the Win32 code of a failed close of the test connection.
function Test-DeployShareLogon([string]$Unc,[string]$User,[Security.SecureString]$Password) {Initialize-DeployConnectNative;[TechMaster.LanConnectNative]::TestConnectionChecked($Unc,$User,$Password)}
function Save-DeployShareCredential([string]$Server,[string]$User,[Security.SecureString]$Password) {Initialize-DeployConnectNative;[TechMaster.LanConnectNative]::SavePassword($Server,$User,$Password)}
function Get-DeployShareCredentialUser([string]$Server) {Initialize-DeployConnectNative;[TechMaster.LanConnectNative]::SavedUser($Server)}
function Remove-DeployShareCredential([string]$Server) {Initialize-DeployConnectNative;[TechMaster.LanConnectNative]::DeletePassword($Server)}
function ConvertFrom-DeployShareUnc([string]$Path) {
    $value=([string]$Path).Trim().Replace('/','\').TrimEnd('\')
    if($value -notmatch '^\\\\([^\\\s]+)\\([^\\]+)(\\.*)?$'){throw 'Nhập đường dẫn dạng \\TÊN-MÁY\TênChiaSẻ hoặc \\192.168.1.10\TênChiaSẻ.'}
    $server=$Matches[1];$share=$Matches[2];$sub=[string]$Matches[3]
    if($server -match '[<>"|*?:\x00-\x1f\x7f]' -or $server -match '^\.+$'){throw 'Tên máy / IP không hợp lệ.'}
    foreach($part in @($share)+@($sub.Split('\') | Where-Object {$_})){
        if($part -match '[<>"|*?:\x00-\x1f\x7f]' -or $part -match '^\.+$'){throw 'Tên thư mục chia sẻ không hợp lệ: không dùng các ký tự < > " | * ? : và không dùng . hoặc ..'}
    }
    [pscustomobject]@{Server=$server;Share=$share;Unc=$value}
}
function Get-DeployShareLogonError([int]$Code) {
    switch($Code){
        5 {return 'Tài khoản chưa có quyền vào thư mục này (5). Cấp quyền ở Chia sẻ thư mục trên máy chia sẻ.'}
        53 {return 'Không tìm thấy máy chia sẻ (53). Kiểm tra tên máy / IP, cùng mạng LAN và tường lửa trên máy chia sẻ.'}
        {$_ -in 64,121,1231} {return ('Máy chia sẻ không phản hồi ('+$Code+'). Kiểm tra máy đang bật, cùng mạng LAN và tường lửa trên máy chia sẻ cho phép chia sẻ tệp.')}
        67 {return 'Máy chia sẻ không có thư mục chia sẻ tên này, hoặc máy chia sẻ đang tắt / không tới được (67). Kiểm tra tên thư mục chia sẻ, máy chia sẻ đang bật và cùng mạng LAN.'}
        86 {return 'Sai mật khẩu (86).'}
        1219 {return 'Máy này đang kết nối tới máy chia sẻ bằng thông tin đăng nhập khác (tài khoản hoặc mật khẩu khác) (1219). Kiểm tra lại mật khẩu vừa nhập. Nếu đúng: lưu và đóng các tệp đang mở, đóng cửa sổ Explorer đang mở thư mục của máy đó, ngắt các ổ đĩa mạng và máy in đang nối tới máy đó (ổ đĩa: Explorer, chuột phải > Ngắt kết nối) rồi thử lại. Khởi động lại máy thường không đủ vì ổ đĩa tự nối lại khi đăng nhập.'}
        1272 {return 'Máy chia sẻ chỉ cho vào kiểu Guest không mật khẩu; Windows chặn vì không an toàn (1272). Dùng tài khoản có mật khẩu.'}
        1326 {return 'Sai tài khoản hoặc mật khẩu (1326). Nếu chắc chắn mật khẩu đúng và hai máy được clone mà không Sysprep: Windows 11 24H2 trở lên có thể chặn đăng nhập giữa hai máy trùng Machine SID. Trên máy chia sẻ, mở Event Viewer → Windows Logs → System, tìm nguồn LsaSrv, Event ID 6167.'}
        1327 {return 'Tài khoản bị hạn chế đăng nhập trên máy chia sẻ (1327).'}
        1331 {return 'Tài khoản đang bị tắt trên máy chia sẻ (1331).'}
        1909 {return 'Tài khoản bị khoá trên máy chia sẻ do nhập sai nhiều lần (1909).'}
    }
    return ('Chưa kết nối được (mã '+$Code+'): '+([ComponentModel.Win32Exception]::new($Code)).Message)
}
function Get-DeployShareCleanupError([int]$Code) {
    return ('Đăng nhập thử thành công nhưng Windows không đóng được kết nối thử tới máy chia sẻ (mã '+$Code+': '+([ComponentModel.Win32Exception]::new($Code)).Message+'). Chưa lưu gì: mật khẩu đã lưu trước đó (nếu có) được giữ nguyên. Thử lại; nếu vẫn lỗi, đăng xuất rồi đăng nhập lại Windows để đóng kết nối đó.')
}
# SMB over TCP 445 reachability, asked before the logon. A connected socket proves only that a TCP connection was made at that moment, not that the share exists;
# a failure does not prove the server is off: a firewall, routing, DNS or the server itself may be the cause.
# Name resolution and the connect both run inside ConnectAsync and the wait on it ends after $TimeoutMs (never more than 3000 ms). A lookup still running then cannot be
# cancelled: it ends by itself once the client is disposed and its result is dropped. Not named Test-DeployTcpPort: PrinterConnect.Core.ps1 defines that name with another contract.
function New-DeployTcpClient {New-Object Net.Sockets.TcpClient}
function Get-DeployTcpProbeOutcome([int]$SocketErrorCode) {
    switch($SocketErrorCode){
        10061 {return 'Refused'}
        10060 {return 'TimedOut'}
        {$_ -in 10050,10051,10064,10065} {return 'Unreachable'}
        {$_ -in 11001,11002,11004} {return 'NameNotResolved'}
    }
    return 'Failed'
}
function Test-DeployTcpEndpoint([string]$Server,[int]$Port,[ValidateRange(1,3000)][int]$TimeoutMs=3000) {
    $watch=[Diagnostics.Stopwatch]::StartNew()
    $client=$null;$outcome='Failed';$socketError=0
    try{
        $client=New-DeployTcpClient
        $task=$client.ConnectAsync($Server,$Port)
        $outcome=if($task.Wait($TimeoutMs)){'Open'}else{'TimedOut'}
    }catch{
        $problem=$_.Exception.GetBaseException()
        if($problem -is [Net.Sockets.SocketException]){$socketError=[int]$problem.SocketErrorCode;$outcome=Get-DeployTcpProbeOutcome $socketError}
    }finally{
        if($client){try{$client.Dispose()}catch{}}
    }
    $watch.Stop()
    [pscustomobject]@{Server=$Server;Port=$Port;Reachable=($outcome -ceq 'Open');Outcome=$outcome;SocketError=$socketError;ElapsedMs=[int]$watch.ElapsedMilliseconds;TimeoutMs=$TimeoutMs}
}
function Get-DeployTcp445Error([string]$Server,$Probe) {
    $why=switch([string]$Probe.Outcome){
        'Refused' {'máy đó từ chối kết nối'}
        'TimedOut' {'hết thời gian chờ '+[int]$Probe.TimeoutMs+' ms, không có phản hồi'}
        'Unreachable' {'không có đường mạng tới máy đó'}
        'NameNotResolved' {'không phân giải được tên máy'}
        default {'lỗi khi mở kết nối'+$(if([int]$Probe.SocketError){' (mã '+[int]$Probe.SocketError+')'}else{''})}
    }
    return ('Không kết nối được SMB qua cổng TCP 445 tới '+$Server+': '+$why+'. Việc này chưa chứng tỏ máy chia sẻ đã tắt: tên máy hoặc IP có thể sai, máy chưa cùng mạng LAN, hoặc tường lửa / chính sách mạng đang chặn cổng 445. Kiểm tra tên máy / địa chỉ IP, kết nối mạng LAN và tường lửa / chính sách mạng rồi thử lại. Chưa thử đăng nhập và chưa lưu gì.')
}
function Get-DeployDesktopUserSid {
    $session=[Diagnostics.Process]::GetCurrentProcess().SessionId
    foreach($item in @(Get-CimInstance Win32_Process -Filter ("Name='explorer.exe' AND SessionId="+$session) -ErrorAction Stop)){
        $owner=Invoke-CimMethod -InputObject $item -MethodName GetOwnerSid -ErrorAction Stop
        if($owner.ReturnValue -eq 0 -and $owner.Sid){return [string]$owner.Sid}
    }
    return ''
}
# Fallback for an Explorer owner that cannot be read: the user Windows itself reports for this session (WTS, a Win32 query, not a process lookup).
# Status is 'Ok' only for an active session whose user has a SID; any other status means nobody could be named (see SessionUserResult in LanConnect.Native.cs).
function Get-DeployWtsSessionUser([int]$SessionId) {Initialize-DeployConnectNative;[TechMaster.LanConnectSession]::GetSessionUser($SessionId)}
function Format-DeployGuardDetail([string]$Text) {$clean=(([string]$Text) -replace '\s+',' ').Trim();if($clean.Length -gt 160){$clean=$clean.Substring(0,160)+'...'};$clean}
# The person using the computer: the owner of Explorer in this session; when that cannot be read, the user WTS reports for the same session.
# When neither names anyone, Sid is empty. The identity of this process is never a stand-in: it is exactly what the caller checks against.
function Get-DeployInteractiveUser {
    $session=[Diagnostics.Process]::GetCurrentProcess().SessionId
    $explorerProblem=''
    try{
        $sid=[string](Get-DeployDesktopUserSid)
        if($sid){return [pscustomobject]@{Sid=$sid;Source='Explorer';Account='';Detail=''}}
        $explorerProblem='Explorer không có chủ sở hữu đọc được'
    }catch{$explorerProblem='Explorer: '+(Format-DeployGuardDetail $_.Exception.GetBaseException().Message)}
    $wtsProblem=''
    try{
        $wts=Get-DeployWtsSessionUser $session
        if($wts -and [string]$wts.Status -ceq 'Ok' -and [string]$wts.Sid -match '^S-1-\d+(-\d+)+$'){return [pscustomobject]@{Sid=[string]$wts.Sid;Source='WTS';Account=[string]$wts.Account;Detail=''}}
        $wtsProblem=if(-not $wts){'WTS không trả về kết quả'}elseif([string]$wts.Status -ceq 'Ok'){'WTS trả về SID không hợp lệ'}else{'WTS: '+[string]$wts.Status}
    }catch{$wtsProblem='WTS: '+(Format-DeployGuardDetail $_.Exception.GetBaseException().Message)}
    [pscustomobject]@{Sid='';Source='None';Account='';Detail=($explorerProblem+'; '+$wtsProblem)}
}
# Saved passwords belong to one Windows account: when the app was elevated with another administrator,
# saving would help that administrator, not the person using the computer. When the person using the computer cannot be established
# at all, nothing is done: guessing that it is the account the app runs as is the very case this check exists for.
function Assert-DeployConnectUser {
    $me=[Security.Principal.WindowsIdentity]::GetCurrent()
    $desktop=Get-DeployInteractiveUser
    if(-not $desktop.Sid){
        throw ('Không xác định được người đang dùng máy ('+$desktop.Detail+'), nên app chưa làm gì: chưa đăng nhập thử, chưa lưu hoặc xoá mật khẩu, chưa tạo lối tắt, ổ đĩa hay máy in. App không đoán người dùng theo tài khoản mà nó đang chạy. Đăng nhập Windows bằng tài khoản người dùng, bảo đảm phiên đang mở (chưa bị ngắt kết nối), rồi mở lại app; hoặc để người dùng tự mở thư mục một lần và tích "Ghi nhớ thông tin đăng nhập".')
    }
    if($desktop.Sid -ne $me.User.Value){
        $name=$desktop.Sid
        if($desktop.Account){$name=$desktop.Account}else{try{$name=([Security.Principal.SecurityIdentifier]$desktop.Sid).Translate([Security.Principal.NTAccount]).Value}catch{}}
        throw ('App đang chạy bằng tài khoản '+$me.Name+', còn người đang dùng máy là '+$name+'; mật khẩu lưu sẽ không có tác dụng cho người dùng. Đăng nhập Windows bằng tài khoản người dùng rồi mở app, hoặc để người dùng tự mở thư mục một lần và tích "Remember my credentials" / "Ghi nhớ thông tin đăng nhập".')
    }
}
function Get-DeployDesktopPath {[Environment]::GetFolderPath('Desktop')}
function New-DeployShareShortcut([string]$Unc,[string]$Label) {
    $name=($Label -replace '[\\/:*?"<>|]','_').Trim()
    $file=Join-Path (Get-DeployDesktopPath) ($name+'.lnk')
    $shell=New-Object -ComObject WScript.Shell
    try{$link=$shell.CreateShortcut($file);$link.TargetPath=$Unc;$link.Description=('Thư mục chia sẻ '+$Unc);$link.Save()}
    finally{[void][Runtime.InteropServices.Marshal]::ReleaseComObject($shell)}
    if(-not (Test-Path -LiteralPath $file)){throw 'Chưa tạo được lối tắt trên Desktop.'}
    return $file
}
function Get-DeployUsedDriveLetters {
    $used=@([IO.DriveInfo]::GetDrives() | ForEach-Object {$_.Name.Substring(0,1).ToUpperInvariant()})
    $key=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Network')
    if($key){try{$used+=@($key.GetSubKeyNames() | ForEach-Object {$_.ToUpperInvariant()})}finally{$key.Dispose()}}
    @($used | Select-Object -Unique)
}
function Get-DeployFreeDriveLetters {
    $used=@(Get-DeployUsedDriveLetters)
    @('Z','Y','X','W','V','U','T','S','R','Q','P','O','N','M','L','K','J','I','H','G') | Where-Object {$used -notcontains $_}
}
function Get-DeployDriveMapping([string]$Letter) {
    $key=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Network\'+$Letter)
    if(-not $key){return ''}
    try{return [string]$key.GetValue('RemotePath')}finally{$key.Dispose()}
}
# The values net use /persistent:yes stores: Windows reconnects the drive at sign-in with the saved password.
# $BaseKey is the registry key that holds the Network subkey: always the current user's, unless a caller passes another.
function Write-DeployDriveMapping([string]$Letter,[string]$Unc,$BaseKey=[Microsoft.Win32.Registry]::CurrentUser) {
    $path='Network\'+$Letter
    $names='RemotePath','UserName','ProviderName','ProviderType','ConnectionType','DeferFlags'
    # Snapshot first: a drive key that already exists (same UNC re-applied) is put back exactly as it was if a write fails.
    $saved=@{};$before=$null
    try{
        $before=$BaseKey.OpenSubKey($path)
        if($before){
            $present=@($before.GetValueNames())
            foreach($name in $names){if($present -contains $name){$saved[$name]=@{Value=$before.GetValue($name,$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames);Kind=$before.GetValueKind($name)}}}
        }
    }catch{
        throw ('Không đọc được khoá ổ đĩa hiện có HKCU\'+$path+' nên chưa ghi gì: '+$_.Exception.GetBaseException().Message)
    }finally{if($before){$before.Dispose()}}
    $created=($null -eq $before)
    $key=$null
    try{
        $key=$BaseKey.CreateSubKey($path)
        $key.SetValue('RemotePath',$Unc,[Microsoft.Win32.RegistryValueKind]::String)
        $key.SetValue('UserName','',[Microsoft.Win32.RegistryValueKind]::String)
        $key.SetValue('ProviderName','Microsoft Windows Network',[Microsoft.Win32.RegistryValueKind]::String)
        $key.SetValue('ProviderType',0x20000,[Microsoft.Win32.RegistryValueKind]::DWord)
        $key.SetValue('ConnectionType',1,[Microsoft.Win32.RegistryValueKind]::DWord)
        $key.SetValue('DeferFlags',4,[Microsoft.Win32.RegistryValueKind]::DWord)
    }catch{
        # A half-written key would mark the letter as used and block the retry: remove a key this call created, restore one that existed.
        $why=$_.Exception.GetBaseException().Message
        $stuck=@()
        if($created){
            if($key){$key.Dispose();$key=$null}
            try{$BaseKey.DeleteSubKeyTree($path,$false)}catch{throw ($why+' Không dọn được khoá dở dang HKCU\'+$path+': '+$_.Exception.GetBaseException().Message)}
        }elseif($key){
            foreach($name in $names){
                try{if($saved.ContainsKey($name)){$key.SetValue($name,$saved[$name].Value,$saved[$name].Kind)}else{$key.DeleteValue($name,$false)}}
                catch{$stuck+=($name+': '+$_.Exception.GetBaseException().Message)}
            }
            if($stuck.Count){throw ($why+' Không khôi phục được giá trị cũ của khoá HKCU\'+$path+' ('+($stuck -join '; ')+'). Kiểm tra ổ '+$Letter+': trong Explorer.')}
        }
        throw
    }finally{if($key){$key.Dispose()}}
}
function Connect-DeployLanShare([string]$Path,[string]$Account,[Security.SecureString]$Password,[bool]$Shortcut,[string]$Drive,[string]$LogPath) {
    $target=ConvertFrom-DeployShareUnc $Path
    $user=([string]$Account).Trim()
    if(-not $user){throw 'Nhập tài khoản trên máy chia sẻ (ví dụ share).'}
    if(-not $Password -or $Password.Length -eq 0){throw 'Nhập mật khẩu của tài khoản trên máy chia sẻ.'}
    $letter=([string]$Drive).Trim().TrimEnd(':').ToUpperInvariant()
    if($letter){
        if($letter -notmatch '^[G-Z]$'){throw ('Ổ đĩa không hợp lệ: '+$Drive)}
        if(@(Get-DeployUsedDriveLetters) -contains $letter -and (Get-DeployDriveMapping $letter) -ine $target.Unc){throw ('Ổ '+$letter+': đang được dùng. Chọn ổ khác.')}
    }
    Assert-DeployConnectUser
    Write-DeployWindowsToolsLog $LogPath 'connect-request' @{Unc=$target.Unc;Server=$target.Server;User=$user;Shortcut=$Shortcut;Drive=$letter}
    # SMB needs TCP 445: ask first whether anything answers there, so a server that cannot be reached is told apart from a share or logon problem.
    # When it does not answer nothing is tested, saved, shortcut or mapped. This runs in the background job the window starts, never on the UI thread.
    $probe=Test-DeployTcpEndpoint $target.Server 445
    Write-DeployWindowsToolsLog $LogPath 'connect-precheck' @{Server=$target.Server;Port=445;Outcome=[string]$probe.Outcome;SocketError=[int]$probe.SocketError;ElapsedMs=[int]$probe.ElapsedMs;TimeoutMs=[int]$probe.TimeoutMs}
    if(-not $probe.Reachable){throw (Get-DeployTcp445Error $target.Server $probe)}
    # The account belongs to the server, so it is tested on the share itself; the test connection is then closed under that same name.
    $testUnc='\\'+$target.Server+'\'+$target.Share
    # Test before saving: a password that is already saved is only replaced by one that works.
    $test=Test-DeployShareLogon $testUnc $user $Password
    $code=[int]$test.Code;$cleanup=[int]$test.CleanupProblem
    Write-DeployWindowsToolsLog $LogPath 'connect-test' @{Unc=$testUnc;Code=$code;Cleanup=$cleanup}
    # TCP 445 answered just before this logon, so 67 is explained here as a share problem. The shared helper keeps its wider text for other callers.
    if($code -eq 67){throw ('Máy '+$target.Server+' có trả lời ở cổng 445 nhưng không có thư mục chia sẻ tên này, hoặc thư mục chưa được chia sẻ (67). Kiểm tra lại tên thư mục chia sẻ và thiết lập chia sẻ trên máy đó. Chưa lưu gì.')}
    if($code -ne 0){throw (Get-DeployShareLogonError $code)}
    # Logged on, but the connection made for the test is still open: not a clean test, so nothing is saved.
    if($cleanup -ne 0){throw (Get-DeployShareCleanupError $cleanup)}
    $previous=[string](Get-DeployShareCredentialUser $target.Server)
    try{Save-DeployShareCredential $target.Server $user $Password}
    catch{
        $why=$_.Exception.GetBaseException().Message
        Write-DeployWindowsToolsLog $LogPath 'credential-failed' @{Server=$target.Server;Message=$why}
        throw ('Đăng nhập '+$testUnc+' thành công nhưng Windows chưa lưu được mật khẩu vào Credential Manager: '+$why.TrimEnd('.')+'. Chưa tạo lối tắt hoặc ổ đĩa. Thử lại; nếu vẫn lỗi, để người dùng tự mở thư mục một lần và tích "Ghi nhớ thông tin đăng nhập".')
    }
    if([string](Get-DeployShareCredentialUser $target.Server) -cne $user){throw 'Windows chưa xác nhận mật khẩu đã lưu.'}
    Write-DeployWindowsToolsLog $LogPath 'credential-saved' @{Server=$target.Server;User=$user;Replaced=$previous}
    $who=[Security.Principal.WindowsIdentity]::GetCurrent().Name
    $lines=@('✓ Đăng nhập '+$target.Unc+' bằng '+$user+' thành công; đã lưu mật khẩu cho máy '+$target.Server+' vào Windows Credential Manager của '+$who+'.')
    if($previous -and $previous -cne $user){$lines+=('Thay cho tài khoản đã lưu trước đó: '+$previous+'.')}
    $problems=@();$shortcutDone=$false
    if($Shortcut){
        try{$file=New-DeployShareShortcut $target.Unc ($target.Share+' trên '+$target.Server);$lines+=('✓ Đã tạo lối tắt trên Desktop: '+[IO.Path]::GetFileName($file));$shortcutDone=$true;Write-DeployWindowsToolsLog $LogPath 'shortcut-created' $file}
        catch{
            $why=$_.Exception.GetBaseException().Message
            $problems+=('Lối tắt: '+$why)
            Write-DeployWindowsToolsLog $LogPath 'shortcut-failed' @{Unc=$target.Unc;Message=$why}
        }
    }
    if($letter){
        try{
            Write-DeployDriveMapping $letter $target.Unc
            if((Get-DeployDriveMapping $letter) -ine $target.Unc){throw 'Windows chưa ghi nhận ổ đĩa.'}
            $lines+=('✓ Đã gán ổ '+$letter+': cho '+$target.Unc+'; ổ hiện sau khi đăng xuất / đăng nhập lại.')
            Write-DeployWindowsToolsLog $LogPath 'drive-mapped' @{Letter=$letter;Unc=$target.Unc}
        }catch{
            $why=$_.Exception.GetBaseException().Message
            $problems+=('Ổ đĩa: '+$why)
            Write-DeployWindowsToolsLog $LogPath 'drive-failed' @{Letter=$letter;Unc=$target.Unc;Message=$why}
        }
    }
    $open=if($shortcutDone){'lối tắt hoặc '+$target.Unc}else{$target.Unc}
    $lines+=('Người dùng mở '+$open+' là vào, không phải nhập mật khẩu. Mật khẩu áp dụng cho mọi thư mục chia sẻ trên '+$target.Server+'. Khi đổi mật khẩu tài khoản trên máy chia sẻ, chạy lại bước này trên từng máy.')
    if($problems.Count){$lines+='Hoàn tất một phần: mật khẩu đã lưu và dùng được, nhưng còn bước chưa xong (✗ bên dưới). Khắc phục rồi bấm Kiểm tra & lưu lại: các bước đã xong được áp dụng lại an toàn.'}
    $lines+=@($problems | ForEach-Object {'✗ '+$_})
    [pscustomobject]@{Message=($lines -join "`n");Kind=$(if($problems.Count){'Attention'}else{'Success'});Log=$LogPath}
}
function Remove-DeployLanConnection([string]$Path,[string]$LogPath) {
    $target=ConvertFrom-DeployShareUnc $Path
    Assert-DeployConnectUser
    $removed=[bool](Remove-DeployShareCredential $target.Server)
    Write-DeployWindowsToolsLog $LogPath 'credential-removed' @{Server=$target.Server;Removed=$removed}
    if(-not $removed){return [pscustomobject]@{Message=('Chưa có mật khẩu nào được lưu cho máy '+$target.Server+'.');Kind='Info';Log=$LogPath}}
    [pscustomobject]@{Message=('✓ Đã xoá mật khẩu đã lưu cho máy '+$target.Server+'. Lần sau mở thư mục chia sẻ trên máy đó sẽ phải nhập lại. Lối tắt và ổ đĩa đã gán vẫn giữ.');Kind='Success';Log=$LogPath}
}
