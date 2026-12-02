# RV03-G03 harness: one scenario per process, run by Run-G03.ps1 under Windows PowerShell 5.1 -STA.
# Loads the unmodified production files. Only the in-memory substitutions listed in TEST-PLAN.md are made.
# The production cleanup worker script is never executed.
param(
    [Parameter(Mandatory=$true)][ValidateSet('Control','ThrowPersistent','DotNetPersistent','ThrowTransient','DataFault','ThrowBare')][string]$Scenario,
    [Parameter(Mandatory=$true)][string]$RepoRoot,
    [Parameter(Mandatory=$true)][string]$EventLog
)
$ErrorActionPreference='Stop'    # same preference as App/TechMaster-Deploy.ps1:3
$ProgressPreference='SilentlyContinue'

$script:clock=[Diagnostics.Stopwatch]::StartNew()
$script:utf8=New-Object Text.UTF8Encoding($false)
$script:flags=[Reflection.BindingFlags]'Instance,NonPublic'
$script:counts=@{tick=0;tickEnd=0;canary=0;unhandled=0;updateTick=0;updateOther=0;injected=0;receive=0;dialog=0;closing=0;closed=0;observerError=0}
$script:jobs=New-Object Collections.ArrayList
$script:armed=$false
$script:harnessErrors=@()

function Write-Evt([string]$Name,$Data=@{}) {
    $record=[ordered]@{ms=[int]$script:clock.ElapsedMilliseconds;utc=[DateTime]::UtcNow.ToString('o');scenario=$Scenario;event=$Name}
    foreach($key in @($Data.Keys)){$record[$key]=$Data[$key]}
    [IO.File]::AppendAllText($EventLog,((ConvertTo-Json $record -Compress -Depth 6)+"`n"),$script:utf8)
}
function Write-ObserverError($ErrorRecord) {
    $script:counts.observerError++
    Write-Host ('OBSERVER-ERROR '+$ErrorRecord)
}

$app=Join-Path $RepoRoot 'App'
. (Join-Path $app 'Wpf.Runtime.ps1')
. (Join-Path $app 'Defaults.Core.ps1')
. (Join-Path $app 'Defaults.UI.ps1')
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
Add-Type -TypeDefinition 'namespace Rv03 { public static class Fault { public static void Fail(string message) { throw new System.InvalidOperationException(message); } } }'

$script:origStartWork=${function:Start-DeployWork}
$script:origReceive=${function:Receive-DeployWork}
$script:origUpdate=${function:Update-DeployCleanupProgressView}
$script:origTimer=${function:New-DeployTimer}
$script:origDialog=${function:New-DeployConfirmWindow}

# ---------- state readers (read only) ----------
function Get-JobState($Job) {
    if(-not $Job){return $null}
    $type=[PowerShell]
    [ordered]@{
        asyncCompleted=[bool]$Job.Async.IsCompleted
        pipelineState=[string]$Job.Pipeline.InvocationStateInfo.State
        pipelineDisposed=[bool]$type.GetField('isDisposed',$script:flags).GetValue($Job.Pipeline)
        # Flips to True inside PowerShell.EndInvoke only; calibrated by Probe-EndInvokeIndicator.ps1.
        endInvokeObserved=[bool]$type.GetField('commandInvokedSynchronously',$script:flags).GetValue($Job.Pipeline)
        runspaceId=$Job.Space.Id
        runspaceState=[string]$Job.Space.RunspaceStateInfo.State
        runspaceAvailability=[string]$Job.Space.RunspaceAvailability
        runspaceListed=(@(Get-Runspace | Where-Object {$_.Id -eq $Job.Space.Id}).Count -gt 0)
    }
}
function Get-TimerState($Timer) {
    $type=[Windows.Threading.DispatcherTimer]
    [ordered]@{
        isEnabled=[bool]$Timer.IsEnabled
        operationPending=($null -ne $type.GetField('_operation',$script:flags).GetValue($Timer))
        dueTimeTicks=$type.GetField('_dueTimeInTicks',$script:flags).GetValue($Timer)
    }
}
function Get-ViewState($View) {
    [ordered]@{
        jobPresent=[bool]$View.Tag.Job
        progressPresent=[bool]$View.Tag.Progress
        isVisible=[bool]$View.IsVisible
        choicesEnabled=[bool]$View.FindName('Choices').IsEnabled
        closeButtonEnabled=[bool]$View.FindName('Close').IsEnabled
        refreshEnabled=[bool]$View.FindName('Refresh').IsEnabled
        cleanupBar=[double]$View.FindName('CleanupBar').Value
        cleanupStatus=[string]$View.FindName('CleanupStatus').Text
    }
}
function Write-Snapshot([string]$Label,$View) {
    $cleanup=@($script:jobs | Where-Object {$_.Action -eq 'Cleanup'})
    $job=if($cleanup.Count){$cleanup[-1].Job}else{$null}
    $data=@{label=$Label;view=(Get-ViewState $View);timer=(Get-TimerState $script:timer);job=(Get-JobState $job);counts=$script:counts.Clone()}
    Write-Evt 'snapshot' $data
}

