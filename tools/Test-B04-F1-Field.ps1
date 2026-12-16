# Self-test of tools/B04-F1-Field.ps1 and tools/profiles/B04-F1.psd1 (R2-01, R2-02, R2-03, F5/F6, exit 3 classification).
# Failure injection only: no SMB, no elevation, nothing on the machine is created or changed. Windows PowerShell 5.1.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$fieldScript = Join-Path $PSScriptRoot 'B04-F1-Field.ps1'
$profilePath = Join-Path (Join-Path $PSScriptRoot 'profiles') 'B04-F1.psd1'
$checks = 0
function Assert($c, $m) { if (-not $c) { throw "FAIL: $m" }; $script:checks++ }
function Throws([scriptblock]$action, $m, $pattern = '') {
    $failed = $false; $text = ''
    try { & $action | Out-Null } catch { $failed = $true; $text = $_.Exception.Message }
    Assert ($failed -and (-not $pattern -or $text -match $pattern)) "$m ($text)"
}

. $fieldScript -LoadOnly
# Quiet recorder instead of the console writer.
function Say([string]$Text) { [void]$script:Rows.Add($Text) }
function Reset-State {
    $script:Rows.Clear(); $script:Failures.Clear(); $script:Calls.Clear(); $script:InconclusiveReasons.Clear(); $script:NotRun.Clear()
    $script:Inconclusive = $null; $script:NativeCloseCalls = 0; $script:TerminalCleanup = $false
    $script:CleanupLeft.Clear(); $created.Clear()
}
function Snap([bool]$Ok, [bool]$Present, [int]$Use = 1, [int]$Err = 0) {
    [pscustomobject]@{ Ok = $Ok; Error = $Err; IpcPresent = $Present; IpcUseCount = $(if ($Ok) { $Use } else { -2 }); IpcRefCount = 1; Entries = @() }
}
function PassRows { @($script:Rows | Where-Object { $_ -like 'PASS *' }) }

# ---------------- R2-03: IPC$ Absent is never concluded from an unreadable NetUseEnum
Assert ((Get-IpcState (Snap $false $false 0 5)) -ceq 'Unreadable') 'NetUseEnum failure is Unreadable, not Absent'
Assert ((Get-IpcState (Snap $true $true -1)) -ceq 'Unreadable') 'Present with UseCount -1 is Unreadable'
Assert ((Get-IpcState (Snap $true $true -2)) -ceq 'Unreadable') 'Present with UseCount -2 is Unreadable'
Assert ((Get-IpcState (Snap $true $true 0)) -ceq 'Present') 'Present with UseCount 0 is valid'
Assert ((Get-IpcState (Snap $true $false)) -ceq 'Absent') 'a successful read with no entry is explicit Absent'
Assert ((Get-IpcState $null) -ceq 'Unreadable') 'no snapshot is Unreadable'

Reset-State
Throws { Assert-IpcAbsent (Snap $false $false 0 2138) 'C4 no IPC$ left behind' } 'unreadable NetUseEnum stops the case' 'INCONCLUSIVE'
Assert ($script:InconclusiveReasons.Count -eq 1 -and $script:InconclusiveReasons[0] -match 'NetUseEnum error 2138') 'the NetUseEnum status is kept in the INCONCLUSIVE reason'
Assert ((PassRows).Count -eq 0 -and $script:Failures.Count -eq 0) 'unreadable NetUseEnum records no PASS (and no FAIL)'
$cls = Get-ResultClass $script:Failures.Count $script:InconclusiveReasons.Count
Assert ($cls.Verdict -ceq 'INCONCLUSIVE' -and $cls.Exit -eq 3) 'unreadable NetUseEnum in C4 ends as INCONCLUSIVE exit 3'

Reset-State
Assert (Assert-IpcAbsent (Snap $true $false) 'C4 no IPC$ left behind') 'explicit Absent passes'
Assert ((PassRows).Count -eq 1) 'explicit Absent records one PASS'
Reset-State
Assert (-not (Assert-IpcAbsent (Snap $true $true 1) 'C4 no IPC$ left behind')) 'Present is not Absent'
Assert ($script:Failures.Count -eq 1 -and (PassRows).Count -eq 0) 'Present where Absent is required is a FAIL, never PASS'

