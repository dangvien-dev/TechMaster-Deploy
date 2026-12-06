# B01 LAN discovery core: interfaces, subnet maths, scan plan and bounds, SMB / printer indicators, ICMP independence, probe timeout,
# concurrency, overall deadline, cancellation and the absence of excluded side effects. Probes are mocked except the loopback checks at the start.
# ---- Timing policy (Issue #56) ----
# Two kinds of timing checks, kept apart on purpose:
#  [B] BOUNDARY LOGIC: whether a response is on time (before / exactly at / after the deadline). The oracle is an injected, exact completion time
#      (fake probes 'At:N' and LanProbeClock.CompletedAt), never a real timer, so the verdict cannot depend on CPU load or the OS timer.
#  [I] SCHEDULER INTEGRATION: real timers, real sockets, real elapsed time. They show that the scheduler cancels, closes and stops, within a tolerance
#      taken from measurement. A real timer is never the oracle for [B].
# Measured on the development machine (Windows 11, PS 5.1, 16 logical cores), idle / one busy process per core:
#   cancel request -> scan returns (60 probes pending, 30 runs): max 47.9 ms / 142.8 ms        -> bound 400 ms (= the probe timeout: not waiting for the probes)
#   overall deadline 300 ms -> scan stops (20 runs): lag max 22.9 ms / 44.3 ms                  -> bound +150 ms; start-after-deadline margin 40 ms (below the loaded max, watched by the repeat runs)
#   handle disposal lag over the 500 ms limit (48 silent probes): max 5.7 ms idle                -> reported, not asserted tightly
#   Founder VM (1 vCPU, one busy process = 50 % CPU): a timer-based cancel lost the race against the 500 ms probe timeout and a timer callback ran ~120 ms late (184 ms for a 60 ms delay)
#                                                                                                 -> cancels are issued directly, and a callback is never asserted to be early or on time, only never early
#   Windows timers (Task.Delay) on the Founder VM fired up to ~10 ms EARLY (3 of 6 runs of an earlier 22 ms threshold failed); one system tick is 15.6 ms
#                                                                                                 -> a real-timer delay is "certainly late" only with a >= 20 ms margin: 40 ms vs a 20 ms limit, 60 ms vs a 25 ms limit
# Run the timing groups repeatedly and under load with App\Invoke-TimingStability.ps1 (see the handoff for the exact commands).
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'LanDiscovery.Core.ps1')
$checks=0
function Assert($c,$m){if(-not $c){throw "FAIL: $m"};$script:checks++}
function Throws([scriptblock]$Code){try{& $Code;return $false}catch{return $true}}
$limits=Get-DeployLanDiscoveryLimits
Assert ($limits.MaxTargets -eq 256 -and $limits.MaxConcurrency -eq 16 -and $limits.ProbeTimeoutMs -eq 500 -and $limits.OverallTimeoutMs -eq 45000) 'The Founder-approved limits are 256 addresses, 16 probes, 500 ms per probe and 45 s'
$ports=@(Get-DeployLanServicePorts)
Assert (($ports | ForEach-Object {$_.Port}) -join ',' -ceq '445,9100,515,631' -and @($ports | Where-Object {$_.Port -eq 445})[0].Indicator -ceq 'SMB' -and @($ports | Where-Object {$_.Port -eq 9100})[0].Indicator -ceq 'PrinterRaw' -and @($ports | Where-Object {$_.Port -eq 515})[0].Indicator -ceq 'PrinterLpr' -and @($ports | Where-Object {$_.Port -eq 631})[0].Indicator -ceq 'PrinterIpp') 'Only TCP 445, 9100, 515 and 631 are tested, as SMB, RAW, LPR and IPP indicators'

# ---- [I] Real sockets on loopback: the probe functions themselves, no mock ----
$listener=[Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,0);$listener.Start();$openPort=$listener.LocalEndpoint.Port
$closed=[Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,0);$closed.Start();$closedPort=$closed.LocalEndpoint.Port;$closed.Stop()
try{
    $probe=Start-DeployLanTcpProbe '127.0.0.1' $openPort
    [void]$probe.Task.Wait(2000)
    Assert ((Get-DeployLanProbeOutcome $probe) -ceq 'Open') 'A listening TCP port is an Open probe outcome'
    Close-DeployLanProbe $probe
    $run=[pscustomobject]@{ProbeTimeoutMs=500;MaxConcurrency=16;OverallTimeoutMs=45000;Token=[Threading.CancellationToken]::None;State=[hashtable]::Synchronized(@{});Watch=[Diagnostics.Stopwatch]::StartNew();Detected=(New-Object 'Collections.Generic.HashSet[string]');Stats=[pscustomobject]@{ProbesStarted=0;ProbesCompleted=0;ProbesAbandoned=0;MaxConcurrent=0}}
    $batch=Invoke-DeployLanProbeBatch @([pscustomobject]@{Kind='Tcp';Address='127.0.0.1';Port=$closedPort},[pscustomobject]@{Kind='Tcp';Address='127.0.0.1';Port=$openPort}) $run 'Tcp'
    $closedResult=@($batch.Results | Where-Object {$_.Port -eq $closedPort})[0];$openResult=@($batch.Results | Where-Object {$_.Port -eq $openPort})[0]
    Assert ($openResult.Outcome -ceq 'Open' -and $openResult.ElapsedMs -lt 500 -and $closedResult.Outcome -in 'TimedOut','Failed' -and $closedResult.ElapsedMs -le 500+250 -and $run.Detected.Count -eq 1) 'On real sockets the batch finds the open port and records a closed one as no evidence within 500 ms (Windows reports a refusal only after about 2 s)'
    Assert (Throws {Start-DeployLanTcpProbe 'localhost' 445}) 'Only IPv4 literals are probed: a name is rejected, so nothing is ever resolved'
    $ping=Start-DeployLanPingProbe '127.0.0.1' 500
    try{[void]$ping.Task.Wait(1500)}catch{}
    Assert ((Get-DeployLanProbeOutcome $ping) -in 'Reply','NoReply') 'A real ping ends in Reply or NoReply and never throws'
    Close-DeployLanProbe $ping
}finally{$listener.Stop()}
# Real pending connect, no outside traffic: a loopback listener with a backlog of 1 that never accepts. Once its queue is full, further connects stay pending.
$pend=[Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,0);$pend.Start(1);$pendPort=$pend.LocalEndpoint.Port
$fillers=New-Object Collections.Generic.List[object]
try{
    $stuck=$false
    for($f=0;$f -lt 10 -and -not $stuck;$f++){
        $fc=New-Object Net.Sockets.TcpClient;$ft=$fc.ConnectAsync([Net.IPAddress]::Loopback,$pendPort);$fillers.Add($fc)
        Start-Sleep -Milliseconds 150
        if(-not $ft.IsCompleted){$stuck=$true;$fillers.Remove($fc);$fc.Dispose()}
    }
    Assert $stuck 'Setup: a loopback listener with a full backlog leaves a real connect pending'
    $run=[pscustomobject]@{ProbeTimeoutMs=150;MaxConcurrency=16;OverallTimeoutMs=45000;Token=[Threading.CancellationToken]::None;State=[hashtable]::Synchronized(@{});Watch=[Diagnostics.Stopwatch]::StartNew();Detected=(New-Object 'Collections.Generic.HashSet[string]');Stats=[pscustomobject]@{ProbesStarted=0;ProbesCompleted=0;ProbesAbandoned=0;MaxConcurrent=0}}
    $b=Invoke-DeployLanProbeBatch @([pscustomobject]@{Kind='Tcp';Address='127.0.0.1';Port=$pendPort}) $run 'Tcp'
    $r=$b.Results[0]
    Assert ($r.Outcome -ceq 'TimedOut' -and $null -eq $r.CompletedMs -and $r.DisposeMs -ge 150 -and $run.Detected.Count -eq 0 -and $run.Stats.ProbesCompleted -eq 1) "Real pending TCP connect (limit 150 ms): timed out, not an open port, handle closed at $([math]::Round($r.DisposeMs,1)) ms"
    # Cancelling a real pending connect: the scan stops at once and the operation is aborted (the task settles) instead of being left behind.
    $cts=New-Object Threading.CancellationTokenSource
    $script:CancelAtReal=0
    # The probe timeout is far longer than any scheduling delay, so a scan that returns long before it did not wait for the pending connect; the cancel is issued
    # by the hook itself (no timer), so a slow host cannot let the probe time out first. (Founder VM, 1 core under load: the old timer-based cancel lost that race.)
    $run2=[pscustomobject]@{ProbeTimeoutMs=5000;MaxConcurrency=16;OverallTimeoutMs=45000;Token=$cts.Token;State=[hashtable]::Synchronized(@{});Watch=[Diagnostics.Stopwatch]::StartNew();Detected=(New-Object 'Collections.Generic.HashSet[string]');Stats=[pscustomobject]@{ProbesStarted=0;ProbesCompleted=0;ProbesAbandoned=0;MaxConcurrent=0}}
    $realStart=(Get-Item Function:Start-DeployLanTcpProbe).ScriptBlock
    function Start-DeployLanTcpProbe([string]$Address,[int]$Port) {$p=& $realStart $Address $Port;$script:LastRealProbe=$p;$script:CancelAtReal=[Diagnostics.Stopwatch]::GetTimestamp();$cts.Cancel();$p}
    $b2=Invoke-DeployLanProbeBatch @([pscustomobject]@{Kind='Tcp';Address='127.0.0.1';Port=$pendPort}) $run2 'Tcp'
    $cancelReturnMs=([double]([Diagnostics.Stopwatch]::GetTimestamp()-$script:CancelAtReal))*1000.0/[double][Diagnostics.Stopwatch]::Frequency
    try{$settled=$script:LastRealProbe.Task.Wait(5000)}catch{$settled=$script:LastRealProbe.Task.IsCompleted}
    Assert ($b2.Status -ceq 'Cancelled' -and $run2.Stats.ProbesAbandoned -eq 1 -and $b2.Results.Count -eq 0 -and $settled -eq $true -and $cancelReturnMs -lt 2500) "Real pending TCP connect cancelled by the user: scan ends as Cancelled $([math]::Round($cancelReturnMs,1)) ms after the cancel (probe timeout 5000 ms, not waited for), the probe is abandoned (not an answer) and the pending operation is aborted and settles"
    Set-Item Function:Start-DeployLanTcpProbe $realStart
}catch{throw}finally{foreach($fc in $fillers){try{$fc.Dispose()}catch{}};$pend.Stop()}