# ---------- substitutions ----------
$script:snapshot=[pscustomobject]@{
    User='RV03-SYNTHETIC';Printers=@([pscustomobject]@{Name='RV03-SYNTHETIC-PRINTER'});DefaultPrinter='RV03-SYNTHETIC-PRINTER';Management=$null;PrinterError=''
    OfflinePrinters=@(
        [pscustomobject]@{Name='RV03-SYNTHETIC-OFFLINE-1';Kind='USB';PortName='RV03P1';Selected=$true;IsDefault=$false;Shared=$false;JobCount=0;Detail='synthetic'},
        [pscustomobject]@{Name='RV03-SYNTHETIC-OFFLINE-2';Kind='USB';PortName='RV03P2';Selected=$true;IsDefault=$false;Shared=$false;JobCount=0;Detail='synthetic'})
    OfflineError='';OfflineDeviceError='';Apps=@();AppError=''
    Associations=@{http=[pscustomobject]@{Readable=$true;ProgId=''};https=[pscustomobject]@{Readable=$true;ProgId=''};'.pdf'=[pscustomobject]@{Readable=$true;ProgId=''}}
}
# Synthetic worker: sleeps and reports progress only. No system access.
$script:syntheticWorker=@'
param($kind,$progress,$snapshot,$stepMs,$writePercent)
$ErrorActionPreference='Stop'
if($kind -eq 'Cleanup'){
    foreach($i in 1..5){
        Start-Sleep -Milliseconds $stepMs
        $progress.Index=$i;$progress.Total=5;$progress.Current='RV03-SYNTHETIC-'+$i;$progress.Step='synthetic step'
        if($writePercent){$progress.Percent=$i*20}
        [void]$progress.Lines.Add('RV03 synthetic line '+$i)
    }
}
[pscustomobject]@{Snapshot=$snapshot;Message=('RV03 synthetic '+$kind+' finished');Kind='Success';Log=''}
'@
function Start-DeployWork([string]$code,[object[]]$arguments=@()) {
    $action=[string]$arguments[1]
    $sha=[BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($code))).Replace('-','').ToLowerInvariant()
    $job=& $script:origStartWork $script:syntheticWorker @($action,$arguments[7],$script:snapshot,300,($Scenario -ne 'DataFault'))
    [void]$script:jobs.Add([pscustomobject]@{Action=$action;Job=$job})
    Write-Evt 'start-work-intercepted' @{action=$action;productionWorkerSha256=$sha;productionWorkerExecuted=$false;job=(Get-JobState $job)}
    return $job
}
function Confirm-Box([string]$message,[string]$title='',[string]$ConfirmText='',[string]$CancelText='',[switch]$Danger,$Owner=$null) {
    Write-Evt 'confirm-answered-yes' @{title=$title}
    return $true
}
function Receive-DeployWork($work) {
    $script:counts.receive++
    $action=[string](@($script:jobs | Where-Object {[object]::ReferenceEquals($_.Job,$work)})[0].Action)
    Write-Evt 'receive-enter' @{n=$script:counts.receive;action=$action;job=(Get-JobState $work)}
    try { $output=& $script:origReceive $work; return $output }
    finally { Write-Evt 'receive-exit' @{n=$script:counts.receive;action=$action;job=(Get-JobState $work)} }
}
if($Scenario -ne 'DataFault'){
    function Update-DeployCleanupProgressView($Window) {
        $caller=(Get-PSCallStack)[1]
        $line=[int]$caller.ScriptLineNumber
        $fromTick=($line -eq 150 -and [string]$caller.ScriptName -like '*\App\Defaults.UI.ps1')
        if($fromTick){$script:counts.updateTick++}else{$script:counts.updateOther++}
        $inject=$fromTick -and $script:armed
        Write-Evt 'progress-update-call' @{callerLine=$line;fromTickL150=$fromTick;inject=$inject}
        if($inject){
            $script:counts.injected++
            if($Scenario -eq 'ThrowTransient'){$script:armed=$false}
            if($Scenario -eq 'DotNetPersistent'){[Rv03.Fault]::Fail('RV03-G03-INJECTED-DOTNET #'+$script:counts.injected)}
            else{throw (New-Object InvalidOperationException('RV03-G03-INJECTED-THROW #'+$script:counts.injected))}
        }
        & $script:origUpdate $Window
    }
}
if($Scenario -ne 'ThrowBare'){
    # Observer handlers surround the production tick; "tick-end" is only reached when the production handler returns.
    function New-DeployTimer([int]$milliseconds,[scriptblock]$tick) {
        $timer=& $script:origTimer $milliseconds {
            param($sender,$event)
            try{
                $script:counts.tick++
                $view=$sender.Tag;$job=if($view){$view.Tag.Job}else{$null}
                Write-Evt 'tick-begin' @{n=$script:counts.tick;jobPresent=[bool]$job;asyncCompleted=$(if($job){[bool]$job.Async.IsCompleted}else{$null});errorActionPreference=[string]$ErrorActionPreference}
            }catch{Write-ObserverError $_}
        }
        $timer.Add_Tick($tick)
        $timer.Add_Tick({param($sender,$event) try{$script:counts.tickEnd++;Write-Evt 'tick-end' @{n=$script:counts.tick;timerEnabled=[bool]$sender.IsEnabled}}catch{Write-ObserverError $_}})
        return $timer
    }
}
function New-DeployConfirmWindow([string]$message,[string]$title='Xác nhận',[string]$confirmText='Xác nhận',[string]$cancelText='Huỷ',[switch]$Danger,[switch]$Information,$Owner=$null) {
    $dialog=& $script:origDialog $message $title $confirmText $cancelText -Danger:$Danger -Information:$Information -Owner $Owner
    $dialog.WindowStartupLocation='Manual';$dialog.Left=-30000;$dialog.Top=-30000;$dialog.ShowInTaskbar=$false;$dialog.ShowActivated=$false
    $script:counts.dialog++
    Write-Evt 'error-dialog-created' @{n=$script:counts.dialog;message=$message}
    $closer=New-Object Windows.Threading.DispatcherTimer
    $closer.Interval=[TimeSpan]::FromMilliseconds(1000);$closer.Tag=$dialog
    $closer.Add_Tick({param($sender,$event) $sender.Stop();$sender.Tag.Close();Write-Evt 'error-dialog-closed-by-harness'})
    $closer.Start()
    return $dialog
}

