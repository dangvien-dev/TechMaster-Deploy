#Requires -Version 5.1
<#
.SYNOPSIS
    Deterministic tests for Checker v1 (Issue #105). Windows PowerShell 5.1.
.DESCRIPTION
    Unit/mock, failure-injection, authority-boundary, no-mutation, output-isolation
    and static-inspection tests. Mocks do NOT prove live GitHub or Windows runtime
    behaviour; tests that need an environment this host lacks report DEFERRED, never PASS.
    All test artifacts are created under a unique directory in %TEMP% (outside the repository).
.PARAMETER Group
    Optional subset: Logic, Http, Output, Rules, Report, Static. Default: all.
.PARAMETER RequirePS51
    When set, a non-5.1 host fails the runtime check instead of reporting DEFERRED.
#>
[CmdletBinding()]
param(
    [string[]]$Group = @('Logic', 'Http', 'Output', 'Rules', 'Report', 'Static'),
    [switch]$RequirePS51
)

$ErrorActionPreference = 'Stop'
# With -File, 'A,B' arrives as one string; split it.
$Group = @($Group | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
$script:ToolsRoot = $PSScriptRoot
$script:CheckerDir = Join-Path $PSScriptRoot 'Checker'
$script:CorePath = Join-Path $script:CheckerDir 'Checker.Core.ps1'
$script:InvokePath = Join-Path $script:CheckerDir 'Invoke-Checker.ps1'
$script:SelfPath = $MyInvocation.MyCommand.Path

if (Test-Path -LiteralPath $script:CorePath) { . $script:CorePath }

# ---------------------------------------------------------------- harness
$script:Results = New-Object System.Collections.ArrayList
$script:Deferred = 'DEFERRED:'

function Test-Case {
    param([string]$Name, [string]$Ac, [string]$InGroup, [scriptblock]$Body)
    if ($Group -notcontains $InGroup) { return }
    $status = 'PASS'; $msg = ''
    try { & $Body }
    catch {
        $m = $_.Exception.Message
        if ($m.StartsWith($script:Deferred)) { $status = 'DEFERRED'; $msg = $m.Substring($script:Deferred.Length).Trim() }
        else { $status = 'FAIL'; $msg = $m }
    }
    [void]$script:Results.Add([pscustomobject]@{ Group = $InGroup; Name = $Name; Ac = $Ac; Status = $status; Message = $msg })
    $line = '[{0}] {1} / {2} ({3})' -f $status, $InGroup, $Name, $Ac
    if ($msg) { $line += ' :: ' + $msg }
    Write-Host $line
}
function Skip-Deferred { param([string]$Reason) throw ($script:Deferred + ' ' + $Reason) }
function Assert-True { param($Condition, [string]$Message) if (-not $Condition) { throw ('Assertion failed: ' + $Message) } }
function Assert-Equal {
    param($Expected, $Actual, [string]$Message)
    if (-not ([string]$Expected -ceq [string]$Actual)) { throw ('Assertion failed: {0} (expected [{1}] actual [{2}])' -f $Message, $Expected, $Actual) }
}
function Assert-Throws {
    param([scriptblock]$Body, [string]$Pattern, [string]$Message)
    $threw = $false; $text = ''
    try { & $Body } catch { $threw = $true; $text = $_.Exception.Message }
    if (-not $threw) { throw ('Assertion failed: expected exception - ' + $Message) }
    if ($text -match 'is not recognized as the name of a cmdlet') { throw ('Assertion failed: exception is a missing function, not the expected failure - ' + $Message + ' :: ' + $text) }
    if ($Pattern -and ($text -notmatch $Pattern)) { throw ('Assertion failed: exception [{0}] does not match [{1}] - {2}' -f $text, $Pattern, $Message) }
}

# ---------------------------------------------------------------- fixtures
$script:B = 'a' * 40       # approved baseline
$script:M = 'b' * 40       # moved main head
$script:H = 'c' * 40       # PR head
$script:Old = 'd' * 40     # older commit
$script:Canary = 'ghp_CANARY0123456789abcdefghijklmnopqrstuv'
$script:TempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('chk-test-' + [Guid]::NewGuid().ToString('N').Substring(0, 12))
[void][System.IO.Directory]::CreateDirectory($script:TempRoot)
$script:FakeRepo = Join-Path $script:TempRoot 'fakerepo'
[void][System.IO.Directory]::CreateDirectory((Join-Path $script:FakeRepo '.git'))
$script:Counter = 0
$script:FixedClock = { [datetime]::SpecifyKind([datetime]'2026-12-20T11:00:00', [DateTimeKind]::Utc) }
$script:NoDelay = { param($Seconds) }

function New-TestDir {
    $script:Counter++
    $p = Join-Path $script:TempRoot ('t' + $script:Counter)
    [void][System.IO.Directory]::CreateDirectory($p)
    return $p
}

function New-TestIssueBody {
    return ("## Objective`nx`n## Exact file allowlist`nOnly these:`n1. tools/Checker/Invoke-Checker.ps1`n2. tools/Checker/Checker.Core.ps1`n3. tools/Test-Checker.ps1`n`n### Frozen paths`n- CLAUDE.md`n")
}
function New-TestHandoff {
    param([string]$MainSha = $script:B, [string]$Next = "1. Work item #105 and PR #7.`n")
    return ("# Handoff`n## Current state`n- ``main`` = ``$MainSha``.`n## NEXT`n$Next## Boundaries`nFounder owns scope.`n")
}
function ConvertTo-TestBase64 {
    param([string]$Text)
    $b64 = [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($Text))
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $b64.Length; $i += 60) { [void]$sb.Append($b64.Substring($i, [Math]::Min(60, $b64.Length - $i))).Append("`n") }
    return $sb.ToString()
}
function New-ContentsResponse { param([string]$Text) return @{ Status = 200; Body = @{ type = 'file'; encoding = 'base64'; content = (ConvertTo-TestBase64 $Text) } } }

function New-TestPolicyObject {
    $rules = @('VAL-01', 'VAL-02', 'VAL-03', 'VAL-04', 'VAL-05', 'VAL-06')
    $app = [ordered]@{}
    foreach ($r in $rules) { $app[$r] = [ordered]@{ applicable = $true; evidence = 'ADR-001 section 5'; reason = '' } }
    return [ordered]@{
        policy_source    = 'ADR-001 section 5 + Issue 105 Clarification Rev 1.1'
        policy_version   = '1.1'
        founder_approval = [ordered]@{ decision_id = 'Implementation Clarification Rev 1.1'; approver = 'vienkendo'; approved_at = '2026-12-20T10:36:10Z'; reference = 'https://github.com/o/r/issues/105#issuecomment-555' }
        repository       = 'o/r'
        work_item        = 105
        baseline_sha     = $script:B
        val_rules        = $rules
        mandatory_rules  = $rules
        applicability    = $app
        allowlist_source = [ordered]@{ type = 'issue'; issue_number = 105; body_sha256 = (Get-ChkBodyHash (New-TestIssueBody)) }
        mandatory_checks = @([ordered]@{ name = 'Windows WPF validation'; kind = 'workflow'; mandatory = $true; mandatory_source = [ordered]@{ type = 'branch_rules'; branch = 'main'; context = 'wpf' }; expected_sha = $script:H })
    }
}
function ConvertTo-TestPolicyText { param($Obj) return ($Obj | ConvertTo-Json -Depth 12 -Compress) }
function Get-TestBindingText {
    # Approval-comment lines that bind the Founder approval to exact policy content and Issue body versions.
    param([string]$PolicyText, [string]$IssueBodyHash = (Get-ChkBodyHash (New-TestIssueBody)))
    $d = Get-ChkPolicyDigest -Json $PolicyText
    if (-not $d) { return '' }
    return ("`n`npolicy_content_sha256: " + $d + "`nissue_body_sha256: " + $IssueBodyHash + "`n")
}

function New-TestBlock {
    # Lifecycle protocol block (Issue #107). Empty values are omitted.
    param([string]$EventName, [string]$TargetComment = '', [string]$Decision = '', [string]$Replacement = '')
    $l = @('techmaster-approval-protocol: v1', ('event: ' + $EventName))
    if ($TargetComment) { $l += 'target_comment_id: ' + $TargetComment }
    if ($Decision) { $l += 'target_decision_id: ' + $Decision }
    if ($Replacement) { $l += 'replacement_decision_id: ' + $Replacement }
    $l += 'end-approval-protocol'
    return ($l -join "`n")
}
$script:DecisionId = 'Implementation Clarification Rev 1.1'
$script:ApproveBlock = "`n`n" + (New-TestBlock -EventName 'APPROVE' -Decision $script:DecisionId) + "`n"
$script:ThreadPath = '/repos/o/r/issues/105/comments?per_page=100'

function New-HappyRoutes {
    $r = @{}
    $r['/repos/o/r'] = @{ Status = 200; Body = @{ full_name = 'o/r' } }
    $r['/repos/o/r/git/ref/heads/main'] = @{ Status = 200; Body = @{ object = @{ sha = $script:B; type = 'commit' } } }
    $r['/repos/o/r/issues/105'] = @{ Status = 200; Body = @{ number = 105; state = 'open'; title = 'Checker v1'; body = (New-TestIssueBody); html_url = 'https://github.com/o/r/issues/105'; updated_at = '2026-12-20T10:00:00Z' } }
    $r['/repos/o/r/issues/7'] = @{ Status = 200; Body = @{ number = 7; state = 'open'; title = 'PR 7'; body = ''; html_url = 'https://github.com/o/r/pull/7'; pull_request = @{ url = 'x' } } }
    $r['/repos/o/r/issues/comments/555'] = @{ Status = 200; Body = @{ id = 555; user = @{ login = 'vienkendo'; id = 46352158; type = 'User' }; body = ('Founder decision: APPROVED. Implementation Clarification Rev 1.1{{BIND}}' + $script:ApproveBlock); created_at = '2026-12-20T10:36:10Z'; updated_at = '2026-12-20T10:36:10Z'; html_url = 'https://github.com/o/r/issues/105#issuecomment-555' } }
    $r['/repos/o/r/pulls/7'] = @{ Status = 200; Body = @{ number = 7; state = 'open'; draft = $true; merged = $false; html_url = 'https://github.com/o/r/pull/7'; base = @{ ref = 'main' }; head = @{ sha = $script:H } } }
    $r['/repos/o/r/pulls/7/files?per_page=100&page=1'] = @{ Status = 200; Body = @(
            @{ filename = 'tools/Checker/Invoke-Checker.ps1'; status = 'added' },
            @{ filename = 'tools/Checker/Checker.Core.ps1'; status = 'added' },
            @{ filename = 'tools/Test-Checker.ps1'; status = 'added' }) }
    $r['/repos/o/r/actions/runs?head_sha=' + $script:H + '&per_page=100'] = @{ Status = 200; Body = @{ workflow_runs = @(@{ name = 'Windows WPF validation'; head_sha = $script:H; status = 'completed'; conclusion = 'success'; html_url = 'https://github.com/o/r/actions/runs/1'; created_at = '2026-12-20T10:50:00Z'; check_suite_id = 9001 }) } }
    $r['/repos/o/r/commits/' + $script:H + '/check-runs?per_page=100'] = @{ Status = 200; Body = @{ check_runs = @(@{ name = 'wpf'; head_sha = $script:H; status = 'completed'; conclusion = 'success'; html_url = 'https://github.com/o/r/runs/2'; started_at = '2026-12-20T10:51:00Z'; check_suite = @{ id = 9001 } }) } }
    $r['/repos/o/r/rules/branches/main?per_page=100'] = @{ Status = 200; Body = @(@{ type = 'required_status_checks'; ruleset_id = 1; parameters = @{ required_status_checks = @(@{ context = 'wpf' }) } }) }
    $handoff = New-ContentsResponse (New-TestHandoff)
    $r['/repos/o/r/contents/_architect/TechMaster-Deploy-Handoff.md?ref=' + $script:B] = $handoff
    return $r
}

function New-MockTransport {
    param([hashtable]$Routes, $Calls)
    $state = @{ Routes = $Routes; Calls = $Calls; Index = @{} }
    return {
        param($Method, $Uri, $Headers)
        $path = $Uri.Substring('https://api.github.com'.Length)
        [void]$state.Calls.Add([pscustomobject]@{ Method = $Method; Path = $path; HasAuth = $Headers.ContainsKey('Authorization') })
        if (-not $state.Routes.ContainsKey($path)) {
            return [pscustomobject]@{ StatusCode = 404; Headers = @{}; Body = '{"message":"Not Found"}'; TransientError = $false; Error = $null }
        }
        $seq = @($state.Routes[$path])
        if (-not $state.Index.ContainsKey($path)) { $state.Index[$path] = 0 }
        $i = $state.Index[$path]
        if ($i -ge $seq.Count) { $i = $seq.Count - 1 } else { $state.Index[$path] = $i + 1 }
        $entry = $seq[$i]
        if ($entry.ContainsKey('Throw')) { throw $entry.Throw }
        $body = $entry.Body
        if ($body -isnot [string]) { $body = ConvertTo-Json -InputObject $body -Depth 12 -Compress }
        $hdr = @{}
        if ($entry.ContainsKey('Headers')) { $hdr = $entry.Headers }
        return [pscustomobject]@{ StatusCode = [int]$entry.Status; Headers = $hdr; Body = $body; TransientError = $false; Error = $null }
    }.GetNewClosure()
}

function Invoke-TestRun {
    param(
        [hashtable]$Routes,
        $PolicyObj,
        [string]$PolicyText,
        [string]$Pr = '7',
        [string]$Token = $script:Canary,
        [string]$OutputRoot,
        [string]$RunId = 'testrun00001',
        [scriptblock]$Delay = $script:NoDelay,
        [scriptblock]$FileWriter
    )
    if (-not $Routes) { $Routes = New-HappyRoutes }
    if (-not $PolicyText) {
        if (-not $PolicyObj) { $PolicyObj = New-TestPolicyObject }
        $PolicyText = ConvertTo-TestPolicyText $PolicyObj
    }
    if (-not $OutputRoot) { $OutputRoot = Join-Path (New-TestDir) 'runs' }
    $ck = '/repos/o/r/issues/comments/555'
    if ($Routes.ContainsKey($ck) -and $Routes[$ck] -is [hashtable] -and $Routes[$ck].Body -is [hashtable] -and ([string]$Routes[$ck].Body['body']).Contains('{{BIND}}')) {
        $nb = @{}; foreach ($k in @($Routes[$ck].Body.Keys)) { $nb[$k] = $Routes[$ck].Body[$k] }
        $nb['body'] = ([string]$nb['body']).Replace('{{BIND}}', (Get-TestBindingText $PolicyText))
        $Routes = $Routes.Clone(); $Routes[$ck] = @{ Status = 200; Body = $nb }
    }
    # Default thread listing: just the approval comment, exactly as the single-comment route serves it.
    if (-not $Routes.ContainsKey($script:ThreadPath) -and $Routes.ContainsKey($ck)) {
        $Routes = $Routes.Clone(); $Routes[$script:ThreadPath] = @{ Status = 200; Body = @($Routes[$ck].Body) }
    }
    $calls = New-Object System.Collections.ArrayList
    $transport = New-MockTransport -Routes $Routes -Calls $calls
    $saved = $env:TECHMASTER_DEPLOY_GITHUB_TOKEN
    try {
        if ($Token) { $env:TECHMASTER_DEPLOY_GITHUB_TOKEN = $Token } else { Remove-Item Env:\TECHMASTER_DEPLOY_GITHUB_TOKEN -ErrorAction SilentlyContinue }
        $p = @{
            Repository = 'o/r'; IssueNumber = '105'; ApprovedBaselineSha = $script:B; PolicyScope = $PolicyText
            OutputRoot = $OutputRoot; Transport = $transport; Delay = $Delay; Clock = $script:FixedClock
            RunId = $RunId; RepositoryRoots = @($script:FakeRepo)
        }
        if ($Pr) { $p['PullRequestNumber'] = $Pr }
        if ($FileWriter) { $p['FileWriter'] = $FileWriter }
        $res = Invoke-ChkMain @p
    }
    finally {
        if ($null -ne $saved) { $env:TECHMASTER_DEPLOY_GITHUB_TOKEN = $saved } else { Remove-Item Env:\TECHMASTER_DEPLOY_GITHUB_TOKEN -ErrorAction SilentlyContinue }
    }
    return [pscustomobject]@{ Result = $res; Calls = $calls; OutputRoot = $OutputRoot }
}
function Get-TestReport {
    param($Run)
    $dir = $Run.Result.RunDirectory
    Assert-True ($dir -and (Test-Path -LiteralPath (Join-Path $dir 'report.json'))) 'report.json exists'
    return (Get-Content -LiteralPath (Join-Path $dir 'report.json') -Raw -Encoding UTF8 | ConvertFrom-Json)
}
function Get-TestFindings {
    param($Report, [string]$Rule)
    return @($Report.findings | Where-Object { $_.rule_id -ceq $Rule })
}
function Assert-RuleResult {
    param($Report, [string]$Rule, [string]$Expected)
    $f = @(Get-TestFindings $Report $Rule)
    Assert-True ($f.Count -gt 0) ("findings exist for $Rule")
    $hit = @($f | Where-Object { $_.check_result -ceq $Expected })
    Assert-True ($hit.Count -gt 0) ("$Rule has check_result $Expected (got: " + (($f | ForEach-Object { $_.check_result }) -join ',') + ')')
}
function New-Mut {
    # clone policy object so tests can mutate safely
    return (ConvertTo-TestPolicyText (New-TestPolicyObject)) | ConvertFrom-Json
}
function Get-TestFileState {
    param([string]$Path)
    $i = Get-Item -LiteralPath $Path -Force
    return ('{0}|{1}|{2}' -f (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash, $i.LastWriteTimeUtc.Ticks, $i.CreationTimeUtc.Ticks)
}

# ================================================================ LOGIC
Test-Case 'Test-ChkSha accepts only 40 lowercase hex' 'AC-07' 'Logic' {
    Assert-True (Test-ChkSha $script:B) 'valid sha'
    Assert-True (-not (Test-ChkSha ('A' * 40))) 'uppercase rejected'
    Assert-True (-not (Test-ChkSha 'abc')) 'short rejected'
    Assert-True (-not (Test-ChkSha $null)) 'null rejected'
}
Test-Case 'Protect-ChkText redacts token, bearer, authorization and PAT shapes' 'AC-03' 'Logic' {
    $t = "x Authorization: Bearer abcdef0123456789 y token ghp_AAAAAAAAAAAAAAAAAAAAAAAA github_pat_BBBBBBBBBBBBBBBBBBBB plain-secret-123"
    $o = Protect-ChkText -Text $t -Secrets @('plain-secret-123')
    Assert-True ($o -notmatch 'abcdef0123456789') 'bearer value gone'
    Assert-True ($o -notmatch 'ghp_A') 'ghp gone'
    Assert-True ($o -notmatch 'github_pat_B') 'fine-grained pat gone'
    Assert-True ($o -notmatch 'plain-secret-123') 'explicit secret gone'
    Assert-True ($o -match 'REDACTED') 'marker present'
}
Test-Case 'New-ChkFinding downgrades PASS lacking evidence (fail-closed)' 'AC-06,AC-08' 'Logic' {
    $f = New-ChkFinding -RuleId 'VAL-02' -Subject 'Issue' -Reference '#1' -Mandatory $true -CheckResult 'PASS' -ExpectedCondition 'e' -ObservedResult 'o' -SourceType 'github-rest' -CheckedAt '2026-12-20T11:00:00Z' -EvidenceUrl $null -ShaApplicability 'NOT_APPLICABLE' -ShaNaReason 'not commit bound' -Reason 'r'
    Assert-Equal 'UNVERIFIED' $f.check_result 'PASS without evidence_url becomes UNVERIFIED'
    $g = New-ChkFinding -RuleId 'VAL-02' -Subject 'Issue' -Reference '#1' -Mandatory $true -CheckResult 'PASS' -ExpectedCondition 'e' -ObservedResult 'o' -SourceType 'github-rest' -CheckedAt '2026-12-20T11:00:00Z' -EvidenceUrl 'https://x' -ShaApplicability 'NOT_APPLICABLE' -ShaNaReason 'not commit bound' -Reason 'r'
    Assert-Equal 'PASS' $g.check_result 'complete PASS kept'
    foreach ($n in 'rule_id', 'subject', 'reference', 'mandatory', 'check_result', 'severity', 'expected_condition', 'observed_result', 'expected_sha', 'expected_sha_applicability', 'observed_sha', 'observed_sha_applicability', 'source_type', 'checked_at', 'evidence_url', 'reason') {
        Assert-True ($g.Contains($n)) "finding has field $n"
    }
}
Test-Case 'New-ChkFinding requires exact SHA match when bound to SHA' 'AC-07' 'Logic' {
    $mk = { param($exp, $obs) New-ChkFinding -RuleId 'VAL-04' -Subject 'CI' -Reference 'wf' -Mandatory $true -CheckResult 'PASS' -ExpectedCondition 'e' -ObservedResult 'o' -SourceType 'github-rest' -CheckedAt '2026-12-20T11:00:00Z' -EvidenceUrl 'https://x' -ExpectedSha $exp -ObservedSha $obs -ShaApplicability 'REQUIRED' -ShaMustMatch $true -Reason 'r' }
    Assert-Equal 'PASS' (& $mk $script:H $script:H).check_result 'same sha passes'
    Assert-Equal 'UNVERIFIED' (& $mk $script:H $script:Old).check_result 'different sha cannot PASS'
    Assert-Equal 'UNVERIFIED' (& $mk $script:H $null).check_result 'missing observed sha cannot PASS'
}
Test-Case 'NOT_APPLICABLE needs rule-based reason, else UNVERIFIED' 'AC-06' 'Logic' {
    $f = New-ChkFinding -RuleId 'VAL-03' -Subject 'PR' -Reference $null -Mandatory $true -CheckResult 'NOT_APPLICABLE' -ExpectedCondition 'e' -ObservedResult 'o' -SourceType 'policy' -CheckedAt '2026-12-20T11:00:00Z' -EvidenceUrl 'https://x' -ShaApplicability 'NOT_APPLICABLE' -ShaNaReason 'r' -Reason ''
    Assert-Equal 'UNVERIFIED' $f.check_result 'N/A without reason is unknown, not N/A'
}
function New-AggFinding { param([string]$Rule = 'VAL-01', [string]$Result = 'PASS', [bool]$Mand = $true, [bool]$Review = $false)
    return [ordered]@{ rule_id = $Rule; mandatory = $Mand; check_result = $Result; review = [ordered]@{ required = $Review; owner = $null; reason = $null; resolution = $(if ($Review) { 'PENDING' } else { 'NOT_APPLICABLE' }) } }
}
$script:AllRules = @('VAL-01', 'VAL-02', 'VAL-03', 'VAL-04', 'VAL-05', 'VAL-06')
Test-Case 'Aggregation: conflict > unverified > stale > pass' 'AC-09' 'Logic' {
    $mr = @('VAL-01', 'VAL-02', 'VAL-03')
    $s = Get-ChkPolicyStatus -Findings @((New-AggFinding 'VAL-01' 'FAIL'), (New-AggFinding 'VAL-02' 'UNVERIFIED'), (New-AggFinding 'VAL-03' 'STALE')) -MandatoryRules $mr -ScopeIssues @() -EmptySetProven $false
    Assert-Equal 'CONFLICT' $s.Status 'fail wins'
    $s = Get-ChkPolicyStatus -Findings @((New-AggFinding 'VAL-01' 'PASS'), (New-AggFinding 'VAL-02' 'UNVERIFIED'), (New-AggFinding 'VAL-03' 'STALE')) -MandatoryRules $mr -ScopeIssues @() -EmptySetProven $false
    Assert-Equal 'UNVERIFIED' $s.Status 'unverified beats stale'
    $s = Get-ChkPolicyStatus -Findings @((New-AggFinding 'VAL-01' 'PASS'), (New-AggFinding 'VAL-02' 'PASS'), (New-AggFinding 'VAL-03' 'STALE')) -MandatoryRules $mr -ScopeIssues @() -EmptySetProven $false
    Assert-Equal 'STALE' $s.Status 'stale'
    $s = Get-ChkPolicyStatus -Findings @((New-AggFinding 'VAL-01' 'PASS'), (New-AggFinding 'VAL-02' 'PASS'), (New-AggFinding 'VAL-03' 'PASS')) -MandatoryRules $mr -ScopeIssues @() -EmptySetProven $false
    Assert-Equal 'PASS' $s.Status 'all pass'
}
Test-Case 'Aggregation: uncovered mandatory rule, pending review, scope issue block PASS' 'AC-08,AC-09' 'Logic' {
    $s = Get-ChkPolicyStatus -Findings @((New-AggFinding 'VAL-01' 'PASS')) -MandatoryRules @('VAL-01', 'VAL-02') -ScopeIssues @() -EmptySetProven $false
    Assert-Equal 'UNVERIFIED' $s.Status 'missing mandatory coverage'
    $s = Get-ChkPolicyStatus -Findings @((New-AggFinding 'VAL-01' 'PASS' $true $true)) -MandatoryRules @('VAL-01') -ScopeIssues @() -EmptySetProven $false
    Assert-Equal 'UNVERIFIED' $s.Status 'pending semantic review'
    $s = Get-ChkPolicyStatus -Findings @((New-AggFinding 'VAL-01' 'PASS')) -MandatoryRules @('VAL-01') -ScopeIssues @('approval missing') -EmptySetProven $false
    Assert-Equal 'UNVERIFIED' $s.Status 'scope issue'
    $s = Get-ChkPolicyStatus -Findings @((New-AggFinding 'VAL-01' 'FAIL')) -MandatoryRules @('VAL-01') -ScopeIssues @('approval missing') -EmptySetProven $false
    Assert-Equal 'UNVERIFIED' $s.Status 'invalid provenance outranks a verified conflict (Architect review R1)'
}
Test-Case 'Aggregation: invalid policy provenance is always UNVERIFIED, never CONFLICT/STALE/PASS' 'AC-08,AC-09' 'Logic' {
    $mr = @('VAL-01', 'VAL-02')
    $s = Get-ChkPolicyStatus -Findings @((New-AggFinding 'VAL-01' 'FAIL'), (New-AggFinding 'VAL-02' 'PASS')) -MandatoryRules $mr -ScopeIssues @('founder approval unverifiable') -EmptySetProven $false
    Assert-Equal 'UNVERIFIED' $s.Status 'fail + invalid provenance'
    $s = Get-ChkPolicyStatus -Findings @((New-AggFinding 'VAL-01' 'STALE'), (New-AggFinding 'VAL-02' 'PASS')) -MandatoryRules $mr -ScopeIssues @('allowlist version unverifiable') -EmptySetProven $false
    Assert-Equal 'UNVERIFIED' $s.Status 'stale + invalid provenance'
    $s = Get-ChkPolicyStatus -Findings @((New-AggFinding 'VAL-01' 'PASS'), (New-AggFinding 'VAL-02' 'PASS')) -MandatoryRules $mr -ScopeIssues @('policy version not bound') -EmptySetProven $false
    Assert-Equal 'UNVERIFIED' $s.Status 'pass + invalid provenance'
    Assert-True (@($s.Reasons | Where-Object { $_ -match 'provenance|scope' }).Count -gt 0) 'reason names the provenance problem'
}
Test-Case 'Aggregation: empty mandatory set is not automatic PASS; non-mandatory findings do not conflict' 'AC-09' 'Logic' {
    $s = Get-ChkPolicyStatus -Findings @() -MandatoryRules @() -ScopeIssues @() -EmptySetProven $false
    Assert-Equal 'UNVERIFIED' $s.Status 'empty set unproven'
    $na = @(); foreach ($r in $script:AllRules) { $na += , (New-AggFinding $r 'NOT_APPLICABLE' $false) }
    $s = Get-ChkPolicyStatus -Findings $na -MandatoryRules @() -ScopeIssues @() -EmptySetProven $true
    Assert-Equal 'PASS' $s.Status 'empty set proven by evidence'
    $s = Get-ChkPolicyStatus -Findings @((New-AggFinding 'VAL-01' 'PASS'), (New-AggFinding 'VAL-04' 'FAIL' $false)) -MandatoryRules @('VAL-01') -ScopeIssues @() -EmptySetProven $false
    Assert-Equal 'PASS' $s.Status 'non-mandatory FAIL stays visible but not conflict'
}
Test-Case 'Exit code mapping and authority notice' 'AC-13' 'Logic' {
    Assert-Equal 0 (Get-ChkExitCode 'PASS') 'PASS'
    Assert-Equal 1 (Get-ChkExitCode 'CONFLICT') 'CONFLICT'
    Assert-Equal 2 (Get-ChkExitCode 'STALE') 'STALE'
    Assert-Equal 3 (Get-ChkExitCode 'UNVERIFIED') 'UNVERIFIED'
    Assert-True ((Get-ChkAuthorityNotice) -match 'does not authorize') 'notice text'
}
Test-Case 'Allowlist parsed from Issue body, never hardcoded' 'AC-17' 'Logic' {
    $a = Get-ChkAllowlistFromIssueBody (New-TestIssueBody)
    Assert-True $a.Ok 'parsed'
    Assert-Equal 3 $a.Paths.Count 'three paths'
    Assert-True ($a.Paths -contains 'tools/Test-Checker.ps1') 'path present'
    Assert-True (-not (Get-ChkAllowlistFromIssueBody 'no section here').Ok) 'missing section'
    Assert-True (-not (Get-ChkAllowlistFromIssueBody "## Exact file allowlist`n1. ../etc/passwd`n").Ok) 'traversal rejected'
    Assert-True (-not (Get-ChkAllowlistFromIssueBody "## Exact file allowlist`n1. /abs/path`n").Ok) 'absolute rejected'
}
Test-Case 'Body hash normalises CRLF' 'AC-17' 'Logic' {
    Assert-Equal (Get-ChkBodyHash "a`nb") (Get-ChkBodyHash "a`r`nb") 'hash equal across newline styles'
}
Test-Case 'Policy parsing: valid, invalid and scope-issue cases' 'AC-05,AC-08' 'Logic' {
    $ok = ConvertFrom-ChkPolicy -Json (ConvertTo-TestPolicyText (New-TestPolicyObject)) -Repository 'o/r' -IssueNumber 105 -BaselineSha $script:B
    Assert-True $ok.Valid 'valid policy'
    Assert-Equal 0 $ok.ScopeIssues.Count 'no scope issues'
    Assert-True (-not (ConvertFrom-ChkPolicy -Json '{not json' -Repository 'o/r' -IssueNumber 105 -BaselineSha $script:B).Valid) 'bad json'
    $p = New-TestPolicyObject; $p['val_rules'] = @('VAL-01', 'VAL-07')
    Assert-True (-not (ConvertFrom-ChkPolicy -Json (ConvertTo-TestPolicyText $p) -Repository 'o/r' -IssueNumber 105 -BaselineSha $script:B).Valid) 'VAL-07 rejected'
    $p = New-TestPolicyObject; $p['repository'] = 'x/y'
    Assert-True (-not (ConvertFrom-ChkPolicy -Json (ConvertTo-TestPolicyText $p) -Repository 'o/r' -IssueNumber 105 -BaselineSha $script:B).Valid) 'repo mismatch'
    $p = New-TestPolicyObject; $p['baseline_sha'] = $script:M
    Assert-True (-not (ConvertFrom-ChkPolicy -Json (ConvertTo-TestPolicyText $p) -Repository 'o/r' -IssueNumber 105 -BaselineSha $script:B).Valid) 'baseline mismatch (never inferred)'
    $p = New-TestPolicyObject; $p['mandatory_rules'] = @('VAL-01', 'VAL-05'); $p['val_rules'] = @('VAL-01')
    Assert-True (-not (ConvertFrom-ChkPolicy -Json (ConvertTo-TestPolicyText $p) -Repository 'o/r' -IssueNumber 105 -BaselineSha $script:B).Valid) 'mandatory must be subset'
    $p = New-TestPolicyObject; $p.Remove('founder_approval')
    $r = ConvertFrom-ChkPolicy -Json (ConvertTo-TestPolicyText $p) -Repository 'o/r' -IssueNumber 105 -BaselineSha $script:B
    Assert-True $r.Valid 'missing approval is structurally valid'
    Assert-True ($r.ScopeIssues.Count -gt 0) 'missing approval is a scope issue (UNVERIFIED)'
    $p = New-TestPolicyObject; $p.Remove('policy_version')
    Assert-True ((ConvertFrom-ChkPolicy -Json (ConvertTo-TestPolicyText $p) -Repository 'o/r' -IssueNumber 105 -BaselineSha $script:B).ScopeIssues.Count -gt 0) 'missing version'
}

# ================================================================ HTTP
function New-HttpCtx {
    param($Responses, $Calls, $Delays, [string]$Token = 'tok-test-123')
    $state = @{ R = @($Responses); I = 0; Calls = $Calls }
    $transport = {
        param($Method, $Uri, $Headers)
        [void]$state.Calls.Add(@{ Method = $Method; Uri = $Uri; Headers = $Headers })
        $i = $state.I; if ($i -ge $state.R.Count) { $i = $state.R.Count - 1 } else { $state.I = $i + 1 }
        $e = $state.R[$i]
        if ($e.ContainsKey('Throw')) { throw $e.Throw }
        $h = @{}; if ($e.ContainsKey('Headers')) { $h = $e.Headers }
        return [pscustomobject]@{ StatusCode = [int]$e.Status; Headers = $h; Body = $(if ($e.ContainsKey('Body')) { $e.Body } else { '{}' }); TransientError = $false; Error = $null }
    }.GetNewClosure()
    $delay = { param($Seconds) [void]$Delays.Add($Seconds) }.GetNewClosure()
    return New-ChkContext -Token $Token -Transport $transport -Delay $delay -Clock $script:FixedClock
}
Test-Case 'Read-only guard rejects mutating methods and foreign targets' 'AC-01' 'Http' {
    foreach ($m in 'POST', 'PUT', 'PATCH', 'DELETE', 'get', 'HEAD') {
        Assert-Throws { Assert-ChkReadOnlyRequest -Method $m -Uri 'https://api.github.com/repos/o/r' } 'Read-only' "method $m"
    }
    Assert-Throws { Assert-ChkReadOnlyRequest -Method 'GET' -Uri 'http://api.github.com/repos/o/r' } 'Read-only' 'http scheme'
    Assert-Throws { Assert-ChkReadOnlyRequest -Method 'GET' -Uri 'https://evil.example/repos/o/r' } 'Read-only' 'foreign host'
    Assert-Throws { Assert-ChkReadOnlyRequest -Method 'GET' -Uri 'https://api.github.com/user' } 'Read-only' 'non-repo path'
    Assert-Throws { Assert-ChkReadOnlyRequest -Method 'GET' -Uri 'https://u:p@api.github.com/repos/o/r' } 'Read-only' 'userinfo'
    Assert-ChkReadOnlyRequest -Method 'GET' -Uri 'https://api.github.com/repos/o/r/issues/1'
}
Test-Case 'Success: GET with auth header inside transport only; evidence has no token' 'AC-01,AC-03' 'Http' {
    $calls = New-Object System.Collections.ArrayList; $delays = New-Object System.Collections.ArrayList
    $ctx = New-HttpCtx -Responses @(@{ Status = 200; Body = '{"a":1}' }) -Calls $calls -Delays $delays
    $r = Invoke-ChkApi -Path '/repos/o/r' -Context $ctx
    Assert-True $r.Ok 'ok'; Assert-Equal 1 $r.Json.a 'json parsed'; Assert-Equal 1 $r.Attempts 'one attempt'
    Assert-Equal 'GET' $calls[0].Method 'GET only'
    Assert-True ($calls[0].Headers['Authorization'] -match 'tok-test-123') 'auth passed to transport'
    Assert-True ((ConvertTo-Json $ctx.Evidence -Depth 5) -notmatch 'tok-test-123') 'evidence summary has no token'
}
Test-Case 'Retry 429 honours Retry-After then succeeds' 'AC-11' 'Http' {
    $calls = New-Object System.Collections.ArrayList; $delays = New-Object System.Collections.ArrayList
    $ctx = New-HttpCtx -Responses @(@{ Status = 429; Headers = @{ 'retry-after' = '2' } }, @{ Status = 200; Body = '{"a":1}' }) -Calls $calls -Delays $delays
    $r = Invoke-ChkApi -Path '/repos/o/r' -Context $ctx
    Assert-True $r.Ok 'ok after retry'; Assert-Equal 2 $r.Attempts 'attempts'; Assert-Equal 2 $delays[0] 'Retry-After respected'
}
Test-Case 'Retry is bounded to 3 attempts for 5xx; exhaustion is Transient' 'AC-11' 'Http' {
    $calls = New-Object System.Collections.ArrayList; $delays = New-Object System.Collections.ArrayList
    $ctx = New-HttpCtx -Responses @(@{ Status = 503 }) -Calls $calls -Delays $delays
    $r = Invoke-ChkApi -Path '/repos/o/r' -Context $ctx
    Assert-True (-not $r.Ok) 'not ok'; Assert-Equal 'Transient' $r.Kind 'kind'; Assert-Equal 3 $calls.Count 'max 3 requests'; Assert-Equal 2 $delays.Count 'two backoffs'
    foreach ($d in $delays) { Assert-True ($d -le 10) 'backoff bounded' }
}
Test-Case 'Permanent 4xx and auth errors are never retried' 'AC-11,AC-02' 'Http' {
    foreach ($s in 400, 401, 403, 404, 422) {
        $calls = New-Object System.Collections.ArrayList; $delays = New-Object System.Collections.ArrayList
        $ctx = New-HttpCtx -Responses @(@{ Status = $s }) -Calls $calls -Delays $delays
        $r = Invoke-ChkApi -Path '/repos/o/r' -Context $ctx
        Assert-Equal 1 $calls.Count "status $s requested once"; Assert-Equal 0 $delays.Count "status $s no delay"; Assert-True (-not $r.Ok) "status $s not ok"
    }
    $calls = New-Object System.Collections.ArrayList; $delays = New-Object System.Collections.ArrayList
    $ctx = New-HttpCtx -Responses @(@{ Status = 403 }) -Calls $calls -Delays $delays
    Assert-Equal 'Forbidden' (Invoke-ChkApi -Path '/repos/o/r' -Context $ctx).Kind '403 kind'
}
Test-Case 'Transient transport failure retried; Retry-After capped at 30s' 'AC-11' 'Http' {
    $calls = New-Object System.Collections.ArrayList; $delays = New-Object System.Collections.ArrayList
    $ctx = New-HttpCtx -Responses @(@{ Throw = 'The operation has timed out' }, @{ Status = 200; Body = '{}' }) -Calls $calls -Delays $delays
    Assert-True (Invoke-ChkApi -Path '/repos/o/r' -Context $ctx).Ok 'recovers'
    $calls = New-Object System.Collections.ArrayList; $delays = New-Object System.Collections.ArrayList
    $ctx = New-HttpCtx -Responses @(@{ Status = 429; Headers = @{ 'retry-after' = '9999' } }, @{ Status = 200; Body = '{}' }) -Calls $calls -Delays $delays
    [void](Invoke-ChkApi -Path '/repos/o/r' -Context $ctx)
    Assert-Equal 30 $delays[0] 'capped'
}
Test-Case 'Secrets in transport errors are redacted; invalid JSON is not Ok' 'AC-03' 'Http' {
    $calls = New-Object System.Collections.ArrayList; $delays = New-Object System.Collections.ArrayList
    $ctx = New-HttpCtx -Responses @(@{ Throw = 'boom Authorization: Bearer tok-test-123 tok-test-123' }) -Calls $calls -Delays $delays
    $r = Invoke-ChkApi -Path '/repos/o/r' -Context $ctx
    Assert-True ("$($r.Error)" -notmatch 'tok-test-123') 'redacted error'
    $ctx = New-HttpCtx -Responses @(@{ Status = 200; Body = '<html>' }) -Calls $calls -Delays $delays
    $r = Invoke-ChkApi -Path '/repos/o/r' -Context $ctx
    Assert-True (-not $r.Ok) 'invalid json not ok'; Assert-Equal 'InvalidResponse' $r.Kind 'kind'
}

# ================================================================ OUTPUT
Test-Case 'Default output root is under LOCALAPPDATA and outside repository' 'AC-15' 'Output' {
    $d = Get-ChkDefaultOutputRoot
    Assert-True ($d -match 'TechMaster-Deploy\\Checker\\Runs$') 'default path suffix'
    Assert-True ($d.StartsWith([Environment]::GetFolderPath('LocalApplicationData'), [StringComparison]::OrdinalIgnoreCase)) 'under LocalAppData'
}
Test-Case 'Output inside / equal to repository rejected (incl. dotdot)' 'AC-15' 'Output' {
    $roots = @($script:FakeRepo)
    foreach ($p in @($script:FakeRepo, (Join-Path $script:FakeRepo 'out'), (Join-Path $script:FakeRepo 'a\..\b'), (Join-Path (Join-Path $script:TempRoot 'x') '..\fakerepo\z'))) {
        Assert-Throws { [void](Resolve-ChkOutputRoot -OutputRoot $p -RepositoryRoots $roots) } 'repository' "reject $p"
    }
    $ok = Resolve-ChkOutputRoot -OutputRoot (Join-Path $script:TempRoot 'safe') -RepositoryRoots $roots
    Assert-True ($ok.StartsWith($script:TempRoot, [StringComparison]::OrdinalIgnoreCase)) 'safe path accepted'
}
Test-Case 'Junction resolving into repository is rejected' 'AC-15' 'Output' {
    $dir = New-TestDir
    $junction = Join-Path $dir 'jn'
    New-Item -ItemType Junction -Path $junction -Target $script:FakeRepo | Out-Null
    Assert-Throws { [void](Resolve-ChkOutputRoot -OutputRoot (Join-Path $junction 'runs') -RepositoryRoots @($script:FakeRepo)) } 'repository' 'junction into repo'
    Assert-Throws { [void](Resolve-ChkOutputRoot -OutputRoot $junction -RepositoryRoots @($script:FakeRepo)) } 'repository' 'junction itself'
    [System.IO.Directory]::Delete($junction)
}
Test-Case 'Write-ChkNewFile is create-new: existing bytes and timestamps unchanged' 'AC-16' 'Output' {
    $dir = New-TestDir; $f = Join-Path $dir 'a.bin'
    [System.IO.File]::WriteAllBytes($f, [byte[]](1, 2, 3))
    (Get-Item $f).LastWriteTimeUtc = [datetime]'2020-01-01T00:00:00Z'
    $before = Get-TestFileState $f
    Assert-Throws { Write-ChkNewFile -Path $f -Bytes ([byte[]](9, 9)) } '' 'collision must throw'
    Assert-Equal $before (Get-TestFileState $f) 'bytes + timestamps unchanged'
}
Test-Case 'New run directory is create-new; collision throws and leaves data intact' 'AC-16' 'Output' {
    $root = Join-Path (New-TestDir) 'runs'
    $d = New-ChkRunDirectory -OutputRoot $root -RunName 'run-1' -RepositoryRoots @($script:FakeRepo)
    Assert-True (Test-Path -LiteralPath $d) 'created'
    $f = Join-Path $d 'keep.txt'; [System.IO.File]::WriteAllText($f, 'keep')
    (Get-Item $f).LastWriteTimeUtc = [datetime]'2020-02-02T00:00:00Z'
    $before = Get-TestFileState $f
    $dirTime = (Get-Item $d).LastWriteTimeUtc.Ticks
    Assert-Throws { [void](New-ChkRunDirectory -OutputRoot $root -RunName 'run-1' -RepositoryRoots @($script:FakeRepo)) } 'exist|collision' 'collision'
    Assert-Equal $before (Get-TestFileState $f) 'existing file untouched'
    Assert-Equal $dirTime (Get-Item $d).LastWriteTimeUtc.Ticks 'directory timestamp untouched'
}

# ================================================================ RULES (mock GitHub)
Test-Case 'Happy path: all six rules PASS, exit 0, only GET, only VAL-01..06' 'AC-01,AC-05,AC-07,AC-09' 'Rules' {
    $run = Invoke-TestRun
    Assert-Equal 0 $run.Result.ExitCode ("exit 0; console: " + ($run.Result.ConsoleLines -join ' | '))
    $rep = Get-TestReport $run
    Assert-Equal 'PASS' $rep.policy.policy_status 'policy PASS'
    foreach ($r in $script:AllRules) { Assert-RuleResult $rep $r 'PASS' }
    foreach ($f in $rep.findings) { Assert-True ($script:AllRules -contains $f.rule_id) 'only VAL-01..06' }
    foreach ($c in $run.Calls) { Assert-Equal 'GET' $c.Method 'no mutation'; Assert-True $c.HasAuth 'authenticated' }
    Assert-True ($run.Calls.Count -gt 5) 'calls were made'
}
Test-Case 'VAL-01: moved main without intersection PASS; with intersection CONFLICT' 'AC-09,AC-12' 'Rules' {
    $r = New-HappyRoutes
    $r['/repos/o/r/git/ref/heads/main'] = @{ Status = 200; Body = @{ object = @{ sha = $script:M } } }
    $r['/repos/o/r/compare/' + $script:B + '...' + $script:M] = @{ Status = 200; Body = @{ status = 'ahead'; files = @(@{ filename = 'docs/x.md' }) } }
    $r['/repos/o/r/contents/_architect/TechMaster-Deploy-Handoff.md?ref=' + $script:M] = $r['/repos/o/r/contents/_architect/TechMaster-Deploy-Handoff.md?ref=' + $script:B]
    $rep = Get-TestReport (Invoke-TestRun -Routes $r)
    Assert-RuleResult $rep 'VAL-01' 'PASS'
    $r2 = New-HappyRoutes
    $r2['/repos/o/r/git/ref/heads/main'] = $r['/repos/o/r/git/ref/heads/main']
    $r2['/repos/o/r/compare/' + $script:B + '...' + $script:M] = @{ Status = 200; Body = @{ status = 'ahead'; files = @(@{ filename = 'tools/Test-Checker.ps1' }) } }
    $r2['/repos/o/r/contents/_architect/TechMaster-Deploy-Handoff.md?ref=' + $script:M] = $r['/repos/o/r/contents/_architect/TechMaster-Deploy-Handoff.md?ref=' + $script:B]
    $run = Invoke-TestRun -Routes $r2
    Assert-Equal 1 $run.Result.ExitCode 'conflict exit 1'
    Assert-RuleResult (Get-TestReport $run) 'VAL-01' 'FAIL'
}
Test-Case 'VAL-01: API failure and diverged history are fail-closed' 'AC-08,AC-11' 'Rules' {
    $r = New-HappyRoutes
    $r['/repos/o/r/git/ref/heads/main'] = @{ Status = 500 }
    $run = Invoke-TestRun -Routes $r
    Assert-Equal 3 $run.Result.ExitCode 'unverified exit 3'
    Assert-RuleResult (Get-TestReport $run) 'VAL-01' 'UNVERIFIED'
    $r = New-HappyRoutes
    $r['/repos/o/r/git/ref/heads/main'] = @{ Status = 200; Body = @{ object = @{ sha = $script:M } } }
    $r['/repos/o/r/compare/' + $script:B + '...' + $script:M] = @{ Status = 200; Body = @{ status = 'diverged'; files = @() } }
    Assert-RuleResult (Get-TestReport (Invoke-TestRun -Routes $r)) 'VAL-01' 'FAIL'
}
Test-Case 'VAL-02: closed Issue is a signal; missing Issue FAIL; PR number FAIL; NEXT without reference STALE' 'AC-14' 'Rules' {
    $r = New-HappyRoutes
    $r['/repos/o/r/issues/105'] = @{ Status = 200; Body = @{ number = 105; state = 'closed'; body = (New-TestIssueBody); html_url = 'https://github.com/o/r/issues/105' } }
    $rep = Get-TestReport (Invoke-TestRun -Routes $r)
    $f = @(Get-TestFindings $rep 'VAL-02' | Where-Object { $_.subject -ceq 'Issue' })[0]
    Assert-Equal 'PASS' $f.check_result 'closed still passes'; Assert-Equal 'WARNING' $f.severity 'closed is flagged'
    $r = New-HappyRoutes; $r.Remove('/repos/o/r/issues/105')
    Assert-RuleResult (Get-TestReport (Invoke-TestRun -Routes $r)) 'VAL-02' 'FAIL'
    $r = New-HappyRoutes
    $r['/repos/o/r/issues/105'] = @{ Status = 200; Body = @{ number = 105; state = 'open'; body = (New-TestIssueBody); pull_request = @{ url = 'x' } } }
    Assert-RuleResult (Get-TestReport (Invoke-TestRun -Routes $r)) 'VAL-02' 'FAIL'
    $r = New-HappyRoutes
    $r['/repos/o/r/contents/_architect/TechMaster-Deploy-Handoff.md?ref=' + $script:B] = New-ContentsResponse (New-TestHandoff -Next "1. Something else.`n")
    $run = Invoke-TestRun -Routes $r
    Assert-RuleResult (Get-TestReport $run) 'VAL-02' 'STALE'
    Assert-Equal 2 $run.Result.ExitCode 'stale exit 2'
    foreach ($c in $run.Calls) { Assert-Equal 'GET' $c.Method 'handoff reported, never rewritten' }
}
Test-Case 'VAL-03: path outside allowlist, rename, wrong base, head drift, no PR, unverifiable allowlist' 'AC-09,AC-17' 'Rules' {
    $r = New-HappyRoutes
    $r['/repos/o/r/pulls/7/files?per_page=100&page=1'] = @{ Status = 200; Body = @(@{ filename = 'tools/Test-Checker.ps1'; status = 'added' }, @{ filename = 'version.txt'; status = 'modified' }) }
    $run = Invoke-TestRun -Routes $r
    Assert-Equal 1 $run.Result.ExitCode 'conflict'; Assert-RuleResult (Get-TestReport $run) 'VAL-03' 'FAIL'
    $r = New-HappyRoutes
    $r['/repos/o/r/pulls/7/files?per_page=100&page=1'] = @{ Status = 200; Body = @(@{ filename = 'tools/Test-Checker.ps1'; previous_filename = 'CLAUDE.md'; status = 'renamed' }) }
    Assert-RuleResult (Get-TestReport (Invoke-TestRun -Routes $r)) 'VAL-03' 'FAIL'
    $r = New-HappyRoutes
    $r['/repos/o/r/pulls/7'] = @{ Status = 200; Body = @{ number = 7; state = 'open'; draft = $true; merged = $false; base = @{ ref = 'release' }; head = @{ sha = $script:H } } }
    Assert-RuleResult (Get-TestReport (Invoke-TestRun -Routes $r)) 'VAL-03' 'FAIL'
    $r = New-HappyRoutes
    $r['/repos/o/r/pulls/7'] = @(@{ Status = 200; Body = @{ number = 7; state = 'open'; draft = $true; merged = $false; base = @{ ref = 'main' }; head = @{ sha = $script:H } } }, @{ Status = 200; Body = @{ number = 7; state = 'open'; draft = $true; merged = $false; base = @{ ref = 'main' }; head = @{ sha = $script:Old } } })
    Assert-RuleResult (Get-TestReport (Invoke-TestRun -Routes $r)) 'VAL-03' 'UNVERIFIED'
    $run = Invoke-TestRun -Pr ''
    Assert-RuleResult (Get-TestReport $run) 'VAL-03' 'UNVERIFIED'
    $p = New-TestPolicyObject; $p['allowlist_source']['body_sha256'] = ('0' * 64)
    Assert-RuleResult (Get-TestReport (Invoke-TestRun -PolicyObj $p)) 'VAL-03' 'UNVERIFIED'
    $p = New-TestPolicyObject; $p.Remove('allowlist_source')
    Assert-RuleResult (Get-TestReport (Invoke-TestRun -PolicyObj $p)) 'VAL-03' 'UNVERIFIED'
}
Test-Case 'VAL-04: failure CONFLICT; running/absent UNVERIFIED; older SHA never PASS' 'AC-07,AC-12' 'Rules' {
    $key = '/repos/o/r/actions/runs?head_sha=' + $script:H + '&per_page=100'
    $mk = { param($status, $concl) @{ Status = 200; Body = @{ workflow_runs = @(@{ name = 'Windows WPF validation'; head_sha = $script:H; status = $status; conclusion = $concl; html_url = 'https://x/1'; created_at = '2026-12-20T10:50:00Z'; check_suite_id = 9001 }) } } }
    $r = New-HappyRoutes; $r[$key] = (& $mk 'completed' 'failure')
    $run = Invoke-TestRun -Routes $r
    Assert-Equal 1 $run.Result.ExitCode 'mandatory CI failure => conflict'
    $r = New-HappyRoutes; $r[$key] = (& $mk 'in_progress' $null)
    Assert-RuleResult (Get-TestReport (Invoke-TestRun -Routes $r)) 'VAL-04' 'UNVERIFIED'
    $r = New-HappyRoutes; $r[$key] = @{ Status = 200; Body = @{ workflow_runs = @() } }
    $r['/repos/o/r/actions/runs?per_page=100'] = @{ Status = 200; Body = @{ workflow_runs = @(@{ name = 'Windows WPF validation'; head_sha = $script:Old; status = 'completed'; conclusion = 'success'; html_url = 'https://x/0'; created_at = '2026-12-19T10:50:00Z' }) } }
    $rep = Get-TestReport (Invoke-TestRun -Routes $r)
    Assert-RuleResult $rep 'VAL-04' 'STALE'
    Assert-True (@(Get-TestFindings $rep 'VAL-04' | Where-Object { $_.check_result -ceq 'PASS' }).Count -eq 0) 'historical success never substitutes'
    $r = New-HappyRoutes; $r[$key] = @{ Status = 200; Body = @{ workflow_runs = @() } }
    Assert-RuleResult (Get-TestReport (Invoke-TestRun -Routes $r)) 'VAL-04' 'UNVERIFIED'
}
Test-Case 'VAL-04: non-mandatory failure is WARNING only; empty/unsourced mandatory set not PASS; check-runs kind' 'AC-08,AC-09' 'Rules' {
    $key = '/repos/o/r/actions/runs?head_sha=' + $script:H + '&per_page=100'
    $r = New-HappyRoutes; $r[$key] = @{ Status = 200; Body = @{ workflow_runs = @(@{ name = 'Windows WPF validation'; head_sha = $script:H; status = 'completed'; conclusion = 'failure'; html_url = 'https://x/1'; created_at = '2026-12-20T10:50:00Z'; check_suite_id = 9001 }) } }
    $p = New-TestPolicyObject; $p['mandatory_checks'][0]['mandatory'] = $false
    $p['mandatory_checks'][0].Remove('mandatory_source')
    $run = Invoke-TestRun -Routes $r -PolicyObj $p
    $rep = Get-TestReport $run
    $f = @(Get-TestFindings $rep 'VAL-04')[0]
    Assert-Equal 'FAIL' $f.check_result 'raw result kept'; Assert-Equal 'WARNING' $f.severity 'warning'; Assert-Equal 'False' ([string]$f.mandatory) 'not mandatory'
    Assert-True ($run.Result.ExitCode -ne 1) 'no global conflict'
    $p = New-TestPolicyObject; $p['mandatory_checks'] = @()
    Assert-RuleResult (Get-TestReport (Invoke-TestRun -PolicyObj $p)) 'VAL-04' 'UNVERIFIED'
    $p = New-TestPolicyObject; $p['mandatory_checks'][0].Remove('mandatory_source')
    Assert-RuleResult (Get-TestReport (Invoke-TestRun -PolicyObj $p)) 'VAL-04' 'UNVERIFIED'
    $r = New-HappyRoutes
    $r['/repos/o/r/commits/' + $script:H + '/check-runs?per_page=100'] = @{ Status = 200; Body = @{ check_runs = @(@{ name = 'lint'; head_sha = $script:H; status = 'completed'; conclusion = 'success'; html_url = 'https://x/c'; started_at = '2026-12-20T10:00:00Z' }) } }
    $r['/repos/o/r/rules/branches/main?per_page=100'] = @{ Status = 200; Body = @(@{ type = 'required_status_checks'; parameters = @{ required_status_checks = @(@{ context = 'lint' }) } }) }
    $p = New-TestPolicyObject; $p['mandatory_checks'] = @([ordered]@{ name = 'lint'; kind = 'check'; mandatory = $true; mandatory_source = [ordered]@{ type = 'branch_rules'; branch = 'main'; context = 'lint' }; expected_sha = $script:H })
    Assert-RuleResult (Get-TestReport (Invoke-TestRun -Routes $r -PolicyObj $p)) 'VAL-04' 'PASS'
}
Test-Case 'VAL-04: expected SHA that is not the live PR head is STALE' 'AC-07' 'Rules' {
    $p = New-TestPolicyObject; $p['mandatory_checks'][0]['expected_sha'] = $script:Old
    Assert-RuleResult (Get-TestReport (Invoke-TestRun -PolicyObj $p)) 'VAL-04' 'STALE'
}
Test-Case 'VAL-05: unchanged NEXT PASS; changed NEXT needs pending review; broken ref FAIL; missing NEXT UNVERIFIED' 'AC-09,AC-14' 'Rules' {
    $r = New-HappyRoutes
    $r['/repos/o/r/git/ref/heads/main'] = @{ Status = 200; Body = @{ object = @{ sha = $script:M } } }
    $r['/repos/o/r/compare/' + $script:B + '...' + $script:M] = @{ Status = 200; Body = @{ status = 'ahead'; files = @(@{ filename = '_architect/TechMaster-Deploy-Handoff.md' }) } }
    $r['/repos/o/r/contents/_architect/TechMaster-Deploy-Handoff.md?ref=' + $script:M] = New-ContentsResponse (New-TestHandoff -MainSha $script:M -Next "1. New direction #105 and #7.`n")
    $run = Invoke-TestRun -Routes $r
    $rep = Get-TestReport $run
    Assert-RuleResult $rep 'VAL-05' 'UNVERIFIED'
    $f = @(Get-TestFindings $rep 'VAL-05')[0]
    Assert-Equal 'PENDING' $f.review.resolution 'semantic review stays pending (never self-resolved)'
    Assert-Equal 3 $run.Result.ExitCode 'unverified'
    $r = New-HappyRoutes
    $r['/repos/o/r/contents/_architect/TechMaster-Deploy-Handoff.md?ref=' + $script:B] = New-ContentsResponse (New-TestHandoff -Next "1. See #105 and #999.`n")
    Assert-RuleResult (Get-TestReport (Invoke-TestRun -Routes $r)) 'VAL-05' 'FAIL'
    $r = New-HappyRoutes
    $r['/repos/o/r/contents/_architect/TechMaster-Deploy-Handoff.md?ref=' + $script:B] = New-ContentsResponse "# Handoff`nno next section`n"
    Assert-RuleResult (Get-TestReport (Invoke-TestRun -Routes $r)) 'VAL-05' 'UNVERIFIED'
}
Test-Case 'VAL-06: stale handoff SHA reported; PR edit outside allowlist FAIL; edits on main flagged' 'AC-14' 'Rules' {
    $r = New-HappyRoutes
    $r['/repos/o/r/contents/_architect/TechMaster-Deploy-Handoff.md?ref=' + $script:B] = New-ContentsResponse (New-TestHandoff -MainSha $script:Old)
    $run = Invoke-TestRun -Routes $r
    Assert-RuleResult (Get-TestReport $run) 'VAL-06' 'STALE'
    foreach ($c in $run.Calls) { Assert-Equal 'GET' $c.Method 'reported, never rewritten' }
    $r = New-HappyRoutes
    $r['/repos/o/r/pulls/7/files?per_page=100&page=1'] = @{ Status = 200; Body = @(@{ filename = '_architect/TechMaster-Deploy-Handoff.md'; status = 'modified' }) }
    Assert-RuleResult (Get-TestReport (Invoke-TestRun -Routes $r)) 'VAL-06' 'FAIL'
    $r = New-HappyRoutes
    $r['/repos/o/r/git/ref/heads/main'] = @{ Status = 200; Body = @{ object = @{ sha = $script:M } } }
    $r['/repos/o/r/compare/' + $script:B + '...' + $script:M] = @{ Status = 200; Body = @{ status = 'ahead'; files = @(@{ filename = '_architect/TechMaster-Deploy-Handoff.md' }) } }
    $r['/repos/o/r/contents/_architect/TechMaster-Deploy-Handoff.md?ref=' + $script:M] = New-ContentsResponse (New-TestHandoff -MainSha $script:M -Next "1. Work item #105 and PR #7. Changed.`n")
    $rep = Get-TestReport (Invoke-TestRun -Routes $r)
    $f = @(Get-TestFindings $rep 'VAL-06' | Where-Object { $_.check_result -ceq 'STALE' })
    Assert-True ($f.Count -gt 0) 'handoff modification flagged'
    Assert-Equal 'PENDING' $f[0].review.resolution 'review pending'
}
Test-Case 'Missing token: no network, everything UNVERIFIED' 'AC-02' 'Rules' {
    $run = Invoke-TestRun -Token ''
    Assert-Equal 0 $run.Calls.Count 'no request without a token'
    Assert-Equal 3 $run.Result.ExitCode 'unverified'
    $rep = Get-TestReport $run
    Assert-Equal 'UNVERIFIED' $rep.policy.policy_status 'policy'
    foreach ($f in $rep.findings) { Assert-True ($f.check_result -cne 'PASS') 'no PASS without token' }
}
Test-Case 'Missing permission (403) is UNVERIFIED and not retried' 'AC-02,AC-11' 'Rules' {
    $r = New-HappyRoutes; $r['/repos/o/r/pulls/7'] = @{ Status = 403; Body = @{ message = 'Resource not accessible by personal access token' } }
    $run = Invoke-TestRun -Routes $r
    Assert-RuleResult (Get-TestReport $run) 'VAL-03' 'UNVERIFIED'
    Assert-Equal 1 @($run.Calls | Where-Object { $_.Path -ceq '/repos/o/r/pulls/7' }).Count 'one request only'
}
Test-Case 'Classic token with write-capable scopes is rejected as not least-privilege' 'AC-02' 'Rules' {
    $r = New-HappyRoutes; $r['/repos/o/r'] = @{ Status = 200; Body = @{ full_name = 'o/r' }; Headers = @{ 'x-oauth-scopes' = 'repo, workflow' } }
    $run = Invoke-TestRun -Routes $r
    Assert-Equal 3 $run.Result.ExitCode 'unverified'
    Assert-True (@((Get-TestReport $run).policy.scope_issues).Count -gt 0) 'scope issue recorded'
}
Test-Case 'Founder approval: missing, unresolvable, approver mismatch => run UNVERIFIED' 'AC-08' 'Rules' {
    $p = New-TestPolicyObject; $p.Remove('founder_approval')
    Assert-Equal 3 (Invoke-TestRun -PolicyObj $p).Result.ExitCode 'missing approval'
    $r = New-HappyRoutes; $r.Remove('/repos/o/r/issues/comments/555')
    Assert-Equal 3 (Invoke-TestRun -Routes $r).Result.ExitCode 'unresolvable reference'
    $p = New-TestPolicyObject; $p['founder_approval']['approver'] = 'someone-else'
    Assert-Equal 3 (Invoke-TestRun -PolicyObj $p).Result.ExitCode 'approver mismatch'
    $p = New-TestPolicyObject; $p['founder_approval']['decision_id'] = 'Different decision'
    Assert-Equal 3 (Invoke-TestRun -PolicyObj $p).Result.ExitCode 'identifier not in referenced comment'
}
function New-Val02OnlyPolicy {
    $p = New-TestPolicyObject
    $p['val_rules'] = @('VAL-02'); $p['mandatory_rules'] = @('VAL-02')
    $app = [ordered]@{}; $app['VAL-02'] = $p['applicability']['VAL-02']; $p['applicability'] = $app
    $p.Remove('mandatory_checks')
    return $p
}
function Get-TestScopeIssues { param($Run) return @((Get-TestReport $Run).policy.scope_issues) -join ' | ' }
Test-Case 'Provenance: approval must be bound to the policy version' 'AC-08' 'Rules' {
    $ok = Invoke-TestRun -PolicyObj (New-Val02OnlyPolicy)
    Assert-Equal 0 $ok.Result.ExitCode ('control: VAL-02-only policy passes; ' + ($ok.Result.ConsoleLines -join ' | '))
    $p = New-Val02OnlyPolicy; $p['policy_version'] = '9.9'
    $run = Invoke-TestRun -PolicyObj $p
    Assert-Equal 3 $run.Result.ExitCode 'approval comment does not name policy_version 9.9'
    Assert-True ((Get-TestScopeIssues $run) -match 'policy_version') 'scope issue names policy_version'
}
Test-Case 'Provenance: edited approval comment is not a valid approval' 'AC-08' 'Rules' {
    $r = New-HappyRoutes
    $r['/repos/o/r/issues/comments/555'] = @{ Status = 200; Body = @{ id = 555; user = @{ login = 'vienkendo' }; body = 'Founder decision: APPROVED. Implementation Clarification Rev 1.1'; created_at = '2026-12-20T10:36:10Z'; updated_at = '2026-12-20T10:59:00Z' } }
    $run = Invoke-TestRun -Routes $r -PolicyObj (New-Val02OnlyPolicy)
    Assert-Equal 3 $run.Result.ExitCode 'edited after approval'
    Assert-True ((Get-TestScopeIssues $run) -match 'edited') 'scope issue says edited'
}
Test-Case 'Provenance: allowlist Issue body version is always verified, even if no rule needs the allowlist' 'AC-08,AC-17' 'Rules' {
    $p = New-Val02OnlyPolicy; $p['allowlist_source']['body_sha256'] = ('0' * 64)
    $run = Invoke-TestRun -PolicyObj $p
    Assert-Equal 3 $run.Result.ExitCode 'Issue body hash mismatch => UNVERIFIED'
    Assert-True ((Get-TestScopeIssues $run) -match 'allowlist') 'scope issue names the allowlist source'
    $p = New-Val02OnlyPolicy; $p.Remove('allowlist_source')
    $run = Invoke-TestRun -PolicyObj $p
    Assert-Equal 3 $run.Result.ExitCode 'missing allowlist_source => UNVERIFIED'
    Assert-True ((Get-TestScopeIssues $run) -match 'allowlist') 'scope issue names the allowlist source (missing)'
    $r = New-HappyRoutes; $r.Remove('/repos/o/r/issues/105')
    Assert-Equal 3 (Invoke-TestRun -Routes $r -PolicyObj (New-Val02OnlyPolicy)).Result.ExitCode 'Issue body unavailable'
}
Test-Case 'Provenance: invalid provenance outranks a verified mandatory CONFLICT (exit 3, not 1)' 'AC-08,AC-09' 'Rules' {
    $r = New-HappyRoutes
    $r['/repos/o/r/actions/runs?head_sha=' + $script:H + '&per_page=100'] = @{ Status = 200; Body = @{ workflow_runs = @(@{ name = 'Windows WPF validation'; head_sha = $script:H; status = 'completed'; conclusion = 'failure'; html_url = 'https://x/1'; created_at = '2026-12-20T10:50:00Z'; check_suite_id = 9001 }) } }
    Assert-Equal 1 (Invoke-TestRun -Routes $r).Result.ExitCode 'control: CI failure with valid provenance is CONFLICT'
    $p = New-TestPolicyObject; $p['founder_approval']['approver'] = 'someone-else'
    $run = Invoke-TestRun -Routes $r -PolicyObj $p
    Assert-Equal 3 $run.Result.ExitCode 'same failure with invalid approval is UNVERIFIED'
    Assert-Equal 'UNVERIFIED' (Get-TestReport $run).policy.policy_status 'report status'
}
Test-Case 'Provenance: report records policy content hash, approval and allowlist source versions' 'AC-06,AC-10' 'Report' {
    $text = ConvertTo-TestPolicyText (New-TestPolicyObject)
    $run = Invoke-TestRun -PolicyText $text
    $rep = Get-TestReport $run
    $pv = $rep.policy.provenance
    Assert-Equal (Get-ChkSha256Hex ([System.Text.Encoding]::UTF8.GetBytes($text))) $pv.policy_text_sha256 'raw policy text sha256'
    Assert-Equal (Get-ChkPolicyDigest -Json $text) $pv.policy_content_sha256 'canonical policy content sha256 (approval-bound)'
    Assert-Equal $pv.policy_content_sha256 $pv.approval.approved_policy_content_sha256 'approval binds the same policy digest'
    Assert-Equal $pv.allowlist_source.expected_body_sha256 $pv.approval.approved_issue_body_sha256 'approval binds the same Issue body hash'
    Assert-Equal '1.1' $pv.policy_version 'policy version'
    Assert-True ($pv.approval.verified -eq $true) 'approval verified'
    Assert-Equal '555' ([string]$pv.approval.comment_id) 'approval comment id'
    Assert-Equal 'vienkendo' $pv.approval.author 'approval author'
    Assert-Equal 'VERIFIED' $pv.allowlist_source.status 'allowlist source verified'
    Assert-Equal (Get-ChkBodyHash (New-TestIssueBody)) $pv.allowlist_source.observed_body_sha256 'observed Issue body hash'
    Assert-Equal $pv.allowlist_source.expected_body_sha256 $pv.allowlist_source.observed_body_sha256 'expected equals observed'
}
function Set-TestApprovalBody {
    param([hashtable]$Routes, [string]$Text)
    $Routes['/repos/o/r/issues/comments/555'] = @{ Status = 200; Body = @{ id = 555; user = @{ login = 'vienkendo'; id = 46352158; type = 'User' }; body = ($Text + $script:ApproveBlock); created_at = '2026-12-20T10:36:10Z'; updated_at = '2026-12-20T10:36:10Z' } }
}
$script:ApprovalText = 'Founder decision: APPROVED. Implementation Clarification Rev 1.1'
Test-Case 'R4-A1: approval decision requires an independent APPROVED marker' 'AC-08' 'Logic' {
    foreach ($ok in @(
            'Founder decision: APPROVED. Implementation Clarification Rev 1.1',
            '**Founder decision:** APPROVED. Founder has approved Rev 1.1; the Founder-approved Issue stays the source.',
            "Decision`nAPPROVED`n",
            "**Founder decision:** APPROVED. Rev 1.1.`n`n- The checker must reject invalid input; requests are not retried when denied.`n- Status pending in CI is reported, never PASS.`n",
            "**Founder decision:** APPROVED. Rev 1.1.`n- Canonicalize output path and reject repo paths.`n- Stop if baseline drift invalidates the approved assumptions/AC.`n- Invalid/missing inputs must fail safely.`n- Source is the Founder-approved Issue, with traceable Founder approval evidence.`n")) {
        Assert-True ((Test-ChkApprovalDecision -Body $ok).Approved) ('approves: ' + $ok)
    }
    foreach ($bad in @(
            'Founder decision: NOT APPROVED. Implementation Clarification Rev 1.1',
            'Founder decision: **NOT** APPROVED. Implementation Clarification Rev 1.1',
            "Founder decision: NOT`nAPPROVED. Rev 1.1",
            'Founder decision: NOT_APPROVED. Rev 1.1',
            'Founder decision: not yet approved. Rev 1.1',
            'Founder decision: REJECTED. Implementation Clarification Rev 1.1',
            'Founder decision: UNAPPROVED. Rev 1.1',
            'Founder decision: DISAPPROVED. Rev 1.1',
            'Founder decision: DENIED. Rev 1.1',
            'Founder decision: APPROVED? Rev 1.1',
            'Founder decision: APPROVED then REJECTED. Rev 1.1',
            'Founder decision: APPROVED, later revoked. Rev 1.1',
            'Founder decision: APPROVED conditionally. Rev 1.1',
            "Founder decision: APPROVED. Rev 1.1`n`nUpdate: PENDING re-review.",
            "Founder decision: APPROVED. Rev 1.1`n`nUpdate: REVOKED.",
            "Founder decision: APPROVED. Rev 1.1`n`nLater: approval revoked.",
            "Founder decision: APPROVED. Rev 1.1`n`nThe decision above is rescinded.",
            "Founder decision: APPROVED. Rev 1.1`n`nI retract this.",
            "Founder decision: APPROVED. Rev 1.1`n`nRevocation: see the follow-up.",
            "Founder decision: APPROVED. Rev 1.1`n`nUpdate: the approval above is withdrawn.",
            "Founder decision: APPROVED. Rev 1.1`n`nApproval cancelled for re-review.",
            "Founder decision: APPROVED. Rev 1.1`n`nWe reject the approval above.",
            "Founder decision: APPROVED. Rev 1.1`n`nThis approval is suspended.",
            "Founder decision: APPROVED. Rev 1.1`n`nThis is no longer approved.",
            "Founder decision: APPROVED. Rev 1.1`n`nThis approval is no longer valid.",
            "Founder decision: APPROVED. Rev 1.1`n`nThu h$([char]0x1ED3)i ph$([char]0xEA) duy$([char]0x1EC7)t.",
            "Founder decision: APPROVED. Rev 1.1`n`nH$([char]0x1EE7)y ph$([char]0xEA) duy$([char]0x1EC7)t.",
            'Founder decision: pending. Implementation Clarification Rev 1.1',
            'Founder decision: approved. Rev 1.1',
            'Founder decision: PREAPPROVED. Rev 1.1',
            'Founder decision: APPROVED-PENDING. Rev 1.1',
            'Quyết định Founder: CHƯA DUYỆT. Rev 1.1 APPROVED',
            'Quyết định Founder: TỪ CHỐI. Rev 1.1 APPROVED',
            '')) {
        $d = Test-ChkApprovalDecision -Body $bad
        Assert-True (-not $d.Approved) ('must not approve: ' + $bad)
        Assert-True (-not (Test-ChkBlank $d.Reason)) ('reason given for: ' + $bad)
    }
}
Test-Case 'R4-A1: a rejection comment carrying decision id, policy version and bindings is not an approval' 'AC-08' 'Rules' {
    foreach ($text in @(
            'Founder decision: NOT APPROVED. Implementation Clarification Rev 1.1{{BIND}}',
            'Founder decision: REJECTED. Implementation Clarification Rev 1.1{{BIND}}',
            'Founder decision: Implementation Clarification Rev 1.1{{BIND}}',
            'Founder decision: APPROVED and REJECTED. Implementation Clarification Rev 1.1{{BIND}}',
            "Founder decision: APPROVED. Implementation Clarification Rev 1.1{{BIND}}`nLater: approval revoked.")) {
        $r = New-HappyRoutes; Set-TestApprovalBody -Routes $r -Text $text
        $run = Invoke-TestRun -Routes $r -PolicyObj (New-Val02OnlyPolicy)
        Assert-Equal 3 $run.Result.ExitCode ('not an approval => UNVERIFIED: ' + $text)
        Assert-True ((Get-TestScopeIssues $run) -match 'APPROVED') ('scope issue names the decision marker: ' + $text)
        Assert-True ((Get-TestReport $run).policy.provenance.approval.verified -ne $true) ('approval not verified: ' + $text)
    }
    $r = New-HappyRoutes; Set-TestApprovalBody -Routes $r -Text ($script:ApprovalText + '{{BIND}}')
    Assert-Equal 0 (Invoke-TestRun -Routes $r -PolicyObj (New-Val02OnlyPolicy)).Result.ExitCode 'control: independent APPROVED marker passes'
}
Test-Case 'R4-A2: NEXT references parse #N, full Issue/PR URLs and owner/repo#N' 'AC-14' 'Logic' {
    $x = Get-ChkNextReferences -Text "See #105, https://github.com/o/r/issues/999 and https://github.com/O/R/pull/7#issuecomment-1.`n" -Repository 'o/r'
    Assert-Equal '7,105,999' (@($x.Numbers | Sort-Object) -join ',') 'same-repository numbers from #N and URLs (case-insensitive repo)'
    Assert-Equal 0 @($x.Foreign).Count 'no foreign references'
    $x = Get-ChkNextReferences -Text "Track https://github.com/other/repo/issues/12 and other/repo#13 and o/r#14 and #14.`n" -Repository 'o/r'
    Assert-Equal '14' (@($x.Numbers) -join ',') 'same-repo short form, de-duplicated with #14'
    Assert-Equal 'other/repo#12,other/repo#13' (@($x.Foreign) -join ',') 'cross-repository references are reported, not dropped'
    $x = Get-ChkNextReferences -Text "No refs: a#b, x/y#z, https://github.com/o/r/discussions/5, abc#12, C#7 language.`n" -Repository 'o/r'
    Assert-Equal 0 @($x.Numbers).Count 'non-references are ignored'
    Assert-Equal 0 @($x.Foreign).Count 'no foreign references among non-references'
}
Test-Case 'R4-A2: VAL-05 broken full Issue URL in NEXT FAIL; cross-repository reference UNVERIFIED' 'AC-14' 'Rules' {
    $r = New-HappyRoutes
    $r['/repos/o/r/contents/_architect/TechMaster-Deploy-Handoff.md?ref=' + $script:B] = New-ContentsResponse (New-TestHandoff -Next "1. See #105 and https://github.com/o/r/issues/999.`n")
    $rep = Get-TestReport (Invoke-TestRun -Routes $r)
    Assert-RuleResult $rep 'VAL-05' 'FAIL'
    Assert-True ((@(Get-TestFindings $rep 'VAL-05')[0].observed_result) -match '#999') 'broken URL reference named'
    $r = New-HappyRoutes
    $r['/repos/o/r/contents/_architect/TechMaster-Deploy-Handoff.md?ref=' + $script:B] = New-ContentsResponse (New-TestHandoff -Next "1. See https://github.com/o/r/pull/7 and https://github.com/o/r/issues/105.`n")
    Assert-RuleResult (Get-TestReport (Invoke-TestRun -Routes $r)) 'VAL-05' 'PASS'
    $r = New-HappyRoutes
    $r['/repos/o/r/contents/_architect/TechMaster-Deploy-Handoff.md?ref=' + $script:B] = New-ContentsResponse (New-TestHandoff -Next "1. See #105 and https://github.com/other/repo/issues/3.`n")
    $rep = Get-TestReport (Invoke-TestRun -Routes $r)
    Assert-RuleResult $rep 'VAL-05' 'UNVERIFIED'
    Assert-True ((@(Get-TestFindings $rep 'VAL-05')[0].observed_result) -match 'other/repo#3') 'cross-repository reference named'
}
$script:ScopeCodeAllowlist = @('tools/Checker/Invoke-Checker.ps1', 'tools/Checker/Checker.Core.ps1', 'tools/Test-Checker.ps1')
# The only non-code path in PR #106: the Handoff status update, a documentation exception approved by the Founder.
# It is listed separately so it never widens the three-file code allowlist.
$script:ScopeApprovedDocExceptions = @('_architect/TechMaster-Deploy-Handoff.md')
function Get-TestScopeViolations {
    # Changed paths that are neither allowlisted code files nor the approved documentation exception (exact, case-sensitive).
    param([string[]]$Names)
    return @($Names | Where-Object { $script:ScopeCodeAllowlist -cnotcontains $_ -and $script:ScopeApprovedDocExceptions -cnotcontains $_ })
}
Test-Case 'R4-A3: scope check allows the three code files plus the approved Handoff exception only' 'AC-17' 'Logic' {
    $code = 'tools/Checker/Invoke-Checker.ps1', 'tools/Checker/Checker.Core.ps1', 'tools/Test-Checker.ps1'
    Assert-Equal 0 @(Get-TestScopeViolations $code).Count 'three code files'
    Assert-Equal 0 @(Get-TestScopeViolations ($code + '_architect/TechMaster-Deploy-Handoff.md')).Count 'code files + Founder-approved Handoff exception'
    Assert-Equal 'CLAUDE.md' (@(Get-TestScopeViolations ($code + 'CLAUDE.md')) -join ',') 'other file rejected'
    Assert-Equal 'version.txt' (@(Get-TestScopeViolations ($code + 'version.txt')) -join ',') 'version.txt rejected'
    Assert-Equal '_architect/Other.md' (@(Get-TestScopeViolations ($code + '_architect/Other.md')) -join ',') 'other _architect doc rejected'
    Assert-Equal 'tools/checker/Checker.Core.ps1' (@(Get-TestScopeViolations @('tools/checker/Checker.Core.ps1')) -join ',') 'path match is exact (case-sensitive)'
    Assert-Equal 'App/x.ps1,docs/y.md' (@(Get-TestScopeViolations ($code + 'App/x.ps1', 'docs/y.md')) -join ',') 'every extra path reported'
}
Test-Case 'R2-B1: policy digest is canonical (formatting does not matter)' 'AC-08' 'Logic' {
    $o = New-TestPolicyObject
    $a = Get-ChkPolicyDigest -Json (ConvertTo-TestPolicyText $o)
    $b = Get-ChkPolicyDigest -Json ($o | ConvertTo-Json -Depth 12)
    Assert-True ($a -cmatch '^[0-9a-f]{64}$') 'digest is 64 hex'
    Assert-Equal $a $b 'whitespace/indentation does not change the digest'
    $o2 = New-TestPolicyObject; $o2['founder_approval']['reference'] = 'https://github.com/o/r/issues/105#issuecomment-999'
    Assert-Equal $a (Get-ChkPolicyDigest -Json (ConvertTo-TestPolicyText $o2)) 'founder_approval block is excluded (it cannot contain its own hash)'
    $o3 = New-TestPolicyObject; $o3['policy_source'] = 'tampered'
    Assert-True ($a -cne (Get-ChkPolicyDigest -Json (ConvertTo-TestPolicyText $o3))) 'content change changes the digest'
    Assert-True ($null -eq (Get-ChkPolicyDigest -Json '{bad')) 'invalid JSON has no digest'
}
function Get-TestCanon { param([string]$Json) return (ConvertTo-ChkCanonicalJson (ConvertFrom-Json -InputObject $Json)) }
Test-Case 'R3-C1: canonical JSON keeps an empty array distinct from null' 'AC-08' 'Logic' {
    Assert-Equal '{"a":[]}' (Get-TestCanon '{"a":[]}') 'empty array stays []'
    Assert-Equal '{"a":null}' (Get-TestCanon '{"a":null}') 'null stays null'
    Assert-Equal '{"a":[]}' (ConvertTo-ChkCanonicalJson @{ a = @() }) 'hashtable: empty array stays []'
    Assert-Equal '{"a":[]}' (ConvertTo-ChkCanonicalJson ([pscustomobject]@{ a = @() })) 'pscustomobject: empty array stays []'
    Assert-Equal '{"a":null}' (ConvertTo-ChkCanonicalJson @{ a = $null }) 'hashtable: null stays null'
    Assert-Equal '[]' (ConvertTo-ChkCanonicalJson @()) 'top-level empty array'
}
Test-Case 'R3-C1: canonical JSON keeps a one-element array distinct from a scalar' 'AC-08' 'Logic' {
    Assert-Equal '{"a":["x"]}' (Get-TestCanon '{"a":["x"]}') 'one-element string array stays an array'
    Assert-Equal '{"a":"x"}' (Get-TestCanon '{"a":"x"}') 'scalar string stays a scalar'
    Assert-Equal '{"a":[1]}' (Get-TestCanon '{"a":[1]}') 'one-element number array stays an array'
    Assert-Equal '{"a":1}' (Get-TestCanon '{"a":1}') 'scalar number stays a scalar'
    Assert-Equal '{"a":[true]}' (Get-TestCanon '{"a":[true]}') 'one-element bool array stays an array'
    Assert-Equal '{"a":[[1]]}' (Get-TestCanon '{"a":[[1]]}') 'one-element array of one-element array'
    Assert-Equal '{"a":["x"]}' (ConvertTo-ChkCanonicalJson @{ a = @('x') }) 'hashtable: one-element array stays an array'
    Assert-Equal '{"a":["x"]}' (ConvertTo-ChkCanonicalJson ([ordered]@{ a = @('x') })) 'ordered: one-element array stays an array'
    Assert-Equal '["x"]' (ConvertTo-ChkCanonicalJson @('x')) 'top-level one-element array'
}
Test-Case 'R3-C1: canonical JSON keeps multi-element arrays intact and in order' 'AC-08' 'Logic' {
    Assert-Equal '{"a":[1,2,3]}' (Get-TestCanon '{"a":[1,2,3]}') 'numbers'
    Assert-Equal '{"a":["b","a"]}' (Get-TestCanon '{"a":["b","a"]}') 'array order is preserved (never sorted)'
    Assert-Equal '{"a":[{"k":1},{"k":2}]}' (Get-TestCanon '{"a":[{"k":1},{"k":2}]}') 'array of objects'
    Assert-Equal '{"a":[null,1,"x",true]}' (Get-TestCanon '{"a":[null,1,"x",true]}') 'mixed element types incl. null'
}
Test-Case 'R3-C1: canonical JSON orders object keys deterministically (ordinal)' 'AC-08' 'Logic' {
    Assert-Equal '{"a":2,"b":1}' (Get-TestCanon '{"b":1,"a":2}') 'keys sorted'
    Assert-Equal '{"B":1,"Z":4,"_":3,"a":2}' (Get-TestCanon '{"a":2,"_":3,"Z":4,"B":1}') 'ordinal order: uppercase, underscore, lowercase'
    Assert-Equal '{"a":{"x":1,"y":2},"b":1}' (Get-TestCanon '{"b":1,"a":{"y":2,"x":1}}') 'nested objects sorted'
    Assert-Equal '{"a":[{"x":1,"y":2}]}' (Get-TestCanon '{"a":[{"y":2,"x":1}]}') 'objects inside arrays sorted'
}
Test-Case 'R3-C1: canonical JSON keeps arrays and objects structurally distinct' 'AC-08' 'Logic' {
    Assert-Equal '{"a":[{"k":1}]}' (Get-TestCanon '{"a":[{"k":1}]}') 'one-element array of object stays an array'
    Assert-Equal '{"a":{"k":1}}' (Get-TestCanon '{"a":{"k":1}}') 'object stays an object'
    Assert-Equal '{"a":{}}' (Get-TestCanon '{"a":{}}') 'empty object stays {}'
    Assert-Equal '{"a":[],"b":{}}' (Get-TestCanon '{"b":{},"a":[]}') 'empty array and empty object differ'
    Assert-Equal '{"a":[[]]}' (Get-TestCanon '{"a":[[]]}') 'array containing an empty array'
    Assert-Equal '{"a":[{"k":[]}]}' (Get-TestCanon '{"a":[{"k":[]}]}') 'empty array nested in object nested in array'
}
Test-Case 'R3-C1: canonical output and policy digest are stable across equivalent key orders' 'AC-08' 'Logic' {
    $v1 = '{"z":[],"y":["x"],"x":[1,2],"w":null,"v":{"b":[{"k":[]}],"a":[[]]},"u":"s","t":[[1]]}'
    $v2 = "{`n  `"t`": [[1]], `"u`": `"s`", `"v`": { `"a`": [[]], `"b`": [ { `"k`": [] } ] },`n  `"w`": null, `"x`": [1, 2], `"y`": [`"x`"], `"z`": []`n}"
    $expected = '{"t":[[1]],"u":"s","v":{"a":[[]],"b":[{"k":[]}]},"w":null,"x":[1,2],"y":["x"],"z":[]}'
    Assert-Equal $expected (Get-TestCanon $v1) 'canonical form (independent vector)'
    Assert-Equal $expected (Get-TestCanon $v2) 'canonical form is independent of key order and whitespace'
    $d1 = Get-ChkPolicyDigest -Json $v1
    $d2 = Get-ChkPolicyDigest -Json $v2
    Assert-Equal 'beae49a194422754c0708c824d2be29dfe2a943788741315074f4f2fef1be1d0' $d1 'digest equals the independently computed SHA-256 of the canonical form'
    Assert-Equal $d1 $d2 'equivalent key orders give the same digest'
    $d3 = Get-ChkPolicyDigest -Json ($v1.TrimEnd('}') + ',"founder_approval":{"reference":"r"}}')
    Assert-Equal $d1 $d3 'founder_approval stays excluded from the digest'
    $s1 = Get-ChkPolicyDigest -Json '{"a":["x"]}'
    $s2 = Get-ChkPolicyDigest -Json '{"a":"x"}'
    Assert-True ($s1 -cne $s2) 'one-element array and scalar have different digests'
    $e1 = Get-ChkPolicyDigest -Json '{"a":[]}'
    $e2 = Get-ChkPolicyDigest -Json '{"a":null}'
    Assert-True ($e1 -cne $e2) 'empty array and null have different digests'
}
Test-Case 'R2-B1: altered policy content with reused approval (same version/reference) => UNVERIFIED' 'AC-08' 'Rules' {
    $orig = ConvertTo-TestPolicyText (New-TestPolicyObject)
    $r = New-HappyRoutes; Set-TestApprovalBody $r ($script:ApprovalText + (Get-TestBindingText $orig))
    Assert-Equal 0 (Invoke-TestRun -Routes $r -PolicyText $orig).Result.ExitCode 'control: approved content passes'
    $p = New-TestPolicyObject; $p['mandatory_rules'] = @('VAL-01', 'VAL-02', 'VAL-03', 'VAL-05', 'VAL-06')
    $run = Invoke-TestRun -Routes $r -PolicyObj $p
    Assert-Equal 3 $run.Result.ExitCode 'altered mandatory_rules, same version 1.1 and approval reference'
    Assert-True ((Get-TestScopeIssues $run) -match 'policy_content_sha256') 'scope issue names policy_content_sha256'
    $p = New-TestPolicyObject; $p['policy_source'] = 'tampered source'
    Assert-Equal 3 (Invoke-TestRun -Routes $r -PolicyObj $p).Result.ExitCode 'altered policy_source'
}
Test-Case 'R2-B1: approval without content binding, or with ambiguous binding => UNVERIFIED' 'AC-08' 'Rules' {
    $r = New-HappyRoutes; Set-TestApprovalBody $r $script:ApprovalText
    $run = Invoke-TestRun -Routes $r
    Assert-Equal 3 $run.Result.ExitCode 'no binding lines'
    Assert-True ((Get-TestScopeIssues $run) -match 'policy_content_sha256') 'missing binding named'
    $orig = ConvertTo-TestPolicyText (New-TestPolicyObject)
    $r = New-HappyRoutes; Set-TestApprovalBody $r ($script:ApprovalText + (Get-TestBindingText $orig) + "`npolicy_content_sha256: " + ('f' * 64))
    Assert-Equal 3 (Invoke-TestRun -Routes $r -PolicyText $orig).Result.ExitCode 'two different policy hashes are ambiguous'
}
Test-Case 'R2-B1: approved_at must equal the referenced comment created_at' 'AC-08' 'Rules' {
    $p = New-TestPolicyObject; $p['founder_approval']['approved_at'] = '2026-12-20T10:30:00Z'
    $run = Invoke-TestRun -PolicyObj $p
    Assert-Equal 3 $run.Result.ExitCode 'approved_at differs from comment created_at'
    Assert-True ((Get-TestScopeIssues $run) -match 'approved_at') 'scope issue names approved_at'
    $p = New-TestPolicyObject; $p['founder_approval']['approved_at'] = '2026-12-20T17:36:10+07:00'
    Assert-Equal 0 (Invoke-TestRun -PolicyObj $p).Result.ExitCode 'same instant in another offset is accepted'
}
Test-Case 'R2-B2: Issue body changed (policy hash updated) but approval unchanged => UNVERIFIED' 'AC-08,AC-17' 'Rules' {
    $body2 = (New-TestIssueBody) + "`n## Note`nscope widened`n"
    $r = New-HappyRoutes; $r['/repos/o/r/issues/105'].Body['body'] = $body2
    $p = New-TestPolicyObject; $p['allowlist_source']['body_sha256'] = (Get-ChkBodyHash $body2)
    $run = Invoke-TestRun -Routes $r -PolicyObj $p
    Assert-Equal 3 $run.Result.ExitCode 'live body and policy agree, approval names the old body'
    Assert-True ((Get-TestScopeIssues $run) -match 'issue_body_sha256') 'scope issue names issue_body_sha256'
    Assert-RuleResult (Get-TestReport $run) 'VAL-03' 'UNVERIFIED'
}
Test-Case 'R2-B2: approval references a different Issue body hash => UNVERIFIED' 'AC-08,AC-17' 'Rules' {
    $orig = ConvertTo-TestPolicyText (New-TestPolicyObject)
    $r = New-HappyRoutes; Set-TestApprovalBody $r ($script:ApprovalText + (Get-TestBindingText $orig ('e' * 64)))
    $run = Invoke-TestRun -Routes $r -PolicyText $orig
    Assert-Equal 3 $run.Result.ExitCode 'approval binds another Issue body version'
    Assert-Equal 'NOT_APPROVED' (Get-TestReport $run).policy.provenance.allowlist_source.status 'allowlist status'
    $r = New-HappyRoutes; Set-TestApprovalBody $r ($script:ApprovalText + "`n`npolicy_content_sha256: " + (Get-ChkPolicyDigest -Json $orig) + "`n")
    Assert-Equal 3 (Invoke-TestRun -Routes $r -PolicyText $orig).Result.ExitCode 'approval without issue_body_sha256'
}
Test-Case 'R2-B3: missing or invalid expected_sha => UNVERIFIED, never inferred from PR head' 'AC-07,AC-08' 'Rules' {
    $p = New-TestPolicyObject; $p['mandatory_checks'][0].Remove('expected_sha')
    $run = Invoke-TestRun -PolicyObj $p
    Assert-Equal 3 $run.Result.ExitCode 'missing expected_sha'
    Assert-RuleResult (Get-TestReport $run) 'VAL-04' 'UNVERIFIED'
    Assert-True (@($run.Calls | Where-Object { $_.Path -like '/repos/o/r/actions/runs*' -or $_.Path -like '*/check-runs*' }).Count -eq 0) 'no CI lookup for an inferred SHA'
    $p = New-TestPolicyObject; $p['mandatory_checks'][0]['expected_sha'] = 'not-a-sha'
    $run = Invoke-TestRun -PolicyObj $p
    Assert-Equal 3 $run.Result.ExitCode 'invalid expected_sha is UNVERIFIED (exit 3), not PASS'
    Assert-RuleResult (Get-TestReport $run) 'VAL-04' 'UNVERIFIED'
}
Test-Case 'R2-B3: non-empty but unverifiable mandatory_source => UNVERIFIED' 'AC-08,AC-09' 'Rules' {
    $p = New-TestPolicyObject; $p['mandatory_checks'][0]['mandatory_source'] = 'ruleset required check'
    $run = Invoke-TestRun -PolicyObj $p
    Assert-Equal 3 $run.Result.ExitCode 'free-text source'
    Assert-RuleResult (Get-TestReport $run) 'VAL-04' 'UNVERIFIED'
    $p = New-TestPolicyObject; $p['mandatory_checks'][0]['mandatory_source']['context'] = 'not-required'
    Assert-Equal 3 (Invoke-TestRun -PolicyObj $p).Result.ExitCode 'context not required by branch rules'
    $r = New-HappyRoutes; $r['/repos/o/r/rules/branches/main?per_page=100'] = @{ Status = 200; Body = @() }
    Assert-Equal 3 (Invoke-TestRun -Routes $r).Result.ExitCode 'no active rules on the branch'
    $r = New-HappyRoutes; $r['/repos/o/r/rules/branches/main?per_page=100'] = @{ Status = 403; Body = '{"message":"Resource not accessible"}' }
    Assert-Equal 3 (Invoke-TestRun -Routes $r).Result.ExitCode 'rules unreadable'
    $r = New-HappyRoutes; $r['/repos/o/r/commits/' + $script:H + '/check-runs?per_page=100'].Body.check_runs[0]['check_suite'] = @{ id = 1234 }
    $run = Invoke-TestRun -Routes $r
    Assert-Equal 3 $run.Result.ExitCode 'required context belongs to another check suite than the workflow'
    Assert-RuleResult (Get-TestReport $run) 'VAL-04' 'UNVERIFIED'
}
Test-Case 'R2-B3: founder_approval source is verified only if the bound approval names the check' 'AC-08,AC-09' 'Rules' {
    $p = New-TestPolicyObject; $p['mandatory_checks'][0]['mandatory_source'] = [ordered]@{ type = 'founder_approval' }
    $text = ConvertTo-TestPolicyText $p
    $r = New-HappyRoutes; Set-TestApprovalBody $r ($script:ApprovalText + (Get-TestBindingText $text) + "mandatory_check: Windows WPF validation`n")
    Assert-Equal 0 (Invoke-TestRun -Routes $r -PolicyText $text).Result.ExitCode 'approval names the mandatory check'
    $r = New-HappyRoutes; Set-TestApprovalBody $r ($script:ApprovalText + (Get-TestBindingText $text))
    $run = Invoke-TestRun -Routes $r -PolicyText $text
    Assert-Equal 3 $run.Result.ExitCode 'approval does not name the check'
    Assert-RuleResult (Get-TestReport $run) 'VAL-04' 'UNVERIFIED'
}
Test-Case 'Applicability: unproven => UNVERIFIED; proven N/A => NOT_APPLICABLE' 'AC-09' 'Rules' {
    $p = New-TestPolicyObject; $p['applicability'].Remove('VAL-05')
    Assert-RuleResult (Get-TestReport (Invoke-TestRun -PolicyObj $p)) 'VAL-05' 'UNVERIFIED'
    $p = New-TestPolicyObject; $p['applicability']['VAL-03'] = [ordered]@{ applicable = $false; evidence = 'Issue 105 scope: no PR yet'; reason = 'no PR exists for this check' }
    $p['applicability']['VAL-04'] = $p['applicability']['VAL-03']
    $run = Invoke-TestRun -PolicyObj $p -Pr ''
    $rep = Get-TestReport $run
    Assert-RuleResult $rep 'VAL-03' 'NOT_APPLICABLE'
    $p = New-TestPolicyObject; $p['applicability']['VAL-03'] = [ordered]@{ applicable = $false; evidence = ''; reason = '' }
    Assert-RuleResult (Get-TestReport (Invoke-TestRun -PolicyObj $p -Pr '')) 'VAL-03' 'UNVERIFIED'
}
Test-Case 'Historical isolation: old reports in the output root never influence a run' 'AC-12' 'Rules' {
    $root = Join-Path (New-TestDir) 'runs'
    $old = Join-Path $root 'run-old'; [void][System.IO.Directory]::CreateDirectory($old)
    [System.IO.File]::WriteAllText((Join-Path $old 'report.json'), '{"policy":{"policy_status":"PASS"}}')
    $before = Get-TestFileState (Join-Path $old 'report.json')
    $r = New-HappyRoutes; $r['/repos/o/r/actions/runs?head_sha=' + $script:H + '&per_page=100'] = @{ Status = 200; Body = @{ workflow_runs = @() } }
    $run = Invoke-TestRun -Routes $r -OutputRoot $root
    Assert-Equal 3 $run.Result.ExitCode 'current state decides (CI missing)'
    Assert-Equal $before (Get-TestFileState (Join-Path $old 'report.json')) 'previous run untouched'
}

# ================================================================ REPORT
Test-Case 'JSON and Markdown derive from the same canonical result' 'AC-10' 'Report' {
    $run = Invoke-TestRun
    $dir = $run.Result.RunDirectory
    $json = Get-Content -LiteralPath (Join-Path $dir 'report.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    $md = Get-Content -LiteralPath (Join-Path $dir 'report.md') -Raw -Encoding UTF8
    Assert-True ($md -match [regex]::Escape($json.run_id)) 'same run_id'
    foreach ($f in $json.findings) { Assert-True ($md -match [regex]::Escape($f.rule_id)) 'rule in markdown' }
    Assert-Equal @($json.findings).Count ([regex]::Matches($md, '(?m)^\| VAL-\d\d ').Count) 'finding rows equal'
    $model = $run.Result.Model
    $model['policy']['policy_status'] = 'CONFLICT'
    Assert-True ((ConvertTo-ChkMarkdown $model) -match 'CONFLICT') 'markdown follows the model'
    Assert-True ((ConvertTo-ChkJson $model) -match '"policy_status":\s*"CONFLICT"') 'json follows the model'
}
Test-Case 'Canonical schema fields present' 'AC-06' 'Report' {
    $rep = Get-TestReport (Invoke-TestRun)
    foreach ($n in 'schema_version', 'run_id', 'checked_at', 'repository', 'issue', 'pull_request', 'baseline', 'policy', 'findings', 'raw_evidence_summary', 'report_status') {
        Assert-True ($null -ne $rep.PSObject.Properties[$n]) "top-level $n"
    }
    Assert-Equal 'COMPLETE' $rep.report_status 'complete'
    foreach ($n in 'rule_id', 'subject', 'reference', 'mandatory', 'check_result', 'severity', 'expected_condition', 'observed_result', 'expected_sha', 'expected_sha_applicability', 'observed_sha', 'observed_sha_applicability', 'source_type', 'checked_at', 'evidence_url', 'reason', 'review') {
        Assert-True ($null -ne $rep.findings[0].PSObject.Properties[$n]) "finding $n"
    }
    foreach ($f in @($rep.findings | Where-Object { $_.check_result -ceq 'PASS' })) {
        Assert-True ($f.reference -and $f.expected_condition -and $f.observed_result -and $f.source_type -and $f.checked_at -and $f.evidence_url) "PASS evidence complete for $($f.rule_id)"
    }
}
Test-Case 'Token never appears in report, manifest, markdown or console' 'AC-03' 'Report' {
    $r = New-HappyRoutes; $r['/repos/o/r/pulls/7'] = @{ Throw = ('socket error Authorization: Bearer ' + $script:Canary) }
    $run = Invoke-TestRun -Routes $r
    $dir = $run.Result.RunDirectory
    $all = ($run.Result.ConsoleLines -join "`n")
    foreach ($f in Get-ChildItem -LiteralPath $dir -File) { $all += "`n" + (Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8) }
    Assert-True ($all -notmatch [regex]::Escape($script:Canary)) 'canary absent'
    Assert-True ($all -notmatch 'CANARY0123') 'canary fragment absent'
    Assert-True ($all -notmatch '(?i)authorization:\s*bearer\s+\S') 'authorization header absent'
}
Test-Case 'Authority separation notice present; PASS never authorizes' 'AC-13' 'Report' {
    $run = Invoke-TestRun
    $rep = Get-TestReport $run
    Assert-True ($rep.policy.authority_notice -match 'does not authorize') 'json notice'
    Assert-True ((Get-Content -LiteralPath (Join-Path $run.Result.RunDirectory 'report.md') -Raw -Encoding UTF8) -match 'does not authorize') 'md notice'
}
Test-Case 'Manifest hashes match written files' 'AC-10,AC-16' 'Report' {
    $run = Invoke-TestRun
    $dir = $run.Result.RunDirectory
    $man = Get-Content -LiteralPath (Join-Path $dir 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($e in $man.files) { Assert-Equal $e.sha256 (Get-FileHash -LiteralPath (Join-Path $dir $e.name) -Algorithm SHA256).Hash.ToLowerInvariant() "hash $($e.name)" }
    Assert-Equal 2 @($man.files).Count 'report.json + report.md'
}
function New-RecordingWriter {
    param([string]$FailName, [switch]$Partial, $Order)
    return {
        param($Path, $Bytes)
        $n = [System.IO.Path]::GetFileName($Path)
        [void]$Order.Add($n)
        if ($FailName -and $n -ceq $FailName) {
            if ($Partial) { Write-ChkNewFile -Path $Path -Bytes ([byte[]]($Bytes[0..19])) }
            throw 'injected write failure'
        }
        Write-ChkNewFile -Path $Path -Bytes $Bytes
    }.GetNewClosure()
}
function Assert-NoCompleteReport {
    param([string]$Dir)
    foreach ($f in @(Get-ChildItem -LiteralPath $Dir -File -Filter '*.json')) {
        $j = $null
        try { $j = Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json } catch { $j = $null }
        if ($null -ne $j) { Assert-True ($j.report_status -cne 'COMPLETE') ("exit 5 must not leave a COMPLETE report: " + $f.Name) }
    }
}
Test-Case 'Report integrity: report.json is written last (completion marker)' 'AC-10,AC-16' 'Report' {
    $order = New-Object System.Collections.ArrayList
    $run = Invoke-TestRun -FileWriter (New-RecordingWriter -Order $order)
    Assert-Equal 0 $run.Result.ExitCode 'success'
    Assert-Equal 'report.md,manifest.json,report.json' ($order -join ',') 'write order'
    $dir = $run.Result.RunDirectory
    $man = Get-Content -LiteralPath (Join-Path $dir 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($e in $man.files) { Assert-Equal $e.sha256 (Get-FileHash -LiteralPath (Join-Path $dir $e.name) -Algorithm SHA256).Hash.ToLowerInvariant() "manifest hash $($e.name)" }
}
Test-Case 'Report integrity: exit 5 leaves no COMPLETE or PASS report (md / manifest / json write failures)' 'AC-16' 'Report' {
    foreach ($case in @(@('report.md', $false), @('manifest.json', $false), @('report.json', $false), @('report.json', $true))) {
        $order = New-Object System.Collections.ArrayList
        $w = if ($case[1]) { New-RecordingWriter -FailName $case[0] -Partial -Order $order } else { New-RecordingWriter -FailName $case[0] -Order $order }
        $run = Invoke-TestRun -FileWriter $w -RunId ('integrity' + $case[0].Length + [int]$case[1])
        Assert-Equal 5 $run.Result.ExitCode ('exit 5 when ' + $case[0] + ' cannot be written, partial=' + $case[1])
        $dir = $run.Result.RunDirectory
        Assert-True ($dir -and (Test-Path -LiteralPath $dir)) 'run directory kept, never deleted'
        Assert-NoCompleteReport $dir
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $dir 'report.json')) -or $case[1]) 'no intact report.json'
        $inc = Join-Path $dir 'INCOMPLETE.json'
        Assert-True (Test-Path -LiteralPath $inc) 'INCOMPLETE.json diagnostic exists'
        $j = Get-Content -LiteralPath $inc -Raw -Encoding UTF8 | ConvertFrom-Json
        Assert-Equal 'INCOMPLETE' $j.report_status 'diagnostic status'
        Assert-Equal 'UNVERIFIED' $j.policy_status 'diagnostic policy status'
        Assert-Equal 5 $j.exit_code 'diagnostic exit code'
        Assert-True (($run.Result.ConsoleLines -join ' ') -notmatch 'policy_status: PASS') 'console never claims PASS'
        Assert-True (($run.Result.ConsoleLines -join ' ') -notmatch [regex]::Escape($script:Canary)) 'no token in console'
    }
}
Test-Case 'Run collision: exit 5, no report, existing bytes and timestamps unchanged' 'AC-16' 'Report' {
    $root = Join-Path (New-TestDir) 'runs'
    $first = Invoke-TestRun -OutputRoot $root -RunId 'samerun00001'
    Assert-Equal 0 $first.Result.ExitCode 'first run ok'
    $before = @{}; foreach ($f in Get-ChildItem -LiteralPath $first.Result.RunDirectory -File) { $before[$f.Name] = Get-TestFileState $f.FullName }
    $count = @(Get-ChildItem -LiteralPath $first.Result.RunDirectory).Count
    $second = Invoke-TestRun -OutputRoot $root -RunId 'samerun00001'
    Assert-Equal 5 $second.Result.ExitCode 'collision exit 5'
    Assert-Equal 0 $second.Calls.Count 'stops before any network call'
    foreach ($k in $before.Keys) { Assert-Equal $before[$k] (Get-TestFileState (Join-Path $first.Result.RunDirectory $k)) "unchanged $k" }
    Assert-Equal $count @(Get-ChildItem -LiteralPath $first.Result.RunDirectory).Count 'no new files'
}
Test-Case 'Two runs use separate directories; the earlier run is never cleaned up' 'AC-15,AC-16' 'Report' {
    $root = Join-Path (New-TestDir) 'runs'
    $a = Invoke-TestRun -OutputRoot $root -RunId 'runaaaaaaaa1'
    $b = Invoke-TestRun -OutputRoot $root -RunId 'runbbbbbbbb2'
    Assert-True ($a.Result.RunDirectory -cne $b.Result.RunDirectory) 'unique dirs'
    Assert-True (Test-Path -LiteralPath (Join-Path $a.Result.RunDirectory 'report.json')) 'first still present'
}
Test-Case 'Unsafe output (repository path): exit 5 and nothing written' 'AC-15' 'Report' {
    $out = Join-Path $script:FakeRepo 'runs'
    $run = Invoke-TestRun -OutputRoot $out
    Assert-Equal 5 $run.Result.ExitCode 'unsafe output'
    Assert-Equal 0 $run.Calls.Count 'no network'
    Assert-True (-not (Test-Path -LiteralPath $out)) 'nothing created inside the repository'
    Assert-True (-not $run.Result.RunDirectory) 'no report directory'
}
Test-Case 'Invalid policy: exit 4, INCOMPLETE report, UNVERIFIED, never PASS' 'AC-08' 'Report' {
    $run = Invoke-TestRun -PolicyText '{"val_rules":["VAL-99"]}'
    Assert-Equal 4 $run.Result.ExitCode 'invalid policy'
    $rep = Get-TestReport $run
    Assert-Equal 'INCOMPLETE' $rep.report_status 'incomplete'
    Assert-Equal 'UNVERIFIED' $rep.policy.policy_status 'unverified'
    Assert-Equal 0 $run.Calls.Count 'no network for an invalid policy'
}
Test-Case 'Invalid CLI input: exit 4 and no output directory' 'AC-08' 'Report' {
    $root = Join-Path (New-TestDir) 'runs'
    $base = @{ Repository = 'o/r'; IssueNumber = '105'; ApprovedBaselineSha = $script:B; PolicyScope = '{}'; OutputRoot = $root; RepositoryRoots = @($script:FakeRepo) }
    foreach ($case in @(@{ Repository = 'bad' }, @{ IssueNumber = 'x' }, @{ IssueNumber = '0' }, @{ ApprovedBaselineSha = 'abc' }, @{ PolicyScope = '' }, @{ PullRequestNumber = '-1' })) {
        $p = @{}; foreach ($k in $base.Keys) { $p[$k] = $base[$k] }; foreach ($k in $case.Keys) { $p[$k] = $case[$k] }
        $res = Invoke-ChkMain @p
        Assert-Equal 4 $res.ExitCode ('exit 4 for ' + ($case.Keys -join ','))
    }
    Assert-True (-not (Test-Path -LiteralPath $root)) 'no output created'
}
Test-Case 'CLI script: -Help exit 0; missing/unknown args exit 4; no token parameter' 'AC-03,AC-04' 'Report' {
    if (-not (Test-Path -LiteralPath $script:InvokePath)) { throw 'Invoke-Checker.ps1 missing' }
    $exe = (Get-Command powershell.exe -ErrorAction Stop).Source
    $out = & $exe -NoProfile -ExecutionPolicy Bypass -File $script:InvokePath -Help 2>&1
    Assert-Equal 0 $LASTEXITCODE '-Help exit'
    Assert-True (($out -join ' ') -match 'TECHMASTER_DEPLOY_GITHUB_TOKEN') 'help documents env token'
    & $exe -NoProfile -ExecutionPolicy Bypass -File $script:InvokePath 2>&1 | Out-Null
    Assert-Equal 4 $LASTEXITCODE 'no args => 4'
    & $exe -NoProfile -ExecutionPolicy Bypass -File $script:InvokePath -Repository o/r -IssueNumber 105 -ApprovedBaselineSha $script:B -PolicyScope '{}' -Bogus 1 2>&1 | Out-Null
    Assert-Equal 4 $LASTEXITCODE 'unknown parameter => 4'
    $cmd = Get-Command $script:InvokePath
    Assert-True (-not ($cmd.Parameters.Keys -contains 'Token')) 'no token parameter'
}

# ================================================================ STATIC
$script:SrcFiles = @($script:CorePath, $script:InvokePath)
Test-Case 'Runtime is Windows PowerShell 5.1 (else DEFERRED)' 'AC-04,AC-18' 'Static' {
    $v = $PSVersionTable.PSVersion
    Write-Host ('  host PowerShell: ' + $v.ToString() + ' edition=' + $(if ($PSVersionTable.ContainsKey('PSEdition')) { $PSVersionTable.PSEdition } else { 'Desktop' }))
    if (-not ($v.Major -eq 5 -and $v.Minor -eq 1)) {
        if ($RequirePS51) { throw ('host is ' + $v) }
        Skip-Deferred ('host is PowerShell ' + $v + '; Windows PowerShell 5.1 run required')
    }
}
Test-Case 'Source files parse; no PS7-only operators' 'AC-04' 'Static' {
    foreach ($p in @($script:CorePath, $script:InvokePath, $script:SelfPath)) {
        Assert-True (Test-Path -LiteralPath $p) "exists $p"
        $tokens = $null; $errs = $null
        [void][System.Management.Automation.Language.Parser]::ParseFile($p, [ref]$tokens, [ref]$errs)
        Assert-Equal 0 @($errs).Count ("parse errors in $p : " + (($errs | ForEach-Object { $_.Message }) -join '; '))
        foreach ($t in $tokens) {
            $kindName = $t.Kind.ToString()
            if (@('AndAnd', 'OrOr', 'QuestionQuestion', 'QuestionQuestionEquals', 'QuestionDot', 'QuestionLBracket', 'QuestionMark') -contains $kindName) { throw ("PS7-only operator $kindName in $p line $($t.Extent.StartLineNumber)") }
        }
    }
}
Test-Case 'Static: no GitHub mutation verbs/endpoints and no destructive file commands' 'AC-01,AC-16' 'Static' {
    foreach ($p in $script:SrcFiles) {
        $tokens = $null; $errs = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($p, [ref]$tokens, [ref]$errs)
        $bad = 'Remove-Item', 'Set-Content', 'Add-Content', 'Out-File', 'Clear-Content', 'Move-Item', 'Rename-Item', 'Copy-Item', 'New-Item', 'Set-Item', 'Invoke-RestMethod', 'Invoke-WebRequest', 'Start-Process', 'Invoke-Expression'
        $cmds = $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true)
        foreach ($c in $cmds) { $name = $c.GetCommandName(); if ($name -and ($bad -contains $name)) { throw ("forbidden command $name in $p line $($c.Extent.StartLineNumber)") } }
        $text = Get-Content -LiteralPath $p -Raw -Encoding UTF8
        foreach ($rx in "'(POST|PUT|PATCH|DELETE)'", '-Method\s+(Post|Put|Patch|Delete)', '\.Method\s*=\s*.(POST|PUT|PATCH|DELETE)', '\[(System\.)?IO\.(File|Directory)\]::(Delete|WriteAll|AppendAll|Move|Copy|Replace|SetLastWrite|SetCreation)') {
            if ($text -match $rx) { throw ("forbidden pattern [$rx] in $p") }
        }
        Assert-True ($text -notmatch '(?i)git\s+(push|commit|checkout|reset|merge|rebase|clean|apply|add)\b') "no mutating git command in $p"
    }
}
Test-Case 'Static: .ps1 are UTF-8 BOM + LF' 'AC-04,AC-17' 'Static' {
    foreach ($p in @($script:CorePath, $script:InvokePath, $script:SelfPath)) {
        $b = [System.IO.File]::ReadAllBytes($p)
        Assert-True ($b.Length -gt 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF) "BOM in $p"
        Assert-True (-not ($b -contains 13)) "no CR in $p"
        $enc = New-Object System.Text.UTF8Encoding($false, $true)
        [void]$enc.GetString($b)
    }
}
Test-Case 'Static: scope limited to the three allowlisted code paths plus the approved Handoff exception; version.txt unchanged' 'AC-17' 'Static' {
    $root = Split-Path -Parent $script:ToolsRoot
    $git = Get-Command git -ErrorAction SilentlyContinue
    if (-not $git -or -not (Test-Path -LiteralPath (Join-Path $root '.git'))) { Skip-Deferred 'not a git checkout; verify with git diff --name-only origin/main...HEAD' }
    $names = @(& git -C $root diff --name-only 'origin/main...HEAD' 2>$null)
    if ($LASTEXITCODE -ne 0) { Skip-Deferred 'origin/main not available in this checkout' }
    $bad = @(Get-TestScopeViolations $names)
    Assert-True ($bad.Count -eq 0) ('path(s) outside allowlist and approved exception: ' + ($bad -join ', '))
    Assert-True (-not ($names -contains 'version.txt')) 'version.txt untouched'
}
Test-Case 'Static: secrets are never written by source (no token in format strings or files)' 'AC-03' 'Static' {
    foreach ($p in $script:SrcFiles) {
        $text = Get-Content -LiteralPath $p -Raw -Encoding UTF8
        Assert-True ($text -notmatch '(?i)Write-(Host|Output|Verbose|Debug)[^\r\n]*\$(\w+\.)?Token\b') "token printed in $p"
        Assert-True ($text -notmatch '(?i)(-Token\b|\[string\]\$Token)' -or $p -ceq $script:CorePath) "token parameter in $p"
    }
}

# ================================================================ APPROVAL LIFECYCLE (Issue #107)
function New-TestComment {
    param([int]$Id, [string]$Text, [long]$UserId = 46352158, [string]$Created = '2026-12-20T10:40:00Z', [string]$Updated = '')
    if (-not $Updated) { $Updated = $Created }
    $login = 'vienkendo'; if ($UserId -ne 46352158) { $login = 'someone-else' }
    return @{ id = $Id; user = @{ login = $login; id = $UserId; type = 'User' }; body = $Text; created_at = $Created; updated_at = $Updated }
}
function New-TestRevoke { param([string]$Target = '555') return (New-TestBlock -EventName 'REVOKE' -TargetComment $Target) }
function New-TestSupersede { param([string]$Target = '555', [string]$Replacement = 'Rev 2') return (New-TestBlock -EventName 'SUPERSEDE' -TargetComment $Target -Replacement $Replacement) }
function Get-TestApprovalComment {
    # The approval comment with its binding lines resolved for the VAL-02-only policy.
    param([string]$Extra = $script:ApproveBlock)
    $t = ConvertTo-TestPolicyText (New-Val02OnlyPolicy)
    return (New-TestComment -Id 555 -Created '2026-12-20T10:36:10Z' -Text ('Founder decision: APPROVED. ' + $script:DecisionId + (Get-TestBindingText $t) + $Extra))
}
function Invoke-TestLifecycle {
    param([object[]]$Comments = @(), $Approval, [hashtable]$Extra = @{})
    if (-not $Approval) { $Approval = Get-TestApprovalComment }
    $r = New-HappyRoutes
    $r['/repos/o/r/issues/comments/555'] = @{ Status = 200; Body = $Approval }
    $r[$script:ThreadPath] = @{ Status = 200; Body = @(@($Approval) + @($Comments)) }
    foreach ($k in @($Extra.Keys)) { $r[$k] = $Extra[$k] }
    $run = Invoke-TestRun -Routes $r -PolicyObj (New-Val02OnlyPolicy)
    $rep = Get-TestReport $run
    return [pscustomobject]@{ Exit = $run.Result.ExitCode; Approval = $rep.policy.provenance.approval; Calls = $run.Calls; Run = $run }
}
function Assert-Lifecycle {
    param($Result, [string]$Status, [string]$Message)
    Assert-Equal $Status $Result.Approval.status ($Message + ': status')
    $ok = ($Status -ceq 'NO_VISIBLE_REVOCATION')
    Assert-Equal $ok $Result.Approval.verified ($Message + ': verified')
    Assert-Equal $(if ($ok) { 0 } else { 3 }) $Result.Exit ($Message + ': exit code')
}

Test-Case 'L107: clean protocol approval => NO_VISIBLE_REVOCATION with report fields, GET only' 'L-AC01,L-AC07' 'Rules' {
    $x = Invoke-TestLifecycle
    Assert-Lifecycle $x 'NO_VISIBLE_REVOCATION' 'clean'
    $a = $x.Approval
    Assert-Equal $true $a.account_verified 'account verified'
    Assert-Equal 'NOT_ESTABLISHED_SHARED_ACCOUNT' $a.decision_maker_verification 'decision maker never claimed'
    Assert-Equal '46352158' ([string]$a.actor_id) 'actor id'
    Assert-Equal 'User' $a.actor_type 'actor type'
    Assert-Equal '105' ([string]$a.scan.thread_number) 'scan thread'
    Assert-Equal $true $a.scan.complete 'scan complete'
    Assert-Equal $false $a.scan.truncated 'not truncated'
    Assert-Equal '1' ([string]$a.scan.pages_read) 'pages'
    Assert-Equal '1' ([string]$a.scan.comments_read) 'comments'
    Assert-True ($a.scan.started_at -and $a.scan.completed_at) 'scan window recorded'
    Assert-True (@($a.residual_limitations).Count -ge 2) 'residual limitations recorded'
    Assert-Equal 0 @($x.Calls | Where-Object { $_.Method -cne 'GET' }).Count 'GET only'
    $md = Get-Content -LiteralPath (Join-Path $x.Run.Result.RunDirectory 'report.md') -Raw -Encoding UTF8
    Assert-True ($md -match 'NO_VISIBLE_REVOCATION') 'markdown shows lifecycle status'
}
Test-Case 'L107: legacy approval without protocol block is UNVERIFIED' 'L-AC09' 'Rules' {
    $x = Invoke-TestLifecycle -Approval (Get-TestApprovalComment -Extra '')
    Assert-Lifecycle $x 'UNVERIFIED' 'legacy'
    Assert-True ((Get-TestScopeIssues $x.Run) -match 'techmaster-approval-protocol') 'reason names the protocol'
    $y = Invoke-TestLifecycle -Approval (Get-TestApprovalComment -Extra '') -Comments @(New-TestComment 600 (New-TestRevoke))
    Assert-Lifecycle $y 'UNVERIFIED' 'legacy + REVOKE stays UNVERIFIED'
    Assert-Equal '600' (@($y.Approval.revoked_by) -join ',') 'legacy + REVOKE: event still reported'
    Assert-True ((Get-TestScopeIssues $y.Run) -match 'legacy approval') 'legacy + REVOKE: reason names the legacy condition'
}
Test-Case 'L107: legacy approval with SUPERSEDE stays UNVERIFIED' 'L-AC09' 'Rules' {
    $legacy = Get-TestApprovalComment -Extra ''
    $rep2 = New-TestComment 602 (New-TestBlock -EventName 'APPROVE' -Decision 'Rev 2') -Created '2026-12-20T10:39:00Z'
    $x = Invoke-TestLifecycle -Approval $legacy -Comments @($rep2, (New-TestComment 600 (New-TestSupersede)))
    Assert-Lifecycle $x 'UNVERIFIED' 'legacy + SUPERSEDE with a valid replacement'
    Assert-Equal '600' (@($x.Approval.superseded_by) -join ',') 'legacy + SUPERSEDE: event still reported'
    Assert-True ((Get-TestScopeIssues $x.Run) -match 'legacy approval') 'legacy + SUPERSEDE: reason names the legacy condition'
    Assert-Lifecycle (Invoke-TestLifecycle -Approval $legacy -Comments @(New-TestComment 600 (New-TestSupersede))) 'UNVERIFIED' 'legacy + SUPERSEDE without replacement'
}
Test-Case 'L107: approval block must be the single APPROVE block naming the decision id' 'L-AC05' 'Rules' {
    $fence = '`' * 3
    foreach ($extra in @(
            ("`n" + (New-TestBlock -EventName 'APPROVE' -Decision 'Other decision')),
            ("`n" + (New-TestBlock -EventName 'APPROVE' -TargetComment '555' -Decision $script:DecisionId)),
            ("`n" + (New-TestBlock -EventName 'APPROVE')),
            ($script:ApproveBlock + $script:ApproveBlock),
            ("`n" + $fence + "`n" + (New-TestBlock -EventName 'APPROVE' -Decision $script:DecisionId) + "`n" + $fence),
            ($script:ApproveBlock + "`nevent: REVOKE`n"))) {
        Assert-Lifecycle (Invoke-TestLifecycle -Approval (Get-TestApprovalComment -Extra $extra)) 'UNVERIFIED' ('bad approval block: ' + $extra)
    }
}
Test-Case 'L107: valid REVOKE => REVOKED; several REVOKE stay REVOKED' 'L-AC03' 'Rules' {
    $x = Invoke-TestLifecycle -Comments @(New-TestComment 600 ('I revoke it.' + "`n`n" + (New-TestRevoke)))
    Assert-Lifecycle $x 'REVOKED' 'revoke'
    Assert-Equal '600' (@($x.Approval.revoked_by) -join ',') 'revoking comment named'
    $y = Invoke-TestLifecycle -Comments @((New-TestComment 600 (New-TestRevoke)), (New-TestComment 601 (New-TestRevoke)))
    Assert-Lifecycle $y 'REVOKED' 'two revokes'
    Assert-Equal '600,601' (@($y.Approval.revoked_by) -join ',') 'both named'
    $z = Invoke-TestLifecycle -Comments @(New-TestComment 600 (New-TestBlock -EventName 'REVOKE' -TargetComment '555' -Decision $script:DecisionId))
    Assert-Lifecycle $z 'REVOKED' 'revoke with matching decision id'
    $p = New-TestPolicyObject; $p['mandatory_checks'][0]['mandatory_source'] = [ordered]@{ type = 'founder_approval' }
    $text = ConvertTo-TestPolicyText $p
    $r = New-HappyRoutes; Set-TestApprovalBody $r ($script:ApprovalText + (Get-TestBindingText $text) + "mandatory_check: Windows WPF validation`n")
    $ap = @{}; foreach ($k in @($r['/repos/o/r/issues/comments/555'].Body.Keys)) { $ap[$k] = $r['/repos/o/r/issues/comments/555'].Body[$k] }
    $r[$script:ThreadPath] = @{ Status = 200; Body = @($ap, (New-TestComment 600 (New-TestRevoke))) }
    $run = Invoke-TestRun -Routes $r -PolicyText $text
    Assert-Equal 3 $run.Result.ExitCode 'revoked approval cannot be mandatory evidence'
    Assert-RuleResult (Get-TestReport $run) 'VAL-04' 'UNVERIFIED'
}
Test-Case 'L107: SUPERSEDE with exactly one valid replacement => SUPERSEDED' 'L-AC04' 'Rules' {
    $rep2 = New-TestComment 602 (New-TestBlock -EventName 'APPROVE' -Decision 'Rev 2') -Created '2026-12-20T10:39:00Z'
    $x = Invoke-TestLifecycle -Comments @($rep2, (New-TestComment 600 (New-TestSupersede)))
    Assert-Lifecycle $x 'SUPERSEDED' 'supersede'
    Assert-Equal '600' (@($x.Approval.superseded_by) -join ',') 'superseding comment named'
    Assert-Equal '602' ([string]$x.Approval.replacement_comment_id) 'replacement comment named'
}
Test-Case 'L107: ambiguous replacement or REVOKE plus SUPERSEDE => UNVERIFIED' 'L-AC04,L-AC05' 'Rules' {
    $ok = New-TestBlock -EventName 'APPROVE' -Decision 'Rev 2'
    $sup = New-TestComment 600 (New-TestSupersede)
    Assert-Lifecycle (Invoke-TestLifecycle -Comments @($sup)) 'UNVERIFIED' 'replacement missing'
    Assert-Lifecycle (Invoke-TestLifecycle -Comments @($sup, (New-TestComment 602 $ok), (New-TestComment 603 $ok))) 'UNVERIFIED' 'two replacements'
    Assert-Lifecycle (Invoke-TestLifecycle -Comments @($sup, (New-TestComment 602 $ok -UserId 7))) 'UNVERIFIED' 'replacement by another account'
    Assert-Lifecycle (Invoke-TestLifecycle -Comments @($sup, (New-TestComment 602 $ok -Updated '2026-12-20T10:50:00Z'))) 'UNVERIFIED' 'edited replacement'
    Assert-Lifecycle (Invoke-TestLifecycle -Comments @((New-TestComment 602 $ok), $sup, (New-TestComment 601 (New-TestRevoke)))) 'UNVERIFIED' 'revoke + supersede'
    Assert-Lifecycle (Invoke-TestLifecycle -Comments @((New-TestComment 602 $ok), $sup, (New-TestComment 601 (New-TestSupersede -Replacement 'Rev 3')), (New-TestComment 603 (New-TestBlock -EventName 'APPROVE' -Decision 'Rev 3')))) 'UNVERIFIED' 'two different replacements'
    Assert-Lifecycle (Invoke-TestLifecycle -Comments @((New-TestComment 602 $ok), $sup, (New-TestComment 601 (New-TestSupersede -Target '602' -Replacement $script:DecisionId)))) 'UNVERIFIED' 'replacement cycle'
}
Test-Case 'L107: other accounts are ignored and reported' 'L-AC05' 'Rules' {
    $x = Invoke-TestLifecycle -Comments @((New-TestComment 600 (New-TestRevoke) -UserId 7), (New-TestComment 601 "techmaster-approval-protocol: v1`nevent: REVOKE" -UserId 7))
    Assert-Lifecycle $x 'NO_VISIBLE_REVOCATION' 'untrusted events do not change state'
    Assert-Equal '600,601' (@($x.Approval.ignored_events | ForEach-Object { $_.comment_id }) -join ',') 'both reported'
}
Test-Case 'L107: event before approval or for another target is not an event' 'L-AC05' 'Rules' {
    $x = Invoke-TestLifecycle -Comments @((New-TestComment 600 (New-TestRevoke) -Created '2026-12-20T10:00:00Z'), (New-TestComment 601 (New-TestRevoke -Target '999')))
    Assert-Lifecycle $x 'NO_VISIBLE_REVOCATION' 'not applicable'
    Assert-Equal 2 @($x.Approval.ignored_events).Count 'both reported'
}
Test-Case 'L107: edited, mismatched, same-second or malformed events from the approver => UNVERIFIED' 'L-AC05' 'Rules' {
    $bad = @(
        (New-TestComment 600 (New-TestRevoke) -Updated '2026-12-20T10:50:00Z'),
        (New-TestComment 600 (New-TestRevoke) -Created '2026-12-20T10:36:10Z'),
        (New-TestComment 600 (New-TestBlock -EventName 'REVOKE' -TargetComment '555' -Decision 'Other')),
        (New-TestComment 600 (New-TestBlock -EventName 'REVOKE' -TargetComment '999' -Decision $script:DecisionId)),
        (New-TestComment 600 (New-TestBlock -EventName 'REVOKE')),
        (New-TestComment 600 (New-TestBlock -EventName 'REVOKE | SUPERSEDE' -TargetComment '555')),
        (New-TestComment 600 (New-TestBlock -EventName 'REVOKE' -TargetComment 'abc')),
        (New-TestComment 600 (New-TestBlock -EventName 'SUPERSEDE' -TargetComment '555')),
        (New-TestComment 600 (New-TestBlock -EventName 'REVOKE' -TargetComment '555' -Replacement 'Rev 2')),
        (New-TestComment 600 ((New-TestRevoke) + "`n" + (New-TestRevoke))),
        (New-TestComment 600 ((New-TestRevoke).Replace('end-approval-protocol', ''))),
        (New-TestComment 600 ((New-TestRevoke).Replace('v1', 'v2'))),
        (New-TestComment 600 ((New-TestRevoke).Replace('event: REVOKE', "event: REVOKE`nevent: REVOKE"))),
        (New-TestComment 600 ((New-TestRevoke).Replace('event: REVOKE', "event: REVOKE`nnote: x"))),
        (New-TestComment 600 "event: REVOKE`ntarget_comment_id: 555"),
        (New-TestComment 600 "**event: REVOKE**"),
        (New-TestComment 600 ("> quoted`n" + (New-TestRevoke))))
    foreach ($c in $bad) { Assert-Lifecycle (Invoke-TestLifecycle -Comments @($c)) 'UNVERIFIED' ('ambiguous: ' + $c.body) }
}
Test-Case 'L107: parser ignores fences, quotes, inline/indented code and HTML comments' 'L-AC05' 'Logic' {
    $f = '`' * 3; $f4 = '`' * 4
    $blk = New-TestRevoke
    foreach ($body in @(
            "$f`n$blk`n$f",
            "${f}text`n$blk`n$f",
            "~~~`n$blk`n~~~",
            "$f4`n$f`n$blk`n$f`n$f4",
            "   $f`n$blk`n   $f",
            "- $f`n  $($blk.Replace("`n", "`n  "))`n  $f",
            (($blk -split "`n" | ForEach-Object { '> ' + $_ }) -join "`n"),
            (($blk -split "`n" | ForEach-Object { '    ' + $_ }) -join "`n"),
            "$f`n      $f`n$blk`n$f",
            "<!--`n$blk`n-->",
            "<pre>`n$blk`n</pre>",
            'Marker `techmaster-approval-protocol: v1` and `event: REVOKE` are inline.',
            'The checker reads the event: REVOKE keyword in prose.')) {
        $s = Get-ChkProtocolScan -Body $body
        Assert-True ($null -eq $s.Block) ('no event: ' + $body)
        Assert-Equal 0 @($s.Problems).Count ('no problem (' + (@($s.Problems) -join ';') + '): ' + $body)
    }
    $s = Get-ChkProtocolScan -Body "$f`nexample`n$f`n`n$blk"
    Assert-Equal 'REVOKE' $s.Block.Event 'block after a closed fence is read'
    $s = Get-ChkProtocolScan -Body ($blk.Replace("`n", "`r`n"))
    Assert-Equal '555' $s.Block.TargetCommentId 'CRLF body'
    foreach ($body in @("$f`n$blk", "<!--`n$blk", ('a ` b' + "`n" + $blk + "`n" + 'c ` d'))) {
        Assert-True (@((Get-ChkProtocolScan -Body $body).Problems).Count -gt 0) ('unclosed/swallowing construct is ambiguous: ' + $body)
    }
}
Test-Case 'L107: account identity must be a User with an id' 'L-AC05' 'Rules' {
    foreach ($user in @(@{ login = 'vienkendo' }, @{ login = 'vienkendo'; id = 46352158; type = 'Bot' })) {
        $a = Get-TestApprovalComment; $a['user'] = $user
        $x = Invoke-TestLifecycle -Approval $a
        Assert-Lifecycle $x 'UNVERIFIED' 'identity'
        Assert-Equal $false $x.Approval.account_verified 'account not verified'
    }
}
function New-TestPage {
    param([object[]]$Comments, [string]$Next)
    $p = @{ Status = 200; Body = @($Comments) }
    if ($Next) { $p['Headers'] = @{ link = '<' + $Next + '>; rel="next", <' + $Next + '>; rel="last"' } }
    return $p
}
$script:Page2 = '/repos/o/r/issues/105/comments?per_page=100&page=2'
Test-Case 'L107: pagination follows rel=next on the same thread only' 'L-AC06' 'Rules' {
    $a = Get-TestApprovalComment
    foreach ($next in @(('https://api.github.com' + $script:Page2), 'https://api.github.com/repositories/42/issues/105/comments?per_page=100&page=2')) {
        $extra = @{ $script:ThreadPath = (New-TestPage @($a) $next); $script:Page2 = (New-TestPage @(New-TestComment 600 (New-TestRevoke))); '/repos/o/r' = @{ Status = 200; Body = @{ full_name = 'o/r'; id = 42 } } }
        $x = Invoke-TestLifecycle -Approval $a -Extra $extra
        Assert-Lifecycle $x 'REVOKED' ('revoke on page 2 via ' + $next)
        Assert-Equal '2' ([string]$x.Approval.scan.pages_read) 'two pages'
    }
    foreach ($next in @('https://evil.example/repos/o/r/issues/105/comments?page=2', 'http://api.github.com/repos/o/r/issues/105/comments?page=2',
            'https://api.github.com/repos/o/r/issues/106/comments?per_page=100&page=2', 'https://api.github.com/repositories/43/issues/105/comments?per_page=100&page=2',
            'https://api.github.com/repos/o/r/issues/105/comments?per_page=100&page=9')) {
        $x = Invoke-TestLifecycle -Approval $a -Extra @{ $script:ThreadPath = (New-TestPage @($a) $next); '/repos/o/r' = @{ Status = 200; Body = @{ full_name = 'o/r'; id = 42 } } }
        Assert-Lifecycle $x 'UNVERIFIED' ('foreign next: ' + $next)
    }
}
Test-Case 'L107: API failure, missing approval, duplicates and concurrent change => UNVERIFIED' 'L-AC06' 'Rules' {
    $a = Get-TestApprovalComment
    foreach ($code in 403, 404, 500) {
        Assert-Lifecycle (Invoke-TestLifecycle -Approval $a -Extra @{ $script:ThreadPath = @{ Status = $code; Body = @{ message = 'x' } } }) 'UNVERIFIED' "thread HTTP $code"
    }
    Assert-Lifecycle (Invoke-TestLifecycle -Approval $a -Extra @{ $script:ThreadPath = (New-TestPage @($a) ('https://api.github.com' + $script:Page2)) }) 'UNVERIFIED' 'page 2 missing'
    Assert-Lifecycle (Invoke-TestLifecycle -Approval $a -Extra @{ $script:ThreadPath = (New-TestPage @(New-TestComment 600 'hello')) }) 'UNVERIFIED' 'approval not in the thread'
    Assert-Lifecycle (Invoke-TestLifecycle -Approval $a -Comments @((New-TestComment 600 'a'), (New-TestComment 600 'b'))) 'UNVERIFIED' 'same id, different content'
    $seq = @((New-TestPage @($a)), (New-TestPage @($a, (New-TestComment 600 (New-TestRevoke)))))
    $x = Invoke-TestLifecycle -Approval $a -Extra @{ $script:ThreadPath = $seq }
    Assert-Lifecycle $x 'UNVERIFIED' 'thread changed during the scan'
}
Test-Case 'L107: scan bound is 500 comments' 'L-AC06' 'Rules' {
    Assert-Equal 500 $script:ChkMaxCommentsScanned 'approved bound'
    $a = Get-TestApprovalComment
    $many = @(1..499 | ForEach-Object { New-TestComment (1000 + $_) 'noise' })
    Assert-Lifecycle (Invoke-TestLifecycle -Approval $a -Comments $many) 'NO_VISIBLE_REVOCATION' 'exactly 500, no next page'
    $x = Invoke-TestLifecycle -Approval $a -Comments @($many + (New-TestComment 2000 'noise'))
    Assert-Lifecycle $x 'UNVERIFIED' '501 comments'
    Assert-Equal $true $x.Approval.scan.truncated 'truncated'
    $x = Invoke-TestLifecycle -Approval $a -Extra @{ $script:ThreadPath = (New-TestPage @(@($a) + $many) ('https://api.github.com' + $script:Page2)) }
    Assert-Lifecycle $x 'UNVERIFIED' '500 comments and another page'
    Assert-Equal $true $x.Approval.scan.truncated 'truncated'
}
Test-Case 'L107: real protocol discussion comments produce no lifecycle event' 'L-AC05' 'Logic' {
    $f = '`' * 3
    foreach ($body in @(
            "## Brief`n`n${f}text`ntechmaster-approval-protocol: v1`nevent: REVOKE | SUPERSEDE`ntarget_comment_id: <GitHub comment ID>`nend-approval-protocol`n$f`n",
            "Founder amendment:`n1. Allow ``event: APPROVE``:`n   $f`n   techmaster-approval-protocol: v1`n   event: APPROVE`n   target_decision_id: <decision ID>`n   end-approval-protocol`n   $f`n2. ``SUPERSEDE`` rules.",
            "6. Approve the structured ``techmaster-approval-protocol: v1`` block. The ``event`` field is ``REVOKE`` or ``SUPERSEDE``.")) {
        $s = Get-ChkProtocolScan -Body $body
        Assert-True ($null -eq $s.Block -and @($s.Problems).Count -eq 0) ('discussion only: ' + $body)
    }
}

function ConvertTo-TestJsonString {
    # Hand-built so the payload does not depend on ConvertTo-Json of the host.
    param([string]$Value)
    return '"' + $Value.Replace('\', '\\').Replace('"', '\"').Replace("`r", '\r').Replace("`n", '\n').Replace("`t", '\t') + '"'
}
function ConvertTo-TestRawPage {
    param([object[]]$Comments)
    $items = foreach ($c in $Comments) {
        '{"id":' + $c.id + ',"user":{"login":' + (ConvertTo-TestJsonString $c.user.login) + ',"id":' + $c.user.id + ',"type":"' + $c.user.type + '"},"body":' +
        (ConvertTo-TestJsonString $c.body) + ',"created_at":"' + $c.created_at + '","updated_at":"' + $c.updated_at + '"}'
    }
    return '[' + (@($items) -join ',') + ']'
}
Test-Case 'L107: PS 5.1 parses a raw 100-comment page larger than 2 MiB without loss' 'L-AC06' 'Rules' {
    $v = $PSVersionTable.PSVersion
    if (-not ($v.Major -eq 5 -and $v.Minor -eq 1)) { Skip-Deferred ('host is PowerShell ' + $v.ToString() + '; only a Windows PowerShell 5.1 run is evidence') }
    # 99 noise comments near the GitHub body limit (65536), with characters that need JSON escaping.
    $line = 'filler "quoted" C:\temp\x `code` ' + [char]0x0111 + [char]0x1EBF + ' ' + [char]::ConvertFromUtf32(0x1F600) + "`t<b> & {x}`r`n"
    $filler = $line * [int][Math]::Floor(64000 / $line.Length)
    $approval = Get-TestApprovalComment
    $noise = @(1..99 | ForEach-Object { New-TestComment (1000 + $_) ($filler + 'END-' + (1000 + $_)) })
    foreach ($case in @(@{ Tail = ''; Status = 'NO_VISIBLE_REVOCATION' }, @{ Tail = "`n`n" + (New-TestRevoke); Status = 'REVOKED' })) {
        $last = New-TestComment 1099 ($filler + 'END-1099' + $case.Tail)
        $comments = @($approval) + @($noise[0..97]) + @($last)
        $raw = ConvertTo-TestRawPage $comments
        $bytes = [System.Text.Encoding]::UTF8.GetByteCount($raw)
        Write-Host ('  large page: comments=' + $comments.Count + ' chars=' + $raw.Length + ' utf8_bytes=' + $bytes + ' PS=' + $v.ToString())
        Assert-Equal 100 $comments.Count 'full page'
        Assert-True ($raw.Length -gt 2MB) 'more than 2 MiB of characters'

        $calls = New-Object System.Collections.ArrayList; $delays = New-Object System.Collections.ArrayList
        $ctx = New-HttpCtx -Responses @(@{ Status = 200; Body = $raw }) -Calls $calls -Delays $delays
        $api = Invoke-ChkApi -Path $script:ThreadPath -Context $ctx
        Assert-True $api.Ok ('parsed: ' + $api.Kind)
        $parsed = @(ConvertTo-ChkArray $api.Json)
        Assert-Equal 100 $parsed.Count 'no comment lost'
        for ($i = 0; $i -lt 100; $i++) {
            Assert-Equal ([string]$comments[$i].id) ([string]$parsed[$i].id) ('id at ' + $i)
            Assert-True ([string]::Equals([string]$comments[$i].body, [string]$parsed[$i].body, [System.StringComparison]::Ordinal)) ('body unchanged at ' + $i)
        }

        $x = Invoke-TestLifecycle -Approval $approval -Extra @{ $script:ThreadPath = @{ Status = 200; Body = $raw } }
        Assert-Lifecycle $x $case.Status 'large page'
        Assert-Equal '100' ([string]$x.Approval.scan.comments_read) 'comments read'
        Assert-Equal $true $x.Approval.scan.complete 'scan complete'
    }
    $x = Invoke-TestLifecycle -Approval $approval -Extra @{ $script:ThreadPath = @{ Status = 200; Body = $raw.Substring(0, $raw.Length - 20) } }
    Assert-Lifecycle $x 'UNVERIFIED' 'cut-off large page fails closed'
}
# ---------------------------------------------------------------- summary
$pass = @($script:Results | Where-Object { $_.Status -eq 'PASS' }).Count
$fail = @($script:Results | Where-Object { $_.Status -eq 'FAIL' }).Count
$def = @($script:Results | Where-Object { $_.Status -eq 'DEFERRED' }).Count
Write-Host ''
Write-Host ('SUMMARY: PASS={0} FAIL={1} DEFERRED={2} TOTAL={3} host=PowerShell {4}' -f $pass, $fail, $def, $script:Results.Count, $PSVersionTable.PSVersion)
if ($def -gt 0) { Write-Host 'DEFERRED tests are NOT counted as PASS.' }
try { if ($script:TempRoot -and $script:TempRoot.StartsWith([System.IO.Path]::GetTempPath(), [StringComparison]::OrdinalIgnoreCase)) { Remove-Item -LiteralPath $script:TempRoot -Recurse -Force -ErrorAction SilentlyContinue } } catch { }
if ($fail -gt 0) { exit 1 }
exit 0