# ---- AC02: subnet arithmetic ----
$s=Get-DeployLanSubnet '192.168.1.20' 24
Assert ($s.Network -ceq '192.168.1.0' -and $s.Broadcast -ceq '192.168.1.255' -and $s.FirstHost -ceq '192.168.1.1' -and $s.LastHost -ceq '192.168.1.254' -and $s.AddressCount -eq 256 -and $s.HostCount -eq 254 -and $s.Mask -ceq '255.255.255.0' -and $s.Cidr -ceq '192.168.1.0/24') '/24: network, broadcast, host range, mask and counts'
$s=Get-DeployLanSubnet '10.1.2.130' 25
Assert ($s.Network -ceq '10.1.2.128' -and $s.Broadcast -ceq '10.1.2.255' -and $s.HostCount -eq 126 -and $s.Mask -ceq '255.255.255.128') '/25 starts at .128'
$s=Get-DeployLanSubnet '172.16.5.9' 30
Assert ($s.Network -ceq '172.16.5.8' -and $s.Broadcast -ceq '172.16.5.11' -and $s.HostCount -eq 2 -and $s.FirstHost -ceq '172.16.5.9' -and $s.LastHost -ceq '172.16.5.10') '/30 has two hosts'
$s=Get-DeployLanSubnet '192.168.1.4' 31
Assert ($s.AddressCount -eq 2 -and $s.HostCount -eq 2 -and $s.FirstHost -ceq '192.168.1.4' -and $s.LastHost -ceq '192.168.1.5') '/31 (point to point) uses both addresses'
$s=Get-DeployLanSubnet '192.168.1.4' 32
Assert ($s.AddressCount -eq 1 -and $s.HostCount -eq 1 -and $s.FirstHost -ceq '192.168.1.4') '/32 is one host'
Assert ((Get-DeployLanSubnet '192.168.7.9' 23).AddressCount -eq 512 -and (Get-DeployLanSubnet '10.0.0.1' 16).AddressCount -eq 65536 -and (Get-DeployLanSubnet '10.0.0.1' 0).AddressCount -eq 4294967296 -and (Get-DeployLanSubnet '192.168.7.9' 23).Network -ceq '192.168.6.0') 'Larger subnets are counted exactly, /0 included'
foreach($bad in '256.1.1.1','1.2.3','abc','010.0.0.1','192.168.1.01','','1.2.3.4.5'){Assert (Throws {ConvertTo-DeployLanNumber $bad}) "Invalid IPv4 text is rejected: '$bad'"}
Assert ((Throws {Get-DeployLanSubnet '10.0.0.1' 33}) -and (Throws {Get-DeployLanSubnet '10.0.0.1' -1})) 'A prefix outside 0-32 is rejected'
Assert ((ConvertFrom-DeployLanNumber (ConvertTo-DeployLanNumber '255.255.255.255')) -ceq '255.255.255.255' -and (ConvertFrom-DeployLanNumber (ConvertTo-DeployLanNumber '0.0.0.0')) -ceq '0.0.0.0') 'Address <-> number round trip holds at both ends'

# ---- AC02 / AC03: scan plan ----
$entry=[pscustomobject]@{Name='Ethernet';Address='192.168.1.20';PrefixLength=24}
$plan=Get-DeployLanScanPlan $entry @('192.168.1.20')
Assert ($plan.Allowed -and $plan.TargetCount -eq 253 -and $plan.Targets.Count -eq 253) 'A /24 is exactly at the cap (256 addresses) and is scanned: 253 targets'
Assert (-not ($plan.Targets -contains '192.168.1.0') -and -not ($plan.Targets -contains '192.168.1.255') -and -not ($plan.Targets -contains '192.168.1.20') -and ($plan.Targets -contains '192.168.1.1') -and ($plan.Targets -contains '192.168.1.254')) 'Network, broadcast and this computer are not targets; the first and last hosts are'
Assert (@($plan.Targets | Select-Object -Unique).Count -eq $plan.TargetCount -and @($plan.Targets | Where-Object {-not (Test-DeployLanAddressInSubnet $_ $plan.Subnet)}).Count -eq 0) 'Targets are unique and all inside the interface subnet'
$both=Get-DeployLanScanPlan $entry @('192.168.1.20','192.168.1.77')
Assert ($both.TargetCount -eq 252 -and -not ($both.Targets -contains '192.168.1.77')) 'Another address of this computer on the same subnet is not a target either'
$half=Get-DeployLanScanPlan ([pscustomobject]@{Name='Wi-Fi';Address='10.1.2.130';PrefixLength=25}) @('10.1.2.130')
Assert ($half.Allowed -and $half.TargetCount -eq 125 -and @($half.Targets | Where-Object {-not (Test-DeployLanAddressInSubnet $_ $half.Subnet)}).Count -eq 0 -and -not ($half.Targets -contains '10.1.2.1') -and ($half.Targets -contains '10.1.2.129')) 'A /25 scans only its own half and never the neighbouring one'
foreach($case in @(@('192.168.0.9',23),@('10.0.0.5',16),@('172.16.0.4',12),@('10.0.0.1',8),@('192.168.0.9',22))){
    $big=Get-DeployLanScanPlan ([pscustomobject]@{Name='Big';Address=$case[0];PrefixLength=$case[1]}) @($case[0])
    Assert (-not $big.Allowed -and $big.Reason -ceq 'TooLarge' -and $big.TargetCount -eq 0 -and $big.Targets.Count -eq 0 -and $big.Message -match '256' -and $big.Message -match 'bỏ qua toàn bộ' -and $big.Message -match 'không quét một phần') "A /$($case[1]) subnet is over the cap: explained and skipped entirely, no partial scan"
}
$none=Get-DeployLanScanPlan ([pscustomobject]@{Name='Pub';Address='8.8.8.8';PrefixLength=24}) @()
Assert (-not $none.Allowed -and $none.Reason -ceq 'NotPrivate' -and $none.Targets.Count -eq 0) 'A public address is never scanned (no Internet)'
Assert ((Get-DeployLanScanPlan ([pscustomobject]@{Name='x';Address='172.32.0.9';PrefixLength=24}) @()).Reason -ceq 'NotPrivate' -and (Get-DeployLanScanPlan ([pscustomobject]@{Name='x';Address='172.31.0.9';PrefixLength=24}) @()).Allowed) '172.16.0.0/12 ends at 172.31'
Assert ((Get-DeployLanScanPlan ([pscustomobject]@{Name='x';Address='192.168.1.9';PrefixLength=32}) @()).Reason -ceq 'NoPeers') 'A /32 has no other address to scan'
$p31=Get-DeployLanScanPlan ([pscustomobject]@{Name='x';Address='192.168.1.4';PrefixLength=31}) @('192.168.1.4')
Assert ($p31.Allowed -and $p31.TargetCount -eq 1 -and $p31.Targets[0] -ceq '192.168.1.5') 'A /31 scans only the other end'