# ---------- Dispatcher error handlers: evidence recorder, then the shell handler verbatim ----------
function Set-Status([string]$message,[string]$Kind='Info') { Write-Evt 'shell-set-status' @{message=$message;kind=$Kind} }
$dispatcher=[Windows.Threading.Dispatcher]::CurrentDispatcher
$dispatcher.Add_UnhandledException({
    param($sender,$event)
    try{
        $script:counts.unhandled++
        $chain=@();$record=$null;$x=$event.Exception
        while($x){
            $chain+=$x.GetType().FullName+': '+$x.Message
            if(-not $record -and $x -is [Management.Automation.IContainsErrorRecord]){$record=$x.ErrorRecord}
            $x=$x.InnerException
        }
        Write-Evt 'dispatcher-unhandled' @{
            n=$script:counts.unhandled;exceptionChain=$chain
            scriptStackTrace=$(if($record){[string]$record.ScriptStackTrace}else{''})
            position=$(if($record -and $record.InvocationInfo){[string]$record.InvocationInfo.PositionMessage}else{''})
            dotnetStackTrace=[string]$event.Exception.StackTrace
            timer=(Get-TimerState $script:timer)
            job=$(if($script:jobs.Count){Get-JobState $script:jobs[$script:jobs.Count-1].Job}else{$null})
        }
    }catch{Write-ObserverError $_}
})
$shellPath=Join-Path $app 'TechMaster-Deploy.ps1'
$shellAst=[Management.Automation.Language.Parser]::ParseFile($shellPath,[ref]$null,[ref]$null)
$registrations=@($shellAst.FindAll({param($node) $node -is [Management.Automation.Language.InvokeMemberExpressionAst] -and $node.Member.Extent.Text -eq 'Add_UnhandledException'},$true))
if($registrations.Count -ne 1){throw 'Expected exactly one shell UnhandledException registration.'}
$shellBlock=$registrations[0].Arguments[0].ScriptBlock
Write-Evt 'shell-handler-loaded' @{line=$shellBlock.Extent.StartLineNumber;source=$shellBlock.Extent.Text}
$dispatcher.Add_UnhandledException($shellBlock.GetScriptBlock())

