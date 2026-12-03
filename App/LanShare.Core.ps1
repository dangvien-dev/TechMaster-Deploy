# Share a local folder on the LAN for the TechMaster accounts (scan / share / print): share and NTFS
# permissions per account, a LAN-only firewall rule and, only when asked, a Public network made Private.
# Password-protected sharing stays on; Everyone / Guest access is never added.
. (Join-Path $PSScriptRoot 'LanAccounts.Core.ps1')
$script:DeployShareFirewallGroup='TechMaster LAN'
$script:DeployShareFirewallRules=@(
    [pscustomobject]@{Name='TechMaster-LAN-SMB-TCP';DisplayName='TechMaster - Chia sẻ file trong LAN (TCP 139, 445)';Protocol='TCP';Ports=@('139','445')},
    [pscustomobject]@{Name='TechMaster-LAN-NetBIOS-UDP';DisplayName='TechMaster - Tên máy trong LAN (UDP 137, 138)';Protocol='UDP';Ports=@('137','138')})
$script:DeployShareAccessLabels=@{None='Không';Read='Chỉ đọc';Change='Đọc & ghi'}
function Get-DeployShareFolderCheck([string]$Path) {
    if([string]::IsNullOrWhiteSpace($Path)){throw 'Chọn thư mục cần chia sẻ.'}
    $Path=$Path.Trim()
    if($Path.StartsWith('\\')){throw 'Chỉ chia sẻ thư mục trên ổ của máy này, không chọn đường dẫn mạng.'}
    $full=[IO.Path]::GetFullPath($Path)
    if($full.Length -gt 3){$full=$full.TrimEnd('\')}
    if($full -notmatch '^[A-Za-z]:\\'){throw 'Chọn thư mục trên ổ đĩa của máy này (dạng D:\TenThuMuc).'}
    if(-not (Test-Path -LiteralPath $full -PathType Container)){throw ('Không tìm thấy thư mục: '+$full)}
    $item=Get-Item -LiteralPath $full -Force -ErrorAction Stop
    if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Thư mục là liên kết (junction / symlink); chọn thư mục thật.'}
    if((Get-DeployShareDriveType $full) -ne 'Fixed'){throw 'Chỉ chia sẻ thư mục trên ổ cứng trong máy (không phải USB, ổ mạng, ổ CD).'}
    $system=([string]$env:SystemDrive).TrimEnd('\')+'\'
    $windows=([string]$env:WINDIR).TrimEnd('\')
    $usersRoot=Join-Path $system 'Users'
    $blocked=@($system,$usersRoot,[string]$env:ProgramFiles,[string]${env:ProgramFiles(x86)},[string]$env:ProgramData) | Where-Object {$_} | ForEach-Object {$_.TrimEnd('\')}
    $compare=$full.TrimEnd('\')
    if($compare -ieq $system.TrimEnd('\') -or $compare -ieq $windows -or $compare.StartsWith($windows+'\',[StringComparison]::OrdinalIgnoreCase) -or ($blocked -icontains $compare)){throw ('Không chia sẻ thư mục hệ thống: '+$full)}
    # A whole profile (C:\Users\<name>) exposes AppData, browser data and saved passwords.
    $parent=if($full -match '^[A-Za-z]:\\$'){''}else{[string][IO.Path]::GetDirectoryName($full)}
    if($parent -ieq $usersRoot){throw ('Không chia sẻ cả thư mục người dùng '+$full+'; chọn thư mục con, ví dụ Documents\ChiaSe.')}
    $warning=if($full -match '^[A-Za-z]:\\$'){'Đang chia sẻ cả ổ '+$full.Substring(0,2)+'; nên chia sẻ một thư mục riêng.'}else{''}
    [pscustomobject]@{Path=$full;Warning=$warning;DefaultName=(ConvertTo-DeployShareName $full)}
}
function Get-DeployShareDriveType([string]$Path) {[string]([IO.DriveInfo]::new($Path.Substring(0,1))).DriveType}
function ConvertTo-DeployShareName([string]$Path) {
    $leaf=if($Path -match '^([A-Za-z]):\\$'){'Data_'+$Matches[1].ToUpperInvariant()}else{Split-Path -Leaf $Path}
    # Copiers and old devices handle plain ASCII names best.
    $plain=($leaf -creplace 'đ','d' -creplace 'Đ','D').Normalize([Text.NormalizationForm]::FormD)
    $plain=-join @($plain.ToCharArray() | Where-Object {[Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne [Globalization.UnicodeCategory]::NonSpacingMark})
    $plain=($plain -replace '[\\/\[\]:|<>+=;,?*"]','_' -replace '\s+','_').Trim('_','.',' ')
    if($plain.Length -gt 40){$plain=$plain.Substring(0,40)}
    if(-not $plain){$plain='ChiaSe'}
    return $plain
}
function Test-DeployShareName([string]$Name) {
    if([string]::IsNullOrWhiteSpace($Name) -or $Name.Length -gt 80){return $false}
    if($Name -match '[\\/\[\]:|<>+=;,?*"]' -or $Name.EndsWith('$') -or $Name.EndsWith('.') -or $Name -ne $Name.Trim()){return $false}
    return -not ($Name -in 'ADMIN','IPC','PRINT','FAX','NETLOGON','SYSVOL')
}
function ConvertTo-DeploySharePath([string]$Path) {([string]$Path).TrimEnd('\') + $(if(([string]$Path).TrimEnd('\') -match '^[A-Za-z]:$'){'\'}else{''})}
function Get-DeployAdminsAccount {([Security.Principal.SecurityIdentifier]$script:DeployLanAdminsSid).Translate([Security.Principal.NTAccount]).Value}
function Get-DeployShareRights([string]$Access) {if($Access -eq 'Change'){[Security.AccessControl.FileSystemRights]::Modify}else{[Security.AccessControl.FileSystemRights]::ReadAndExecute}}
function Get-DeployFolderSddl([string]$Path) {
    [IO.DirectoryInfo]::new($Path).GetAccessControl([Security.AccessControl.AccessControlSections]::Access).GetSecurityDescriptorSddlForm([Security.AccessControl.AccessControlSections]::Access)
}
# Replaces only the explicit Allow entries of this account on the folder. Explicit Deny entries, inherited entries
# and every other identity stay untouched (a Deny is never purged just to make the requested access look applied).
function Set-DeployFolderAccess([string]$Path,[string]$Account,[ValidateSet('None','Read','Change')][string]$Access) {
    $dir=[IO.DirectoryInfo]::new($Path)
    $security=$dir.GetAccessControl([Security.AccessControl.AccessControlSections]::Access)
    $identity=[Security.Principal.NTAccount]::new($Account)
    $sid=$identity.Translate([Security.Principal.SecurityIdentifier])
    $managed=@($security.GetAccessRules($true,$false,[Security.Principal.SecurityIdentifier]) | Where-Object {$_.IdentityReference -eq $sid -and $_.AccessControlType -eq [Security.AccessControl.AccessControlType]::Allow})
    foreach($rule in $managed){[void]$security.RemoveAccessRuleSpecific($rule)}
    if($Access -ne 'None'){
        $inherit=[Security.AccessControl.InheritanceFlags]::ContainerInherit -bor [Security.AccessControl.InheritanceFlags]::ObjectInherit
        $rule=[Security.AccessControl.FileSystemAccessRule]::new($identity,(Get-DeployShareRights $Access),$inherit,[Security.AccessControl.PropagationFlags]::None,[Security.AccessControl.AccessControlType]::Allow)
        $security.AddAccessRule($rule)
    }
    $dir.SetAccessControl($security)
}
# Effective access TechMaster manages for this account: the best explicit Allow, lowered by any Deny (explicit or
# inherited) that overlaps it, so a Deny that blocks the requested access is reported instead of hidden.
function Get-DeployFolderAccess([string]$Path,[string]$Account) {
    $security=[IO.DirectoryInfo]::new($Path).GetAccessControl([Security.AccessControl.AccessControlSections]::Access)
    $sid=[Security.Principal.NTAccount]::new($Account).Translate([Security.Principal.SecurityIdentifier])
    $best='None'
    foreach($rule in $security.GetAccessRules($true,$false,[Security.Principal.SecurityIdentifier])){
        if($rule.IdentityReference -ne $sid -or $rule.AccessControlType -ne [Security.AccessControl.AccessControlType]::Allow){continue}
        if(([int]$rule.InheritanceFlags -band 3) -ne 3){continue}
        $rights=[int]$rule.FileSystemRights
        if(($rights -band [int][Security.AccessControl.FileSystemRights]::Modify) -eq [int][Security.AccessControl.FileSystemRights]::Modify){$best='Change'}
        elseif($best -eq 'None' -and ($rights -band [int][Security.AccessControl.FileSystemRights]::ReadAndExecute) -eq [int][Security.AccessControl.FileSystemRights]::ReadAndExecute){$best='Read'}
    }
    $readBits=[int][Security.AccessControl.FileSystemRights]::ReadAndExecute
    $writeBits=[int][Security.AccessControl.FileSystemRights]::Modify -band (-bnot $readBits)
    foreach($rule in $security.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])){
        if($rule.IdentityReference -ne $sid -or $rule.AccessControlType -ne [Security.AccessControl.AccessControlType]::Deny){continue}
        $denied=[int]$rule.FileSystemRights
        if(($denied -band $readBits) -ne 0){$best='None'}
        elseif(($denied -band $writeBits) -ne 0 -and $best -eq 'Change'){$best='Read'}
    }
    return $best
}
function Get-DeployShareAccessMap([string]$Name,$Accounts,[switch]$Raw) {
    $map=@{}
    foreach($account in @($Accounts)){$map[[string]$account]='None'}
    foreach($entry in @(Get-SmbShareAccess -Name $Name -ErrorAction Stop)){
        if([string]$entry.AccessControlType -ne 'Allow'){continue}
        foreach($account in @($Accounts)){
            if([string]$entry.AccountName -ine [string]$account){continue}
            $right=[string]$entry.AccessRight
            # Raw keeps Full apart so an update can lower it; the UI shows Full as read & write.
            $map[[string]$account]=if($Raw -and $right -in 'Full','Change','Read'){$right}elseif($right -in 'Full','Change'){'Change'}elseif($right -eq 'Read'){'Read'}else{'None'}
        }
    }
    return $map
}
# Reasons an existing firewall rule cannot be verified as the LAN-only SMB rule described by $Spec (empty = verified).
# Reads the real rule and its address / port / application filters; anything missing or different is unsafe.
function Get-DeployShareFirewallRuleProblems($Rule,$Spec) {
    $problems=@()
    $ruleDir=[string]$Rule.Direction;$ruleAction=[string]$Rule.Action;$ruleProfile=[string]$Rule.Profile
    if($ruleDir -ne 'Inbound'){$problems+=("Direction '"+$ruleDir+"' (cần Inbound)")}
    if($ruleAction -ne 'Allow'){$problems+=("Action '"+$ruleAction+"' (cần Allow)")}
    $tokens=@($ruleProfile -split '[,\s]+' | Where-Object {$_})
    if(-not $tokens.Count -or @($tokens | Where-Object {$_ -notin 'Private','Domain'}).Count){$problems+=("Profile '"+$ruleProfile+"' (chỉ được Private / Domain, không Public hoặc Any)")}
    try{
        $addr=@(Get-NetFirewallAddressFilter -AssociatedNetFirewallRule $Rule -ErrorAction Stop)[0]
        $remote=@($addr.RemoteAddress | Where-Object {$null -ne $_ -and [string]$_ -ne ''} | ForEach-Object {[string]$_})
        if($remote.Count -ne 1 -or $remote[0] -ne 'LocalSubnet'){$problems+=("RemoteAddress '"+($remote -join ',')+"' (chỉ được LocalSubnet)")}
    }catch{$problems+='Không đọc được RemoteAddress filter'}
    try{
        $port=@(Get-NetFirewallPortFilter -AssociatedNetFirewallRule $Rule -ErrorAction Stop)[0]
        $localPorts=@($port.LocalPort | Where-Object {$null -ne $_ -and [string]$_ -ne ''} | ForEach-Object {[string]$_} | Sort-Object)
        $wanted=@($Spec.Ports | Sort-Object)
        if([string]$port.Protocol -ne $Spec.Protocol){$problems+=("Protocol '"+[string]$port.Protocol+"' (cần "+$Spec.Protocol+")")}
        if(($localPorts -join ',') -ne ($wanted -join ',')){$problems+=("LocalPort '"+($localPorts -join ',')+"' (cần "+($wanted -join ',')+")")}
        $remotePorts=@($port.RemotePort | Where-Object {$null -ne $_ -and [string]$_ -ne '' -and [string]$_ -ne 'Any'})
        if($remotePorts.Count){$problems+=("RemotePort '"+($remotePorts -join ',')+"' (cần Any)")}
    }catch{$problems+='Không đọc được Port filter'}
    try{
        $app=@(Get-NetFirewallApplicationFilter -AssociatedNetFirewallRule $Rule -ErrorAction Stop)[0]
        $program=[string]$app.Program;$package=[string]$app.Package
        if($program -and $program -ne 'Any'){$problems+=("Application filter Program '"+$program+"' (luật bị ràng buộc theo ứng dụng, không xác minh được)")}
        if($package -and $package -ne 'Any'){$problems+=("Application filter Package '"+$package+"' (luật bị ràng buộc theo ứng dụng, không xác minh được)")}
    }catch{$problems+='Không đọc được Application filter'}
    return $problems
}
# Enabled = enabled AND verified LAN-only, so callers that only read Enabled never treat an unsafe rule as ready.
function Get-DeployShareFirewallState {
    foreach($spec in $script:DeployShareFirewallRules){
        $rule=@(Get-NetFirewallRule -Name $spec.Name -ErrorAction SilentlyContinue)[0]
        $problems=@();if($rule){$problems=@(Get-DeployShareFirewallRuleProblems $rule $spec)}
        $raw=[bool]($rule -and [string]$rule.Enabled -eq 'True')
        [pscustomobject]@{Name=$spec.Name;Exists=[bool]$rule;Enabled=[bool]($raw -and -not $problems.Count);RawEnabled=$raw;Safe=[bool]($rule -and -not $problems.Count);Problems=@($problems)}
    }
}
function Enable-DeployShareFirewall([string]$LogPath) {
    foreach($spec in $script:DeployShareFirewallRules){
        $rule=@(Get-NetFirewallRule -Name $spec.Name -ErrorAction SilentlyContinue)[0]
        # Own rules: LAN subnet only, never the Public profile; built-in rules are left untouched.
        if($rule){
            $problems=@(Get-DeployShareFirewallRuleProblems $rule $spec)
            if($problems.Count){throw ("Luật tường lửa có sẵn '"+$spec.Name+"' không xác minh được là chỉ-LAN: "+($problems -join '; ')+'. Sửa hoặc xóa luật đó thủ công rồi chạy lại; TechMaster không mở rộng phạm vi tường lửa.')}
        }
        if(-not $rule){New-DeployShareFirewallRule $spec;Write-DeployWindowsToolsLog $LogPath 'firewall-rule-created' $spec.Name}
        elseif([string]$rule.Enabled -ne 'True'){Enable-NetFirewallRule -Name $spec.Name -ErrorAction Stop;Write-DeployWindowsToolsLog $LogPath 'firewall-rule-enabled' $spec.Name}
    }
}
function Get-DeployNetworkProfiles {
    @(Get-NetConnectionProfile -ErrorAction Stop | ForEach-Object {[pscustomobject]@{Index=[int]$_.InterfaceIndex;Alias=[string]$_.InterfaceAlias;Name=[string]$_.Name;Category=[string]$_.NetworkCategory}})
}
function Get-DeployShareAddresses($Profiles) {
    $addresses=@()
    foreach($profile in @($Profiles | Where-Object {$_.Category -ne 'Public'})){
        try{$addresses+=@(Get-NetIPAddress -InterfaceIndex $profile.Index -AddressFamily IPv4 -ErrorAction Stop | Where-Object {[string]$_.IPAddress -notmatch '^(169\.254|127)\.'} | ForEach-Object {[string]$_.IPAddress})}catch{}
    }
    @($addresses | Select-Object -Unique)
}
function Get-DeployShareState([string]$Path='') {
    $computer=[string]$env:COMPUTERNAME
    $accounts=foreach($spec in $script:DeployLanRoles){
        $exists=$false;try{$exists=[bool](Find-DeployLanUser $spec.Name)}catch{}
        [pscustomobject]@{Role=$spec.Role;Name=$spec.Name;Account=($computer+'\'+$spec.Name);Exists=$exists}
    }
    $folder=$null;$folderError=''
    if($Path){try{$folder=Get-DeployShareFolderCheck $Path}catch{$folderError=$_.Exception.GetBaseException().Message}}
    $shares=@();$sharesError=''
    try{$shares=@(Get-SmbShare -ErrorAction Stop | Where-Object {-not $_.Special -and -not ([string]$_.Name).EndsWith('$')} | ForEach-Object {[pscustomobject]@{Name=[string]$_.Name;Path=[string]$_.Path}})}catch{$sharesError=$_.Exception.GetBaseException().Message}
    $existing=$null;$current=@{}
    if($folder){
        $existing=@($shares | Where-Object {(ConvertTo-DeploySharePath $_.Path) -ieq $folder.Path})[0]
        if($existing){try{$current=Get-DeployShareAccessMap $existing.Name @($accounts | ForEach-Object {$_.Account})}catch{}}
    }
    $firewall=@();try{$firewall=@(Get-DeployShareFirewallState)}catch{}
    $profiles=@();$profileError=''
    try{$profiles=@(Get-DeployNetworkProfiles)}catch{$profileError=$_.Exception.GetBaseException().Message}
    $server='';try{$server=[string](Get-Service -Name LanmanServer -ErrorAction Stop).Status}catch{}
    [pscustomobject]@{Computer=$computer;Accounts=@($accounts);Folder=$folder;FolderError=$folderError;Shares=$shares;SharesError=$sharesError;Existing=$existing;CurrentAccess=$current;Firewall=$firewall;FirewallReady=[bool](@($firewall).Count -and -not @($firewall | Where-Object {-not $_.Enabled}).Count);Profiles=$profiles;ProfileError=$profileError;Server=$server}
}
# ---- Host-side share transaction: before-state, mutation journal, postconditions, rollback ----
# Journal entries are plain data (Type + Target + Before/After strings) so that rollback can re-read and restore
# the exact resource later. Nothing in a journal entry or log holds a password or any credential material.
function Restore-DeployFolderSddl([string]$Path,[string]$Sddl) {
    $dir=[IO.DirectoryInfo]::new($Path)
    $security=$dir.GetAccessControl([Security.AccessControl.AccessControlSections]::Access)
    $security.SetSecurityDescriptorSddlForm($Sddl,[Security.AccessControl.AccessControlSections]::Access)
    $dir.SetAccessControl($security)
}
function Get-DeployShareRuleStatus([string]$Name) {
    $rule=@(Get-NetFirewallRule -Name $Name -ErrorAction SilentlyContinue)[0]
    if(-not $rule){return 'Absent'}
    if([string]$rule.Enabled -eq 'True'){return 'Enabled'}
    return 'Disabled'
}
# One comparable string for a whole share (path, description, enumeration mode and every ACL entry); 'Absent' when the
# share does not exist. Any change to a tracked attribute is therefore visible to the rollback drift guard.
function Get-DeployShareCombinedState([string]$Name) {
    $share=@(Get-SmbShare -ErrorAction Stop | Where-Object {[string]$_.Name -ieq $Name})[0]
    if(-not $share){return 'Absent'}
    $acl=@(Get-SmbShareAccess -Name $Name -ErrorAction Stop | Where-Object {$_} | ForEach-Object {([string]$_.AccountName).ToLowerInvariant()+'='+[string]$_.AccessControlType+':'+[string]$_.AccessRight} | Sort-Object)
    return ((ConvertTo-DeploySharePath $share.Path)+'|desc='+[string]$share.Description+'|enum='+[string]$share.FolderEnumerationMode+'|'+($acl -join ';'))
}
# Problems with a share and its share-level ACL for the managed grants (empty list = confirmed).
function Get-DeployShareAclProblems([string]$ShareName,[string]$FolderPath,$Grants) {
    $problems=@()
    $share=@(Get-SmbShare -ErrorAction Stop | Where-Object {[string]$_.Name -ieq $ShareName})[0]
    if(-not $share -or (ConvertTo-DeploySharePath $share.Path) -ine $FolderPath){return @('Windows chưa ghi nhận thư mục chia sẻ.')}
    $after=Get-DeployShareAccessMap $ShareName @($Grants | ForEach-Object {$_.Account})
    foreach($grant in @($Grants)){
        if($after[$grant.Account] -ne $grant.Access){$problems+=('Quyền chia sẻ của '+$grant.Name+' đang là '+$script:DeployShareAccessLabels[$after[$grant.Account]]+'.')}
    }
    return $problems
}
function Get-DeployShareStepState($Entry) {
    $t=$Entry.Target
    switch($Entry.Type){
        'Ntfs' {return [string](Get-DeployFolderSddl $t.Path)}
        'ShareCreate' {return [string](Get-DeployShareCombinedState $t.Name)}
        'ShareAccess' {$map=Get-DeployShareAccessMap $t.Name @($t.Account) -Raw;return [string]$map[$t.Account]}
        'FirewallRule' {return [string](Get-DeployShareRuleStatus $t.RuleName)}
        'ServiceStartType' {return [string](Get-Service -Name LanmanServer -ErrorAction Stop).StartType}
        'ServiceRun' {return [string](Get-Service -Name LanmanServer -ErrorAction Stop).Status}
        'NetProfile' {$found=@(Get-DeployNetworkProfiles | Where-Object {$_.Index -eq $t.Index})[0];return [string]$found.Category}
    }
    throw ('Loại thay đổi không hỗ trợ: '+$Entry.Type)
}
# Postcondition read-back after one mutation; throws a user-readable message when Windows does not confirm it.
function Assert-DeployShareStep($Entry) {
    $t=$Entry.Target
    switch($Entry.Type){
        'Ntfs' {$now=Get-DeployFolderAccess $t.Path $t.Account;if($now -ne $t.Access){throw ('Quyền NTFS của '+$t.Name+' đang là '+$script:DeployShareAccessLabels[$now]+'.')}}
        'ShareCreate' {$problems=@(Get-DeployShareAclProblems $t.Name $t.Path $t.Grants);if($problems.Count){throw ($problems -join ' ')}}
        'ShareAccess' {$problems=@(Get-DeployShareAclProblems $t.Name $t.Path @($t.Grant));if($problems.Count){throw ($problems -join ' ')}}
        'FirewallRule' {if($Entry.After -ne 'Enabled'){throw ('Windows chưa xác nhận luật tường lửa '+$t.RuleName+'.')}}
        'ServiceStartType' {if($Entry.After -ne 'Automatic'){throw 'Windows chưa xác nhận kiểu khởi động Automatic của dịch vụ Server.'}}
        'ServiceRun' {if($Entry.After -ne 'Running'){throw 'Dịch vụ Server (LanmanServer) chưa chạy.'}}
        'NetProfile' {if($Entry.After -ne 'Private'){throw ('Windows chưa xác nhận mạng '+$t.Alias+' đã chuyển sang Private.')}}
    }
}
function Restore-DeployShareStep($Entry) {
    $t=$Entry.Target
    switch($Entry.Type){
        'Ntfs' {Restore-DeployFolderSddl $t.Path $Entry.Before}
        'ShareCreate' {Remove-SmbShare -Name $t.Name -Force -ErrorAction Stop | Out-Null}
        'ShareAccess' {
            $map=Get-DeployShareAccessMap $t.Name @($t.Account) -Raw;$now=[string]$map[$t.Account]
            if($now -ne 'None'){Revoke-SmbShareAccess -Name $t.Name -AccountName $t.Account -Force -ErrorAction Stop | Out-Null}
            if($Entry.Before -ne 'None'){Grant-SmbShareAccess -Name $t.Name -AccountName $t.Account -AccessRight $Entry.Before -Force -ErrorAction Stop | Out-Null}
        }
        'FirewallRule' {
            if($Entry.Before -eq 'Absent'){Remove-NetFirewallRule -Name $t.RuleName -ErrorAction Stop}
            elseif($Entry.Before -eq 'Disabled'){Disable-NetFirewallRule -Name $t.RuleName -ErrorAction Stop}
            else{throw ('Không có cách hoàn tác từ trạng thái '+$Entry.Before)}
        }
        'ServiceStartType' {Set-Service -Name LanmanServer -StartupType $Entry.Before -ErrorAction Stop}
        # No -Force: stopping LanmanServer must not silently stop dependent services.
        'ServiceRun' {if($Entry.Before -eq 'Stopped'){Stop-Service -Name LanmanServer -ErrorAction Stop}else{throw ('Không có cách hoàn tác từ trạng thái dịch vụ '+$Entry.Before)}}
        'NetProfile' {Set-NetConnectionProfile -InterfaceIndex $t.Index -NetworkCategory $Entry.Before -ErrorAction Stop}
        default {throw ('Loại thay đổi không hỗ trợ: '+$Entry.Type)}
    }
}
# Ownership check for the mutate-then-throw path: is the live state exactly what this invocation planned to write?
# Scalar resources: the live value must be one of the Expected / Partial values. NTFS: every ACE except this
# account's explicit Allow entries must equal the before-state and the DACL-protected bit must be unchanged. SMB share: path, description, enumeration mode and
# the exact set of ACL entries must match the planned New-SmbShare arguments. Anything else (including a share
# somebody else created, or any attribute changed by someone else) is NOT owned and is never rolled back.
function Test-DeployNtfsDeltaOwned([string]$Path,[string]$Account,[string]$Access,[string]$Before,[string]$Current) {
    $sid=[Security.Principal.NTAccount]::new($Account).Translate([Security.Principal.SecurityIdentifier]).Value
    $split={param($sddl)
        $sd=[Security.AccessControl.RawSecurityDescriptor]::new($sddl)
        $other=@();$managed=@()
        if($sd.DiscretionaryAcl){
            foreach($ace in $sd.DiscretionaryAcl){
                $isInherited=(([int]$ace.AceFlags -band 0x10) -ne 0)
                if(-not $isInherited -and $ace.AceType -eq [Security.AccessControl.AceType]::AccessAllowed -and $ace.SecurityIdentifier.Value -eq $sid){$managed+=([int]$ace.AceFlags).ToString()+'|'+([int]$ace.AccessMask).ToString()}
                else{$other+=([string]$ace.AceType+'|'+[int]$ace.AceFlags+'|'+[int]$ace.AccessMask+'|'+$ace.SecurityIdentifier.Value)}
            }
        }
        # Only the DACL-protected bit matters: Windows sets/clears the auto-inherit bits by itself when it writes a DACL.
        [pscustomobject]@{Protected=[bool]($sd.ControlFlags -band [Security.AccessControl.ControlFlags]::DiscretionaryAclProtected);Other=($other -join ';');Managed=(@($managed | Sort-Object) -join ';')}
    }
    $b=& $split $Before;$c=& $split $Current
    if($b.Protected -ne $c.Protected -or $b.Other -cne $c.Other){return $false}
    # Exact expected set of this account's explicit Allow ACEs (flags|mask) as Set-DeployFolderAccess writes it: none for
    # 'None', otherwise exactly one ContainerInherit+ObjectInherit ACE with the planned rights. Any extra, replaced or
    # modified ACE of the same SID (e.g. added by an administrator after our change) is therefore not owned.
    # Windows stores the ACE mask with SYNCHRONIZE added (ReadAndExecute 0x200A9 -> 0x1200A9, Modify 0x301BF -> 0x1301BF).
    $expected=if($Access -eq 'None'){''}else{'3|'+(([int](Get-DeployShareRights $Access)) -bor ([int][Security.AccessControl.FileSystemRights]::Synchronize)).ToString()}
    if($c.Managed -cne $expected){return $false}
    return ((Get-DeployFolderAccess $Path $Account) -ceq $Access)
}
function Test-DeployShareCreateOwned($Target) {
    $splat=$Target.Splat
    $share=@(Get-SmbShare -ErrorAction Stop | Where-Object {[string]$_.Name -ieq $Target.Name})[0]
    if(-not $share){return $false}
    if((ConvertTo-DeploySharePath $share.Path) -ine $Target.Path){return $false}
    if([string]$share.Description -cne [string]$splat.Description -or [string]$share.FolderEnumerationMode -cne [string]$splat.FolderEnumerationMode){return $false}
    $key={param($name) try{([Security.Principal.NTAccount]::new([string]$name).Translate([Security.Principal.SecurityIdentifier])).Value}catch{([string]$name).ToLowerInvariant()}}
    $planned=@()
    foreach($pair in @(@('Full',$splat.FullAccess),@('Change',$splat.ChangeAccess),@('Read',$splat.ReadAccess))){foreach($account in @($pair[1] | Where-Object {$_})){$planned+=((& $key $account)+'=Allow:'+$pair[0])}}
    $acl=@(Get-SmbShareAccess -Name $Target.Name -ErrorAction Stop | Where-Object {$_})
    $live=@($acl | ForEach-Object {(& $key $_.AccountName)+'='+[string]$_.AccessControlType+':'+[string]$_.AccessRight})
    # Exact principal + right set (not just counts): replacing Administrators with another Full principal is drift.
    if((@($planned | Sort-Object) -join ';') -cne (@($live | Sort-Object) -join ';')){return $false}
    return (@(Get-DeployShareAclProblems $Target.Name $Target.Path $Target.Grants).Count -eq 0)
}
function Test-DeployShareStateOwned($Entry,[string]$Live) {
    $t=$Entry.Target
    switch($Entry.Type){
        'Ntfs' {return [bool](Test-DeployNtfsDeltaOwned $t.Path $t.Account $t.Access $Entry.Before $Live)}
        'ShareCreate' {return [bool](Test-DeployShareCreateOwned $t)}
        default {
            foreach($candidate in @($Entry.Expected)+@($Entry.Partial)){if(-not [string]::IsNullOrEmpty([string]$candidate) -and $Live -ceq [string]$candidate){return $true}}
            return $false
        }
    }
}
# Journals the mutation BEFORE it runs (so a half-applied change is still rolled back), applies it, re-reads the
# real state and verifies the postcondition before the caller moves on. Expected / Partial list the states that
# can only have been produced by this invocation (used by the drift guard).
function Invoke-DeployShareMutation($Tx,[string]$Type,[string]$Resource,$Target,[string]$Before,[scriptblock]$Apply,[string]$LogPath,[string]$Expected='',[string[]]$Partial=@()) {
    $entry=[pscustomobject]@{Seq=($Tx.Journal.Count+1);Type=$Type;Resource=$Resource;Target=$Target;Before=$Before;After='';Expected=$Expected;Partial=@($Partial);Applied=$false;Verified=$false}
    [void]$Tx.Journal.Add($entry)
    $Tx.Step=$Resource
    Write-DeployWindowsToolsLog $LogPath 'mutation-start' @{Seq=$entry.Seq;Resource=$Resource;Before=$Before}
    try{& $Apply $Target}catch{
        # The operation may have changed Windows before it threw, but an external process may also have touched the
        # resource in between. After is recorded ONLY when the live state is verified as exactly what this invocation
        # planned to write; otherwise After stays empty, so rollback sees an unowned state and reports drift instead
        # of overwriting or deleting it.
        $applyError=$_
        try{
            $live=[string](Get-DeployShareStepState $entry)
            if(Test-DeployShareStateOwned $entry $live){$entry.After=$live}
            Write-DeployWindowsToolsLog $LogPath 'mutation-failed' @{Seq=$entry.Seq;Resource=$Resource;Before=$Before;Live=$live;OwnedByThisRun=([bool]$entry.After)}
        }catch{}
        throw $applyError
    }
    $entry.After=[string](Get-DeployShareStepState $entry)
    $entry.Applied=$true
    Write-DeployWindowsToolsLog $LogPath 'mutation-applied' @{Seq=$entry.Seq;Resource=$Resource;Before=$Before;After=$entry.After}
    Assert-DeployShareStep $entry
    $entry.Verified=$true
}
# Reverse-order rollback of this invocation's journal only. A resource is restored only when its current state is
# one this invocation produced (or the unchanged prior state); anything else is external drift and is never overwritten.
function Invoke-DeployShareRollback($Tx,[string]$LogPath) {
    $rolled=@();$drift=@();$manual=@();$failed=@();$logErrors=@()
    $entries=@($Tx.Journal);[array]::Reverse($entries)
    foreach($entry in $entries){
        $evt='';$data=@{Seq=$entry.Seq;Resource=$entry.Resource}
        try{
            $current=[string](Get-DeployShareStepState $entry)
            $ours=@();foreach($candidate in @($entry.After,$entry.Expected)+@($entry.Partial)){if(-not [string]::IsNullOrEmpty([string]$candidate)){$ours+=[string]$candidate}}
            if($current -ceq $entry.Before){$evt='rollback-unchanged'}
            elseif($ours -ccontains $current){
                Restore-DeployShareStep $entry
                $verify=[string](Get-DeployShareStepState $entry)
                if($verify -ceq $entry.Before){$rolled+=('#'+$entry.Seq+' '+$entry.Resource);$evt='rollback-restored'}
                else{$failed+=$entry.Resource;$manual+=('Khôi phục thủ công "'+$entry.Resource+'" về trạng thái trước đó (log, mục mutation-start #'+$entry.Seq+'); Windows chưa xác nhận sau khi hoàn tác.');$evt='rollback-failed';$data.Actual=$verify}
            }else{
                $drift+=[pscustomobject]@{Seq=$entry.Seq;Resource=$entry.Resource;Expected=$entry.After;Actual=$current;Before=$entry.Before}
                $manual+=('"'+$entry.Resource+'" đã bị thay đổi bên ngoài sau lần chạy này nên KHÔNG bị ghi đè. Kiểm tra rồi khôi phục thủ công về trạng thái trước (log, mục mutation-start #'+$entry.Seq+').')
                $evt='rollback-drift';$data.Actual=$current
            }
        }catch{
            $failed+=$entry.Resource;$msg=$_.Exception.GetBaseException().Message
            $manual+=('Hoàn tác "'+$entry.Resource+'" thất bại: '+$msg+'. Khôi phục thủ công về trạng thái trước (log, mục mutation-start #'+$entry.Seq+').')
            $evt='rollback-failed';$data.Error=$msg
        }
        try{Write-DeployWindowsToolsLog $LogPath $evt $data}catch{$logErrors+=$_.Exception.GetBaseException().Message}
    }
    if($logErrors.Count){$manual+=('Không ghi được log hoàn tác: '+$logErrors[0]+'. Giữ lại kết quả này làm bằng chứng.')}
    $status=if($failed.Count){'RollbackIncomplete'}elseif($drift.Count){'Attention'}else{'RolledBack'}
    [pscustomobject]@{Status=$status;RolledBack=@($rolled);Drift=@($drift);Manual=@($manual)}
}
function New-DeployShareFirewallRule($Spec) {
    # Own rules: LAN subnet only, never the Public profile; built-in rules are left untouched.
    New-NetFirewallRule -Name $Spec.Name -DisplayName $Spec.DisplayName -Group $script:DeployShareFirewallGroup -Direction Inbound -Action Allow -Protocol $Spec.Protocol -LocalPort $Spec.Ports -Profile Private,Domain -RemoteAddress LocalSubnet -ErrorAction Stop | Out-Null
}
# Host-side share transaction. Public networks are only changed for interface indexes listed in -MakePrivate (the
# explicit per-interface opt-in; default empty = never) and only when that interface is currently Public.
# Returns Kind Success/Attention; Status Success / RolledBack / RollbackIncomplete / Attention. Preflight problems throw
# before any mutation; a failure after the first mutation rolls back and never reports Success.
function Set-DeployFolderShare([string]$Path,[string]$ShareName,$Grants,[bool]$Firewall,[int[]]$MakePrivate=@(),[string]$LogPath) {
    # ---- Preflight: validation + before-state capture, zero mutation ----
    Assert-DeployLanAdmin
    $folder=Get-DeployShareFolderCheck $Path
    $ShareName=([string]$ShareName).Trim()
    if(-not (Test-DeployShareName $ShareName)){throw 'Tên chia sẻ không hợp lệ: 1–80 ký tự, không chứa \ / [ ] : | < > + = ; , ? * " và không kết thúc bằng $ hoặc dấu chấm.'}
    $computer=[string]$env:COMPUTERNAME
    # PowerShell names are case-insensitive: read the parameter before reusing the name for the checked list.
    $requestedGrants=@($Grants | Where-Object {$_})
    $grants=@()
    foreach($grant in $requestedGrants){
        $spec=Get-DeployLanRole $grant.Role
        if($grant.Access -notin 'None','Read','Change'){throw ('Quyền không hợp lệ cho '+$spec.Name)}
        $exists=[bool](Find-DeployLanUser $spec.Name)
        if(-not $exists){
            if($grant.Access -ne 'None'){throw ('Chưa có tài khoản '+$spec.Name+'. Tạo ở Tài khoản chia sẻ LAN trước.')}
            continue
        }
        $grants+=[pscustomobject]@{Role=$spec.Role;Name=$spec.Name;Account=($computer+'\'+$spec.Name);Access=[string]$grant.Access}
    }
    if(-not @($grants | Where-Object {$_.Access -ne 'None'}).Count){throw 'Chọn Chỉ đọc hoặc Đọc & ghi cho ít nhất một tài khoản.'}
    $needed=@('Get-SmbShare','Get-SmbShareAccess','New-SmbShare','Grant-SmbShareAccess','Revoke-SmbShareAccess','Get-Service','Set-Service','Start-Service')
    if($Firewall){$needed+=@('Get-NetFirewallRule','New-NetFirewallRule','Enable-NetFirewallRule','Get-NetFirewallAddressFilter','Get-NetFirewallPortFilter','Get-NetFirewallApplicationFilter')}
    if(@($MakePrivate).Count){$needed+=@('Get-NetConnectionProfile','Set-NetConnectionProfile')}
    $missing=@($needed | Where-Object {-not (Get-Command $_ -ErrorAction SilentlyContinue)})
    if($missing.Count){throw ('Máy này thiếu chức năng Windows cần thiết: '+($missing -join ', ')+'.')}
    $existing=@(Get-SmbShare -ErrorAction Stop | Where-Object {[string]$_.Name -ieq $ShareName})[0]
    if($existing -and (ConvertTo-DeploySharePath $existing.Path) -ine $folder.Path){throw ("Tên chia sẻ '$ShareName' đang dùng cho thư mục khác ("+$existing.Path+'). Chọn tên khác.')}
    $service=Get-Service -Name LanmanServer -ErrorAction Stop
    $before=[ordered]@{NtfsSddl=(Get-DeployFolderSddl $folder.Path);Share=(Get-DeployShareCombinedState $ShareName);Service=@{Status=[string]$service.Status;StartType=[string]$service.StartType};Firewall=@();Profiles=@()}
    if($Firewall){
        foreach($spec in $script:DeployShareFirewallRules){
            $rule=@(Get-NetFirewallRule -Name $spec.Name -ErrorAction SilentlyContinue)[0]
            # An existing rule of ours is reused only when its real direction, action, profile, address, port and
            # application filters verify as the LAN-only SMB rule; otherwise refuse before any mutation.
            if($rule){
                $ruleProblems=@(Get-DeployShareFirewallRuleProblems $rule $spec)
                if($ruleProblems.Count){throw ("Luật tường lửa có sẵn '"+$spec.Name+"' không xác minh được là chỉ-LAN: "+($ruleProblems -join '; ')+". Sửa hoặc xóa luật đó thủ công rồi chạy lại; TechMaster không mở rộng phạm vi tường lửa.")}
            }
            $before.Firewall+=@{Name=$spec.Name;State=(Get-DeployShareRuleStatus $spec.Name)}
        }
    }
    $profileTargets=@()
    if(@($MakePrivate).Count){
        $profiles=@(Get-DeployNetworkProfiles)
        foreach($index in @($MakePrivate | Select-Object -Unique)){
            $found=@($profiles | Where-Object {$_.Index -eq $index})[0]
            if(-not $found){throw ('Không tìm thấy kết nối mạng số '+$index+' để chuyển sang Private.')}
            $before.Profiles+=@{Index=$found.Index;Alias=$found.Alias;Category=$found.Category}
            if($found.Category -eq 'Public'){$profileTargets+=$found}
        }
    }
    Write-DeployWindowsToolsLog $LogPath 'share-request' @{Path=$folder.Path;Share=$ShareName;Grants=$grants;Firewall=$Firewall;MakePrivate=$MakePrivate;Existing=[bool]$existing;NtfsBefore=$before.NtfsSddl;BeforeState=$before}

    # ---- Transaction: each mutation is journaled, applied, re-read and verified in order ----
    $tx=@{Journal=(New-Object Collections.ArrayList);Step='preflight'}
    $lines=@();$failure=$null
    try{
        foreach($grant in $grants){
            if((Get-DeployFolderAccess $folder.Path $grant.Account) -ceq $grant.Access){continue}
            Invoke-DeployShareMutation $tx 'Ntfs' ('NTFS '+$grant.Account) @{Path=$folder.Path;Account=$grant.Account;Name=$grant.Name;Access=$grant.Access} ([string](Get-DeployFolderSddl $folder.Path)) {param($t) Set-DeployFolderAccess $t.Path $t.Account $t.Access} $LogPath
        }
        Write-DeployWindowsToolsLog $LogPath 'ntfs-updated' @{Path=$folder.Path;NtfsAfter=(Get-DeployFolderSddl $folder.Path)}
        if(-not $existing){
            $splat=@{Name=$ShareName;Path=$folder.Path;FullAccess=@(Get-DeployAdminsAccount);FolderEnumerationMode='AccessBased';Description='TechMaster LAN';ErrorAction='Stop'}
            $change=@($grants | Where-Object {$_.Access -eq 'Change'} | ForEach-Object {$_.Account})
            $read=@($grants | Where-Object {$_.Access -eq 'Read'} | ForEach-Object {$_.Account})
            if($change.Count){$splat.ChangeAccess=$change}
            if($read.Count){$splat.ReadAccess=$read}
            Invoke-DeployShareMutation $tx 'ShareCreate' ('SMB share '+$ShareName) @{Name=$ShareName;Path=$folder.Path;Grants=$grants;Splat=$splat} 'Absent' {param($t) $s=$t.Splat;New-SmbShare @s | Out-Null} $LogPath
            Write-DeployWindowsToolsLog $LogPath 'share-created' @{Share=$ShareName;Change=$change;Read=$read}
        }else{
            $current=Get-DeployShareAccessMap $ShareName @($grants | ForEach-Object {$_.Account}) -Raw
            foreach($grant in $grants){
                if($current[$grant.Account] -eq $grant.Access){continue}
                $target=@{Name=$ShareName;Path=$folder.Path;Account=$grant.Account;Access=$grant.Access;Prior=[string]$current[$grant.Account];Grant=$grant}
                # Only this principal changes; other principals, description and enumeration mode stay as found.
                Invoke-DeployShareMutation $tx 'ShareAccess' ('SMB ACL '+$ShareName+' '+$grant.Account) $target ([string]$current[$grant.Account]) {param($t)
                    if($t.Prior -ne 'None'){Revoke-SmbShareAccess -Name $t.Name -AccountName $t.Account -Force -ErrorAction Stop | Out-Null}
                    if($t.Access -ne 'None'){Grant-SmbShareAccess -Name $t.Name -AccountName $t.Account -AccessRight $t.Access -Force -ErrorAction Stop | Out-Null}
                } $LogPath -Expected $grant.Access -Partial @('None')
            }
            Write-DeployWindowsToolsLog $LogPath 'share-updated' @{Share=$ShareName;Before=$current}
        }
        if([string]$service.Status -ne 'Running'){
            if([string]$service.StartType -eq 'Disabled'){
                Invoke-DeployShareMutation $tx 'ServiceStartType' 'Service LanmanServer start type' @{} 'Disabled' {param($t) Set-Service -Name LanmanServer -StartupType Automatic -ErrorAction Stop} $LogPath -Expected 'Automatic'
            }
            Invoke-DeployShareMutation $tx 'ServiceRun' 'Service LanmanServer running state' @{} ([string]$before.Service.Status) {param($t) Start-Service -Name LanmanServer -ErrorAction Stop} $LogPath -Expected 'Running'
            $lines+='✓ Đã bật dịch vụ Server (LanmanServer) để chia sẻ file.'
        }
        if($Firewall){
            foreach($spec in $script:DeployShareFirewallRules){
                $status=Get-DeployShareRuleStatus $spec.Name
                if($status -eq 'Enabled'){continue}
                Invoke-DeployShareMutation $tx 'FirewallRule' ('Firewall rule '+$spec.Name) @{RuleName=$spec.Name;Spec=$spec;Prior=$status} $status {param($t)
                    if($t.Prior -eq 'Absent'){New-DeployShareFirewallRule $t.Spec}else{Enable-NetFirewallRule -Name $t.RuleName -ErrorAction Stop}
                } $LogPath -Expected 'Enabled'
                Write-DeployWindowsToolsLog $LogPath $(if($status -eq 'Absent'){'firewall-rule-created'}else{'firewall-rule-enabled'}) $spec.Name
            }
            $lines+='✓ Đã mở tường lửa cho chia sẻ file trong LAN: TCP 139, 445 và UDP 137, 138; chỉ mạng Private / Domain, chỉ máy cùng dải mạng.'
        }
        foreach($profile in $profileTargets){
            Invoke-DeployShareMutation $tx 'NetProfile' ('Network profile '+$profile.Alias) @{Index=$profile.Index;Alias=$profile.Alias;Name=$profile.Name} 'Public' {param($t) Set-NetConnectionProfile -InterfaceIndex $t.Index -NetworkCategory Private -ErrorAction Stop} $LogPath -Expected 'Private'
            Write-DeployWindowsToolsLog $LogPath 'network-private' $profile.Index
        }
        # Final read-back of everything this request is responsible for, including steps that needed no change.
        $problems=@(Get-DeployShareAclProblems $ShareName $folder.Path $grants)
        foreach($grant in $grants){
            $ntfs=Get-DeployFolderAccess $folder.Path $grant.Account
            if($ntfs -ne $grant.Access){$problems+=('Quyền NTFS của '+$grant.Name+' đang là '+$script:DeployShareAccessLabels[$ntfs]+'.')}
        }
        $tx.Step='final-verification'
        $state=Get-DeployShareState
        if($Firewall -and -not $state.FirewallReady){$problems+='Windows chưa xác nhận luật tường lửa.'}
        if($problems.Count){throw ($problems -join ' ')}
    }catch{$failure=$_.Exception.GetBaseException().Message}

    if($null -ne $failure){
        $completed=@($tx.Journal | Where-Object {$_.Verified} | ForEach-Object {'#'+$_.Seq+' '+$_.Resource})
        # Roll back first: a log problem must never stop the rollback or hide its result.
        $rollback=Invoke-DeployShareRollback $tx $LogPath
        $logProblem=''
        try{
            Write-DeployWindowsToolsLog $LogPath 'share-failed' @{Share=$ShareName;FailedStep=$tx.Step;Error=$failure;Completed=$completed}
            Write-DeployWindowsToolsLog $LogPath 'share-rollback-result' @{Status=$rollback.Status;RolledBack=$rollback.RolledBack;Drift=$rollback.Drift}
        }catch{$logProblem=$_.Exception.GetBaseException().Message}
        $out=@('✗ Không hoàn tất chia sẻ '+$folder.Path+' (bước: '+$tx.Step+'): '+$failure)
        if($rollback.Status -eq 'RolledBack'){$out+=$(if($tx.Journal.Count){'↩ Đã hoàn tác các thay đổi của lần chạy này theo thứ tự ngược; trạng thái trước đó đã được khôi phục.'}else{'Chưa có thay đổi nào được ghi vào hệ thống.'})}
        else{$out+='✗ CHƯA hoàn tác hết (trạng thái: '+$rollback.Status+'). Cần xử lý thủ công:';$out+=@($rollback.Manual | ForEach-Object {'  - '+$_})}
        if($logProblem){$out+=('! Không ghi được log: '+$logProblem)}
        return [pscustomobject]@{Message=($out -join "`n");Kind='Attention';Log=$LogPath;Unc=('\\'+$computer+'\'+$ShareName);Status=$rollback.Status;FailedStep=$tx.Step;CompletedMutations=$completed;RolledBackMutations=@($rollback.RolledBack);DriftDetected=@($rollback.Drift);ManualRecoverySteps=@($rollback.Manual);EvidenceRefs=@($LogPath)}
    }

    # ---- Success report ----
    $state=Get-DeployShareState
    $public=@($state.Profiles | Where-Object {$_.Category -eq 'Public'})
    foreach($profile in $public){$lines+=('! Mạng "'+$profile.Name+'" ('+$profile.Alias+') đang Public: máy khác chưa vào được. Nếu đây là mạng nội bộ, tích chuyển sang Private.')}
    Write-DeployWindowsToolsLog $LogPath 'share-verified' @{Share=$ShareName;Problems=@();Firewall=$state.Firewall;Profiles=$state.Profiles}
    $addresses=@(Get-DeployShareAddresses $state.Profiles)
    $rights=@($grants | Where-Object {$_.Access -ne 'None'} | ForEach-Object {$_.Name+': '+$script:DeployShareAccessLabels[$_.Access]})
    $head='✓ '+$(if($existing){'Đã cập nhật'}else{'Đã chia sẻ'})+' '+$folder.Path+' thành \\'+$computer+'\'+$ShareName
    if($addresses.Count){$head+=' (hoặc '+(@($addresses | ForEach-Object {'\\'+$_+'\'+$ShareName}) -join ', ')+')'}
    $lines=@($head+'.','Quyền: '+($rights -join '; ')+'. Mật khẩu vẫn bắt buộc; không mở cho Everyone / Guest.')+$lines
    if($folder.Warning){$lines+=('! '+$folder.Warning)}
    $lines+='Máy người dùng: dùng Kết nối thư mục chia sẻ để lưu mật khẩu một lần và tạo lối tắt.'
    [pscustomobject]@{Message=($lines -join "`n");Kind=$(if($public.Count){'Attention'}else{'Success'});Log=$LogPath;Unc=('\\'+$computer+'\'+$ShareName);Status='Success';FailedStep='';CompletedMutations=@($tx.Journal | ForEach-Object {'#'+$_.Seq+' '+$_.Resource});RolledBackMutations=@();DriftDetected=@();ManualRecoverySteps=@();EvidenceRefs=@($LogPath)}
}