# ---- AC01: interfaces ----
function New-Raw($name,$description,$type,$status,$index,$addresses){[pscustomobject]@{Name=$name;Description=$description;Type=$type;Status=$status;Index=$index;Addresses=@($addresses)}}
function New-Addr($address,$prefix){[pscustomobject]@{Address=$address;PrefixLength=$prefix}}
$script:Raw=@(
    (New-Raw 'Ethernet' 'Realtek PCIe GbE Family Controller' 'Ethernet' 'Up' 12 (New-Addr '192.168.1.20' 24)),
    (New-Raw 'Wi-Fi' 'Intel(R) Wi-Fi 6 AX201' 'Wireless80211' 'Up' 7 (New-Addr '192.168.1.31' 24)),
    (New-Raw 'Ethernet 3' 'Realtek USB GbE' 'Ethernet' 'Down' 14 (New-Addr '192.168.50.2' 24)),
    (New-Raw 'Loopback Pseudo-Interface 1' 'Software Loopback Interface 1' 'Loopback' 'Up' 1 (New-Addr '127.0.0.1' 8)),
    (New-Raw 'Ethernet 2' 'TAP-Windows Adapter V9' 'Ethernet' 'Up' 20 (New-Addr '172.16.0.2' 24)),
    (New-Raw 'Corporate' 'WAN Miniport (PPP)' 'Ppp' 'Up' 21 (New-Addr '10.8.0.2' 24)),
    (New-Raw 'vEthernet (Default Switch)' 'Hyper-V Virtual Ethernet Adapter' 'Ethernet' 'Up' 30 (New-Addr '172.20.96.1' 20)),
    (New-Raw 'VMware Network Adapter VMnet8' 'VMware Virtual Ethernet Adapter for VMnet8' 'Ethernet' 'Up' 31 (New-Addr '192.168.100.1' 24)),
    (New-Raw 'Ethernet 4' 'Intel I350' 'Ethernet' 'Up' 40 @((New-Addr '192.168.2.5' 24),(New-Addr '192.168.3.5' 24),(New-Addr '0.0.0.0' 24))),
    (New-Raw 'Ethernet 5' 'Intel I211' 'Ethernet' 'Up' 41 @()),
    (New-Raw 'Bluetooth Network Connection' 'Bluetooth Device (Personal Area Network)' 'Ethernet' 'Up' 50 (New-Addr '192.168.9.2' 24))
)
$realRawAdapters=${function:Get-DeployLanRawAdapters}
function Get-DeployLanRawAdapters {$script:Raw}
$nics=@(Get-DeployLanInterfaces)
function Find-Nic($address){@($nics | Where-Object {$_.Address -ceq $address})}
Assert ($nics.Count -eq 9) "Every Up adapter with a valid IPv4 is listed once per address ($($nics.Count))"
Assert (@(Find-Nic '192.168.50.2').Count -eq 0 -and @(Find-Nic '127.0.0.1').Count -eq 0 -and @(Find-Nic '0.0.0.0').Count -eq 0 -and @($nics | Where-Object {$_.Name -ceq 'Ethernet 5'}).Count -eq 0) 'A Down adapter, the loopback adapter, a 0.0.0.0 address and an adapter without IPv4 are not listed'
Assert ((Find-Nic '192.168.1.20')[0].Kind -ceq 'Physical' -and (Find-Nic '192.168.1.31')[0].Kind -ceq 'Physical' -and (Find-Nic '192.168.1.31')[0].Type -ceq 'Wi-Fi' -and (Find-Nic '192.168.1.20')[0].Type -ceq 'Ethernet') 'Ethernet and Wi-Fi are physical'
Assert ((Find-Nic '172.16.0.2')[0].Kind -ceq 'Vpn' -and (Find-Nic '10.8.0.2')[0].Kind -ceq 'Vpn' -and (Find-Nic '172.20.96.1')[0].Kind -ceq 'Virtual' -and (Find-Nic '192.168.100.1')[0].Kind -ceq 'Virtual' -and (Find-Nic '192.168.9.2')[0].Kind -ceq 'Other') 'VPN (TAP, PPP), virtual (Hyper-V, VMware) and other (Bluetooth) adapters are told apart from physical ones'
Assert (@(Find-Nic '192.168.2.5').Count -eq 1 -and @(Find-Nic '192.168.3.5').Count -eq 1 -and (Find-Nic '192.168.2.5')[0].Index -eq 40 -and (Find-Nic '192.168.2.5')[0].Id -cne (Find-Nic '192.168.3.5')[0].Id) 'An adapter with two addresses gives two separate entries'
Assert (@($nics | Select-Object -ExpandProperty Id -Unique).Count -eq $nics.Count -and $nics[0].Kind -ceq 'Physical' -and $nics[$nics.Count-1].Kind -ceq 'Other') 'Entries have unique ids and physical adapters come first'
Assert (@($nics | Where-Object {-not $_.Display -or -not $_.Name -or $_.Status -cne 'Up' -or -not $_.KindLabel}).Count -eq 0) 'Each entry shows name, type, index, IPv4 and status'
$a=Get-DeployLanScanPlan (Find-Nic '192.168.1.20')[0] @($nics | ForEach-Object {$_.Address})
$b=Get-DeployLanScanPlan (Find-Nic '192.168.1.31')[0] @($nics | ForEach-Object {$_.Address})
Assert ($a.Subnet.Cidr -ceq $b.Subnet.Cidr -and $a.Allowed -and $b.Allowed -and $a.TargetCount -eq 252 -and $b.TargetCount -eq 252 -and -not ($a.Targets -contains '192.168.1.31') -and -not ($b.Targets -contains '192.168.1.20')) 'Two adapters on the same subnet each keep their own plan; this computer''s own addresses are not targets'
$slash25=Get-DeployLanScanPlan ([pscustomobject]@{Name='B';Address='192.168.1.200';PrefixLength=25}) @('192.168.1.200')
Assert ($slash25.TargetCount -eq 125 -and @($slash25.Targets | Where-Object {-not (Test-DeployLanAddressInSubnet $_ $slash25.Subnet)}).Count -eq 0 -and -not ($slash25.Targets -contains '192.168.1.20')) 'Overlapping subnets with different prefixes are planned separately by the selected interface only'
Set-Item Function:Get-DeployLanRawAdapters $realRawAdapters
$real=@(Get-DeployLanInterfaces)
Assert (@($real | Where-Object {$_.Status -cne 'Up' -or -not $_.Address -or $_.PrefixLength -lt 1 -or $_.Address -match '^127\.'}).Count -eq 0) "The real adapter list on this machine is well formed ($($real.Count) entries)"