# ---------- message loop helpers ----------
function Invoke-Pump([int]$Milliseconds) {
    $frame=New-Object Windows.Threading.DispatcherFrame
    $stopper=New-Object Windows.Threading.DispatcherTimer
    $stopper.Interval=[TimeSpan]::FromMilliseconds($Milliseconds);$stopper.Tag=$frame
    $stopper.Add_Tick({param($sender,$event) $sender.Stop();$sender.Tag.Continue=$false})
    $stopper.Start()
    [Windows.Threading.Dispatcher]::PushFrame($frame)
}
function Wait-Until([scriptblock]$Condition,[int]$TimeoutMs) {
    $watch=[Diagnostics.Stopwatch]::StartNew()
    while(-not (& $Condition)){
        if($watch.ElapsedMilliseconds -gt $TimeoutMs){return $false}
        Invoke-Pump 50
    }
    return $true
}
function Request-Close($View,[string]$Label) {
    $before=$script:counts.closing
    Write-Evt 'close-requested' @{label=$Label;method=$(if($Label -eq 'title-bar'){'SystemCommands.CloseWindow (WM_SYSCOMMAND SC_CLOSE)'}else{'Window.Close()'})}
    if($Label -eq 'title-bar'){[Windows.SystemCommands]::CloseWindow($View)}else{$View.Close()}
    Invoke-Pump 600
    Write-Evt 'close-result' @{label=$Label;closingRaised=($script:counts.closing -gt $before);closedRaised=($script:counts.closed -gt 0);isVisible=[bool]$View.IsVisible}
}

# ---------- scenario ----------
$script:view=New-DeployDefaultsWindow $null 'Cleanup'
$view=$script:view
$script:timer=$view.Tag.Timer
$view.WindowStartupLocation='Manual';$view.Left=-30000;$view.Top=-30000;$view.ShowInTaskbar=$false;$view.ShowActivated=$false
# Added after the production handlers, so $event.Cancel already holds the production decision.
$view.Add_Closing({param($sender,$event) try{$script:counts.closing++;Write-Evt 'closing' @{cancel=[bool]$event.Cancel;jobPresent=[bool]$sender.Tag.Job}}catch{Write-ObserverError $_}})
$view.Add_Closed({param($sender,$event) try{$script:counts.closed++;Write-Evt 'closed'}catch{Write-ObserverError $_}})
$script:canary=New-Object Windows.Threading.DispatcherTimer
$script:canary.Interval=[TimeSpan]::FromMilliseconds(200)
$script:canary.Add_Tick({$script:counts.canary++})

