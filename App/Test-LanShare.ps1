# Real NTFS changes on a temporary folder; SMB shares, firewall, network profiles, services and accounts are mocked.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'LanShare.Core.ps1')
$checks=0
function Assert($c,$m){if(-not $c){throw "FAIL: $m"};$script:checks++}
function Throws([scriptblock]$action,$m,$pattern=''){$failed=$false;$text='';try{& $action | Out-Null}catch{$failed=$true;$text=$_.Exception.GetBaseException().Message};Assert ($failed -and (-not $pattern -or $text -match $pattern)) "$m ($text)"}
$temp=Join-Path ([IO.Path]::GetTempPath()) ('tm-share-'+[guid]::NewGuid().ToString('N'));New-Item -ItemType Directory $temp | Out-Null
try{
    $log=Join-Path $temp 'share.jsonl'
    $folderPath=Join-Path $temp 'Kế Toán Đặc biệt';New-Item -ItemType Directory $folderPath | Out-Null
    $file=Join-Path $temp 'file.txt';Set-Content -LiteralPath $file 'x'
    # Real NTFS: only the explicit entries of the given account change; inherited access stays.
    $me=[Security.Principal.WindowsIdentity]::GetCurrent().Name
    $ntfsFolder=Join-Path $temp 'NtfsReal';New-Item -ItemType Directory $ntfsFolder | Out-Null
    Set-DeployFolderAccess $ntfsFolder $me 'Read'
    Assert ((Get-DeployFolderAccess $ntfsFolder $me) -ceq 'Read') 'Read grants ReadAndExecute inherited by subfolders and files'
    Set-DeployFolderAccess $ntfsFolder $me 'Change'
    Assert ((Get-DeployFolderAccess $ntfsFolder $me) -ceq 'Change') 'Change grants Modify'
    Set-DeployFolderAccess $ntfsFolder $me 'Read'
    Assert ((Get-DeployFolderAccess $ntfsFolder $me) -ceq 'Read') 'Lowering access replaces the earlier entry instead of adding to it'
    Set-DeployFolderAccess $ntfsFolder $me 'None'
    Assert ((Get-DeployFolderAccess $ntfsFolder $me) -ceq 'None' -and (Test-Path -LiteralPath $ntfsFolder) -and (Get-DeployFolderSddl $ntfsFolder) -match '^D:') 'None removes only the explicit entry; inherited access keeps the folder usable'

    # Ownership helper against REAL SDDL (runs before the Tx section replaces it with a mock): Windows adds the
    # auto-inherit control bit by itself, which must not look like external drift; real external changes must.
    $ownFolder=Join-Path $temp 'NtfsOwn';New-Item -ItemType Directory $ownFolder | Out-Null
    $o0=[string](Get-DeployFolderSddl $ownFolder)
    Set-DeployFolderAccess $ownFolder $me 'Read'
    $o1=[string](Get-DeployFolderSddl $ownFolder)
    Assert ([bool](Test-DeployNtfsDeltaOwned $ownFolder $me 'Read' $o0 $o1)) 'Real SDDL: this invocation own NTFS change is recognised as owned'
    Assert (-not [bool](Test-DeployNtfsDeltaOwned $ownFolder $me 'Change' $o0 $o1)) 'Real SDDL: live access that differs from the planned access is not owned'
    Assert (-not [bool](Test-DeployNtfsDeltaOwned $ownFolder $me 'Read' $o0 $o0)) 'Real SDDL: an unchanged DACL is not owned when a change was planned'
    $ownDir=[IO.DirectoryInfo]::new($ownFolder);$ownSec=$ownDir.GetAccessControl([Security.AccessControl.AccessControlSections]::Access)
    $ownSec.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.NTAccount]'NT AUTHORITY\Authenticated Users','Read','ContainerInherit,ObjectInherit','None','Allow'));$ownDir.SetAccessControl($ownSec)
    $o2=[string](Get-DeployFolderSddl $ownFolder)
    Assert (-not [bool](Test-DeployNtfsDeltaOwned $ownFolder $me 'Read' $o0 $o2)) 'Real SDDL: a foreign ACE added by someone else is not owned'
    $ownSec=$ownDir.GetAccessControl([Security.AccessControl.AccessControlSections]::Access)
    $null=$ownSec.RemoveAccessRuleAll([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.NTAccount]'NT AUTHORITY\Authenticated Users','Read','ContainerInherit,ObjectInherit','None','Allow'));$ownDir.SetAccessControl($ownSec)
    # Same identity, another explicit Allow ACE added by someone else after our change: not owned (exact ACE set, not a count).
    # Inheritance flags differ from ours on purpose: with identical flags .NET merges the rights into our ACE instead of adding a second one.
    $ownSec=$ownDir.GetAccessControl([Security.AccessControl.AccessControlSections]::Access)
    $sameRule=[Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.NTAccount]$me,'Write','None','None','Allow')
    $ownSec.AddAccessRule($sameRule);$ownDir.SetAccessControl($ownSec)
    $o1b=[string](Get-DeployFolderSddl $ownFolder)
    Assert (-not [bool](Test-DeployNtfsDeltaOwned $ownFolder $me 'Read' $o0 $o1b)) 'Real SDDL: an extra explicit Allow ACE of the same SID added by someone else is not owned'
    $ownSec=$ownDir.GetAccessControl([Security.AccessControl.AccessControlSections]::Access);$null=$ownSec.RemoveAccessRuleSpecific($sameRule);$ownDir.SetAccessControl($ownSec)
    Assert ([bool](Test-DeployNtfsDeltaOwned $ownFolder $me 'Read' $o0 ([string](Get-DeployFolderSddl $ownFolder)))) 'Real SDDL: owned again once the extra same-SID ACE is gone'
    # Same identity, our ACE replaced by a different one (different mask) with the same ACE count: not owned.
    $ownSec=$ownDir.GetAccessControl([Security.AccessControl.AccessControlSections]::Access)
    foreach($r in @($ownSec.GetAccessRules($true,$false,[Security.Principal.SecurityIdentifier]) | Where-Object {$_.IdentityReference -eq ([Security.Principal.NTAccount]$me).Translate([Security.Principal.SecurityIdentifier])})){[void]$ownSec.RemoveAccessRuleSpecific($r)}
    $ownSec.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.NTAccount]$me,'FullControl','ContainerInherit,ObjectInherit','None','Allow'));$ownDir.SetAccessControl($ownSec)
    $o1c=[string](Get-DeployFolderSddl $ownFolder)
    Assert (-not [bool](Test-DeployNtfsDeltaOwned $ownFolder $me 'Read' $o0 $o1c)) 'Real SDDL: our ACE replaced by a different same-SID ACE (same count) is not owned'
    Set-DeployFolderAccess $ownFolder $me 'Read'
    Assert ([bool](Test-DeployNtfsDeltaOwned $ownFolder $me 'Read' $o0 ([string](Get-DeployFolderSddl $ownFolder)))) 'Real SDDL: owned again after Read is re-applied'
    $o0c=$o0;Set-DeployFolderAccess $ownFolder $me 'Change'
    Assert ([bool](Test-DeployNtfsDeltaOwned $ownFolder $me 'Change' $o0c ([string](Get-DeployFolderSddl $ownFolder)))) 'Real SDDL: a Change (Modify) change of this invocation is recognised as owned'
    Set-DeployFolderAccess $ownFolder $me 'Read'
    $ownSec=$ownDir.GetAccessControl([Security.AccessControl.AccessControlSections]::Access);$ownSec.SetAccessRuleProtection($true,$true);$ownDir.SetAccessControl($ownSec)
    $o3=[string](Get-DeployFolderSddl $ownFolder)
    Assert (-not [bool](Test-DeployNtfsDeltaOwned $ownFolder $me 'Read' $o0 $o3)) 'Real SDDL: a DACL protection flip by someone else is not owned'
    $ownSec=$ownDir.GetAccessControl([Security.AccessControl.AccessControlSections]::Access);$ownSec.SetAccessRuleProtection($false,$false);$ownDir.SetAccessControl($ownSec)
    $o4=[string](Get-DeployFolderSddl $ownFolder)
    Set-DeployFolderAccess $ownFolder $me 'None'
    $o5=[string](Get-DeployFolderSddl $ownFolder)
    Assert ([bool](Test-DeployNtfsDeltaOwned $ownFolder $me 'None' $o4 $o5)) 'Real SDDL: removing this account explicit entry is recognised as owned'

    # P1-A: explicit Deny, inherited and unrelated ACEs survive every managed change (real NTFS on a temp folder).
    $denyFolder=Join-Path $temp 'NtfsDeny';New-Item -ItemType Directory $denyFolder | Out-Null
    $aceFlags=[Security.AccessControl.InheritanceFlags]::ContainerInherit -bor [Security.AccessControl.InheritanceFlags]::ObjectInherit
    $aceNone=[Security.AccessControl.PropagationFlags]::None
    $aceDeny=[Security.AccessControl.AccessControlType]::Deny;$aceAllow=[Security.AccessControl.AccessControlType]::Allow
    $mySid=[Security.Principal.NTAccount]::new($me).Translate([Security.Principal.SecurityIdentifier])
    $usersSid=[Security.Principal.SecurityIdentifier]::new('S-1-5-32-545')
    $denyDir=[IO.DirectoryInfo]::new($denyFolder);$denyAcl=$denyDir.GetAccessControl()
    $denyAcl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.NTAccount]::new($me),[Security.AccessControl.FileSystemRights]::WriteExtendedAttributes,$aceFlags,$aceNone,$aceDeny))
    $denyAcl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new($usersSid,[Security.AccessControl.FileSystemRights]::ReadAndExecute,$aceFlags,$aceNone,$aceAllow))
    $denyDir.SetAccessControl($denyAcl)
    function Get-UnmanagedAces([string]$Path,$Sid){
        $acl=[IO.DirectoryInfo]::new($Path).GetAccessControl([Security.AccessControl.AccessControlSections]::Access)
        @($acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier]) | Where-Object {-not ($_.IdentityReference -eq $Sid -and $_.AccessControlType -eq $aceAllow -and -not $_.IsInherited)} | ForEach-Object {[string]$_.IdentityReference+'|'+$_.AccessControlType+'|'+[int]$_.FileSystemRights+'|'+$_.IsInherited+'|'+[int]$_.InheritanceFlags+'|'+[int]$_.PropagationFlags} | Sort-Object)
    }
    function Get-ExplicitDenyCount([string]$Path,$Sid){@([IO.DirectoryInfo]::new($Path).GetAccessControl([Security.AccessControl.AccessControlSections]::Access).GetAccessRules($true,$false,[Security.Principal.SecurityIdentifier]) | Where-Object {$_.IdentityReference -eq $Sid -and $_.AccessControlType -eq $aceDeny}).Count}
    $aceBase=(Get-UnmanagedAces $denyFolder $mySid) -join "`n"
    Assert ((Get-ExplicitDenyCount $denyFolder $mySid) -eq 1 -and $aceBase -match [regex]::Escape($usersSid.Value)) 'Test setup: the folder has an explicit Deny for the managed identity and an unrelated Allow'
    foreach($level in 'Read','Change','Read','None'){
        Set-DeployFolderAccess $denyFolder $me $level
        Assert ((Get-ExplicitDenyCount $denyFolder $mySid) -eq 1) "Setting $level keeps the explicit Deny entry (it is never purged)"
        Assert (((Get-UnmanagedAces $denyFolder $mySid) -join "`n") -ceq $aceBase) "Setting $level keeps every inherited, unrelated and Deny entry byte-for-byte"
    }
    Set-DeployFolderAccess $denyFolder $me 'Read'
    Assert ((Get-DeployFolderAccess $denyFolder $me) -ceq 'Read') 'A Deny that does not overlap the requested access leaves it effective'
    Set-DeployFolderAccess $denyFolder $me 'Change'
    Assert ((Get-DeployFolderAccess $denyFolder $me) -ceq 'Read') 'A preserved Deny that blocks write is reported: Change is not claimed as effective'
    $denyAcl=$denyDir.GetAccessControl()
    $denyAcl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.NTAccount]::new($me),[Security.AccessControl.FileSystemRights]::ReadExtendedAttributes,$aceFlags,$aceNone,$aceDeny))
    $denyDir.SetAccessControl($denyAcl)
    Assert ((Get-DeployFolderAccess $denyFolder $me) -ceq 'None') 'A preserved Deny that blocks read means no effective access'

    $check=Get-DeployShareFolderCheck $folderPath
    Assert ($check.Path -ceq $folderPath -and $check.DefaultName -ceq 'Ke_Toan_Dac_biet' -and -not $check.Warning) 'A normal folder is accepted with a plain ASCII share name'
    Assert ((ConvertTo-DeployShareName 'D:\') -ceq 'Data_D' -and (ConvertTo-DeployShareName 'D:\Kế toán; 2026') -ceq 'Ke_toan__2026') 'Drive roots and special characters get usable share names'
    Throws {Get-DeployShareFolderCheck $env:WINDIR} 'The Windows folder is refused' 'hệ thống'
    Throws {Get-DeployShareFolderCheck (Join-Path $env:WINDIR 'System32')} 'Anything inside Windows is refused' 'hệ thống'
    Throws {Get-DeployShareFolderCheck ($env:SystemDrive+'\')} 'The system drive root is refused' 'hệ thống'
    Throws {Get-DeployShareFolderCheck $env:ProgramData} 'ProgramData is refused' 'hệ thống'
    Throws {Get-DeployShareFolderCheck $env:USERPROFILE} 'A whole user profile is refused' 'người dùng'
    Throws {Get-DeployShareFolderCheck '\\server\share'} 'Network paths are refused' 'mạng'
    Throws {Get-DeployShareFolderCheck (Join-Path $temp 'missing')} 'Missing folders are refused' 'Không tìm thấy'
    Throws {Get-DeployShareFolderCheck $file} 'Files are refused' 'Không tìm thấy'
    function Get-DeployShareDriveType([string]$Path){$script:driveType}
    $script:driveType='Removable'
    Throws {Get-DeployShareFolderCheck $folderPath} 'USB drives are refused' 'USB'
    $script:driveType='Fixed'
    if((Test-Path 'D:\') -and $env:SystemDrive -ne 'D:'){Assert ((Get-DeployShareFolderCheck 'D:\').Warning -match 'cả ổ D:') 'Sharing a whole data drive is allowed with a warning'}
    Assert ((Test-DeployShareName 'KeToan') -and (Test-DeployShareName 'Ke Toan 2026') -and -not (Test-DeployShareName 'a/b') -and -not (Test-DeployShareName 'An$') -and -not (Test-DeployShareName 'IPC') -and -not (Test-DeployShareName '') -and -not (Test-DeployShareName (' '*3))) 'Share names follow Windows rules and exclude hidden / reserved names'

    $pc=$env:COMPUTERNAME
    $script:admin=$true;$script:calls=New-Object Collections.ArrayList
    $script:localUsers=@([pscustomobject]@{Name='scan'},[pscustomobject]@{Name='share'})
    $script:shares=@{};$script:shareAccess=@{};$script:rules=@{};$script:ntfs=@{};$script:ntfsBroken=$false
    $script:netProfiles=@([pscustomobject]@{InterfaceIndex=12;InterfaceAlias='Ethernet';Name='CongTy';NetworkCategory='Private'})
    $script:service=[pscustomobject]@{Status='Stopped';StartType='Disabled'}
    function Assert-DeployLanAdmin {if(-not $script:admin){throw 'admin required'}}
    function Get-LocalUser {param($ErrorAction)$script:localUsers}
    function Get-SmbShare {param($ErrorAction)@($script:shares.Values)}
    function New-SmbShare {param($Name,$Path,$FullAccess,$ChangeAccess,$ReadAccess,$FolderEnumerationMode,$Description,$ErrorAction)
        $script:newShare=[pscustomobject]@{Name=$Name;Path=$Path;Full=@($FullAccess | Where-Object {$_});Change=@($ChangeAccess | Where-Object {$_});Read=@($ReadAccess | Where-Object {$_});Mode=[string]$FolderEnumerationMode}
        $script:shares[$Name]=[pscustomobject]@{Name=$Name;Path=$Path;Special=$false;Description=[string]$Description;FolderEnumerationMode=[string]$FolderEnumerationMode}
        $script:shareAccess[$Name]=@(@($FullAccess | Where-Object {$_} | ForEach-Object {[pscustomobject]@{AccountName=$_;AccessControlType='Allow';AccessRight='Full'}})+@($ChangeAccess | Where-Object {$_} | ForEach-Object {[pscustomobject]@{AccountName=$_;AccessControlType='Allow';AccessRight='Change'}})+@($ReadAccess | Where-Object {$_} | ForEach-Object {[pscustomobject]@{AccountName=$_;AccessControlType='Allow';AccessRight='Read'}}))
        [void]$script:calls.Add('New:'+$Name)
    }
    function Get-SmbShareAccess {param($Name,$ErrorAction)@($script:shareAccess[$Name] | Where-Object {$_})}
    function Grant-SmbShareAccess {param($Name,$AccountName,$AccessRight,[switch]$Force,$ErrorAction)[void]$script:calls.Add('Grant:'+$AccountName+':'+$AccessRight);$script:shareAccess[$Name]=@($script:shareAccess[$Name] | Where-Object {$_})+[pscustomobject]@{AccountName=$AccountName;AccessControlType='Allow';AccessRight=$AccessRight}}
    function Revoke-SmbShareAccess {param($Name,$AccountName,[switch]$Force,$ErrorAction)[void]$script:calls.Add('Revoke:'+$AccountName);$script:shareAccess[$Name]=@($script:shareAccess[$Name] | Where-Object {$_ -and $_.AccountName -ine $AccountName})}
    function Get-Service {param($Name,$ErrorAction)$script:service}
    function Set-Service {param($Name,$StartupType,$ErrorAction)$script:service.StartType=$StartupType}
    function Start-Service {param($Name,$ErrorAction)[void]$script:calls.Add('Start:'+$Name);$script:service.Status='Running'}
    # A mock firewall rule carries the direction / action / profile and the address, port and application filter data
    # that the real Get-NetFirewallRule + Get-Net*Filter cmdlets expose; defaults describe the LAN-only SMB rule.
    function New-MockFwRule($Name,$Enabled='True',$Direction='Inbound',$Action='Allow',$Profile='Private, Domain',$RemoteAddress='LocalSubnet',$Protocol='',$Ports=$null,$Program='Any'){
        if(-not $Protocol){$Protocol=$(if($Name -like '*UDP'){'UDP'}else{'TCP'})}
        if($null -eq $Ports){$Ports=$(if($Protocol -eq 'UDP'){@('137','138')}else{@('139','445')})}
        [pscustomobject]@{Name=$Name;Enabled=$Enabled;Direction=$Direction;Action=$Action;Profile=$Profile;RemoteAddress=$RemoteAddress;Protocol=$Protocol;LocalPort=@($Ports);RemotePort='Any';Program=$Program;Package='Any'}
    }
    function Get-NetFirewallRule {param($Name,$ErrorAction)if($script:rules.ContainsKey($Name)){$script:rules[$Name]}}
    function Get-NetFirewallAddressFilter {param($AssociatedNetFirewallRule,$ErrorAction)[pscustomobject]@{RemoteAddress=$AssociatedNetFirewallRule.RemoteAddress;LocalAddress='Any'}}
    function Get-NetFirewallPortFilter {param($AssociatedNetFirewallRule,$ErrorAction)[pscustomobject]@{Protocol=$AssociatedNetFirewallRule.Protocol;LocalPort=$AssociatedNetFirewallRule.LocalPort;RemotePort=$AssociatedNetFirewallRule.RemotePort}}
    function Get-NetFirewallApplicationFilter {param($AssociatedNetFirewallRule,$ErrorAction)[pscustomobject]@{Program=$AssociatedNetFirewallRule.Program;Package=$AssociatedNetFirewallRule.Package}}
    function New-NetFirewallRule {param($Name,$DisplayName,$Group,$Direction,$Action,$Protocol,$LocalPort,$Profile,$RemoteAddress,$ErrorAction)
        Assert (@($Profile) -contains 'Private' -and @($Profile) -notcontains 'Public' -and $RemoteAddress -ceq 'LocalSubnet' -and $Direction -ceq 'Inbound' -and $Action -ceq 'Allow' -and $Group -ceq 'TechMaster LAN') 'Firewall rules only allow inbound sharing from the local subnet on Private / Domain networks'
        $script:rules[$Name]=New-MockFwRule $Name 'True' $Direction $Action (@($Profile) -join ', ') $RemoteAddress $Protocol @($LocalPort)
        [void]$script:calls.Add('Rule:'+$Name)
    }
    function Enable-NetFirewallRule {param($Name,$ErrorAction)$script:rules[$Name].Enabled='True';[void]$script:calls.Add('Enable:'+$Name)}
    function Get-NetConnectionProfile {param($ErrorAction)$script:netProfiles}
    function Set-NetConnectionProfile {param($InterfaceIndex,$NetworkCategory,$ErrorAction)[void]$script:calls.Add('Private:'+$InterfaceIndex);@($script:netProfiles | Where-Object {$_.InterfaceIndex -eq $InterfaceIndex})[0].NetworkCategory=$NetworkCategory}
    function Get-NetIPAddress {param($InterfaceIndex,$AddressFamily,$ErrorAction)if($InterfaceIndex -eq 12){[pscustomobject]@{IPAddress='192.168.1.10'}}elseif($InterfaceIndex -eq 7){[pscustomobject]@{IPAddress='10.0.0.5'}}}
    function Set-DeployFolderAccess([string]$Path,[string]$Account,[string]$Access){[void]$script:calls.Add('Ntfs:'+$Account+':'+$Access);$script:ntfs[$Account]=$Access}
    function Get-DeployFolderAccess([string]$Path,[string]$Account){if($script:ntfsBroken){'None'}elseif($script:ntfs.ContainsKey($Account)){$script:ntfs[$Account]}else{'None'}}
    function Get-DeployFolderSddl([string]$Path){'D:(A;OICI;FA;;;BA)'}
    $grants=@([pscustomobject]@{Role='Scan';Access='Read'},[pscustomobject]@{Role='Share';Access='Change'},[pscustomobject]@{Role='Print';Access='None'})

    $state=Get-DeployShareState $folderPath
    Assert ($state.Folder.Path -ceq $folderPath -and -not $state.Existing -and @($state.Accounts | Where-Object {$_.Exists}).Count -eq 2 -and -not $state.FirewallReady -and $state.Server -ceq 'Stopped') 'State lists the folder, existing accounts, firewall and server service'

    $r=Set-DeployFolderShare $folderPath 'KeToan' $grants $true @() $log
    Assert ($r.Kind -eq 'Success' -and $script:newShare.Path -ceq $folderPath -and $script:newShare.Mode -ceq 'AccessBased' -and ($script:newShare.Change -join ',') -ceq "$pc\share" -and ($script:newShare.Read -join ',') -ceq "$pc\scan" -and $script:newShare.Full.Count -eq 1) 'Share is created with Change for share, Read for scan, Full only for Administrators and access-based listing'
    Assert (-not @($script:newShare.Full+$script:newShare.Change+$script:newShare.Read | Where-Object {$_ -match 'Everyone|Guest|Mọi người'}).Count -and $r.Message -match 'Mật khẩu vẫn bắt buộc') 'Everyone / Guest are never given access'
    Assert ($script:ntfs["$pc\share"] -ceq 'Change' -and $script:ntfs["$pc\scan"] -ceq 'Read' -and -not $script:ntfs.ContainsKey("$pc\print")) 'NTFS matches the share permissions; a missing account with no access is skipped'
    Assert ($script:rules.Count -eq 2 -and $script:calls -contains 'Start:LanmanServer' -and $script:service.StartType -ceq 'Automatic') 'Firewall rules are added and the Server service is started'
    Assert ($r.Message.Contains("\\$pc\KeToan") -and $r.Message.Contains('\\192.168.1.10\KeToan') -and $r.Message -match 'share: Đọc & ghi' -and $r.Message -match 'scan: Chỉ đọc' -and $r.Unc -ceq "\\$pc\KeToan") 'Result shows the paths by computer name and IP, and the permissions'

    $before=$script:calls.Count
    Throws {Set-DeployFolderShare $folderPath 'KeToan' @([pscustomobject]@{Role='Print';Access='Read'}) $false @() $log} 'Access for an account that does not exist yet is refused' 'Chưa có tài khoản print'
    Throws {Set-DeployFolderShare $folderPath 'KeToan' @([pscustomobject]@{Role='Share';Access='None'}) $false @() $log} 'At least one account must get access' 'ít nhất một'
    Throws {Set-DeployFolderShare $folderPath 'An$' $grants $false @() $log} 'Hidden or invalid share names are refused' 'Tên chia sẻ'
    $other=Join-Path $temp 'Other';New-Item -ItemType Directory $other | Out-Null
    Throws {Set-DeployFolderShare $other 'KeToan' $grants $false @() $log} 'A share name already used for another folder is refused' 'thư mục khác'
    $script:admin=$false
    Throws {Set-DeployFolderShare $folderPath 'KeToan' $grants $false @() $log} 'Administrator rights are required'
    $script:admin=$true
    Assert ($script:calls.Count -eq $before) 'Refused requests change nothing'

    $state=Get-DeployShareState $folderPath
    Assert ($state.Existing.Name -ceq 'KeToan' -and $state.CurrentAccess["$pc\share"] -ceq 'Change' -and $state.CurrentAccess["$pc\scan"] -ceq 'Read' -and $state.FirewallReady) 'An existing share is recognised with its current permissions'
    $r=Set-DeployFolderShare $folderPath 'KeToan' @([pscustomobject]@{Role='Scan';Access='None'},[pscustomobject]@{Role='Share';Access='Read'}) $true @() $log
    Assert ($r.Kind -eq 'Success' -and $r.Message -match 'Đã cập nhật' -and $script:calls -contains "Revoke:$pc\scan" -and $script:calls -contains "Grant:$pc\share:Read" -and -not ($script:calls -contains 'New:KeToan2') -and $script:ntfs["$pc\scan"] -ceq 'None' -and $script:ntfs["$pc\share"] -ceq 'Read') 'Updating replaces the permissions of the selected accounts only'
    Assert (@($script:calls | Where-Object {$_ -like 'Rule:*'}).Count -eq 2) 'Existing firewall rules are reused'

    $script:shareAccess['KeToan']=@(@($script:shareAccess['KeToan'] | Where-Object {$_ -and $_.AccountName -ine "$pc\share"})+[pscustomobject]@{AccountName="$pc\share";AccessControlType='Allow';AccessRight='Full'})
    $before=$script:calls.Count
    $r=Set-DeployFolderShare $folderPath 'KeToan' @([pscustomobject]@{Role='Share';Access='Change'}) $true @() $log
    $made=@($script:calls | Select-Object -Skip $before)
    Assert ($r.Kind -eq 'Success' -and $made -contains "Revoke:$pc\share" -and $made -contains "Grant:$pc\share:Change" -and -not @($script:shareAccess['KeToan'] | Where-Object {$_.AccountName -ieq "$pc\share" -and $_.AccessRight -eq 'Full'}).Count) 'Full share access set by someone else is lowered to the chosen read & write'
    $script:netProfiles+=[pscustomobject]@{InterfaceIndex=7;InterfaceAlias='Wi-Fi';Name='VanPhong';NetworkCategory='Public'}
    $r=Set-DeployFolderShare $folderPath 'KeToan' @([pscustomobject]@{Role='Share';Access='Change'}) $true @() $log
    Assert ($r.Kind -eq 'Attention' -and $r.Message -match 'VanPhong' -and $r.Message -match 'Public' -and -not ($script:calls -contains 'Private:7')) 'A Public network is reported and never changed without being asked'
    $r=Set-DeployFolderShare $folderPath 'KeToan' @([pscustomobject]@{Role='Share';Access='Change'}) $true @(7) $log
    Assert ($r.Kind -eq 'Success' -and $script:calls -contains 'Private:7' -and $r.Message.Contains('\\10.0.0.5\KeToan')) 'A Public network is made Private only when asked'

    $script:ntfsBroken=$true
    $r=Set-DeployFolderShare $folderPath 'KeToan' @([pscustomobject]@{Role='Share';Access='Change'}) $false @() $log
    Assert ($r.Kind -eq 'Attention' -and $r.Message -match 'Quyền NTFS của share') 'Permissions Windows does not confirm are reported'
    $script:ntfsBroken=$false
    $entries=@(Get-Content $log | ForEach-Object {$_ | ConvertFrom-Json})
    Assert (@($entries | Where-Object Event -eq 'share-request').Count -ge 4 -and @($entries | Where-Object Event -eq 'share-verified').Count -ge 4 -and @($entries | Where-Object {$_.Event -eq 'share-request' -and $_.Data.NtfsBefore}).Count -ge 4) 'Each change logs the NTFS permissions before and the verification after'
    # ---- Batch 1: host-side transaction (preflight, journal, reverse rollback, drift guard). Everything is mocked. ----
    function Reset-TxState {
        $script:shares=@{};$script:shareAccess=@{};$script:rules=@{};$script:ntfs=@{};$script:ntfsBroken=$false
        $script:sddlVersion=0;$script:sddl='D:v0';$script:sddlSnap=@{'D:v0'=@{}}
        $script:netProfiles=@([pscustomobject]@{InterfaceIndex=7;InterfaceAlias='Wi-Fi';Name='VanPhong';NetworkCategory='Public'},[pscustomobject]@{InterfaceIndex=12;InterfaceAlias='Ethernet';Name='CongTy';NetworkCategory='Private'})
        $script:service=[pscustomobject]@{Status='Stopped';StartType='Disabled'}
        $script:failAt='';$script:drift=$null;$script:removeShareFails=$false
        $script:calls=New-Object Collections.ArrayList
    }
    function Get-TxSnapshot {
        $rules=@($script:rules.Keys | Sort-Object | ForEach-Object {$_+'='+$script:rules[$_].Enabled}) -join ','
        $shares=@($script:shares.Keys | Sort-Object | ForEach-Object {Get-DeployShareCombinedState $_}) -join ';'
        $profiles=@($script:netProfiles | ForEach-Object {[string]$_.InterfaceIndex+'='+$_.NetworkCategory}) -join ','
        $ntfs=@($script:ntfs.Keys | Sort-Object | ForEach-Object {$_+'='+$script:ntfs[$_]}) -join ','
        return ($script:sddl+'|'+$shares+'|'+$script:service.Status+'/'+$script:service.StartType+'|'+$rules+'|'+$profiles+'|'+$ntfs)
    }
    function Get-DeployFolderSddl([string]$Path){$script:sddl}
    function Restore-DeployFolderSddl([string]$Path,[string]$Sddl){[void]$script:calls.Add('RestoreNtfs');$script:sddl=$Sddl;$script:ntfs=@{}+$script:sddlSnap[$Sddl]}
    function Set-DeployFolderAccess([string]$Path,[string]$Account,[string]$Access){
        if($script:failAt -eq 'Ntfs'){throw 'injected Ntfs'}
        [void]$script:calls.Add('Ntfs:'+$Account+':'+$Access)
        if($Access -eq 'None'){$script:ntfs.Remove($Account)}else{$script:ntfs[$Account]=$Access}
        $script:sddlVersion++;$script:sddl='D:v'+$script:sddlVersion;$script:sddlSnap[$script:sddl]=@{}+$script:ntfs
        # mutate-then-throw: the DACL really changed before the error surfaced.
        if($script:failAt -eq 'NtfsAfter'){if($script:drift){& $script:drift};throw 'injected NtfsAfter'}
    }
    # Mock of the real SDDL structural comparison (the real one needs Windows ACLs; it is exercised on the VM / real machine):
    # the live DACL is "ours" only when it equals the before-DACL plus exactly this account's planned entry.
    function Test-DeployNtfsDeltaOwned([string]$Path,[string]$Account,[string]$Access,[string]$Before,[string]$Current){
        if(-not $script:sddlSnap.ContainsKey($Current) -or -not $script:sddlSnap.ContainsKey($Before)){return $false}
        $want=@{}+$script:sddlSnap[$Before];if($Access -eq 'None'){$want.Remove($Account)}else{$want[$Account]=$Access}
        $fmt={param($m) (@($m.Keys | Sort-Object | ForEach-Object {$_+'='+$m[$_]}) -join ',')}
        return ((& $fmt $want) -ceq (& $fmt $script:sddlSnap[$Current]))
    }
    function New-SmbShare {param($Name,$Path,$FullAccess,$ChangeAccess,$ReadAccess,$FolderEnumerationMode,$Description,$ErrorAction)
        if($script:failAt -eq 'ShareCreate'){throw 'injected ShareCreate'}
        if($script:failAt -eq 'ShareCreateExternal'){
            # Somebody else created the same share name first (different path / ACL); New-SmbShare then fails and created nothing.
            $script:shares[$Name]=[pscustomobject]@{Name=$Name;Path='C:\ExternalOwned';Special=$false;Description='external';FolderEnumerationMode='Unrestricted'}
            $script:shareAccess[$Name]=@([pscustomobject]@{AccountName='EXTERNAL\admin';AccessControlType='Allow';AccessRight='Full'})
            throw 'injected ShareCreateExternal: share already exists'
        }
        $script:shares[$Name]=[pscustomobject]@{Name=$Name;Path=$Path;Special=$false;Description=[string]$Description;FolderEnumerationMode=[string]$FolderEnumerationMode}
        $script:shareAccess[$Name]=@(@($FullAccess | Where-Object {$_} | ForEach-Object {[pscustomobject]@{AccountName=$_;AccessControlType='Allow';AccessRight='Full'}})+@($ChangeAccess | Where-Object {$_} | ForEach-Object {[pscustomobject]@{AccountName=$_;AccessControlType='Allow';AccessRight='Change'}})+@($ReadAccess | Where-Object {$_} | ForEach-Object {[pscustomobject]@{AccountName=$_;AccessControlType='Allow';AccessRight='Read'}}))
        [void]$script:calls.Add('New:'+$Name)
        # mutate-then-throw: the share really exists before the error surfaced.
        if($script:failAt -eq 'ShareCreateAfter'){if($script:drift){& $script:drift};throw 'injected ShareCreateAfter'}
    }
    function Remove-SmbShare {param($Name,[switch]$Force,$ErrorAction)
        if($script:removeShareFails){throw 'injected Remove-SmbShare'}
        [void]$script:calls.Add('RemoveShare:'+$Name);$script:shares.Remove($Name);$script:shareAccess.Remove($Name)
    }
    function Grant-SmbShareAccess {param($Name,$AccountName,$AccessRight,[switch]$Force,$ErrorAction)
        if($script:failAt -eq 'ShareGrant'){$script:failAt='';throw 'injected ShareGrant'}
        [void]$script:calls.Add('Grant:'+$AccountName+':'+$AccessRight);$script:shareAccess[$Name]=@($script:shareAccess[$Name] | Where-Object {$_})+[pscustomobject]@{AccountName=$AccountName;AccessControlType='Allow';AccessRight=$AccessRight}
    }
    function Set-Service {param($Name,$StartupType,$ErrorAction)[void]$script:calls.Add('SetType:'+$StartupType);$script:service.StartType=$StartupType}
    function Start-Service {param($Name,$ErrorAction)if($script:failAt -eq 'ServiceStart'){throw 'injected ServiceStart'};[void]$script:calls.Add('Start:'+$Name);$script:service.Status='Running'}
    function Stop-Service {param($Name,$ErrorAction)[void]$script:calls.Add('Stop:'+$Name);$script:service.Status='Stopped'}
    function New-NetFirewallRule {param($Name,$DisplayName,$Group,$Direction,$Action,$Protocol,$LocalPort,$Profile,$RemoteAddress,$ErrorAction)
        Assert (@($Profile) -contains 'Private' -and @($Profile) -notcontains 'Public' -and @($Profile) -notcontains 'Any' -and $RemoteAddress -ceq 'LocalSubnet' -and $Direction -ceq 'Inbound' -and $Action -ceq 'Allow') 'Firewall rules stay inbound, LocalSubnet only, Private / Domain only'
        if($script:failAt -eq 'FirewallNew' -or ($script:failAt -eq 'FirewallSecond' -and $Name -ceq 'TechMaster-LAN-NetBIOS-UDP')){if($script:drift){& $script:drift};throw 'injected Firewall'}
        $script:rules[$Name]=New-MockFwRule $Name 'True' $Direction $Action (@($Profile) -join ', ') $RemoteAddress $Protocol @($LocalPort)
        [void]$script:calls.Add('Rule:'+$Name)
    }
    function Remove-NetFirewallRule {param($Name,$ErrorAction)[void]$script:calls.Add('RemoveRule:'+$Name);$script:rules.Remove($Name)}
    function Disable-NetFirewallRule {param($Name,$ErrorAction)[void]$script:calls.Add('DisableRule:'+$Name);$script:rules[$Name].Enabled='False'}
    function Set-NetConnectionProfile {param($InterfaceIndex,$NetworkCategory,$ErrorAction)
        if($script:failAt -eq 'ProfileSet'){throw 'injected ProfileSet'}
        [void]$script:calls.Add($NetworkCategory+':'+$InterfaceIndex);@($script:netProfiles | Where-Object {$_.InterfaceIndex -eq $InterfaceIndex})[0].NetworkCategory=$NetworkCategory
    }
    $txGrants=@([pscustomobject]@{Role='Scan';Access='Read'},[pscustomobject]@{Role='Share';Access='Change'})
    function Add-TxExistingShare {
        $script:shares['TxShare']=[pscustomobject]@{Name='TxShare';Path=$folderPath;Special=$false}
        $script:shareAccess['TxShare']=@([pscustomobject]@{AccountName='BUILTIN\Administrators';AccessControlType='Allow';AccessRight='Full'},[pscustomobject]@{AccountName="$pc\scan";AccessControlType='Allow';AccessRight='Read'},[pscustomobject]@{AccountName="$pc\other";AccessControlType='Allow';AccessRight='Read'},[pscustomobject]@{AccountName="$pc\share";AccessControlType='Allow';AccessRight='Read'})
    }

    # Forward order and a clean success.
    Reset-TxState
    $r=Set-DeployFolderShare $folderPath 'TxShare' $txGrants $true @(7) $log
    $order=@('Ntfs:','New:TxShare','SetType:Automatic','Start:','Rule:','Private:7') | ForEach-Object {$p=$_;[array]::IndexOf(@($script:calls | ForEach-Object {[string]$_}),@($script:calls | Where-Object {([string]$_).StartsWith($p)})[0])}
    Assert ($r.Kind -eq 'Success' -and $r.Status -ceq 'Success' -and $r.FailedStep -eq '' -and $r.CompletedMutations.Count -eq 8 -and @($order | Where-Object {$_ -lt 0}).Count -eq 0 -and (($order -join ',') -ceq (@($order | Sort-Object) -join ',')) -and $script:calls -contains 'Private:7') 'Success runs NTFS, share, service, firewall and opted-in profile in order and journals every mutation'

    # Failure injection after every mutation boundary: reverse rollback restores the exact before-state.
    foreach($point in 'Ntfs','ShareCreate','ServiceStart','FirewallNew','FirewallSecond','ProfileSet'){
        Reset-TxState;$base=Get-TxSnapshot;$script:failAt=$point
        $r=Set-DeployFolderShare $folderPath 'TxShare' $txGrants $true @(7) $log
        Assert ($r.Kind -eq 'Attention' -and $r.Status -ceq 'RolledBack' -and $r.FailedStep -and $r.DriftDetected.Count -eq 0 -and $r.ManualRecoverySteps.Count -eq 0 -and $r.Message -match 'injected') "Failure at $point is reported, never as success"
        Assert ((Get-TxSnapshot) -ceq $base) "Failure at $point restores NTFS DACL, share, service, firewall and profile exactly"
        if($point -ne 'Ntfs'){Assert ($r.RolledBackMutations.Count -ge 1 -and $script:calls -contains 'RestoreNtfs') "Failure at $point rolls back the earlier mutations of this invocation"}
    }
    Reset-TxState;$script:failAt='ServiceStart'
    $r=Set-DeployFolderShare $folderPath 'TxShare' $txGrants $true @(7) $log
    $calls=@($script:calls | ForEach-Object {[string]$_})
    $iType=[array]::IndexOf($calls,'SetType:Disabled');$iShare=[array]::IndexOf($calls,'RemoveShare:TxShare');$iNtfs=[array]::IndexOf($calls,'RestoreNtfs')
    Assert ($iType -ge 0 -and $iType -lt $iShare -and $iShare -lt $iNtfs) 'Rollback runs in reverse mutation order (service start type, then share, then NTFS DACL)'

    # Updating an existing share on the same folder: only managed principals change; failure restores the exact ACL.
    Reset-TxState;Add-TxExistingShare;$script:service=[pscustomobject]@{Status='Running';StartType='Manual'}
    foreach($name in 'TechMaster-LAN-SMB-TCP','TechMaster-LAN-NetBIOS-UDP'){$script:rules[$name]=New-MockFwRule $name 'True'}
    $base=Get-TxSnapshot
    $updateGrants=@([pscustomobject]@{Role='Scan';Access='None'},[pscustomobject]@{Role='Share';Access='Change'})
    $script:failAt='ShareGrant'
    $r=Set-DeployFolderShare $folderPath 'TxShare' $updateGrants $true @() $log
    Assert ($r.Status -ceq 'RolledBack' -and $r.Kind -eq 'Attention' -and (Get-TxSnapshot) -ceq $base) 'Failure while updating a share ACL restores every principal (including a half-applied revoke / grant)'
    $script:failAt=''
    $r=Set-DeployFolderShare $folderPath 'TxShare' $updateGrants $true @() $log
    $acl=@($script:shareAccess['TxShare'])
    Assert ($r.Status -ceq 'Success' -and @($acl | Where-Object {$_.AccountName -ieq "$pc\other" -and $_.AccessRight -eq 'Read'}).Count -eq 1 -and @($acl | Where-Object {$_.AccountName -ieq 'BUILTIN\Administrators' -and $_.AccessRight -eq 'Full'}).Count -eq 1 -and @($acl | Where-Object {$_.AccountName -ieq "$pc\share" -and $_.AccessRight -eq 'Change'}).Count -eq 1 -and -not @($acl | Where-Object {$_.AccountName -ieq "$pc\scan"}).Count -and -not ($script:calls -contains 'New:TxShare')) 'Same-folder update preserves unrelated principals and Administrators and changes only the managed ones'
    $after=Get-TxSnapshot;$count=$script:calls.Count
    $r=Set-DeployFolderShare $folderPath 'TxShare' $updateGrants $true @() $log
    Assert ($r.Status -ceq 'Success' -and $r.CompletedMutations.Count -eq 0 -and $script:calls.Count -eq $count -and (Get-TxSnapshot) -ceq $after -and $script:rules.Count -eq 2 -and @($script:shareAccess['TxShare']).Count -eq $acl.Count) 'Repeating identical inputs changes nothing and adds no duplicate ACL entries or firewall rules'

    # Existing firewall rule is reused (not duplicated); rollback only disables what this run enabled.
    Reset-TxState
    $script:rules['TechMaster-LAN-SMB-TCP']=New-MockFwRule 'TechMaster-LAN-SMB-TCP' 'False'
    $script:rules['TechMaster-LAN-NetBIOS-UDP']=New-MockFwRule 'TechMaster-LAN-NetBIOS-UDP' 'True'
    $base=Get-TxSnapshot;$script:failAt='ProfileSet'
    $r=Set-DeployFolderShare $folderPath 'TxShare' $txGrants $true @(7) $log
    Assert ($r.Status -ceq 'RolledBack' -and (Get-TxSnapshot) -ceq $base -and $script:calls -contains 'Enable:TechMaster-LAN-SMB-TCP' -and $script:calls -contains 'DisableRule:TechMaster-LAN-SMB-TCP' -and -not @($script:calls | Where-Object {([string]$_) -like 'Rule:*' -or ([string]$_) -like 'RemoveRule:*'}).Count -and $script:rules.Count -eq 2) 'An existing firewall rule is enabled, never recreated, and rollback restores its disabled state without deleting it'

    # External drift: rollback must not overwrite it and must name the manual-recovery item.
    Reset-TxState;$script:failAt='FirewallNew';$script:drift={$script:service.StartType='Manual'}
    $r=Set-DeployFolderShare $folderPath 'TxShare' $txGrants $true @(7) $log
    Assert ($r.Status -ceq 'Attention' -and $r.Kind -eq 'Attention' -and $r.DriftDetected.Count -eq 1 -and $r.DriftDetected[0].Resource -match 'start type' -and $r.DriftDetected[0].Actual -ceq 'Manual' -and $r.ManualRecoverySteps.Count -ge 1 -and $r.ManualRecoverySteps[0] -match 'start type' -and $script:service.StartType -ceq 'Manual') 'External drift on the service start type is not overwritten and is reported as a manual-recovery item'
    Assert ($script:service.Status -ceq 'Stopped' -and -not $script:shares.ContainsKey('TxShare') -and $script:ntfs.Count -eq 0 -and $r.RolledBackMutations.Count -ge 3 -and $r.Message -match 'thủ công') 'Drift on one resource does not stop the other resources of this invocation from being rolled back'
    # Drift on the share and on the NTFS DACL.
    Reset-TxState;$script:failAt='FirewallNew';$script:drift={$script:shareAccess['TxShare']+=[pscustomobject]@{AccountName="$pc\other";AccessControlType='Allow';AccessRight='Read'};$script:sddl='D:external'}
    $r=Set-DeployFolderShare $folderPath 'TxShare' $txGrants $true @(7) $log
    Assert ($r.Status -ceq 'Attention' -and $r.DriftDetected.Count -eq 3 -and $script:shares.ContainsKey('TxShare') -and $script:sddl -ceq 'D:external' -and @($script:shareAccess['TxShare'] | Where-Object {$_.AccountName -ieq "$pc\other"}).Count -eq 1) 'Drift on a created share and on the folder DACL is never overwritten or deleted'

    # Rollback itself fails: distinct RollbackIncomplete, never success.
    Reset-TxState;$script:failAt='FirewallNew';$script:removeShareFails=$true
    $r=Set-DeployFolderShare $folderPath 'TxShare' $txGrants $true @(7) $log
    Assert ($r.Status -ceq 'RollbackIncomplete' -and $r.Kind -eq 'Attention' -and $r.ManualRecoverySteps.Count -ge 1 -and ($r.ManualRecoverySteps -join ' ') -match 'TxShare' -and $script:shares.ContainsKey('TxShare') -and $script:ntfs.Count -eq 0 -and $r.EvidenceRefs -contains $log -and $r.Message -match 'CHƯA hoàn tác') 'A failed rollback returns RollbackIncomplete with the failed resource and still rolls back the rest'

    # P1-C: mutate-then-throw. Windows changes state first and then throws; rollback must recognise it as this
    # invocation's own change (not external drift) and restore it, leaving nothing orphaned.
    foreach($point in 'NtfsAfter','ShareCreateAfter'){
        Reset-TxState;$base=Get-TxSnapshot;$script:failAt=$point
        $r=Set-DeployFolderShare $folderPath 'TxShare' $txGrants $true @(7) $log
        Assert ($r.Kind -eq 'Attention' -and $r.Status -ceq 'RolledBack' -and $r.DriftDetected.Count -eq 0 -and $r.ManualRecoverySteps.Count -eq 0 -and $r.RolledBackMutations.Count -ge 1 -and $r.Message -match 'injected') "mutate-then-throw at $point is rolled back, not misclassified as drift"
        Assert ((Get-TxSnapshot) -ceq $base -and $script:calls -contains 'RestoreNtfs') "mutate-then-throw at $point restores the exact before-state"
        if($point -eq 'ShareCreateAfter'){Assert (-not $script:shares.ContainsKey('TxShare') -and $script:calls -contains 'RemoveShare:TxShare') 'A share created before the error is removed, not left orphaned'}
    }
    # Ownership: mutate-then-throw where an external process changed the SAME resource before rollback. The failing
    # invocation must not claim that state as its own, so rollback never overwrites or deletes it.
    Reset-TxState;$base=Get-TxSnapshot;$script:failAt='NtfsAfter';$script:drift={$script:sddl='D:external'}
    $r=Set-DeployFolderShare $folderPath 'TxShare' $txGrants $true @(7) $log
    Assert ($r.Kind -eq 'Attention' -and $r.Status -ceq 'Attention' -and $r.DriftDetected.Count -eq 1 -and $r.DriftDetected[0].Resource -match '^NTFS ' -and $r.DriftDetected[0].Actual -ceq 'D:external' -and $r.ManualRecoverySteps.Count -ge 1) 'mutate-then-throw with external NTFS drift is reported as drift with manual recovery guidance'
    Assert ($script:sddl -ceq 'D:external' -and -not ($script:calls -contains 'RestoreNtfs') -and $script:service.StartType -ceq 'Disabled' -and $script:rules.Count -eq 0 -and -not $script:shares.ContainsKey('TxShare')) 'External NTFS DACL written during a failing mutation is never overwritten'
    $script:drift=$null
    foreach($attr in @(@{Name='Description';Value='changed by an admin'},@{Name='FolderEnumerationMode';Value='Unrestricted'})){
        Reset-TxState;$script:failAt='ShareCreateAfter';$script:driftAttr=$attr;$script:drift={$script:shares['TxShare'].($script:driftAttr.Name)=$script:driftAttr.Value}
        $r=Set-DeployFolderShare $folderPath 'TxShare' $txGrants $true @(7) $log
        Assert ($r.Kind -eq 'Attention' -and $r.Status -ceq 'Attention' -and $r.DriftDetected.Count -eq 1 -and $r.DriftDetected[0].Resource -match 'SMB share TxShare' -and $r.ManualRecoverySteps.Count -ge 1) ("mutate-then-throw with external share "+$attr.Name+" drift is reported as drift")
        Assert ($script:shares.ContainsKey('TxShare') -and [string]$script:shares['TxShare'].($attr.Name) -ceq $attr.Value -and -not ($script:calls -contains 'RemoveShare:TxShare') -and $script:ntfs.Count -eq 0) ("External share "+$attr.Name+" change during a failing ShareCreate is never deleted; NTFS this run changed is still rolled back")
    }
    Reset-TxState;$script:failAt='ShareCreateAfter';$script:drift={$script:shareAccess['TxShare']+=[pscustomobject]@{AccountName="$pc\other";AccessControlType='Allow';AccessRight='Read'}}
    $r=Set-DeployFolderShare $folderPath 'TxShare' $txGrants $true @(7) $log
    Assert ($r.Status -ceq 'Attention' -and $r.DriftDetected.Count -eq 1 -and $script:shares.ContainsKey('TxShare') -and -not ($script:calls -contains 'RemoveShare:TxShare') -and @($script:shareAccess['TxShare'] | Where-Object {$_.AccountName -ieq "$pc\other"}).Count -eq 1) 'An ACL entry added by someone else during a failing ShareCreate is never deleted'
    # Same account, extra ACE added by someone else while the NTFS mutation failed: kept, reported, not rolled back.
    Reset-TxState;$script:failAt='NtfsAfter';$script:drift={$script:sddl='D:extra';$m=@{}+$script:ntfs;$m['same-account-second-ace']='Write';$script:sddlSnap['D:extra']=$m}
    $r=Set-DeployFolderShare $folderPath 'TxShare' $txGrants $true @(7) $log
    Assert ($r.Kind -eq 'Attention' -and $r.Status -ceq 'Attention' -and $r.DriftDetected.Count -eq 1 -and $r.DriftDetected[0].Resource -match '^NTFS ' -and $r.ManualRecoverySteps.Count -ge 1 -and $script:sddl -ceq 'D:extra' -and -not ($script:calls -contains 'RestoreNtfs')) 'An extra same-account NTFS ACE added by someone else is kept and reported with manual recovery guidance'
    # Administrators replaced by another Full principal (same ACE count): the share is not ours any more.
    Reset-TxState;$script:failAt='ShareCreateAfter';$script:drift={foreach($e in @($script:shareAccess['TxShare'])){if($e.AccessRight -eq 'Full'){$e.AccountName="$pc\swapped-admin"}}}
    $r=Set-DeployFolderShare $folderPath 'TxShare' $txGrants $true @(7) $log
    Assert ($r.Kind -eq 'Attention' -and $r.Status -ceq 'Attention' -and $r.DriftDetected.Count -eq 1 -and $r.DriftDetected[0].Resource -match 'SMB share TxShare' -and $r.ManualRecoverySteps.Count -ge 1) 'Replacing the Full principal with another one (same ACE count) is reported as drift with manual recovery guidance'
    Assert ($script:shares.ContainsKey('TxShare') -and -not ($script:calls -contains 'RemoveShare:TxShare') -and @($script:shareAccess['TxShare'] | Where-Object {$_.AccountName -ieq "$pc\swapped-admin"}).Count -eq 1 -and $script:ntfs.Count -eq 0) 'The share whose Full principal was swapped externally is never deleted; NTFS this run changed is still rolled back'
    # A share with this name created concurrently by someone else: New-SmbShare created nothing, so it is not ours.
    Reset-TxState;$script:failAt='ShareCreateExternal'
    $r=Set-DeployFolderShare $folderPath 'TxShare' $txGrants $true @(7) $log
    Assert ($r.Kind -eq 'Attention' -and $r.DriftDetected.Count -eq 1 -and $r.DriftDetected[0].Resource -match 'SMB share TxShare' -and $script:shares.ContainsKey('TxShare') -and $script:shares['TxShare'].Description -ceq 'external' -and -not ($script:calls -contains 'RemoveShare:TxShare') -and $script:ntfs.Count -eq 0) 'A share created concurrently by someone else is never removed by a failing ShareCreate'
    $script:drift=$null
    # P1-D: drift on tracked share attributes (Description / FolderEnumerationMode) after our ShareCreate.
    foreach($attr in @(@{Name='Description';Value='changed by an admin'},@{Name='FolderEnumerationMode';Value='Unrestricted'})){
        Reset-TxState;$script:failAt='FirewallNew';$script:driftAttr=$attr;$script:drift={$script:shares['TxShare'].($script:driftAttr.Name)=$script:driftAttr.Value}
        $r=Set-DeployFolderShare $folderPath 'TxShare' $txGrants $true @(7) $log
        Assert ($r.Status -ceq 'Attention' -and $r.DriftDetected.Count -eq 1 -and $r.DriftDetected[0].Resource -match 'SMB share TxShare' -and $script:shares.ContainsKey('TxShare') -and [string]$script:shares['TxShare'].($attr.Name) -ceq $attr.Value -and -not ($script:calls -contains 'RemoveShare:TxShare')) ("Drift on share "+$attr.Name+" is never deleted or overwritten and is reported")
        Assert (($r.ManualRecoverySteps -join ' ') -match 'TxShare' -and $r.DriftDetected[0].Actual -match [regex]::Escape($attr.Value) -and $script:ntfs.Count -eq 0 -and $script:service.StartType -ceq 'Disabled') ("Drift on share "+$attr.Name+" names the manual-recovery item while the other resources are still rolled back")
    }
    # P1-B: an existing rule is reused only when its real filters verify as LAN-only SMB.
    $unsafeRules=@(
        @{Label='RemoteAddress Any';Pattern='RemoteAddress';Rule={New-MockFwRule 'TechMaster-LAN-SMB-TCP' 'True' -RemoteAddress 'Any'}},
        @{Label='RemoteAddress 0.0.0.0/0';Pattern='RemoteAddress';Rule={New-MockFwRule 'TechMaster-LAN-SMB-TCP' 'False' -RemoteAddress '0.0.0.0/0'}},
        @{Label='RemoteAddress other subnet';Pattern='RemoteAddress';Rule={New-MockFwRule 'TechMaster-LAN-SMB-TCP' 'True' -RemoteAddress '10.0.0.0/8'}},
        @{Label='RemoteAddress missing';Pattern='RemoteAddress';Rule={New-MockFwRule 'TechMaster-LAN-SMB-TCP' 'True' -RemoteAddress ''}},
        @{Label='Profile Any';Pattern='Profile';Rule={New-MockFwRule 'TechMaster-LAN-SMB-TCP' 'True' -Profile 'Any'}},
        @{Label='Profile Private + Public';Pattern='Profile';Rule={New-MockFwRule 'TechMaster-LAN-SMB-TCP' 'True' -Profile 'Private, Public'}},
        @{Label='Direction Outbound';Pattern='Direction';Rule={New-MockFwRule 'TechMaster-LAN-SMB-TCP' 'True' -Direction 'Outbound'}},
        @{Label='Action Block';Pattern='Action';Rule={New-MockFwRule 'TechMaster-LAN-SMB-TCP' 'True' -Action 'Block'}},
        @{Label='extra local port';Pattern='LocalPort';Rule={New-MockFwRule 'TechMaster-LAN-SMB-TCP' 'True' -Ports @('139','445','3389')}},
        @{Label='wrong protocol';Pattern='Protocol';Rule={New-MockFwRule 'TechMaster-LAN-SMB-TCP' 'True' -Protocol 'UDP' -Ports @('139','445')}},
        @{Label='application restriction';Pattern='Application filter';Rule={New-MockFwRule 'TechMaster-LAN-SMB-TCP' 'True' -Program 'C:\Windows\System32\svchost.exe'}})
    foreach($case in $unsafeRules){
        Reset-TxState;$script:rules['TechMaster-LAN-SMB-TCP']=& $case.Rule;$base=Get-TxSnapshot
        Throws {Set-DeployFolderShare $folderPath 'TxShare' $txGrants $true @() $log} ("Existing rule with "+$case.Label+" is refused at preflight") $case.Pattern
        Assert ($script:calls.Count -eq 0 -and (Get-TxSnapshot) -ceq $base) ("Refusing a rule with "+$case.Label+" performs zero mutations")
        $unsafeState=@(Get-DeployShareFirewallState | Where-Object Name -eq 'TechMaster-LAN-SMB-TCP')[0]
        Assert ($unsafeState.Exists -and -not $unsafeState.Safe -and -not $unsafeState.Enabled -and $unsafeState.Problems.Count -ge 1) ("State never reports a rule with "+$case.Label+" as ready")
        Throws {Enable-DeployShareFirewall $log} ("Enable-DeployShareFirewall refuses a rule with "+$case.Label) $case.Pattern
    }
    Reset-TxState
    foreach($name in 'TechMaster-LAN-SMB-TCP','TechMaster-LAN-NetBIOS-UDP'){$script:rules[$name]=New-MockFwRule $name 'True'}
    $safeState=@(Get-DeployShareFirewallState)
    Assert (@($safeState | Where-Object {$_.Safe -and $_.Enabled}).Count -eq 2) 'Verified LAN-only rules are reported ready'
    $script:rules['TechMaster-LAN-NetBIOS-UDP']=New-MockFwRule 'TechMaster-LAN-NetBIOS-UDP' 'True' -RemoteAddress 'Any'
    Assert ((Get-DeployShareState).FirewallReady -eq $false) 'FirewallReady is false when any existing rule is not verified LAN-only'

    # Preflight failures: no mutation at all.
    Reset-TxState
    $script:shares['TxShare']=[pscustomobject]@{Name='TxShare';Path=$other;Special=$false};$script:shareAccess['TxShare']=@()
    Throws {Set-DeployFolderShare $folderPath 'TxShare' $txGrants $true @(7) $log} 'A share name used for another folder fails preflight' 'thư mục khác'
    $script:shares.Remove('TxShare');$script:shareAccess.Remove('TxShare')
    $base=Get-TxSnapshot
    Throws {Set-DeployFolderShare (Join-Path $temp 'missing') 'TxShare' $txGrants $true @(7) $log} 'A missing folder fails preflight' 'Không tìm thấy'
    Throws {Set-DeployFolderShare $folderPath 'TxShare' @([pscustomobject]@{Role='Print';Access='Read'}) $true @(7) $log} 'A missing local account fails preflight' 'Chưa có tài khoản print'
    Throws {Set-DeployFolderShare $folderPath 'TxShare' $txGrants $true @(99) $log} 'A profile index that does not exist fails preflight' 'kết nối mạng'
    $script:rules['TechMaster-LAN-SMB-TCP']=New-MockFwRule 'TechMaster-LAN-SMB-TCP' 'False' -Profile 'Public'
    Throws {Set-DeployFolderShare $folderPath 'TxShare' $txGrants $true @() $log} 'An existing rule that already covers Public / Any is refused' 'Public'
    $script:rules.Remove('TechMaster-LAN-SMB-TCP')
    $script:admin=$false
    Throws {Set-DeployFolderShare $folderPath 'TxShare' $txGrants $true @(7) $log} 'Insufficient elevation fails preflight' 'admin required'
    $script:admin=$true
    Assert ($script:calls.Count -eq 0 -and (Get-TxSnapshot) -ceq $base) 'Preflight failures perform zero mutations'

    # Server service already running: not touched. Public profile opt-in vs decline.
    Reset-TxState;$script:service=[pscustomobject]@{Status='Running';StartType='Manual'}
    $r=Set-DeployFolderShare $folderPath 'TxShare' $txGrants $false @() $log
    Assert ($r.Status -ceq 'Success' -and $r.Kind -eq 'Attention' -and $r.Message -match 'Public' -and -not @($script:calls | Where-Object {([string]$_) -like 'SetType:*' -or ([string]$_) -like 'Start:*'}).Count -and ($script:netProfiles | Where-Object {$_.InterfaceIndex -eq 7}).NetworkCategory -ceq 'Public' -and -not @($script:calls | Where-Object {([string]$_) -like 'Private:*'}).Count) 'Declining the profile opt-in never turns Public into Private; a running Server service is left alone'
    $r=Set-DeployFolderShare $folderPath 'TxShare' $txGrants $false @(12) $log
    Assert (-not @($script:calls | Where-Object {([string]$_) -like 'Private:*'}).Count -and ($script:netProfiles | Where-Object {$_.InterfaceIndex -eq 7}).NetworkCategory -ceq 'Public') 'Opting in an interface that is already Private changes nothing, and other interfaces stay Public'
    $r=Set-DeployFolderShare $folderPath 'TxShare' $txGrants $false @(7) $log
    Assert ($r.Kind -eq 'Success' -and ($script:netProfiles | Where-Object {$_.InterfaceIndex -eq 7}).NetworkCategory -ceq 'Private' -and ($script:netProfiles | Where-Object {$_.InterfaceIndex -eq 12}).NetworkCategory -ceq 'Private') 'Only the explicitly opted-in Public interface is changed'

    # Security evidence: no credential material, no Everyone / Guest / anonymous in the evidence trail.
    $logText=Get-Content -LiteralPath $log -Raw
    Assert ($logText -notmatch '(?i)password|securestring|credential|everyone|guest|anonymous' -and $logText -match 'mutation-applied' -and $logText -match 'rollback-restored' -and $logText -match 'rollback-drift' -and $logText -match 'rollback-failed') 'The log records mutations and rollback outcomes without passwords, SecureString or Everyone / Guest entries'
    Write-Host "PASS: $checks LAN share assertions; real NTFS entries, protected folders, share names, share / NTFS permissions, LAN-only firewall, network profile, verification, transaction rollback, Deny preservation, firewall filter verification, mutate-then-throw and share drift guard."
}finally{if(Test-Path $temp){Remove-Item -LiteralPath $temp -Recurse -Force}}