# ---- Mocked probes ----
$script:Behavior=@{};$script:Started=New-Object Collections.Generic.List[string];$script:Live=0;$script:MaxLive=0;$script:Lifetimes=New-Object Collections.Generic.List[int]
$script:StartAt=New-Object Collections.Generic.List[int];$script:Clock=[Diagnostics.Stopwatch]::StartNew();$script:OnStart=$null;$script:Throw=@{};$script:Progress=New-Object Collections.Generic.List[int];$script:State=$null
function Reset-Fakes {$script:Sources.Clear();$script:DisposeCount=@{};$script:Behavior=@{};$script:Started.Clear();$script:Live=0;$script:MaxLive=0;$script:Lifetimes.Clear();$script:StartAt.Clear();$script:Clock.Restart();$script:OnStart=$null;$script:Throw=@{};$script:Progress.Clear()}
$script:Sources=New-Object 'Collections.Generic.List[object]';$script:FakeSource=$null;$script:DisposeCount=@{};$script:HandleSeq=0
function New-FakeTask([string]$How) {
    $source=New-Object 'Threading.Tasks.TaskCompletionSource[object]'
    $script:FakeSource=$source;$script:Sources.Add($source)
    if($How -match '^Delay:(\d+)$'){$script:FakeSource=$null;return [Threading.Tasks.Task]::Delay([int]$Matches[1])}
    switch($How){
        'Open' {$source.SetResult($null)}
        {$_ -like 'At:*'} {$source.SetResult($null)}
        'Unreachable' {$source.SetException([Net.Sockets.SocketException]::new(10065))}
        'Reply' {$source.SetResult([pscustomobject]@{Status='Success'})}
        'NoReply' {$source.SetResult([pscustomobject]@{Status='TimedOut'})}
        'Late520' {$script:FakeSource=$null;return [Threading.Tasks.Task]::Delay(520)}
        'Early300' {$script:FakeSource=$null;return [Threading.Tasks.Task]::Delay(300)}
    }
    $source.Task
}
# Lifetime is measured from the probe's own StartTs (the engine's timeline), not from when this fake object happened to be built: on a cold or slow host the
# fake's own set-up can take tens of ms, which would make a probe look closed before its limit (Founder VM, idle, first run).
function New-FakeHandle([long]$StartTs) {
    $script:HandleSeq++
    $handle=[pscustomobject]@{Disposed=$false;Id=$script:HandleSeq;Source=$script:FakeSource;StartTs=$StartTs}
    Add-Member -InputObject $handle -MemberType ScriptMethod -Name Dispose -Value {$script:DisposeCount[$this.Id]=1+[int]$script:DisposeCount[$this.Id];if($this.Source){[void]$this.Source.TrySetCanceled()};if(-not $this.Disposed){$this.Disposed=$true;$script:Live--;$script:Lifetimes.Add([int][math]::Floor(([double]([Diagnostics.Stopwatch]::GetTimestamp()-$this.StartTs))*1000.0/[double][Diagnostics.Stopwatch]::Frequency))}}
    $handle
}
function Register-FakeStart([string]$Key) {
    if($script:Throw.ContainsKey($Key)){throw ([Net.Sockets.SocketException]::new(10065))}
    $script:Started.Add($Key);$script:StartAt.Add([int]$script:Clock.ElapsedMilliseconds)
    if($script:State){$script:Progress.Add([int]$script:State['ProbesDone'])}
    $script:Live++;if($script:Live -gt $script:MaxLive){$script:MaxLive=$script:Live}
    if($script:OnStart){& $script:OnStart $Key}
}
# The fake owns its timeline: StartTs is its first statement and the completion clock is injected, so a CPU pause in the test host cannot move a completion across the deadline.
# 'Delay:N' and 'Late520'/'Early300' use a real timer (clock attached at once); everything else completes at a fixed offset (0 ms, or 'At:N' = N ms) after StartTs.
function New-FakeClock([string]$How,$Task,[long]$StartTs) {
    if($How -match '^At:([0-9.]+)$'){return [TechMaster.LanProbeClock]::CompletedAt($StartTs+[long]([double]$Matches[1]*[double][Diagnostics.Stopwatch]::Frequency/1000.0))}
    if($How -in 'Silent'){return [TechMaster.LanProbeClock]::Attach($Task)}
    if($How -match '^Delay:|^Late520$|^Early300$'){return [TechMaster.LanProbeClock]::Attach($Task)}
    [TechMaster.LanProbeClock]::CompletedAt($StartTs)
}
function Start-DeployLanTcpProbe([string]$Address,[int]$Port) {
    $startTs=[Diagnostics.Stopwatch]::GetTimestamp()
    $key="$Address`:$Port";Register-FakeStart $key
    $how=if($script:Behavior.ContainsKey($key)){$script:Behavior[$key]}else{'Silent'}
    $task=New-FakeTask $how
    [pscustomobject]@{Kind='Tcp';Address=$Address;Port=$Port;Task=$task;Handle=(New-FakeHandle $startTs);Clock=(New-FakeClock $how $task $startTs);StartTs=$startTs}
}
function Start-DeployLanPingProbe([string]$Address,[int]$TimeoutMs) {
    $startTs=[Diagnostics.Stopwatch]::GetTimestamp()
    $key="ICMP:$Address";Register-FakeStart $key
    $how=if($script:Behavior.ContainsKey($key)){$script:Behavior[$key]}else{'Silent'}
    $task=New-FakeTask $how
    [pscustomobject]@{Kind='Ping';Address=$Address;Port=0;Task=$task;Handle=(New-FakeHandle $startTs);Clock=(New-FakeClock $how $task $startTs);StartTs=$startTs}
}
$lan=Get-DeployLanScanPlan $entry @('192.168.1.20')

# ---- AC04 / AC05 / AC06: indicators, ICMP independence, unresponsive hosts ----
Reset-Fakes
$script:Behavior['192.168.1.10:445']='Open'
foreach($p in 9100,515,631){$script:Behavior["192.168.1.11:$p"]='Open'}
$script:Behavior['192.168.1.12:445']='Open';$script:Behavior['192.168.1.12:9100']='Open'
$script:Behavior['ICMP:192.168.1.40']='Reply'
$script:Behavior['192.168.1.50:515']='Unreachable'
$script:State=[hashtable]::Synchronized(@{})
$r=Invoke-DeployLanDiscovery $lan -ProbeTimeoutMs 25 -State $script:State
$byIp=@{};foreach($h in $r.Hosts){$byIp[$h.Address]=$h}
Assert ($r.Outcome -ceq 'Completed' -and $r.IcmpPhase -ceq 'Done' -and $r.TargetCount -eq 253) 'A full scan completes and tries every target'
Assert ($byIp['192.168.1.10'].Indicators -join ',' -ceq 'SMB' -and $byIp['192.168.1.10'].Kind -ceq 'Service' -and $byIp['192.168.1.10'].OpenPorts -contains 445 -and $byIp['192.168.1.10'].Services -match 'SMB \(TCP 445\)') 'TCP 445 open is an SMB indicator'
Assert ($byIp['192.168.1.11'].Indicators -join ',' -ceq 'PrinterRaw,PrinterLpr,PrinterIpp' -and $byIp['192.168.1.11'].Services -match 'RAW \(TCP 9100\)' -and $byIp['192.168.1.11'].Services -match 'LPR \(TCP 515\)' -and $byIp['192.168.1.11'].Services -match 'IPP \(TCP 631\)') 'TCP 9100 / 515 / 631 open are RAW / LPR / IPP printer indicators'
Assert ($byIp['192.168.1.12'].Indicators -join ',' -ceq 'SMB,PrinterRaw') 'One host can carry both an SMB and a printer indicator'
Assert ($byIp['192.168.1.11'].IcmpReply -eq $false -and $byIp['192.168.1.11'].Kind -ceq 'Service' -and ($script:Started -contains 'ICMP:192.168.1.50') -and -not ($script:Started -contains 'ICMP:192.168.1.11')) 'A printer whose ping gets no answer is still found through its TCP service; ICMP is not needed and not even tried for it'
Assert ($byIp['192.168.1.40'].Kind -ceq 'IcmpOnly' -and $byIp['192.168.1.40'].IcmpReply -and @($byIp['192.168.1.40'].Indicators).Count -eq 0 -and $byIp['192.168.1.40'].Services -match 'Chưa thấy') 'A host that only answers ping is reported as ping-only evidence'
Assert ($r.HostsDetected -eq 4 -and $r.HostsNotDetected -eq 249 -and $r.HostsNotTested -eq 0 -and -not $byIp.ContainsKey('192.168.1.99') -and -not $byIp.ContainsKey('192.168.1.50')) 'Silent hosts and hosts whose probes only failed are counted as not detected, not listed as devices'
$summary=Format-DeployLanDiscoverySummary $r
Assert ($summary -match 'chưa phát hiện' -and $summary -notmatch 'tắt|offline' -and ($r.Notes -join ' ') -match 'không chứng tỏ máy đang tắt' -and ($r.Notes -join ' ') -match 'chưa chứng tỏ có thư mục chia sẻ' -and ($r.Notes -join ' ') -match 'chưa xác định model') 'Results never call a silent host off, TCP 445 is not called a share and a printer port is not called a model'
Assert (@($script:Started | Where-Object {$_ -notmatch '^ICMP:' -and ($_ -split ':')[1] -notin '445','9100','515','631'}).Count -eq 0) 'No port outside 445 / 9100 / 515 / 631 is ever probed'
$allowed=@{};foreach($t in $lan.Targets){$allowed[$t]=$true}
Assert (@($script:Started | Where-Object {$allowed.ContainsKey((($_ -replace '^ICMP:','') -split ':')[0]) -eq $false}).Count -eq 0 -and $script:Started.Count -eq (253*4+$script:Started.Where({$_ -match '^ICMP:'}).Count)) 'Every probe goes to a planned target in the interface subnet: none to .0, .255, this computer or another subnet'
Assert ($script:Live -eq 0) 'Every probe handle is disposed when the scan ends'
$noPing=$null;Reset-Fakes;$script:Behavior['ICMP:192.168.1.40']='Reply'
$noPing=Invoke-DeployLanDiscovery $lan -ProbeTimeoutMs 20 -UseIcmp $false
Assert (@($script:Started | Where-Object {$_ -match '^ICMP:'}).Count -eq 0 -and $noPing.HostsDetected -eq 0 -and $noPing.IcmpPhase -ceq 'Skipped') 'With ICMP switched off nothing is pinged and the scan still runs on TCP alone'