function Invoke-Scenario {
    $view=$script:view
    try{
        $script:canary.Start()
        if(-not (Wait-Until {@($script:jobs | Where-Object {$_.Action -eq 'Inspect'}).Count -eq 1 -and -not $script:view.Tag.Job} 15000)){throw 'Inspect phase did not complete.'}
        if(@($view.Tag.CleanupBoxes).Count -ne 2){throw 'Synthetic cleanup rows were not rendered.'}
        $view.FindName('CleanupRestartSpooler').IsChecked=$false
        if((Get-Command Start-DeployWork).ScriptBlock.File -ne $PSCommandPath){throw 'Safety pre-flight: Start-DeployWork shim is not active.'}
        Write-Evt 'inspect-complete' @{receiveSoFar=$script:counts.receive;inspectJob=(Get-JobState (@($script:jobs)[0].Job))}
        $baseline=$script:counts.Clone()

        $view.FindName('RemoveOffline').RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
        if(-not $view.Tag.Job){throw 'Cleanup job was not started.'}
        Write-Snapshot 'before-fault' $view
        if($Scenario -eq 'DataFault'){$view.Tag.Progress.Percent='RV03-G03-INJECTED-DATA';$script:armed=$true}
        elseif($Scenario -ne 'Control'){$script:armed=$true}
        Write-Evt 'fault-armed' @{armed=$script:armed}

        if($Scenario -eq 'Control'){
            if(-not (Wait-Until {-not $script:view.Tag.Job} 10000)){Write-Evt 'control-job-not-released'}
            Invoke-Pump 1000
            Write-Snapshot 'control-after-completion' $view
        }else{
            if(-not (Wait-Until {$script:counts.unhandled -ge 1} 8000)){Write-Evt 'no-exception-observed'}
            Write-Snapshot 'after-first-exception' $view
            $mark=$script:counts.Clone()
            Invoke-Pump 6000
            Write-Snapshot 'after-observation-window' $view
            Write-Evt 'observation-window' @{
                milliseconds=6000
                furtherProductionTickUpdates=($script:counts.updateTick-$mark.updateTick)
                furtherTickBegins=($script:counts.tick-$mark.tick)
                furtherExceptions=($script:counts.unhandled-$mark.unhandled)
                canaryTicks=($script:counts.canary-$mark.canary)
            }
        }

        Request-Close $view 'title-bar'
        if($view.IsVisible){Request-Close $view 'Window.Close'}
        $cleanupJob=@($script:jobs | Where-Object {$_.Action -eq 'Cleanup'})[-1].Job
        $cleanupReceives=$script:counts.receive-$baseline.receive
        Write-Evt 'verdict-facts' @{
            cleanupReceiveCount=$cleanupReceives
            tickBeginsForCleanup=($script:counts.tick-$baseline.tick)
            tickEndsForCleanup=($script:counts.tickEnd-$baseline.tickEnd)
            tickPathUpdateCalls=$script:counts.updateTick
            injected=$script:counts.injected
            exceptions=$script:counts.unhandled
            errorDialogs=$script:counts.dialog
            closedRaised=($script:counts.closed -gt 0)
            isVisible=[bool]$view.IsVisible
            jobPresent=[bool]$view.Tag.Job
            timer=(Get-TimerState $script:timer)
            job=(Get-JobState $cleanupJob)
        }

        # Causal probe: harness actions on the stuck window. Not product behaviour and not part of any verdict.
        if($Scenario -ne 'Control' -and $view.Tag.Job){
            $script:armed=$false
            if($Scenario -eq 'DataFault'){$view.Tag.Progress.Percent=100}
            $mark=$script:counts.Clone()
            $script:timer.Start();Invoke-Pump 1000
            Write-Evt 'probe-start-only' @{note='Start() on a timer that still reports IsEnabled';furtherExceptions=($script:counts.unhandled-$mark.unhandled);furtherReceives=($script:counts.receive-$mark.receive);jobPresent=[bool]$view.Tag.Job;timer=(Get-TimerState $script:timer)}
            $mark=$script:counts.Clone()
            $script:timer.Stop();$script:timer.Start();Invoke-Pump 1500
            Write-Evt 'probe-stop-start' @{furtherReceives=($script:counts.receive-$mark.receive);jobPresent=[bool]$view.Tag.Job;timer=(Get-TimerState $script:timer);job=(Get-JobState $cleanupJob);view=(Get-ViewState $view)}
            Request-Close $view 'Window.Close'
        }
    }catch{
        $script:harnessErrors+=[string]$_
        Write-Evt 'harness-error' @{message=[string]$_;stack=[string]$_.ScriptStackTrace}
    }finally{
        # Harness teardown: release anything the product left behind, then close.
        $script:armed=$false
        $script:canary.Stop()
        foreach($entry in @($script:jobs)){
            $state=Get-JobState $entry.Job
            if(-not $state.pipelineDisposed -or $state.runspaceState -ne 'Closed'){
                Write-Evt 'harness-teardown-dispose' @{action=$entry.Action;before=$state}
                try{$entry.Job.Pipeline.Dispose();$entry.Job.Space.Dispose()}catch{$script:harnessErrors+=[string]$_}
            }
        }
        if($script:view.IsVisible){
            Write-Evt 'harness-teardown-close' @{jobCleared=[bool]$script:view.Tag.Job}
            $script:view.Tag.Job=$null;$script:view.Close()
        }
        $script:timer.Stop()
    }
}

$null=$dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Background,[Action]{Invoke-Scenario})
Write-Evt 'show-dialog' @{apartment=[string][Threading.Thread]::CurrentThread.ApartmentState}
[void]$view.ShowDialog()
Write-Evt 'scenario-finished' @{harnessErrors=$script:harnessErrors;observerErrors=$script:counts.observerError;canaryTicks=$script:counts.canary}
if($script:harnessErrors.Count -or $script:counts.observerError){exit 2}
exit 0
