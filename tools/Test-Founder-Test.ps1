# Self-tests for tools/Founder-Test.ps1 (FOUNDER-TEST-01).
# Everything runs against a throw-away git repository under %TEMP%; elevation, Founder confirmation and
# clipboard are injected through test hooks, so the machine is not changed (no clipboard write, no
# elevation, no network, no printer, no credential). The temp directory is removed at the end.
#
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools\Test-Founder-Test.ps1
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools\Test-Founder-Test.ps1 -InteractiveConfirmation
#
# -InteractiveConfirmation additionally runs the real Read-Host confirmation for a harmless fixture
# step (it only writes a marker file inside the temp fixture repository): type NO at the first
# prompt and YES at the second.
param([switch]$InteractiveConfirmation)
$ErrorActionPreference = 'Stop'
$toolsDir = $PSScriptRoot
$root = Split-Path -Parent $toolsDir
$runnerPath = Join-Path $toolsDir 'Founder-Test.ps1'
. $runnerPath

$prevEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
$headSha = (& git -C $root rev-parse HEAD 2>&1 | ForEach-Object { [string]$_ })
if ($LASTEXITCODE -ne 0) { $headSha = '(not a git checkout)' }
$ErrorActionPreference = $prevEap
Write-Host ("PowerShell {0} ({1}), {2}" -f $PSVersionTable.PSVersion, $PSVersionTable.PSEdition, [Environment]::OSVersion.VersionString)
Write-Host "HEAD: $headSha"

$script:passes = 0
$script:failures = New-Object System.Collections.Generic.List[string]
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { $script:passes++; Write-Host "PASS: $Name" }
    else { $script:failures.Add("$Name $Detail"); Write-Host "FAIL: $Name $Detail" -ForegroundColor Red }
}

$onWindows = ($PSVersionTable.PSEdition -eq 'Desktop') -or ((Get-Variable -Name IsWindows -ValueOnly -ErrorAction SilentlyContinue) -eq $true)
$stepHost = if ($onWindows) { Get-FtHostExe } else { (Get-Process -Id $PID).Path }
Write-Host "Step host: $stepHost"

# ---------------------------------------------------------------- fixture repository
$temp = Join-Path ([IO.Path]::GetTempPath()) ('founder-test-selftest-' + [Guid]::NewGuid().ToString('N').Substring(0, 12))
$repo = Join-Path $temp 'repo'
$out = Join-Path $temp 'out'
$profiles = Join-Path $temp 'profiles'
$markers = Join-Path $repo 'markers'
$utf8Bom = New-Object Text.UTF8Encoding($true)
function Write-Fixture([string]$Rel, [string]$Text) {
    $path = Join-Path $repo $Rel
    $dir = Split-Path -Parent $path
    if (-not (Test-Path -LiteralPath $dir)) { [void](New-Item -ItemType Directory -Path $dir -Force) }
    [IO.File]::WriteAllText($path, $Text.Replace("`r`n", "`n"), $utf8Bom)
}
function Invoke-FixtureGit([string[]]$GitArgs) {
    $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { $o = & git -C $repo -c user.name=fixture -c user.email=fixture@example.invalid -c core.autocrlf=false @GitArgs 2>&1; $c = $LASTEXITCODE }
    finally { $ErrorActionPreference = $prev }
    if ($c -ne 0) { throw ("git " + ($GitArgs -join ' ') + " failed: " + ($o -join ' ')) }
    return $o
}
$markerBody = @'
param([string]$Name = 'unnamed')
$dir = Join-Path (Split-Path -Parent $PSScriptRoot) 'markers'
if (-not (Test-Path -LiteralPath $dir)) { [void](New-Item -ItemType Directory -Path $dir) }
[IO.File]::WriteAllText((Join-Path $dir $Name), 'ran')
'@

# Serialize a hashtable to a data-only .psd1 (strings, bools, ints, arrays, nested hashtables).
function ConvertTo-Psd1($Value, [int]$Indent = 0) {
    $pad = ' ' * $Indent
    if ($null -eq $Value) { return '$null' }
    if ($Value -is [bool]) { if ($Value) { return '$true' } else { return '$false' } }
    if ($Value -is [int]) { return [string]$Value }
    if ($Value -is [string]) { return "'" + $Value.Replace("'", "''") + "'" }
    if ($Value -is [hashtable] -or $Value -is [Collections.Specialized.OrderedDictionary]) {
        $lines = @('@{')
        foreach ($k in $Value.Keys) { $lines += ($pad + '    ' + $k + ' = ' + (ConvertTo-Psd1 $Value[$k] ($Indent + 4))) }
        return (($lines + ($pad + '}')) -join "`n")
    }
    $items = @($Value | ForEach-Object { ConvertTo-Psd1 $_ ($Indent + 4) })
    return '@(' + ($items -join ', ') + ')'
}

$script:runCount = 0
function New-FixtureProfile([object[]]$Steps, [hashtable]$Extra = @{}) {
    $p = [ordered]@{ SchemaVersion = 1; WorkItem = 'FIXTURE'; Title = 'Founder-Test fixture'; RequiredFiles = @('CLAUDE.md'); RequireCleanTree = $true; Steps = $Steps }
    foreach ($k in $Extra.Keys) { if ($null -eq $Extra[$k]) { $p.Remove($k) } else { $p[$k] = $Extra[$k] } }
    return $p
}
function Save-Profile($ProfileData, [string]$Text = $null) {
    $script:runCount++
    $dir = Join-Path $profiles ([string]$script:runCount)
    [void](New-Item -ItemType Directory -Path $dir -Force)
    $path = Join-Path $dir 'FIXTURE.psd1'
    if (-not $Text) { $Text = ConvertTo-Psd1 $ProfileData }
    [IO.File]::WriteAllText($path, $Text, $utf8Bom)
    return $path
}
function Step([string]$Id, [string]$Path = 's/ok.ps1', [string]$Elevation = 'Any', [string]$Mode = 'ReadOnly', [hashtable]$More = @{}) {
    $s = [ordered]@{ Id = $Id; Title = "fixture $Id"; Kind = 'Script'; Mode = $Mode; Elevation = $Elevation; Required = $true; Layer = 'MOCK/UNIT'; Script = $Path; Arguments = @($Id) }
    if ($Mode -eq 'Mutating') { $s.Impact = 'writes a marker file inside the temp fixture repository' }
    foreach ($k in $More.Keys) { if ($null -eq $More[$k]) { $s.Remove($k) } else { $s[$k] = $More[$k] } }
    return $s
}
function ManualStep([string]$Id, [string]$Disposition = 'DEFERRED', [bool]$Required = $true) {
    return [ordered]@{ Id = $Id; Title = "manual $Id"; Kind = 'Manual'; Mode = 'Mutating'; Elevation = 'Admin'; Required = $Required; Layer = 'REAL_MACHINE'; Impact = 'hardware'; Disposition = $Disposition; Owner = 'Founder'; Reason = 'no hardware in self-test' }
}
function Clear-Markers { if (Test-Path -LiteralPath $markers) { Remove-Item -LiteralPath $markers -Recurse -Force } }
function Test-Marker([string]$Name) { Test-Path -LiteralPath (Join-Path $markers $Name) }
function Get-StepResult($Run, [string]$Id) { @($Run.Steps | Where-Object { $_.Id -eq $Id })[0] }

