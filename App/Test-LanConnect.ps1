# Credential Manager, connection test, desktop session and drive mapping are mocked; the shortcut is created for real in a temporary folder.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'LanConnect.Core.ps1')
# The registry write is mocked for the Connect scenarios below; keep the real one to test its failure handling.
$realWriteDriveMapping=(Get-Command Write-DeployDriveMapping -CommandType Function).ScriptBlock
$realWriteTakesKey=(Get-Command Write-DeployDriveMapping -CommandType Function).Parameters.ContainsKey('BaseKey')
$realTestShareLogon=(Get-Command Test-DeployShareLogon -CommandType Function).ScriptBlock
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
    function Get-DeployDesktopUserSid {$script:desktopSid}
    function Get-DeployDesktopPath {$script:desktop}
    function Get-DeployUsedDriveLetters {@($script:usedLetters)+@($script:drives.Keys)}
    function Get-DeployDriveMapping([string]$Letter){if($script:drives.ContainsKey($Letter)){$script:drives[$Letter]}else{''}}
    # driveFails 'throw': the registry write fails; 'silent': it returns but Windows does not report the mapping back.
    function Write-DeployDriveMapping([string]$Letter,[string]$Unc){[void]$script:calls.Add('Drive:'+$Letter);if($script:driveFails -eq 'throw'){throw 'Access to the registry key is denied.'};if($script:driveFails -ne 'silent'){$script:drives[$Letter]=$Unc}}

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
    $script:desktopSid=''
    $r=Connect-DeployLanShare '\\KY-THUAT\KeToan' 'share' $password $false '' $log
    Assert ($r.Kind -eq 'Success') 'When the desktop user cannot be read, the app account is used'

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

    # No secret or credential-shaped field reaches the log on any path above.
    $names=@();$nonScalar=0
    foreach($event in $events){
        if($event.Data -is [pscustomobject]){foreach($field in $event.Data.PSObject.Properties){$names+=$field.Name;if($field.Value -isnot [string] -and $field.Value -isnot [bool] -and $field.Value -isnot [int] -and $field.Value -isnot [long]){$nonScalar++}}}
    }
    Assert ($names.Count -gt 0 -and $nonScalar -eq 0 -and @($names | Where-Object {$_ -match 'pass|secret|pwd|token|blob|credential'}).Count -eq 0) 'Log data holds only plain scalar facts and no field that could carry a password or credential material'
    Assert (-not ([IO.File]::ReadAllText($log).Contains($secret))) 'No step writes the password to the log'
    Write-Host "PASS: $checks LAN connection assertions; UNC validation, error codes, failure isolation, credential store failure, user guard, partial success, drive key rollback, real shortcut and log hygiene."
}finally{if(Test-Path $temp){Remove-Item -LiteralPath $temp -Recurse -Force}}