# ---- AC07: concurrency, probe timeout, overall deadline ----
function New-BatchRun([int]$Limit,[int]$Overall=45000,$Token=[Threading.CancellationToken]::None) {[pscustomobject]@{ProbeTimeoutMs=$Limit;MaxConcurrency=16;OverallTimeoutMs=$Overall;Token=$Token;State=[hashtable]::Synchronized(@{});Watch=[Diagnostics.Stopwatch]::StartNew();Detected=(New-Object 'Collections.Generic.HashSet[string]');Stats=[pscustomobject]@{ProbesStarted=0;ProbesCompleted=0;ProbesAbandoned=0;MaxConcurrent=0}}}
function New-BatchItems($Addresses,[int]$Port=445) {@($Addresses | ForEach-Object {[pscustomobject]@{Kind='Tcp';Address=$_;Port=$Port}})}
Assert ((Test-DeployLanProbeTimedOut 499.9 500) -eq $false -and (Test-DeployLanProbeTimedOut 500.0 500) -and (Test-DeployLanProbeTimedOut 500.4 500) -and (Test-DeployLanProbeTimedOut 500.9 500) -and (Test-DeployLanProbeTimedOut 501 500)) 'The 500 ms boundary is exact: 499.9 ms is within the limit, 500.0 / 500.4 / 500.9 ms are not (no truncation to whole milliseconds)'
Reset-Fakes
$cap=Invoke-DeployLanDiscovery $lan -ProbeTimeoutMs 20
Assert ($script:MaxLive -le 16 -and $cap.MaxConcurrentObserved -le 16 -and $script:MaxLive -ge 2) "A full scan never has more than 16 probes in flight (observed $($script:MaxLive); ICMP probes count too)"
Reset-Fakes
$run=New-BatchRun 400
$fill=Invoke-DeployLanProbeBatch (New-BatchItems @(2..65 | ForEach-Object {"192.168.1.$_"})) $run 'Tcp'
Assert ($script:MaxLive -eq 16 -and $run.Stats.MaxConcurrent -eq 16 -and $fill.Results.Count -eq 64) "The pool fills to exactly the 16-probe cap and never beyond it (observed $($script:MaxLive); the limit is long enough that creating the first 16 cannot expire any)"
Reset-Fakes
$four=Invoke-DeployLanDiscovery $lan -ProbeTimeoutMs 15 -MaxConcurrency 4 -OverallTimeoutMs 3000
Assert ($script:MaxLive -le 4 -and $four.MaxConcurrentObserved -le 4 -and $script:MaxLive -ge 1) 'A lower concurrency is honoured'
Assert ((Throws {Invoke-DeployLanDiscovery $lan -ProbeTimeoutMs 501}) -and (Throws {Invoke-DeployLanDiscovery $lan -MaxConcurrency 17}) -and (Throws {Invoke-DeployLanDiscovery $lan -OverallTimeoutMs 45001}) -and (Throws {Invoke-DeployLanDiscovery $lan -ProbeTimeoutMs 0})) 'The limits can be lowered but never raised: 501 ms, 17 probes and 45001 ms are refused'
Reset-Fakes
$tiny=Get-DeployLanScanPlan ([pscustomobject]@{Name='Tiny';Address='192.168.1.1';PrefixLength=30}) @('192.168.1.1')
$timed=Invoke-DeployLanDiscovery $tiny
$tcpLife=@($script:Lifetimes)
Assert ($timed.ProbeTimeoutMs -eq 500 -and $script:Lifetimes.Count -eq 5 -and (($script:Lifetimes | Measure-Object -Minimum).Minimum -ge 500) -and (($script:Lifetimes | Measure-Object -Maximum).Maximum -le 500+250)) "With the default limits a silent probe is not closed before 500 ms; its disposal lag is diagnostic only ($(($script:Lifetimes | Measure-Object -Maximum).Maximum) ms longest, sanity bound 750 ms; never used to accept a late response)"
Reset-Fakes
$script:Behavior['192.168.1.2:445']='Late520';$script:Behavior['192.168.1.2:9100']='Early300'
$life=Invoke-DeployLanDiscovery $tiny -UseIcmp $false
$lateHost=@($life.Hosts | Where-Object {$_.Address -ceq '192.168.1.2'})
Assert ($lateHost.Count -eq 1 -and $lateHost[0].OpenPorts -contains 9100 -and $lateHost[0].OpenPorts -notcontains 445 -and $script:Live -eq 0) 'Full life cycle at the 500 ms limit: a response that would complete at 520 ms is late and not an open port; one completing at 300 ms is accepted'
Assert ($timed.HostsDetected -eq 0 -and $timed.HostsNotDetected -eq 1 -and $timed.Outcome -ceq 'Completed') 'A host that never answers is "not detected", with no claim that it is off'
Reset-Fakes
$script:State=[hashtable]::Synchronized(@{})
$late=Invoke-DeployLanDiscovery $lan -ProbeTimeoutMs 50 -OverallTimeoutMs 300 -State $script:State
# The scan's own 300 ms clock starts when its first probe starts; the test clock started earlier (before the plan checks), so measure from the first start.
$firstStart=($script:StartAt | Measure-Object -Minimum).Minimum;$lastStart=($script:StartAt | Measure-Object -Maximum).Maximum
Assert ($late.Outcome -ceq 'DeadlineReached' -and $late.ElapsedMs -le 300+150 -and $late.ElapsedMs -ge 300) "The overall deadline stops the scan on time ($($late.ElapsedMs) ms for a 300 ms deadline)"
Assert (($lastStart-$firstStart) -le 300+40 -and $script:Live -eq 0) 'No probe is started after the deadline and every in-flight probe is disposed'
Assert ($late.HostsNotTested -gt 0 -and ($late.HostsDetected+$late.HostsNotDetected+$late.HostsNotTested) -eq 253 -and $late.IcmpPhase -ceq 'Skipped' -and (Format-DeployLanDiscoverySummary $late) -match 'chưa kịp thử' -and (Format-DeployLanDiscoverySummary $late) -match 'kết quả chỉ gồm phần đã quét xong') 'Hosts the deadline cut off are "not tested", never counted as not detected, and the summary says the result is partial'
Assert ($script:Started.Count -lt 253*4) 'The deadline really cut the work short'

# ---- Bounds re-checked inside the engine ----
function Copy-Plan($plan,$targets){[pscustomobject]@{Entry=$plan.Entry;Subnet=$plan.Subnet;Allowed=$true;Reason='';Message='';Targets=$targets;TargetCount=@($targets).Count}}
Reset-Fakes
$many=@(1..257 | ForEach-Object {'192.168.1.'+($_ % 254+1)})
$wide=@(0..256 | ForEach-Object {ConvertFrom-DeployLanNumber ((ConvertTo-DeployLanNumber '10.0.0.1')+$_)})
Assert ((Throws {Invoke-DeployLanDiscovery (Copy-Plan $lan $wide) -ProbeTimeoutMs 10}) -and $script:Started.Count -eq 0) 'A plan with 257 targets is refused before any probe'
Assert ((Throws {Invoke-DeployLanDiscovery (Copy-Plan $lan @('192.168.1.5','192.168.2.5')) -ProbeTimeoutMs 10}) -and $script:Started.Count -eq 0) 'A target outside the interface subnet is refused before any probe (no cross-subnet scan)'
foreach($forged in '192.168.1.0','192.168.1.255','192.168.1.20'){Assert ((Throws {Invoke-DeployLanDiscovery (Copy-Plan $lan @('192.168.1.5',$forged)) -ProbeTimeoutMs 10}) -and $script:Started.Count -eq 0) "The network, broadcast or own address $forged is refused as a target"}
Assert ((Throws {Invoke-DeployLanDiscovery (Copy-Plan $lan @('192.168.1.5','192.168.1.5')) -ProbeTimeoutMs 10}) -and $script:Started.Count -eq 0) 'A duplicated target is refused'
$over=Get-DeployLanScanPlan ([pscustomobject]@{Name='Big';Address='10.0.0.5';PrefixLength=16}) @()
Assert ((Throws {Invoke-DeployLanDiscovery $over}) -and $script:Started.Count -eq 0 -and (Throws {Invoke-DeployLanDiscovery $null})) 'A skipped (over-cap) plan can never be scanned, not even a part of it'

