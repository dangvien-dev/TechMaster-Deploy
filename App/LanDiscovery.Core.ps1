# B01 LAN discovery (read-only diagnostics). Lists the active IPv4 interfaces, works out the subnet directly attached to the interface the user
# selects, and looks on that subnet for TCP service indicators: SMB (445) and printer RAW (9100), LPR (515), IPP (631). ICMP only adds evidence.
# It opens TCP connections to IPv4 literals and sends ping. It never resolves a name, logs on, reads or saves a credential, maps a drive, installs a
# printer or changes the Registry, Firewall, network profile, routes or services. It does not use or change the shared Worker or its cancellation:
# the window hands this code a progress table and a CancellationToken as plain arguments.
# Hard limits (Founder-approved, issue 53): 256 addresses per interface per scan, 16 probes at once, 500 ms per probe, 45 s per interface.
. (Join-Path $PSScriptRoot 'Windows.Tools.ps1')
$script:DeployLanLimits=[pscustomobject]@{MaxTargets=256;MaxConcurrency=16;ProbeTimeoutMs=500;OverallTimeoutMs=45000}
function Get-DeployLanDiscoveryLimits {$script:DeployLanLimits}
function Get-DeployLanServicePorts {
    @([pscustomobject]@{Port=445;Indicator='SMB';Label='SMB (TCP 445)'},
      [pscustomobject]@{Port=9100;Indicator='PrinterRaw';Label='In RAW (TCP 9100)'},
      [pscustomobject]@{Port=515;Indicator='PrinterLpr';Label='In LPR (TCP 515)'},
      [pscustomobject]@{Port=631;Indicator='PrinterIpp';Label='In IPP (TCP 631)'})
}
function Get-DeployLanInterpretationNotes {
    @('TCP 445 mở = có điểm cuối SMB trả lời; chưa chứng tỏ có thư mục chia sẻ hay đăng nhập được.',
      'TCP 9100 / 515 / 631 mở = dấu hiệu dịch vụ in RAW / LPR / IPP; chưa xác định model hay driver máy in.',
      'Ping không trả lời = không nhận được phản hồi ICMP; không chứng tỏ máy đã tắt.',
      'Không có phản hồi ở các cách đã thử = chưa phát hiện được bằng lượt quét này; không chứng tỏ máy đang tắt.')
}
# ---- IPv4 arithmetic (64-bit integers: Windows PowerShell 5.1 turns 0xFFFFFFFF into -1) ----
function ConvertTo-DeployLanNumber([string]$Address) {
    $text=([string]$Address)
    # No leading zeros: .NET reads 010.0.0.1 as octal, so a socket would reach a different host than the one shown.
    if(-not ($text -match '^(0|[1-9]\d{0,2})\.(0|[1-9]\d{0,2})\.(0|[1-9]\d{0,2})\.(0|[1-9]\d{0,2})$')){throw ('Địa chỉ IPv4 không hợp lệ: '+$text)}
    [long]$value=0
    foreach($index in 1..4){
        $part=[int]$Matches[$index]
        if($part -gt 255){throw ('Địa chỉ IPv4 không hợp lệ: '+$text)}
        $value=$value*256+$part
    }
    $value
}
function ConvertFrom-DeployLanNumber([long]$Value) {
    if($Value -lt 0 -or $Value -gt 4294967295){throw 'Giá trị IPv4 ngoài phạm vi.'}
    '{0}.{1}.{2}.{3}' -f (($Value -shr 24) -band 255),(($Value -shr 16) -band 255),(($Value -shr 8) -band 255),($Value -band 255)
}
function Get-DeployLanSubnet([string]$Address,[int]$PrefixLength) {
    if($PrefixLength -lt 0 -or $PrefixLength -gt 32){throw ('Độ dài prefix không hợp lệ: '+$PrefixLength)}
    $ip=ConvertTo-DeployLanNumber $Address
    $all=[long]4294967295
    $count=[long]1 -shl (32-$PrefixLength)
    $mask=($all -shl (32-$PrefixLength)) -band $all
    $network=$ip -band $mask
    $broadcast=$network+$count-1
    # /31 (RFC 3021 point to point) has no network or broadcast address; /32 is a single host.
    if($PrefixLength -le 30){$first=$network+1;$last=$broadcast-1;$hosts=$count-2}
    elseif($PrefixLength -eq 31){$first=$network;$last=$broadcast;$hosts=[long]2}
    else{$first=$network;$last=$network;$hosts=[long]1}
    [pscustomobject]@{
        Address=$Address;PrefixLength=$PrefixLength;Mask=(ConvertFrom-DeployLanNumber $mask)
        Network=(ConvertFrom-DeployLanNumber $network);Broadcast=(ConvertFrom-DeployLanNumber $broadcast)
        FirstHost=(ConvertFrom-DeployLanNumber $first);LastHost=(ConvertFrom-DeployLanNumber $last)
        AddressCount=$count;HostCount=$hosts;NetworkValue=$network;BroadcastValue=$broadcast;FirstValue=$first;LastValue=$last
        Cidr=((ConvertFrom-DeployLanNumber $network)+'/'+$PrefixLength)
    }
}
function Test-DeployLanAddressInSubnet([string]$Address,$Subnet) {
    try{$value=ConvertTo-DeployLanNumber $Address}catch{return $false}
    ($value -ge [long]$Subnet.NetworkValue -and $value -le [long]$Subnet.BroadcastValue)
}
# Private ranges only (RFC 1918 and link-local): a directly attached subnet with public addresses would be a scan of the Internet.
function Test-DeployLanPrivateAddress([string]$Address) {
    try{$value=ConvertTo-DeployLanNumber $Address}catch{return $false}
    $high=$value -shr 24;$second=($value -shr 16) -band 255
    ($high -eq 10 -or ($high -eq 172 -and $second -ge 16 -and $second -le 31) -or ($high -eq 192 -and $second -eq 168) -or ($high -eq 169 -and $second -eq 254))
}
# The scan plan for ONE selected interface entry: its own subnet, minus network / broadcast / this computer's own addresses.
# A subnet over the cap is skipped as a whole (Allowed = false, no targets); there is never a partial scan or a second subnet.
function Get-DeployLanScanPlan($Entry,[string[]]$LocalAddresses=@()) {
    $limits=Get-DeployLanDiscoveryLimits
    $subnet=Get-DeployLanSubnet ([string]$Entry.Address) ([int]$Entry.PrefixLength)
    $refuse={param([string]$Reason,[string]$Message)[pscustomobject]@{Entry=$Entry;Subnet=$subnet;Allowed=$false;Reason=$Reason;Message=$Message;Targets=@();TargetCount=0}}
    if(-not (Test-DeployLanPrivateAddress $Entry.Address)){
        return (& $refuse 'NotPrivate' ('Địa chỉ '+$Entry.Address+' không thuộc dải mạng nội bộ (10.x, 172.16-31.x, 192.168.x). App không quét Internet hay mạng công cộng nên bỏ qua toàn bộ mạng con này.'))
    }
    if($subnet.AddressCount -gt $limits.MaxTargets){
        return (& $refuse 'TooLarge' ('Mạng '+$subnet.Cidr+' có '+$subnet.AddressCount+' địa chỉ, vượt giới hạn '+$limits.MaxTargets+' địa chỉ cho mỗi lượt quét. App bỏ qua toàn bộ mạng con này: không quét một phần và không quét sang mạng khác. Chọn card mạng thuộc mạng nhỏ hơn (từ /24 trở xuống).'))
    }
    $skip=@{}
    foreach($local in @($LocalAddresses)+@([string]$Entry.Address)){try{$skip[(ConvertTo-DeployLanNumber $local)]=$true}catch{}}
    $targets=New-Object Collections.Generic.List[string]
    for([long]$value=[long]$subnet.FirstValue;$value -le [long]$subnet.LastValue;$value++){
        if(-not $skip.ContainsKey($value)){$targets.Add((ConvertFrom-DeployLanNumber $value))}
    }
    if($targets.Count -eq 0){
        return (& $refuse 'NoPeers' ('Mạng '+$subnet.Cidr+' không có địa chỉ nào khác ngoài địa chỉ của chính máy này để quét.'))
    }
    [pscustomobject]@{Entry=$Entry;Subnet=$subnet;Allowed=$true;Reason='';Targets=$targets.ToArray();TargetCount=$targets.Count
        Message=('Sẽ quét '+$targets.Count+' địa chỉ trong mạng '+$subnet.Cidr+' (bỏ qua địa chỉ mạng, địa chỉ broadcast và địa chỉ của chính máy này). Tối đa '+$limits.MaxConcurrency+' kết nối thử cùng lúc, '+$limits.ProbeTimeoutMs+' ms mỗi lần, '+($limits.OverallTimeoutMs/1000)+' giây cho cả lượt quét.')}
}
# ---- Network interfaces ----
# Raw adapter facts from .NET (no WMI, no cmdlets that change anything). Tests replace this function with fixed adapters.
function Get-DeployLanRawAdapters {
    foreach($nic in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()){
        $props=$null
        try{$props=$nic.GetIPProperties()}catch{continue}
        $addresses=New-Object Collections.Generic.List[object]
        foreach($unicast in $props.UnicastAddresses){
            if($unicast.Address.AddressFamily -ne [Net.Sockets.AddressFamily]::InterNetwork){continue}
            $addresses.Add([pscustomobject]@{Address=$unicast.Address.ToString();PrefixLength=[int]$unicast.PrefixLength})
        }
        $index=0
        try{$index=[int]$props.GetIPv4Properties().Index}catch{}
        [pscustomobject]@{Name=[string]$nic.Name;Description=[string]$nic.Description;Type=[string]$nic.NetworkInterfaceType;Status=[string]$nic.OperationalStatus;Index=$index;Addresses=$addresses.ToArray()}
    }
}
function Get-DeployLanAdapterKind([string]$Name,[string]$Description,[string]$Type) {
    $text=$Name+' '+$Description
    if(($Type -in 'Ppp','Tunnel') -or $text -match 'VPN|TAP-Windows|TAP-|OpenVPN|WireGuard|Wintun|Tailscale|ZeroTier|AnyConnect|Fortinet|FortiClient|GlobalProtect|NordLynx|SoftEther|Pritunl|Hamachi|L2TP|PPTP|SSTP'){return 'Vpn'}
    if($text -match 'Hyper-V|vEthernet|VMware|VirtualBox|Virtual|vmnet|Docker|WSL|Npcap|KM-TEST|Teredo|ISATAP|6to4'){return 'Virtual'}
    if($text -match 'Bluetooth'){return 'Other'}
    if($Type -in 'Ethernet','GigabitEthernet','FastEthernet','FastEthernetFx','FastEthernetT','Wireless80211'){return 'Physical'}
    'Other'
}
function Get-DeployLanKindLabel([string]$Kind) {
    switch($Kind){'Physical'{'Vật lý'}'Vpn'{'VPN'}'Virtual'{'Ảo'}default{'Khác'}}
}
# One entry per active adapter per IPv4 address (an adapter with two addresses is two entries and is scanned only if the user picks it).
# Only adapters that are Up are listed; the loopback adapter is not a LAN interface and is left out.
function Get-DeployLanInterfaces {
    $rank=@{Physical=0;Vpn=1;Virtual=2;Other=3}
    $entries=New-Object Collections.Generic.List[object]
    foreach($adapter in @(Get-DeployLanRawAdapters)){
        if([string]$adapter.Status -cne 'Up' -or [string]$adapter.Type -ceq 'Loopback'){continue}
        $kind=Get-DeployLanAdapterKind ([string]$adapter.Name) ([string]$adapter.Description) ([string]$adapter.Type)
        $label=if([string]$adapter.Type -ceq 'Wireless80211'){'Wi-Fi'}elseif([string]$adapter.Type -match 'Ethernet'){'Ethernet'}else{[string]$adapter.Type}
        foreach($item in @($adapter.Addresses)){
            $value=$null
            try{$value=ConvertTo-DeployLanNumber ([string]$item.Address)}catch{continue}
            $prefix=[int]$item.PrefixLength
            if($value -eq 0 -or ($value -shr 24) -eq 127 -or $prefix -lt 1 -or $prefix -gt 32){continue}
            $entries.Add([pscustomobject]@{
                Id=([string]$adapter.Index+'|'+$item.Address);Index=[int]$adapter.Index;Name=[string]$adapter.Name;Description=[string]$adapter.Description
                Type=$label;Kind=$kind;KindLabel=(Get-DeployLanKindLabel $kind);Status='Up';Address=[string]$item.Address;PrefixLength=$prefix
                Display=([string]$adapter.Name+': '+$item.Address+'/'+$prefix+' ('+$label+', '+(Get-DeployLanKindLabel $kind)+', chỉ số '+$adapter.Index+')')})
        }
    }
    @($entries | Sort-Object @{Expression={$rank[$_.Kind]}},Name,Address)
}
# ---- Probes ----
# Hooks (tests replace them): a probe is {Kind, Address, Port, Task, Handle} plus optionally {Clock, StartTs} (a completion clock and the launch timestamp);
# Handle is disposed when the probe is finished or abandoned. Without Clock/StartTs the engine falls back to timestamping at its own launch call.
# The real hooks launch inside LanDiscovery.Native.cs, which timestamps the launch and attaches the completion clock in one managed call.
function Start-DeployLanTcpProbe([string]$Address,[int]$Port) {
    Initialize-DeployLanNative
    $launch=[TechMaster.LanProbeLaunch]::StartTcp([Net.IPAddress]::Parse($Address),$Port)
    [pscustomobject]@{Kind='Tcp';Address=$Address;Port=$Port;Task=$launch.Task;Handle=$launch.Handle;Clock=$launch.Clock;StartTs=$launch.StartedAt}
}
function Start-DeployLanPingProbe([string]$Address,[int]$TimeoutMs) {
    Initialize-DeployLanNative
    $launch=[TechMaster.LanProbeLaunch]::StartPing([Net.IPAddress]::Parse($Address),$TimeoutMs)
    [pscustomobject]@{Kind='Ping';Address=$Address;Port=0;Task=$launch.Task;Handle=$launch.Handle;Clock=$launch.Clock;StartTs=$launch.StartedAt}
}
# Tcp: Open = connected; anything else = Failed (no evidence). A closed port is deliberately NOT evidence: Windows reports a refused connection only after
# about 2 s (it resends the SYN twice after a reset), longer than the 500 ms probe limit, so within the limit a closed port looks exactly like a silent one.
# Ping: Reply, or NoReply (which is never proof that the host is off).
function Get-DeployLanProbeOutcome($Probe) {
    $task=$Probe.Task
    if([string]$Probe.Kind -ceq 'Ping'){
        if([string]$task.Status -ceq 'RanToCompletion' -and [string]$task.Result.Status -ceq 'Success'){return 'Reply'}
        return 'NoReply'
    }
    if([string]$task.Status -ceq 'RanToCompletion'){return 'Open'}
    'Failed'
}
# ---- Probe clock and batch ----
# Timeout contract: StartedAt is taken immediately before the underlying operation is launched; DeadlineAt = StartedAt + ProbeTimeoutMs;
# CompletedAt is a monotonic completion-callback timestamp recorded by LanProbeClock (conservative: never earlier than the true completion), not the scheduler's next poll. A response is accepted only when
# CompletedAt < DeadlineAt (CompletedAt >= DeadlineAt is late). ObservedAt (when the scheduler noticed) and DisposedAt (when cleanup ran) are separate
# facts: they are measured and reported (ObservedMs / DisposeMs) but never decide whether a response was on time. A general-purpose Windows
# scheduler cannot promise to run managed cleanup at exactly 500.000 ms; the contract is on the response, the cleanup lag is reported.
function Initialize-DeployLanNative {if(-not ('TechMaster.LanProbeClock' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'LanDiscovery.Native.cs')}}
function Get-DeployLanTimestampMs([long]$From,[long]$To) {([double]($To-$From))*1000.0/[double][Diagnostics.Stopwatch]::Frequency}
function Test-DeployLanProbeTimedOut([double]$CompletedMs,[int]$LimitMs) {return ($CompletedMs -ge [double]$LimitMs)}
function Close-DeployLanProbe($Probe) {try{if($Probe.Handle){$Probe.Handle.Dispose()}}catch{}}
# Idempotent: a flight is cancelled/closed (the handle disposed, which aborts the pending connect/ping) at most once.
function Close-DeployLanFlight($Flight) {
    if($Flight.Closed){return $false}
    $Flight.Closed=$true
    Close-DeployLanProbe $Flight.Probe
    $Flight.DisposedTs=[Diagnostics.Stopwatch]::GetTimestamp()
    $true
}
# Runs a list of probe items through a pool of at most MaxConcurrency probes. One thread schedules and reaps. Whether a response was on time is decided
# from its recorded completion time. Expired probes are closed before new ones start; cancellation and the overall deadline stop scheduling at once and
# abandon what is in flight (an abandoned probe is recorded as nothing: the host stays untested, never a missing answer).
function Invoke-DeployLanProbeBatch($Items,$Run,[string]$Phase) {
    Initialize-DeployLanNative
    $queue=New-Object 'Collections.Generic.Queue[object]'
    foreach($item in @($Items)){$queue.Enqueue($item)}
    $inflight=New-Object 'Collections.Generic.List[object]'
    $results=New-Object 'Collections.Generic.List[object]'
    $status='Completed'
    $limitMs=[double]$Run.ProbeTimeoutMs
    $Run.State['Phase']=$Phase
    while($true){
        for($i=$inflight.Count-1;$i -ge 0;$i--){
            $flight=$inflight[$i]
            # Read the clock BEFORE looking at completion: a probe not complete at the later look was complete no earlier than this time.
            $nowTs=[Diagnostics.Stopwatch]::GetTimestamp()
            $observedMs=Get-DeployLanTimestampMs $flight.StartTs $nowTs
            $completedMs=$null
            if($flight.Clock.IsCompleted){
                $completedMs=Get-DeployLanTimestampMs $flight.StartTs $flight.Clock.CompletedTimestamp
                $outcome=if(Test-DeployLanProbeTimedOut $completedMs $Run.ProbeTimeoutMs){'TimedOut'}else{Get-DeployLanProbeOutcome $flight.Probe}
            }elseif($observedMs -ge $limitMs){$outcome='TimedOut'}
            else{continue}
            [void](Close-DeployLanFlight $flight)
            $inflight.RemoveAt($i)
            $shown=if($null -ne $completedMs){$completedMs}else{$observedMs}
            $results.Add([pscustomobject]@{Kind=$flight.Item.Kind;Address=$flight.Item.Address;Port=[int]$flight.Item.Port;Outcome=$outcome;ElapsedMs=[int][math]::Floor($shown)
                CompletedMs=$completedMs;ObservedMs=$observedMs;DisposeMs=(Get-DeployLanTimestampMs $flight.StartTs $flight.DisposedTs)})
            $Run.Stats.ProbesCompleted++
            if($outcome -in 'Open','Reply'){[void]$Run.Detected.Add([string]$flight.Item.Address)}
        }
        if($Run.Token.IsCancellationRequested){$status='Cancelled'}
        elseif($Run.Watch.ElapsedMilliseconds -ge $Run.OverallTimeoutMs){$status='DeadlineReached'}
        if($status -cne 'Completed'){
            foreach($flight in $inflight){if(Close-DeployLanFlight $flight){$Run.Stats.ProbesAbandoned++}}
            $inflight.Clear()
            break
        }
        # Closing an expired probe has priority over starting the next one: starting costs milliseconds and must not delay a deadline.
        while($inflight.Count -lt $Run.MaxConcurrency -and $queue.Count -gt 0 -and -not $Run.Token.IsCancellationRequested -and $Run.Watch.ElapsedMilliseconds -lt $Run.OverallTimeoutMs -and ($inflight.Count -eq 0 -or (Get-DeployLanTimestampMs $inflight[0].StartTs ([Diagnostics.Stopwatch]::GetTimestamp())) -lt ($limitMs-2))){
            $item=$queue.Dequeue()
            $startTs=[Diagnostics.Stopwatch]::GetTimestamp()
            $probe=$null;$clock=$null
            try{
                $probe=if([string]$item.Kind -ceq 'Ping'){Start-DeployLanPingProbe $item.Address $Run.ProbeTimeoutMs}else{Start-DeployLanTcpProbe $item.Address ([int]$item.Port)}
                if($probe.Clock -and $probe.StartTs){$clock=$probe.Clock;$startTs=[long]$probe.StartTs}else{$clock=[TechMaster.LanProbeClock]::Attach($probe.Task)}
            }catch{
                if($probe){Close-DeployLanProbe $probe}
                $Run.Stats.ProbesStarted++;$Run.Stats.ProbesCompleted++
                $results.Add([pscustomobject]@{Kind=$item.Kind;Address=$item.Address;Port=[int]$item.Port;Outcome='Failed';ElapsedMs=[int][math]::Floor((Get-DeployLanTimestampMs $startTs ([Diagnostics.Stopwatch]::GetTimestamp())))})
                continue
            }
            $inflight.Add([pscustomobject]@{Item=$item;Probe=$probe;Clock=$clock;StartTs=$startTs;Closed=$false;DisposedTs=0L})
            $Run.Stats.ProbesStarted++
            if($inflight.Count -gt $Run.Stats.MaxConcurrent){$Run.Stats.MaxConcurrent=$inflight.Count}
        }
        $Run.State['ProbesDone']=[int]$Run.Stats.ProbesCompleted
        $Run.State['HostsDetected']=[int]$Run.Detected.Count
        $Run.State['ElapsedMs']=[int]$Run.Watch.ElapsedMilliseconds
        if($inflight.Count -eq 0 -and $queue.Count -eq 0){break}
        if($inflight.Count -gt 0){
            # Sleep only until the nearest probe deadline, never past it. The wait is coarse (the Windows timer can overshoot by ~15 ms), so inside the
            # last 35 ms the loop re-checks without sleeping.
            $remaining=$limitMs-(Get-DeployLanTimestampMs $inflight[0].StartTs ([Diagnostics.Stopwatch]::GetTimestamp()))
            $sleepMs=[int][math]::Min(10,[math]::Floor($remaining-35))
            if($sleepMs -ge 1){
                $tasks=[Threading.Tasks.Task[]]@($inflight | ForEach-Object {$_.Probe.Task})
                try{[void][Threading.Tasks.Task]::WaitAny($tasks,$sleepMs)}catch{}
            }else{[void][Threading.Thread]::Yield()}
        }
    }
    [pscustomobject]@{Status=$status;Results=$results.ToArray();NotStarted=$queue.Count}
}
function Format-DeployLanEvidence($OpenPorts,$Ping) {
    $parts=@()
    if(@($OpenPorts).Count){$parts+=('TCP mở: '+((@($OpenPorts) | ForEach-Object {[string]$_}) -join ', '))}
    if($Ping -ceq 'Reply'){$parts+='Ping có phản hồi'}
    $parts -join '; '
}
# Scans the directly attached subnet of ONE plan. State (optional synchronized hashtable) receives Phase, ProbesTotal, ProbesDone, HostsDetected and ElapsedMs
# for the window's timer. The limits can be lowered but never raised (ValidateRange); targets are re-checked here so no caller can widen the scan.
function Invoke-DeployLanDiscovery {
    param($Plan,
        [ValidateRange(1,500)][int]$ProbeTimeoutMs=500,
        [ValidateRange(1,16)][int]$MaxConcurrency=16,
        [ValidateRange(1,45000)][int]$OverallTimeoutMs=45000,
        [Threading.CancellationToken]$CancelToken=[Threading.CancellationToken]::None,
        $State=$null,
        [bool]$UseIcmp=$true)
    $limits=Get-DeployLanDiscoveryLimits
    if(-not $Plan -or -not $Plan.Allowed){throw $(if($Plan -and $Plan.Message){[string]$Plan.Message}else{'Không có kế hoạch quét hợp lệ.'})}
    $targets=@($Plan.Targets)
    if($targets.Count -lt 1 -or $targets.Count -gt $limits.MaxTargets){throw ('Số địa chỉ cần quét ('+$targets.Count+') ngoài giới hạn 1-'+$limits.MaxTargets+'.')}
    # The plan is not trusted: the subnet, the private-range rule and the cap are worked out again from the selected interface itself.
    if(-not $Plan.Entry -or -not $Plan.Subnet){throw 'Kế hoạch quét thiếu card mạng hoặc mạng con; không quét.'}
    $subnet=Get-DeployLanSubnet ([string]$Plan.Entry.Address) ([int]$Plan.Entry.PrefixLength)
    $given=$Plan.Subnet
    if([string]$given.Cidr -cne [string]$subnet.Cidr -or [int]$given.PrefixLength -ne [int]$subnet.PrefixLength -or [string]$given.Network -cne [string]$subnet.Network -or [string]$given.Broadcast -cne [string]$subnet.Broadcast){
        throw ('Mạng con trong kế hoạch ('+$given.Cidr+') không khớp card mạng '+$Plan.Entry.Address+'/'+$Plan.Entry.PrefixLength+' ('+$subnet.Cidr+'); không quét.')
    }
    if(-not (Test-DeployLanPrivateAddress ([string]$Plan.Entry.Address))){throw ('Địa chỉ '+$Plan.Entry.Address+' không thuộc dải mạng nội bộ; không quét.')}
    if($subnet.AddressCount -gt $limits.MaxTargets){throw ('Mạng '+$subnet.Cidr+' có '+$subnet.AddressCount+' địa chỉ, vượt giới hạn '+$limits.MaxTargets+'; không quét.')}
    $seen=@{}
    foreach($target in $targets){
        if(-not (Test-DeployLanAddressInSubnet ([string]$target) $subnet)){throw ('Địa chỉ '+$target+' nằm ngoài mạng '+$subnet.Cidr+'; không quét.')}
        if([int]$subnet.PrefixLength -le 30 -and ([string]$target -ceq [string]$subnet.Network -or [string]$target -ceq [string]$subnet.Broadcast)){throw ('Địa chỉ '+$target+' là địa chỉ mạng hoặc broadcast; không quét.')}
        if([string]$target -ceq [string]$Plan.Entry.Address){throw ('Địa chỉ '+$target+' là địa chỉ của chính máy này; không quét.')}
        if($seen.ContainsKey([string]$target)){throw ('Địa chỉ '+$target+' bị lặp trong danh sách quét.')}
        $seen[[string]$target]=$true
    }
    if($null -eq $State){$State=[hashtable]::Synchronized(@{})}
    $ports=@(Get-DeployLanServicePorts)
    $run=[pscustomobject]@{
        ProbeTimeoutMs=$ProbeTimeoutMs;MaxConcurrency=$MaxConcurrency;OverallTimeoutMs=$OverallTimeoutMs;Token=$CancelToken;State=$State
        Watch=[Diagnostics.Stopwatch]::StartNew();Detected=(New-Object 'Collections.Generic.HashSet[string]')
        Stats=[pscustomobject]@{ProbesStarted=0;ProbesCompleted=0;ProbesAbandoned=0;MaxConcurrent=0}}
    $State['ProbesTotal']=$targets.Count*$ports.Count;$State['ProbesDone']=0;$State['HostsDetected']=0;$State['ElapsedMs']=0;$State['Phase']='Tcp'
    # Host by host, so that when time runs out the hosts already started have all their ports.
    $tcpItems=foreach($target in $targets){foreach($port in $ports){[pscustomobject]@{Kind='Tcp';Address=[string]$target;Port=[int]$port.Port}}}
    $tcp=Invoke-DeployLanProbeBatch $tcpItems $run 'Tcp'
    $outcome=[string]$tcp.Status
    $byHost=@{}
    foreach($result in $tcp.Results){
        if(-not $byHost.ContainsKey($result.Address)){$byHost[$result.Address]=New-Object Collections.Generic.List[object]}
        $byHost[$result.Address].Add($result)
    }
    # ICMP is supplemental: only for hosts whose TCP probes all finished without any answer, and only while time and the user allow it.
    $icmp='Skipped';$pings=@{}
    if($UseIcmp -and $outcome -ceq 'Completed'){
        $silent=@(foreach($target in $targets){
            $list=$byHost[[string]$target]
            if($list -and $list.Count -eq $ports.Count -and @($list | Where-Object {$_.Outcome -ceq 'Open'}).Count -eq 0){[pscustomobject]@{Kind='Ping';Address=[string]$target;Port=0}}
        })
        if($silent.Count){
            $State['ProbesTotal']=[int]$State['ProbesTotal']+$silent.Count
            $pingBatch=Invoke-DeployLanProbeBatch $silent $run 'Icmp'
            foreach($result in $pingBatch.Results){$pings[[string]$result.Address]=[string]$result.Outcome}
            $icmp=if($pingBatch.Status -ceq 'Completed'){'Done'}else{'Incomplete'}
            if($pingBatch.Status -cne 'Completed'){$outcome=[string]$pingBatch.Status}
        }else{$icmp='Done'}
    }
    $run.Watch.Stop()
    $hosts=New-Object Collections.Generic.List[object];$notDetected=0;$notTested=0
    foreach($target in $targets){
        $list=$byHost[[string]$target];$open=@()
        if($list){$open=@($list | Where-Object {$_.Outcome -ceq 'Open'} | ForEach-Object {$_.Port} | Sort-Object)}
        $ping=$pings[[string]$target]
        if($open.Count -or $ping -ceq 'Reply'){
            $indicators=@($ports | Where-Object {$open -contains $_.Port} | ForEach-Object {$_.Indicator})
            $services=@($ports | Where-Object {$open -contains $_.Port} | ForEach-Object {$_.Label})
            $kind=if($open.Count){'Service'}else{'IcmpOnly'}
            $hosts.Add([pscustomobject]@{Address=[string]$target;Interface=[string]$Plan.Entry.Name;Kind=$kind;Indicators=$indicators;OpenPorts=$open;IcmpReply=($ping -ceq 'Reply')
                Services=$(if($services.Count){$services -join '; '}else{'Chưa thấy dịch vụ SMB / in'});Evidence=(Format-DeployLanEvidence $open $ping)})
        }elseif($list -and $list.Count -eq $ports.Count){$notDetected++}else{$notTested++}
    }
    $sorted=@($hosts | Sort-Object {ConvertTo-DeployLanNumber $_.Address})
    [pscustomobject]@{
        Interface=[string]$Plan.Entry.Name;InterfaceAddress=[string]$Plan.Entry.Address;Subnet=[string]$subnet.Cidr
        Outcome=$outcome;IcmpPhase=$icmp;Hosts=$sorted;TargetCount=$targets.Count;HostsDetected=$sorted.Count;HostsNotDetected=$notDetected;HostsNotTested=$notTested
        ProbesStarted=[int]$run.Stats.ProbesStarted;ProbesCompleted=[int]$run.Stats.ProbesCompleted;ProbesAbandoned=[int]$run.Stats.ProbesAbandoned;MaxConcurrentObserved=[int]$run.Stats.MaxConcurrent
        ElapsedMs=[int]$run.Watch.ElapsedMilliseconds;ProbeTimeoutMs=$ProbeTimeoutMs;MaxConcurrency=$MaxConcurrency;OverallTimeoutMs=$OverallTimeoutMs
        Notes=@(Get-DeployLanInterpretationNotes)}
}
function Format-DeployLanDiscoverySummary($Result) {
    $text='Đã thử '+$Result.TargetCount+' địa chỉ trong mạng '+$Result.Subnet+' qua '+$Result.InterfaceAddress+': '+$Result.HostsDetected+' địa chỉ có phản hồi, '+$Result.HostsNotDetected+' chưa phát hiện được'
    if($Result.HostsNotTested){$text+=', '+$Result.HostsNotTested+' chưa kịp thử'}
    $text+=' ('+[Math]::Round($Result.ElapsedMs/1000,1).ToString([Globalization.CultureInfo]::InvariantCulture)+' giây).'
    if($Result.Outcome -ceq 'Cancelled'){$text+=' Đã huỷ theo yêu cầu: kết quả chỉ gồm phần đã quét xong.'}
    elseif($Result.Outcome -ceq 'DeadlineReached'){$text+=' Hết '+($Result.OverallTimeoutMs/1000)+' giây cho lượt quét nên dừng: kết quả chỉ gồm phần đã quét xong.'}
    elseif($Result.IcmpPhase -ceq 'Incomplete'){$text+=' Phần ping bổ sung chưa chạy hết.'}
    $text
}
# The whole job for the window's worker: plan again (the limits are enforced here too), scan, write a log without any credential, return a message.
function Start-DeployLanDiscoveryRun($Entry,[string[]]$LocalAddresses,$State,[Threading.CancellationToken]$CancelToken,[string]$LogPath) {
    $limits=Get-DeployLanDiscoveryLimits
    try{
        $plan=Get-DeployLanScanPlan $Entry $LocalAddresses
        Write-DeployWindowsToolsLog $LogPath 'discovery-request' @{Interface=[string]$Entry.Name;Address=[string]$Entry.Address;Prefix=[int]$Entry.PrefixLength;Subnet=[string]$plan.Subnet.Cidr;Allowed=[bool]$plan.Allowed;Reason=[string]$plan.Reason;Targets=[int]$plan.TargetCount;MaxTargets=$limits.MaxTargets;MaxConcurrency=$limits.MaxConcurrency;ProbeTimeoutMs=$limits.ProbeTimeoutMs;OverallTimeoutMs=$limits.OverallTimeoutMs}
        if(-not $plan.Allowed){return [pscustomobject]@{Result=$null;Message=[string]$plan.Message;Kind='Attention';Log=$LogPath}}
        $result=Invoke-DeployLanDiscovery $plan -CancelToken $CancelToken -State $State
        Write-DeployWindowsToolsLog $LogPath 'discovery-result' @{Outcome=$result.Outcome;IcmpPhase=$result.IcmpPhase;Targets=$result.TargetCount;Detected=$result.HostsDetected;NotDetected=$result.HostsNotDetected;NotTested=$result.HostsNotTested;ProbesStarted=$result.ProbesStarted;ProbesAbandoned=$result.ProbesAbandoned;MaxConcurrent=$result.MaxConcurrentObserved;ElapsedMs=$result.ElapsedMs
            Hosts=@($result.Hosts | ForEach-Object {@{Address=$_.Address;Indicators=@($_.Indicators);Evidence=$_.Evidence}})}
        $kind=if($result.Outcome -cne 'Completed'){'Attention'}elseif($result.HostsDetected){'Success'}else{'Info'}
        [pscustomobject]@{Result=$result;Message=(Format-DeployLanDiscoverySummary $result);Kind=$kind;Log=$LogPath}
    }catch{
        $why=$_.Exception.GetBaseException().Message
        try{Write-DeployWindowsToolsLog $LogPath 'discovery-failed' $why}catch{}
        [pscustomobject]@{Result=$null;Message=$why;Kind='Error';Log=$LogPath}
    }
}
