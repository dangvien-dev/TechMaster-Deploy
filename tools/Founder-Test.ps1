<#
.SYNOPSIS
    Founder Verification Runner (FOUNDER-TEST-01): 1 command -> 1 evidence package.

.DESCRIPTION
    Runs the steps of a data-only Work Item profile (tools/profiles/<WorkItem>.psd1) against a
    TechMaster-Deploy checkout and writes one unique evidence directory:
        <OutputRoot>\<WorkItem>-<yyyyMMdd-HHmmss>\
            transcript.log      complete Start-Transcript log
            environment.json    repository / machine / PowerShell / elevation metadata
            profile.psd1        copy of the profile that was used
            steps\<Id>.log      stdout+stderr of each executed step
            summary.json        machine-readable per-step results
            summary.txt         the concise summary that is also copied to the clipboard
            manifest.sha256     SHA-256 of every file above (not of itself)

    Gates (never bypassed, never inferred from the profile):
      * Elevation: each step declares Admin, NonAdmin or Any. Elevation is detected once; a step
        whose requirement is not met is NOT RUN with a reason. The runner never relaunches itself.
      * Mutating: a Mutating step runs only with -AllowMutating AND an interactive YES typed by the
        Founder immediately before that step. Otherwise it is NOT RUN.
      * Manual steps are never executed and are recorded as NOT RUN or DEFERRED, never PASS.

    -TargetSha <sha>: the clone given by -RepoRoot is never checked out. The runner creates a
    temporary detached git worktree of <sha> under %TEMP%, runs every step there, and in `finally`
    removes that worktree (it owns it) and verifies that the clone's branch, HEAD, tracked status
    and HEAD reflog are unchanged. Drift in the clone is reported (SKIPPED_DRIFT), never overwritten.

    Exit codes: 0 PASS | 1 FAIL (a required executed step failed) | 2 BLOCKED (precondition:
    repository, profile, SHA, clean tree, evidence collision, transcript) | 3 evidence integrity
    could not be established | 4 INCOMPLETE (no failure, but a required step was NOT RUN/DEFERRED) |
    5 CLEANUP_FAILED (temporary worktree not removed, or the clone is not in its starting state;
    takes precedence over every other result).

    Windows PowerShell 5.1 compatible. Steps run in a child Windows PowerShell 5.1 process
    (powershell.exe -NoProfile -ExecutionPolicy Bypass -File <tracked repo script> <arguments>).
    No Invoke-Expression; scripts must be tracked by git in the target repository.

.EXAMPLE
    & .\tools\Founder-Test.ps1 -WorkItem B04 -RepoRoot D:\Projects\TechMaster-Deploy -ExpectedSha cca5c34541ce33d1f5a1bcae24c53412cd6421e2

.EXAMPLE
    & .\tools\Founder-Test.ps1 -WorkItem B04 -RepoRoot D:\Projects\TechMaster-Deploy -TargetSha cca5c34541ce33d1f5a1bcae24c53412cd6421e2

.EXAMPLE
    & .\tools\Founder-Test.ps1 -VerifyManifest D:\Projects\TechMaster-Deploy\_verification-output\B04-20261211-210000
#>
[CmdletBinding()]
param(
    [string]$WorkItem,
    [string]$RepoRoot,
    [string]$ExpectedSha,
    [string]$OutputRoot,
    [switch]$AllowMutating,
    [string]$TargetSha,
    [string]$VerifyManifest
)

$script:FtRunnerVersion = '1.0'
$script:FtStatusPass = 'PASS'
$script:FtStatusFail = 'FAIL'
$script:FtStatusNotRun = 'NOT RUN'
$script:FtStatusDeferred = 'DEFERRED'
$script:FtLayers = @('STATIC_SOURCE', 'MOCK/UNIT', 'CI/INTEGRATION', 'WINDOWS_VM', 'REAL_MACHINE')
$script:FtTopKeys = @('SchemaVersion', 'WorkItem', 'Title', 'Reference', 'RepositoryIdentity', 'RequiredFiles', 'RequireCleanTree', 'ProductCodeSha', 'ProductPaths', 'Steps')
$script:FtStepKeys = @('Id', 'Title', 'Kind', 'Mode', 'Elevation', 'Required', 'Layer', 'Script', 'Arguments', 'Sta', 'Interactive', 'ExpectedExitCode', 'Impact', 'Disposition', 'Owner', 'Reason', 'Reference', 'Environment')
$script:FtScriptOnlyKeys = @('Script', 'Arguments', 'Sta', 'Interactive', 'ExpectedExitCode')
$script:FtManifestName = 'manifest.sha256'

function Get-FtUtf8 { New-Object System.Text.UTF8Encoding($false) }

function Write-FtText([string]$Path, [string]$Text) {
    [System.IO.File]::WriteAllText($Path, $Text, (Get-FtUtf8))
}

function Get-FtNow { (Get-Date).ToString('o') }

function Test-FtSha([string]$Value) { return ($Value -cmatch '^[0-9a-f]{40}$') }

function Test-FtRelativePath([string]$Value) {
    if (-not $Value -or $Value -notmatch '^[A-Za-z0-9_.-]+(/[A-Za-z0-9_.-]+)*$') { return $false }
    foreach ($part in ($Value -split '/')) { if ($part -eq '.' -or $part -eq '..') { return $false } }
    return $true
}

function Get-FtFileSha256([string]$Path) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $stream = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
    try { $bytes = $sha.ComputeHash($stream) } finally { $stream.Dispose(); $sha.Dispose() }
    return (($bytes | ForEach-Object { $_.ToString('x2') }) -join '')
}

function Get-FtFullPath([string]$Path) {
    return [System.IO.Path]::GetFullPath($Path).TrimEnd([char[]]@([System.IO.Path]::DirectorySeparatorChar, [System.IO.Path]::AltDirectorySeparatorChar))
}

function Test-FtSamePath([string]$A, [string]$B) {
    return [string]::Equals((Get-FtFullPath $A), (Get-FtFullPath $B), [System.StringComparison]::OrdinalIgnoreCase)
}

function Hide-FtUrlCredential([string]$Url) {
    if (-not $Url) { return $Url }
    return ($Url -replace '://[^/@\s]+@', '://')
}

# Runs git with an explicit argument array; never throws on a nonzero exit code.
function Invoke-FtGit([string]$Root, [string[]]$GitArgs) {
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $global:LASTEXITCODE = -999999
    $lines = @()
    try {
        $lines = @(& git -C $Root @GitArgs 2>&1 | ForEach-Object {
            if ($_ -is [System.Management.Automation.ErrorRecord]) { $_.Exception.Message } else { [string]$_ }
        })
        $code = $LASTEXITCODE
    } catch {
        $lines = @($_.Exception.Message)
        $code = -1
    } finally {
        $ErrorActionPreference = $prev
    }
    if ($code -eq -999999) { $code = -1 }
    return [pscustomobject]@{ Code = $code; Lines = $lines; Text = (($lines -join "`n").Trim()) }
}

# ----------------------------------------------------------------------------------------------
# Profile
# ----------------------------------------------------------------------------------------------

function Read-FtProfile([string]$Path) {
    if (-not $Path -or -not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "Profile not found: $Path" }
    if ([System.IO.Path]::GetExtension($Path) -ne '.psd1') { throw "Profile must be a .psd1 data file: $Path" }
    # Import-PowerShellDataFile accepts only the restricted data language (no commands, no variables
    # except $true/$false/$null); anything else is rejected before a step can run.
    try { return (Import-PowerShellDataFile -LiteralPath $Path -ErrorAction Stop) }
    catch { throw ('Profile is not a valid data-only .psd1: ' + $_.Exception.Message) }
}

function Test-FtStringValue($Value) { return ($Value -is [string] -and $Value.Trim().Length -gt 0) }

