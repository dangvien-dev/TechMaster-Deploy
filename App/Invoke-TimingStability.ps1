#requires -Version 5.1
<#
Repeats the timing-sensitive test suites several times, optionally under a controlled CPU load, and records every run so flakiness can be judged from evidence.
READ-ONLY for the machine: it runs the repository's own tests in child processes and writes only under <repo>\_verification-output\<Tag>\.
No Administrator rights needed. Typical duration: about 30-60 s per run per suite.

  -Runs N         number of repetitions per suite (default 5)
  -Load Cpu       start one busy background process per logical core (or -LoadWorkers N) for the whole batch; killed at the end, self-expiring after 30 min
  -Tests          suites in App\ to repeat (default Test-LanDiscovery)
  -Calibrate      first measure this machine's timer behaviour (Task.Delay early firing, Start-Sleep overshoot) so tolerances in the tests can be justified
Exit code: 0 when every run passed, 1 otherwise.
#>
param(
    [int]$Runs=5,
    [ValidateSet('None','Cpu')][string]$Load='None',
    [int]$LoadWorkers=0,
    [string[]]$Tests=@('Test-LanDiscovery'),
    [switch]$Calibrate,
    [string]$Tag='timing-stability'
)
$ErrorActionPreference='Continue'
$root=Split-Path -Parent $PSScriptRoot
if(-not (Test-Path -LiteralPath (Join-Path $root 'App\LanDiscovery.Core.ps1'))){Write-Host "Repository root not found from $PSScriptRoot (App\LanDiscovery.Core.ps1 missing). Stopped." -ForegroundColor Red;exit 2}
$outDir=Join-Path $root ('_verification-output\'+$Tag)
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$logPath=Join-Path $outDir ("timing-$stamp.log")
$jsonPath=Join-Path $outDir ("timing-$stamp.json")
$overall=0
$workers=@()
$summary=New-Object Collections.Generic.List[object]
$calibration=$null
Start-Transcript -Path $logPath | Out-Null
try{
    $sha=''
    try{$sha=(& git -C $root rev-parse HEAD 2>$null | Out-String).Trim()}catch{}
    $dirty=''
    try{$dirty=(& git -C $root status --porcelain 2>$null | Out-String).Trim()}catch{}
    $cores=[Environment]::ProcessorCount
    $isAdmin=([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    "Command: Invoke-TimingStability -Runs $Runs -Load $Load -LoadWorkers $LoadWorkers -Tests $($Tests -join ',') -Calibrate:$($Calibrate.IsPresent)"
    "Machine: $env:COMPUTERNAME  OS: $([Environment]::OSVersion.VersionString)  PowerShell: $($PSVersionTable.PSVersion)  Cores: $cores  Admin: $isAdmin"
    "Repository: $root"
    "SHA: $sha  Dirty: $(if($dirty){'YES'}else{'no'})"
    "Stopwatch frequency: $([Diagnostics.Stopwatch]::Frequency) Hz"
    if($Calibrate){
        "--- Calibration (this machine's timers; used to justify tolerances) ---"
        $delayRows=@()
        foreach($req in 5,10,20,25,40,50){
            $early=@();$over=@()
            for($i=0;$i -lt 25;$i++){
                $sw=[Diagnostics.Stopwatch]::StartNew();[void][Threading.Tasks.Task]::Delay($req).Wait();$ms=$sw.Elapsed.TotalMilliseconds
                $early+=($req-$ms);$over+=($ms-$req)
            }
            $row=[pscustomobject]@{RequestedMs=$req;MaxEarlyMs=[math]::Round(($early|Measure-Object -Maximum).Maximum,2);MaxLateMs=[math]::Round(($over|Measure-Object -Maximum).Maximum,2)}
            $delayRows+=$row
            "Task.Delay($req ms) x25: max early $($row.MaxEarlyMs) ms, max late $($row.MaxLateMs) ms"
        }
        $sleepOver=@()
        for($i=0;$i -lt 25;$i++){$sw=[Diagnostics.Stopwatch]::StartNew();Start-Sleep -Milliseconds 10;$sleepOver+=($sw.Elapsed.TotalMilliseconds-10)}
        $sm=$sleepOver|Measure-Object -Minimum -Maximum -Average
        "Start-Sleep 10 ms x25: overshoot min $([math]::Round($sm.Minimum,2)) avg $([math]::Round($sm.Average,2)) max $([math]::Round($sm.Maximum,2)) ms"
        $calibration=[pscustomobject]@{Delay=$delayRows;SleepOvershootMinMs=[math]::Round($sm.Minimum,2);SleepOvershootMaxMs=[math]::Round($sm.Maximum,2)}
    }
    if($Load -eq 'Cpu'){
        $n=if($LoadWorkers -gt 0){$LoadWorkers}else{$cores}
        "Starting $n CPU load worker(s) (one busy loop each; self-expiring after 30 min)"
        for($i=0;$i -lt $n;$i++){
            $workers+=Start-Process -FilePath powershell.exe -WindowStyle Hidden -PassThru -ArgumentList '-NoProfile','-Command','$e=(Get-Date).AddMinutes(30);while((Get-Date) -lt $e){}'
        }
        Start-Sleep -Seconds 2
    }else{"Load: none"}
    foreach($test in $Tests){
        $script=Join-Path $root "App\$test.ps1"
        if(-not (Test-Path -LiteralPath $script)){"Missing suite $script";$overall=1;continue}
        for($run=1;$run -le $Runs;$run++){
            $sw=[Diagnostics.Stopwatch]::StartNew()
            $text=& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script 2>&1 | Out-String
            $code=$LASTEXITCODE;$sec=[math]::Round($sw.Elapsed.TotalSeconds,1)
            $flat=($text -replace "\r?\n",'')
            $pass=$null;$fail=$null
            if($text -match '(?m)^PASS: (\d+)'){$pass=[int]$Matches[1]}
            if($code -ne 0){
                $fail=if($flat -match 'FAIL: (.{0,700})'){($Matches[1] -split '(?:NativeCommandError|At [A-Za-z]:\\)')[0]}else{'exit '+$code+' without a FAIL line'}
                $overall=1
            }
            $summary.Add([pscustomobject]@{Suite=$test;Run=$run;ExitCode=$code;Seconds=$sec;Assertions=$pass;Load=$Load;Failure=$fail})
            "run $run/$Runs $test : exit $code in $sec s" + $(if($pass){" PASS $pass"}else{''}) + $(if($fail){" FAIL: $fail"}else{''})
        }
    }
}finally{
    foreach($w in $workers){try{if(-not $w.HasExited){$w.Kill()}}catch{}}
    $failed=@($summary | Where-Object {$_.ExitCode -ne 0}).Count
    "--- Result: $($summary.Count) run(s), $failed failed; overall exit $overall ---"
    try{
        [pscustomobject]@{Sha=$sha;Machine=$env:COMPUTERNAME;PowerShell=[string]$PSVersionTable.PSVersion;Cores=$cores;Load=$Load;Runs=$summary.ToArray();Calibration=$calibration} | ConvertTo-Json -Depth 6 | Set-Content -Path $jsonPath -Encoding UTF8
    }catch{"Could not write $jsonPath : $_"}
    "Log:  $logPath"
    "JSON: $jsonPath"
    Stop-Transcript | Out-Null
    try{
        $clip=@("SHA $sha  load $Load  cores $cores  $($summary.Count) run(s), $failed failed","Log: $logPath") + @($summary | ForEach-Object {"$($_.Suite) run $($_.Run): exit $($_.ExitCode) $($_.Seconds)s"+$(if($_.Failure){' FAIL: '+$_.Failure}else{''})})
        Set-Clipboard -Value ($clip -join "`n")
    }catch{}
}
exit $overall
