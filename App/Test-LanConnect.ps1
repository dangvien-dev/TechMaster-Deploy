# Credential Manager, connection test, TCP 445 probe, desktop session and drive mapping are mocked for the Connect scenarios; the shortcut is created for real in a temporary folder.
# The probe itself is tested separately with a fake socket client and with real loopback / unreachable sockets (B2-02 section).
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'LanConnect.Core.ps1')
# The registry write is mocked for the Connect scenarios below; keep the real one to test its failure handling.
$realWriteDriveMapping=(Get-Command Write-DeployDriveMapping -CommandType Function).ScriptBlock
$realWriteTakesKey=(Get-Command Write-DeployDriveMapping -CommandType Function).Parameters.ContainsKey('BaseKey')
$realTestShareLogon=(Get-Command Test-DeployShareLogon -CommandType Function).ScriptBlock
# B2-04: the real WTS lookup, kept before the Connect scenarios replace Get-DeployWtsSessionUser with a mock.
$realWtsSessionUser=(Get-Command Get-DeployWtsSessionUser -CommandType Function).ScriptBlock
# B2-02: the real TCP 445 probe, kept before the Connect scenarios replace Test-DeployTcpEndpoint with a mock.
$realTcpCommand=Get-Command Test-DeployTcpEndpoint -CommandType Function
$realTestTcpPort=$realTcpCommand.ScriptBlock
$checks=0
function Assert($c,$m){if(-not $c){throw "FAIL: $m"};$script:checks++}
function Throws([scriptblock]$action,$m,$pattern=''){$failed=$false;$text='';try{& $action | Out-Null}catch{$failed=$true;$text=$_.Exception.GetBaseException().Message};Assert ($failed -and (-not $pattern -or $text -match $pattern)) "$m ($text)"}
$temp=Join-Path ([IO.Path]::GetTempPath()) ('tm-connect-'+[guid]::NewGuid().ToString('N'));New-Item -ItemType Directory $temp | Out-Null
try{
    $log=Join-Path $temp 'connect.jsonl'
    $secret='Share@2026'
    $password=ConvertTo-SecureString $secret -AsPlainText -Force
    $target=ConvertFrom-DeployShareUnc '\\KY-THUAT\KeToan'
    Assert ($target.Server -ceq 'KY-THUAT' -and $target.Share -ceq 'KeToan' -and $target.Unc -ceq '\\KY-THUAT\KeToan') 'A computer-name path is parsed'
    $target=ConvertFrom-DeployShareUnc ' //192.168.1.10/Scan/2026/ '
    Assert ($target.Server -ceq '192.168.1.10' -and $target.Share -ceq 'Scan' -and $target.Unc -ceq '\\192.168.1.10\Scan\2026') 'An IP path with forward slashes and a subfolder is normalised'
    Throws {ConvertFrom-DeployShareUnc 'KY-THUAT\KeToan'} 'A path without \\ is refused' 'TÊN-MÁY'
    Throws {ConvertFrom-DeployShareUnc '\\KY-THUAT'} 'A path without a share name is refused' 'TÊN-MÁY'
    Assert ((Get-DeployShareLogonError 1326) -match 'Sai tài khoản hoặc mật khẩu' -and (Get-DeployShareLogonError 53) -match 'tường lửa' -and (Get-DeployShareLogonError 5) -match 'quyền' -and (Get-DeployShareLogonError 1219) -match 'tài khoản hoặc mật khẩu khác' -and (Get-DeployShareLogonError 1234) -match 'mã 1234') 'Connection errors are explained in Vietnamese with their code'

    $script:calls=New-Object Collections.ArrayList;$script:creds=@{'KY-THUAT'='olduser'};$script:logonCode=0;$script:cleanupProblem=0;$script:desktopSid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $script:drives=@{};$script:usedLetters=@('C','D');$script:credentialDrift=$false;$script:saveFails=$false;$script:driveFails='';$script:desktop=$temp
    function Test-DeployShareLogon([string]$Unc,[string]$User,[Security.SecureString]$Password){[void]$script:calls.Add('Test:'+$Unc+':'+$User);Assert ($Password -is [Security.SecureString] -and $Password.Length -gt 0) 'The connection test receives the password only as SecureString';[pscustomobject]@{Code=[int]$script:logonCode;CleanupProblem=[int]$script:cleanupProblem}}
    function Save-DeployShareCredential([string]$Server,[string]$User,[Security.SecureString]$Password){[void]$script:calls.Add('Save:'+$Server+':'+$User);if($script:saveFails){throw 'ERROR_NO_SUCH_LOGON_SESSION'};$script:creds[$Server]=$User}
    function Get-DeployShareCredentialUser([string]$Server){if($script:credentialDrift){'someone-else'}elseif($script:creds.ContainsKey($Server)){$script:creds[$Server]}else{$null}}
    function Remove-DeployShareCredential([string]$Server){[void]$script:calls.Add('Remove:'+$Server);if($script:creds.ContainsKey($Server)){$script:creds.Remove($Server);$true}else{$false}}
    # B2-04: Explorer's owner is the first source of the interactive user (explorerFails = it throws, desktopSid '' = no readable owner); the WTS session user is the only fallback.
    # wtsUser is shaped like the native result; the default says WTS cannot name anyone, so a scenario that does not set it can never pass through the fallback by accident.
    $script:explorerFails=$false;$script:wtsCalls=New-Object Collections.ArrayList;$script:wtsThrows=$false
    $script:wtsUser=[pscustomobject]@{Status='NoUser';SessionId=0;ConnectState=-1;Account='';Sid='';Win32Error=0;Detail='mock'}
    function Get-DeployDesktopUserSid {if($script:explorerFails){throw 'Access denied (mock Explorer owner)'};$script:desktopSid}
    function Get-DeployWtsSessionUser([int]$SessionId){[void]$script:wtsCalls.Add($SessionId);if($script:wtsThrows){throw 'WTS call failed (mock)'};$script:wtsUser}
    function Get-DeployDesktopPath {$script:desktop}
    function Get-DeployUsedDriveLetters {@($script:usedLetters)+@($script:drives.Keys)}
    function Get-DeployDriveMapping([string]$Letter){if($script:drives.ContainsKey($Letter)){$script:drives[$Letter]}else{''}}
    # driveFails 'throw': the registry write fails; 'silent': it returns but Windows does not report the mapping back.
    function Write-DeployDriveMapping([string]$Letter,[string]$Unc){[void]$script:calls.Add('Drive:'+$Letter);if($script:driveFails -eq 'throw'){throw 'Access to the registry key is denied.'};if($script:driveFails -ne 'silent'){$script:drives[$Letter]=$Unc}}
    # B2-02: the TCP 445 pre-check. It records its caller in its own list and never in $script:calls, so every older assertion on the call list stays as it was.
    # It keeps the real parameter limits, so a caller asking for more than 3000 ms fails here too. probeReal hands the call to the real probe (used with a fake socket client).
    $script:probeCalls=New-Object Collections.ArrayList;$script:probeOutcome='Open';$script:probeSocketError=0;$script:probeReal=$false
    function Test-DeployTcpEndpoint([string]$Server,[int]$Port,[ValidateRange(1,3000)][int]$TimeoutMs=3000){
        [void]$script:probeCalls.Add([pscustomobject]@{Server=$Server;Port=$Port;LogonCallsBefore=@($script:calls | Where-Object {$_ -like 'Test:*'}).Count})
        if($script:probeReal){return (& $realTestTcpPort $Server $Port $TimeoutMs)}
        [pscustomobject]@{Server=$Server;Port=$Port;Reachable=($script:probeOutcome -ceq 'Open');Outcome=$script:probeOutcome;SocketError=[int]$script:probeSocketError;ElapsedMs=7;TimeoutMs=$TimeoutMs}
    }

    $r=Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $true 'Z:' $log
    $test=$script:calls.IndexOf('Test:\\KY-THUAT\KeToan:share');$save=$script:calls.IndexOf('Save:KY-THUAT:share')
    Assert ($r.Kind -eq 'Success' -and $test -ge 0 -and $save -gt $test -and $script:creds['KY-THUAT'] -ceq 'share') 'The account is tested first and only then saved for the server'
    Assert ($r.Message -match 'Credential Manager' -and $r.Message -match 'olduser' -and $r.Message -match 'không phải nhập mật khẩu') 'Result explains where the password is kept and which saved account it replaced'
    $shortcut=Join-Path $temp 'KeToan trên KY-THUAT.lnk'
    Assert ((Test-Path -LiteralPath $shortcut) -and $r.Message -match 'lối tắt') 'A real desktop shortcut is created'
    $shell=New-Object -ComObject WScript.Shell
    try{Assert ($shell.CreateShortcut($shortcut).TargetPath -ceq '\\KY-THUAT\KeToan') 'The shortcut opens the share'}finally{[void][Runtime.InteropServices.Marshal]::ReleaseComObject($shell)}
    Assert ($script:drives['Z'] -ceq '\\KY-THUAT\KeToan' -and $r.Message -match 'ổ Z:') 'The drive letter is stored for reconnection at sign-in'
    Assert (-not ([IO.File]::ReadAllText($log).Contains($secret))) 'The password never reaches the log'

    $script:logonCode=1326;$before=$script:calls.Count;$script:creds['KY-THUAT']='share'
    Throws {Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $true '' $log} 'A wrong password is reported' 'Sai tài khoản hoặc mật khẩu'
    Assert (@($script:calls | Select-Object -Skip $before | Where-Object {$_ -like 'Save:*'}).Count -eq 0 -and $script:creds['KY-THUAT'] -ceq 'share') 'A failed test never replaces the password already saved'
    $script:logonCode=0

    # The test connection must be closed again: an account that logged on but left the test connection open is not a clean test.
    Initialize-DeployConnectNative
    Assert (@(0,2250,2401,2404 | Where-Object {[TechMaster.LanConnectNative]::ToTestResult(0,$_).CleanupProblem -ne 0}).Count -eq 0) 'A closed test connection, one already gone, and one still used by this account (open files, mapped drive) are not cleanup failures'
    Assert (@(5,999,1205,1206,1208,1219 | Where-Object {[TechMaster.LanConnectNative]::ToTestResult(0,$_).CleanupProblem -ne $_}).Count -eq 0) 'Any other result of closing the test connection is a cleanup failure and keeps its Win32 code'
    $combined=[TechMaster.LanConnectNative]::ToTestResult(0,1206)
    Assert ($combined.Code -eq 0 -and $combined.CleanupProblem -eq 1206) 'A successful logon followed by a failed disconnect keeps both results'
    $combined=[TechMaster.LanConnectNative]::ToTestResult(86,1206)
    Assert ($combined.Code -eq 86 -and $combined.CleanupProblem -eq 0) 'A failed logon has no connection of ours to close, so it has no cleanup problem'
    Assert ((Get-DeployShareCleanupError 1206) -match 'không đóng được kết nối thử' -and (Get-DeployShareCleanupError 1206) -match '1206' -and (Get-DeployShareCleanupError 1206) -match 'Chưa lưu') 'The cleanup failure message names the code and says nothing was saved'
    $script:cleanupProblem=1206;$before=$script:calls.Count;$script:creds['KY-THUAT']='share';$savedEvents=@(Get-Content -LiteralPath $log -Encoding UTF8 | Where-Object {$_ -match '"credential-saved"'}).Count
    Throws {Connect-DeployLanShare '\\KY-THUAT\KeToanB' 'share' $password $true 'Y:' $log} 'A test connection that could not be closed stops the flow' 'không đóng được kết nối thử.*1206'
    $after=@($script:calls | Select-Object -Skip $before)
    Assert ($after.Count -eq 1 -and $after[0] -like 'Test:*') 'After the cleanup failure the credential is not saved or removed and no drive is written'
    Assert ($script:creds['KY-THUAT'] -ceq 'share' -and -not $script:drives.ContainsKey('Y') -and -not (Test-Path -LiteralPath (Join-Path $temp 'KeToanB trên KY-THUAT.lnk'))) 'The saved credential is unchanged and no drive mapping or shortcut is made'
    $logged=@(Get-Content -LiteralPath $log -Encoding UTF8 | ForEach-Object {$_ | ConvertFrom-Json})
    Assert (@($logged | Where-Object {$_.Event -eq 'credential-saved'}).Count -eq $savedEvents -and @($logged | Where-Object {$_.Event -eq 'connect-test' -and $_.Data.Cleanup -eq 1206}).Count -eq 1) 'The cleanup code is logged with the test and no credential-saved event follows it'
    $script:cleanupProblem=0
    if($PSVersionTable.PSEdition -ne 'Core' -or $IsWindows){
        # Real Win32 boundary (Windows only): a logon that fails reports its code, and there is no connection of ours to close afterwards.
        $real=& $realTestShareLogon '\\127.0.0.1\TECHMASTER_NO_SUCH_SHARE' 'techmaster-no-user' $password
        Assert ($real.Code -is [int] -and $real.CleanupProblem -is [int] -and $real.Code -ne 0 -and $real.CleanupProblem -eq 0) "The real connection test returns the logon code and no cleanup problem when the logon fails ($($real.Code))"
    }

    $script:desktopSid='S-1-5-21-1-2-3-4444';$before=$script:calls.Count
    Throws {Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $true '' $log} 'Saving for another Windows account than the one using the computer is refused' 'không có tác dụng'
    Assert ($script:calls.Count -eq $before) 'Nothing is tested or saved for the wrong account'
    # B2-04 (replaces the old fail-open rule "when the desktop user cannot be read, the app account is used"): with no readable Explorer owner and no WTS user the
    # app account is NOT used instead. The full matrix is in the B2-04 section below.
    $script:desktopSid='';$before=$script:calls.Count
    Throws {Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $false '' $log} 'When neither Explorer nor WTS names the desktop user, the app account is not used instead' 'Không xác định được'
    Assert ($script:calls.Count -eq $before) 'Nothing is tested or saved when the desktop user cannot be established'
    $script:desktopSid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $r=Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $false '' $log
    Assert ($r.Kind -eq 'Success') 'When Explorer names the app account as the desktop user, the flow runs'

    Throws {Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $false 'D:' $log} 'A drive letter of a local disk is refused' 'Ổ đĩa không hợp lệ|đang được dùng'
    $script:drives['Y']='\\OTHER\Data'
    Throws {Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $false 'Y' $log} 'A drive letter mapped to another share is refused' 'đang được dùng'
    $r=Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $false 'Z' $log
    Assert ($r.Kind -eq 'Success') 'The same drive letter for the same share can be applied again'
    Throws {Connect-DeployLanShare '\\KY-THUAT\KeToan' '' $password $false '' $log} 'An empty account is refused' 'tài khoản'
    Throws {Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' (New-Object Security.SecureString) $false '' $log} 'An empty password is refused' 'mật khẩu'
    $script:credentialDrift=$true
    Throws {Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $false '' $log} 'A password Windows did not keep is reported' 'chưa xác nhận'
    $script:credentialDrift=$false
    $script:desktop=Join-Path $temp 'missing\nested'
    $r=Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $true '' $log
    Assert ($r.Kind -eq 'Attention' -and $r.Message -match '✗ Lối tắt') 'A shortcut that cannot be created is reported without undoing the saved password'

    $r=Remove-DeployLanConnection '\\KY-THUAT\KeToan' $log
    Assert ($r.Kind -eq 'Success' -and -not $script:creds.ContainsKey('KY-THUAT')) 'The saved password for a server can be removed'
    $r=Remove-DeployLanConnection '\\KY-THUAT\KeToan' $log
    Assert ($r.Kind -eq 'Info' -and $r.Message -match 'Chưa có mật khẩu') 'Removing when nothing is saved is reported plainly'
    # ---- B2-01 reliability and failure handling ----
    function Reset-Scenario {
        $script:calls.Clear();$script:creds.Clear();$script:creds['KY-THUAT']='olduser';$script:logonCode=0;$script:cleanupProblem=0;$script:credentialDrift=$false
        $script:saveFails=$false;$script:driveFails='';$script:drives=@{};$script:desktop=$temp
        $script:desktopSid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        $script:explorerFails=$false;$script:wtsThrows=$false;$script:wtsCalls.Clear()
        $script:wtsUser=[pscustomobject]@{Status='NoUser';SessionId=0;ConnectState=-1;Account='';Sid='';Win32Error=0;Detail='mock'}
        foreach($old in @(Get-ChildItem -LiteralPath $temp -Filter '*.lnk')){Remove-Item -LiteralPath $old.FullName -Force}
    }
    $shortcutFile=Join-Path $temp 'KeToan trên KY-THUAT.lnk'
    function Get-ScenarioShortcutCount {@(Get-ChildItem -LiteralPath $temp -Filter '*.lnk').Count}

    # UNC validation: a part that can never be a share is refused with a message naming the part.
    Throws {ConvertFrom-DeployShareUnc '\\KY-THUAT\Ke*Toan'} 'A share name with a wildcard is refused' 'thư mục chia sẻ không hợp lệ'
    Throws {ConvertFrom-DeployShareUnc '\\KY-THUAT\KeToan\Q?1'} 'A subfolder with an invalid character is refused' 'thư mục chia sẻ không hợp lệ'
    Throws {ConvertFrom-DeployShareUnc '\\KY-THUAT\KeToan\..\Luong'} 'A parent-folder segment is refused' 'thư mục chia sẻ không hợp lệ'
    Throws {ConvertFrom-DeployShareUnc ('\\KY'+[char]1+'THUAT\KeToan')} 'A server name with a control character is refused' 'Tên máy / IP không hợp lệ'
    Throws {ConvertFrom-DeployShareUnc '\\.\KeToan'} 'A device-namespace style server name is refused' 'Tên máy / IP không hợp lệ'
    $target=ConvertFrom-DeployShareUnc '\\KY-THUAT\Ke Toan$'
    Assert ($target.Share -ceq 'Ke Toan$') 'A share name with a space and a trailing $ stays valid'
    $target=ConvertFrom-DeployShareUnc '\\192.168.1.10\Scan\2026\Q1'
    Assert ($target.Unc -ceq '\\192.168.1.10\Scan\2026\Q1') 'A valid nested path stays valid'

    # Error codes: wrong password, 1219, unreachable server and missing share are different problems with different advice.
    Assert ((Get-DeployShareLogonError 67) -match 'không có thư mục chia sẻ' -and (Get-DeployShareLogonError 86) -match 'Sai mật khẩu') 'Missing share (67) and invalid password (86) are explained'
    foreach($code in 64,121,1231){Assert ((Get-DeployShareLogonError $code) -match 'không phản hồi' -and (Get-DeployShareLogonError $code) -match ('\('+$code+'\)')) ('Error '+$code+' says the server did not answer')}
    # Windows 11 returned 67 for a powered-off share server as well as for a missing share, so the text must not blame the share name alone.
    $message67=Get-DeployShareLogonError 67
    Assert ($message67 -match '\(67\)' -and $message67 -match 'không có thư mục chia sẻ tên này' -and $message67 -match 'đang tắt' -and $message67 -match 'không tới được' -and $message67 -match 'cùng mạng LAN') 'Error 67 names a missing share and also a share server that is off or unreachable, and tells the user to check both'
    $distinct=@(1219,53,67,1326,5 | ForEach-Object {Get-DeployShareLogonError $_} | Select-Object -Unique)
    Assert ($distinct.Count -eq 5) 'Wrong credentials, error 1219, unreachable server, missing share and denied access have five different messages'
    # T0-1 (#80): Windows 11 24H2+ also answers 1326 between clones that share a Machine SID. The client cannot know the server SID, so the message gives a check, not a cause.
    $message1326=Get-DeployShareLogonError 1326
    Assert ($message1326.StartsWith('Sai tài khoản hoặc mật khẩu (1326).') -and $message1326 -match 'Nếu chắc chắn mật khẩu đúng' -and $message1326 -match 'Sysprep' -and $message1326 -match 'có thể chặn' -and $message1326 -match 'LsaSrv' -and $message1326 -match '6167') 'Error 1326 still names the credentials first, then the duplicate Machine SID check'
    $message1219=Get-DeployShareLogonError 1219
    Assert ($message1219 -match '\(1219\)' -and $message1219 -match 'tài khoản hoặc mật khẩu khác' -and $message1219 -match 'Kiểm tra lại mật khẩu' -and $message1219 -match 'Ngắt kết nối' -and $message1219 -match 'thường không đủ') 'Error 1219 names the password as a cause, tells the user to check it and to disconnect network drives, and says a restart usually is not enough'
    Assert ($message1219 -notmatch 'khởi động lại máy rồi thử lại') 'Error 1219 no longer offers a plain restart as the fix'
    Assert ($message1219 -match 'đóng cửa sổ Explorer') 'Error 1219 tells the user to close Explorer windows that are open on that computer'

    # Every failed test connection stops before anything is saved, removed, mapped or created.
    $failures=@(@(1326,'Sai tài khoản hoặc mật khẩu'),@(86,'Sai mật khẩu'),@(1219,'tài khoản hoặc mật khẩu khác'),@(53,'Không tìm thấy máy chia sẻ'),@(67,'không có thư mục chia sẻ'),@(5,'quyền'),@(1909,'bị khoá'),@(121,'không phản hồi'),@(1234,'mã 1234'))
    foreach($case in $failures){
        Reset-Scenario;$script:logonCode=[int]$case[0]
        Throws {Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $true 'Z:' $log} ('Logon error '+$case[0]+' is reported') $case[1]
        Assert ($script:calls.Count -eq 1 -and $script:calls[0] -like 'Test:*') ('Error '+$case[0]+': only the connection test runs; nothing is saved, removed or mapped')
        Assert ($script:creds['KY-THUAT'] -ceq 'olduser' -and -not $script:drives.ContainsKey('Z') -and (Get-ScenarioShortcutCount) -eq 0) ('Error '+$case[0]+': the saved credential, drive and shortcut are untouched')
    }

    # The connection test is made on the share itself, so the connection it opens is closed under the same name.
    Reset-Scenario
    $r=Connect-DeployLanShare '\\KY-THUAT\KeToan\2026' 'share' $password $true '' $log
    Assert (($script:calls -contains 'Test:\\KY-THUAT\KeToan:share') -and -not ($script:calls -contains 'Test:\\KY-THUAT\KeToan\2026:share')) 'The account is tested against the share, not against a subfolder of it'
    $shell=New-Object -ComObject WScript.Shell
    try{Assert ($shell.CreateShortcut($shortcutFile).TargetPath -ceq '\\KY-THUAT\KeToan\2026') 'The shortcut still opens the subfolder that was entered'}finally{[void][Runtime.InteropServices.Marshal]::ReleaseComObject($shell)}

    # A credential Windows cannot store is explained, and nothing that depends on it is created.
    Reset-Scenario;$script:saveFails=$true
    Throws {Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $true 'Z:' $log} 'A password Windows could not store is reported with its cause' 'chưa lưu được mật khẩu.*ERROR_NO_SUCH_LOGON_SESSION'
    Assert ($script:creds['KY-THUAT'] -ceq 'olduser' -and -not $script:drives.ContainsKey('Z') -and (Get-ScenarioShortcutCount) -eq 0) 'No shortcut or drive is created when the password could not be stored'

    # The interactive-user guard also protects removal.
    Reset-Scenario;$script:desktopSid='S-1-5-21-1-2-3-4444'
    Throws {Remove-DeployLanConnection '\\KY-THUAT\KeToan' $log} 'Removing the saved password for another Windows account than the one using the computer is refused' 'không có tác dụng'
    Assert (@($script:calls | Where-Object {$_ -like 'Remove:*'}).Count -eq 0 -and $script:creds['KY-THUAT'] -ceq 'olduser') 'Nothing is removed for the wrong account'

    # Partial success: what worked is kept and listed, what failed is named, and the way to finish is stated.
    Reset-Scenario;$script:driveFails='throw'
    $r=Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $true 'Z:' $log
    Assert ($r.Kind -eq 'Attention' -and $r.Message -match '✗ Ổ đĩa: Access to the registry key is denied' -and $r.Message -notmatch '✓ Đã gán ổ') 'A drive mapping that cannot be written is reported as a failure, not as success'
    Assert ($r.Message -match 'Hoàn tất một phần' -and $r.Message -match 'Kiểm tra & lưu') 'Partial success is stated explicitly together with the way to finish it'
    Assert ($script:creds['KY-THUAT'] -ceq 'share' -and (Test-Path -LiteralPath $shortcutFile) -and $r.Message -match '✓ Đã tạo lối tắt') 'The saved password and the shortcut that did work are kept and listed'
    Reset-Scenario;$script:driveFails='silent'
    $r=Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $false 'Z:' $log
    Assert ($r.Kind -eq 'Attention' -and $r.Message -match '✗ Ổ đĩa: Windows chưa ghi nhận ổ đĩa' -and $r.Message -notmatch '✓ Đã gán ổ') 'A mapping Windows does not report back is not claimed as done'
    Reset-Scenario;$script:driveFails='throw';$script:desktop=Join-Path $temp 'missing\nested'
    $r=Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $true 'Z:' $log
    Assert ($r.Kind -eq 'Attention' -and $r.Message -match '✗ Lối tắt' -and $r.Message -match '✗ Ổ đĩa' -and $r.Message -notmatch '✓ Đã (tạo|gán)') 'When the shortcut and the drive both fail, both are reported and neither is claimed'
    Assert ($r.Message -notmatch 'mở lối tắt' -and $script:creds['KY-THUAT'] -ceq 'share') 'A failed shortcut is not offered to the user; the saved password stays'
    Reset-Scenario
    $r=Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $true 'Z:' $log
    Assert ($r.Kind -eq 'Success' -and $r.Message -notmatch '✗|Hoàn tất một phần') 'A complete success carries no failure line and no partial-success notice'
    $r=Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $false '' $log
    Assert ($r.Kind -eq 'Success' -and $r.Message -notmatch 'mở lối tắt') 'Without a shortcut the result points at the share path only'
    $events=@(Get-Content -LiteralPath $log -Encoding UTF8 | ForEach-Object {$_ | ConvertFrom-Json})
    Assert (@($events | Where-Object {$_.Event -eq 'shortcut-failed'}).Count -ge 1 -and @($events | Where-Object {$_.Event -eq 'drive-failed'}).Count -ge 2) 'Shortcut and drive failures are logged for diagnosis'

    # Drive key writes: a failure midway must not leave a half-written key that would block the letter for the retry.
    function New-FakeRegistryKey($Base,[string]$Path) {
        $key=[pscustomobject]@{Base=$Base;Path=$Path}
        $key | Add-Member ScriptMethod SetValue {param($name,$value,$kind)
            $this.Base.Sets++
            if($this.Base.FailOn -contains $this.Base.Sets){throw 'Access is denied (fake registry).'}
            $this.Base.Store[$this.Path][$name]=@{Value=$value;Kind=[string]$kind}}
        $key | Add-Member ScriptMethod GetValueNames {if($this.Base.FailRead){throw 'Read denied (fake registry).'};[string[]]@($this.Base.Store[$this.Path].Keys)}
        $key | Add-Member ScriptMethod GetValue {param($name,$default,$options)$this.Base.Store[$this.Path][$name].Value}
        $key | Add-Member ScriptMethod GetValueKind {param($name)$this.Base.Store[$this.Path][$name].Kind}
        $key | Add-Member ScriptMethod DeleteValue {param($name,$throwOnMissing)$this.Base.Store[$this.Path].Remove($name)}
        $key | Add-Member ScriptMethod Dispose {}
        $key
    }
    function New-FakeRegistry([int[]]$FailOnSet=@(),[hashtable]$Existing=@{},[bool]$FailRead=$false) {
        $base=[pscustomobject]@{Store=@{};Sets=0;FailOn=$FailOnSet;FailRead=$FailRead;Deleted=(New-Object Collections.ArrayList)}
        foreach($path in $Existing.Keys){$base.Store[$path]=@{}+$Existing[$path]}
        $base | Add-Member ScriptMethod OpenSubKey {param($path)if($this.Store.ContainsKey($path)){New-FakeRegistryKey $this $path}else{$null}}
        $base | Add-Member ScriptMethod CreateSubKey {param($path)if(-not $this.Store.ContainsKey($path)){$this.Store[$path]=@{}};New-FakeRegistryKey $this $path}
        $base | Add-Member ScriptMethod DeleteSubKeyTree {param($path,$throwOnMissing)[void]$this.Deleted.Add($path);$this.Store.Remove($path)}
        $base
    }
    Assert $realWriteTakesKey 'The registry write accepts the key to write under, so this test never touches the real HKCU\Network'
    $fake=New-FakeRegistry
    & $realWriteDriveMapping 'Z' '\\KY-THUAT\KeToan' $fake
    $values=$fake.Store['Network\Z']
    Assert ($values['RemotePath'].Value -ceq '\\KY-THUAT\KeToan' -and $values['UserName'].Value -ceq '' -and $values['ProviderName'].Value -ceq 'Microsoft Windows Network' -and [int]$values['ProviderType'].Value -eq 0x20000 -and [int]$values['ConnectionType'].Value -eq 1 -and [int]$values['DeferFlags'].Value -eq 4) 'The drive key holds the values net use /persistent:yes stores'
    $fake=New-FakeRegistry -FailOnSet 3
    Throws {& $realWriteDriveMapping 'Z' '\\KY-THUAT\KeToan' $fake} 'A registry write that fails midway is reported with its cause' 'Access is denied'
    Assert (-not $fake.Store.ContainsKey('Network\Z') -and $fake.Deleted -contains 'Network\Z') 'The half-written drive key this call created is removed'
    $fake=New-FakeRegistry -FailOnSet 3 -Existing @{'Network\Z'=@{RemotePath=@{Value='\\KY-THUAT\KeToan';Kind='String'}}}
    Throws {& $realWriteDriveMapping 'Z' '\\KY-THUAT\KeToan' $fake} 'A failed re-apply of an existing mapping is reported' 'Access is denied'
    Assert ($fake.Store.ContainsKey('Network\Z') -and $fake.Deleted.Count -eq 0) 'A drive key that existed before is never deleted by a failed re-apply'
    # A pre-existing key (same UNC re-applied) must come back exactly as it was: every value, its registry kind, and no value added or removed.
    function Get-FakeKeyShape($Registry,[string]$Path) {
        $shape=@{};foreach($name in $Registry.Store[$Path].Keys){$shape[$name]=([string]$Registry.Store[$Path][$name].Value)+'|'+$Registry.Store[$Path][$name].Kind};$shape
    }
    function Same-FakeKeyShape($Left,$Right) {
        if($Left.Count -ne $Right.Count){return $false}
        foreach($name in $Left.Keys){if(-not $Right.ContainsKey($name) -or $Left[$name] -cne $Right[$name]){return $false}}
        $true
    }
    $original=@{'Network\Z'=@{
        RemotePath=@{Value='\\KY-THUAT\KeToan';Kind='String'}
        UserName=@{Value='KY-THUAT\share';Kind='String'}
        ProviderName=@{Value='Microsoft Windows Network';Kind='ExpandString'}
        ProviderType=@{Value=65536;Kind='DWord'}
        ConnectionType=@{Value='1';Kind='String'}
        DeferFlags=@{Value=0;Kind='DWord'}
        Extra=@{Value='not ours';Kind='String'}}}
    $fake=New-FakeRegistry -FailOnSet 5 -Existing $original
    $expected=Get-FakeKeyShape $fake 'Network\Z'
    Throws {& $realWriteDriveMapping 'Z' '\\KY-THUAT\KeToan' $fake} 'A re-apply that fails after changing values is reported' 'Access is denied'
    Assert ($fake.Sets -gt 5 -and (Same-FakeKeyShape $expected (Get-FakeKeyShape $fake 'Network\Z'))) 'A failed re-apply restores every original value and kind of the existing drive key (values changed before the failure are put back)'
    Assert ($fake.Store['Network\Z']['ProviderName'].Kind -ceq 'ExpandString' -and $fake.Store['Network\Z']['UserName'].Value -ceq 'KY-THUAT\share' -and $fake.Store['Network\Z']['ProviderType'].Value -eq 65536 -and $fake.Store['Network\Z']['Extra'].Value -ceq 'not ours') 'Restored values keep their original text, number and kind, and values this code does not manage are untouched'
    $fake=New-FakeRegistry -FailOnSet 4 -Existing @{'Network\Z'=@{RemotePath=@{Value='\\KY-THUAT\KeToan';Kind='String'};ProviderName=@{Value='Microsoft Windows Network';Kind='String'}}}
    $expected=Get-FakeKeyShape $fake 'Network\Z'
    Throws {& $realWriteDriveMapping 'Z' '\\KY-THUAT\KeToan' $fake} 'A re-apply of a partly filled key that fails is reported' 'Access is denied'
    Assert (Same-FakeKeyShape $expected (Get-FakeKeyShape $fake 'Network\Z')) 'Values that did not exist before the failed re-apply are removed again'
    $fake=New-FakeRegistry -FailOnSet 3,4 -Existing $original
    Throws {& $realWriteDriveMapping 'Z' '\\KY-THUAT\KeToan' $fake} 'A restore that itself fails is reported together with the first failure' 'Access is denied.*Không khôi phục'
    Assert ($fake.Store['Network\Z']['UserName'].Value -ceq 'KY-THUAT\share' -and $fake.Deleted.Count -eq 0) 'One value that cannot be restored does not stop the others from being restored'
    $fake=New-FakeRegistry -Existing $original -FailRead $true
    Throws {& $realWriteDriveMapping 'Z' '\\KY-THUAT\KeToan' $fake} 'An existing key that cannot be read is reported' 'Không đọc được.*Read denied'
    Assert ($fake.Sets -eq 0 -and $fake.Deleted.Count -eq 0) 'Nothing is written when the existing key cannot be snapshotted first'

    # ---- B2-02 TCP 445 pre-check ----
    # TCP success proves only that a connection was made; failure is never proof that the server is off. The probe takes no user, password or share.
    $probeParameters=@($realTcpCommand.Parameters.Keys)
    Assert (($probeParameters -contains 'Server') -and ($probeParameters -contains 'Port') -and ($probeParameters -contains 'TimeoutMs') -and @($probeParameters | Where-Object {$_ -match 'pass|user|credential|secret|share'}).Count -eq 0) 'The probe takes a server, a port and a timeout, and cannot receive a user, a password or a share'
    $range=@($realTcpCommand.Parameters['TimeoutMs'].Attributes | Where-Object {$_ -is [Management.Automation.ValidateRangeAttribute]})
    Assert ($range.Count -eq 1 -and $range[0].MinRange -eq 1 -and $range[0].MaxRange -eq 3000) 'The probe timeout is limited to 1..3000 ms'
    Throws {& $realTestTcpPort '127.0.0.1' 445 3001} 'A timeout above 3000 ms is refused by the probe'
    Throws {& $realTestTcpPort '127.0.0.1' 445 0} 'A timeout of 0 ms is refused by the probe'

    # Real sockets (New-DeployTcpClient is still the real one): a listening loopback port, the same port once closed, an address that never answers, a name that does not resolve.
    $listener=[Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,0)
    $listener.Start();$listenPort=([Net.IPEndPoint]$listener.LocalEndpoint).Port
    try{$open=& $realTestTcpPort '127.0.0.1' $listenPort}finally{$listener.Stop()}
    Assert ($open.Reachable -eq $true -and $open.Outcome -ceq 'Open' -and $open.Server -ceq '127.0.0.1' -and $open.Port -eq $listenPort -and $open.SocketError -eq 0 -and $open.ElapsedMs -is [int] -and $open.TimeoutMs -eq 3000) 'A listening port is reported as open by a real socket'
    $closed=& $realTestTcpPort '127.0.0.1' $listenPort
    Assert ($closed.Reachable -eq $false -and $closed.Outcome -ceq 'Refused' -and $closed.SocketError -eq 10061 -and $closed.ElapsedMs -lt 3500) ('A closed port is reported as refused by a real socket ('+$closed.Outcome+', '+$closed.ElapsedMs+' ms)')
    $hole=& $realTestTcpPort '192.0.2.1' 445 500
    Assert ($hole.Reachable -eq $false -and $hole.Outcome -cne 'Open' -and $hole.ElapsedMs -lt 2500) ('An address that never answers is given up on after the timeout, not after the system default ('+$hole.Outcome+', '+$hole.ElapsedMs+' ms)')
    $nameless=& $realTestTcpPort 'no-such-host.invalid' 445 500
    Assert ($nameless.Reachable -eq $false -and @('NameNotResolved','TimedOut') -ccontains $nameless.Outcome -and $nameless.ElapsedMs -lt 2500) ('A name that does not resolve cannot hold the probe beyond its timeout ('+$nameless.Outcome+', '+$nameless.ElapsedMs+' ms)')

    # Fake socket client: every outcome, deterministic, and the client is disposed on every path.
    function New-DoneTask {[Threading.Tasks.Task]::FromResult($true)}
    function New-HangingTask {[Threading.Tasks.Task]::Delay(60000)}
    function New-FaultedTask($Exception){$source=New-Object 'System.Threading.Tasks.TaskCompletionSource[System.Boolean]';$source.SetException($Exception);$source.Task}
    function New-FakeTcpClient([scriptblock]$Behavior) {
        $client=[pscustomobject]@{Disposed=0;Server=$null;Port=0;Behavior=$Behavior}
        $client | Add-Member ScriptMethod ConnectAsync {param($server,$port);$this.Server=$server;$this.Port=$port;& $this.Behavior $server $port}
        $client | Add-Member ScriptMethod Dispose {$this.Disposed++}
        $client
    }
    $script:fakeClient=$null;$script:clientFails=$false;$script:faultCode=0
    function New-DeployTcpClient {if($script:clientFails){throw 'socket creation failed'};$script:fakeClient}
    function Invoke-FakeProbe([scriptblock]$Behavior,[int]$TimeoutMs=3000) {
        $script:clientFails=$false;$script:fakeClient=New-FakeTcpClient $Behavior
        $result=& $realTestTcpPort 'fileserver' 445 $TimeoutMs
        [pscustomobject]@{Result=$result;Client=$script:fakeClient}
    }
    $run=Invoke-FakeProbe {New-DoneTask}
    Assert ($run.Result.Reachable -eq $true -and $run.Result.Outcome -ceq 'Open' -and $run.Result.SocketError -eq 0 -and $run.Client.Server -ceq 'fileserver' -and $run.Client.Port -eq 445) 'TCP 445 success: the probe connects to the given server and port and reports it open'
    Assert ($run.Client.Disposed -eq 1) 'TCP 445 success: the socket client is disposed'
    foreach($case in @(@(10061,'Refused'),@(10060,'TimedOut'),@(10065,'Unreachable'),@(10051,'Unreachable'),@(10050,'Unreachable'),@(10064,'Unreachable'),@(11001,'NameNotResolved'),@(11002,'NameNotResolved'),@(11004,'NameNotResolved'),@(10013,'Failed'))){
        $script:faultCode=[int]$case[0]
        $run=Invoke-FakeProbe {New-FaultedTask ([Net.Sockets.SocketException]::new([int]$script:faultCode))}
        Assert ($run.Result.Reachable -eq $false -and $run.Result.Outcome -ceq $case[1] -and $run.Result.SocketError -eq $case[0]) ('Socket error '+$case[0]+' is reported as '+$case[1]+' and as not reachable ('+$run.Result.Outcome+')')
        Assert ($run.Client.Disposed -eq 1) ('Socket error '+$case[0]+': the socket client is disposed')
    }
    $run=Invoke-FakeProbe {New-FaultedTask ([InvalidOperationException]::new('boom'))}
    Assert ($run.Result.Reachable -eq $false -and $run.Result.Outcome -ceq 'Failed' -and $run.Result.SocketError -eq 0 -and $run.Client.Disposed -eq 1) 'A failure that is not a socket error is reported as not reachable, never thrown, and the client is disposed'
    $run=Invoke-FakeProbe {throw [ArgumentException]::new('bad host')}
    Assert ($run.Result.Reachable -eq $false -and $run.Result.Outcome -ceq 'Failed' -and $run.Client.Disposed -eq 1) 'A connect call that throws at once is reported as not reachable and the client is disposed'
    $script:clientFails=$true
    $result=& $realTestTcpPort 'fileserver' 445
    Assert ($result.Reachable -eq $false -and $result.Outcome -ceq 'Failed') 'A socket that cannot even be created is reported as not reachable, never thrown'
    $run=Invoke-FakeProbe {New-HangingTask} 200
    Assert ($run.Result.Reachable -eq $false -and $run.Result.Outcome -ceq 'TimedOut' -and $run.Result.TimeoutMs -eq 200 -and $run.Result.ElapsedMs -ge 150 -and $run.Result.ElapsedMs -lt 2000) ('A connect that never completes times out after the requested timeout ('+$run.Result.ElapsedMs+' ms)')
    Assert ($run.Client.Disposed -eq 1) 'Timeout: the socket client is disposed, which also abandons the pending connect'
    $script:clientFails=$false;$script:fakeClient=New-FakeTcpClient {New-HangingTask}
    $slow=& $realTestTcpPort 'fileserver' 445
    Assert ($slow.Outcome -ceq 'TimedOut' -and $slow.TimeoutMs -eq 3000 -and $slow.ElapsedMs -ge 2900 -and $slow.ElapsedMs -lt 5000 -and $script:fakeClient.Disposed -eq 1) ('Without a timeout argument the probe waits 3000 ms and no longer ('+$slow.ElapsedMs+' ms)')

    # Connect-DeployLanShare: the probe runs after the input checks and before the share logon.
    function Reset-ProbeScenario {Reset-Scenario;$script:probeCalls.Clear();$script:probeOutcome='Open';$script:probeSocketError=0;$script:probeReal=$false}
    function Get-LogEvents {@(Get-Content -LiteralPath $log -Encoding UTF8 | ForEach-Object {$_ | ConvertFrom-Json})}
    function Get-ConnectFailure([scriptblock]$Action) {$text='';try{[void](& $Action)}catch{$text=$_.Exception.GetBaseException().Message};$text}
    Reset-ProbeScenario
    $r=Connect-DeployLanShare '\\KY-THUAT\KeToan\2026' 'share' $password $false '' $log
    Assert ($script:probeCalls.Count -eq 1 -and $script:probeCalls[0].Server -ceq 'KY-THUAT' -and $script:probeCalls[0].Port -eq 445) 'The pre-check probes TCP 445 on the server parsed from the UNC path, not on the share or a subfolder'
    Assert ($script:probeCalls[0].LogonCallsBefore -eq 0 -and ($script:calls -contains 'Test:\\KY-THUAT\KeToan:share')) 'The pre-check runs before the share logon, and the logon still runs when TCP 445 answers'
    Assert ($r.Kind -eq 'Success' -and $script:creds['KY-THUAT'] -ceq 'share' -and $script:calls.IndexOf('Save:KY-THUAT:share') -gt $script:calls.IndexOf('Test:\\KY-THUAT\KeToan:share')) 'TCP 445 reachable: the existing flow runs as before (logon test, then save)'

    # TCP failure: a clear diagnostic, and nothing else happens.
    $outcomes=@(@('Refused',10061,'từ chối kết nối'),@('TimedOut',10060,'hết thời gian chờ 3000 ms'),@('Unreachable',10065,'không có đường mạng'),@('NameNotResolved',11001,'không phân giải được tên máy'),@('Failed',0,'lỗi khi mở kết nối'))
    foreach($case in $outcomes){
        Reset-ProbeScenario;$script:probeOutcome=$case[0];$script:probeSocketError=$case[1]
        $eventsBefore=Get-LogEvents
        $failure=Get-ConnectFailure {Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $true 'Z:' $log}
        $label='TCP 445 '+$case[0]
        Assert ($failure -match 'SMB qua cổng TCP 445' -and $failure -match 'không kết nối được' -and $failure -match $case[2]) ($label+': the diagnostic says SMB over TCP 445 is unreachable and names the cause ('+$failure+')')
        Assert ($failure -match 'chưa chứng tỏ máy chia sẻ đã tắt' -and ($failure -replace 'chưa chứng tỏ máy chia sẻ đã tắt','') -notmatch 'tắt') ($label+': the diagnostic does not claim the server is powered off')
        Assert ($failure -match 'tên máy / địa chỉ IP' -and $failure -match 'mạng LAN' -and $failure -match 'tường lửa') ($label+': the diagnostic suggests checking the server address, the LAN and the firewall / network policy')
        Assert ($failure -notmatch 'Sai mật khẩu|Sai tài khoản|không có thư mục chia sẻ|\(53\)|\(67\)|\(86\)|\(1326\)') ($label+': the diagnostic is not an SMB logon or share error')
        Assert ($script:probeCalls.Count -eq 1 -and $script:calls.Count -eq 0) ($label+': the share logon, credential save, credential removal and drive mapping are never called')
        Assert ($script:creds.Count -eq 1 -and $script:creds['KY-THUAT'] -ceq 'olduser' -and $script:drives.Count -eq 0 -and (Get-ScenarioShortcutCount) -eq 0) ($label+': the saved credential is unchanged and no drive mapping or desktop shortcut exists')
        $after=@(Get-LogEvents | Select-Object -Skip $eventsBefore.Count)
        Assert (@($after | Where-Object {$_.Event -eq 'connect-precheck' -and $_.Data.Outcome -ceq $case[0] -and $_.Data.Server -ceq 'KY-THUAT' -and $_.Data.Port -eq 445 -and $_.Data.ElapsedMs -ge 0}).Count -eq 1) ($label+': the probe outcome, target server and elapsed time are logged')
        Assert (@($after | Where-Object {$_.Event -in 'connect-test','credential-saved','shortcut-created','drive-mapped','credential-failed'}).Count -eq 0) ($label+': no logon, credential, shortcut or drive event is logged after the failed pre-check')
    }

    # TCP answers: error 67 is explained as a share problem only (AC03); every other logon error is reported unchanged.
    Reset-ProbeScenario;$script:logonCode=67
    $failure=Get-ConnectFailure {Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $true 'Z:' $log}
    Assert ($failure -match '\(67\)' -and $failure -match 'không có thư mục chia sẻ tên này' -and $failure -match 'chưa được chia sẻ' -and $failure -match 'tên thư mục chia sẻ') ('TCP 445 reachable and error 67: the message names a missing or unshared folder ('+$failure+')')
    Assert ($failure -notmatch 'tắt|không tới được|cùng mạng LAN|TCP 445') ('TCP 445 reachable and error 67: the message does not suggest the server is off or unreachable ('+$failure+')')
    Assert ($script:probeCalls.Count -eq 1 -and $script:calls.Count -eq 1 -and $script:calls[0] -like 'Test:*' -and $script:creds['KY-THUAT'] -ceq 'olduser' -and $script:drives.Count -eq 0 -and (Get-ScenarioShortcutCount) -eq 0) 'TCP 445 reachable and error 67: only the logon test runs; nothing is saved, mapped or created'
    foreach($code in 5,53,86,1219,1326){
        Reset-ProbeScenario;$script:logonCode=$code
        $failure=Get-ConnectFailure {Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $false '' $log}
        Assert ($failure -ceq (Get-DeployShareLogonError $code) -and $failure -notmatch 'TCP 445') ('TCP 445 reachable: logon error '+$code+' keeps its own explanation')
        Assert ($script:calls.Count -eq 1 -and $script:calls[0] -like 'Test:*' -and $script:creds['KY-THUAT'] -ceq 'olduser') ('TCP 445 reachable: logon error '+$code+' still stops before anything is saved')
    }

    # Input that can never work does not touch the network.
    Reset-ProbeScenario
    Throws {Connect-DeployLanShare 'KY-THUAT\KeToan' 'share' $password $false '' $log} 'An invalid path is refused before any probe' 'TÊN-MÁY'
    Throws {Connect-DeployLanShare '\\KY-THUAT\KeToan' '' $password $false '' $log} 'An empty account is refused before any probe' 'tài khoản'
    Throws {Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' (New-Object Security.SecureString) $false '' $log} 'An empty password is refused before any probe' 'mật khẩu'
    Throws {Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $false 'D:' $log} 'A drive letter of a local disk is refused before any probe' 'Ổ đĩa không hợp lệ|đang được dùng'
    $script:desktopSid='S-1-5-21-1-2-3-4444'
    Throws {Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $false '' $log} 'The wrong-account guard stops before any probe' 'không có tác dụng'
    Assert ($script:probeCalls.Count -eq 0 -and $script:calls.Count -eq 0) 'Invalid input reaches neither the probe nor the share logon'

    # End to end with the real probe and a socket that never answers: the whole request is bounded by 3000 ms and does nothing else.
    Reset-ProbeScenario;$script:probeReal=$true;$script:clientFails=$false;$script:fakeClient=New-FakeTcpClient {New-HangingTask}
    $watch=[Diagnostics.Stopwatch]::StartNew()
    $failure=Get-ConnectFailure {Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $true 'Z:' $log}
    $watch.Stop()
    $script:probeReal=$false
    Assert ($failure -match 'SMB qua cổng TCP 445' -and $failure -match 'hết thời gian chờ 3000 ms' -and $watch.ElapsedMilliseconds -ge 2900 -and $watch.ElapsedMilliseconds -lt 6000) ('A connect that never answers ends the request after the 3000 ms bound with the TCP 445 diagnostic ('+$watch.ElapsedMilliseconds+' ms)')
    Assert ($script:fakeClient.Disposed -eq 1 -and $script:calls.Count -eq 0 -and $script:creds['KY-THUAT'] -ceq 'olduser' -and $script:drives.Count -eq 0 -and (Get-ScenarioShortcutCount) -eq 0) 'After the timeout the client is disposed and no logon, credential, drive or shortcut action happened'

    # The probe runs inside the background job the window already starts, never on the WPF dispatcher; PrinterConnect does not use it.
    $uiText=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'LanConnect.UI.ps1'))
    $workerStart=$uiText.IndexOf("Start-DeployWork @'")
    $connectCalls=[regex]::Matches($uiText,'Connect-DeployLanShare')
    Assert ($workerStart -ge 0 -and $connectCalls.Count -eq 1 -and $connectCalls[0].Index -gt $workerStart) 'The only call of Connect-DeployLanShare in the window code is inside the Start-DeployWork background script, so the probe never runs on the UI thread'
    Assert ($uiText -notmatch 'Test-DeployTcpEndpoint|TcpClient|ConnectAsync|\.Wait\(|Start-Sleep|Thread\]::Sleep') 'The window code itself neither probes nor waits'
    $printerText=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'PrinterConnect.Core.ps1'))
    Assert ($printerText -notmatch 'Test-DeployTcpEndpoint|New-DeployTcpClient|Get-DeployTcp445Error|connect-precheck') 'PrinterConnect does not use the TCP 445 pre-check'
    # The app loads LanConnect.Core and then PrinterConnect.Core, which has its own Test-DeployTcpPort: loaded in that order, each library must keep its own probe.
    $both=& {
        . (Join-Path $PSScriptRoot 'PrinterConnect.Core.ps1')
        [pscustomobject]@{Smb=((Get-Command Test-DeployTcpEndpoint -CommandType Function).Parameters.Keys -join ',');Printer=((Get-Command Test-DeployTcpPort -CommandType Function).Parameters.Keys -join ',')}
    }
    Assert ($both.Smb -ceq 'Server,Port,TimeoutMs' -and $both.Printer -ceq 'HostName,Port,TimeoutMs') ('Loaded together as in the app, the pre-check probe and the printer probe stay two separate functions ('+$both.Smb+' / '+$both.Printer+')')

    # ---- B2-04 interactive-user guard: Explorer owner first, WTS session user as the only fallback, never the identity of this process ----
    $mySid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value;$otherSid='S-1-5-21-1-2-3-4444'
    $sessionId=[Diagnostics.Process]::GetCurrentProcess().SessionId
    function Set-WtsUser([string]$Status,[string]$Sid='',[string]$Account='') {$script:wtsUser=[pscustomobject]@{Status=$Status;SessionId=$sessionId;ConnectState=0;Account=$Account;Sid=$Sid;Win32Error=0;Detail=''}}
    $guardMessage='Không xác định được.*chưa làm gì'
    # One refused attempt of each protected flow: nothing is probed, tested, saved, removed, mapped, created or logged.
    function Test-GuardBlocks([string]$Label) {
        $script:calls.Clear();$script:probeCalls.Clear();$script:wtsCalls.Clear();$logBefore=@(Get-LogEvents).Count
        $failure=Get-ConnectFailure {Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $true 'Z:' $log}
        Assert ($failure -match $guardMessage -and $failure -notmatch 'không có tác dụng') ($Label+': LAN Connect says the interactive user cannot be established ('+$failure+')')
        $failure=Get-ConnectFailure {Remove-DeployLanConnection '\\KY-THUAT\KeToan' $log}
        Assert ($failure -match $guardMessage -and $failure -notmatch 'không có tác dụng') ($Label+': LAN Remove says the interactive user cannot be established ('+$failure+')')
        Assert ($script:calls.Count -eq 0 -and $script:probeCalls.Count -eq 0) ($Label+': no TCP probe, logon test, credential save or credential delete runs ('+($script:calls -join '|')+')')
        Assert ($script:creds.Count -eq 1 -and $script:creds['KY-THUAT'] -ceq 'olduser' -and $script:drives.Count -eq 0 -and (Get-ScenarioShortcutCount) -eq 0) ($Label+': the saved credential is unchanged and no drive mapping or shortcut exists')
        Assert (@(Get-LogEvents).Count -eq $logBefore) ($Label+': no connect or removal step is logged')
    }

    # AC01: a readable Explorer owner decides, exactly as before; WTS is not even asked.
    Reset-ProbeScenario;Set-WtsUser 'Ok' $otherSid 'PC\other'
    $r=Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $false '' $log
    Assert ($r.Kind -eq 'Success' -and $script:creds['KY-THUAT'] -ceq 'share' -and $script:wtsCalls.Count -eq 0) 'AC01: Explorer owner equals this account: the flow runs and WTS is not consulted'
    $r=Remove-DeployLanConnection '\\KY-THUAT\KeToan' $log
    Assert ($r.Kind -eq 'Success' -and $script:wtsCalls.Count -eq 0) 'AC01: LAN Remove also runs on the Explorer owner alone'
    Reset-ProbeScenario;$script:desktopSid=$otherSid;Set-WtsUser 'Ok' $mySid 'TEST\me'
    $failure=Get-ConnectFailure {Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $false '' $log}
    Assert ($failure -match 'không có tác dụng' -and $script:calls.Count -eq 0 -and $script:wtsCalls.Count -eq 0) 'AC01: an Explorer owner that differs from this account is refused as before, and WTS cannot overrule it'

    # AC02: Explorer throws or has no readable owner: the WTS user of this process session is used.
    foreach($explorer in 'throws','empty'){
        Reset-ProbeScenario;if($explorer -ceq 'throws'){$script:explorerFails=$true}else{$script:desktopSid=''};Set-WtsUser 'Ok' $mySid 'TEST\me'
        $r=Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $false '' $log
        Assert ($r.Kind -eq 'Success' -and $script:creds['KY-THUAT'] -ceq 'share') ('AC02: Explorer '+$explorer+', WTS names this account: the flow runs')
        Assert ($script:wtsCalls.Count -eq 1 -and $script:wtsCalls[0] -eq $sessionId) ('AC02: Explorer '+$explorer+': WTS is asked once, for the session of this process')
        $r=Remove-DeployLanConnection '\\KY-THUAT\KeToan' $log
        Assert ($r.Kind -eq 'Success' -and -not $script:creds.ContainsKey('KY-THUAT')) ('AC02: Explorer '+$explorer+', WTS names this account: LAN Remove runs')
        # The process account differs from the WTS user: the app is running as another administrator.
        Reset-ProbeScenario;if($explorer -ceq 'throws'){$script:explorerFails=$true}else{$script:desktopSid=''};Set-WtsUser 'Ok' $otherSid 'PC\other'
        $failure=Get-ConnectFailure {Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $true 'Z:' $log}
        Assert ($failure -match 'không có tác dụng' -and $failure -match 'PC\\other' -and $failure -notmatch 'Không xác định được') ('AC02: Explorer '+$explorer+', WTS names another user than this process: refused, naming the WTS user ('+$failure+')')
        Assert ($script:calls.Count -eq 0 -and $script:probeCalls.Count -eq 0 -and $script:creds['KY-THUAT'] -ceq 'olduser' -and $script:drives.Count -eq 0 -and (Get-ScenarioShortcutCount) -eq 0) ('AC02: Explorer '+$explorer+': a different WTS user stops everything before any side effect')
        $failure=Get-ConnectFailure {Remove-DeployLanConnection '\\KY-THUAT\KeToan' $log}
        Assert ($failure -match 'không có tác dụng' -and @($script:calls | Where-Object {$_ -like 'Remove:*'}).Count -eq 0 -and $script:creds['KY-THUAT'] -ceq 'olduser') ('AC02: Explorer '+$explorer+': a different WTS user also blocks LAN Remove')
    }

    # AC03 + AC04: when Explorer and WTS both fail, nobody is assumed. The identity of this process is never a substitute, so a process account that happens to be the right one is refused too.
    foreach($explorer in 'throws','empty'){
        $unavailable=[ordered]@{NoUser='WTS username or domain unavailable';NotActive='WTS session disconnected or not active';InvalidSession='WTS session invalid';TranslateFailed='WTS user cannot be translated to a SID';ApiFailed='WTS API failed'}
        foreach($status in $unavailable.Keys){
            Reset-ProbeScenario;if($explorer -ceq 'throws'){$script:explorerFails=$true}else{$script:desktopSid=''};Set-WtsUser $status
            Test-GuardBlocks ('Explorer '+$explorer+', '+$unavailable[$status])
            Assert ($script:wtsCalls.Count -eq 2) ('Explorer '+$explorer+', '+$status+': WTS is asked by each flow, once')
        }
        Reset-ProbeScenario;if($explorer -ceq 'throws'){$script:explorerFails=$true}else{$script:desktopSid=''};$script:wtsThrows=$true
        Test-GuardBlocks ('Explorer '+$explorer+', the WTS call itself throws')
        foreach($sid in '','not-a-sid','S-1-5'){
            Reset-ProbeScenario;if($explorer -ceq 'throws'){$script:explorerFails=$true}else{$script:desktopSid=''};Set-WtsUser 'Ok' $sid 'PC\ghost'
            Test-GuardBlocks ('Explorer '+$explorer+', WTS says Ok with the unusable SID "'+$sid+'"')
        }
        Reset-ProbeScenario;if($explorer -ceq 'throws'){$script:explorerFails=$true}else{$script:desktopSid=''};$script:wtsUser=$null
        Test-GuardBlocks ('Explorer '+$explorer+', WTS returns nothing')
    }
    Reset-ProbeScenario;$script:explorerFails=$true
    $who=Get-DeployInteractiveUser
    Assert ($who.Sid -ceq '' -and $who.Source -ceq 'None' -and $who.Sid -cne $mySid) 'AC03: with Explorer and WTS both failing the resolved user is empty, not the SID of this process'
    Reset-ProbeScenario;$script:desktopSid=$otherSid
    $who=Get-DeployInteractiveUser
    Assert ($who.Sid -ceq $otherSid -and $who.Source -ceq 'Explorer') 'The resolved user reports that it came from Explorer'
    Reset-ProbeScenario;$script:explorerFails=$true;Set-WtsUser 'Ok' $otherSid 'PC\other'
    $who=Get-DeployInteractiveUser
    Assert ($who.Sid -ceq $otherSid -and $who.Source -ceq 'WTS' -and $who.Account -ceq 'PC\other') 'The resolved user reports that it came from WTS, with the account WTS named'

    # AC06 + required WTS cases on the real compiled resolver. The Win32 calls are replaced by fakes that hand out real unmanaged memory,
    # so every buffer the resolver is given must come back to the fake free routine exactly once, on every path.
    Initialize-DeployConnectNative
    $script:wtsCfg=@{};$script:live=@{};$script:allocated=0;$script:freed=0;$script:badFree=0;$script:queryClasses=New-Object Collections.ArrayList;$script:translateCalls=New-Object Collections.ArrayList;$script:liveAtTranslate=-1
    $script:fakeQuery={param([int]$s,[int]$class)
        [void]$script:queryClasses.Add($class)
        $spec=$script:wtsCfg[@{8='State';5='User';7='Domain'}[$class]]
        if($spec -is [hashtable]){
            if($spec.ContainsKey('Throw')){throw $spec.Throw}
            if($spec.ContainsKey('Null')){return $null}
            $failed=New-Object TechMaster.SessionQueryResult;$failed.Error=[int]$spec.Error;return $failed
        }
        $read=New-Object TechMaster.SessionQueryResult
        if($class -eq 8){$p=[Runtime.InteropServices.Marshal]::AllocHGlobal(4);[Runtime.InteropServices.Marshal]::WriteInt32($p,[int]$spec)}
        else{$p=[Runtime.InteropServices.Marshal]::StringToHGlobalUni([string]$spec)}
        $script:live[$p.ToInt64()]=$class;$script:allocated++
        $read.Buffer=$p;$read
    }
    $script:fakeFree={param([IntPtr]$p)
        if($p -eq [IntPtr]::Zero -or -not $script:live.ContainsKey($p.ToInt64())){$script:badFree++;return}
        $script:live.Remove($p.ToInt64());$script:freed++;[Runtime.InteropServices.Marshal]::FreeHGlobal($p)
        if($script:wtsCfg.ContainsKey('FreeThrows')){throw 'free failed (fake)'}
    }
    $script:fakeTranslate={param([string]$domain,[string]$user)
        [void]$script:translateCalls.Add($domain+'\'+$user);$script:liveAtTranslate=$script:live.Count
        $spec=$script:wtsCfg.Sid
        if($spec -is [hashtable]){throw $spec.Throw}
        $spec
    }
    function Invoke-FakeWts([int]$Session,[hashtable]$Config) {
        $script:wtsCfg=$Config;$script:live=@{};$script:allocated=0;$script:freed=0;$script:badFree=0;$script:queryClasses.Clear();$script:translateCalls.Clear();$script:liveAtTranslate=-1
        [TechMaster.LanConnectSession]::GetSessionUser($Session,$script:fakeQuery,$script:fakeFree,$script:fakeTranslate)
    }
    function Test-NoLeak([string]$Label) {Assert ($script:live.Count -eq 0 -and $script:badFree -eq 0 -and $script:allocated -eq $script:freed) ($Label+': every native buffer was freed exactly once ('+$script:allocated+' allocated, '+$script:freed+' freed, '+$script:live.Count+' still live, '+$script:badFree+' bad frees)')}
    $goodSid='S-1-5-21-1111-2222-3333-1001'
    $good=@{State=0;User='alice';Domain='PC-01';Sid=$goodSid}

    $res=Invoke-FakeWts 3 $good
    Assert ($res.Status -ceq 'Ok' -and $res.Sid -ceq $goodSid -and $res.Account -ceq 'PC-01\alice' -and $res.SessionId -eq 3 -and $res.ConnectState -eq 0 -and $res.Win32Error -eq 0) 'WTS success: an active session with a user and a translatable account gives its SID and DOMAIN\user'
    Assert ((@($script:queryClasses) -join ',') -ceq '8,5,7' -and (@($script:translateCalls) -join '|') -ceq 'PC-01\alice') 'WTS success: the connect state, user name and domain name are read, and exactly that account is translated'
    Assert ($script:allocated -eq 3 -and $script:liveAtTranslate -eq 0) 'WTS success: all three buffers are already freed when the account is translated, so a translation failure cannot leak them'
    Test-NoLeak 'WTS success'

    $res=Invoke-FakeWts -1 $good
    Assert ($res.Status -ceq 'InvalidSession' -and $res.Sid -ceq '' -and $script:queryClasses.Count -eq 0) 'WTS invalid session id: reported as invalid and Windows is not asked'
    Test-NoLeak 'WTS invalid session id'
    foreach($state in 1,2,3,4,5,6,7,8,9){
        $res=Invoke-FakeWts 2 @{State=$state;User='alice';Domain='PC-01';Sid=$goodSid}
        Assert ($res.Status -ceq 'NotActive' -and $res.Sid -ceq '' -and $res.ConnectState -eq $state -and (@($script:queryClasses) -join ',') -ceq '8' -and $script:translateCalls.Count -eq 0) ('WTS connect state '+$state+' (not active, e.g. disconnected): no user is taken and nothing is translated')
        Test-NoLeak ('WTS connect state '+$state)
    }
    foreach($empty in '','   '){
        $res=Invoke-FakeWts 2 @{State=0;User=$empty;Domain='PC-01';Sid=$goodSid}
        Assert ($res.Status -ceq 'NoUser' -and $res.Sid -ceq '' -and $script:translateCalls.Count -eq 0) 'WTS user name unavailable (empty): no user, nothing translated'
        Test-NoLeak 'WTS user name unavailable'
        $res=Invoke-FakeWts 2 @{State=0;User='alice';Domain=$empty;Sid=$goodSid}
        Assert ($res.Status -ceq 'NoUser' -and $res.Sid -ceq '' -and $script:translateCalls.Count -eq 0) 'WTS domain name unavailable (empty): a bare user name is never translated on its own'
        Test-NoLeak 'WTS domain name unavailable'
    }
    $res=Invoke-FakeWts 2 @{State=0;User='alice';Domain='PC-01';Sid=@{Throw='No mapping between account names and security IDs was done.'}}
    Assert ($res.Status -ceq 'TranslateFailed' -and $res.Sid -ceq '' -and $res.Detail -match 'No mapping') 'SID translation failure: reported with its reason and no SID'
    Test-NoLeak 'SID translation failure'
    foreach($garbage in '','not-a-sid','S-1-5'){
        $res=Invoke-FakeWts 2 @{State=0;User='alice';Domain='PC-01';Sid=$garbage}
        Assert ($res.Status -ceq 'TranslateFailed' -and $res.Sid -ceq '') ('A translation that returns "'+$garbage+'" is not accepted as a SID')
        Test-NoLeak ('Garbage SID "'+$garbage+'"')
    }
    $failures=@(
        @('state query fails with Win32 5',@{State=@{Error=5};User='alice';Domain='PC-01';Sid=$goodSid},5),
        @('user query fails with Win32 1722',@{State=0;User=@{Error=1722};Domain='PC-01';Sid=$goodSid},1722),
        @('domain query fails with Win32 1460',@{State=0;User='alice';Domain=@{Error=1460};Sid=$goodSid},1460),
        @('user query throws',@{State=0;User=@{Throw='RPC server unavailable (fake)'};Domain='PC-01';Sid=$goodSid},0),
        @('domain query returns nothing',@{State=0;User='alice';Domain=@{Null=$true};Sid=$goodSid},13),
        @('state query returns nothing',@{State=@{Null=$true};User='alice';Domain='PC-01';Sid=$goodSid},13)
    )
    foreach($case in $failures){
        $res=Invoke-FakeWts 2 $case[1]
        Assert ($res.Status -ceq 'ApiFailed' -and $res.Sid -ceq '' -and $res.Win32Error -eq $case[2] -and $script:translateCalls.Count -eq 0) ('WTS API failure ('+$case[0]+'): reported as failed, no SID, nothing translated')
        Test-NoLeak ('WTS API failure ('+$case[0]+')')
    }
    # R1-01: a session id that does not exist is InvalidSession whether it is negative or positive. Windows says so with 87 (invalid parameter) or 7022 (no such session), on any of the three queries.
    foreach($code in 87,7022){
        foreach($stage in 'State','User','Domain'){
            $cfg=@{State=0;User='alice';Domain='PC-01';Sid=$goodSid};$cfg[$stage]=@{Error=$code}
            $res=Invoke-FakeWts 99999 $cfg
            Assert ($res.Status -ceq 'InvalidSession' -and $res.Sid -ceq '' -and $res.Account -ceq '' -and $res.Win32Error -eq $code -and $res.SessionId -eq 99999 -and $script:translateCalls.Count -eq 0) ('R1-01: Win32 '+$code+' on the '+$stage+' query means the session does not exist: InvalidSession, no SID, nothing translated')
            Test-NoLeak ('R1-01: Win32 '+$code+' on the '+$stage+' query')
        }
    }
    $res=Invoke-FakeWts -1 $good
    Assert ($res.Status -ceq 'InvalidSession' -and $res.Sid -ceq '') 'R1-01: a negative session id is still InvalidSession'
    $res=Invoke-FakeWts 2 @{State=@{Error=5};User='alice';Domain='PC-01';Sid=$goodSid}
    Assert ($res.Status -ceq 'ApiFailed' -and $res.Sid -ceq '') 'R1-01: access denied (5) is not a missing session and stays ApiFailed'
    $res=Invoke-FakeWts 2 @{State=0;User='alice';Domain='PC-01';Sid=$goodSid;FreeThrows=$true}
    Assert ($res.Status -ceq 'ApiFailed' -and $res.Sid -ceq '' -and $res.Detail -match 'free failed') 'A buffer that cannot be freed makes the whole lookup fail instead of reporting a user'
    Test-NoLeak 'A failing free routine'
    $res=Invoke-FakeWts 2 @{State=4;User='alice';Domain='PC-01';Sid=$goodSid;FreeThrows=$true}
    Assert ($res.Status -ceq 'ApiFailed' -and $res.Sid -ceq '') 'A failing free routine is not hidden behind the not-active status'

    # Real Win32 boundary (Windows only). The session of a CI runner may legitimately have no usable user, so only the contract is checked, never a particular user.
    if($PSVersionTable.PSEdition -ne 'Core' -or $IsWindows){
        $real=& $realWtsSessionUser $sessionId
        $known='Ok','InvalidSession','NotActive','NoUser','TranslateFailed','ApiFailed'
        Assert ($known -ccontains $real.Status -and $real.SessionId -eq $sessionId -and (($real.Status -ceq 'Ok') -eq ($real.Sid -match '^S-1-\d+(-\d+)+$'))) ('The real WTS query answers with a known status, and only Ok carries a SID ('+$real.Status+', '+$real.Win32Error+')')
        if($real.Status -ceq 'Ok'){Assert ($real.Account -match '\\' -and ([Security.Principal.SecurityIdentifier]::new($real.Sid)).Value -ceq $real.Sid) 'A real WTS user comes with DOMAIN\user and a SID that parses'}
        $none=& $realWtsSessionUser 99999
        Assert ($none.Status -ceq 'InvalidSession' -and $none.Sid -ceq '' -and $none.Account -ceq '') ('R1-01: the real WTS query for a positive session id that does not exist is InvalidSession, never a user ('+$none.Status+', '+$none.Win32Error+')')
    }

    # The Win32 WTS declarations belong to the native file; the PowerShell module only calls them.
    $coreText=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'LanConnect.Core.ps1'))
    Assert ($coreText -notmatch 'wtsapi32|WTSQuerySessionInformation|WTSFreeMemory') 'The Win32 WTS declarations are in LanConnect.Native.cs, not in the PowerShell module'

    # The pre-check log entry holds a fixed set of plain facts and no secret.
    $precheck=@(Get-LogEvents | Where-Object {$_.Event -eq 'connect-precheck'})
    $fields=@($precheck | ForEach-Object {$_.Data.PSObject.Properties.Name} | Select-Object -Unique | Sort-Object)
    Assert ($precheck.Count -ge 7 -and ($fields -join ',') -ceq 'ElapsedMs,Outcome,Port,Server,SocketError,TimeoutMs') ('Every pre-check log entry has exactly the fields server, port, outcome, socket error, elapsed time and timeout ('+($fields -join ',')+')')

    # No secret or credential-shaped field reaches the log on any path above.
    $names=@();$nonScalar=0
    foreach($event in $events){
        if($event.Data -is [pscustomobject]){foreach($field in $event.Data.PSObject.Properties){$names+=$field.Name;if($field.Value -isnot [string] -and $field.Value -isnot [bool] -and $field.Value -isnot [int] -and $field.Value -isnot [long]){$nonScalar++}}}
    }
    Assert ($names.Count -gt 0 -and $nonScalar -eq 0 -and @($names | Where-Object {$_ -match 'pass|secret|pwd|token|blob|credential'}).Count -eq 0) 'Log data holds only plain scalar facts and no field that could carry a password or credential material'
    Assert (-not ([IO.File]::ReadAllText($log).Contains($secret))) 'No step writes the password to the log'
    Write-Host "PASS: $checks LAN connection assertions; UNC validation, error codes, failure isolation, credential store failure, user guard, partial success, drive key rollback, TCP 445 pre-check, real shortcut and log hygiene."
}finally{if(Test-Path $temp){Remove-Item -LiteralPath $temp -Recurse -Force}}
