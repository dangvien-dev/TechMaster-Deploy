# RV03-G03 runner. Usage (Windows PowerShell 5.1):
#   powershell -NoProfile -ExecutionPolicy Bypass -File _architect\LAN-01-RV03-G03\Run-G03.ps1
# Spawns one -STA process per scenario/iteration with a hard timeout, applies the pre-registered oracle
# from TEST-PLAN.md to the raw event logs and writes Evidence\run-<utc>\.
param([int]$Iterations=3,[int]$TimeoutSeconds=60)
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
if($PSVersionTable.PSVersion.Major -ne 5 -or $PSVersionTable.PSEdition -ne 'Desktop'){throw 'RV03-G03 requires Windows PowerShell 5.1.'}
$baselineCommit='6e4e0f4a8d6bf1ee3b6ba9de62a39c344f64f5a7'
$root=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$harness=Join-Path $PSScriptRoot 'Harness-G03.ps1'
$stamp=[DateTime]::UtcNow.ToString('yyyyMMddTHHmmssZ')
$out=Join-Path $PSScriptRoot ('Evidence\run-'+$stamp)
$null=New-Item -ItemType Directory -Path $out -Force
$utf8=New-Object Text.UTF8Encoding($false)
function Write-Text([string]$Name,[string]$Text){[IO.File]::WriteAllText((Join-Path $out $Name),($Text.Replace("`r`n","`n").TrimEnd("`n")+"`n"),$utf8)}
function Get-Sha([string]$Path){(Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
function Get-TextSha([string]$Text){[BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($Text))).Replace('-','').ToLowerInvariant()}
function Get-SystemState {
    $spooler=Get-CimInstance Win32_Service -Filter "Name='Spooler'"
    $printers=@(Get-CimInstance Win32_Printer | Sort-Object Name | ForEach-Object {$_.Name+'|'+$_.PortName+'|'+$_.Default})
    [ordered]@{utc=[DateTime]::UtcNow.ToString('o');spoolerState=[string]$spooler.State;spoolerProcessId=[int]$spooler.ProcessId;printerCount=$printers.Count;printerListSha256=(Get-TextSha ($printers -join "`n"))}
}

# ---------- baseline and environment ----------
$head=(& git -C $root rev-parse HEAD)
$tested='App/Defaults.UI.ps1','App/Wpf.Runtime.ps1','App/Defaults.Core.ps1','App/Windows.Tools.ps1','App/DefaultsWindow.xml','App/ConfirmWindow.xml','App/DesktopIdentity.cs','App/TechMaster-Deploy.ps1'
$files=@(foreach($path in $tested){
    $blob=(& git -C $root rev-parse ($baselineCommit+':'+$path))
    $disk=(& git -C $root hash-object --no-filters (Join-Path $root $path))
    [ordered]@{path=$path;sha256=(Get-Sha (Join-Path $root $path));baselineBlob=$blob;diskBlob=$disk;matchesBaseline=($blob -ceq $disk)}
})
if(@($files | Where-Object {-not $_.matchesBaseline}).Count){throw 'Tested files differ from the baseline.'}
$os=Get-CimInstance Win32_OperatingSystem
$cv=Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
Add-Type -AssemblyName WindowsBase,PresentationFramework
$fireTick=[Windows.Threading.DispatcherTimer].GetMethod('FireTick',[Reflection.BindingFlags]'Instance,NonPublic').GetMethodBody()
$environment=[ordered]@{
    runStartedLocal=[DateTimeOffset]::Now.ToString('o');runStartedUtc=[DateTime]::UtcNow.ToString('o')
    windowsCaption=[string]$os.Caption;windowsVersion=[string]$os.Version;displayVersion=[string]$cv.DisplayVersion;build=[string]$cv.CurrentBuild+'.'+$cv.UBR
    psVersion=[string]$PSVersionTable.PSVersion;psEdition=[string]$PSVersionTable.PSEdition;clrVersion=[string]$PSVersionTable.CLRVersion
    processArchitecture=[string]$env:PROCESSOR_ARCHITECTURE;is64BitProcess=[Environment]::Is64BitProcess;is64BitOs=[Environment]::Is64BitOperatingSystem
    elevated=([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    userInteractive=[Environment]::UserInteractive
    windowsBaseFileVersion=[Diagnostics.FileVersionInfo]::GetVersionInfo([Windows.Threading.DispatcherTimer].Assembly.Location).FileVersion
    dispatcherTimerFireTick=[ordered]@{ilBytes=[BitConverter]::ToString($fireTick.GetILAsByteArray());exceptionHandlingClauses=$fireTick.ExceptionHandlingClauses.Count}
    baselineCommit=$baselineCommit;headCommit=$head;branch=(& git -C $root rev-parse --abbrev-ref HEAD)
    gitStatusOutsideEvidence=@(& git -C $root status --porcelain -- . ':(exclude)_architect/LAN-01-RV03-G03')
    testedFiles=$files
    harness=@(foreach($name in 'Harness-G03.ps1','Run-G03.ps1','Probe-EndInvokeIndicator.ps1','TEST-PLAN.md'){[ordered]@{path='_architect/LAN-01-RV03-G03/'+$name;sha256=(Get-Sha (Join-Path $PSScriptRoot $name))}})
    iterations=$Iterations;timeoutSeconds=$TimeoutSeconds
}
Write-Text 'environment.json' (ConvertTo-Json $environment -Depth 6)
$systemBefore=Get-SystemState

# ---------- run ----------
$powershell=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$calibration=@(& $powershell -NoProfile -NonInteractive -File (Join-Path $PSScriptRoot 'Probe-EndInvokeIndicator.ps1'))
Write-Text 'endinvoke-calibration.txt' ($calibration -join "`n")
$scenarios='Control','ThrowPersistent','DotNetPersistent','ThrowTransient','DataFault','ThrowBare'
$runs=New-Object Collections.ArrayList
foreach($scenario in $scenarios){
    foreach($i in 1..$Iterations){
        $name=$scenario+'-r'+$i
        $events=Join-Path $out ($name+'.events.jsonl')
        $arguments='-NoLogo -NoProfile -NonInteractive -STA -File "{0}" -Scenario {1} -RepoRoot "{2}" -EventLog "{3}"' -f $harness,$scenario,$root,$events
        $started=[DateTime]::UtcNow.ToString('o')
        $process=Start-Process $powershell -ArgumentList $arguments -PassThru -WindowStyle Hidden -RedirectStandardOutput (Join-Path $out ($name+'.stdout.txt')) -RedirectStandardError (Join-Path $out ($name+'.stderr.txt'))
        $null=$process.Handle
        $timedOut=-not $process.WaitForExit($TimeoutSeconds*1000)
        if($timedOut){$process.Kill();$process.WaitForExit()}
        [void]$runs.Add([ordered]@{name=$name;scenario=$scenario;startedUtc=$started;processId=$process.Id;exitCode=$process.ExitCode;timedOut=$timedOut})
        Write-Host ('{0}: exit={1} timedOut={2}' -f $name,$process.ExitCode,$timedOut)
    }
}
$systemAfter=Get-SystemState
$unchanged=($systemBefore.spoolerState -ceq $systemAfter.spoolerState -and $systemBefore.spoolerProcessId -eq $systemAfter.spoolerProcessId -and $systemBefore.printerListSha256 -ceq $systemAfter.printerListSha256)
Write-Text 'system-state.json' (ConvertTo-Json ([ordered]@{before=$systemBefore;after=$systemAfter;unchanged=$unchanged}) -Depth 4)

# ---------- oracle (TEST-PLAN.md) ----------
$results=New-Object Collections.ArrayList
$timeline=New-Object Collections.ArrayList
[void]$timeline.Add("run`tms`tevent`tdetail")
foreach($run in $runs){
    $path=Join-Path $out ($run.name+'.events.jsonl')
    $events=@(if(Test-Path -LiteralPath $path){Get-Content -LiteralPath $path -Encoding UTF8 | ForEach-Object {ConvertFrom-Json $_}})
    foreach($e in $events){
        $detail=switch($e.event){
            'tick-begin' {'n='+$e.n+' job='+$e.jobPresent+' asyncCompleted='+$e.asyncCompleted+' eap='+$e.errorActionPreference}
            'tick-end' {'n='+$e.n+' timerEnabled='+$e.timerEnabled}
            'progress-update-call' {'callerLine='+$e.callerLine+' inject='+$e.inject}
            'dispatcher-unhandled' {[string]@($e.exceptionChain)[-1]}
            'start-work-intercepted' {$e.action}
            'receive-enter' {$e.action+' asyncCompleted='+$e.job.asyncCompleted}
            'receive-exit' {$e.action+' pipelineDisposed='+$e.job.pipelineDisposed+' runspace='+$e.job.runspaceState}
            'closing' {'cancel='+$e.cancel+' job='+$e.jobPresent}
            'snapshot' {$e.label+' job='+$e.view.jobPresent+' timerEnabled='+$e.timer.isEnabled+' operationPending='+$e.timer.operationPending}
            'close-result' {$e.label+' closed='+$e.closedRaised+' visible='+$e.isVisible}
            default {''}
        }
        [void]$timeline.Add(($run.name,$e.ms,$e.event,($detail -replace "[`t`r`n]",' ')) -join "`t")
    }
    $facts=@($events | Where-Object event -eq 'verdict-facts')[0]
    $window=@($events | Where-Object event -eq 'observation-window')[0]
    $exceptions=@($events | Where-Object event -eq 'dispatcher-unhandled')
    $closing=@($events | Where-Object event -eq 'closing')
    $valid=($facts -and -not $run.timedOut -and $run.exitCode -eq 0 -and -not @($events | Where-Object event -eq 'harness-error').Count)
    $result=[ordered]@{run=$run.name;scenario=$run.scenario;valid=[bool]$valid;exitCode=$run.exitCode;timedOut=$run.timedOut}
    if($valid){
        $workerDone=[bool]$facts.job.asyncCompleted
        $released=($facts.cleanupReceiveCount -eq 1 -and $facts.job.pipelineDisposed -and $facts.job.runspaceState -eq 'Closed' -and $facts.job.endInvokeObserved)
        $result.cleanupReceiveCount=$facts.cleanupReceiveCount
        $result.exceptions=$facts.exceptions
        $result.errorDialogs=$facts.errorDialogs
        $result.workerCompleted=$workerDone
        $result.jobPresent=$facts.jobPresent
        $result.timerEnabled=$facts.timer.isEnabled
        $result.timerOperationPending=$facts.timer.operationPending
        $result.pipelineDisposed=$facts.job.pipelineDisposed
        $result.endInvokeObserved=$facts.job.endInvokeObserved
        $result.runspaceState=$facts.job.runspaceState
        $result.closedRaised=$facts.closedRaised
        $result.windowVisible=$facts.isVisible
        $result.closingCancelValues=@($closing | ForEach-Object cancel)
        if($run.scenario -eq 'Control'){
            $ok=($facts.tickBeginsForCleanup -ge 1 -and $workerDone -and -not $facts.timer.isEnabled -and -not $facts.jobPresent -and $released -and $facts.closedRaised -and $closing.Count -ge 1 -and -not [bool]$closing[0].cancel -and $facts.exceptions -eq 0)
            $result.'TC-G03-06'=if($ok){'PASS'}else{'FAIL'}
        }else{
            $stack=if($exceptions.Count){[string]$exceptions[0].scriptStackTrace}else{''}
            $escaped=($exceptions.Count -ge 1 -and $stack -match 'Defaults\.UI\.ps1: line 150\b')
            $stopSkipped=($facts.timer.isEnabled -and $facts.jobPresent)
            $furtherTicks=[int]$window.furtherTickBegins+[int]$window.furtherProductionTickUpdates+[int]$window.furtherExceptions
            $result.furtherTickBegins=$window.furtherTickBegins
            $result.furtherTickUpdateCalls=$window.furtherProductionTickUpdates
            $result.furtherExceptions=$window.furtherExceptions
            $result.canaryTicksInWindow=$window.canaryTicks
            $result.H2=if($escaped){'CONFIRMED'}elseif($facts.exceptions -eq 0){'REFUTED'}else{'UNVERIFIED'}
            $result.H3=if($stopSkipped){'CONFIRMED'}elseif(-not $facts.timer.isEnabled){'REFUTED'}else{'UNVERIFIED'}
            $result.H4=if($facts.jobPresent -and $workerDone){'CONFIRMED'}elseif(-not $facts.jobPresent){'REFUTED'}else{'UNVERIFIED'}
            $result.H5=if($furtherTicks -gt 0){'CONFIRMED'}elseif($window.canaryTicks -ge 10){'REFUTED'}else{'UNVERIFIED'}
            $result.H6=if($closing.Count -and [bool]$closing[0].cancel -and -not $facts.closedRaised -and $facts.isVisible){'CONFIRMED'}elseif($facts.closedRaised){'REFUTED'}else{'UNVERIFIED'}
            $result.H7=if($facts.cleanupReceiveCount -eq 0 -and $workerDone -and -not $facts.job.pipelineDisposed -and -not $facts.job.endInvokeObserved -and $facts.job.runspaceState -eq 'Opened'){'CONFIRMED'}elseif($released){'REFUTED'}else{'UNVERIFIED'}
            $result.'TC-G03-01'=if($escaped -and $stopSkipped){'FAIL'}elseif($released){'PASS'}else{'UNVERIFIED'}
            # Pass only when the job is still serviced without endless errors, or the timer is stopped with the job finished.
            $result.'TC-G03-02'=if($released){'PASS'}elseif($facts.jobPresent -and ($furtherTicks -eq 0 -or $window.furtherExceptions -gt 1)){'FAIL'}else{'UNVERIFIED'}
            $result.'TC-G03-03'=if($workerDone -and $facts.jobPresent){'FAIL'}elseif(-not $facts.jobPresent){'PASS'}else{'UNVERIFIED'}
            $result.'TC-G03-04'=if($facts.closedRaised){'PASS'}elseif($workerDone -and $facts.isVisible){'FAIL'}else{'UNVERIFIED'}
            $result.'TC-G03-05'=if($released){'PASS'}elseif($workerDone -and $facts.cleanupReceiveCount -eq 0){'FAIL'}else{'UNVERIFIED'}
            $probe=@($events | Where-Object event -eq 'probe-stop-start')[0]
            $startOnly=@($events | Where-Object event -eq 'probe-start-only')[0]
            if($probe){$result.probe=[ordered]@{startOnlyReceives=$startOnly.furtherReceives;startOnlyJobPresent=$startOnly.jobPresent;stopStartReceives=$probe.furtherReceives;stopStartJobPresent=$probe.jobPresent;runspaceStateAfter=$probe.job.runspaceState}}
        }
    }
    [void]$results.Add($result)
}
Write-Text 'runs.json' (ConvertTo-Json @($runs) -Depth 4)
Write-Text 'summary.json' (ConvertTo-Json ([ordered]@{systemStateUnchanged=$unchanged;results=@($results)}) -Depth 6)
Write-Text 'timeline.tsv' ($timeline -join "`n")
$sums=@(Get-ChildItem -LiteralPath $out -File | Where-Object Name -ne 'SHA256SUMS.txt' | Sort-Object Name | ForEach-Object {(Get-Sha $_.FullName)+'  '+$_.Name})
Write-Text 'SHA256SUMS.txt' ($sums -join "`n")
Write-Host ('Evidence: '+$out)
Write-Host ('System state unchanged: '+$unchanged)
$invalid=@($results | Where-Object {-not $_.valid})
if($invalid.Count -or -not $unchanged){Write-Host ('INVALID runs: '+(($invalid | ForEach-Object {$_.run}) -join ', '));exit 2}
Write-Host 'All runs valid. Verdicts are in summary.json.'