# ---------------- R2-02: both snapshots must be readable, Present, with a valid UseCount
foreach ($badBefore in @((Snap $true $false), (Snap $false $false 0 5), (Snap $true $true -1))) {
    Reset-State
    Throws { Assert-PresentPair $badBefore (Snap $true $true 1) 'C3 Apply' } 'a before snapshot that is not a valid Present stops C3' 'INCONCLUSIVE'
    Assert ((PassRows).Count -eq 0) 'no PASS when the before snapshot is not valid'
}
foreach ($badAfter in @((Snap $false $false 0 5), (Snap $true $true -1), (Snap $true $true -2))) {
    Reset-State
    Throws { Assert-PresentPair (Snap $true $true 1) $badAfter 'C3 Apply' } 'an unreadable after snapshot stops C3' 'INCONCLUSIVE'
    Assert ((PassRows).Count -eq 0) 'no PASS when the after snapshot is unreadable'
}
Reset-State
Assert (-not (Assert-PresentPair (Snap $true $true 1) (Snap $true $false) 'C3 Apply')) 'IPC$ gone after the operation: comparison refused'
Assert ($script:Failures.Count -eq 1 -and (PassRows).Count -eq 0) 'IPC$ gone after the operation is a FAIL, never PASS'
Reset-State
Assert (Assert-PresentPair (Snap $true $true 2) (Snap $true $true 2) 'C3 Apply') 'two valid Present snapshots allow the UseCount comparison'
Assert ($script:Failures.Count -eq 0 -and $script:InconclusiveReasons.Count -eq 0) 'a valid pair adds no failure and no inconclusive reason'

# ---------------- R2-01: 2401 / 2404 are terminal for the app's own cleanup; no second cleanup call
function Logon([int]$Code, [bool]$Attempted = $true) { [pscustomobject]@{ LogonAttempted = $true; LogonCode = 0; CleanupAttempted = $Attempted; CleanupCode = $Code } }
foreach ($code in 2401, 2404) {
    $o = Get-CleanupOutcome (Logon $code)
    Assert ($o.Terminal -and -not $o.Done -and $o.AppCleanupCalls -eq 1 -and $o.Code -eq $code) "cleanup $code is terminal and counts exactly one app cleanup call"
    Reset-State
    $dec = [pscustomobject]@{ CleanupClass = $(if ($code -eq 2401) { 'ATTENTION/OPEN_FILES' } else { 'ATTENTION/DEVICE_IN_USE' }) }
    Complete-TerminalCleanup $o $dec (Snap $true $true 1) '\\SERVER\IPC$'
    Assert ($script:TerminalCleanup -and ($script:CleanupLeft -contains '\\SERVER\IPC$')) "${code}: connection reported as left in place"
    Assert ($created.Count -eq 0) "${code}: the connection is NOT registered for cleanup"
    Assert ($script:Failures.Count -eq 0) "${code}: the contract outcome is not a failure"
    $script:closed = New-Object System.Collections.ArrayList
    function Close-TestConnection([string]$Unc) { $script:NativeCloseCalls++; [void]$script:closed.Add($Unc); return 0 }
    Invoke-Cleanup
    Assert ($script:closed.Count -eq 0 -and $script:NativeCloseCalls -eq 0) "${code}: no second cleanup/close call is issued (harness calls = 0, app calls = 1)"
}
Reset-State
Throws { Complete-TerminalCleanup (Get-CleanupOutcome (Logon 2401)) ([pscustomobject]@{ CleanupClass = 'ATTENTION/OPEN_FILES' }) (Snap $false $false 0 5) '\\SERVER\IPC$' } 'unreadable state after 2401 is INCONCLUSIVE' 'INCONCLUSIVE'
$d0 = Get-CleanupOutcome (Logon 0); $d2250 = Get-CleanupOutcome (Logon 2250)
Assert ($d0.Done -and -not $d0.Terminal -and $d2250.Done -and -not $d2250.Terminal) '0 and 2250 are the normal completed cleanup'
Assert (-not (Get-CleanupOutcome (Logon 0 $false)).Done) 'a cleanup that was not attempted is not Done'
# A connection this test DID create is closed exactly once, non-forced, and a refused close is reported, not repeated.
Reset-State
[void]$created.Add([pscustomobject]@{ Kind = 'Connection'; Name = '\\SERVER\Data' })
$script:closed = New-Object System.Collections.ArrayList
function Close-TestConnection([string]$Unc) { $script:NativeCloseCalls++; [void]$script:closed.Add($Unc); return 2401 }
Invoke-Cleanup
Assert ($script:closed.Count -eq 1 -and $script:NativeCloseCalls -eq 1 -and ($script:CleanupLeft -contains '\\SERVER\Data')) 'an owned connection is closed once; a refused close (2401) is left in place and not retried'