# Returns a list of schema errors. Empty list = valid. Does not touch the repository.
function Test-FtProfile($Data, [string]$ExpectedWorkItem) {
    $errors = New-Object System.Collections.Generic.List[string]
    if (-not ($Data -is [hashtable])) { $errors.Add('profile root must be a hashtable'); return ,$errors }
    foreach ($key in $Data.Keys) { if ($script:FtTopKeys -cnotcontains $key) { $errors.Add("unknown top-level key '$key'") } }
    if ($Data.SchemaVersion -ne 1 -or -not ($Data.SchemaVersion -is [int])) { $errors.Add('SchemaVersion must be 1') }
    if (-not (Test-FtStringValue $Data.WorkItem) -or $Data.WorkItem -cnotmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$') { $errors.Add('WorkItem must match ^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$') }
    elseif ($ExpectedWorkItem -and $Data.WorkItem -cne $ExpectedWorkItem) { $errors.Add("WorkItem '$($Data.WorkItem)' does not match profile name '$ExpectedWorkItem'") }
    if (-not (Test-FtStringValue $Data.Title)) { $errors.Add('Title is required') }
    if ($Data.ContainsKey('Reference') -and -not (Test-FtStringValue $Data.Reference)) { $errors.Add('Reference must be a non-empty string') }
    if ($Data.ContainsKey('RepositoryIdentity') -and -not (Test-FtStringValue $Data.RepositoryIdentity)) { $errors.Add('RepositoryIdentity must be a non-empty string') }
    if ($Data.ContainsKey('RequireCleanTree') -and -not ($Data.RequireCleanTree -is [bool])) { $errors.Add('RequireCleanTree must be $true or $false') }
    $required = @($Data.RequiredFiles)
    if (-not $Data.ContainsKey('RequiredFiles') -or $required.Count -eq 0) { $errors.Add('RequiredFiles must list at least one file') }
    foreach ($f in $required) { if (-not ($f -is [string]) -or -not (Test-FtRelativePath $f)) { $errors.Add("RequiredFiles entry is not a safe repo-relative path: '$f'") } }
    $hasSha = $Data.ContainsKey('ProductCodeSha'); $hasPaths = $Data.ContainsKey('ProductPaths')
    if ($hasSha -ne $hasPaths) { $errors.Add('ProductCodeSha and ProductPaths must be given together') }
    if ($hasSha -and -not (Test-FtSha ([string]$Data.ProductCodeSha))) { $errors.Add('ProductCodeSha must be a full 40-character lowercase SHA') }
    if ($hasPaths) {
        $pp = @($Data.ProductPaths)
        if ($pp.Count -eq 0) { $errors.Add('ProductPaths must not be empty') }
        foreach ($p in $pp) { if (-not ($p -is [string]) -or -not (Test-FtRelativePath $p)) { $errors.Add("ProductPaths entry is not a safe repo-relative path: '$p'") } }
    }

    $steps = @($Data.Steps)
    if (-not $Data.ContainsKey('Steps') -or $steps.Count -eq 0) { $errors.Add('Steps must contain at least one step'); return ,$errors }
    $ids = @{}
    $index = 0
    foreach ($step in $steps) {
        $index++
        $label = "step #$index"
        if (-not ($step -is [hashtable])) { $errors.Add("$label must be a hashtable"); continue }
        foreach ($key in $step.Keys) { if ($script:FtStepKeys -cnotcontains $key) { $errors.Add("$label has unknown key '$key'") } }
        $id = $step.Id
        if (-not ($id -is [string]) -or $id -cnotmatch '^[A-Z0-9][A-Z0-9-]{0,39}$') { $errors.Add("$label Id must match ^[A-Z0-9][A-Z0-9-]{0,39}$") }
        else {
            $label = "step $id"
            if ($ids.ContainsKey($id)) { $errors.Add("duplicate step Id '$id'") } else { $ids[$id] = $true }
        }
        if (-not (Test-FtStringValue $step.Title)) { $errors.Add("$label Title is required") }
        if (@('Script', 'Manual') -cnotcontains $step.Kind) { $errors.Add("$label Kind must be Script or Manual") }
        if (@('ReadOnly', 'Mutating') -cnotcontains $step.Mode) { $errors.Add("$label Mode must be ReadOnly or Mutating") }
        if (@('Admin', 'NonAdmin', 'Any') -cnotcontains $step.Elevation) { $errors.Add("$label Elevation must be Admin, NonAdmin or Any") }
        if (-not ($step.Required -is [bool])) { $errors.Add("$label Required must be `$true or `$false") }
        if ($script:FtLayers -cnotcontains $step.Layer) { $errors.Add("$label Layer must be one of " + ($script:FtLayers -join ', ')) }
        foreach ($k in @('Impact', 'Owner', 'Reason', 'Reference', 'Environment')) {
            if ($step.ContainsKey($k) -and -not (Test-FtStringValue $step[$k])) { $errors.Add("$label $k must be a non-empty string") }
        }
        if ($step.Mode -ceq 'Mutating' -and -not (Test-FtStringValue $step.Impact)) { $errors.Add("$label is Mutating and must describe its Impact") }
        if ($step.Kind -ceq 'Script') {
            if ($step.ContainsKey('Disposition')) { $errors.Add("$label Script steps must not declare Disposition") }
            if (-not ($step.Script -is [string]) -or -not (Test-FtRelativePath $step.Script) -or -not $step.Script.EndsWith('.ps1', [System.StringComparison]::OrdinalIgnoreCase)) {
                $errors.Add("$label Script must be a safe repo-relative .ps1 path")
            }
            foreach ($b in @('Sta', 'Interactive')) { if ($step.ContainsKey($b) -and -not ($step[$b] -is [bool])) { $errors.Add("$label $b must be `$true or `$false") } }
            if ($step.ContainsKey('ExpectedExitCode') -and -not ($step.ExpectedExitCode -is [int])) { $errors.Add("$label ExpectedExitCode must be an integer") }
            if ($step.ContainsKey('Arguments')) {
                foreach ($a in @($step.Arguments)) {
                    if (-not ($a -is [string]) -or $a.Length -eq 0 -or $a.Length -gt 256 -or $a -match '["\x00-\x1f]') { $errors.Add("$label has an unsafe argument") }
                    elseif ($a -match '(?i)^-*(password|passwd|pwd|pass|secret|token|apikey|credential|cred)$') { $errors.Add("$label must not pass secrets on the command line ('$a')") }
                }
            }
        } elseif ($step.Kind -ceq 'Manual') {
            foreach ($k in $script:FtScriptOnlyKeys) { if ($step.ContainsKey($k)) { $errors.Add("$label Manual steps must not declare $k") } }
            if (@('NOT RUN', 'DEFERRED') -cnotcontains $step.Disposition) { $errors.Add("$label Manual Disposition must be 'NOT RUN' or 'DEFERRED'") }
            if (-not (Test-FtStringValue $step.Owner)) { $errors.Add("$label Manual steps need an Owner") }
            if (-not (Test-FtStringValue $step.Reason)) { $errors.Add("$label Manual steps need a Reason") }
        }
    }
    return ,$errors
}

# ----------------------------------------------------------------------------------------------
# Repository
# ----------------------------------------------------------------------------------------------

# Returns a list of errors about the target repository identity and the profile's script paths.
# -IdentityOnly checks git top level and origin only (used for the source clone in -TargetSha mode).
function Test-FtRepository([string]$Root, $Data, [switch]$IdentityOnly) {
    $errors = New-Object System.Collections.Generic.List[string]
    if (-not $Root -or -not (Test-Path -LiteralPath $Root -PathType Container)) { $errors.Add("repository root not found: $Root"); return ,$errors }
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { $errors.Add('git is not available in PATH'); return ,$errors }
    $top = Invoke-FtGit $Root @('rev-parse', '--show-toplevel')
    if ($top.Code -ne 0 -or -not $top.Text) { $errors.Add("not a git repository: $Root"); return ,$errors }
    # --show-prefix is empty only at the top level; no path-string comparison (8.3 short names, case).
    $prefix = Invoke-FtGit $Root @('rev-parse', '--show-prefix')
    if ($prefix.Code -ne 0 -or $prefix.Text) { $errors.Add("RepoRoot must be the repository top level ($($top.Text)), not $Root"); return ,$errors }
    if ((Get-Item -LiteralPath $Root -Force).Attributes -band [System.IO.FileAttributes]::ReparsePoint) { $errors.Add('repository root must not be a symbolic link or junction') }
    if ($Data.RepositoryIdentity) {
        $origin = Invoke-FtGit $Root @('remote', 'get-url', 'origin')
        if ($origin.Code -ne 0 -or $origin.Text.IndexOf([string]$Data.RepositoryIdentity, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) {
            $errors.Add("origin remote does not identify '$($Data.RepositoryIdentity)' (origin: $(Hide-FtUrlCredential $origin.Text))")
        }
    }
    if ($IdentityOnly) { return ,$errors }
    foreach ($f in @($Data.RequiredFiles)) {
        if (-not (Test-Path -LiteralPath (Join-Path $Root $f) -PathType Leaf)) { $errors.Add("expected repository file missing: $f") }
    }
    foreach ($step in @($Data.Steps)) {
        if ($step.Kind -cne 'Script') { continue }
        $full = Join-Path $Root ($step.Script -replace '/', [string][System.IO.Path]::DirectorySeparatorChar)
        $rootFull = (Get-FtFullPath $Root) + [System.IO.Path]::DirectorySeparatorChar
        if (-not (Get-FtFullPath $full).StartsWith($rootFull, [System.StringComparison]::OrdinalIgnoreCase)) { $errors.Add("step $($step.Id) script escapes the repository: $($step.Script)"); continue }
        if (-not (Test-Path -LiteralPath $full -PathType Leaf)) { $errors.Add("step $($step.Id) script not found: $($step.Script)"); continue }
        $current = Get-FtFullPath $Root
        foreach ($part in ($step.Script -split '/')) {
            $current = Join-Path $current $part
            if ((Get-Item -LiteralPath $current -Force).Attributes -band [System.IO.FileAttributes]::ReparsePoint) { $errors.Add("step $($step.Id) script path goes through a link: $($step.Script)"); break }
        }
        $tracked = Invoke-FtGit $Root @('ls-files', '--error-unmatch', '--', $step.Script)
        if ($tracked.Code -ne 0) { $errors.Add("step $($step.Id) script is not tracked by git: $($step.Script)") }
    }
    return ,$errors
}

function Get-FtGitState([string]$Root) {
    $head = Invoke-FtGit $Root @('rev-parse', 'HEAD')
    $branch = Invoke-FtGit $Root @('rev-parse', '--abbrev-ref', 'HEAD')
    $status = Invoke-FtGit $Root @('status', '--short')
    $lines = @($status.Lines | Where-Object { $_ -ne '' })
    $tracked = @($lines | Where-Object { -not $_.StartsWith('??') })
    $untracked = @($lines | Where-Object { $_.StartsWith('??') })
    $origin = Invoke-FtGit $Root @('remote', 'get-url', 'origin')
    return [ordered]@{
        Head = $(if ($head.Code -eq 0) { $head.Text } else { $null })
        Branch = $(if ($branch.Code -eq 0) { $branch.Text } else { $null })
        Origin = $(if ($origin.Code -eq 0) { Hide-FtUrlCredential $origin.Text } else { $null })
        StatusExitCode = $status.Code
        StatusShort = $lines
        TrackedChanges = $tracked.Count
        UntrackedEntries = $untracked.Count
        WorkingTree = $(if ($status.Code -ne 0) { 'UNKNOWN' } elseif ($tracked.Count -gt 0) { 'DIRTY' } else { 'CLEAN' })
    }
}

# ----------------------------------------------------------------------------------------------
# Environment
# ----------------------------------------------------------------------------------------------

function Get-FtElevation {
    try {
        $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = New-Object System.Security.Principal.WindowsPrincipal($identity)
        return [bool]$principal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { return $null }
}

function Get-FtWindowsInfo {
    $info = [ordered]@{ Caption = $null; Version = $null; Build = $null; DisplayVersion = $null; UBR = $null; Architecture = $env:PROCESSOR_ARCHITECTURE; OSVersionString = [System.Environment]::OSVersion.VersionString }
    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
        $info.Caption = [string]$os.Caption; $info.Version = [string]$os.Version; $info.Build = [string]$os.BuildNumber
    } catch { }
    try {
        $cv = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop
        $info.DisplayVersion = [string]$cv.DisplayVersion; $info.UBR = [string]$cv.UBR
        if (-not $info.Caption) { $info.Caption = [string]$cv.ProductName }
    } catch { }
    return $info
}

function Get-FtHostExe {
    $root = $env:SystemRoot
    if (-not $root) { return $null }
    $dir = 'System32'
    if ([System.Environment]::Is64BitOperatingSystem -and -not [System.Environment]::Is64BitProcess -and (Test-Path -LiteralPath (Join-Path $root 'Sysnative'))) { $dir = 'Sysnative' }
    return (Join-Path $root ($dir + '\WindowsPowerShell\v1.0\powershell.exe'))
}

function Read-FtConfirmation($Step) {
    if ([System.Console]::IsInputRedirected) { throw 'console input is redirected; no interactive Founder confirmation is possible' }
    Write-Host ''
    Write-Host ('MUTATING STEP ' + $Step.Id + ': ' + $Step.Title) -ForegroundColor Yellow
    Write-Host ('Impact: ' + $Step.Impact) -ForegroundColor Yellow
    return (Read-Host ('Type YES to run ' + $Step.Id + ' now (anything else skips it)'))
}

function Set-FtClipboard([string]$Text) { Set-Clipboard -Value $Text -ErrorAction Stop }

# ----------------------------------------------------------------------------------------------
# Evidence manifest
# ----------------------------------------------------------------------------------------------

function Get-FtEvidenceFiles([string]$Dir) {
    $base = (Get-FtFullPath $Dir) + [System.IO.Path]::DirectorySeparatorChar
    $items = @(Get-ChildItem -LiteralPath $Dir -Recurse -Force -ErrorAction Stop)
    $files = New-Object System.Collections.Generic.List[object]
    foreach ($item in $items) {
        $rel = $item.FullName.Substring($base.Length).Replace([string][System.IO.Path]::DirectorySeparatorChar, '/')
        if ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) { throw "evidence contains a link: $rel" }
        if ($item.PSIsContainer) { continue }
        if ($rel -ceq $script:FtManifestName) { continue }
        $files.Add([pscustomobject]@{ Rel = $rel; Full = $item.FullName })
    }
    $sorted = [string[]]@($files | ForEach-Object { $_.Rel })
    [Array]::Sort($sorted, [System.StringComparer]::Ordinal)
    $map = @{}; foreach ($f in $files) { $map[$f.Rel] = $f.Full }
    return @($sorted | ForEach-Object { [pscustomobject]@{ Rel = $_; Full = $map[$_] } })
}

function Write-FtManifest([string]$Dir) {
    $lines = @(Get-FtEvidenceFiles $Dir | ForEach-Object { (Get-FtFileSha256 $_.Full) + '  ' + $_.Rel })
    Write-FtText (Join-Path $Dir $script:FtManifestName) (($lines -join "`n") + "`n")
    return $lines.Count
}

function Test-FtManifest([string]$Dir) {
    $errors = New-Object System.Collections.Generic.List[string]
    $manifest = Join-Path $Dir $script:FtManifestName
    if (-not (Test-Path -LiteralPath $manifest -PathType Leaf)) { $errors.Add('manifest.sha256 is missing'); return [pscustomobject]@{ Ok = $false; Count = 0; Errors = $errors } }
    $expected = @{}
    foreach ($line in [System.IO.File]::ReadAllLines($manifest)) {
        if ($line -eq '') { continue }
        if ($line -cnotmatch '^([0-9a-f]{64})  (.+)$') { $errors.Add("malformed manifest line: $line"); continue }
        if ($expected.ContainsKey($Matches[2])) { $errors.Add("duplicate manifest entry: $($Matches[2])") }
        $expected[$Matches[2]] = $Matches[1]
    }
    if ($expected.Count -eq 0) { $errors.Add('manifest lists no files') }
    try { $actual = @(Get-FtEvidenceFiles $Dir) } catch { $errors.Add($_.Exception.Message); $actual = @() }
    $seen = @{}
    foreach ($f in $actual) {
        $seen[$f.Rel] = $true
        if (-not $expected.ContainsKey($f.Rel)) { $errors.Add("file not in manifest: $($f.Rel)"); continue }
        if ((Get-FtFileSha256 $f.Full) -cne $expected[$f.Rel]) { $errors.Add("hash mismatch: $($f.Rel)") }
    }
    foreach ($rel in $expected.Keys) { if (-not $seen.ContainsKey($rel)) { $errors.Add("listed file missing: $rel") } }
    return [pscustomobject]@{ Ok = ($errors.Count -eq 0); Count = $expected.Count; Errors = $errors }
}

# ----------------------------------------------------------------------------------------------
# Steps
# ----------------------------------------------------------------------------------------------

function New-FtStepResult($Step) {
    $expected = 0; if ($Step.ContainsKey('ExpectedExitCode')) { $expected = $Step.ExpectedExitCode }
    return [ordered]@{
        Id = $Step.Id; Title = $Step.Title; Kind = $Step.Kind; Mode = $Step.Mode; Elevation = $Step.Elevation
        Required = $Step.Required; Layer = $Step.Layer
        Script = $(if ($Step.Kind -ceq 'Script') { $Step.Script } else { $null })
        Arguments = $(if ($Step.Kind -ceq 'Script') { @($Step.Arguments | Where-Object { $null -ne $_ }) } else { @() })
        ExpectedExitCode = $(if ($Step.Kind -ceq 'Script') { $expected } else { $null })
        Status = $null; ExitCode = $null; Reason = $null
        Owner = $Step.Owner; Reference = $Step.Reference; Environment = $Step.Environment
        StartedAt = $null; EndedAt = $null; Log = $null
    }
}

function Get-FtElevationGate([string]$Requirement, $IsElevated) {
    if ($Requirement -ceq 'Any') { return $null }
    if ($null -eq $IsElevated) { return "requires $Requirement but process elevation could not be determined" }
    if ($Requirement -ceq 'Admin' -and -not $IsElevated) { return 'requires an elevated (Run as Administrator) session; current session is not elevated' }
    if ($Requirement -ceq 'NonAdmin' -and $IsElevated) { return 'requires a non-elevated session; current session is elevated' }
    return $null
}

# $Result is the step's ordered result dictionary; it must not be cast to [hashtable] (a cast copies it).
function Invoke-FtScriptStep($Step, $Result, [string]$Root, [string]$EvidenceDir, [string]$HostExe) {
    $stepsDir = Join-Path $EvidenceDir 'steps'
    if (-not (Test-Path -LiteralPath $stepsDir)) { [void](New-Item -ItemType Directory -Path $stepsDir) }
    $logPath = Join-Path $stepsDir ($Step.Id + '.log')
    $Result.Log = 'steps/' + $Step.Id + '.log'
    $full = Join-Path $Root ($Step.Script -replace '/', [string][System.IO.Path]::DirectorySeparatorChar)
    $argList = New-Object System.Collections.Generic.List[string]
    foreach ($a in @('-NoProfile', '-ExecutionPolicy', 'Bypass')) { $argList.Add($a) }
    if (-not ($Step.ContainsKey('Interactive') -and $Step.Interactive)) { $argList.Add('-NonInteractive') }
    if ($Step.ContainsKey('Sta') -and $Step.Sta) { $argList.Add('-STA') }
    $argList.Add('-File'); $argList.Add($full)
    foreach ($a in @($Step.Arguments | Where-Object { $null -ne $_ })) { $argList.Add([string]$a) }
    $argArray = $argList.ToArray()

    Write-Host ''
    Write-Host ('=== ' + $Step.Id + ' | ' + $Step.Title + ' | ' + $Step.Script + ' ' + (@($Step.Arguments) -join ' ')) -ForegroundColor Cyan
    $writer = New-Object System.IO.StreamWriter($logPath, $false, (Get-FtUtf8))
    $writer.WriteLine('# ' + $Step.Id + ' | ' + $HostExe + ' ' + ($argArray -join ' '))
    $Result.StartedAt = Get-FtNow
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $global:LASTEXITCODE = -999999
    $code = $null
    $launchError = $null
    try {
        & $HostExe @argArray 2>&1 | ForEach-Object {
            $line = if ($_ -is [System.Management.Automation.ErrorRecord]) { $_.Exception.Message } else { [string]$_ }
            $writer.WriteLine($line)
            Write-Host ('    ' + $line)
        }
        $code = $LASTEXITCODE
        if ($code -eq -999999) { $code = $null; $launchError = 'the step process did not report an exit code' }
    } catch {
        $launchError = $_.Exception.Message
    } finally {
        $ErrorActionPreference = $prev
        $Result.EndedAt = Get-FtNow
        $writer.WriteLine('# exit code: ' + $(if ($null -eq $code) { 'none' } else { [string]$code }))
        $writer.Dispose()
    }
    $Result.ExitCode = $code
    if ($launchError) {
        $Result.Status = $script:FtStatusFail
        $Result.Reason = 'step could not be executed: ' + $launchError
    } elseif ($code -eq $Result.ExpectedExitCode) {
        $Result.Status = $script:FtStatusPass
    } else {
        $Result.Status = $script:FtStatusFail
        $Result.Reason = 'exit code ' + $code + ' (expected ' + $Result.ExpectedExitCode + ')'
    }
    Write-Host ('=== ' + $Step.Id + ': ' + $Result.Status + ' (exit ' + $(if ($null -eq $code) { 'none' } else { $code }) + ')') -ForegroundColor $(if ($Result.Status -ceq 'PASS') { 'Green' } else { 'Red' })
}

# ----------------------------------------------------------------------------------------------
# Summary
# ----------------------------------------------------------------------------------------------

function Format-FtSummary($Run) {
    $nl = "`r`n"
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('FOUNDER-TEST ' + $Run.WorkItem + ' | ' + $Run.Stamp + ' | ' + $Run.Machine)
    $lines.Add('Result: ' + $Run.Result + ' (exit ' + $Run.ExitCode + ')' + $(if ($Run.StepResult -and $Run.StepResult -cne $Run.Result) { ' | steps: ' + $Run.StepResult } else { '' }) + $(if ($Run.Integrity) { ' | Evidence integrity: ' + $Run.Integrity } else { '' }))
    $lines.Add('Tested HEAD: ' + $(if ($Run.Head) { $Run.Head } else { 'unknown' }) + ' | tree ' + $Run.WorkingTree + $(if ($Run.ExpectedSha) { ' | expected ' + $Run.ExpectedSha } else { '' }))
    if ($Run.ProductCodeSha) { $lines.Add('Product code under test: ' + $Run.ProductCodeSha + ' (' + $Run.ProductBinding + ')') }
    if ($Run.TargetSha) { $lines.Add('Target: temporary detached worktree of ' + $Run.TargetSha + '; clone ' + $Run.Clone + ' is never checked out') }
    $lines.Add('Elevated: ' + $(if ($null -eq $Run.Elevated) { 'unknown' } else { $Run.Elevated }) + ' | PowerShell ' + $Run.PowerShell + ' | AllowMutating: ' + $Run.AllowMutating)
    if ($Run.BlockedReason) { $lines.Add('BLOCKED: ' + $Run.BlockedReason) }
    foreach ($s in @($Run.Steps)) {
        $code = if ($null -eq $s.ExitCode) { '-' } else { [string]$s.ExitCode }
        $line = '  ' + $s.Id.PadRight(22) + ' ' + ([string]$s.Status).PadRight(8) + ' exit ' + $code.PadRight(4) + ' ' + $s.Layer + $(if (-not $s.Required) { ' (optional)' } else { '' })
        if ($s.Reason) { $line += ' | ' + $s.Reason }
        $lines.Add($line)
    }
    foreach ($c in @($Run.Cleanup)) { $lines.Add('  Cleanup ' + ([string]$c.Status).PadRight(13) + ' ' + $c.Resource + $(if ($c.Detail) { ' | ' + $c.Detail } else { '' })) }
    if ($Run.TargetSha -and $Run.CleanupResult) { $lines.Add('Cleanup/restore: ' + $Run.CleanupResult) }
    $lines.Add('Evidence: ' + $(if ($Run.EvidenceDir) { $Run.EvidenceDir } else { '(none created)' }))
    $lines.Add('NOT RUN / DEFERRED steps are not PASS. Field evidence is claimed only for steps that ran.')
    return ($lines -join $nl)
}

function Get-FtOverall($Steps) {
    $required = @($Steps | Where-Object { $_.Required })
    if (@($Steps | Where-Object { $_.Required -and $_.Status -ceq 'FAIL' }).Count -gt 0) { return @('FAIL', 1) }
    if (@($required | Where-Object { $_.Status -cne 'PASS' }).Count -gt 0) { return @('INCOMPLETE', 4) }
    return @('PASS', 0)
}

# ----------------------------------------------------------------------------------------------
# Target worktree (-TargetSha): the source clone is never checked out
# ----------------------------------------------------------------------------------------------

# Branch, HEAD, tracked status and HEAD reflog length of the source clone. Untracked entries are
# excluded on purpose: the evidence directory itself is an untracked folder inside the clone.
# Every field carries its own readability flag (<Field>Ok) and the git error; an unreadable field is
# never compared as a value (see Compare-FtCloneState).
function Get-FtCloneState([string]$Root) {
    $head = Invoke-FtGit $Root @('rev-parse', '--verify', 'HEAD')
    $branch = Invoke-FtGit $Root @('symbolic-ref', '-q', 'HEAD')
    $status = Invoke-FtGit $Root @('status', '--porcelain', '--untracked-files=no')
    $reflog = Invoke-FtGit $Root @('reflog', 'show', '--format=%H', 'HEAD')
    $errors = New-Object System.Collections.Generic.List[string]
    $headOk = ($head.Code -eq 0 -and (Test-FtSha $head.Text))
    # symbolic-ref -q: exit 0 = on a branch, exit 1 = detached HEAD (readable); anything else = error.
    $branchOk = ($branch.Code -eq 0 -and [bool]$branch.Text) -or ($branch.Code -eq 1 -and -not $branch.Text)
    $statusOk = ($status.Code -eq 0)
    $reflogOk = ($reflog.Code -eq 0)
    if (-not $headOk) { $errors.Add('HEAD: git rev-parse exit ' + $head.Code + ' ' + $head.Text) }
    if (-not $branchOk) { $errors.Add('Branch: git symbolic-ref exit ' + $branch.Code + ' ' + $branch.Text) }
    if (-not $statusOk) { $errors.Add('TrackedStatus: git status exit ' + $status.Code + ' ' + $status.Text) }
    if (-not $reflogOk) { $errors.Add('ReflogEntries: git reflog exit ' + $reflog.Code + ' ' + $reflog.Text) }
    return [ordered]@{
        Head = $(if ($headOk) { $head.Text } else { $null }); HeadOk = $headOk
        Branch = $(if (-not $branchOk) { $null } elseif ($branch.Code -eq 0) { $branch.Text } else { '(detached)' }); BranchOk = $branchOk
        TrackedStatus = $(if ($statusOk) { (@($status.Lines | Where-Object { $_ }) -join "`n") } else { $null }); TrackedStatusOk = $statusOk
        ReflogEntries = $(if ($reflogOk) { @($reflog.Lines | Where-Object { $_ }).Count } else { $null }); ReflogEntriesOk = $reflogOk
        Errors = $errors.ToArray()
    }
}

# Fail closed: if any field is unreadable before OR after, the result is FAILED (never UNCHANGED or
# SKIPPED_DRIFT), because equality of two unreadable values proves nothing.
function Compare-FtCloneState($Before, $After) {
    $fields = @('Branch', 'Head', 'TrackedStatus', 'ReflogEntries')
    $unreadable = New-Object System.Collections.Generic.List[string]
    $diff = New-Object System.Collections.Generic.List[string]
    foreach ($k in $fields) {
        $okBefore = ($null -ne $Before) -and ($Before[$k + 'Ok'] -eq $true)
        $okAfter = ($null -ne $After) -and ($After[$k + 'Ok'] -eq $true)
        if (-not $okBefore) { $unreadable.Add($k + ' unreadable before') }
        if (-not $okAfter) { $unreadable.Add($k + ' unreadable after') }
        if ($okBefore -and $okAfter -and [string]$Before[$k] -cne [string]$After[$k]) { $diff.Add($k + ' changed') }
    }
    $status = if ($unreadable.Count -gt 0) { 'FAILED' } elseif ($diff.Count -gt 0) { 'SKIPPED_DRIFT' } else { 'UNCHANGED' }
    return [pscustomobject]@{ Status = $status; Diff = $diff.ToArray(); Unreadable = $unreadable.ToArray() }
}

# Creates <Parent>\<Name> as a detached worktree of <Sha>. Ownership: the path must not exist before;
# whatever exists there afterwards was created by this run and is removed by Remove-FtTargetWorktree.
function New-FtTargetWorktree([string]$Clone, [string]$Sha, [string]$Parent, [string]$Name) {
    $path = Join-Path $Parent $Name
    if (Test-Path -LiteralPath $path) { throw "temporary worktree path already exists, refusing to reuse it: $path" }
    $add = Invoke-FtGit $Clone @('worktree', 'add', '--detach', $path, $Sha)
    return [ordered]@{ Path = $path; Name = $Name; Created = (Test-Path -LiteralPath $path); AddExitCode = $add.Code; AddOutput = $add.Text }
}

function Remove-FtTargetWorktree([string]$Clone, $Worktree, [hashtable]$Hooks) {
    $res = [ordered]@{ Resource = 'worktree ' + $Worktree.Path; Status = $null; Detail = $null }
    if (-not $Worktree.Created) { $res.Status = 'NOT_CREATED'; $res.Detail = 'git worktree add exit ' + $Worktree.AddExitCode; return $res }
    $notes = New-Object System.Collections.Generic.List[string]
    if ($Hooks.ContainsKey('BeforeCleanup')) { try { & $Hooks.BeforeCleanup $Worktree } catch { $notes.Add('BeforeCleanup hook: ' + $_.Exception.Message) } }
    $rm = Invoke-FtGit $Clone @('worktree', 'remove', '--force', $Worktree.Path)
    $gone = -not (Test-Path -LiteralPath $Worktree.Path)
    $list = Invoke-FtGit $Clone @('worktree', 'list', '--porcelain')
    $registered = ($list.Code -ne 0) -or ($list.Text.IndexOf($Worktree.Name, [System.StringComparison]::OrdinalIgnoreCase) -ge 0)
    if ($rm.Code -eq 0 -and $gone -and -not $registered) {
        $res.Status = 'REMOVED'
    } else {
        $res.Status = 'FAILED'
        $notes.Add('git worktree remove exit ' + $rm.Code + $(if ($rm.Text) { ' (' + $rm.Text + ')' } else { '' }))
        if (-not $gone) { $notes.Add('folder still exists') }
        if ($registered) { $notes.Add('still registered in git worktree list') }
        $notes.Add('close programs using it, then run: git -C "' + $Clone + '" worktree remove --force "' + $Worktree.Path + '"')
    }
    if ($notes.Count) { $res.Detail = ($notes -join '; ') }
    return $res
}

# ----------------------------------------------------------------------------------------------
# Runner
# ----------------------------------------------------------------------------------------------

# Hooks are for the self-tests only (tools/Test-Founder-Test.ps1); the command line never sets them.
#   IsElevated { $true | $false | $null }, Confirm { param($step) 'YES' }, Clipboard { param($text) },
#   HostExe '<path>', Stamp 'yyyyMMdd-HHmmss', WorktreeParent '<dir>',
#   AfterTargetCreated { param($wt) } (failure injection after the worktree exists),
#   BeforeCleanup { param($wt) } (failure injection just before cleanup)
function Invoke-FounderTest {
    param(
        [string]$ProfilePath,
        [string]$RepoRoot,
        [string]$ExpectedSha,
        [string]$TargetSha,
        [string]$OutputRoot,
        [switch]$AllowMutating,
        [hashtable]$Hooks = @{}
    )
    $run = [ordered]@{
        Runner = 'Founder-Test.ps1'; RunnerVersion = $script:FtRunnerVersion
        WorkItem = $null; Title = $null; Stamp = $null; Machine = $env:COMPUTERNAME
        Result = 'BLOCKED'; ExitCode = 2; BlockedReason = $null; StepResult = $null
        RepoRoot = $null; Head = $null; WorkingTree = 'UNKNOWN'; ExpectedSha = $null
        TargetSha = $null; Clone = $null; Cleanup = @(); CleanupResult = $null
        ProductCodeSha = $null; ProductBinding = 'not checked'
        Elevated = $null; PowerShell = ([string]$PSVersionTable.PSVersion + ' ' + [string]$PSVersionTable.PSEdition)
        AllowMutating = [bool]$AllowMutating; EvidenceDir = $null; Integrity = $null; ManifestFiles = 0
        Clipboard = $null; Steps = @(); Summary = $null
    }
    if (-not $run.Machine) { $run.Machine = [System.Environment]::MachineName }
    $stamp = if ($Hooks.ContainsKey('Stamp')) { [string]$Hooks.Stamp } else { (Get-Date).ToString('yyyyMMdd-HHmmss') }
    $run.Stamp = $stamp

    $finish = {
        param($Run)
        $Run.Summary = Format-FtSummary $Run
        Write-Host ''
        Write-Host $Run.Summary
        return $Run
    }

    # 1. Arguments and profile (nothing is written and nothing is created before these pass).
    if ($ExpectedSha) {
        if (-not (Test-FtSha $ExpectedSha)) { $run.BlockedReason = 'ExpectedSha must be a full 40-character lowercase SHA'; return (& $finish $run) }
        $run.ExpectedSha = $ExpectedSha
    }
    if ($TargetSha) {
        if (-not (Test-FtSha $TargetSha)) { $run.BlockedReason = 'TargetSha must be a full 40-character lowercase SHA'; return (& $finish $run) }
        if ($ExpectedSha -and $ExpectedSha -cne $TargetSha) { $run.BlockedReason = 'ExpectedSha and TargetSha differ'; return (& $finish $run) }
        $ExpectedSha = $TargetSha; $run.ExpectedSha = $TargetSha; $run.TargetSha = $TargetSha
    }
    try { $data = Read-FtProfile $ProfilePath } catch { $run.BlockedReason = $_.Exception.Message; return (& $finish $run) }
    $profileName = [System.IO.Path]::GetFileNameWithoutExtension($ProfilePath)
    $schemaErrors = Test-FtProfile $data $profileName
    if ($schemaErrors.Count -gt 0) { $run.BlockedReason = 'invalid profile: ' + ($schemaErrors -join '; '); return (& $finish $run) }
    $run.WorkItem = $data.WorkItem; $run.Title = $data.Title
    $steps = @($data.Steps)
    $requireClean = $true; if ($data.ContainsKey('RequireCleanTree')) { $requireClean = $data.RequireCleanTree }

    # 2. Repository identity (the source clone in -TargetSha mode) and script entry points.
    if (-not $RepoRoot) { $RepoRoot = Split-Path -Parent $PSScriptRoot }
    if (Test-Path -LiteralPath $RepoRoot -PathType Container) { $RepoRoot = Get-FtFullPath $RepoRoot }
    $run.RepoRoot = $RepoRoot
    if ($TargetSha) {
        $run.Clone = $RepoRoot
        $repoErrors = Test-FtRepository $RepoRoot $data -IdentityOnly
        if ($repoErrors.Count -eq 0 -and (Invoke-FtGit $RepoRoot @('cat-file', '-e', ($TargetSha + '^{commit}'))).Code -ne 0) { $repoErrors.Add("target SHA $TargetSha is not present in the clone (git fetch the branch first)") }
    } else {
        $repoErrors = Test-FtRepository $RepoRoot $data
    }
    if ($repoErrors.Count -gt 0) { $run.BlockedReason = 'repository check failed: ' + ($repoErrors -join '; '); return (& $finish $run) }

    $hostExe = if ($Hooks.ContainsKey('HostExe')) { [string]$Hooks.HostExe } else { Get-FtHostExe }
    if (@($steps | Where-Object { $_.Kind -ceq 'Script' }).Count -gt 0 -and (-not $hostExe -or -not (Test-Path -LiteralPath $hostExe -PathType Leaf))) {
        $run.BlockedReason = 'Windows PowerShell 5.1 (powershell.exe) not found: ' + $hostExe; return (& $finish $run)
    }

    # 3. Detect elevation once.
    $isElevated = if ($Hooks.ContainsKey('IsElevated')) { & $Hooks.IsElevated } else { Get-FtElevation }
    $run.Elevated = $isElevated
    $git = $null
    if (-not $TargetSha) { $git = Get-FtGitState $RepoRoot; $run.Head = $git.Head; $run.WorkingTree = $git.WorkingTree }

    # 4. Unique evidence directory (under the clone, never under the temporary worktree).
    if (-not $OutputRoot) { $OutputRoot = Join-Path $RepoRoot '_verification-output' }
    try {
        if (-not (Test-Path -LiteralPath $OutputRoot -PathType Container)) { [void](New-Item -ItemType Directory -Path $OutputRoot -Force -ErrorAction Stop) }
        $OutputRoot = Get-FtFullPath $OutputRoot
    } catch { $run.BlockedReason = 'cannot create output root: ' + $_.Exception.Message; return (& $finish $run) }
    $evidence = Join-Path $OutputRoot ($data.WorkItem + '-' + $stamp)
    if (Test-Path -LiteralPath $evidence) { $run.BlockedReason = 'evidence directory already exists (collision), refusing to overwrite: ' + $evidence; return (& $finish $run) }
    try { [void](New-Item -ItemType Directory -Path $evidence -ErrorAction Stop) }
    catch { $run.BlockedReason = 'cannot create evidence directory (collision or access): ' + $_.Exception.Message; return (& $finish $run) }
    $run.EvidenceDir = $evidence

    $results = @($steps | ForEach-Object { New-FtStepResult $_ })
    $run.Steps = $results
    $transcript = $false
    $worktree = $null
    $cloneBefore = $null
    $workRoot = $RepoRoot
    try {
        try {
            try { Start-Transcript -LiteralPath (Join-Path $evidence 'transcript.log') -ErrorAction Stop | Out-Null; $transcript = $true }
            catch { throw ('transcript could not be started: ' + $_.Exception.Message) }

            Write-Host ('FOUNDER-TEST ' + $data.WorkItem + ' | ' + $data.Title)
            Write-Host ('Runner ' + $PSCommandPath + ' v' + $script:FtRunnerVersion + ' | Profile ' + $ProfilePath)
            Write-Host ('Elevated: ' + $(if ($null -eq $isElevated) { 'unknown' } else { $isElevated }) + ' | AllowMutating: ' + [bool]$AllowMutating)
            Copy-Item -LiteralPath $ProfilePath -Destination (Join-Path $evidence 'profile.psd1')

            # 5. -TargetSha: snapshot the clone, then create the temporary worktree this run owns.
            if ($TargetSha) {
                $cloneBefore = Get-FtCloneState $RepoRoot
                Write-Host ('Clone ' + $RepoRoot + ' before: ' + $cloneBefore.Branch + ' @ ' + $cloneBefore.Head + ' | reflog ' + $cloneBefore.ReflogEntries + $(if ($cloneBefore.Errors.Count) { ' | UNREADABLE: ' + ($cloneBefore.Errors -join ' | ') } else { '' }))
                $parent = if ($Hooks.ContainsKey('WorktreeParent')) { [string]$Hooks.WorktreeParent } else { [System.IO.Path]::GetTempPath() }
                $name = 'founder-test-' + $data.WorkItem + '-' + $stamp + '-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
                $worktree = New-FtTargetWorktree $RepoRoot $TargetSha $parent $name
                Write-Host ('Temporary worktree: ' + $worktree.Path + ' (git worktree add exit ' + $worktree.AddExitCode + ')')
                if (-not $worktree.Created -or $worktree.AddExitCode -ne 0) { throw ('could not create the temporary worktree: ' + $worktree.AddOutput) }
                $workRoot = $worktree.Path
                $run.RepoRoot = $workRoot
                if ($Hooks.ContainsKey('AfterTargetCreated')) { & $Hooks.AfterTargetCreated $worktree }
                $targetErrors = Test-FtRepository $workRoot $data
                if ($targetErrors.Count -gt 0) { throw ('target worktree check failed: ' + ($targetErrors -join '; ')) }
                $git = Get-FtGitState $workRoot
                $run.Head = $git.Head; $run.WorkingTree = $git.WorkingTree
            }
            Write-Host ('Repository ' + $workRoot + ' | HEAD ' + $git.Head + ' | ' + $git.Branch + ' | tree ' + $git.WorkingTree)

            $runnerHead = Invoke-FtGit $PSScriptRoot @('rev-parse', 'HEAD')
            $envInfo = [ordered]@{
                CapturedAt = Get-FtNow; WorkItem = $data.WorkItem; Title = $data.Title; Reference = $data.Reference
                Runner = [ordered]@{ Path = $PSCommandPath; Version = $script:FtRunnerVersion; Sha256 = $(if ($PSCommandPath) { Get-FtFileSha256 $PSCommandPath } else { $null }); CheckoutHead = $(if ($runnerHead.Code -eq 0) { $runnerHead.Text } else { $null }) }
                Profile = [ordered]@{ Path = $ProfilePath; Sha256 = (Get-FtFileSha256 $ProfilePath) }
                Repository = [ordered]@{ Root = $workRoot; Head = $git.Head; Branch = $git.Branch; Origin = $git.Origin; WorkingTree = $git.WorkingTree; TrackedChanges = $git.TrackedChanges; UntrackedEntries = $git.UntrackedEntries; StatusShort = @($git.StatusShort); ExpectedSha = $ExpectedSha; ProductCodeSha = $data.ProductCodeSha; ProductPaths = @($data.ProductPaths) }
                Source = $(if ($TargetSha) { [ordered]@{ Clone = $RepoRoot; TargetSha = $TargetSha; Worktree = $worktree.Path; CloneBefore = $cloneBefore } } else { $null })
                Machine = [ordered]@{ Name = $run.Machine; User = $env:USERNAME; Windows = (Get-FtWindowsInfo) }
                PowerShell = [ordered]@{ Version = [string]$PSVersionTable.PSVersion; Edition = [string]$PSVersionTable.PSEdition; CLR = [string]$PSVersionTable.CLRVersion; Is64BitProcess = [System.Environment]::Is64BitProcess; StepHost = $hostExe }
                Process = [ordered]@{ Elevated = $isElevated; ElevationDetectedOnce = $true; AllowMutating = [bool]$AllowMutating }
            }
            Write-FtText (Join-Path $evidence 'environment.json') ($envInfo | ConvertTo-Json -Depth 6)

            # 6. Preconditions that stop before any step.
            $blocked = $null
            if ($git.StatusExitCode -ne 0 -or -not $git.Head) { $blocked = 'git state could not be read' }
            elseif ($ExpectedSha -and $git.Head -cne $ExpectedSha) { $blocked = "HEAD $($git.Head) does not match expected $ExpectedSha" }
            elseif ($requireClean -and $git.TrackedChanges -gt 0) { $blocked = "working tree has $($git.TrackedChanges) tracked change(s); verification requires a clean tree" }
            if (-not $blocked -and $data.ProductCodeSha) {
                $run.ProductCodeSha = $data.ProductCodeSha
                $paths = @($data.ProductPaths)
                if ((Invoke-FtGit $workRoot @('cat-file', '-e', ($data.ProductCodeSha + '^{commit}'))).Code -ne 0) { $blocked = "product code SHA $($data.ProductCodeSha) is not present in this clone (git fetch the PR branch)" }
                elseif ((Invoke-FtGit $workRoot @('merge-base', '--is-ancestor', $data.ProductCodeSha, 'HEAD')).Code -ne 0) { $blocked = "HEAD does not contain product code SHA $($data.ProductCodeSha)" }
                elseif ((Invoke-FtGit $workRoot (@('diff', '--quiet', $data.ProductCodeSha, 'HEAD', '--') + $paths)).Code -ne 0) { $blocked = "product paths at HEAD differ from $($data.ProductCodeSha)" }
                elseif ((Invoke-FtGit $workRoot (@('diff', '--quiet', 'HEAD', '--') + $paths)).Code -ne 0) { $blocked = 'product paths have uncommitted changes' }
                $run.ProductBinding = $(if ($blocked) { 'MISMATCH' } else { 'product paths identical' })
            }
            if ($blocked) {
                $run.BlockedReason = $blocked
                Write-Host ('BLOCKED: ' + $blocked) -ForegroundColor Red
                foreach ($r in $results) { $r.Status = $script:FtStatusNotRun; $r.Reason = 'precondition failed; no step executed' }
            } else {
                # 7. Steps. Each gate is evaluated immediately before its step; steps are independent.
                for ($i = 0; $i -lt $steps.Count; $i++) {
                    $step = $steps[$i]; $r = $results[$i]
                    if ($step.Kind -ceq 'Manual') {
                        $r.Status = $step.Disposition
                        $r.Reason = 'manual scenario not executed by the runner (owner ' + $step.Owner + '): ' + $step.Reason
                        Write-Host ('=== ' + $step.Id + ': ' + $r.Status + ' | ' + $r.Reason) -ForegroundColor Yellow
                        continue
                    }
                    $gate = Get-FtElevationGate $step.Elevation $isElevated
                    if ($gate) { $r.Status = $script:FtStatusNotRun; $r.Reason = $gate; Write-Host ('=== ' + $step.Id + ': NOT RUN | ' + $gate) -ForegroundColor Yellow; continue }
                    if ($step.Mode -ceq 'Mutating') {
                        if (-not $AllowMutating) { $r.Status = $script:FtStatusNotRun; $r.Reason = 'Mutating step requires -AllowMutating'; Write-Host ('=== ' + $step.Id + ': NOT RUN | ' + $r.Reason) -ForegroundColor Yellow; continue }
                        $answer = $null
                        try { $answer = if ($Hooks.ContainsKey('Confirm')) { & $Hooks.Confirm $step } else { Read-FtConfirmation $step } }
                        catch { $r.Status = $script:FtStatusNotRun; $r.Reason = 'Founder confirmation unavailable: ' + $_.Exception.Message; Write-Host ('=== ' + $step.Id + ': NOT RUN | ' + $r.Reason) -ForegroundColor Yellow; continue }
                        if ([string]$answer -cne 'YES') { $r.Status = $script:FtStatusNotRun; $r.Reason = 'Founder declined confirmation'; Write-Host ('=== ' + $step.Id + ': NOT RUN | ' + $r.Reason) -ForegroundColor Yellow; continue }
                        Write-Host ('Founder confirmed mutating step ' + $step.Id + ' at ' + (Get-FtNow))
                    }
                    Invoke-FtScriptStep $step $r $workRoot $evidence $hostExe
                }
            }
        } catch {
            $run.BlockedReason = $_.Exception.Message
            Write-Host ('BLOCKED: ' + $_.Exception.Message) -ForegroundColor Red
            foreach ($r in $results) { if (-not $r.Status) { $r.Status = $script:FtStatusNotRun; $r.Reason = 'run stopped before this step: ' + $_.Exception.Message } }
        } finally {
            # 8. Cleanup/restore runs on success, failure, exception and Ctrl+C.
            if ($TargetSha) {
                $cleanup = New-Object System.Collections.Generic.List[object]
                if ($worktree) { $cleanup.Add((Remove-FtTargetWorktree $RepoRoot $worktree $Hooks)) }
                if ($cloneBefore) {
                    $after = $null
                    try { $after = Get-FtCloneState $RepoRoot } catch { $after = $null }
                    $cmp = Compare-FtCloneState $cloneBefore $after
                    $detail = switch ($cmp.Status) {
                        'UNCHANGED' { $after.Branch + ' @ ' + $after.Head }
                        'SKIPPED_DRIFT' { ($cmp.Diff -join ', ') + '; before ' + $cloneBefore.Branch + ' @ ' + $cloneBefore.Head + ', now ' + $after.Branch + ' @ ' + $after.Head + '; not overwritten by the runner' }
                        default { 'clone state could not be verified: ' + ($cmp.Unreadable -join ', ') + $(if ($after -and $after.Errors) { ' | ' + ($after.Errors -join ' | ') } elseif (-not $after) { ' | clone state could not be read after the run' } else { '' }) + $(if ($cloneBefore.Errors) { ' | before: ' + ($cloneBefore.Errors -join ' | ') } else { '' }) }
                    }
                    $cleanup.Add([ordered]@{ Resource = 'clone ' + $RepoRoot; Status = $cmp.Status; Detail = $detail })
                }
                $run.Cleanup = $cleanup.ToArray()
                $failed = @($run.Cleanup | Where-Object { @('REMOVED', 'UNCHANGED', 'NOT_CREATED') -cnotcontains $_.Status })
                $run.CleanupResult = $(if ($failed.Count -eq 0) { 'OK' } else { 'FAILED (' + (@($failed | ForEach-Object { $_.Status + ' ' + $_.Resource }) -join '; ') + ')' })
                foreach ($c in $run.Cleanup) { Write-Host ('Cleanup ' + $c.Status + ' ' + $c.Resource + $(if ($c.Detail) { ' | ' + $c.Detail } else { '' })) -ForegroundColor $(if (@('REMOVED', 'UNCHANGED', 'NOT_CREATED') -ccontains $c.Status) { 'Green' } else { 'Red' }) }
            }
        }

        if ($run.BlockedReason) { $run.Result = 'BLOCKED'; $run.ExitCode = 2 }
        else { $o = Get-FtOverall $results; $run.Result = $o[0]; $run.ExitCode = $o[1] }
        $run.StepResult = $run.Result
        if ($run.CleanupResult -and $run.CleanupResult -cne 'OK') { $run.Result = 'CLEANUP_FAILED'; $run.ExitCode = 5 }
        $machine = [ordered]@{
            WorkItem = $data.WorkItem; Stamp = $stamp; Result = $run.Result; StepResult = $run.StepResult; ExitCodeBeforeIntegrity = $run.ExitCode
            BlockedReason = $run.BlockedReason; TestedHead = $run.Head; ExpectedSha = $ExpectedSha; WorkingTree = $run.WorkingTree
            TargetSha = $run.TargetSha; Clone = $run.Clone; Cleanup = @($run.Cleanup); CleanupResult = $run.CleanupResult
            ProductCodeSha = $data.ProductCodeSha; ProductBinding = $run.ProductBinding; Elevated = $isElevated; AllowMutating = [bool]$AllowMutating
            EvidenceIntegrity = 'computed after this file: see manifest.sha256; verify with Founder-Test.ps1 -VerifyManifest <dir>'
            Steps = @($results)
        }
        Write-FtText (Join-Path $evidence 'summary.json') ($machine | ConvertTo-Json -Depth 6)
        Write-FtText (Join-Path $evidence 'summary.txt') ((Format-FtSummary $run) + "`r`n")
    } catch {
        if ($run.ExitCode -ne 5) { $run.Result = 'BLOCKED'; $run.ExitCode = 2 }
        if (-not $run.BlockedReason) { $run.BlockedReason = $_.Exception.Message }
        Write-Host ('BLOCKED: ' + $_.Exception.Message) -ForegroundColor Red
        try { Write-FtText (Join-Path $evidence 'summary.txt') ((Format-FtSummary $run) + "`r`n") } catch { }
    } finally {
        if ($transcript) { try { Stop-Transcript | Out-Null } catch { } }
    }

    # 9. Integrity: hash every evidence file except the manifest, then verify it.
    try {
        $run.ManifestFiles = Write-FtManifest $evidence
        $check = Test-FtManifest $evidence
        if ($check.Ok -and $transcript) { $run.Integrity = 'VERIFIED (' + $check.Count + ' files, SHA-256)' }
        else {
            $why = @($check.Errors); if (-not $transcript) { $why += 'transcript missing' }
            $run.Integrity = 'FAILED: ' + ($why -join '; ')
            if ($run.ExitCode -ne 2 -and $run.ExitCode -ne 5) { $run.Result = 'EVIDENCE_INTEGRITY_FAILED'; $run.ExitCode = 3 }
        }
    } catch {
        $run.Integrity = 'FAILED: ' + $_.Exception.Message
        if ($run.ExitCode -ne 2 -and $run.ExitCode -ne 5) { $run.Result = 'EVIDENCE_INTEGRITY_FAILED'; $run.ExitCode = 3 }
    }

    # 10. Clipboard is best effort; the console always gets the full summary and path.
    $run.Summary = Format-FtSummary $run
    try {
        if ($Hooks.ContainsKey('Clipboard')) { & $Hooks.Clipboard $run.Summary } else { Set-FtClipboard $run.Summary }
        $run.Clipboard = 'copied'
    } catch { $run.Clipboard = 'unavailable (' + $_.Exception.Message + ')' }
    Write-Host ''
    Write-Host $run.Summary
    Write-Host ('Clipboard: ' + $run.Clipboard)
    Write-Host ('Evidence directory: ' + $run.EvidenceDir)
    return $run
}

# Dot-sourcing (the self-tests) loads the functions only.
if ($MyInvocation.InvocationName -eq '.') { return }

if ($VerifyManifest) {
    $check = Test-FtManifest $VerifyManifest
    if ($check.Ok) { Write-Host ('Manifest VERIFIED: ' + $check.Count + ' files in ' + $VerifyManifest); exit 0 }
    Write-Host ('Manifest FAILED for ' + $VerifyManifest) -ForegroundColor Red
    foreach ($e in $check.Errors) { Write-Host ('  - ' + $e) }
    exit 3
}
if (-not $WorkItem -or $WorkItem -cnotmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$') {
    Write-Host 'BLOCKED: -WorkItem <name> is required (profile tools/profiles/<name>.psd1).' -ForegroundColor Red
    exit 2
}
$profileFile = Join-Path (Join-Path $PSScriptRoot 'profiles') ($WorkItem + '.psd1')
$outcome = Invoke-FounderTest -ProfilePath $profileFile -RepoRoot $RepoRoot -ExpectedSha $ExpectedSha -TargetSha $TargetSha -OutputRoot $OutputRoot -AllowMutating:$AllowMutating
exit $outcome.ExitCode