# ---- R1: the plan is not trusted; a late answer is not an answer ----
Reset-Fakes
$mismatch=[pscustomobject]@{Entry=$entry;Subnet=(Get-DeployLanSubnet '10.0.0.5' 24);Allowed=$true;Reason='';Message='';Targets=@('10.0.0.7','10.0.0.8');TargetCount=2}
Assert ((Throws {Invoke-DeployLanDiscovery $mismatch -ProbeTimeoutMs 10}) -and $script:Started.Count -eq 0) 'A plan whose subnet is not the selected interface''s subnet is refused before any probe (192.168.1.20/24 with 10.0.0.0/24)'
$widened=[pscustomobject]@{Entry=$entry;Subnet=(Get-DeployLanSubnet '192.168.1.20' 16);Allowed=$true;Reason='';Message='';Targets=@('192.168.1.5','192.168.2.5');TargetCount=2}
Assert ((Throws {Invoke-DeployLanDiscovery $widened -ProbeTimeoutMs 10}) -and $script:Started.Count -eq 0) 'A plan that widens the subnet (/24 interface, /16 plan) is refused'
$bigEntry=[pscustomobject]@{Name='Big';Address='10.0.0.5';PrefixLength=16}
$forgedBig=[pscustomobject]@{Entry=$bigEntry;Subnet=(Get-DeployLanSubnet '10.0.0.5' 16);Allowed=$true;Reason='';Message='';Targets=@('10.0.0.7');TargetCount=1}
Assert ((Throws {Invoke-DeployLanDiscovery $forgedBig -ProbeTimeoutMs 10}) -and $script:Started.Count -eq 0) 'A forged Allowed plan for an over-cap interface is refused by the engine itself'
$pubEntry=[pscustomobject]@{Name='Pub';Address='8.8.8.8';PrefixLength=24}
$forgedPub=[pscustomobject]@{Entry=$pubEntry;Subnet=(Get-DeployLanSubnet '8.8.8.8' 24);Allowed=$true;Reason='';Message='';Targets=@('8.8.8.9');TargetCount=1}
Assert ((Throws {Invoke-DeployLanDiscovery $forgedPub -ProbeTimeoutMs 10}) -and $script:Started.Count -eq 0) 'A forged Allowed plan for a public address is refused by the engine itself'
Assert ((Throws {Invoke-DeployLanDiscovery ([pscustomobject]@{Entry=$null;Subnet=$lan.Subnet;Allowed=$true;Targets=@('192.168.1.5')}) -ProbeTimeoutMs 10}) -and $script:Started.Count -eq 0) 'A plan without its interface is refused'
Reset-Fakes
$script:Behavior['192.168.1.2:445']='Open'
$onTime=Invoke-DeployLanDiscovery $tiny -ProbeTimeoutMs 50 -UseIcmp $false
Assert ($onTime.HostsDetected -eq 1) 'Control: an answer inside the limit is accepted'
Reset-Fakes
$script:Behavior['192.168.1.2:445']='At:120'
$late=Invoke-DeployLanDiscovery $tiny -ProbeTimeoutMs 50 -UseIcmp $false
Assert ($late.HostsDetected -eq 0 -and $late.HostsNotDetected -eq 1 -and $script:Live -eq 0) 'A probe whose recorded completion is after the time limit (120 ms against 50 ms) counts as timed out, not as an open port'

Reset-Fakes
$script:Behavior['192.168.1.2:445']='At:30'
$early=Invoke-DeployLanDiscovery $tiny -ProbeTimeoutMs 50 -UseIcmp $false
Assert ($early.HostsDetected -eq 1) 'Control: an answer at about 30 ms against a 50 ms limit is accepted'
Reset-Fakes
$script:Behavior['192.168.1.2:445']='At:55'
$edge=Invoke-DeployLanDiscovery $tiny -ProbeTimeoutMs 50 -UseIcmp $false
Assert ($edge.HostsDetected -eq 0 -and $edge.HostsNotDetected -eq 1) 'A probe whose recorded completion is just over the limit (55 ms against 50 ms) counts as timed out, not as an open port'
# ---- [B] AC07 boundary logic with injected exact completion times; [I] marks the real-timer / real-Task parts ----
Assert ((Test-DeployLanProbeTimedOut 24.999 25) -eq $false -and (Test-DeployLanProbeTimedOut 25.0 25) -and (Test-DeployLanProbeTimedOut 25.001 25) -and (Test-DeployLanProbeTimedOut 500.0 500) -and (Test-DeployLanProbeTimedOut 499.999 500) -eq $false) 'A response completed exactly at the deadline is late; one completed just before it is on time'
$script:Table=New-Object Collections.Generic.List[string]
function Add-TableRow([string]$Case,$Run,$Result) {$script:Table.Add(('{0,-34} limit {1,3} ms  completed {2,8}  observed {3,8}  disposed {4,8}  -> {5}' -f $Case,$Run.ProbeTimeoutMs,$(if($null -ne $Result.CompletedMs){[math]::Round($Result.CompletedMs,1)}else{'-'}),$(if($null -ne $Result.ObservedMs){[math]::Round($Result.ObservedMs,1)}else{'-'}),$(if($null -ne $Result.DisposeMs){[math]::Round($Result.DisposeMs,1)}else{'-'}),$Result.Outcome))}
# 1. Already complete before the deadline, noticed after it: accepted.
Reset-Fakes
$script:Behavior['192.168.1.2:445']='Open'
$script:OnStart={param($key)if($key -ceq '192.168.1.3:445'){Start-Sleep -Milliseconds 80}}
$run=New-BatchRun 25
$b=Invoke-DeployLanProbeBatch (New-BatchItems '192.168.1.2','192.168.1.3') $run 'Tcp'
$first=@($b.Results | Where-Object {$_.Address -ceq '192.168.1.2'})[0]
Add-TableRow 'on time, scheduler busy' $run $first
Assert ($first.Outcome -ceq 'Open' -and $first.CompletedMs -lt 25 -and $first.ObservedMs -ge 25) "A response completed before the deadline is accepted even when the scheduler only notices it after the deadline (completed $([math]::Round($first.CompletedMs,1)) ms, observed $([math]::Round($first.ObservedMs,1)) ms, limit 25 ms)"
# 3. Completed after the deadline, noticed even later: late.
Reset-Fakes
$script:Behavior['192.168.1.2:445']='Delay:30'
$script:OnStart={param($key)if($key -ceq '192.168.1.3:445'){Start-Sleep -Milliseconds 70}}
$run=New-BatchRun 25
$b=Invoke-DeployLanProbeBatch (New-BatchItems '192.168.1.2','192.168.1.3') $run 'Tcp'
$lateOne=@($b.Results | Where-Object {$_.Address -ceq '192.168.1.2'})[0]
Add-TableRow 'late (30 ms), scheduler busy' $run $lateOne
Assert ($lateOne.Outcome -ceq 'TimedOut' -and $run.Detected.Count -eq 0 -and $script:Live -eq 0) 'A response completing at 30 ms with a 25 ms limit is late even though the scheduler only polls it much later'
# 4. [B]+[I] Completion races the deadline. Half of the probes complete at an injected, exact time around the 20 ms limit (independent expectation: accepted iff the
# injected time is below 20.0); half use a real timer (Windows timers can fire early by up to a system tick, so only a Delay of 40 ms or more must never be accepted, and every timer outcome must agree with its recorded completion time).
$mismatch=0;$total=0;$doubleDispose=0;$counterBad=0;$injected=0;$timer=0;$mmDetail=New-Object Collections.Generic.List[string]
for($iter=0;$iter -lt 20;$iter++){
    Reset-Fakes
    $addresses=@(2..33 | ForEach-Object {"192.168.1.$_"})
    $plan=@{};$k=0
    foreach($a in $addresses){
        if($k % 2 -eq 0){$ms=@(5,19.9,19.999,20.0,20.001,20.1,25,40)[($k+$iter) % 8];$script:Behavior["$a`:445"]="At:$ms";$plan[$a]=@('At',$ms)}
        else{$ms=10+(($k*7+$iter*3) % 36);$script:Behavior["$a`:445"]="Delay:$ms";$plan[$a]=@('Delay',$ms)}
        $k++
    }
    $run=New-BatchRun 20
    $b=Invoke-DeployLanProbeBatch (New-BatchItems $addresses) $run 'Tcp'
    $seen=@{}
    foreach($r in $b.Results){
        $total++;if($seen.ContainsKey($r.Address)){$mismatch++};$seen[$r.Address]=1
        $kind=$plan[$r.Address][0];$ms=[double]$plan[$r.Address][1]
        if($kind -ceq 'At'){$injected++;if(($r.Outcome -ceq 'Open') -ne ($ms -lt 20.0)){$mismatch++;$mmDetail.Add("At:$ms -> $($r.Outcome) completed=$($r.CompletedMs)")}}
        else{
            $timer++
            # Windows timers can fire early by up to one system tick (seen up to ~10 ms on a VM), so only a long delay is certainly late; for every timer probe the
            # outcome must also agree with the completion time the engine recorded (accepted only below 20 ms; a recorded time below 20 ms is never rejected).
            $bad=($ms -ge 40 -and $r.Outcome -cne 'TimedOut') -or (($r.Outcome -ceq 'Open') -and -not ($null -ne $r.CompletedMs -and $r.CompletedMs -lt 20.0)) -or (($r.Outcome -ceq 'TimedOut') -and $null -ne $r.CompletedMs -and $r.CompletedMs -lt 20.0)
            if($bad){$mismatch++;$mmDetail.Add("Delay:$ms -> $($r.Outcome) completed=$($r.CompletedMs) observed=$($r.ObservedMs)")}
        }
    }
    foreach($v in $script:DisposeCount.Values){if($v -ne 1){$doubleDispose++}}
    if($script:DisposeCount.Count -ne 32 -or $script:Live -ne 0){$doubleDispose++}
    if($run.Stats.ProbesStarted -ne 32 -or $run.Stats.ProbesCompleted+$run.Stats.ProbesAbandoned -ne 32 -or $b.Results.Count -ne 32){$counterBad++}
}
Assert ($total -eq 640 -and $injected -eq 320 -and $timer -eq 320 -and $mismatch -eq 0 -and $doubleDispose -eq 0 -and $counterBad -eq 0) "Completion-versus-deadline race, 20 runs of 32 probes ($total results; $injected at injected exact times, $timer on real timers): one terminal outcome each, accepted exactly when the independent completion time is below 20 ms, one disposal per handle, consistent counters (mismatches $mismatch, disposal faults $doubleDispose, counter faults $counterBad) [$($mmDetail -join ' | ') ; timer resolution on this host: $([Diagnostics.Stopwatch]::Frequency) Hz]"
Reset-Fakes
$script:Behavior['192.168.1.2:445']='At:24.999';$script:Behavior['192.168.1.3:445']='At:25.0';$script:Behavior['192.168.1.4:445']='At:25.001'
$run=New-BatchRun 25
$b=Invoke-DeployLanProbeBatch (New-BatchItems '192.168.1.2','192.168.1.3','192.168.1.4') $run 'Tcp'
$by=@{};foreach($r in $b.Results){$by[$r.Address]=$r.Outcome}
Assert ($by['192.168.1.2'] -ceq 'Open' -and $by['192.168.1.3'] -ceq 'TimedOut' -and $by['192.168.1.4'] -ceq 'TimedOut') 'Through the whole batch: completion at 24.999 ms is accepted, at exactly 25.0 ms and at 25.001 ms it is late'
# 4b. [I] The production clock on real Task objects (no injected time): already completed at attachment, and completed asynchronously after attachment.
$before=[Diagnostics.Stopwatch]::GetTimestamp()
$doneSource=New-Object 'Threading.Tasks.TaskCompletionSource[object]';$doneSource.SetResult($null)
$clockDone=[TechMaster.LanProbeClock]::Attach($doneSource.Task)
$afterAttach=[Diagnostics.Stopwatch]::GetTimestamp()
Assert ($clockDone.IsCompleted -and $clockDone.CompletedTimestamp -ge $before -and $clockDone.CompletedTimestamp -le $afterAttach) 'Real task already completed at attachment: the clock is complete at once, stamped at attachment (conservative), between the surrounding independent timestamps'
$bounds=0;$early=0
for($n=0;$n -lt 200;$n++){
    $src=New-Object 'Threading.Tasks.TaskCompletionSource[object]'
    $clk=[TechMaster.LanProbeClock]::Attach($src.Task)
    if($clk.IsCompleted){$early++}
    $t0=[Diagnostics.Stopwatch]::GetTimestamp();$src.SetResult($null);$t1=[Diagnostics.Stopwatch]::GetTimestamp()
    if(-not ($clk.IsCompleted -and $clk.CompletedTimestamp -ge $t0 -and $clk.CompletedTimestamp -le $t1)){$bounds++}
}
Assert ($early -eq 0 -and $bounds -eq 0) 'Real task completed asynchronously after attachment (200 runs): not complete before, and the callback timestamp lies between the independent timestamps taken just before and just after the completion'
$asyncDelay=New-Object 'Threading.Tasks.TaskCompletionSource[object]';$tStart=[Diagnostics.Stopwatch]::GetTimestamp()
$clockLate=[TechMaster.LanProbeClock]::Attach([Threading.Tasks.Task]::Delay(60))
Start-Sleep -Milliseconds 200
$lateMs=([double]($clockLate.CompletedTimestamp-$tStart))*1000.0/[double][Diagnostics.Stopwatch]::Frequency
Assert ($clockLate.IsCompleted -and $lateMs -ge 25+20 -and (Test-DeployLanProbeTimedOut $lateMs 25)) "Real Delay(60 ms) task: its callback timestamp ($([math]::Round($lateMs,1)) ms after start; the task was looked at 200 ms after start) classifies as late for a 25 ms limit (margin 20 ms covers the measured early timer firing; a callback delayed by load is only later, never earlier, so there is no upper bound; the bracketed test above proves the timestamp is the completion time, not the observation time)"