$script:lastConsole = $null
$script:clipText = $null
function Run-Ft($ProfileData, [hashtable]$Hooks = @{}, [switch]$AllowMutating, [string]$ExpectedSha, [string]$TargetSha, [string]$ProfileText, [string]$Target = '', [switch]$Capture) {
    if (-not $Target) { $Target = $repo }
    Clear-Markers
    $path = Save-Profile $ProfileData $ProfileText
    $h = @{ HostExe = $stepHost; IsElevated = { $false }; Clipboard = { param($t) $script:clipText = $t }; Stamp = ('20260101-' + ([string]$script:runCount).PadLeft(6, '0')) }
    foreach ($k in $Hooks.Keys) { $h[$k] = $Hooks[$k] }
    if ($Capture) {
        $console = New-Object System.Collections.Generic.List[string]
        $result = $null
        Invoke-FounderTest -ProfilePath $path -RepoRoot $Target -ExpectedSha $ExpectedSha -TargetSha $TargetSha -OutputRoot $out -AllowMutating:$AllowMutating -Hooks $h 6>&1 | ForEach-Object {
            if ($_ -is [System.Management.Automation.InformationRecord]) { $console.Add([string]$_) } else { $result = $_ }
        }
        $script:lastConsole = ($console -join "`n")
        return $result
    }
    return (Invoke-FounderTest -ProfilePath $path -RepoRoot $Target -ExpectedSha $ExpectedSha -TargetSha $TargetSha -OutputRoot $out -AllowMutating:$AllowMutating -Hooks $h)
}

