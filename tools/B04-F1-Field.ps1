<#
.SYNOPSIS
    B04-F1 (Issue #88) Windows field validation for the IPC$ session gate. One case per run; the runner
    (tools/Founder-Test.ps1 -WorkItem B04-F1) runs every case and packages the evidence.

.DESCRIPTION
    Windows PowerShell 5.1, elevated (Connect-DeploySharedPrinter needs Administrator, and an elevated process has its
    own SMB logon session: every connection below is made and observed by this same process).

    Cases (-Case):
      Preflight   READ-ONLY   state, inputs, baseline of the connections to the target server.
      C1          MUTATING    Present: remote-printer query alone, isolated UseCount before/after.
      C2          MUTATING    Present: Apply with a typed password and with the saved-password path.
      C3          MUTATING    Present + mapped drive + open file: Diagnose and Apply.
      C4          MUTATING    Case D (1219): other share on the same server with another account, IPC$ absent.
      C5          MUTATING    Absent: typed-credential logon and Diagnose, one non-forced cleanup.
      C7          MUTATING    Present: repeated Apply stays blocked and never closes the session.
    The Unknown case (6) is not scripted: no safe way to make NetUseEnum fail exists (it needs the Workstation service
    stopped), so the profile records it as NOT RUN.

    Safety:
      * Fail closed. If NetUseEnum cannot be read (IpcUseCount = -2), or the target server already has ANY connection in this
        logon session, the case stops with INCONCLUSIVE (exit 3) before it changes anything. The check is repeated immediately
        before and after every connection this test creates; an ambiguous result registers nothing for cleanup.
      * Residual race: ownership is inferred from snapshots (absent before, present after). Another process of the same logon
        session connecting to the same UNC between them cannot be excluded: run on an isolated VM / otherwise idle session.
      * Only resources this process created are cleaned up. A connection that existed before the case is never closed.
      * No force-disconnect (every close is non-forced). No Credential Manager write, delete or replace: the harness
        replaces Save-DeployShareCredential, Install-DeployPrinterDriver and Add-Printer with recorders that throw, so a
        regression cannot reach them. Passwords are read as SecureString and are never written to a log.
      * Isolated query measurement (C1): UseCount is read immediately before and after Get-DeployRemotePrinterInfo alone.
        If it cannot be read, the result is INCONCLUSIVE, never PASS.

    Exit codes: 0 PASS | 1 FAIL (assertion failed or unexpected error) | 3 INCONCLUSIVE / precondition not met.
    The runner compares the exit code with one expected value, so it lists exit 3 as FAIL. The step log ends with
    'RESULT <case>: INCONCLUSIVE (exit 3)'; that line, not the runner's FAIL label, is the classification. It is never PASS.
    Evidence: stdout (captured by the runner) plus <EvidenceDir>\<Case>-<time>.json when B04F1_EVIDENCE_DIR is set.

    Inputs (environment, else prompted): B04F1_SERVER, B04F1_PRINTER_SHARE (printer share name), B04F1_PRINT_ACCOUNT,
    B04F1_DATA_SHARE (a non-printer share on the same server), B04F1_SHARE_ACCOUNT.
#>
[CmdletBinding()]
param(
    [ValidateSet('Preflight', 'C1', 'C2', 'C3', 'C4', 'C5', 'C7')][string]$Case,
    [switch]$LoadOnly   # self-test only (tools/Test-B04-F1-Field.ps1): define the functions, run nothing
)
if (-not $LoadOnly -and -not $Case) { throw 'Specify -Case Preflight|C1|C2|C3|C4|C5|C7.' }

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$script:Rows = New-Object System.Collections.ArrayList
$script:Failures = New-Object System.Collections.ArrayList
$script:Calls = New-Object System.Collections.ArrayList
$script:Inconclusive = $null
$script:InconclusiveReasons = New-Object System.Collections.ArrayList
$script:NotRun = New-Object System.Collections.ArrayList
$script:NativeCloseCalls = 0
$script:TerminalCleanup = $false

# The runner reads this process through a pipe, where Vietnamese text does not survive the console code page: fold it to ASCII.
function ConvertTo-AsciiText([string]$Text) {
    $d = $Text.Replace([string][char]0x0111, 'd').Replace([string][char]0x0110, 'D').Normalize([Text.NormalizationForm]::FormD)
    return (($d -replace '\p{Mn}', '') -replace '[^\x09\x0A\x0D\x20-\x7E]', '?')
}
function Say([string]$Text) { $line = ConvertTo-AsciiText $Text; [void]$script:Rows.Add($line); Write-Host $line }
function Check([bool]$Ok, [string]$Name, [string]$Detail = '') {
    $line = $(if ($Ok) { 'PASS ' } else { 'FAIL ' }) + $Name + $(if ($Detail) { ' | ' + $Detail } else { '' })
    Say $line
    if (-not $Ok) { [void]$script:Failures.Add($Name) }
}
# INCONCLUSIVE is recorded in one place so the exit code and the RESULT line can never disagree (exit 3 <=> a recorded reason and no FAIL).
function Add-Inconclusive([string]$Reason) {
    if (-not $script:Inconclusive) { $script:Inconclusive = $Reason }
    [void]$script:InconclusiveReasons.Add($Reason)
    Say ('INCONCLUSIVE ' + $Reason)
}
function Stop-Inconclusive([string]$Reason) {
    Add-Inconclusive $Reason
    throw 'INCONCLUSIVE'
}
function Add-NotRun([string]$Text) {
    [void]$script:NotRun.Add($Text)
    Say ('NOT RUN ' + $Text)
}
# A FAIL is a real defect and is never hidden behind INCONCLUSIVE; with no FAIL, any INCONCLUSIVE reason gives exit 3.
function Get-ResultClass([int]$FailureCount, [int]$InconclusiveCount, [bool]$Errored = $false) {
    if ($Errored -or $FailureCount -gt 0) { return [pscustomobject]@{ Verdict = 'FAIL'; Exit = 1 } }
    if ($InconclusiveCount -gt 0) { return [pscustomobject]@{ Verdict = 'INCONCLUSIVE'; Exit = 3 } }
    return [pscustomobject]@{ Verdict = 'PASS'; Exit = 0 }
}
function Format-ResultLine([string]$CaseName, $Class, $Failures, $Reasons, $NotRun) {
    $line = 'RESULT ' + $CaseName + ': ' + $Class.Verdict + ' (exit ' + $Class.Exit + ') | failures: ' + $(if (@($Failures).Count) { @($Failures) -join '; ' } else { 'none' })
    if (@($Reasons).Count) { $line += ' | inconclusive: ' + (@($Reasons) -join '; ') }
    if (@($NotRun).Count) { $line += ' | NOT RUN: ' + (@($NotRun) -join '; ') }
    return $line
}

# ---- snapshot judgement (R2-02, R2-03): Unreadable is never Absent and never Present
function Get-IpcState($S) {
    if (-not $S -or -not $S.Ok) { return 'Unreadable' }
    if ($S.IpcPresent) { if ([int]$S.IpcUseCount -ge 0) { return 'Present' } else { return 'Unreadable' } }
    return 'Absent'
}
function Describe-IpcRead($S) {
    if (-not $S) { return 'no snapshot' }
    if (-not $S.Ok) { return ('NetUseEnum error ' + $S.Error + ', IpcUseCount=-2') }
    return ('IpcPresent=' + $S.IpcPresent + ' IpcUseCount=' + $S.IpcUseCount)
}
# IPC$ must be explicitly Absent: Absent PASS, Present FAIL, unreadable INCONCLUSIVE (stops the case) with the NetUseEnum status.
function Assert-IpcAbsent($S, [string]$Name) {
    $st = Get-IpcState $S
    if ($st -eq 'Unreadable') { Stop-Inconclusive ($Name + ': IPC$ state is unreadable (' + (Describe-IpcRead $S) + '); never recorded as Absent') }
    Check ($st -eq 'Absent') $Name ('state=' + $st)
    return ($st -eq 'Absent')
}
# Isolation pair (before/after): both snapshots must be readable with IPC$ Present and a valid UseCount. Returns $true when the
# UseCount comparison may be made. Not Present before, or unreadable either side, is INCONCLUSIVE; Present before and explicitly
# Absent after is a FAIL (the session is gone), never a PASS.
function Assert-PresentPair($Before, $After, [string]$Name) {
    $b = Get-IpcState $Before; $a = Get-IpcState $After
    if ($b -ne 'Present') { Stop-Inconclusive ($Name + ': the snapshot before is not a valid Present IPC$ (' + (Describe-IpcRead $Before) + ')') }
    if ($a -eq 'Unreadable') { Stop-Inconclusive ($Name + ': the snapshot after is unreadable (' + (Describe-IpcRead $After) + ')') }
    if ($a -eq 'Absent') { Check $false ($Name + ': IPC$ is still Present after the operation') ('after=' + (Describe-IpcRead $After)); return $false }
    return $true
}
# R2-01: 2401/2404 are terminal for the app's own test cleanup. It was already attempted once; nothing may close that connection again.
function Get-CleanupOutcome($LogonResult) {
    $code = [int]$LogonResult.CleanupCode
    $terminal = [bool]$LogonResult.CleanupAttempted -and ($code -eq 2401 -or $code -eq 2404)
    [pscustomobject]@{ Code = $code; Terminal = $terminal; Done = ([bool]$LogonResult.CleanupAttempted -and ($code -eq 0 -or $code -eq 2250)); AppCleanupCalls = $(if ($LogonResult.CleanupAttempted) { 1 } else { 0 }) }
}

# ---------------------------------------------------------------- inputs
function Get-Input([string]$Name, [string]$Prompt, [string]$Default) {
    $v = [Environment]::GetEnvironmentVariable($Name)
    if (-not [string]::IsNullOrWhiteSpace($v)) { return $v.Trim() }
    $answer = Read-Host ($Prompt + ' [' + $Default + ']')
    if ([string]::IsNullOrWhiteSpace($answer)) { return $Default }
    return $answer.Trim()
}
function Read-Secret([string]$Prompt) {
    $s = Read-Host $Prompt -AsSecureString
    if ($s.Length -eq 0) { Stop-Inconclusive 'empty password: a blank password is never used' }
    $s.MakeReadOnly()
    return $s
}

# ---------------------------------------------------------------- native: NetUseEnum level 2 (ASCII-only source)
if (-not ('B04F1.NetUse' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
namespace B04F1 {
    public sealed class UseEntry { public string Remote; public string Local; public string User; public int Status; public int RefCount; public int UseCount; }
    public sealed class UseResult { public int Error; public List<UseEntry> Entries = new List<UseEntry>(); }
    public static class NetUse {
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct USE_INFO_2 {
            public string Local; public string Remote; public IntPtr Password; /* opaque pointer: never dereferenced, so the password is never copied */
            public int Status; public int AsgType; public int RefCount; public int UseCount;
            public string UserName; public string DomainName;
        }
        [DllImport("netapi32.dll", CharSet = CharSet.Unicode)]
        private static extern int NetUseEnum(string server, int level, out IntPtr buffer, int max, out int read, out int total, ref int resume);
        [DllImport("netapi32.dll")]
        private static extern int NetApiBufferFree(IntPtr buffer);
        public static UseResult Enum() {
            var result = new UseResult();
            int resume = 0, status;
            do {
                IntPtr buffer; int read, total;
                status = NetUseEnum(null, 2, out buffer, -1, out read, out total, ref resume);
                if (status != 0 && status != 234) { if (buffer != IntPtr.Zero) NetApiBufferFree(buffer); result.Error = status; result.Entries.Clear(); return result; }
                try {
                    int size = Marshal.SizeOf(typeof(USE_INFO_2));
                    for (int i = 0; i < read; i++) {
                        var item = (USE_INFO_2)Marshal.PtrToStructure(new IntPtr(buffer.ToInt64() + (long)i * size), typeof(USE_INFO_2));
                        result.Entries.Add(new UseEntry { Remote = item.Remote, Local = item.Local, User = item.UserName, Status = item.Status, RefCount = item.RefCount, UseCount = item.UseCount });
                    }
                } finally { if (buffer != IntPtr.Zero) NetApiBufferFree(buffer); }
            } while (status == 234);
            return result;
        }
    }
}
'@
}

# A snapshot of the connections to one server. IpcUseCount is -2 when NetUseEnum failed or the entry is absent-and-unreadable.
function Get-Snapshot([string]$Server) {
    $r = [B04F1.NetUse]::Enum()
    if ($r.Error -ne 0) { return [pscustomobject]@{ Ok = $false; Error = [int]$r.Error; IpcPresent = $false; IpcUseCount = -2; IpcRefCount = -2; Entries = @() } }
    $prefix = '\\' + $Server + '\'
    $mine = @($r.Entries | Where-Object { ([string]$_.Remote).StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) })
    $ipc = $mine | Where-Object { [string]$_.Remote -ieq ('\\' + $Server + '\IPC$') } | Select-Object -First 1
    [pscustomobject]@{
        Ok = $true; Error = 0; IpcPresent = [bool]$ipc
        IpcUseCount = $(if ($ipc) { [int]$ipc.UseCount } else { 0 }); IpcRefCount = $(if ($ipc) { [int]$ipc.RefCount } else { 0 })
        Entries = @($mine | ForEach-Object { [pscustomobject]@{ Remote = [string]$_.Remote; Local = [string]$_.Local; User = [string]$_.User; Status = [int]$_.Status; RefCount = [int]$_.RefCount; UseCount = [int]$_.UseCount } })
    }
}
function Format-Snapshot($S) {
    if (-not $S.Ok) { return ('NetUseEnum error ' + $S.Error + ' (IpcUseCount=-2)') }
    $parts = @($S.Entries | ForEach-Object { $_.Remote + ' user=' + $_.User + ' use=' + $_.UseCount + ' ref=' + $_.RefCount + $(if ($_.Local) { ' local=' + $_.Local } else { '' }) })
    return ('IPC$ ' + $(if ($S.IpcPresent) { 'Present use=' + $S.IpcUseCount + ' ref=' + $S.IpcRefCount } else { 'Absent' }) + ' | entries: ' + $(if ($parts.Count) { $parts -join '; ' } else { 'none' }))
}

# ---------------------------------------------------------------- harness
$created = New-Object System.Collections.ArrayList     # resources THIS process created, newest last
$script:LogPath = Join-Path ([IO.Path]::GetTempPath()) ('b04f1-' + $Case + '-' + $stamp + '.jsonl')
function Read-AppLog() {
    if (-not (Test-Path -LiteralPath $script:LogPath)) { return @() }
    @(Get-Content -LiteralPath $script:LogPath -Encoding UTF8 | Where-Object { $_ } | ForEach-Object { $_ | ConvertFrom-Json })
}
function Count-Calls([string]$Prefix) { @($script:Calls | Where-Object { $_ -like ($Prefix + '*') }).Count }

# The app code under test (this checkout), loaded at script scope so the recorders below take precedence over its functions.
. (Join-Path $repo 'App\PrinterConnect.Core.ps1')
Initialize-DeployConnectNative
# Recorders: they count how often the app reaches each side effect and never perform the dangerous ones.
$script:RealOpen = ${function:Open-DeployServerSession}
$script:RealClose = ${function:Close-DeployServerSession}
$script:RealLogon = ${function:Test-DeployServerLogon}
function Open-DeployServerSession([string]$Server, [string]$User, [Security.SecureString]$Password) { [void]$script:Calls.Add('open:' + $Server); & $script:RealOpen $Server $User $Password }
function Close-DeployServerSession([string]$Server) { [void]$script:Calls.Add('close:' + $Server); & $script:RealClose $Server }
function Test-DeployServerLogon([string]$Server, [string]$User, [Security.SecureString]$Password) {
    $r = & $script:RealLogon $Server $User $Password
    [void]$script:Calls.Add('logon:' + $Server + ':attempted=' + [bool]$r.LogonAttempted + ':cleanup=' + [bool]$r.CleanupAttempted)
    $r
}
function Save-DeployShareCredential([string]$Server, [string]$User, [Security.SecureString]$Password) { [void]$script:Calls.Add('credential-write:' + $Server); throw 'B04F1 harness: Credential Manager write refused' }
function Remove-DeployShareCredential([string]$Server) { [void]$script:Calls.Add('credential-delete:' + $Server); throw 'B04F1 harness: Credential Manager delete refused' }
function Install-DeployPrinterDriver([string]$Model, [string]$InfPath, [string]$LogPath) { [void]$script:Calls.Add('driver-install'); throw 'B04F1 harness: driver install refused' }
function Add-Printer { [void]$script:Calls.Add('add-printer'); throw 'B04F1 harness: Add-Printer refused' }

# Ownership (Architect R1 finding 2). A connection is registered for cleanup only when the snapshot taken immediately before the
# add shows the server holds no connection but those this process already created, and the snapshot taken immediately after shows
# exactly those plus the new one. This is inference, not proof: a process of the same logon session connecting to the same UNC
# between the two snapshots cannot be excluded, so run on an otherwise idle session / isolated VM. Ambiguous -> nothing is closed.
function Get-ServerOfUnc([string]$Unc) { return (($Unc -split '\\') | Where-Object { $_ })[0] }
function Get-ForeignEntries($Snapshot) {
    $owned = @($created | Where-Object { $_.Kind -eq 'Connection' } | ForEach-Object { [string]$_.Name })
    return @($Snapshot.Entries | Where-Object { $owned -notcontains $_.Remote })
}
function New-TestConnection([string]$Unc, [string]$User, [Security.SecureString]$Password) {
    $server = Get-ServerOfUnc $Unc
    $pre = Get-Snapshot $server
    if (-not $pre.Ok) { Stop-Inconclusive ('NetUseEnum failed (error ' + $pre.Error + ') right before creating ' + $Unc + '; nothing was created') }
    $foreignPre = Get-ForeignEntries $pre
    if ($foreignPre.Count -gt 0) { Stop-Inconclusive ('right before creating ' + $Unc + ' the server already has connection(s) this test did not create (' + (($foreignPre | ForEach-Object { $_.Remote }) -join ', ') + '); nothing was created and nothing of those is closed') }
    $code = [int][TechMaster.LanConnectNative]::OpenConnection($Unc, $User, $Password)
    if ($code -ne 0) { Stop-Inconclusive ('could not create the test connection ' + $Unc + ' as ' + $User + ' (Win32 ' + $code + '); nothing else was changed') }
    $post = Get-Snapshot $server
    $hasNew = $post.Ok -and @($post.Entries | Where-Object { $_.Remote -ieq $Unc }).Count -ge 1
    $foreignPost = $(if ($post.Ok) { Get-ForeignEntries $post | Where-Object { $_.Remote -ine $Unc } } else { @() })
    if (-not $hasNew -or @($foreignPost).Count -gt 0) {
        Stop-Inconclusive ('ownership of ' + $Unc + ' is ambiguous after creation (' + $(if ($post.Ok) { Format-Snapshot $post } else { 'NetUseEnum error ' + $post.Error }) + '); it is NOT registered for cleanup and is left in place, not forced')
    }
    [void]$created.Add([pscustomobject]@{ Kind = 'Connection'; Name = $Unc })
    Say ('SETUP created test connection ' + $Unc + ' as ' + $User + ' (ownership inferred: absent before, present after, no foreign entry; ' + (Format-Snapshot $post) + ')')
}
# Windows PowerShell 5.1: with ErrorActionPreference=Stop, redirected stderr of a native command throws. Judge by exit code.
function Invoke-Native([string]$File, [string[]]$ArgumentList) {
    $ErrorActionPreference = 'Continue'
    $all = @(& $File @ArgumentList 2>&1)
    $code = $LASTEXITCODE
    [pscustomobject]@{
        Code = $code
        Out = (@($all | Where-Object { $_ -isnot [Management.Automation.ErrorRecord] } | ForEach-Object { [string]$_ }) -join ' ')
        Text = (@($all | ForEach-Object { [string]$_ }) -join ' ')
    }
}
function New-TestDrive([string]$Letter, [string]$Unc) {
    $r = Invoke-Native 'net.exe' @('use', ($Letter + ':'), $Unc, '/persistent:no')
    if ($r.Code -ne 0) { Stop-Inconclusive ('could not map ' + $Letter + ': to ' + $Unc + ' (' + $r.Text + ')') }
    [void]$created.Add([pscustomobject]@{ Kind = 'Drive'; Name = $Letter + ':' })
    Say ('SETUP created test mapped drive ' + $Letter + ': -> ' + $Unc)
}
function Get-FreeLetter() {
    $used = @([IO.DriveInfo]::GetDrives() | ForEach-Object { $_.Name.Substring(0, 1).ToUpperInvariant() })
    # A remembered mapping (HKCU:\Network) may be invisible to this elevated session: never reuse its letter.
    $used += @(Get-ChildItem -LiteralPath 'HKCU:\Network' -ErrorAction SilentlyContinue | ForEach-Object { $_.PSChildName.ToUpperInvariant() })
    foreach ($l in 'V', 'W', 'X', 'Y', 'Z') { if ($used -notcontains $l) { return $l } }
    Stop-Inconclusive 'no free drive letter among V..Z'
}

$script:OpenFile = $null
$script:OpenFilePath = ''
$script:CleanupLeft = New-Object System.Collections.ArrayList
function Open-TestFile([string]$Root) {
    $first = $null
    try { $first = Get-ChildItem -LiteralPath $Root -File -ErrorAction Stop | Select-Object -First 1 } catch { }
    if ($first) {
        $script:OpenFile = New-Object System.IO.FileStream($first.FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
        $script:OpenFilePath = $first.FullName
        Say ('SETUP opened existing file for read (handle held by this test): ' + $first.Name)
        return
    }
    $name = Join-Path $Root ('B04F1-' + [guid]::NewGuid().ToString('N') + '.tmp')
    try { $script:OpenFile = New-Object System.IO.FileStream($name, [IO.FileMode]::CreateNew, [IO.FileAccess]::ReadWrite, [IO.FileShare]::ReadWrite, 4096, [IO.FileOptions]::DeleteOnClose) }
    catch { Stop-Inconclusive ('no readable file and no write access on ' + $Root + ' to create a test file: ' + $_.Exception.Message) }
    $script:OpenFile.WriteByte(65); $script:OpenFile.Flush()
    $script:OpenFilePath = $name
    [void]$created.Add([pscustomobject]@{ Kind = 'TempFile'; Name = $name })
    Say 'SETUP created a temporary test file (DeleteOnClose) and holds its handle'
}
function Test-OpenFileUsable() {
    if (-not $script:OpenFile) { return $false }
    try { [void]$script:OpenFile.Seek(0, [IO.SeekOrigin]::Begin); [void]$script:OpenFile.ReadByte(); return $true } catch { return $false }
}

# R2-01: 2401/2404 are terminal. The app's own non-forced cleanup already ran once; the connection is left in place and reported, and it
# is deliberately NOT registered in $created, so Invoke-Cleanup (and anything else) never issues a second close/disconnect for it.
function Complete-TerminalCleanup($Outcome, $Decision, $After, [string]$IpcUnc) {
    $script:TerminalCleanup = $true
    Say ('C5 terminal outcome: cleanup code ' + $Outcome.Code + '; cleanup calls so far = ' + $Outcome.AppCleanupCalls + '; no further close/disconnect will be issued for ' + $IpcUnc)
    if ((Get-IpcState $After) -eq 'Unreadable') { Stop-Inconclusive ('C5: IPC$ state after 2401/2404 is unreadable (' + (Describe-IpcRead $After) + ')') }
    Check ((Get-IpcState $After) -eq 'Present') 'C5: cleanup 2401/2404 -> the in-use IPC$ is preserved (Present), not forced' (Format-Snapshot $After)
    Check ($Decision.CleanupClass -like 'ATTENTION/*') 'C5: decision class is ATTENTION/*, never recorded as plain success' ('class=' + $Decision.CleanupClass)
    [void]$script:CleanupLeft.Add($IpcUnc)
    Add-NotRun 'C5 Diagnose/saved-path branches (they assume an Absent IPC$, not the state after 2401/2404)'
}
function Close-TestConnection([string]$Unc) {
    $script:NativeCloseCalls++
    return [int][TechMaster.LanConnectNative]::CloseConnection($Unc)
}
# Cleanup only what this process created, newest first, never forced.
function Invoke-Cleanup() {
    if ($script:OpenFile) { try { $script:OpenFile.Dispose() } catch { }; $script:OpenFile = $null }
    for ($i = $created.Count - 1; $i -ge 0; $i--) {
        $r = $created[$i]
        try {
            if ($r.Kind -eq 'Drive') {
                $n = Invoke-Native 'net.exe' @('use', $r.Name, '/delete')
                if ($n.Code -ne 0) { [void]$script:CleanupLeft.Add($r.Name) }
                Say ('CLEANUP ' + $r.Name + ' ' + $(if ($n.Code -eq 0) { 'REMOVED' } else { 'FAILED (left in place, not forced): ' + $n.Text }))
            } elseif ($r.Kind -eq 'Connection') {
                $code = Close-TestConnection $r.Name
                if (-not ($code -eq 0 -or $code -eq 2250)) { [void]$script:CleanupLeft.Add($r.Name) }
                Say ('CLEANUP ' + $r.Name + ' ' + $(if ($code -eq 0 -or $code -eq 2250) { 'REMOVED (Win32 ' + $code + ')' } else { 'FAILED (Win32 ' + $code + ', left in place, not forced)' }))
            } elseif ($r.Kind -eq 'TempFile') {
                Say ('CLEANUP temporary test file removed with its handle (DeleteOnClose)')
            }
        } catch { Say ('CLEANUP ' + $r.Name + ' FAILED: ' + $_.Exception.Message) }
    }
    $created.Clear()
}

function Assert-CleanBaseline([string]$Server) {
    $s = Get-Snapshot $Server
    Say ('BASELINE ' + (Format-Snapshot $s))
    if (-not $s.Ok) { Stop-Inconclusive ('NetUseEnum failed (error ' + $s.Error + ', IpcUseCount=-2): the state of the connections cannot be read, so no case runs') }
    if ($s.Entries.Count -gt 0) { Stop-Inconclusive ('the target server already has ' + $s.Entries.Count + ' connection(s) in this logon session; they are left untouched and not added to any cleanup list. Disconnect them yourself (not forced) and rerun') }
    return $s
}

# Credential identity (user name only, never the secret), installed printer drivers, and printer connections to the target.
function Get-SystemState([string]$Server, $Target) {
    $st = [pscustomobject]@{ Ok = $true; Error = ''; Saved = ''; Drivers = @(); Printers = @() }
    try {
        $st.Saved = [string](Get-DeployShareCredentialUser $Server)
        $st.Drivers = @(Get-DeployInstalledPrinterDrivers | ForEach-Object { [string]$_ } | Sort-Object)
        $st.Printers = @(Find-DeploySharedPrinterConnection $Target '' | ForEach-Object { [string]$_.Name } | Sort-Object)
    } catch { $st.Ok = $false; $st.Error = $_.Exception.GetBaseException().Message }
    return $st
}
function Format-SystemState($St) {
    if (-not $St.Ok) { return ('unreadable: ' + $St.Error) }
    return ('saved credential user=' + $(if ($St.Saved) { $St.Saved } else { 'none' }) + '; drivers=' + $St.Drivers.Count + ' [' + ($St.Drivers -join ' | ') + ']; printer connections=' + $St.Printers.Count + ' [' + ($St.Printers -join ' | ') + ']')
}
function Assert-StateUnchanged($Before, $After, [string]$Name) {
    Say ('State after: ' + (Format-SystemState $After))
    if (-not $After.Ok) { Add-Inconclusive ($Name + ': system state not readable after the case: ' + $After.Error); return }
    Check ($After.Saved -ceq $Before.Saved) ($Name + ': Credential Manager identity unchanged') ('before=' + $Before.Saved + ' after=' + $After.Saved)
    Check ((($After.Drivers -join '|') -ceq ($Before.Drivers -join '|'))) ($Name + ': driver inventory unchanged') ('before=' + $Before.Drivers.Count + ' after=' + $After.Drivers.Count)
    Check ((($After.Printers -join '|') -ceq ($Before.Printers -join '|'))) ($Name + ': printer connections unchanged') ('before=' + $Before.Printers.Count + ' after=' + $After.Printers.Count)
}

# Events App/PrinterConnect.Core.ps1 can emit (cross-checked against 0126ada) that mean a side effect happened.
# Families by prefix, plus the exact names outside those prefixes. Neutral events (not forbidden): session-gate, share-request,
# share-smb, logon-test, remote-query, scan, diagnosis.
$script:ForbiddenEventPattern = '^(driver-|rpc-|ip-|connect-)'
$script:ForbiddenEventNames = @('credential-saved', 'share-driver-failed', 'connected', 'port-added', 'port-rollback', 'printer-added', 'queue-failed', 'readback-mismatch', 'test-page')
function Test-ForbiddenAppEvent([string]$EventName) {
    if (-not $EventName) { return $false }
    return (($EventName -match $script:ForbiddenEventPattern) -or ($script:ForbiddenEventNames -contains $EventName))
}
function Assert-NoSideEffects([string]$Name) {
    Check ((Count-Calls 'credential-') -eq 0) ($Name + ': no Credential Manager write/delete') ('calls=' + (Count-Calls 'credential-'))
    Check ((Count-Calls 'driver-install') -eq 0) ($Name + ': no driver install') ''
    Check ((Count-Calls 'add-printer') -eq 0) ($Name + ': no Add-Printer') ''
    $events = @((Read-AppLog) | ForEach-Object { [string]$_.Event })
    $hits = @($events | Where-Object { Test-ForbiddenAppEvent $_ } | Select-Object -Unique)
    Check ($hits.Count -eq 0) ($Name + ': app log has no side-effect event (driver-*, rpc-*, ip-*, connect-*, credential-saved, share-driver-failed, connected, IP-printer path)') ($(if ($hits.Count -gt 0) { 'found: ' + ($hits -join ', ') } else { 'events seen: ' + (($events | Select-Object -Unique) -join ', ') }))
}

# ---------------------------------------------------------------- cases
function Invoke-Case() {
    $server = Get-Input 'B04F1_SERVER' 'Target server' 'KY-THUAT'
    $printerShare = Get-Input 'B04F1_PRINTER_SHARE' 'Printer share name on the server' 'TOSHIBA457'
    $printAccount = Get-Input 'B04F1_PRINT_ACCOUNT' 'Account used for the printer (no Guest)' 'print'
    $path = '\\' + $server + '\' + $printerShare
    $account = $printAccount
    $ipcUnc = '\\' + $server + '\IPC$'

    # identity / environment
    Say ('B04F1 ' + $Case + ' ' + $stamp + ' | ' + $env:COMPUTERNAME + ' | PS ' + $PSVersionTable.PSVersion + ' | server ' + $server)
    $head = (Invoke-Native 'git' @('-C', $repo, 'rev-parse', 'HEAD')).Out
    $dirty = (Invoke-Native 'git' @('-C', $repo, 'status', '--porcelain')).Out.Length -gt 0
    Say ('Repo HEAD ' + $head + ' | working tree ' + $(if ($dirty) { 'dirty' } else { 'clean' }))
    $admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    Say ('Elevated: ' + $admin + ' | OS ' + [Environment]::OSVersion.Version)
    if (-not $admin) { Stop-Inconclusive 'not elevated: run the runner from an Administrator Windows PowerShell 5.1' }
    $smb = $false
    try { $tcp = New-Object Net.Sockets.TcpClient; $iar = $tcp.BeginConnect($server, 445, $null, $null); $smb = $iar.AsyncWaitHandle.WaitOne(2000) -and $tcp.Connected; $tcp.Close() } catch { }
    Say ('Port 445 on ' + $server + ': ' + $smb)
    if (-not $smb) { Stop-Inconclusive ('port 445 on ' + $server + ' does not answer') }

    [void](Assert-CleanBaseline $server)
    if ($Case -eq 'Preflight') {
        $saved = ''
        try { $saved = [string](Get-DeployShareCredentialUser $server) } catch { $saved = '(unreadable: ' + $_.Exception.Message + ')' }
        Say ('Saved credential user for ' + $server + ' (name only, no secret): ' + $(if ($saved) { $saved } else { 'none' }))
        Say 'Preflight is read-only: nothing was created or changed.'
        return
    }

    $targetObj = ConvertFrom-DeployPrinterShare $path
    $stateBefore = Get-SystemState $server $targetObj
    Say ('State before: ' + (Format-SystemState $stateBefore))
    if (-not $stateBefore.Ok) { Stop-Inconclusive ('system state (Credential Manager user / driver inventory / printer connections) is not readable: ' + $stateBefore.Error) }
    $savedUser = $stateBefore.Saved

    try {
        switch ($Case) {
            'C1' {
                $pw = Read-Secret ('Password of ' + $printAccount + ' (used only to create the test IPC$ session)')
                New-TestConnection $ipcUnc $printAccount $pw
                $s0 = Get-Snapshot $server
                Check ($s0.Ok -and $s0.IpcPresent) 'C1 setup: IPC$ Present' (Format-Snapshot $s0)
                if (-not ($s0.Ok -and $s0.IpcPresent)) { return }
                # Isolated measurement: the query alone, nothing else between the two reads.
                $u1 = Get-Snapshot $server; $t1 = Get-Date
                $info = Get-DeployRemotePrinterInfo $server $printerShare
                $t2 = Get-Date; $u2 = Get-Snapshot $server
                Say ('QUERY result=' + $info.Status + ' kind=' + $info.Kind + ' code=' + $info.Code + ' start=' + $t1.ToString('o') + ' end=' + $t2.ToString('o'))
                Say ('UseCount before query: ' + $u1.IpcUseCount + ' | after query: ' + $u2.IpcUseCount)
                if (-not ($u1.Ok -and $u2.Ok -and $u1.IpcPresent -and $u2.IpcPresent) -or $u1.IpcUseCount -lt 0 -or $u2.IpcUseCount -lt 0) { Stop-Inconclusive ('UseCount could not be isolated: both snapshots must be readable with IPC$ Present (before: ' + (Format-Snapshot $u1) + ' | after: ' + (Format-Snapshot $u2) + ')') }
                Check ($u2.IpcUseCount -eq $u1.IpcUseCount) 'C1: the remote query alone does not change IPC$ UseCount' ('before=' + $u1.IpcUseCount + ' after=' + $u2.IpcUseCount + ' refcount ' + $u1.IpcRefCount + '->' + $u2.IpcRefCount)
                Check ($u2.IpcPresent) 'C1: IPC$ still Present after the query' ''
                # Diagnose (typed password) on Present: reports PRE_EXISTING / VALIDATION_SKIPPED, no logon, no add/close.
                $typed = Read-Secret 'Typed password for the Diagnose attempt (any value: it must NOT be tested or saved)'
                $d0 = Get-Snapshot $server
                $checks = @(Get-DeploySharePrinterDiagnosis $path $account $typed)
                $d1 = Get-Snapshot $server
                $text = ($checks | ForEach-Object { [string]$_.Text }) -join ' || '
                Say ('DIAGNOSE message: ' + $text)
                Check ($text -match 'PRE_EXISTING / VALIDATION_SKIPPED') 'C1: Diagnose reports PRE_EXISTING / VALIDATION_SKIPPED' ''
                Check ((Count-Calls 'open:') -eq 0 -and (Count-Calls 'close:') -eq 0 -and (Count-Calls 'logon:') -eq 0) 'C1: Diagnose made no open/close/logon call' ('calls=' + ($script:Calls -join ','))
                Check ($d1.IpcPresent -and $d1.IpcUseCount -eq $d0.IpcUseCount) 'C1: Diagnose left IPC$ and UseCount unchanged' ('before=' + $d0.IpcUseCount + ' after=' + $d1.IpcUseCount)
                Assert-NoSideEffects 'C1'
            }
            'C2' { Invoke-PresentApply $server $printAccount $ipcUnc $path 1 'C2' }
            'C7' { Invoke-PresentApply $server $printAccount $ipcUnc $path 3 'C7' }
            'C3' {
                $dataShare = Get-Input 'B04F1_DATA_SHARE' 'Non-printer share on the server (for the mapped drive)' 'Data'
                $pw = Read-Secret ('Password of ' + $printAccount)
                New-TestConnection $ipcUnc $printAccount $pw
                New-TestConnection ('\\' + $server + '\' + $dataShare) $printAccount $pw
                $letter = Get-FreeLetter
                New-TestDrive $letter ('\\' + $server + '\' + $dataShare)
                Open-TestFile ($letter + ':\')
                $a0 = Get-Snapshot $server
                Say ('Before: ' + (Format-Snapshot $a0))
                if ((Get-IpcState $a0) -ne 'Present') { Stop-Inconclusive ('C3 setup: IPC$ is not a valid Present with mapped drive and open file (' + (Describe-IpcRead $a0) + ')') }
                Check ((Test-Path -LiteralPath ($letter + ':\')) -and (Test-OpenFileUsable)) 'C3 setup: drive reachable and handle usable' ''
                $typed = Read-Secret 'Typed password for the Diagnose/Apply attempts (must NOT be tested or saved)'
                # Amendment C: the query alone again, now with the mapped drive and the open handle present.
                $q0 = Get-Snapshot $server
                $info = Get-DeployRemotePrinterInfo $server $printerShare
                $q1 = Get-Snapshot $server
                Say ('QUERY result=' + $info.Status + ' code=' + $info.Code + ' at=' + (Get-Date).ToString('o') + ' | UseCount before=' + $q0.IpcUseCount + ' after=' + $q1.IpcUseCount)
                if (Assert-PresentPair $q0 $q1 'C3 query') {
                    Check ($q1.IpcUseCount -eq $q0.IpcUseCount) 'C3: the remote query alone does not change IPC$ UseCount' ('before=' + $q0.IpcUseCount + ' after=' + $q1.IpcUseCount)
                }
                Check ((Test-Path -LiteralPath ($letter + ':\')) -and (Test-OpenFileUsable)) 'C3: drive and handle usable after the query' ''
                $checks = @(Get-DeploySharePrinterDiagnosis $path $account $typed)
                Say ('DIAGNOSE message: ' + (($checks | ForEach-Object { [string]$_.Text }) -join ' || '))
                $thrown = ''
                try { [void](Connect-DeploySharedPrinter $path $account $typed '' '' $false $false $script:LogPath) } catch { $thrown = $_.Exception.GetBaseException().Message }
                Say ('APPLY message: ' + $thrown)
                $a1 = Get-Snapshot $server
                Say ('After: ' + (Format-Snapshot $a1))
                Check ($thrown -match 'PRE_EXISTING / VALIDATION_SKIPPED') 'C3: Apply stopped with PRE_EXISTING / VALIDATION_SKIPPED' ''
                if (Assert-PresentPair $a0 $a1 'C3 Apply') {
                    Check ($a1.IpcUseCount -eq $a0.IpcUseCount) 'C3: IPC$ UseCount unchanged' ('before=' + $a0.IpcUseCount + ' after=' + $a1.IpcUseCount)
                }
                Check ((Test-Path -LiteralPath ($letter + ':\')) -and (Test-OpenFileUsable)) 'C3: mapped drive and open handle still usable' ''
                Check ((Count-Calls 'open:') -eq 0 -and (Count-Calls 'close:') -eq 0) 'C3: no app open/close' ('calls=' + ($script:Calls -join ','))
                Check (-not ($script:Calls -like 'logon:*attempted=True*')) 'C3: no logon attempted' ''
                Assert-NoSideEffects 'C3'
            }
            'C4' {
                $dataShare = Get-Input 'B04F1_DATA_SHARE' 'Non-printer share on the server (for the other-account connection)' 'Data'
                $shareAccount = Get-Input 'B04F1_SHARE_ACCOUNT' 'Different account for that share (not the printer account)' 'share'
                if ($shareAccount -ieq $printAccount) { Stop-Inconclusive 'Case D needs two different accounts' }
                $spw = Read-Secret ('Password of ' + $shareAccount)
                $dataUnc = '\\' + $server + '\' + $dataShare
                New-TestConnection $dataUnc $shareAccount $spw
                $letter = Get-FreeLetter
                New-TestDrive $letter $dataUnc
                Open-TestFile ($letter + ':\')
                $c0 = Get-Snapshot $server
                Say ('Before: ' + (Format-Snapshot $c0))
                if (-not (Assert-IpcAbsent $c0 'C4 setup: IPC$ Absent while another share is connected')) { return }
                $ppw = Read-Secret ('Password of ' + $printAccount + ' (typed for the Apply attempt)')
                $thrown = ''
                try { [void](Connect-DeploySharedPrinter $path $printAccount $ppw '' '' $false $false $script:LogPath) } catch { $thrown = $_.Exception.GetBaseException().Message }
                Say ('APPLY message: ' + $thrown)
                $c1 = Get-Snapshot $server
                Say ('After: ' + (Format-Snapshot $c1))
                $logon = @((Read-AppLog) | Where-Object { [string]$_.Event -eq 'logon-test' }) | Select-Object -First 1
                $raw = $(if ($logon) { [string]$logon.Data.LogonCode } else { 'no logon-test event' })
                Say ('RAW logon code from the app log: ' + $raw)
                Check ($raw -eq '1219') 'C4: raw logon code is 1219' ('observed=' + $raw)
                Check ($thrown -match '1219' -and $thrown -match 'Xung') 'C4: same-server credential conflict message (1219)' ''
                Check (-not ($thrown -match 'sai mật khẩu|không có máy in|offline')) 'C4: not reported as bad password / missing printer / server offline' ''
                Check ((Test-Path -LiteralPath ($letter + ':\')) -and (Test-OpenFileUsable)) 'C4: mapped drive and open handle still usable' ''
                $dataBefore = @($c0.Entries | Where-Object { $_.Remote -ieq $dataUnc } | Select-Object -First 1)
                $dataAfter = @($c1.Entries | Where-Object { $_.Remote -ieq $dataUnc } | Select-Object -First 1)
                Check ($dataAfter.Count -eq 1 -and $dataAfter[0].User -ieq $dataBefore[0].User) 'C4: the other-share connection and its account are unchanged' ('before user=' + $dataBefore[0].User + ' after user=' + $(if ($dataAfter.Count) { $dataAfter[0].User } else { 'gone' }))
                [void](Assert-IpcAbsent $c1 'C4: no IPC$ left behind')
                Check ((Count-Calls 'close:') -eq 0) 'C4: the app closed no session' ''
                Assert-NoSideEffects 'C4'
            }
            'C5' {
                $pw = Read-Secret ('Password of ' + $printAccount + ' (typed credential, Absent path)')
                $b = Get-Snapshot $server
                if (-not (Assert-IpcAbsent $b 'C5 setup: IPC$ Absent')) { return }
                # Authentication + cleanup contract (no Credential Manager write is reachable from here).
                $r = Test-DeployServerLogon $server $printAccount $pw
                Say ('logon: attempted=' + $r.LogonAttempted + ' code=' + $r.LogonCode + ' cleanupAttempted=' + $r.CleanupAttempted + ' cleanupCode=' + $r.CleanupCode + ' preExisting=' + $r.PreExisting + ' ownership=' + $r.OwnershipCode)
                $dec = Get-DeployPrinterLogonDecision $r
                Say ('decision: class=' + $dec.CleanupClass + ' save=' + $dec.SaveCredential + ' continue=' + $dec.ContinueSetup)
                Check ($r.LogonAttempted -and [int]$r.LogonCode -eq 0) 'C5: authentication succeeded on an Absent IPC$' ('code=' + $r.LogonCode)
                $out = Get-CleanupOutcome $r
                $cc = $out.Code
                Check ($r.CleanupAttempted -and (@(0, 2250, 2401, 2404) -contains $cc)) 'C5: exactly one non-forced cleanup, code in the 0/2250/2401/2404 semantics' ('code=' + $cc + ' class=' + $dec.CleanupClass + ' appCleanupCalls=' + $out.AppCleanupCalls)
                $after1 = Get-Snapshot $server
                if ($out.Done) {
                    [void](Assert-IpcAbsent $after1 'C5: cleanup 0/2250 -> IPC$ Absent again')
                    # Diagnose with the typed password on Absent: open, query, close once.
                    $script:Calls.Clear()
                    $checks = @(Get-DeploySharePrinterDiagnosis $path $printAccount $pw)
                    $text = ($checks | ForEach-Object { [string]$_.Text }) -join ' || '
                    Say ('DIAGNOSE message: ' + $text)
                    Check ((Count-Calls 'open:') -eq 1 -and (Count-Calls 'close:') -eq 1) 'C5: Diagnose opened and closed the session once each' ('calls=' + ($script:Calls -join ','))
                    $after2 = Get-Snapshot $server
                    [void](Assert-IpcAbsent $after2 'C5: IPC$ Absent again after Diagnose')
                    Check ($text -match 'thành công') 'C5: Diagnose reports a successful logon' ''
                    if ($savedUser) {
                        $script:Calls.Clear()
                        $saved = @(Get-DeploySharePrinterDiagnosis $path '' $null)
                        Say ('DIAGNOSE saved message: ' + (($saved | ForEach-Object { [string]$_.Text }) -join ' || '))
                        Check ((Count-Calls 'open:') -eq 0 -and (Count-Calls 'close:') -eq 0) 'C5: saved-password Diagnose made no open/close' ('saved user=' + $savedUser)
                    } else {
                        Add-NotRun 'C5 saved-password path (no saved credential exists for this server and this harness never writes one)'
                    }
                } elseif ($out.Terminal) {
                    # 2401/2404: Windows did not finish the disconnect because the connection is in use. That is the contract, not a failure.
                    Complete-TerminalCleanup $out $dec $after1 $ipcUnc
                } else {
                    Check $false 'C5: cleanup result is outside the 0/2250/2401/2404 semantics' ('code=' + $cc + ' attempted=' + $r.CleanupAttempted)
                }
                Add-NotRun 'C5 full Apply on Absent (F5 DEFERRED: it would write/replace a Credential Manager entry and add a printer on this machine); only the Absent authentication and cleanup contract is covered'
                Assert-NoSideEffects 'C5'
            }
        }
        Assert-StateUnchanged $stateBefore (Get-SystemState $server $targetObj) $Case
    } finally {
        Invoke-Cleanup
        if ($script:TerminalCleanup) { Check ($script:NativeCloseCalls -eq 0) 'C5: no second cleanup call after 2401/2404 (harness close calls = 0; app cleanup calls = 1)' ('harnessCloseCalls=' + $script:NativeCloseCalls) }
        $z = Get-Snapshot $server
        Say ('FINAL ' + (Format-Snapshot $z))
        $unexpected = @($z.Entries | Where-Object { ($script:CleanupLeft -notcontains $_.Remote) -and ($script:CleanupLeft -notcontains $_.Local) })
        if ($z.Ok -and $z.Entries.Count -gt $unexpected.Count) { Say ('NOTE ' + ($z.Entries.Count - $unexpected.Count) + ' connection(s) remain because a non-forced close was refused; they are reported above and left in place') }
        if ($z.Ok) { Check ($unexpected.Count -eq 0) 'Final: no unexpected connection to the target server is left by this test' '' }
        else { Add-Inconclusive ('Final: the connections to the target server cannot be read (' + (Describe-IpcRead $z) + ')') }
    }
}

function Invoke-PresentApply([string]$Server, [string]$PrintAccount, [string]$IpcUnc, [string]$Path, [int]$Rounds, [string]$Name) {
    $pw = Read-Secret ('Password of ' + $PrintAccount + ' (used only to create the test IPC$ session)')
    New-TestConnection $IpcUnc $PrintAccount $pw
    $s0 = Get-Snapshot $Server
    Say ('Before: ' + (Format-Snapshot $s0))
    Check ($s0.Ok -and $s0.IpcPresent) ($Name + ' setup: IPC$ Present') ''
    if (-not ($s0.Ok -and $s0.IpcPresent)) { return }
    $typed = Read-Secret 'Typed password for the Apply attempts (must NOT be tested or saved)'
    for ($i = 1; $i -le $Rounds; $i++) {
        foreach ($mode in 'typed', 'saved') {
            $thrown = ''
            $arg = $(if ($mode -eq 'typed') { $typed } else { $null })
            $acct = $(if ($mode -eq 'typed') { $PrintAccount } else { '' })
            try { [void](Connect-DeploySharedPrinter $Path $acct $arg '' '' $false $false $script:LogPath) } catch { $thrown = $_.Exception.GetBaseException().Message }
            Say ('APPLY message: ' + $thrown)
            $s = Get-Snapshot $Server
            Check ($thrown -match 'PRE_EXISTING / VALIDATION_SKIPPED') ($Name + ' round ' + $i + ' ' + $mode + ': Apply stopped before credential write, driver and Add-Printer') ''
            Check ($s.IpcPresent -and $s.IpcUseCount -eq $s0.IpcUseCount) ($Name + ' round ' + $i + ' ' + $mode + ': IPC$ still Present, UseCount unchanged') ('before=' + $s0.IpcUseCount + ' now=' + $s.IpcUseCount + ' refcount ' + $s0.IpcRefCount + '->' + $s.IpcRefCount)
        }
    }
    Check ((Count-Calls 'open:') -eq 0 -and (Count-Calls 'close:') -eq 0) ($Name + ': the app made no add/close/disconnect') ('calls=' + ($script:Calls -join ','))
    Check (-not ($script:Calls -like 'logon:*attempted=True*')) ($Name + ': no logon attempted') ''
    Assert-NoSideEffects $Name
}

# ---------------------------------------------------------------- main
if ($LoadOnly) { return }
$exit = 1
$errored = $false
try {
    Invoke-Case
} catch {
    if ($_.Exception.Message -ne 'INCONCLUSIVE') { Say ('ERROR ' + $_.Exception.Message); $errored = $true }
} finally {
    $class = Get-ResultClass $script:Failures.Count $script:InconclusiveReasons.Count $errored
    $exit = $class.Exit
    # Account, server and path names only; the app never logs a password.
    try { if (Test-Path -LiteralPath $script:LogPath) { Get-Content -LiteralPath $script:LogPath -Encoding UTF8 | ForEach-Object { Say ('APPLOG ' + $_) } } } catch { Say ('APPLOG unreadable: ' + $_.Exception.Message) }
    Say ''
    Say (Format-ResultLine $Case $class $script:Failures $script:InconclusiveReasons $script:NotRun)
    $dir = [Environment]::GetEnvironmentVariable('B04F1_EVIDENCE_DIR')
    if ($dir -and (Test-Path -LiteralPath $dir)) {
        try {
            $obj = [ordered]@{ Case = $Case; Verdict = $class.Verdict; Exit = $exit; Time = (Get-Date).ToString('o'); Machine = $env:COMPUTERNAME; Rows = @($script:Rows); AppLog = @(Read-AppLog) }
            [IO.File]::WriteAllText((Join-Path $dir ($Case + '-' + $stamp + '.json')), ($obj | ConvertTo-Json -Depth 6), (New-Object System.Text.UTF8Encoding($true)))
        } catch { Write-Host ('evidence file not written: ' + $_.Exception.Message) }
    }
    try { if (Test-Path -LiteralPath $script:LogPath) { Remove-Item -LiteralPath $script:LogPath -Force } } catch { }
}
exit $exit