# Real launch path through the engine: loopback open port on real sockets is Open; a real timer-driven task is classified by its callback timestamp.
$lis=[Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,0);$lis.Start()
try{
    $pr=[TechMaster.LanProbeLaunch]::StartTcp([Net.IPAddress]::Loopback,$lis.LocalEndpoint.Port)
    [void]$pr.Task.Wait(2000);Start-Sleep -Milliseconds 20
    $cm=([double]($pr.Clock.CompletedTimestamp-$pr.StartedAt))*1000.0/[double][Diagnostics.Stopwatch]::Frequency
    Assert ($pr.Clock.IsCompleted -and $cm -ge 0 -and $cm -lt 500 -and -not (Test-DeployLanProbeTimedOut $cm 500) -and $pr.Clock.CompletedTimestamp -ge $pr.StartedAt) "Real loopback connect through LanProbeLaunch: completion callback $([math]::Round($cm,2)) ms after launch, on time for the 500 ms limit"
    $pr.Handle.Dispose()
}finally{$lis.Stop()}
# 5. Lifecycle: every way a probe can end disposes its handle and cancels the pending operation.
Reset-Fakes
$run=New-BatchRun 30
$b=Invoke-DeployLanProbeBatch (New-BatchItems @(2..6 | ForEach-Object {"192.168.1.$_"})) $run 'Tcp'
Add-TableRow 'silent, cut at the deadline' $run $b.Results[0]
Assert (@($script:Sources | Where-Object {$_.Task.IsCanceled}).Count -eq 5 -and $script:Live -eq 0 -and $b.Results.Count -eq 5 -and @($b.Results | Where-Object {$_.Outcome -cne 'TimedOut'}).Count -eq 0 -and @($b.Results | Where-Object {$_.DisposeMs -lt 30}).Count -eq 0) 'Deadline: a silent probe is timed out once, its handle is disposed (not before the limit), the pending operation receives the cancel and settles'
Reset-Fakes
$cts=New-Object Threading.CancellationTokenSource
$script:OnStart={param($key)if($script:Started.Count -eq 3){$cts.Cancel()}}
$run=New-BatchRun 400 45000 $cts.Token
$b=Invoke-DeployLanProbeBatch (New-BatchItems @(2..20 | ForEach-Object {"192.168.1.$_"})) $run 'Tcp'
Assert ($b.Status -ceq 'Cancelled' -and $script:Live -eq 0 -and $run.Stats.ProbesAbandoned -eq 3 -and @($script:Sources | Where-Object {$_.Task.IsCompleted}).Count -eq 3 -and @($script:DisposeCount.Values | Where-Object {$_ -ne 1}).Count -eq 0 -and $run.Stats.ProbesStarted -eq 3 -and $b.Results.Count -eq 0) 'User cancel: scheduling stops, every in-flight handle is disposed once, pending operations are cancelled and settled, nothing is counted as an answer'
Reset-Fakes
$run=New-BatchRun 500 120
$b=Invoke-DeployLanProbeBatch (New-BatchItems @(2..60 | ForEach-Object {"192.168.1.$_"})) $run 'Tcp'
Assert ($b.Status -ceq 'DeadlineReached' -and $script:Live -eq 0 -and @($script:Sources | Where-Object {-not $_.Task.IsCompleted}).Count -eq 0 -and $run.Stats.ProbesStarted -eq $run.Stats.ProbesCompleted+$run.Stats.ProbesAbandoned -and $run.Stats.ProbesAbandoned -gt 0 -and @($script:DisposeCount.Values | Where-Object {$_ -ne 1}).Count -eq 0) 'Overall deadline: in-flight handles are disposed once and their pending operations settle; started = completed + abandoned'
Reset-Fakes
$script:Throw['192.168.1.2:445']=$true;$script:Behavior['192.168.1.3:445']='Open'
$run=New-BatchRun 30
$b=Invoke-DeployLanProbeBatch (New-BatchItems '192.168.1.2','192.168.1.3','192.168.1.4') $run 'Tcp'
Assert ($script:Live -eq 0 -and $run.Stats.ProbesStarted -eq 3 -and $run.Stats.ProbesCompleted -eq 3 -and $b.Results.Count -eq 3 -and @($b.Results | Where-Object {$_.Address -ceq '192.168.1.2'})[0].Outcome -ceq 'Failed' -and $run.Detected.Count -eq 1) 'Start failure: recorded as no answer, no handle left behind, counters consistent'
Reset-Fakes
$script:Behavior['192.168.1.2:445']='Open';$script:Behavior['192.168.1.3:445']='Open'
$run=New-BatchRun 30
$b=Invoke-DeployLanProbeBatch (New-BatchItems '192.168.1.2','192.168.1.3') $run 'Tcp'
Assert ($script:Live -eq 0 -and $run.Detected.Count -eq 2 -and @($script:DisposeCount.Values | Where-Object {$_ -ne 1}).Count -eq 0 -and $script:DisposeCount.Count -eq 2) 'Normal completion: handles are disposed exactly once'
# 6. Concurrency with slow batch creation.
Reset-Fakes
$script:OnStart={param($key)Start-Sleep -Milliseconds 2}
# 400 ms: long enough that creating the first 16 probes cannot expire any of them even on a slow host (Founder VM, 1 vCPU under load: with 40 ms every probe expired before the next was created, observed 1).
$run=New-BatchRun 400
$b=Invoke-DeployLanProbeBatch (New-BatchItems @(2..70 | ForEach-Object {"192.168.1.$_"})) $run 'Tcp'
Assert ($script:MaxLive -le 16 -and $run.Stats.MaxConcurrent -le 16 -and $script:MaxLive -ge 2 -and $b.Results.Count -eq 69) "Slow probe creation never lets more than 16 operations run at once (observed $($script:MaxLive))"
foreach($row in $script:Table){Write-Host "  [AC07 table] $row"}