try {
    [void](New-Item -ItemType Directory -Path $repo -Force)
    Invoke-FixtureGit @('init', '-q') | Out-Null
    Write-Fixture '.gitignore' "markers/`n"
    Write-Fixture 'CLAUDE.md' "fixture`n"
    Write-Fixture 's/ok.ps1' ($markerBody + "`nWrite-Output ('ok-out ' + `$Name)`nexit 0`n")
    Write-Fixture 's/fail.ps1' ($markerBody + "`nWrite-Output 'fail-out'`nexit 3`n")
    Write-Fixture 's/stderr.ps1' ($markerBody + "`n[Console]::Error.WriteLine('stderr-line')`nWrite-Output 'stdout-line'`nexit 0`n")
    Write-Fixture 's/throw.ps1' ($markerBody + "`nthrow 'boom'`n")
    Write-Fixture 's/product.ps1' "# product`n"
    Invoke-FixtureGit @('add', '-A') | Out-Null
    Invoke-FixtureGit @('commit', '-q', '-m', 'fixture') | Out-Null
    $fixtureHead = ([string](Invoke-FixtureGit @('rev-parse', 'HEAD'))).Trim()
    Write-Fixture 's/untracked.ps1' ($markerBody + "`nexit 0`n")

    # ------------------------------------------------------------ static checks
    $runnerAst = [Management.Automation.Language.Parser]::ParseFile($runnerPath, [ref]$null, [ref]$null)
    $evalCalls = @($runnerAst.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] -and @('Invoke-Expression', 'iex', 'Invoke-Command', 'icm') -contains $n.GetCommandName() }, $true))
    $createCalls = @($runnerAst.FindAll({ param($n) $n -is [Management.Automation.Language.InvokeMemberExpressionAst] -and [string]$n.Member -eq 'Create' -and [string]$n.Expression -match '(?i)scriptblock' }, $true))
    Check 'static: runner code calls no Invoke-Expression / Invoke-Command / ScriptBlock::Create' ($evalCalls.Count -eq 0 -and $createCalls.Count -eq 0) ("eval=$($evalCalls.Count) create=$($createCalls.Count)")
    foreach ($rel in @('tools/Founder-Test.ps1', 'tools/Test-Founder-Test.ps1', 'tools/profiles/B04.psd1')) {
        [byte[]]$b = [IO.File]::ReadAllBytes((Join-Path $root $rel))
        $bom = $b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF
        Check "encoding: $rel is UTF-8 BOM + LF" ($bom -and ([Array]::IndexOf($b, [byte]13) -lt 0))
    }
    $tokens = $null; $parseErrors = $null
    [void][Management.Automation.Language.Parser]::ParseFile($runnerPath, [ref]$tokens, [ref]$parseErrors)
    Check 'static: runner parses without errors' ($parseErrors.Count -eq 0) (($parseErrors | ForEach-Object { $_.Message }) -join '; ')

    # ------------------------------------------------------------ B04 profile
    $b04Path = Join-Path $toolsDir 'profiles/B04.psd1'
    $b04 = Read-FtProfile $b04Path
    $b04Errors = Test-FtProfile $b04 'B04'
    Check 'B04 profile: schema valid' ($b04Errors.Count -eq 0) ($b04Errors -join '; ')
    Check 'B04 profile: binds product code cca5c34 and its product paths' ($b04.ProductCodeSha -ceq 'cca5c34541ce33d1f5a1bcae24c53412cd6421e2' -and @($b04.ProductPaths).Count -eq 4)
    foreach ($s in @($b04.Steps | Where-Object { $_.Kind -eq 'Script' })) {
        Check "B04 profile: $($s.Id) entry point exists and is ReadOnly" ((Test-Path -LiteralPath (Join-Path $root $s.Script)) -and $s.Mode -ceq 'ReadOnly')
    }
    $r101 = @($b04.Steps | Where-Object { $_.Id -eq 'R1-01-OWNERSHIP' })[0]
    Check 'B04 profile: R1-01 ownership block is Manual/Mutating/Admin/DEFERRED and required' ($r101.Kind -ceq 'Manual' -and $r101.Mode -ceq 'Mutating' -and $r101.Elevation -ceq 'Admin' -and $r101.Disposition -ceq 'DEFERRED' -and $r101.Required)
    $hw = @($b04.Steps | Where-Object { $_.Layer -ceq 'REAL_MACHINE' })
    Check 'B04 profile: real-hardware scenario is present and DEFERRED' ($hw.Count -eq 1 -and $hw[0].Disposition -ceq 'DEFERRED' -and $hw[0].Required)
    Check 'B04 profile: Block A suites are NonAdmin, index check is Any' (@($b04.Steps | Where-Object { $_.Id -like 'A[1-4]-*' -and $_.Elevation -ceq 'NonAdmin' }).Count -eq 4 -and @($b04.Steps | Where-Object { $_.Id -eq 'A5-UPDATE-INDEX' -and $_.Elevation -ceq 'Any' }).Count -eq 1)

    # ------------------------------------------------------------ invalid profiles: BLOCKED before any directory or step
    $invalid = [ordered]@{
        'missing Steps' = (New-FixtureProfile @() @{ Steps = $null })
        'duplicate step Id' = (New-FixtureProfile @((Step 'S1'), (Step 'S1')))
        'bad Elevation' = (New-FixtureProfile @((Step 'S1' -Elevation 'Root')))
        'bad Mode' = (New-FixtureProfile @((Step 'S1' -Mode 'Write')))
        'lower-case enum' = (New-FixtureProfile @((Step 'S1' -Elevation 'any')))
        'unknown step key' = (New-FixtureProfile @((Step 'S1' -More @{ Command = 'Remove-Item x' })))
        'unknown top key' = (New-FixtureProfile @((Step 'S1')) @{ PreScript = 'x' })
        'path traversal' = (New-FixtureProfile @((Step 'S1' -Path '../evil.ps1')))
        'absolute path' = (New-FixtureProfile @((Step 'S1' -Path 'C:/evil.ps1')))
        'not a .ps1' = (New-FixtureProfile @((Step 'S1' -Path 'CLAUDE.md')))
        'untracked script' = (New-FixtureProfile @((Step 'S1' -Path 's/untracked.ps1')))
        'missing script' = (New-FixtureProfile @((Step 'S1' -Path 's/nope.ps1')))
        'Mutating without Impact' = (New-FixtureProfile @((Step 'S1' -Mode 'Mutating' -More @{ Impact = $null })))
        'Required not bool' = (New-FixtureProfile @((Step 'S1' -More @{ Required = 'yes' })))
        'argument with quote' = (New-FixtureProfile @((Step 'S1' -More @{ Arguments = @('a"b') })))
        'secret argument name' = (New-FixtureProfile @((Step 'S1' -More @{ Arguments = @('-Password', 'x') })))
        'Manual without Owner' = (New-FixtureProfile @((ManualStep 'M1')))
        'Manual with Script' = (New-FixtureProfile @((ManualStep 'M1')))
        'Manual bad Disposition' = (New-FixtureProfile @((ManualStep 'M1' -Disposition 'PASS')))
        'Script with Disposition' = (New-FixtureProfile @((Step 'S1' -More @{ Disposition = 'DEFERRED' })))
        'WorkItem/file mismatch' = (New-FixtureProfile @((Step 'S1')) @{ WorkItem = 'OTHER' })
        'missing required repo file' = (New-FixtureProfile @((Step 'S1')) @{ RequiredFiles = @('App/Missing.ps1') })
        'wrong repository identity' = (New-FixtureProfile @((Step 'S1')) @{ RepositoryIdentity = 'dangvien-dev/TechMaster-Deploy' })
        'ProductCodeSha without paths' = (New-FixtureProfile @((Step 'S1')) @{ ProductCodeSha = $fixtureHead })
    }
    $invalid['Manual without Owner'].Steps[0].Remove('Owner')
    $invalid['Manual with Script'].Steps[0].Script = 's/ok.ps1'
    foreach ($name in $invalid.Keys) {
        $before = @(Get-ChildItem -LiteralPath $out -ErrorAction SilentlyContinue).Count
        $r = Run-Ft $invalid[$name]
        $after = @(Get-ChildItem -LiteralPath $out -ErrorAction SilentlyContinue).Count
        Check "invalid profile ($name): BLOCKED exit 2, no evidence dir, nothing executed" ($r.ExitCode -eq 2 -and $r.Result -ceq 'BLOCKED' -and -not $r.EvidenceDir -and $before -eq $after -and -not (Test-Path -LiteralPath $markers)) $r.BlockedReason
    }
    $r = Run-Ft $null -ProfileText "@{ SchemaVersion = 1; WorkItem = 'FIXTURE'; Steps = @(`$(Remove-Item x)) }"
    Check 'invalid profile (code in .psd1): rejected as non-data, BLOCKED' ($r.ExitCode -eq 2 -and $r.BlockedReason -match 'data-only') $r.BlockedReason
    $sub = Join-Path $repo 's'
    $r = Run-Ft (New-FixtureProfile @((Step 'S1'))) -Target $sub
    Check 'repository: RepoRoot below the top level is BLOCKED' ($r.ExitCode -eq 2 -and $r.BlockedReason -match 'top level') $r.BlockedReason
    $r = Run-Ft (New-FixtureProfile @((Step 'S1'))) -ExpectedSha 'abc'
    Check 'ExpectedSha must be a full SHA' ($r.ExitCode -eq 2 -and -not $r.EvidenceDir)

    # ------------------------------------------------------------ elevation gates (injected)
    $gateProfile = New-FixtureProfile @((Step 'G-ADMIN' -Elevation 'Admin'), (Step 'G-NONADMIN' -Elevation 'NonAdmin'), (Step 'G-ANY' -Elevation 'Any'))
    $cases = @(
        @{ Name = 'not elevated'; Value = { $false }; Admin = $false; NonAdmin = $true },
        @{ Name = 'elevated'; Value = { $true }; Admin = $true; NonAdmin = $false },
        @{ Name = 'unknown'; Value = { $null }; Admin = $false; NonAdmin = $false }
    )
    foreach ($c in $cases) {
        $r = Run-Ft $gateProfile @{ IsElevated = $c.Value }
        $a = Get-StepResult $r 'G-ADMIN'; $n = Get-StepResult $r 'G-NONADMIN'; $y = Get-StepResult $r 'G-ANY'
        Check "elevation ($($c.Name)): Admin step $(if ($c.Admin) { 'runs' } else { 'NOT RUN, not executed' })" ($(if ($c.Admin) { $a.Status -ceq 'PASS' -and (Test-Marker 'G-ADMIN') } else { $a.Status -ceq 'NOT RUN' -and $null -eq $a.ExitCode -and $a.Reason -and -not (Test-Marker 'G-ADMIN') }))
        Check "elevation ($($c.Name)): NonAdmin step $(if ($c.NonAdmin) { 'runs' } else { 'NOT RUN, not executed' })" ($(if ($c.NonAdmin) { $n.Status -ceq 'PASS' -and (Test-Marker 'G-NONADMIN') } else { $n.Status -ceq 'NOT RUN' -and $null -eq $n.ExitCode -and $n.Reason -and -not (Test-Marker 'G-NONADMIN') }))
        Check "elevation ($($c.Name)): Any step runs" ($y.Status -ceq 'PASS' -and $y.ExitCode -eq 0 -and (Test-Marker 'G-ANY'))
        Check "elevation ($($c.Name)): gate mismatch makes the run INCOMPLETE (exit 4), never PASS" ($r.Result -ceq 'INCOMPLETE' -and $r.ExitCode -eq 4)
    }

    # ------------------------------------------------------------ elevation gate with the real detector (no hook)
    $real = Get-FtElevation
    if ($onWindows) { Check 'elevation (real detector): returns true/false on Windows' ($null -ne $real) }
    $hooksReal = @{ HostExe = $stepHost; Clipboard = { param($t) }; Stamp = '20260102-000001' }
    Clear-Markers
    $rr = Invoke-FounderTest -ProfilePath (Save-Profile $gateProfile) -RepoRoot $repo -OutputRoot $out -Hooks $hooksReal
    $ra = Get-StepResult $rr 'G-ADMIN'; $rn = Get-StepResult $rr 'G-NONADMIN'
    Check "elevation (real detector, elevated=$real): recorded once in the run" ($rr.Elevated -eq $real)
    Check 'elevation (real detector): Admin step runs only when elevated' ($(if ($real -eq $true) { $ra.Status -ceq 'PASS' } else { $ra.Status -ceq 'NOT RUN' -and -not (Test-Marker 'G-ADMIN') }))
    Check 'elevation (real detector): NonAdmin step runs only when not elevated' ($(if ($real -eq $false) { $rn.Status -ceq 'PASS' } else { $rn.Status -ceq 'NOT RUN' -and -not (Test-Marker 'G-NONADMIN') }))

    # ------------------------------------------------------------ mutating gate
    $mutProfile = New-FixtureProfile @((Step 'M-WRITE' -Mode 'Mutating'), (Step 'R-AFTER'))
    $script:confirmCalls = 0
    $countingConfirm = { param($s) $script:confirmCalls++; 'YES' }
    $r = Run-Ft $mutProfile @{ Confirm = $countingConfirm }
    $m = Get-StepResult $r 'M-WRITE'
    Check 'mutating: without -AllowMutating NOT RUN, no prompt, not executed' ($m.Status -ceq 'NOT RUN' -and $m.Reason -match 'AllowMutating' -and $script:confirmCalls -eq 0 -and -not (Test-Marker 'M-WRITE'))
    Check 'mutating: later read-only step still runs' ((Get-StepResult $r 'R-AFTER').Status -ceq 'PASS')
    $r = Run-Ft $mutProfile @{ Confirm = { param($s) 'no' } } -AllowMutating
    $m = Get-StepResult $r 'M-WRITE'
    Check 'mutating: flag + declined confirmation NOT RUN, not executed' ($m.Status -ceq 'NOT RUN' -and $m.Reason -match 'declined' -and -not (Test-Marker 'M-WRITE'))
    $r = Run-Ft $mutProfile @{ Confirm = { param($s) 'yes' } } -AllowMutating
    Check 'mutating: confirmation is case-sensitive (yes != YES)' ((Get-StepResult $r 'M-WRITE').Status -ceq 'NOT RUN' -and -not (Test-Marker 'M-WRITE'))
    $r = Run-Ft $mutProfile @{ Confirm = { param($s) throw 'no console' } } -AllowMutating
    $m = Get-StepResult $r 'M-WRITE'
    Check 'mutating: confirmation unavailable NOT RUN, not executed' ($m.Status -ceq 'NOT RUN' -and $m.Reason -match 'unavailable' -and -not (Test-Marker 'M-WRITE'))
    $script:order = New-Object System.Collections.Generic.List[string]
    $orderProfile = New-FixtureProfile @((Step 'R-FIRST'), (Step 'M-WRITE' -Mode 'Mutating'))
    $orderConfirm = { param($s) $script:order.Add('confirm:' + $s.Id + ':firstRan=' + (Test-Marker 'R-FIRST') + ':mutRan=' + (Test-Marker 'M-WRITE')); 'YES' }
    $r = Run-Ft $orderProfile @{ Confirm = $orderConfirm } -AllowMutating
    $m = Get-StepResult $r 'M-WRITE'
    Check 'mutating: flag + YES executes the harmless fixture step' ($m.Status -ceq 'PASS' -and $m.ExitCode -eq 0 -and (Test-Marker 'M-WRITE'))
    Check 'mutating: confirmation is asked immediately before that step' ($script:order.Count -eq 1 -and $script:order[0] -ceq 'confirm:M-WRITE:firstRan=True:mutRan=False') ($script:order -join ',')
    $adminMut = New-FixtureProfile @((Step 'M-ADMIN' -Mode 'Mutating' -Elevation 'Admin'))
    $script:confirmCalls = 0
    $r = Run-Ft $adminMut @{ Confirm = $countingConfirm } -AllowMutating
    Check 'mutating: elevation gate applies first; no prompt for a step that cannot run' ((Get-StepResult $r 'M-ADMIN').Status -ceq 'NOT RUN' -and $script:confirmCalls -eq 0)

    # ------------------------------------------------------------ exit codes and failure propagation
    $failProfile = New-FixtureProfile @((Step 'F-FAIL' -Path 's/fail.ps1'), (Step 'F-OK'), (Step 'F-THROW' -Path 's/throw.ps1'), (Step 'F-STDERR' -Path 's/stderr.ps1'))
    $r = Run-Ft $failProfile
    $f1 = Get-StepResult $r 'F-FAIL'; $f2 = Get-StepResult $r 'F-OK'; $f3 = Get-StepResult $r 'F-THROW'; $f4 = Get-StepResult $r 'F-STDERR'
    Check 'exit codes: failing step keeps its own exit code 3' ($f1.Status -ceq 'FAIL' -and $f1.ExitCode -eq 3) ("status=$($f1.Status) code=$($f1.ExitCode)")
    Check 'exit codes: later success does not mask the earlier failure' ($f2.Status -ceq 'PASS' -and $f2.ExitCode -eq 0 -and $r.Result -ceq 'FAIL' -and $r.ExitCode -eq 1)
    Check 'exit codes: script that throws is FAIL with nonzero exit' ($f3.Status -ceq 'FAIL' -and $f3.ExitCode -ne 0 -and $null -ne $f3.ExitCode)
    Check 'exit codes: stderr output alone does not fail a step' ($f4.Status -ceq 'PASS' -and $f4.ExitCode -eq 0)
    $stderrLog = [IO.File]::ReadAllText((Join-Path $r.EvidenceDir 'steps/F-STDERR.log'))
    Check 'exit codes: step log keeps stdout and stderr' ($stderrLog.Contains('stdout-line') -and $stderrLog.Contains('stderr-line'))
    $optional = New-FixtureProfile @((Step 'O-FAIL' -Path 's/fail.ps1' -More @{ Required = $false }), (Step 'O-OK'))
    $r = Run-Ft $optional
    Check 'exit codes: optional failing step is recorded FAIL but does not fail the run' ((Get-StepResult $r 'O-FAIL').Status -ceq 'FAIL' -and $r.ExitCode -eq 0)
    $expected = New-FixtureProfile @((Step 'E-THREE' -Path 's/fail.ps1' -More @{ ExpectedExitCode = 3 }))
    $r = Run-Ft $expected
    Check 'exit codes: ExpectedExitCode is honoured' ((Get-StepResult $r 'E-THREE').Status -ceq 'PASS' -and $r.ExitCode -eq 0)

    # ------------------------------------------------------------ manual / deferred, PASS run
    $manual = New-FixtureProfile @((Step 'P-OK'), (ManualStep 'HW-DEVICE'), (ManualStep 'OPT-MANUAL' -Disposition 'NOT RUN' -Required $false))
    $r = Run-Ft $manual -AllowMutating -Hooks @{ IsElevated = { $true }; Confirm = { param($s) 'YES' } }
    $hwr = Get-StepResult $r 'HW-DEVICE'
    Check 'manual: DEFERRED with owner and reason, never executed, exit code null' ($hwr.Status -ceq 'DEFERRED' -and $null -eq $hwr.ExitCode -and $hwr.Reason -match 'Founder' -and -not $hwr.Log)
    Check 'manual: required DEFERRED step makes the run INCOMPLETE (exit 4), not PASS' ($r.Result -ceq 'INCOMPLETE' -and $r.ExitCode -eq 4)
    Check 'manual: optional NOT RUN step is reported' ((Get-StepResult $r 'OPT-MANUAL').Status -ceq 'NOT RUN')
    $pass = New-FixtureProfile @((Step 'P-ONE'), (Step 'P-TWO'), (ManualStep 'OPT' -Disposition 'DEFERRED' -Required $false))
    $r = Run-Ft $pass -ExpectedSha $fixtureHead
    Check 'pass: all required steps PASS -> PASS exit 0' ($r.Result -ceq 'PASS' -and $r.ExitCode -eq 0)

    # ------------------------------------------------------------ evidence package and manifest
    $dir = $r.EvidenceDir
    Check 'evidence: unique directory <WorkItem>-<stamp> under the output root' ($dir -and (Split-Path -Leaf $dir) -ceq ('FIXTURE-' + $r.Stamp) -and (Test-FtSamePath (Split-Path -Parent $dir) $out))
    foreach ($f in @('transcript.log', 'environment.json', 'profile.psd1', 'summary.json', 'summary.txt', 'manifest.sha256', 'steps/P-ONE.log', 'steps/P-TWO.log')) {
        Check "evidence: $f exists" (Test-Path -LiteralPath (Join-Path $dir $f))
    }
    $transcriptText = [IO.File]::ReadAllText((Join-Path $dir 'transcript.log'))
    Check 'evidence: transcript contains step output' ($transcriptText.Contains('ok-out P-ONE'))
    $envJson = [IO.File]::ReadAllText((Join-Path $dir 'environment.json')) | ConvertFrom-Json
    Check 'evidence: environment has repo root, HEAD, status, clean state' ((Test-FtSamePath $envJson.Repository.Root $repo) -and $envJson.Repository.Head -ceq $fixtureHead -and $envJson.Repository.WorkingTree -ceq 'CLEAN' -and $null -ne $envJson.Repository.StatusShort)
    Check 'evidence: environment has machine, Windows, PowerShell, elevation, runner and profile hashes' ($envJson.Machine.Name -and $envJson.Machine.Windows.OSVersionString -and $envJson.PowerShell.Version -and $envJson.PowerShell.Edition -and $null -ne $envJson.Process.Elevated -and $envJson.Runner.Sha256 -match '^[0-9a-f]{64}$' -and $envJson.Profile.Sha256 -match '^[0-9a-f]{64}$')
    $sumJson = [IO.File]::ReadAllText((Join-Path $dir 'summary.json')) | ConvertFrom-Json
    $s1 = @($sumJson.Steps | Where-Object { $_.Id -eq 'P-ONE' })[0]
    Check 'evidence: summary.json records id, mode, elevation, start/end, status, exit code, log' ($s1.Mode -ceq 'ReadOnly' -and $s1.Elevation -ceq 'Any' -and $s1.StartedAt -and $s1.EndedAt -and $s1.Status -ceq 'PASS' -and $s1.ExitCode -eq 0 -and $s1.Log -ceq 'steps/P-ONE.log')
    $s3 = @($sumJson.Steps | Where-Object { $_.Id -eq 'OPT' })[0]
    Check 'evidence: summary.json keeps null exit code and reason for a step not executed' ($null -eq $s3.ExitCode -and $s3.Status -ceq 'DEFERRED' -and $s3.Reason)
    Check 'evidence: summary.json records tested HEAD' ($sumJson.TestedHead -ceq $fixtureHead -and $sumJson.ExpectedSha -ceq $fixtureHead)
    $manifestLines = @([IO.File]::ReadAllLines((Join-Path $dir 'manifest.sha256')) | Where-Object { $_ })
    $listed = @($manifestLines | ForEach-Object { $_.Substring(66) })
    $onDisk = @(Get-ChildItem -LiteralPath $dir -Recurse -File | ForEach-Object { $_.FullName.Substring($dir.Length + 1).Replace('\', '/') } | Where-Object { $_ -ne 'manifest.sha256' })
    Check 'manifest: lists every evidence file except itself' ($listed.Count -eq $onDisk.Count -and @($onDisk | Where-Object { $listed -cnotcontains $_ }).Count -eq 0 -and $listed -cnotcontains 'manifest.sha256')
    $p1Hash = @($manifestLines | Where-Object { $_.EndsWith('  steps/P-ONE.log') })[0].Substring(0, 64)
    $sha = [Security.Cryptography.SHA256]::Create()
    $independent = (($sha.ComputeHash([IO.File]::ReadAllBytes((Join-Path $dir 'steps/P-ONE.log'))) | ForEach-Object { $_.ToString('x2') }) -join '')
    Check 'manifest: hash matches an independent SHA-256' ($p1Hash -ceq $independent)
    Check 'manifest: verifies after the run' ($r.Integrity -like 'VERIFIED*' -and (Test-FtManifest $dir).Ok)

    $copy = Join-Path $temp 'tamper'
    Copy-Item -LiteralPath $dir -Destination $copy -Recurse
    [IO.File]::AppendAllText((Join-Path $copy 'steps/P-ONE.log'), 'x')
    $t = Test-FtManifest $copy
    Check 'manifest: modified file is detected' (-not $t.Ok -and ($t.Errors -join ';') -match 'hash mismatch: steps/P-ONE.log')
    Remove-Item -LiteralPath $copy -Recurse -Force; Copy-Item -LiteralPath $dir -Destination $copy -Recurse
    [IO.File]::WriteAllText((Join-Path $copy 'extra.txt'), 'x')
    Check 'manifest: extra file is detected' ((Test-FtManifest $copy).Errors -join ';' -match 'not in manifest: extra.txt')
    Remove-Item -LiteralPath $copy -Recurse -Force; Copy-Item -LiteralPath $dir -Destination $copy -Recurse
    Remove-Item -LiteralPath (Join-Path $copy 'summary.txt')
    Check 'manifest: missing file is detected' ((Test-FtManifest $copy).Errors -join ';' -match 'listed file missing: summary.txt')
    Remove-Item -LiteralPath (Join-Path $copy 'manifest.sha256')
    Check 'manifest: missing manifest fails verification' (-not (Test-FtManifest $copy).Ok)

    # ------------------------------------------------------------ collision: never overwrite prior evidence
    $marker = Join-Path $dir 'summary.txt'
    $beforeText = [IO.File]::ReadAllText($marker)
    $collide = @{ Stamp = $r.Stamp }
    $r2 = Run-Ft $pass $collide
    Check 'collision: existing evidence directory -> BLOCKED exit 2' ($r2.ExitCode -eq 2 -and $r2.BlockedReason -match 'collision') $r2.BlockedReason
    Check 'collision: prior evidence untouched and still verifies' ([IO.File]::ReadAllText($marker) -ceq $beforeText -and (Test-FtManifest $dir).Ok)

    # ------------------------------------------------------------ SHA, clean tree and product binding
    $r = Run-Ft $pass -ExpectedSha ('0' * 40)
    Check 'SHA mismatch: BLOCKED exit 2, no step executed' ($r.ExitCode -eq 2 -and $r.BlockedReason -match 'does not match' -and -not (Test-Marker 'P-ONE') -and (Get-StepResult $r 'P-ONE').Status -ceq 'NOT RUN')
    Check 'SHA mismatch: blocked run still leaves a verifiable evidence package' ($r.EvidenceDir -and (Test-FtManifest $r.EvidenceDir).Ok)
    $bound = New-FixtureProfile @((Step 'B-OK')) @{ ProductCodeSha = $fixtureHead; ProductPaths = @('s/product.ps1') }
    Write-Fixture 'CLAUDE.md' "fixture docs change`n"
    Invoke-FixtureGit @('commit', '-q', '-am', 'docs only') | Out-Null
    $r = Run-Ft $bound
    Check 'product binding: docs-only commit after product SHA keeps product paths identical' ($r.ExitCode -eq 0 -and $r.ProductBinding -ceq 'product paths identical') $r.BlockedReason
    Write-Fixture 's/product.ps1' "# product changed`n"
    $r = Run-Ft $bound -Hooks @{}
    Check 'dirty tree: tracked change -> BLOCKED exit 2' ($r.ExitCode -eq 2 -and $r.BlockedReason -match 'clean tree' -and -not (Test-Marker 'B-OK'))
    Invoke-FixtureGit @('commit', '-q', '-am', 'product change') | Out-Null
    $r = Run-Ft $bound
    Check 'product binding: changed product path -> BLOCKED exit 2' ($r.ExitCode -eq 2 -and $r.BlockedReason -match 'product paths at HEAD differ' -and -not (Test-Marker 'B-OK')) $r.BlockedReason
    $missingSha = New-FixtureProfile @((Step 'B-OK')) @{ ProductCodeSha = ('1' * 40); ProductPaths = @('s/product.ps1') }
    $r = Run-Ft $missingSha
    Check 'product binding: unknown product SHA -> BLOCKED exit 2' ($r.ExitCode -eq 2 -and $r.BlockedReason -match 'not present') $r.BlockedReason

    # ------------------------------------------------------------ -TargetSha: temporary worktree, clone never checked out
    Write-Fixture 'later.txt' "only in later commits`n"
    Invoke-FixtureGit @('add', 'later.txt') | Out-Null
    Invoke-FixtureGit @('commit', '-q', '-m', 'later file') | Out-Null
    $wtParent = Join-Path $temp 'wt'
    [void](New-Item -ItemType Directory -Path $wtParent -Force)
    function Get-CloneSnapshot {
        $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
        try {
            $snap = [ordered]@{
                Head = ([string](& git -C $repo rev-parse HEAD)).Trim()
                Branch = ([string](& git -C $repo symbolic-ref -q HEAD)).Trim()
                Status = (@(& git -C $repo status --porcelain --untracked-files=no) -join "`n")
                Reflog = @(& git -C $repo reflog show --format=%H HEAD).Count
                Worktrees = (@(& git -C $repo worktree list --porcelain) -join "`n")
            }
        } finally { $ErrorActionPreference = $prev }
        return $snap
    }
    function Test-SameClone($A, $B) { return ($A.Head -ceq $B.Head -and $A.Branch -ceq $B.Branch -and $A.Status -ceq $B.Status -and $A.Reflog -eq $B.Reflog -and $A.Worktrees -ceq $B.Worktrees) }
    function Get-Cleanup($Run, [string]$Prefix) { @($Run.Cleanup | Where-Object { $_.Resource.StartsWith($Prefix) })[0] }
    $tProfile = New-FixtureProfile @((Step 'T-ONE'), (Step 'T-TWO'))

    $before = Get-CloneSnapshot
    $r = Run-Ft $tProfile -TargetSha $fixtureHead -Hooks @{ WorktreeParent = $wtParent }
    $after = Get-CloneSnapshot
    $wtc = Get-Cleanup $r 'worktree '
    Check 'target: steps run on the target SHA in a temporary worktree -> PASS exit 0' ($r.ExitCode -eq 0 -and $r.Result -ceq 'PASS' -and $r.Head -ceq $fixtureHead -and $r.RepoRoot -ne $repo) $r.BlockedReason
    Check 'target: step log comes from the worktree run' ([IO.File]::ReadAllText((Join-Path $r.EvidenceDir 'steps/T-ONE.log')).Contains('ok-out T-ONE'))
    Check 'target: worktree REMOVED, folder gone, not registered' ($wtc.Status -ceq 'REMOVED' -and -not (Test-Path -LiteralPath $r.RepoRoot) -and -not $after.Worktrees.Contains((Split-Path -Leaf $r.RepoRoot)) -and (Split-Path -Leaf $r.RepoRoot).StartsWith('founder-test-FIXTURE-'))
    Check 'target: clone branch, HEAD, tracked status and HEAD reflog unchanged (never checked out)' ((Test-SameClone $before $after) -and (Get-Cleanup $r 'clone ').Status -ceq 'UNCHANGED') ("before=$($before.Branch)@$($before.Head) reflog $($before.Reflog); after=$($after.Branch)@$($after.Head) reflog $($after.Reflog)")
    Check 'target: evidence stays under the clone output root, not in the worktree' ((Test-Path -LiteralPath $r.EvidenceDir) -and (Test-FtManifest $r.EvidenceDir).Ok -and (Test-FtSamePath (Split-Path -Parent $r.EvidenceDir) $out))
    $tsum = [IO.File]::ReadAllText((Join-Path $r.EvidenceDir 'summary.txt'))
    $tjson = [IO.File]::ReadAllText((Join-Path $r.EvidenceDir 'summary.json')) | ConvertFrom-Json
    Check 'target: summary.txt and summary.json record cleanup/restore status' ($tsum.Contains('Cleanup REMOVED') -and $tsum.Contains('Cleanup UNCHANGED') -and $tsum.Contains('Cleanup/restore: OK') -and $tjson.CleanupResult -ceq 'OK' -and @($tjson.Cleanup).Count -eq 2 -and $tjson.TargetSha -ceq $fixtureHead)
    $envT = [IO.File]::ReadAllText((Join-Path $r.EvidenceDir 'environment.json')) | ConvertFrom-Json
    Check 'target: environment records clone, target SHA, worktree and clone state before' ((Test-FtSamePath $envT.Source.Clone $repo) -and $envT.Source.TargetSha -ceq $fixtureHead -and $envT.Source.CloneBefore.Head -ceq $before.Head)

    # A dirty source clone is allowed and left exactly as it was.
    Write-Fixture 'CLAUDE.md' "uncommitted founder edit`n"
    $before = Get-CloneSnapshot
    $r = Run-Ft $tProfile -TargetSha $fixtureHead -Hooks @{ WorktreeParent = $wtParent }
    $after = Get-CloneSnapshot
    Check 'target: dirty source clone is not touched; run uses the clean worktree' ($r.ExitCode -eq 0 -and (Test-SameClone $before $after) -and [IO.File]::ReadAllText((Join-Path $repo 'CLAUDE.md')).Contains('uncommitted founder edit'))
    Invoke-FixtureGit @('checkout', '-q', '--', 'CLAUDE.md') | Out-Null

    # Failure after the worktree exists (injected) -> BLOCKED, cleanup still runs.
    $before = Get-CloneSnapshot
    $r = Run-Ft $tProfile -TargetSha $fixtureHead -Hooks @{ WorktreeParent = $wtParent; AfterTargetCreated = { param($w) throw 'injected failure after checkout' } }
    $after = Get-CloneSnapshot
    Check 'target failure after checkout: BLOCKED exit 2, no step executed' ($r.ExitCode -eq 2 -and $r.BlockedReason -match 'injected failure after checkout' -and @($r.Steps | Where-Object { $_.Status -cne 'NOT RUN' -or $null -ne $_.ExitCode }).Count -eq 0)
    Check 'target failure after checkout: worktree REMOVED and clone UNCHANGED' ((Get-Cleanup $r 'worktree ').Status -ceq 'REMOVED' -and (Get-Cleanup $r 'clone ').Status -ceq 'UNCHANGED' -and (Test-SameClone $before $after) -and @(Get-ChildItem -LiteralPath $wtParent).Count -eq 0)
    Check 'target failure after checkout: evidence package still verifies' ((Test-FtManifest $r.EvidenceDir).Ok -and [IO.File]::ReadAllText((Join-Path $r.EvidenceDir 'summary.txt')).Contains('Cleanup/restore: OK'))

    # Real check failure inside the worktree (required file only in later commits).
    $r = Run-Ft (New-FixtureProfile @((Step 'T-ONE')) @{ RequiredFiles = @('CLAUDE.md', 'later.txt') }) -TargetSha $fixtureHead -Hooks @{ WorktreeParent = $wtParent }
    Check 'target check failure inside worktree: BLOCKED exit 2, worktree REMOVED' ($r.ExitCode -eq 2 -and $r.BlockedReason -match 'later.txt' -and (Get-Cleanup $r 'worktree ').Status -ceq 'REMOVED' -and @(Get-ChildItem -LiteralPath $wtParent).Count -eq 0) $r.BlockedReason

    # A failing step in the worktree keeps its exit code; cleanup still OK.
    $r = Run-Ft (New-FixtureProfile @((Step 'T-FAIL' -Path 's/fail.ps1'), (Step 'T-OK'))) -TargetSha $fixtureHead -Hooks @{ WorktreeParent = $wtParent }
    Check 'target step failure: FAIL exit 1 with exit code 3 kept, cleanup OK' ($r.ExitCode -eq 1 -and (Get-StepResult $r 'T-FAIL').ExitCode -eq 3 -and $r.CleanupResult -ceq 'OK')

    # Cleanup failure (injected with a real git lock): never reported as success.
    $script:lockedPath = $null
    $lockHook = { param($w) $script:lockedPath = $w.Path; $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'; & git -C $repo worktree lock $w.Path 2>&1 | Out-Null; $ErrorActionPreference = $prev }
    $r = Run-Ft $tProfile -TargetSha $fixtureHead -Hooks @{ WorktreeParent = $wtParent; BeforeCleanup = $lockHook }
    $wtc = Get-Cleanup $r 'worktree '
    Check 'cleanup failure: CLEANUP_FAILED exit 5 although all steps passed' ($r.ExitCode -eq 5 -and $r.Result -ceq 'CLEANUP_FAILED' -and $r.StepResult -ceq 'PASS') ("exit=$($r.ExitCode) result=$($r.Result)")
    Check 'cleanup failure: worktree FAILED with git exit code and the manual removal command' ($wtc.Status -ceq 'FAILED' -and $wtc.Detail -match 'git worktree remove exit' -and $wtc.Detail.Contains('worktree remove --force') -and (Test-Path -LiteralPath $script:lockedPath))
    $csum = [IO.File]::ReadAllText((Join-Path $r.EvidenceDir 'summary.txt'))
    Check 'cleanup failure: summary and clipboard text say CLEANUP_FAILED, not PASS' ($csum.Contains('Result: CLEANUP_FAILED (exit 5) | steps: PASS') -and $csum.Contains('Cleanup FAILED') -and $script:clipText.Contains('CLEANUP_FAILED') -and -not $script:clipText.Contains('Result: PASS'))
    Check 'cleanup failure: evidence package still verifies' ((Test-FtManifest $r.EvidenceDir).Ok)
    $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    & git -C $repo worktree unlock $script:lockedPath 2>&1 | Out-Null
    & git -C $repo worktree remove --force $script:lockedPath 2>&1 | Out-Null
    $ErrorActionPreference = $prev

    # Clone drift during the run: reported, never overwritten.
    $branchRef = ([string](Invoke-FixtureGit @('symbolic-ref', '--short', 'HEAD'))).Trim()
    $driftHook = { param($w) $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'; & git -C $repo checkout -q --detach $fixtureHead 2>&1 | Out-Null; $ErrorActionPreference = $prev }
    $r = Run-Ft $tProfile -TargetSha $fixtureHead -Hooks @{ WorktreeParent = $wtParent; BeforeCleanup = $driftHook }
    $cc = Get-Cleanup $r 'clone '
    $nowHead = ([string](Invoke-FixtureGit @('rev-parse', 'HEAD'))).Trim()
    Check 'clone drift: SKIPPED_DRIFT, CLEANUP_FAILED exit 5' ($cc.Status -ceq 'SKIPPED_DRIFT' -and $cc.Detail -match 'Branch changed' -and $r.ExitCode -eq 5) $cc.Detail
    Check 'clone drift: runner does not overwrite the external change' ($nowHead -ceq $fixtureHead -and (Get-Cleanup $r 'worktree ').Status -ceq 'REMOVED')
    Invoke-FixtureGit @('checkout', '-q', $branchRef) | Out-Null

    # Fail-closed clone snapshot: unreadable git state is FAILED, never UNCHANGED/SKIPPED_DRIFT.
    $good = Get-FtCloneState $repo
    Check 'clone state: readable repository -> every field Ok, no errors' ($good.HeadOk -and $good.BranchOk -and $good.TrackedStatusOk -and $good.ReflogEntriesOk -and $good.Errors.Count -eq 0 -and $good.Head -ceq ([string](Invoke-FixtureGit @('rev-parse', 'HEAD'))).Trim())
    $notRepo = Join-Path $temp 'not-a-repo'
    [void](New-Item -ItemType Directory -Path $notRepo -Force)
    $bad = Get-FtCloneState $notRepo
    Check 'clone state: not a repository -> every field flagged unreadable with git errors' (-not $bad.HeadOk -and -not $bad.BranchOk -and -not $bad.TrackedStatusOk -and -not $bad.ReflogEntriesOk -and $bad.Errors.Count -eq 4 -and $null -eq $bad.Head)
    Invoke-FixtureGit @('checkout', '-q', '--detach', 'HEAD') | Out-Null
    $det = Get-FtCloneState $repo
    Check 'clone state: detached HEAD is readable (symbolic-ref exit 1), not an error' ($det.BranchOk -and $det.Branch -ceq '(detached)' -and $det.Errors.Count -eq 0)
    Invoke-FixtureGit @('checkout', '-q', $branchRef) | Out-Null
    function Copy-Snap($Snap, [hashtable]$Change) { $c = [ordered]@{}; foreach ($k in $Snap.Keys) { $c[$k] = $Snap[$k] }; foreach ($k in $Change.Keys) { $c[$k] = $Change[$k] }; return $c }
    Check 'compare: identical readable snapshots -> UNCHANGED' ((Compare-FtCloneState $good (Copy-Snap $good @{})).Status -ceq 'UNCHANGED')
    Check 'compare: readable but different -> SKIPPED_DRIFT' ((Compare-FtCloneState $good (Copy-Snap $good @{ Head = ('4' * 40) })).Status -ceq 'SKIPPED_DRIFT')
    $c1 = Compare-FtCloneState $good (Copy-Snap $good @{ TrackedStatus = $null; TrackedStatusOk = $false })
    Check 'compare: one field unreadable after only -> FAILED' ($c1.Status -ceq 'FAILED' -and ($c1.Unreadable -join ',') -ceq 'TrackedStatus unreadable after')
    $c2 = Compare-FtCloneState (Copy-Snap $good @{ ReflogEntries = $null; ReflogEntriesOk = $false }) $good
    Check 'compare: one field unreadable before only -> FAILED' ($c2.Status -ceq 'FAILED' -and ($c2.Unreadable -join ',') -ceq 'ReflogEntries unreadable before')
    $c3 = Compare-FtCloneState $bad (Copy-Snap $bad @{})
    Check 'compare: unreadable on both sides with identical values -> FAILED, not UNCHANGED' ($c3.Status -ceq 'FAILED' -and $c3.Unreadable.Count -eq 8)
    $c4 = Compare-FtCloneState (Copy-Snap $good @{ HeadOk = $null }) $good
    Check 'compare: missing flag counts as unreadable -> FAILED' ($c4.Status -ceq 'FAILED')
    Check 'compare: no after snapshot -> FAILED' ((Compare-FtCloneState $good $null).Status -ceq 'FAILED')

    # End to end, one field after the run: corrupt the clone index just before cleanup (git status fails).
    $indexPath = Join-Path $repo '.git/index'
    $script:indexBackup = [IO.File]::ReadAllBytes($indexPath)
    $corruptIndex = { param($w) [IO.File]::WriteAllText((Join-Path $repo '.git/index'), 'not an index') }
    $r = Run-Ft $tProfile -TargetSha $fixtureHead -Hooks @{ WorktreeParent = $wtParent; BeforeCleanup = $corruptIndex }
    [IO.File]::WriteAllBytes($indexPath, $script:indexBackup)
    $cc = Get-Cleanup $r 'clone '
    Check 'clone unreadable after run (index corrupt): clone FAILED, CLEANUP_FAILED exit 5, steps PASS' ($cc.Status -ceq 'FAILED' -and $cc.Detail -match 'TrackedStatus unreadable after' -and $r.ExitCode -eq 5 -and $r.Result -ceq 'CLEANUP_FAILED' -and $r.StepResult -ceq 'PASS') ("status=$($cc.Status) exit=$($r.ExitCode) detail=$($cc.Detail)")
    Check 'clone unreadable after run: worktree still REMOVED, summary says FAILED' ((Get-Cleanup $r 'worktree ').Status -ceq 'REMOVED' -and [IO.File]::ReadAllText((Join-Path $r.EvidenceDir 'summary.txt')).Contains('Cleanup FAILED        clone'))

    # End to end, every field after the run: the clone's .git is unreachable during cleanup.
    $gitDir = Join-Path $repo '.git'; $gitOff = Join-Path $repo '.git-off'
    $script:wtLeft = $null
    $hideGit = { param($w) $script:wtLeft = $w.Path; Rename-Item -LiteralPath (Join-Path $repo '.git') -NewName '.git-off' }
    $r = Run-Ft $tProfile -TargetSha $fixtureHead -Hooks @{ WorktreeParent = $wtParent; BeforeCleanup = $hideGit }
    if (Test-Path -LiteralPath $gitOff) { Rename-Item -LiteralPath $gitOff -NewName '.git' }
    $cc = Get-Cleanup $r 'clone '
    Check 'clone unreadable after run (.git missing): clone FAILED for all fields, exit 5' ($cc.Status -ceq 'FAILED' -and ([regex]::Matches($cc.Detail, 'unreadable after')).Count -eq 4 -and $r.ExitCode -eq 5) ("status=$($cc.Status) exit=$($r.ExitCode)")
    Check 'clone unreadable after run (.git missing): worktree removal reported FAILED, never OK' ((Get-Cleanup $r 'worktree ').Status -ceq 'FAILED' -and $r.CleanupResult -match '^FAILED')
    $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    & git -C $repo worktree remove --force $script:wtLeft 2>&1 | Out-Null
    $ErrorActionPreference = $prev
    Check 'clone restored for later tests' ((Get-FtCloneState $repo).Errors.Count -eq 0 -and -not (Test-Path -LiteralPath $script:wtLeft))

    # Preconditions before anything is created.
    $r = Run-Ft $tProfile -TargetSha ('2' * 40) -Hooks @{ WorktreeParent = $wtParent }
    Check 'target: unknown target SHA -> BLOCKED exit 2, nothing created' ($r.ExitCode -eq 2 -and $r.BlockedReason -match 'not present' -and -not $r.EvidenceDir -and @(Get-ChildItem -LiteralPath $wtParent).Count -eq 0)
    $r = Run-Ft $tProfile -TargetSha $fixtureHead -ExpectedSha ('3' * 40) -Hooks @{ WorktreeParent = $wtParent }
    Check 'target: ExpectedSha different from TargetSha -> BLOCKED exit 2' ($r.ExitCode -eq 2 -and $r.BlockedReason -match 'differ' -and -not $r.EvidenceDir)

    # Default temporary location (%TEMP%) is also removed.
    $r = Run-Ft $tProfile -TargetSha $fixtureHead
    Check 'target: default %TEMP% worktree REMOVED' ($r.ExitCode -eq 0 -and (Get-Cleanup $r 'worktree ').Status -ceq 'REMOVED' -and -not (Test-Path -LiteralPath $r.RepoRoot))

    # ------------------------------------------------------------ clipboard success and fallback
    $script:clipText = $null
    $r = Run-Ft $pass -Capture
    Check 'clipboard: summary copied with work item, tested HEAD, result, step statuses and evidence path' ($r.Clipboard -ceq 'copied' -and $script:clipText.Contains('FOUNDER-TEST FIXTURE') -and $script:clipText.Contains($r.Head) -and $script:clipText.Contains('Result: PASS (exit 0)') -and $script:clipText.Contains('P-ONE') -and $script:clipText.Contains($r.EvidenceDir))
    Check 'clipboard: console also has the summary and exact evidence path' ($script:lastConsole.Contains('Result: PASS (exit 0)') -and $script:lastConsole.Contains('Evidence directory: ' + $r.EvidenceDir))
    $r = Run-Ft $pass -Hooks @{ Clipboard = { param($t) throw 'clipboard not available' } } -Capture
    Check 'clipboard: failure does not change the result or exit code' ($r.ExitCode -eq 0 -and $r.Result -ceq 'PASS' -and $r.Clipboard -match '^unavailable')
    Check 'clipboard: fallback console has full summary, statuses and exact evidence path' ($script:lastConsole.Contains('Result: PASS (exit 0)') -and $script:lastConsole.Contains('P-TWO') -and $script:lastConsole.Contains('Evidence directory: ' + $r.EvidenceDir) -and $script:lastConsole.Contains('Clipboard: unavailable'))

    # ------------------------------------------------------------ command line (child process)
    $cliArgs = @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', $runnerPath)
    $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try {
        $o = & $stepHost @cliArgs -WorkItem 'bad name' 2>&1; $c1 = $LASTEXITCODE
        $o = & $stepHost @cliArgs -WorkItem 'NO-SUCH-PROFILE' -RepoRoot $repo -OutputRoot $out 2>&1; $c2 = $LASTEXITCODE
        $o = & $stepHost @cliArgs -WorkItem 'B04' -RepoRoot $repo -OutputRoot $out 2>&1; $c3 = $LASTEXITCODE; $o3 = ($o | ForEach-Object { [string]$_ }) -join "`n"
        $o = & $stepHost @cliArgs -VerifyManifest $dir 2>&1; $c4 = $LASTEXITCODE
        [IO.File]::AppendAllText((Join-Path $dir 'summary.txt'), 'tamper')
        $o = & $stepHost @cliArgs -VerifyManifest $dir 2>&1; $c5 = $LASTEXITCODE
    } finally { $ErrorActionPreference = $prev }
    Check 'cli: invalid -WorkItem name exits 2' ($c1 -eq 2) "exit $c1"
    Check 'cli: missing profile exits 2' ($c2 -eq 2) "exit $c2"
    Check 'cli: B04 profile against a foreign repository exits 2 (identity check)' ($c3 -eq 2 -and $o3 -match 'expected repository file missing') "exit $c3"
    Check 'cli: -VerifyManifest on an intact package exits 0' ($c4 -eq 0) "exit $c4"
    Check 'cli: -VerifyManifest on a tampered package exits 3' ($c5 -eq 3) "exit $c5"

    # ------------------------------------------------------------ real Founder confirmation (opt-in)
    if ($InteractiveConfirmation) {
        Write-Host ''
        Write-Host 'INTERACTIVE: three runs of a harmless fixture step (writes markers\M-WRITE in the temp fixture repo).' -ForegroundColor Yellow
        $ih = @{ HostExe = $stepHost; IsElevated = { $false }; Clipboard = { param($t) } }
        Clear-Markers; $ih.Stamp = '20260103-000001'
        $i1 = Invoke-FounderTest -ProfilePath (Save-Profile $mutProfile) -RepoRoot $repo -OutputRoot $out -Hooks $ih
        Check 'interactive: without -AllowMutating no prompt, NOT RUN' ((Get-StepResult $i1 'M-WRITE').Status -ceq 'NOT RUN' -and -not (Test-Marker 'M-WRITE'))
        Write-Host 'At the next prompt type NO.' -ForegroundColor Yellow
        Clear-Markers; $ih.Stamp = '20260103-000002'
        $i2 = Invoke-FounderTest -ProfilePath (Save-Profile $mutProfile) -RepoRoot $repo -OutputRoot $out -AllowMutating -Hooks $ih
        Check 'interactive: Founder declines -> NOT RUN, not executed' ((Get-StepResult $i2 'M-WRITE').Status -ceq 'NOT RUN' -and -not (Test-Marker 'M-WRITE'))
        Write-Host 'At the next prompt type YES.' -ForegroundColor Yellow
        Clear-Markers; $ih.Stamp = '20260103-000003'
        $i3 = Invoke-FounderTest -ProfilePath (Save-Profile $mutProfile) -RepoRoot $repo -OutputRoot $out -AllowMutating -Hooks $ih
        Check 'interactive: Founder types YES -> harmless fixture step runs' ((Get-StepResult $i3 'M-WRITE').Status -ceq 'PASS' -and (Test-Marker 'M-WRITE'))
    } else {
        Write-Host 'SKIP: interactive Founder confirmation (run with -InteractiveConfirmation on the VM).'
    }
} finally {
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue }
}

Write-Host ''
Write-Host "Founder-Test: $($script:passes) passed, $($script:failures.Count) failed (PowerShell $($PSVersionTable.PSVersion), HEAD $headSha)"
if ($script:failures.Count -gt 0) { throw "Founder-Test self-tests failed:`n - " + ($script:failures -join "`n - ") }
