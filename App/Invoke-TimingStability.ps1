#requires -Version 5.1
<#
Repeats the timing-sensitive test suites several times, optionally under a controlled CPU load, and records every run so flakiness can be judged from evidence.
READ-ONLY for the machine: it runs the repository's own tests in child processes and writes only under <repo>\_verification-output\<Tag>\.
No Administrator rights needed. Typical duration: about 30-60 s per run per suite.

  -Runs N         repetitions per suite, 1-50 (default 5)
  -Load Cpu       start busy background processes for the whole batch (one per logical core, or -LoadWorkers N, at most 64); killed at the end, self-expiring after 30 min
  -Tests          suite names in App\ (pattern Test-*), default Test-LanDiscovery
  -Calibrate      first measure this machine's timer behaviour (Task.Delay early firing, Start-Sleep overshoot) so tolerances in the tests can be justified
  -Tag            one safe folder name for the output (letters, digits, . _ -), default timing-stability
A run counts as PASS only when the child process exit code is 0 (captured from the process object itself) AND its output contains a 'PASS: <n>' line.
Exit code: 0 when every run passed, 1 otherwise (also when no run happened or a load worker could not be started), 2 on invalid input.
-SuiteDirectory and -SimulateWorkerStartFailure exist for App\Test-TimingStability.ps1 (the harness's own negative tests); -SuiteDirectory is restricted to App\ or the temp folder.
#>
param(
    [ValidateRange(1,50)][int]$Runs=5,
    [ValidateSet('None','Cpu')][string]$Load='None',
    [ValidateRange(0,64)][int]$LoadWorkers=0,
    [string[]]$Tests=@('Test-LanDiscovery'),
    [switch]$Calibrate,
    [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$')][string]$Tag='timing-stability',
    [string]$SuiteDirectory='',
    [switch]$SimulateWorkerStartFailure,
    [ValidateRange(10,3600)][int]$RunTimeoutSeconds=900
)
$ErrorActionPreference='Continue'
function Stop-Invalid([string]$Message){Write-Host "Invalid input: $Message" -ForegroundColor Red;exit 2}
$root=Split-Path -Parent $PSScriptRoot
$appDir=Join-Path $root 'App'
if(-not (Test-Path -LiteralPath (Join-Path $appDir 'LanDiscovery.Core.ps1'))){Write-Host "Repository root not found from $PSScriptRoot (App\LanDiscovery.Core.ps1 missing). Stopped." -ForegroundColor Red;exit 2}
if($Tag -match '\.\.'){Stop-Invalid "Tag '$Tag' must not contain '..'"}
$outRoot=[IO.Path]::GetFullPath((Join-Path $root '_verification-output'))
$outDir=[IO.Path]::GetFullPath((Join-Path $outRoot $Tag))
if(-not $outDir.StartsWith($outRoot+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){Stop-Invalid "Output folder '$outDir' is outside '$outRoot'"}
$suiteDir=[IO.Path]::GetFullPath($appDir).TrimEnd('\')
if($SuiteDirectory){
    $full=[IO.Path]::GetFullPath($SuiteDirectory).TrimEnd('\')
    $tempRoot=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')
    if(-not ($full -ieq $suiteDir -or $full.StartsWith($tempRoot+'\',[StringComparison]::OrdinalIgnoreCase))){Stop-Invalid "SuiteDirectory must be the App folder or a folder under the temp directory"}
    if(-not (Test-Path -LiteralPath $full -PathType Container)){Stop-Invalid "SuiteDirectory '$full' does not exist"}
    $suiteDir=$full
}
$suiteScripts=@()
foreach($name in @($Tests)){
    if($name -notmatch '^Test-[A-Za-z0-9-]+$'){Stop-Invalid "Suite name '$name' is not a plain 'Test-<name>'"}
    $path=[IO.Path]::GetFullPath((Join-Path $suiteDir ($name+'.ps1')))
    if(-not ((Split-Path -Parent $path) -ieq $suiteDir)){Stop-Invalid "Suite '$name' resolves outside '$suiteDir'"}
    if(-not (Test-Path -LiteralPath $path -PathType Leaf)){Stop-Invalid "Suite script '$path' does not exist"}
    $suiteScripts+=[pscustomobject]@{Name=$name;Path=$path}
}
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$psExe=Join-Path $PSHOME 'powershell.exe'
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$logPath=Join-Path $outDir ("timing-$stamp.log")
$jsonPath=Join-Path $outDir ("timing-$stamp.json")
$overall=0
$workers=New-Object Collections.Generic.List[object]
$summary=New-Object Collections.Generic.List[object]
$calibration=$null
$sha='';$cores=[Environment]::ProcessorCount

# Runs one suite in a child process; the exit code is read from the process object itself, not from a pipeline.
function Invoke-SuiteProcess([string]$Script,[int]$TimeoutSeconds) {
    $psi=New-Object Diagnostics.ProcessStartInfo
    $psi.FileName=$psExe
    $psi.Arguments='-NoProfile -ExecutionPolicy Bypass -File "'+$Script+'"'
    $psi.UseShellExecute=$false;$psi.CreateNoWindow=$true
    $psi.RedirectStandardOutput=$true;$psi.RedirectStandardError=$true
    $proc=[Diagnostics.Process]::Start($psi)
    $outTask=$proc.StandardOutput.ReadToEndAsync();$errTask=$proc.StandardError.ReadToEndAsync()
    $timedOut=$false
    if(-not $proc.WaitForExit($TimeoutSeconds*1000)){$timedOut=$true;try{$proc.Kill()}catch{};[void]$proc.WaitForExit(10000)}
    [void]$outTask.Wait(10000);[void]$errTask.Wait(10000)
    $code=if($timedOut){-1}else{$proc.ExitCode}
    [pscustomobject]@{ExitCode=$code;Output=([string]$outTask.Result+"`n"+[string]$errTask.Result);TimedOut=$timedOut}
}

Start-Transcript -Path $logPath | Out-Null
try{
    try{$sha=(& git -C $root rev-parse HEAD 2>$null | Out-String).Trim()}catch{}
    $dirty='';try{$dirty=(& git -C $root status --porcelain 2>$null | Out-String).Trim()}catch{}
    $isAdmin=([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    "Command: Invoke-TimingStability -Runs $Runs -Load $Load -LoadWorkers $LoadWorkers -Tests $(($suiteScripts|ForEach-Object {$_.Name}) -join ',') -Calibrate:$($Calibrate.IsPresent) -Tag $Tag"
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
    $canRun=$true
    if($Load -eq 'Cpu'){
        $n=if($LoadWorkers -gt 0){$LoadWorkers}else{[math]::Min($cores,64)}
        "Starting $n CPU load worker(s) (one busy loop each; self-expiring after 30 min)"
        for($i=0;$i -lt $n;$i++){
            try{
                if($SimulateWorkerStartFailure -and $i -eq 1){throw 'simulated worker start failure'}
                $p=Start-Process -FilePath $psExe -WindowStyle Hidden -PassThru -ErrorAction Stop -ArgumentList '-NoProfile','-Command','$e=(Get-Date).AddMinutes(30);while((Get-Date) -lt $e){}'
                $workers.Add($p)
            }catch{
                "LOAD WORKER $($i+1) of $n FAILED TO START: $($_.Exception.Message). The batch is a failure; no suite will run without the requested load."
                $overall=1;$canRun=$false;break
            }
        }
        if($canRun){Start-Sleep -Seconds 2;$alive=@($workers | Where-Object {-not $_.HasExited}).Count;if($alive -ne $n){"Only $alive of $n load workers are running; the batch is a failure.";$overall=1;$canRun=$false}}
    }else{"Load: none"}
    if($canRun){
        foreach($suite in $suiteScripts){
            for($run=1;$run -le $Runs;$run++){
                $sw=[Diagnostics.Stopwatch]::StartNew()
                $r=Invoke-SuiteProcess $suite.Path $RunTimeoutSeconds
                $sec=[math]::Round($sw.Elapsed.TotalSeconds,1)
                $pass=$null;$fail=$null
                if($r.Output -match '(?m)^PASS: (\d+)'){$pass=[int]$Matches[1]}
                if($r.TimedOut){$fail="timed out after $RunTimeoutSeconds s"}
                elseif($r.ExitCode -ne 0){
                    $line=@($r.Output -split "`r?`n" | Where-Object {$_ -match '^FAIL: '} | Select-Object -First 1)
                    $fail=if($line.Count -gt 0){([string]$line[0]).Trim()}else{'exit '+$r.ExitCode+' without a FAIL line'}
                }elseif($null -eq $pass){$fail='exit 0 but no valid PASS line in the output'}
                if($fail){$overall=1}
                $summary.Add([pscustomobject]@{Suite=$suite.Name;Run=$run;ExitCode=$r.ExitCode;Seconds=$sec;Assertions=$pass;Load=$Load;Failure=$fail})
                "run $run/$Runs $($suite.Name) : exit $($r.ExitCode) in $sec s" + $(if(-not $fail -and $pass){" PASS $pass"}else{''}) + $(if($fail){" FAIL: $fail"}else{''})
            }
        }
        if($summary.Count -eq 0){"No run was executed; the batch is a failure.";$overall=1}
    }
}finally{
    foreach($w in $workers){try{if(-not $w.HasExited){$w.Kill()}}catch{}}
    $failed=@($summary | Where-Object {$_.Failure}).Count
    "--- Result: $($summary.Count) run(s), $failed failed; overall exit $overall ---"
    try{
        [pscustomobject]@{Sha=$sha;Machine=$env:COMPUTERNAME;PowerShell=[string]$PSVersionTable.PSVersion;Cores=$cores;Load=$Load;OverallExit=$overall;Runs=$summary.ToArray();Calibration=$calibration} | ConvertTo-Json -Depth 6 | Set-Content -Path $jsonPath -Encoding UTF8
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