# ---- AC08: cancellation and progress ----
Reset-Fakes
$cts=New-Object Threading.CancellationTokenSource
$script:CancelAt=0
$script:OnStart={param($key)if($script:Started.Count -eq 10){$script:CancelAt=[Diagnostics.Stopwatch]::GetTimestamp();$cts.Cancel()}}
$cut=Invoke-DeployLanDiscovery $lan -ProbeTimeoutMs 400 -CancelToken $cts.Token
$cancelLatencyMs=([double]([Diagnostics.Stopwatch]::GetTimestamp()-$script:CancelAt))*1000.0/[double][Diagnostics.Stopwatch]::Frequency
Assert ($cut.Outcome -ceq 'Cancelled' -and $script:Started.Count -eq 10 -and $cut.ProbesStarted -eq 10 -and $script:Live -eq 0 -and $cut.ProbesAbandoned -eq 10 -and $cancelLatencyMs -lt 400) "Cancelling stops scheduling at once: only the 10 probes already started existed, all were abandoned and disposed; the scan returned $([math]::Round($cancelLatencyMs,1)) ms after the cancel, well inside the 400 ms probe timeout it would otherwise wait for"
Assert ($cut.HostsNotTested -gt 0 -and (Format-DeployLanDiscoverySummary $cut) -match 'Đã huỷ') 'A cancelled scan reports itself as partial'
Reset-Fakes
$pre=New-Object Threading.CancellationTokenSource;$pre.Cancel()
$none=Invoke-DeployLanDiscovery $lan -CancelToken $pre.Token
Assert ($none.Outcome -ceq 'Cancelled' -and $script:Started.Count -eq 0 -and $none.ElapsedMs -lt 200) 'A token cancelled before the start schedules nothing'
Reset-Fakes
$script:Behavior['192.168.1.10:445']='Open'
$cts=New-Object Threading.CancellationTokenSource
$script:OnStart={param($key)if($key -like 'ICMP:*'){$cts.Cancel()}}
$mid=Invoke-DeployLanDiscovery $lan -ProbeTimeoutMs 15 -CancelToken $cts.Token
Assert ($mid.Outcome -ceq 'Cancelled' -and $mid.IcmpPhase -ceq 'Incomplete' -and @($script:Started | Where-Object {$_ -like 'ICMP:*'}).Count -eq 1 -and $mid.HostsDetected -eq 1 -and $script:Live -eq 0) 'Cancelling during the ping phase keeps the TCP results and starts no further ping'
Reset-Fakes
$script:State=[hashtable]::Synchronized(@{})
$script:Behavior['192.168.1.10:445']='Open'
$prog=Invoke-DeployLanDiscovery $lan -ProbeTimeoutMs 15 -State $script:State
$seq=@($script:Progress)
$sorted=@($seq | Sort-Object)
Assert ($script:State['ProbesDone'] -eq $script:State['ProbesTotal'] -and $script:State['ProbesTotal'] -eq 253*4+@($script:Started | Where-Object {$_ -like 'ICMP:*'}).Count -and $script:State['HostsDetected'] -eq 1 -and $script:State['Phase'] -ceq 'Icmp') 'The progress table ends complete: probes done = probes planned, hosts detected, last phase'
Assert (($seq -join ',') -ceq ($sorted -join ',') -and $seq[$seq.Count-1] -gt 0) 'Progress only moves forward while the scan runs'
Reset-Fakes
$script:Throw['192.168.1.10:445']=$true;$script:Behavior['192.168.1.11:445']='Open'
$flaky=Invoke-DeployLanDiscovery $lan -ProbeTimeoutMs 15
Assert ($flaky.Outcome -ceq 'Completed' -and @($flaky.Hosts | Where-Object {$_.Address -ceq '192.168.1.11'}).Count -eq 1 -and @($flaky.Hosts | Where-Object {$_.Address -ceq '192.168.1.10'}).Count -eq 0) 'A probe that fails to start is recorded as no answer and the scan goes on'

# ---- AC09: no credentials, no excluded side effects ----
$script:State=$null;Reset-Fakes
$script:Behavior['192.168.1.2:445']='Open';$script:Behavior['192.168.1.2:9100']='Open'
$tinyEntry=[pscustomobject]@{Name='Tiny';Address='192.168.1.1';PrefixLength=30}
$tmp=Join-Path ([IO.Path]::GetTempPath()) ('lan-discovery-test-'+[guid]::NewGuid().ToString('N'));New-Item -ItemType Directory -Path $tmp|Out-Null
try{
    $logFile=Join-Path $tmp 'LanDiscovery.jsonl'
    $job=Start-DeployLanDiscoveryRun $tinyEntry @('192.168.1.1') ([hashtable]::Synchronized(@{})) ([Threading.CancellationToken]::None) $logFile
    $log=[IO.File]::ReadAllText($logFile)
    Assert ($job.Kind -ceq 'Success' -and $job.Result.HostsDetected -eq 1 -and $job.Message -match '1 địa chỉ có phản hồi' -and $job.Result.ProbeTimeoutMs -eq 500) 'The worker entry point scans and returns a summary'
    Assert ($log -match 'discovery-request' -and $log -match 'discovery-result' -and $log -match '192\.168\.1\.2' -and $log -match 'SMB' -and $log -match 'PrinterRaw' -and @($log -split "`r`n" | Where-Object {$_} | ForEach-Object {$_ | ConvertFrom-Json}).Count -eq 2) 'The log records the request and the result as JSON lines'
    Assert ($log -notmatch '(?i)password|credential|secret|token|\.invalid') 'The log holds no credential or password field'
    Reset-Fakes
    $skipLog=Join-Path $tmp 'Skipped.jsonl'
    $skipped=Start-DeployLanDiscoveryRun ([pscustomobject]@{Name='Big';Address='10.0.0.5';PrefixLength=16}) @('10.0.0.5') ([hashtable]::Synchronized(@{})) ([Threading.CancellationToken]::None) $skipLog
    Assert ($skipped.Kind -ceq 'Attention' -and $null -eq $skipped.Result -and $skipped.Message -match 'bỏ qua toàn bộ' -and $script:Started.Count -eq 0 -and [IO.File]::ReadAllText($skipLog) -match '"Allowed":false' -and [IO.File]::ReadAllText($skipLog) -match 'TooLarge') 'An over-cap interface through the worker entry point: explained, logged, zero probes'
    $badLog=Join-Path $tmp 'Bad.jsonl'
    $bad=Start-DeployLanDiscoveryRun ([pscustomobject]@{Name='Broken';Address='not-an-ip';PrefixLength=24}) @() ([hashtable]::Synchronized(@{})) ([Threading.CancellationToken]::None) $badLog
    Assert ($bad.Kind -ceq 'Error' -and $bad.Message -match 'không hợp lệ' -and $script:Started.Count -eq 0) 'A broken entry is an error message, never a scan'
}finally{Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue}
$sources=@('LanDiscovery.Core.ps1','LanDiscovery.UI.ps1','LanDiscoveryWindow.xml') | ForEach-Object {[IO.File]::ReadAllText((Join-Path $PSScriptRoot $_))}
$text=(($sources -join "`n") -split "`n" | Where-Object {$_ -notmatch '^\s*#'}) -join "`n"
foreach($forbidden in 'SecureString','Credential','Password','SmbMapping','New-PSDrive','net use','Add-Printer','Remove-Printer','Add-PrinterPort','Set-NetFirewall','New-NetFirewall','NetFirewall','NetConnectionProfile','Set-ItemProperty','New-ItemProperty','Registry','Set-Service','Start-Service','Stop-Service','New-NetRoute','route add','Resolve-DnsName','GetHostEntry','GetHostAddresses','Invoke-WebRequest','Invoke-RestMethod','Start-Process','Get-NetNeighbor'){
    Assert ($text -notmatch [regex]::Escape($forbidden)) "B01 code does not use '$forbidden'"
}
Assert ($text -notmatch 'Request-DeployWorkCancel|BeginStop|Start-DeployWork.*Cancel' -and $text -match 'CancellationToken') 'Cancellation is the scan''s own token; the shared worker cancellation is not used'
Write-Host "PASS: $checks LAN discovery assertions; real loopback sockets, subnet maths, 256-address cap and skip, interfaces, SMB / printer indicators, ICMP independence, 500 ms / 16 probes / 45 s bounds, cancellation, progress and no credential or excluded side effect."