# ---------------- F5 / F6 / exit 3 classification
$p = Import-PowerShellDataFile -LiteralPath $profilePath
$ids = @($p.Steps | ForEach-Object { $_.Id })
Assert (($ids | Select-Object -Unique).Count -eq $ids.Count) 'profile step ids are unique'
$f5 = $p.Steps | Where-Object { $_.Id -ceq 'F5-FULL-APPLY-ABSENT' }
Assert ($f5 -and $f5.Kind -ceq 'Manual' -and $f5.Disposition -ceq 'DEFERRED' -and $f5.Required -eq $true) 'F5 full Apply on Absent is a required Manual step recorded DEFERRED'
Assert ($f5.Reason -match 'NOT claimed complete') 'F5 states that full Absent validation is not claimed complete'
$f5s = $p.Steps | Where-Object { $_.Id -ceq 'F5-ABSENT-AUTH-CLEANUP' }
Assert ($f5s -and $f5s.Kind -ceq 'Script' -and $f5s.Title -match 'DEFERRED') 'the F5 script step is labelled partial, pointing at the DEFERRED full Apply'
$f6 = $p.Steps | Where-Object { $_.Id -ceq 'F6-UNKNOWN' }
Assert ($f6 -and $f6.Kind -ceq 'Manual' -and $f6.Disposition -ceq 'NOT RUN' -and $f6.Reason -match 'NOT stopped') 'F6 is a Manual NOT RUN step and does not stop the Workstation service'
foreach ($st in @($p.Steps | Where-Object { $_.Kind -ceq 'Script' -and $_.Id -notlike 'F0*' })) { Assert ($st.Mode -ceq 'Mutating' -and $st.Elevation -ceq 'Admin' -and $st.Interactive -eq $true) ("step " + $st.Id + ' is Mutating, Admin, Interactive') }
$source = [IO.File]::ReadAllText($fieldScript)
Assert ($source -notmatch '(?i)stop-service|net(\.exe)?\s+stop|sc(\.exe)?\s+stop|restart-service') 'the field script never stops or restarts a service'
Assert ($source -match 'public IntPtr Password') 'USE_INFO_2 password is an opaque pointer'

Assert ((Get-ResultClass 0 0).Verdict -ceq 'PASS' -and (Get-ResultClass 0 0).Exit -eq 0) 'no failure, no inconclusive -> PASS exit 0'
Assert ((Get-ResultClass 0 1).Verdict -ceq 'INCONCLUSIVE' -and (Get-ResultClass 0 1).Exit -eq 3) 'one inconclusive reason -> INCONCLUSIVE exit 3'
Assert ((Get-ResultClass 0 5).Exit -eq 3) 'several inconclusive reasons -> exit 3'
Assert ((Get-ResultClass 1 1).Verdict -ceq 'FAIL' -and (Get-ResultClass 1 1).Exit -eq 1) 'a FAIL is never hidden behind INCONCLUSIVE'
Assert ((Get-ResultClass 0 0 $true).Exit -eq 1) 'an unexpected error is FAIL exit 1'
Reset-State
Add-Inconclusive 'state unreadable after the case'
Add-NotRun 'C5 full Apply on Absent (F5 DEFERRED)'
$class = Get-ResultClass $script:Failures.Count $script:InconclusiveReasons.Count
$line = Format-ResultLine 'C5' $class $script:Failures $script:InconclusiveReasons $script:NotRun
Assert ($line -match '^RESULT C5: INCONCLUSIVE \(exit 3\)' -and $line -match 'inconclusive: state unreadable' -and $line -match 'NOT RUN: C5 full Apply on Absent') 'RESULT line and exit code agree and list the INCONCLUSIVE reason and the NOT RUN items'
Reset-State
Check $true 'x'
$pass = Format-ResultLine 'C5' (Get-ResultClass 0 0) $script:Failures $script:InconclusiveReasons @('C5 full Apply on Absent (F5 DEFERRED)')
Assert ($pass -match 'PASS \(exit 0\)' -and $pass -match 'NOT RUN: C5 full Apply') 'a PASS line still lists what was NOT RUN'

# ---------------- V3-03: the app-log filter is derived from the events the app source actually emits
$coreText = [IO.File]::ReadAllText((Join-Path (Split-Path -Parent $PSScriptRoot) 'App\PrinterConnect.Core.ps1'))
$emitted = @([regex]::Matches($coreText, "(?:Write-DeployWindowsToolsLog|Write-DeployPrinterLogSafe)\s+\S+\s+'([^']+)'") | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
$neutral = @('session-gate', 'share-request', 'share-smb', 'logon-test', 'remote-query', 'scan', 'diagnosis')
Assert ($emitted.Count -ge 30) ('source scan found the emitted event names (' + $emitted.Count + ')')
foreach ($e in $emitted) {
    $isForbidden = Test-ForbiddenAppEvent $e
    $isNeutral = $neutral -contains $e
    Assert ($isForbidden -ne $isNeutral) ('event ' + $e + ' is classified exactly once (forbidden XOR neutral); a new source event must be reviewed')
}
foreach ($n in 'driver-installed', 'driver-staged', 'rpc-done', 'ip-request', 'connect-failed', 'connect-readback-mismatch', 'connected', 'credential-saved', 'share-driver-failed', 'printer-added') {
    Assert (Test-ForbiddenAppEvent $n) ('forbidden: ' + $n)
}
foreach ($n in $neutral) { Assert (-not (Test-ForbiddenAppEvent $n)) ('allowed: ' + $n) }
Assert (-not (Test-ForbiddenAppEvent '')) 'empty event name is not forbidden'

Write-Host ("B04-F1 field self-test: $checks checks PASS")
exit 0
