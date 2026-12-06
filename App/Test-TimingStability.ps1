# Negative-path tests of App\Invoke-TimingStability.ps1 (Issue #56 / PR #58 findings F58-01..F58-03).
# The repeat runner is the evidence tool for the timing tests, so it must never report PASS when a suite failed:
#  F58-01  a suite that fails, exits nonzero or prints no valid 'PASS: n' line makes the batch exit nonzero (the child exit code is read from the process object)
#  F58-02  invalid Runs / LoadWorkers / Tag / suite names / suite directory are rejected before anything runs and cannot escape _verification-output or App
#  F58-03  a load worker that cannot start fails the batch, runs no suite and leaves no worker behind
# Fixture suites live in a temp folder; nothing in the repository is touched except the runner's own output under _verification-output\selftest-*, removed at the end.
$ErrorActionPreference='Stop'
$checks=0
function Assert($c,$m){if(-not $c){throw "FAIL: $m"};$script:checks++}
$root=Split-Path -Parent $PSScriptRoot
$runner=Join-Path $PSScriptRoot 'Invoke-TimingStability.ps1'
Assert (Test-Path -LiteralPath $runner) 'The runner exists'
$psExe=Join-Path $PSHOME 'powershell.exe'
$id=[guid]::NewGuid().ToString('N').Substring(0,8)
$fixtures=Join-Path ([IO.Path]::GetTempPath()) ("tm-timing-selftest-$id")
$outBase=Join-Path $root '_verification-output'
$script:caseNo=0
function Get-LoadWorkerCount {
    try{@(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction Stop | Where-Object {$_.CommandLine -like '*AddMinutes(30)*'}).Count}catch{-1}
}
# Runs the runner in its own process and returns the real exit code, its console output and the tag used.
function Invoke-Runner([string[]]$RunnerArgs){
    $script:caseNo++
    $tag="selftest-$id-$($script:caseNo)"
    $psi=New-Object Diagnostics.ProcessStartInfo
    $psi.FileName=$psExe
    $quoted=($RunnerArgs | ForEach-Object {if($_ -match '\s|"'){'"'+($_ -replace '"','\"')+'"'}else{$_}}) -join ' '
    $psi.Arguments='-NoProfile -ExecutionPolicy Bypass -File "'+$runner+'" -Tag '+$tag+' '+$quoted
    $psi.UseShellExecute=$false;$psi.CreateNoWindow=$true;$psi.RedirectStandardOutput=$true;$psi.RedirectStandardError=$true
    $p=[Diagnostics.Process]::Start($psi)
    $o=$p.StandardOutput.ReadToEndAsync();$e=$p.StandardError.ReadToEndAsync()
    if(-not $p.WaitForExit(240000)){try{$p.Kill()}catch{};throw 'FAIL: the runner under test did not finish within 240 s'}
    [void]$o.Wait(10000);[void]$e.Wait(10000)
    $json=$null
    $dir=Join-Path $outBase $tag
    if(Test-Path -LiteralPath $dir){
        $f=Get-ChildItem -LiteralPath $dir -Filter 'timing-*.json' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
        if($f){$json=[IO.File]::ReadAllText($f.FullName).TrimStart([char]0xFEFF) | ConvertFrom-Json}
    }
    $log=''
    if(Test-Path -LiteralPath $dir){$lf=Get-ChildItem -LiteralPath $dir -Filter 'timing-*.log' -ErrorAction SilentlyContinue | Select-Object -Last 1;if($lf){$log=[IO.File]::ReadAllText($lf.FullName)}}
    [pscustomobject]@{ExitCode=$p.ExitCode;Output=([string]$o.Result+[string]$e.Result);Json=$json;Log=$log;Tag=$tag;Dir=$dir}
}
try{
    New-Item -ItemType Directory -Force -Path $fixtures | Out-Null
    $enc=New-Object Text.UTF8Encoding($false)
    [IO.File]::WriteAllText((Join-Path $fixtures 'Test-Pass.ps1'),"Write-Host 'PASS: 3 fixture assertions'`nexit 0`n",$enc)
    [IO.File]::WriteAllText((Join-Path $fixtures 'Test-Fail.ps1'),"`$ErrorActionPreference='Stop'`nthrow 'FAIL: simulated assertion failure'`n",$enc)
    [IO.File]::WriteAllText((Join-Path $fixtures 'Test-Exit7.ps1'),"Write-Host 'no verdict line'`nexit 7`n",$enc)
    [IO.File]::WriteAllText((Join-Path $fixtures 'Test-PassThenExit3.ps1'),"Write-Host 'PASS: 2 looks fine but the process fails'`nexit 3`n",$enc)
    [IO.File]::WriteAllText((Join-Path $fixtures 'Test-NoPass.ps1'),"Write-Host 'finished without a verdict'`nexit 0`n",$enc)
    [IO.File]::WriteAllText((Join-Path $fixtures 'Test-Hang.ps1'),"Start-Sleep -Seconds 120`nWrite-Host 'PASS: 1'`n",$enc)

    # --- F58-01: the verdict comes from the child's real exit code AND a valid PASS line ---
    $r=Invoke-Runner @('-Runs','2','-SuiteDirectory',$fixtures,'-Tests','Test-Pass')
    Assert ($r.ExitCode -eq 0) "A passing suite gives batch exit 0 (got $($r.ExitCode): $($r.Output))"
    Assert ($r.Json -and $r.Json.OverallExit -eq 0 -and @($r.Json.Runs).Count -eq 2 -and @($r.Json.Runs | Where-Object {$_.Assertions -eq 3 -and $_.ExitCode -eq 0 -and -not $_.Failure}).Count -eq 2) 'The positive case records two clean runs with 3 assertions each'

    $r=Invoke-Runner @('-Runs','1','-SuiteDirectory',$fixtures,'-Tests','Test-Fail')
    Assert ($r.ExitCode -ne 0) "A suite that throws FAIL makes the batch exit nonzero (got $($r.ExitCode))"
    Assert ($r.Json -and $r.Json.OverallExit -eq 1 -and $r.Json.Runs[0].ExitCode -ne 0 -and $r.Json.Runs[0].Failure) 'The failing run is recorded with its nonzero exit code and a failure reason'

    $r=Invoke-Runner @('-Runs','1','-SuiteDirectory',$fixtures,'-Tests','Test-Exit7')
    Assert ($r.ExitCode -eq 1 -and $r.Json.Runs[0].ExitCode -eq 7 -and $r.Json.Runs[0].Failure -match 'exit 7') "A suite that exits 7 gives batch exit 1 and the child code 7 is recorded (got $($r.ExitCode))"

    $r=Invoke-Runner @('-Runs','1','-SuiteDirectory',$fixtures,'-Tests','Test-PassThenExit3')
    Assert ($r.ExitCode -eq 1 -and $r.Json.Runs[0].ExitCode -eq 3 -and $r.Json.Runs[0].Failure) 'A PASS line does not rescue a nonzero exit code'

    $r=Invoke-Runner @('-Runs','1','-SuiteDirectory',$fixtures,'-Tests','Test-NoPass')
    Assert ($r.ExitCode -eq 1 -and $r.Json.Runs[0].ExitCode -eq 0 -and $r.Json.Runs[0].Failure -match 'no valid PASS') 'Exit code 0 without a valid PASS line is not a pass'

    $r=Invoke-Runner @('-Runs','1','-SuiteDirectory',$fixtures,'-Tests','Test-Hang','-RunTimeoutSeconds','10')
    Assert ($r.ExitCode -eq 1 -and $r.Json.Runs[0].Failure -match 'timed out') 'A suite that hangs is killed at the timeout and fails the batch'

    # --- F58-02: invalid input is rejected before anything runs ---
    $before=@(Get-ChildItem -LiteralPath $outBase -Directory -ErrorAction SilentlyContinue | ForEach-Object {$_.Name})
    foreach($case in @(
        @{N='Runs 0';A=@('-Runs','0')},
        @{N='Runs 51';A=@('-Runs','51')},
        @{N='LoadWorkers 65';A=@('-Load','Cpu','-LoadWorkers','65')},
        @{N='LoadWorkers -1';A=@('-Load','Cpu','-LoadWorkers','-1')},
        @{N='Load Gpu';A=@('-Load','Gpu')},
        @{N='RunTimeoutSeconds 1';A=@('-RunTimeoutSeconds','1')},
        @{N='suite name with a path';A=@('-Tests','..\Invoke-TimingStability')},
        @{N='suite name that is not Test-*';A=@('-Tests','Invoke-TimingStability')},
        @{N='suite that does not exist';A=@('-Tests','Test-DoesNotExist')},
        @{N='suite directory outside App and temp';A=@('-SuiteDirectory',(Join-Path $env:SystemRoot 'System32'),'-Tests','Test-Pass')}
    )){
        $r=Invoke-Runner $case.A
        Assert ($r.ExitCode -ne 0) "Invalid input is rejected with a nonzero exit: $($case.N) (got $($r.ExitCode))"
        Assert ($null -eq $r.Json -and -not (Test-Path -LiteralPath $r.Dir)) "Rejected before anything ran, no output written: $($case.N)"
    }
    # Tag values are checked by a parameter pattern, so they are tested directly (the helper adds its own safe -Tag first).
    foreach($badTag in '..','..\escape','a\b','a/b','C:\temp\x','x..y','.hidden','a b',('a'*65)){
        $psi=New-Object Diagnostics.ProcessStartInfo
        $psi.FileName=$psExe;$psi.UseShellExecute=$false;$psi.CreateNoWindow=$true;$psi.RedirectStandardOutput=$true;$psi.RedirectStandardError=$true
        $psi.Arguments='-NoProfile -ExecutionPolicy Bypass -File "'+$runner+'" -Runs 1 -SuiteDirectory "'+$fixtures+'" -Tests Test-Pass -Tag "'+$badTag+'"'
        $p=[Diagnostics.Process]::Start($psi);$o=$p.StandardOutput.ReadToEndAsync();$e=$p.StandardError.ReadToEndAsync();[void]$p.WaitForExit(120000);[void]$o.Wait(5000);[void]$e.Wait(5000)
        Assert ($p.ExitCode -ne 0) "Tag '$badTag' is rejected (exit $($p.ExitCode))"
    }
    $after=@(Get-ChildItem -LiteralPath $outBase -Directory -ErrorAction SilentlyContinue | ForEach-Object {$_.Name})
    Assert ((Compare-Object $before $after | Measure-Object).Count -eq 0) 'No output folder was created by any rejected input'
    Assert (-not (Test-Path -LiteralPath (Join-Path $root 'escape'))) 'A Tag cannot create a folder outside _verification-output'

    # --- F58-03: a load worker that cannot start fails the batch, runs nothing and leaves no worker behind ---
    $workersBefore=Get-LoadWorkerCount
    $r=Invoke-Runner @('-Runs','1','-Load','Cpu','-LoadWorkers','3','-SimulateWorkerStartFailure','-SuiteDirectory',$fixtures,'-Tests','Test-Pass')
    Assert ($r.ExitCode -eq 1) "A load worker that cannot start fails the batch (got $($r.ExitCode))"
    Assert ($r.Json -and $r.Json.OverallExit -eq 1 -and @($r.Json.Runs).Count -eq 0) 'No suite ran and the result is not an empty PASS'
    Assert ($r.Log -match 'FAILED TO START') 'The log names the load worker that failed to start'
    Start-Sleep -Milliseconds 500
    $workersAfter=Get-LoadWorkerCount
    Assert ($workersBefore -lt 0 -or $workersAfter -le $workersBefore) "The workers started before the failure were stopped (before $workersBefore, after $workersAfter)"
}finally{
    Get-ChildItem -LiteralPath $outBase -Directory -Filter "selftest-$id-*" -ErrorAction SilentlyContinue | ForEach-Object {Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue}
    Remove-Item -LiteralPath $fixtures -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Host "PASS: $checks timing-runner assertions; failing / nonzero / PASS-less / hanging suites fail the batch, invalid input is rejected, a load-worker start failure fails the batch and leaves no worker"
