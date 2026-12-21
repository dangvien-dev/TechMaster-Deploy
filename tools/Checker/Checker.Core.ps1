# Checker.Core.ps1 -- Checker v1 core library (Work Item #105)
# Windows PowerShell 5.1. Dot-source only: defines constants and functions, performs no I/O at load.
#
# READ-ONLY BY DESIGN
#   * GitHub access is HTTP GET against https://api.github.com/repos/... only (Assert-ChkReadOnlyRequest).
#   * The only local writes are create-new files inside a unique run directory that is outside the
#     repository. Nothing is ever overwritten, appended, truncated, renamed or deleted.
#   * The token is read from the process environment only and is never printed or serialized.
#
# Result vocabulary follows ADR-001 sections 4-6 (check_result, policy_status, severity).

$script:ChkSchemaVersion = '1.0'
$script:ChkRuleIds = @('VAL-01', 'VAL-02', 'VAL-03', 'VAL-04', 'VAL-05', 'VAL-06')
$script:ChkApiHost = 'api.github.com'
$script:ChkTokenVariable = 'TECHMASTER_DEPLOY_GITHUB_TOKEN'
$script:ChkHandoffPath = '_architect/TechMaster-Deploy-Handoff.md'
$script:ChkMaxAttempts = 3
$script:ChkMaxBackoffSeconds = 10
$script:ChkMaxRetryAfterSeconds = 30
$script:ChkMaxPages = 30
$script:ChkMaxCommentsScanned = 500
$script:ChkMaxNextReferences = 10

# ------------------------------------------------------------------ small helpers
function Get-ChkProp {
    param($Object, [string]$Name)
    if ($null -eq $Object) { return $null }
    if ($Object -is [System.Collections.IDictionary]) {
        if ($Object.Contains($Name)) { return $Object[$Name] }
        return $null
    }
    $p = $Object.PSObject.Properties[$Name]
    if ($null -eq $p) { return $null }
    return $p.Value
}

function ConvertTo-ChkArray {
    # Emits the items one by one (null-safe); callers wrap the call in @() to get an array.
    param($Value)
    if ($null -eq $Value) { return }
    foreach ($v in @($Value)) { if ($null -ne $v) { $v } }
}

function Test-ChkBlank { param($Value) return ($null -eq $Value -or ([string]$Value).Trim().Length -eq 0) }

function Test-ChkSha {
    param([string]$Value)
    if ([string]::IsNullOrEmpty($Value)) { return $false }
    return ($Value -cmatch '^[0-9a-f]{40}$')
}

function Format-ChkDate {
    param($Value)
    if ($null -eq $Value) { return $null }
    if ($Value -is [datetime]) {
        return $Value.ToUniversalTime().ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [System.Globalization.CultureInfo]::InvariantCulture)
    }
    return [string]$Value
}

function Get-ChkTimestamp {
    param([scriptblock]$Clock)
    $dt = & $Clock
    return (Format-ChkDate ([datetime]$dt))
}

function Get-ChkSha256Hex {
    param([byte[]]$Bytes)
    $h = [System.Security.Cryptography.SHA256]::Create()
    try { $d = $h.ComputeHash($Bytes) } finally { $h.Dispose() }
    return (($d | ForEach-Object { $_.ToString('x2') }) -join '')
}

function Get-ChkBodyHash {
    param([string]$Body)
    $n = ([string]$Body).Replace("`r`n", "`n").Replace("`r", "`n")
    return (Get-ChkSha256Hex ([System.Text.Encoding]::UTF8.GetBytes($n)))
}

function Get-ChkAuthorityNotice {
    return 'A PASS result is limited to the evaluated policy scope and does not authorize implementation, Ready transition, merge, governance changes, CI/CD changes or any other action; each requires separate explicit Founder approval.'
}

function Get-ChkExitCode {
    param([string]$PolicyStatus)
    if ($PolicyStatus -ceq 'PASS') { return 0 }
    if ($PolicyStatus -ceq 'CONFLICT') { return 1 }
    if ($PolicyStatus -ceq 'STALE') { return 2 }
    return 3
}

function Protect-ChkText {
    param([string]$Text, [string[]]$Secrets)
    if ([string]::IsNullOrEmpty($Text)) { return $Text }
    $out = $Text
    foreach ($s in @($Secrets)) {
        if (-not [string]::IsNullOrEmpty($s)) { $out = $out.Replace($s, '[REDACTED]') }
    }
    $out = [regex]::Replace($out, '(?i)(authorization\s*[:=]\s*)(bearer|token|basic)?\s*[^\s,;"'']+', '$1[REDACTED]')
    $out = [regex]::Replace($out, '(?i)\b(bearer|token)\s+[A-Za-z0-9_\-\.=]{8,}', '$1 [REDACTED]')
    $out = [regex]::Replace($out, '\b(gh[pousr]_[A-Za-z0-9]{16,}|github_pat_[A-Za-z0-9_]{16,})\b', '[REDACTED]')
    return $out
}

# ------------------------------------------------------------------ findings and aggregation
function Get-ChkSeverity {
    param([string]$CheckResult, [bool]$Mandatory)
    if ($CheckResult -ceq 'PASS' -or $CheckResult -ceq 'NOT_APPLICABLE') { return 'INFO' }
    if ($CheckResult -ceq 'FAIL') { if ($Mandatory) { return 'BLOCKER' } else { return 'WARNING' } }
    if ($Mandatory) { return 'ERROR' }
    return 'WARNING'
}

function New-ChkFinding {
    param(
        [string]$RuleId, [string]$Subject, [string]$Reference, [bool]$Mandatory, [string]$CheckResult,
        [string]$Severity, [string]$ExpectedCondition, [string]$ObservedResult,
        [string]$ExpectedSha, [string]$ObservedSha, [string]$ShaApplicability = 'REQUIRED', [string]$ShaNaReason,
        [bool]$ShaMustMatch = $false, [string]$SourceType, [string]$CheckedAt, [string]$EvidenceUrl, [string]$Reason,
        [bool]$ReviewRequired = $false, [string]$ReviewReason
    )
    $result = $CheckResult
    $reasonOut = $Reason
    if ($result -ceq 'PASS' -or $result -ceq 'NOT_APPLICABLE') {
        $problems = New-Object System.Collections.ArrayList
        foreach ($pair in @(@('reference', $Reference), @('expected_condition', $ExpectedCondition), @('observed_result', $ObservedResult), @('source_type', $SourceType), @('checked_at', $CheckedAt), @('evidence', $EvidenceUrl))) {
            if (Test-ChkBlank $pair[1]) { [void]$problems.Add($pair[0] + ' missing') }
        }
        if ($result -ceq 'NOT_APPLICABLE' -and (Test-ChkBlank $Reason)) { [void]$problems.Add('rule-based reason missing for NOT_APPLICABLE') }
        if ($ShaApplicability -ceq 'REQUIRED') {
            if ($result -ceq 'PASS') {
                if (-not (Test-ChkSha $ExpectedSha)) { [void]$problems.Add('expected exact SHA missing') }
                if (-not (Test-ChkSha $ObservedSha)) { [void]$problems.Add('observed exact SHA missing') }
                if ($ShaMustMatch -and $ExpectedSha -cne $ObservedSha) { [void]$problems.Add('observed SHA differs from expected SHA') }
            }
        }
        elseif ($ShaApplicability -ceq 'NOT_APPLICABLE') {
            if (Test-ChkBlank $ShaNaReason) { [void]$problems.Add('SHA not-applicable reason missing') }
        }
        else { [void]$problems.Add('unknown SHA applicability') }
        if ($problems.Count -gt 0) {
            $reasonOut = ('Result downgraded to UNVERIFIED (fail-closed): ' + ($problems -join '; ') + '. ' + $Reason).Trim()
            $result = 'UNVERIFIED'
        }
    }
    $sev = $Severity
    if (Test-ChkBlank $sev) { $sev = Get-ChkSeverity -CheckResult $result -Mandatory $Mandatory }
    $expSha = $ExpectedSha; if (Test-ChkBlank $expSha) { $expSha = $null }
    $obsSha = $ObservedSha; if (Test-ChkBlank $obsSha) { $obsSha = $null }
    $ref = $Reference; if (Test-ChkBlank $ref) { $ref = $null }
    $resolution = 'NOT_APPLICABLE'
    if ($ReviewRequired) { $resolution = 'PENDING' }
    $review = [ordered]@{ required = $ReviewRequired; owner = $null; reason = $(if ($ReviewRequired) { $ReviewReason } else { $null }); resolution = $resolution }
    return [ordered]@{
        rule_id                    = $RuleId
        subject                    = $Subject
        reference                  = $ref
        mandatory                  = $Mandatory
        check_result               = $result
        severity                   = $sev
        expected_condition         = $ExpectedCondition
        observed_result            = $ObservedResult
        expected_sha               = $expSha
        expected_sha_applicability = $ShaApplicability
        observed_sha               = $obsSha
        observed_sha_applicability = $ShaApplicability
        sha_applicability_reason   = $(if ($ShaApplicability -ceq 'NOT_APPLICABLE') { $ShaNaReason } else { $null })
        source_type                = $SourceType
        checked_at                 = $CheckedAt
        evidence_url               = $EvidenceUrl
        reason                     = $reasonOut
        review                     = $review
    }
}

function Get-ChkPolicyStatus {
    param([object[]]$Findings, [string[]]$MandatoryRules, [string[]]$ScopeIssues, [bool]$EmptySetProven = $false)
    $reasons = New-Object System.Collections.ArrayList
    $all = @($Findings)
    $mand = @($all | Where-Object { $_.mandatory -eq $true })
    # Invalid or unverifiable policy provenance outranks every finding: findings evaluated under an untrusted
    # policy cannot declare CONFLICT, STALE or PASS (Architect review R1). The run is UNVERIFIED.
    $provenance = @($ScopeIssues | Where-Object { -not (Test-ChkBlank $_) })
    if ($provenance.Count -gt 0) {
        [void]$reasons.Add('Policy provenance/scope is not verified; findings are not authoritative.')
        foreach ($s in $provenance) { [void]$reasons.Add('Policy scope issue: ' + $s) }
        return @{ Status = 'UNVERIFIED'; Reasons = $reasons.ToArray() }
    }
    $fails = @($mand | Where-Object { $_.check_result -ceq 'FAIL' })
    if ($fails.Count -gt 0) {
        foreach ($f in $fails) { [void]$reasons.Add('Verified mandatory FAIL: ' + $f.rule_id) }
        return @{ Status = 'CONFLICT'; Reasons = $reasons.ToArray() }
    }
    $unv = $false
    foreach ($f in @($mand | Where-Object { $_.check_result -ceq 'UNVERIFIED' })) { $unv = $true; [void]$reasons.Add('Mandatory UNVERIFIED: ' + $f.rule_id) }
    foreach ($r in @($MandatoryRules)) {
        if (@($all | Where-Object { $_.rule_id -ceq $r }).Count -eq 0) { $unv = $true; [void]$reasons.Add('Mandatory rule not evaluated: ' + $r) }
    }
    foreach ($f in @($mand | Where-Object { $_.review.required -eq $true -and $_.review.resolution -ceq 'PENDING' })) { $unv = $true; [void]$reasons.Add('Semantic review pending: ' + $f.rule_id) }
    foreach ($s in @($ScopeIssues)) { if (-not (Test-ChkBlank $s)) { $unv = $true; [void]$reasons.Add('Policy scope issue: ' + $s) } }
    if (@($MandatoryRules).Count -eq 0 -and -not $EmptySetProven) { $unv = $true; [void]$reasons.Add('Mandatory set is empty and applicability is not proven by evidence') }
    if ($unv) { return @{ Status = 'UNVERIFIED'; Reasons = $reasons.ToArray() } }
    $stale = @($mand | Where-Object { $_.check_result -ceq 'STALE' })
    if ($stale.Count -gt 0) {
        foreach ($f in $stale) { [void]$reasons.Add('Unresolved STALE evidence: ' + $f.rule_id) }
        return @{ Status = 'STALE'; Reasons = $reasons.ToArray() }
    }
    return @{ Status = 'PASS'; Reasons = @('All applicable mandatory conditions verified; no stale evidence or pending review.') }
}

# ------------------------------------------------------------------ allowlist and policy
function Get-ChkAllowlistFromIssueBody {
    param([string]$Body)
    $res = @{ Ok = $false; Paths = @(); Reason = '' }
    if ([string]::IsNullOrWhiteSpace($Body)) { $res.Reason = 'Issue body is empty.'; return $res }
    $inSection = $false; $found = $false
    $paths = New-Object System.Collections.ArrayList
    foreach ($line in ($Body -split "`r?`n")) {
        if ($line -match '^\s{0,3}#{1,6}\s+(.*)$') {
            if ($inSection) { break }
            if ($Matches[1].Trim() -match '(?i)^exact file allowlist\b') { $inSection = $true; $found = $true }
            continue
        }
        if ($inSection -and $line -match '^\s*(?:\d+[.)]|[-*])\s+`?([^`\s]+)`?\s*$') {
            $p = $Matches[1]
            if ($p.StartsWith('/') -or $p.Contains('\') -or $p.Contains(':') -or ($p -split '/') -contains '..' -or ($p -split '/') -contains '.') {
                $res.Reason = 'Allowlist contains an unsafe path: ' + $p
                return $res
            }
            if (-not $paths.Contains($p)) { [void]$paths.Add($p) }
        }
    }
    if (-not $found) { $res.Reason = 'Section "Exact file allowlist" not found in the Issue body.'; return $res }
    if ($paths.Count -eq 0) { $res.Reason = 'No allowlisted paths could be parsed.'; return $res }
    $res.Ok = $true
    $res.Paths = $paths.ToArray()
    return $res
}

function ConvertTo-ChkCanonicalJson {
    # Deterministic JSON: object keys sorted ordinally, no whitespace, non-ASCII and control characters
    # escaped as \uXXXX, numbers in invariant culture, dates as UTC ISO-8601.
    param($Value)
    if ($null -eq $Value) { return 'null' }
    if ($Value -is [bool]) { if ($Value) { return 'true' } else { return 'false' } }
    if ($Value -is [datetime]) { $Value = Format-ChkDate $Value }
    if ($Value -is [string] -or $Value -is [char]) {
        $sb = New-Object System.Text.StringBuilder
        [void]$sb.Append('"')
        foreach ($ch in ([string]$Value).ToCharArray()) {
            $c = [int]$ch
            if ($ch -eq '"') { [void]$sb.Append('\"') }
            elseif ($ch -eq '\') { [void]$sb.Append('\\') }
            elseif ($c -lt 32 -or $c -gt 126) { [void]$sb.Append('\u' + $c.ToString('x4')) }
            else { [void]$sb.Append($ch) }
        }
        [void]$sb.Append('"')
        return $sb.ToString()
    }
    if ($Value -is [System.IConvertible] -and $Value -isnot [string]) {
        return ([System.IConvertible]$Value).ToString([System.Globalization.CultureInfo]::InvariantCulture)
    }
    $names = $null
    if ($Value -is [System.Collections.IDictionary]) { $names = @($Value.Keys | ForEach-Object { [string]$_ }) }
    elseif ($Value -is [System.Management.Automation.PSCustomObject]) { $names = @($Value.PSObject.Properties | ForEach-Object { $_.Name }) }
    if ($null -ne $names) {
        $sorted = [string[]]$names
        [System.Array]::Sort($sorted, [System.StringComparer]::Ordinal)
        $parts = New-Object System.Collections.ArrayList
        foreach ($n in $sorted) {
            # Read the member by direct assignment, never through a function return (e.g. Get-ChkProp): a function
            # return enumerates arrays, which turns a one-element array into a scalar and an empty array into $null.
            if ($Value -is [System.Collections.IDictionary]) { $member = $Value[$n] } else { $member = $Value.PSObject.Properties[$n].Value }
            [void]$parts.Add((ConvertTo-ChkCanonicalJson $n) + ':' + (ConvertTo-ChkCanonicalJson $member))
        }
        return ('{' + ($parts -join ',') + '}')
    }
    if ($Value -is [System.Collections.IEnumerable]) {
        $parts = New-Object System.Collections.ArrayList
        foreach ($v in $Value) { [void]$parts.Add((ConvertTo-ChkCanonicalJson $v)) }
        return ('[' + ($parts -join ',') + ']')
    }
    return (ConvertTo-ChkCanonicalJson ([string]$Value))
}

function Get-ChkPolicyDigest {
    # SHA-256 of the canonical policy content WITHOUT the founder_approval member (the approval comment names this
    # digest, so the digest cannot include the approval reference itself). Returns $null for invalid JSON.
    param([string]$Json, $Policy)
    if ($null -eq $Policy) {
        if ([string]::IsNullOrWhiteSpace($Json)) { return $null }
        try { $Policy = ConvertFrom-Json -InputObject $Json -ErrorAction Stop } catch { return $null }
    }
    if ($Policy -isnot [System.Management.Automation.PSCustomObject]) { return $null }
    $o = [ordered]@{}
    foreach ($pr in $Policy.PSObject.Properties) { if ($pr.Name -cne 'founder_approval') { $o[$pr.Name] = $pr.Value } }
    return (Get-ChkSha256Hex ([System.Text.Encoding]::UTF8.GetBytes((ConvertTo-ChkCanonicalJson $o))))
}

function ConvertTo-ChkUtcText {
    param($Value)
    if ($null -eq $Value) { return $null }
    if ($Value -is [datetime]) { return (Format-ChkDate $Value) }
    $dt = [datetime]::MinValue
    if ([datetime]::TryParse([string]$Value, [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::AdjustToUniversal -bor [System.Globalization.DateTimeStyles]::AssumeUniversal, [ref]$dt)) {
        return (Format-ChkDate ([datetime]::SpecifyKind($dt, [System.DateTimeKind]::Utc)))
    }
    return $null
}

function Get-ChkApprovalBinding {
    # Reads 'label: <64-hex>' lines from an approval comment. Returns @{ Values; Ambiguous } for the label.
    param([string]$Body, [string]$Label)
    $vals = New-Object System.Collections.ArrayList
    foreach ($m in [regex]::Matches($Body, '(?im)^[\s>*`_-]*' + [regex]::Escape($Label) + '[\s`*]*[:=][\s`*]*([0-9a-fA-F]{64})\b')) {
        $v = $m.Groups[1].Value.ToLowerInvariant()
        if (-not $vals.Contains($v)) { [void]$vals.Add($v) }
    }
    return @{ Values = $vals.ToArray(); Ambiguous = ($vals.Count -gt 1) }
}

function Test-ChkApprovalDecision {
    # Decision semantics of a Founder approval comment (fail closed). Approved only when:
    #  - the body has an independent upper-case APPROVED token (not PREAPPROVED, NOT_APPROVED, APPROVED-X, APPROVED?);
    #  - no negated approval anywhere (not [yet] approved, unapproved, disapproved, Vietnamese chua/khong duyet, tu choi, bac bo);
    #  - no upper-case contrary decision token anywhere (REJECTED, DENIED, DECLINED, REVOKED, WITHDRAWN, RESCINDED, VETOED, PENDING);
    #  - no contrary decision word, in any case, on a line that carries the APPROVED marker;
    #  - no revocation anywhere, in any case (revoke/revocation, rescind, retract, no longer approved/valid,
    #    Vietnamese thu hoi / huy (phe) duyet);
    #  - no withdraw/cancel/suspend/reject/deny/decline/void/supersede/override within five words of
    #    "approv..." on the same line (e.g. "the approval above is withdrawn").
    # Other lower-case prose (e.g. "the checker must reject invalid input") is contract text, not the decision.
    param([string]$Body)
    $no = { param([string]$Why) return @{ Approved = $false; Reason = $Why } }
    if ([string]::IsNullOrWhiteSpace($Body)) { return (& $no 'comment body is empty; no APPROVED decision marker.') }
    $ci = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase -bor [System.Text.RegularExpressions.RegexOptions]::CultureInvariant
    $negated = @(
        '\bnot(?:[\W_]+yet)?[\W_]+approv',
        '\b(?:un|dis)-?approv',
        '\b(?:revok\w*|revocation\w*|rescind\w*|retract\w*)',
        '\bno[\W_]+longer[\W_]+(?:approv|valid|in[\W_]+effect)',
        '\bthu\s+hồi\b',
        '\bh(?:ủy|uỷ)\s+(?:bỏ\s+)?(?:quyết\s+định|(?:phê\s+)?duyệt)',
        'APPROVED\s*\?',
        '\b(?:chưa|không)\s+(?:được\s+)?(?:phê\s+)?duyệt',
        'từ\s+chối',
        'bác\s+bỏ')
    foreach ($rx in $negated) {
        $m = [regex]::Match($Body, $rx, $ci)
        if ($m.Success) { return (& $no ('comment contains a negated or questioned decision "' + $m.Value.Trim() + '"; it is not an independent APPROVED decision.')) }
    }
    $contrary = '(?<![\w-])(?:REJECTED|DENIED|DECLINED|REVOKED|WITHDRAWN|RESCINDED|VETOED|PENDING)(?![\w-])'
    $m = [regex]::Match($Body, $contrary)
    if ($m.Success) { return (& $no ('comment carries a contrary decision marker "' + $m.Value + '"; the decision is ambiguous.')) }
    $verb = '(?:withdr\w*|cancel\w*|suspend\w*|reject\w*|deny|denied|declin\w*|void\w*|supersed\w*|overrid\w*|overrul\w*)'
    $near = '[^\S\n]*[^\w\n]+[^\S\n]*'
    $prox = @(('\bapprov\w*(?:' + $near + '\w+){0,5}?' + $near + $verb + '\b'), ('\b' + $verb + '(?:' + $near + '\w+){0,5}?' + $near + 'approv'))
    foreach ($rx in $prox) {
        $m = [regex]::Match($Body, $rx, $ci)
        if ($m.Success) { return (& $no ('comment withdraws or contradicts the approval ("' + $m.Value.Trim() + '"); it is not an independent APPROVED decision.')) }
    }
    $marker = '(?<![\w-])APPROVED(?![\w-])'
    $lines = @(($Body -split '\r?\n') | Where-Object { [regex]::IsMatch($_, $marker) })
    if ($lines.Count -eq 0) { return (& $no 'comment has no independent APPROVED decision marker.') }
    foreach ($l in $lines) {
        $m = [regex]::Match($l, '\b(?:reject(?:ed|s)?|denied|declined|revoked|withdrawn|rescinded|vetoed|pending|conditional(?:ly)?)\b', $ci)
        if ($m.Success) { return (& $no ('the APPROVED decision line also says "' + $m.Value + '"; the decision is ambiguous.')) }
    }
    return @{ Approved = $true; Reason = '' }
}

function Get-ChkNextReferences {
    # Issue/PR references in a handoff NEXT section: full github.com Issue/PR URLs, owner/repo#N and bare #N.
    # Same-repository references (case-insensitive) become numbers to resolve; other repositories are returned
    # as Foreign so the caller can report them instead of dropping them.
    param([string]$Text, [string]$Repository)
    $nums = New-Object System.Collections.ArrayList; $foreign = New-Object System.Collections.ArrayList
    $add = {
        param([string]$Repo, [string]$Num)
        if ($Repo -ieq $Repository) { $n = [int]$Num; if (-not $nums.Contains($n)) { [void]$nums.Add($n) } }
        else { $f = $Repo + '#' + [int]$Num; if (-not $foreign.Contains($f)) { [void]$foreign.Add($f) } }
    }
    $rest = [string]$Text
    $urlRx = '(?i)\bhttps?://(?:www\.)?github\.com/([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+)/(?:issues|pull)/(\d+)(?!\d)'
    foreach ($m in [regex]::Matches($rest, $urlRx)) { & $add $m.Groups[1].Value $m.Groups[2].Value }
    $rest = [regex]::Replace($rest, '(?i)\bhttps?://\S+', ' ')
    $shortRx = '(?<![\w/.-])([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+)#(\d+)(?!\d)'
    foreach ($m in [regex]::Matches($rest, $shortRx)) { & $add $m.Groups[1].Value $m.Groups[2].Value }
    $rest = [regex]::Replace($rest, $shortRx, ' ')
    foreach ($m in [regex]::Matches($rest, '(?<![\w/])#(\d+)(?!\d)')) { & $add $Repository $m.Groups[1].Value }
    return @{ Numbers = $nums.ToArray(); Foreign = $foreign.ToArray() }
}

function ConvertFrom-ChkPolicy {
    param([string]$Json, [string]$Repository, [int]$IssueNumber, [string]$BaselineSha)
    $errors = New-Object System.Collections.ArrayList
    $issues = New-Object System.Collections.ArrayList
    $res = @{ Valid = $false; Errors = $errors; ScopeIssues = $issues; Policy = $null; Sha256 = $null; ContentSha256 = $null }
    if ([string]::IsNullOrWhiteSpace($Json)) { [void]$errors.Add('PolicyScope is empty.'); return $res }
    $res.Sha256 = Get-ChkSha256Hex ([System.Text.Encoding]::UTF8.GetBytes($Json))
    $p = $null
    try { $p = ConvertFrom-Json -InputObject $Json -ErrorAction Stop } catch { [void]$errors.Add('PolicyScope is not valid JSON.'); return $res }
    if ($null -eq $p -or $p -isnot [System.Management.Automation.PSCustomObject]) { [void]$errors.Add('PolicyScope must be a JSON object.'); return $res }
    $res.Policy = $p
    $res.ContentSha256 = Get-ChkPolicyDigest -Policy $p
    $repoValue = Get-ChkProp $p 'repository'
    if ($null -eq $repoValue) { [void]$errors.Add('policy.repository is required.') }
    elseif (([string]$repoValue) -ine $Repository) { [void]$errors.Add('policy.repository does not match -Repository.') }
    if ([string](Get-ChkProp $p 'work_item') -cne [string]$IssueNumber) { [void]$errors.Add('policy.work_item does not match -IssueNumber.') }
    if ([string](Get-ChkProp $p 'baseline_sha') -cne $BaselineSha) { [void]$errors.Add('policy.baseline_sha does not match -ApprovedBaselineSha (the baseline is never inferred).') }
    $valRules = @()
    foreach ($name in 'val_rules', 'mandatory_rules') {
        if ($null -eq $p.PSObject.Properties[$name]) { [void]$errors.Add("policy.$name is required."); continue }
        $v = @($p.PSObject.Properties[$name].Value)
        foreach ($r in $v) {
            if ($script:ChkRuleIds -cnotcontains [string]$r) { [void]$errors.Add("policy.$name contains unsupported rule '$r' (only VAL-01..VAL-06).") }
        }
        if ($name -ceq 'val_rules') {
            $valRules = $v
            if ($v.Count -eq 0) { [void]$errors.Add('policy.val_rules must not be empty.') }
        }
        else {
            foreach ($r in $v) { if ($valRules -cnotcontains [string]$r) { [void]$errors.Add("policy.mandatory_rules contains '$r' which is not in val_rules.") } }
        }
    }
    $app = Get-ChkProp $p 'applicability'
    if ($null -ne $app -and $app -isnot [System.Management.Automation.PSCustomObject]) { [void]$errors.Add('policy.applicability must be an object.') }
    $mc = Get-ChkProp $p 'mandatory_checks'
    if ($null -ne $mc) {
        foreach ($c in @($mc)) {
            if ($c -isnot [System.Management.Automation.PSCustomObject]) { [void]$errors.Add('policy.mandatory_checks entries must be objects.'); continue }
            if (Test-ChkBlank (Get-ChkProp $c 'name')) { [void]$errors.Add('mandatory_checks[].name is required.') }
            if (@('workflow', 'check') -cnotcontains [string](Get-ChkProp $c 'kind')) { [void]$errors.Add("mandatory_checks[].kind must be 'workflow' or 'check'.") }
            if ((Get-ChkProp $c 'mandatory') -isnot [bool]) { [void]$errors.Add('mandatory_checks[].mandatory must be true or false.') }
        }
    }
    $as = Get-ChkProp $p 'allowlist_source'
    if ($null -ne $as -and $null -ne (Get-ChkProp $as 'issue_number') -and [string](Get-ChkProp $as 'issue_number') -cne [string]$IssueNumber) { [void]$errors.Add('policy.allowlist_source.issue_number does not match -IssueNumber.') }
    # Missing or unverifiable provenance is not an input error: it makes the whole run UNVERIFIED.
    if (Test-ChkBlank (Get-ChkProp $p 'policy_source')) { [void]$issues.Add('policy_source is missing.') }
    if (Test-ChkBlank (Get-ChkProp $p 'policy_version')) { [void]$issues.Add('policy_version is missing.') }
    $fa = Get-ChkProp $p 'founder_approval'
    if ($null -eq $fa) { [void]$issues.Add('founder_approval evidence is missing.') }
    else {
        foreach ($k in 'decision_id', 'approver', 'approved_at', 'reference') {
            if (Test-ChkBlank (Get-ChkProp $fa $k)) { [void]$issues.Add("founder_approval.$k is missing.") }
        }
        $at = Get-ChkProp $fa 'approved_at'
        if (-not (Test-ChkBlank $at) -and -not ($at -is [datetime])) {
            $dt = [datetime]::MinValue
            if (-not [datetime]::TryParse([string]$at, [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::RoundtripKind, [ref]$dt)) { [void]$issues.Add('founder_approval.approved_at is not a valid timestamp.') }
        }
    }
    $res.Valid = ($errors.Count -eq 0)
    return $res
}

# ------------------------------------------------------------------ HTTP (read-only GitHub REST)
function Assert-ChkReadOnlyRequest {
    param([string]$Method, [string]$Uri)
    if ($Method -cne 'GET') { throw ('Read-only violation: HTTP method [' + $Method + '] is not permitted.') }
    $u = $null
    if (-not [System.Uri]::TryCreate($Uri, [System.UriKind]::Absolute, [ref]$u)) { throw 'Read-only violation: request URI is not absolute.' }
    if ($u.Scheme -cne 'https' -or $u.Host -cne $script:ChkApiHost -or $u.Port -ne 443 -or -not [string]::IsNullOrEmpty($u.UserInfo)) {
        throw 'Read-only violation: only https://api.github.com is permitted.'
    }
    if ($u.AbsolutePath -notmatch '^/repos/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+(/|$)') { throw 'Read-only violation: only /repos/{owner}/{repo}/... endpoints are permitted.' }
}

function Invoke-ChkHttpTransport {
    param([string]$Method, [string]$Uri, [hashtable]$Headers)
    [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor [System.Net.SecurityProtocolType]::Tls12
    $response = $null
    try {
        $req = [System.Net.HttpWebRequest][System.Net.WebRequest]::Create($Uri)
        $req.Method = $Method
        $req.Timeout = 30000
        $req.ReadWriteTimeout = 30000
        $req.AllowAutoRedirect = $false
        foreach ($k in @($Headers.Keys)) {
            if ($k -ceq 'Accept') { $req.Accept = [string]$Headers[$k] }
            elseif ($k -ceq 'User-Agent') { $req.UserAgent = [string]$Headers[$k] }
            else { $req.Headers.Add([string]$k, [string]$Headers[$k]) }
        }
        try { $response = $req.GetResponse() }
        catch [System.Net.WebException] {
            $we = $_.Exception
            if ($null -eq $we.Response) {
                return [pscustomobject]@{ StatusCode = 0; Headers = @{}; Body = ''; TransientError = $true; Error = $we.Status.ToString() }
            }
            $response = $we.Response
        }
        $hdr = @{}
        foreach ($k in $response.Headers.AllKeys) { $hdr[$k.ToLowerInvariant()] = [string]$response.Headers[$k] }
        $reader = New-Object System.IO.StreamReader($response.GetResponseStream(), [System.Text.Encoding]::UTF8)
        try { $text = $reader.ReadToEnd() } finally { $reader.Dispose() }
        return [pscustomobject]@{ StatusCode = [int]$response.StatusCode; Headers = $hdr; Body = $text; TransientError = $false; Error = $null }
    }
    finally { if ($null -ne $response) { $response.Dispose() } }
}

function New-ChkContext {
    param([string]$Token, [scriptblock]$Transport, [scriptblock]$Delay, [scriptblock]$Clock)
    if (-not $Transport) { $Transport = ${function:Invoke-ChkHttpTransport} }
    if (-not $Delay) { $Delay = { param($Seconds) Start-Sleep -Seconds $Seconds } }
    if (-not $Clock) { $Clock = { [datetime]::UtcNow } }
    return @{
        Token = $Token; Transport = $Transport; Delay = $Delay; Clock = $Clock
        Evidence = (New-Object System.Collections.ArrayList); Secrets = @($Token); RepoAccessible = $null
    }
}

function Get-ChkHeader {
    param($Headers, [string]$Name)
    if ($null -eq $Headers) { return $null }
    foreach ($k in @($Headers.Keys)) { if ([string]$k -ieq $Name) { return [string]$Headers[$k] } }
    return $null
}

function Get-ChkRetryAfter {
    param($Headers)
    $v = Get-ChkHeader $Headers 'retry-after'
    $n = 0
    if ($null -ne $v -and [int]::TryParse($v.Trim(), [ref]$n) -and $n -ge 0) { return $n }
    return $null
}

function Invoke-ChkApi {
    param([string]$Path, $Context)
    $uri = 'https://' + $script:ChkApiHost + $Path
    Assert-ChkReadOnlyRequest -Method 'GET' -Uri $uri
    if (Test-ChkBlank $Context.Token) {
        return [pscustomobject]@{ Ok = $false; StatusCode = 0; Kind = 'NoToken'; Json = $null; Url = $uri; Attempts = 0; Headers = @{}; Error = ('GitHub token is not set in ' + $script:ChkTokenVariable + '.') }
    }
    $headers = @{
        'Accept'               = 'application/vnd.github+json'
        'X-GitHub-Api-Version' = '2022-11-28'
        'User-Agent'           = 'TechMaster-Deploy-Checker/1.0'
        'Authorization'        = ('Bearer ' + $Context.Token)
    }
    $attempt = 0; $resp = $null; $err = $null; $retry = $false
    while ($attempt -lt $script:ChkMaxAttempts) {
        $attempt++
        $resp = $null; $err = $null; $retry = $false; $wait = 0
        try { $resp = & $Context.Transport 'GET' $uri $headers }
        catch { $err = Protect-ChkText -Text $_.Exception.Message -Secrets $Context.Secrets }
        if ($null -eq $resp) { $retry = $true }
        else {
            $code = [int]$resp.StatusCode
            if ($resp.TransientError -eq $true -or $code -eq 0) { $retry = $true; $err = Protect-ChkText -Text ([string]$resp.Error) -Secrets $Context.Secrets }
            elseif ($code -eq 429) {
                $retry = $true
                $ra = Get-ChkRetryAfter $resp.Headers
                if ($null -ne $ra) { $wait = [Math]::Min([int]$ra, $script:ChkMaxRetryAfterSeconds) }
            }
            elseif ($code -ge 500 -and $code -le 599) { $retry = $true }
        }
        if ($retry -and $attempt -lt $script:ChkMaxAttempts) {
            if ($wait -le 0) { $wait = [Math]::Min([int][Math]::Pow(2, $attempt - 1), $script:ChkMaxBackoffSeconds) }
            & $Context.Delay $wait
            continue
        }
        break
    }
    $status = 0; $kind = 'Transient'; $json = $null; $ok = $false; $hdrOut = @{}
    if ($null -ne $resp) { $status = [int]$resp.StatusCode; $hdrOut = $resp.Headers }
    if (-not $retry -and $null -ne $resp) {
        if ($status -ge 200 -and $status -le 299) {
            $kind = 'Ok'; $ok = $true
            if (-not [string]::IsNullOrWhiteSpace([string]$resp.Body)) {
                try { $json = ConvertFrom-Json -InputObject ([string]$resp.Body) -ErrorAction Stop }
                catch { $kind = 'InvalidResponse'; $ok = $false; $err = 'Response body is not valid JSON.' }
            }
        }
        elseif ($status -eq 404) { $kind = 'NotFound' }
        elseif ($status -eq 401) { $kind = 'Unauthorized' }
        elseif ($status -eq 403) { $kind = 'Forbidden' }
        else { $kind = 'Permanent' }
    }
    if (-not $ok -and -not $err -and $null -ne $resp) { $err = 'HTTP ' + $status }
    [void]$Context.Evidence.Add([ordered]@{ method = 'GET'; url = $uri; status = $status; attempts = $attempt; kind = $kind })
    return [pscustomobject]@{ Ok = $ok; StatusCode = $status; Kind = $kind; Json = $json; Url = $uri; Attempts = $attempt; Headers = $hdrOut; Error = $err }
}

# ------------------------------------------------------------------ output isolation (Windows only)
function Initialize-ChkNative {
    if ('ChkNative' -as [type]) { return }
    $src = @"
using System;
using System.Text;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class ChkNative {
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern SafeFileHandle CreateFileW(string lpFileName, uint dwDesiredAccess, uint dwShareMode, IntPtr lpSecurityAttributes, uint dwCreationDisposition, uint dwFlagsAndAttributes, IntPtr hTemplateFile);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern uint GetFinalPathNameByHandleW(SafeFileHandle hFile, StringBuilder lpszFilePath, uint cchFilePath, uint dwFlags);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern bool CreateDirectoryW(string lpPathName, IntPtr lpSecurityAttributes);
    public static string FinalPath(string path) {
        using (SafeFileHandle h = CreateFileW(path, 0, 7, IntPtr.Zero, 3, 0x02000000, IntPtr.Zero)) {
            if (h.IsInvalid) { throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error()); }
            StringBuilder sb = new StringBuilder(1024);
            uint n = GetFinalPathNameByHandleW(h, sb, (uint)sb.Capacity, 0);
            if (n > (uint)sb.Capacity) { sb = new StringBuilder((int)n + 1); n = GetFinalPathNameByHandleW(h, sb, (uint)sb.Capacity, 0); }
            if (n == 0) { throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error()); }
            string r = sb.ToString();
            if (r.StartsWith("\\\\?\\UNC\\")) { r = "\\\\" + r.Substring(8); }
            else if (r.StartsWith("\\\\?\\")) { r = r.Substring(4); }
            return r;
        }
    }
    public static int CreateDir(string path) {
        if (CreateDirectoryW(path, IntPtr.Zero)) { return 0; }
        return Marshal.GetLastWin32Error();
    }
}
"@
    Add-Type -TypeDefinition $src -ErrorAction Stop
}

function Resolve-ChkCanonicalPath {
    # Canonical path with junction/symlink targets resolved for the deepest existing ancestor.
    param([string]$Path)
    Initialize-ChkNative
    $full = [System.IO.Path]::GetFullPath($Path)
    if ($full.Length -gt 3) { $full = $full.TrimEnd('\') }
    $existing = $full
    $rest = New-Object System.Collections.ArrayList
    while (-not [System.IO.Directory]::Exists($existing)) {
        $parent = [System.IO.Path]::GetDirectoryName($existing)
        if ([string]::IsNullOrEmpty($parent)) { throw ('No existing ancestor directory for path: ' + $Path) }
        [void]$rest.Insert(0, [System.IO.Path]::GetFileName($existing))
        $existing = $parent
    }
    $final = [ChkNative]::FinalPath($existing)
    foreach ($seg in $rest) { $final = [System.IO.Path]::Combine($final, [string]$seg) }
    return $final
}

function Test-ChkPathInside {
    param([string]$Path, [string]$Root)
    $p = $Path.TrimEnd('\') + '\'
    $r = $Root.TrimEnd('\') + '\'
    return $p.StartsWith($r, [System.StringComparison]::OrdinalIgnoreCase)
}

function Get-ChkDefaultOutputRoot {
    $base = [Environment]::GetFolderPath('LocalApplicationData')
    if ([string]::IsNullOrWhiteSpace($base)) { throw 'LOCALAPPDATA is not available; pass -OutputRoot explicitly.' }
    return [System.IO.Path]::Combine($base, 'TechMaster-Deploy', 'Checker', 'Runs')
}

function Get-ChkRepositoryRoots {
    param([string[]]$Start)
    $roots = New-Object System.Collections.ArrayList
    foreach ($s in @($Start)) {
        if ([string]::IsNullOrWhiteSpace($s)) { continue }
        $dir = [System.IO.Path]::GetFullPath($s)
        while (-not [string]::IsNullOrEmpty($dir)) {
            if (Test-Path -LiteralPath (Join-Path $dir '.git')) {
                if (-not $roots.Contains($dir)) { [void]$roots.Add($dir) }
                break
            }
            $dir = [System.IO.Path]::GetDirectoryName($dir)
        }
    }
    return , $roots.ToArray()
}

function Resolve-ChkOutputRoot {
    param([string]$OutputRoot, [string[]]$RepositoryRoots)
    if ([string]::IsNullOrWhiteSpace($OutputRoot)) { $OutputRoot = Get-ChkDefaultOutputRoot }
    $canon = Resolve-ChkCanonicalPath $OutputRoot
    foreach ($r in @($RepositoryRoots)) {
        if ([string]::IsNullOrWhiteSpace($r)) { continue }
        $rc = Resolve-ChkCanonicalPath $r
        if (Test-ChkPathInside -Path $canon -Root $rc) { throw 'Output path is inside (or resolves into) the repository working tree; refusing to write there.' }
    }
    return $canon
}

function New-ChkRunDirectory {
    param([string]$OutputRoot, [string]$RunName, [string[]]$RepositoryRoots)
    Initialize-ChkNative
    if ($RunName -notmatch '^[A-Za-z0-9._-]+$') { throw 'Invalid run directory name.' }
    $root = Resolve-ChkOutputRoot -OutputRoot $OutputRoot -RepositoryRoots $RepositoryRoots
    $missing = New-Object System.Collections.ArrayList
    $cur = $root
    while (-not [System.IO.Directory]::Exists($cur)) {
        [void]$missing.Insert(0, $cur)
        $cur = [System.IO.Path]::GetDirectoryName($cur)
        if ([string]::IsNullOrEmpty($cur)) { throw 'Output root has no existing ancestor.' }
    }
    foreach ($m in $missing) {
        $rc = [ChkNative]::CreateDir($m)
        if ($rc -ne 0 -and $rc -ne 183) { throw (New-Object System.ComponentModel.Win32Exception($rc)).Message }
    }
    $dir = [System.IO.Path]::Combine($root, $RunName)
    $rc = [ChkNative]::CreateDir($dir)
    if ($rc -eq 183 -or $rc -eq 80) { throw ('Run directory already exists (collision); refusing to reuse it: ' + $dir) }
    if ($rc -ne 0) { throw (New-Object System.ComponentModel.Win32Exception($rc)).Message }
    $final = Resolve-ChkCanonicalPath $dir
    foreach ($r in @($RepositoryRoots)) {
        if ([string]::IsNullOrWhiteSpace($r)) { continue }
        if (Test-ChkPathInside -Path $final -Root (Resolve-ChkCanonicalPath $r)) { throw ('Created run directory resolves inside the repository; it was left in place, not deleted: ' + $final) }
    }
    return $final
}

function Write-ChkNewFile {
    # CreateNew + FileShare.None: throws if the file already exists; never truncates or overwrites.
    param([string]$Path, [byte[]]$Bytes)
    $fs = $null
    try {
        $fs = New-Object System.IO.FileStream($Path, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
        $fs.Write($Bytes, 0, $Bytes.Length)
        $fs.Flush()
    }
    finally { if ($null -ne $fs) { $fs.Dispose() } }
}

# ------------------------------------------------------------------ rule plumbing
function Get-ChkRepoPath {
    param($Run, [string]$Suffix)
    return ('/repos/' + $Run.Repository + $Suffix)
}

function Get-ChkApiReason {
    param($Api)
    $text = ('GET ' + $Api.Url + ' -> ' + $Api.Kind)
    if ($Api.StatusCode) { $text += ' (HTTP ' + $Api.StatusCode + ', ' + $Api.Attempts + ' attempt(s))' }
    if ($Api.Error) { $text += ': ' + $Api.Error }
    return $text
}

function Get-ChkFailureResult {
    param($Run, $Api)
    if ($Api.Kind -ceq 'NotFound' -and $Run.Ctx.RepoAccessible -eq $true) { return 'FAIL' }
    return 'UNVERIFIED'
}

function Add-ChkFinding {
    param($Run, [hashtable]$Spec)
    $rule = [string]$Spec['RuleId']
    if (-not $Spec.ContainsKey('Mandatory')) { $Spec['Mandatory'] = ($Run.MandatoryRules -ccontains $rule) }
    if (-not $Spec.ContainsKey('SourceType')) { $Spec['SourceType'] = 'github-rest' }
    $Spec['CheckedAt'] = Get-ChkTimestamp $Run.Ctx.Clock
    $f = New-ChkFinding @Spec
    [void]$Run.Findings.Add($f)
    return $f
}

function Get-ChkCached {
    param($Run, [string]$Key, [scriptblock]$Factory)
    if ($Run.Cache.ContainsKey($Key)) { return $Run.Cache[$Key] }
    $v = & $Factory
    $Run.Cache[$Key] = $v
    return $v
}

function Get-ChkRepoProbe {
    param($Run)
    return (Get-ChkCached $Run 'probe' {
            $api = Invoke-ChkApi -Path (Get-ChkRepoPath $Run '') -Context $Run.Ctx
            $Run.Ctx.RepoAccessible = [bool]$api.Ok
            if ($api.Ok) {
                $sc = Get-ChkHeader $api.Headers 'x-oauth-scopes'
                if (-not [string]::IsNullOrWhiteSpace($sc)) {
                    $bad = @($sc -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -and ($_ -notlike 'read:*') })
                    if ($bad.Count -gt 0) { [void]$Run.ScopeIssues.Add('Token is not least-privilege: classic token with non read-only scopes detected; a fine-grained read-only token is required.') }
                }
            }
            $api
        })
}

function Get-ChkMainHead {
    param($Run)
    return (Get-ChkCached $Run 'main' {
            $api = Invoke-ChkApi -Path (Get-ChkRepoPath $Run '/git/ref/heads/main') -Context $Run.Ctx
            $sha = $null
            if ($api.Ok) { $sha = [string](Get-ChkProp (Get-ChkProp $api.Json 'object') 'sha') }
            @{ Ok = ($api.Ok -and (Test-ChkSha $sha)); Sha = $sha; Api = $api }
        })
}

function Get-ChkIssue {
    param($Run, [int]$Number)
    return (Get-ChkCached $Run ('issue:' + $Number) { Invoke-ChkApi -Path (Get-ChkRepoPath $Run ('/issues/' + $Number)) -Context $Run.Ctx })
}

function Get-ChkPull {
    param($Run, [switch]$Fresh)
    if ($Fresh) { return (Invoke-ChkApi -Path (Get-ChkRepoPath $Run ('/pulls/' + $Run.PrNumber)) -Context $Run.Ctx) }
    return (Get-ChkCached $Run 'pull' { Invoke-ChkApi -Path (Get-ChkRepoPath $Run ('/pulls/' + $Run.PrNumber)) -Context $Run.Ctx })
}

function Get-ChkPullFiles {
    param($Run)
    return (Get-ChkCached $Run 'pullfiles' {
            $files = New-Object System.Collections.ArrayList
            $res = @{ Ok = $true; Files = $null; Reason = $null }
            $page = 1
            while ($true) {
                if ($page -gt $script:ChkMaxPages) { $res.Ok = $false; $res.Reason = 'Pull request has more files than the supported page limit.'; break }
                $api = Invoke-ChkApi -Path (Get-ChkRepoPath $Run ('/pulls/' + $Run.PrNumber + '/files?per_page=100&page=' + $page)) -Context $Run.Ctx
                if (-not $api.Ok) { $res.Ok = $false; $res.Reason = Get-ChkApiReason $api; break }
                $items = @(ConvertTo-ChkArray $api.Json)
                foreach ($i in $items) { [void]$files.Add($i) }
                if ($items.Count -lt 100) { break }
                $page++
            }
            $res.Files = $files.ToArray()
            $res
        })
}

function Get-ChkAllowlist {
    # VAL-03 allowlist source: the Founder-approved Issue/work item (never hardcoded). The Issue body version is
    # pinned by policy.allowlist_source.body_sha256; Status is VERIFIED | MISSING | UNAVAILABLE | MISMATCH.
    param($Run)
    return (Get-ChkCached $Run 'allowlist' {
            $res = @{ Ok = $false; Paths = @(); Reason = ''; BodyHash = $null; Status = 'MISSING'; ExpectedHash = $null; IssueNumber = $null }
            $src = Get-ChkProp $Run.Policy 'allowlist_source'
            $expected = ([string](Get-ChkProp $src 'body_sha256')).ToLowerInvariant()
            $res.ExpectedHash = $(if (Test-ChkBlank $expected) { $null } else { $expected })
            $res.IssueNumber = Get-ChkProp $src 'issue_number'
            if ($null -eq $src -or [string](Get-ChkProp $src 'type') -cne 'issue' -or $expected -cnotmatch '^[0-9a-f]{64}$' -or [string](Get-ChkProp $src 'issue_number') -cne [string]$Run.IssueNumber) {
                $res.Reason = 'policy.allowlist_source (type=issue, issue_number equal to the work item, 64-hex body_sha256) is missing or invalid; allowlist provenance/version cannot be verified.'
                return $res
            }
            $api = Get-ChkIssue -Run $Run -Number $Run.IssueNumber
            if (-not $api.Ok) { $res.Status = 'UNAVAILABLE'; $res.Reason = 'Allowlist source unavailable: ' + (Get-ChkApiReason $api); return $res }
            $body = [string](Get-ChkProp $api.Json 'body')
            $res.BodyHash = Get-ChkBodyHash $body
            if ($res.BodyHash -cne $expected) {
                $res.Status = 'MISMATCH'
                $res.Reason = 'Issue body changed since the approved version (body SHA-256 mismatch); allowlist version cannot be verified.'
                return $res
            }
            $approved = $null
            if ($Run.Provenance['approval']['verified'] -eq $true) { $approved = $Run.Provenance['approval']['approved_issue_body_sha256'] }
            if ($approved -cne $expected) {
                $res.Status = 'NOT_APPROVED'
                $res.Reason = 'No verified Founder approval binds issue_body_sha256 ' + $expected + ' (approval binds: ' + $approved + '); a body hash match alone is not approval.'
                return $res
            }
            $res.Status = 'VERIFIED'
            $parsed = Get-ChkAllowlistFromIssueBody $body
            if (-not $parsed.Ok) { $res.Reason = $parsed.Reason; return $res }
            $res.Ok = $true; $res.Paths = $parsed.Paths
            $res
        })
}

function Test-ChkAllowlistProvenance {
    # Always verifies the pinned Issue body version, even when no VAL rule needs the allowlist.
    param($Run)
    $a = Get-ChkAllowlist $Run
    $Run.Provenance['allowlist_source'] = [ordered]@{ issue_number = $a.IssueNumber; expected_body_sha256 = $a.ExpectedHash; observed_body_sha256 = $a.BodyHash; status = $a.Status }
    if ($a.Status -cne 'VERIFIED') { [void]$Run.ScopeIssues.Add('allowlist source (' + $a.Status + '): ' + $a.Reason) }
}

function Get-ChkCompare {
    param($Run, [string]$Base, [string]$Head)
    return (Get-ChkCached $Run ('compare:' + $Base + ':' + $Head) {
            $api = Invoke-ChkApi -Path (Get-ChkRepoPath $Run ('/compare/' + $Base + '...' + $Head)) -Context $Run.Ctx
            $res = @{ Ok = $false; Status = $null; Paths = @(); Reason = $null; Api = $api }
            if (-not $api.Ok) { $res.Reason = Get-ChkApiReason $api; return $res }
            $files = @(ConvertTo-ChkArray (Get-ChkProp $api.Json 'files'))
            if ($files.Count -ge 300) { $res.Reason = 'Compare result is at the 300-file API limit; changed paths cannot be fully verified.'; return $res }
            $paths = New-Object System.Collections.ArrayList
            foreach ($f in $files) {
                [void]$paths.Add([string](Get-ChkProp $f 'filename'))
                $prev = Get-ChkProp $f 'previous_filename'
                if (-not (Test-ChkBlank $prev)) { [void]$paths.Add([string]$prev) }
            }
            $res.Ok = $true; $res.Status = [string](Get-ChkProp $api.Json 'status'); $res.Paths = $paths.ToArray()
            $res
        })
}

function Get-ChkHandoff {
    param($Run, [string]$Sha)
    return (Get-ChkCached $Run ('handoff:' + $Sha) {
            $api = Invoke-ChkApi -Path (Get-ChkRepoPath $Run ('/contents/' + $script:ChkHandoffPath + '?ref=' + $Sha)) -Context $Run.Ctx
            $res = @{ Ok = $false; Missing = $false; Text = $null; Url = ('https://github.com/' + $Run.Repository + '/blob/' + $Sha + '/' + $script:ChkHandoffPath); Reason = $null }
            if (-not $api.Ok) {
                $res.Missing = ($api.Kind -ceq 'NotFound' -and $Run.Ctx.RepoAccessible -eq $true)
                $res.Reason = Get-ChkApiReason $api
                return $res
            }
            try {
                $raw = ([string](Get-ChkProp $api.Json 'content')) -replace '\s', ''
                $text = [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($raw))
                $res.Text = $text.TrimStart([char]0xFEFF)
                $res.Ok = $true
            }
            catch { $res.Reason = 'Handoff content could not be decoded.' }
            $res
        })
}

function Get-ChkHandoffSections {
    param([string]$Text)
    $sections = [ordered]@{}
    $name = '(preamble)'; $buf = New-Object System.Collections.ArrayList
    foreach ($line in ($Text -split "`r?`n")) {
        if ($line -match '^##\s+(.+?)\s*$') {
            $sections[$name] = ($buf -join "`n")
            $name = $Matches[1]; $buf = New-Object System.Collections.ArrayList
        }
        else { [void]$buf.Add($line) }
    }
    $sections[$name] = ($buf -join "`n")
    return $sections
}

function Get-ChkNextSection {
    param([string]$Text)
    $s = Get-ChkHandoffSections $Text
    foreach ($k in @($s.Keys)) { if ($k -match '(?i)^NEXT\b') { return [string]$s[$k] } }
    return $null
}

function Get-ChkSectionChanges {
    param([string]$BaseText, [string]$HeadText)
    $a = Get-ChkHandoffSections $BaseText; $b = Get-ChkHandoffSections $HeadText
    $changed = New-Object System.Collections.ArrayList
    foreach ($k in @($a.Keys) + @($b.Keys) | Select-Object -Unique) {
        $ha = $null; $hb = $null
        if ($a.Contains($k)) { $ha = Get-ChkBodyHash ([string]$a[$k]) }
        if ($b.Contains($k)) { $hb = Get-ChkBodyHash ([string]$b[$k]) }
        if ($ha -cne $hb) { [void]$changed.Add([string]$k) }
    }
    return , $changed.ToArray()
}

function Get-ChkCommitUrl {
    param($Run, [string]$Sha)
    return ('https://github.com/' + $Run.Repository + '/commit/' + $Sha)
}

# ------------------------------------------------------------------ approval lifecycle (Issue #107)
$script:ChkProtocolMarker = '(?im)^[ \t>*_+#-]*(?:techmaster-approval-protocol[ \t]*:|end-approval-protocol\b|event[ \t]*:[ \t*_`]*(?:APPROVE|REVOKE|SUPERSEDE)\b|(?:target_comment_id|target_decision_id|replacement_decision_id)[ \t]*:)'

function Get-ChkProtocolScan {
    # Parses one comment body. Returns @{ Block; Problems }. Text inside fenced/indented code, blockquotes,
    # inline code and HTML comment/pre/code is never read as a marker. Anything uncertain is a problem (fail closed).
    param([string]$Body)
    $problems = New-Object System.Collections.ArrayList
    $kept = New-Object System.Collections.ArrayList
    $hidden = New-Object System.Collections.ArrayList
    $fence = $null; $fenceIndent = 0; $htmlEnd = $null; $quoted = $false
    foreach ($raw in (([string]$Body).TrimStart([char]0xFEFF) -split '\r\n|\n|\r')) {
        $line = $raw
        if ($null -ne $fence) {
            if ($line -match ('^ {0,' + $fenceIndent + '}' + $fence + '+[ \t]*$')) { $fence = $null; $hidden.Clear() } else { [void]$hidden.Add($line) }
            [void]$kept.Add(''); continue
        }
        if ($null -ne $htmlEnd) {
            $at = $line.IndexOf($htmlEnd, [System.StringComparison]::OrdinalIgnoreCase)
            if ($at -lt 0) { [void]$hidden.Add($line); [void]$kept.Add(''); continue }
            $line = $line.Substring($at + $htmlEnd.Length); $htmlEnd = $null; $hidden.Clear()
        }
        if ($line -match '^[ \t]*$') { $quoted = $false; [void]$kept.Add(''); continue }
        $m = [regex]::Match($line, '^( {0,3}(?:(?:[-+*]|\d{1,9}[.)])[ \t]+)?)(?:(`{3,})[^`]*$|(~{3,}))')
        if ($m.Success) { $fence = $m.Groups[2].Value + $m.Groups[3].Value; $fenceIndent = $m.Groups[1].Length + 3; $quoted = $false; $hidden.Clear(); [void]$kept.Add(''); continue }
        if ($line -match '^(?: {4}| {0,3}\t)') { [void]$kept.Add(''); continue }
        if ($line -match '^ {0,3}>') { $quoted = $true; [void]$kept.Add(''); continue }
        if ($quoted) {
            # A line right after a quote is a lazy continuation of it; a marker there is uncertain.
            if ($line -match $script:ChkProtocolMarker) { [void]$problems.Add('protocol marker directly after a quoted line') }
            [void]$kept.Add(''); continue
        }
        $line = [regex]::Replace($line, '(?i)<!--.*?-->|<(pre|code)\b[^>]*>.*?</\1>', ' ')
        $open = [regex]::Match($line, '(?i)<!--|<(pre|code)\b[^>]*>')
        if ($open.Success) {
            if ($open.Value -ceq '<!--') { $htmlEnd = '-->' } else { $htmlEnd = '</' + $open.Groups[1].Value + '>' }
            $hidden.Clear(); [void]$hidden.Add($line.Substring($open.Index + $open.Length))
            $line = $line.Substring(0, $open.Index)
        }
        [void]$kept.Add($line)
    }
    if (($null -ne $fence -or $null -ne $htmlEnd) -and (($hidden -join "`n") -match $script:ChkProtocolMarker)) {
        [void]$problems.Add('protocol marker inside an unclosed code fence or HTML block')
    }
    $text = $kept -join "`n"
    $span = '(?<!`)(`+)(?!`)((?:(?!\n[ \t]*\n)[\s\S])*?)(?<!`)\1(?!`)'
    foreach ($m in [regex]::Matches($text, $span)) {
        if ($m.Value.Contains("`n") -and $m.Groups[2].Value -match $script:ChkProtocolMarker) { [void]$problems.Add('protocol marker inside a multi-line inline code span') }
    }
    $text = [regex]::Replace($text, $span, ' ')

    $block = $null; $current = $null; $count = 0
    foreach ($line in ($text -split "`n")) {
        if ($null -ne $current) {
            if ($line -cmatch '^ {0,3}end-approval-protocol[ \t]*$') { $block = $current; $current = $null; continue }
            $m = [regex]::Match($line, '^ {0,3}(event|target_comment_id|target_decision_id|replacement_decision_id):[ \t]*(\S(?:.*\S)?)[ \t]*$')
            if (-not $m.Success -or $current.ContainsKey($m.Groups[1].Value)) { [void]$problems.Add('malformed line or duplicated key in protocol block') }
            else { $current[$m.Groups[1].Value] = $m.Groups[2].Value }
            continue
        }
        if ($line -cmatch '^ {0,3}techmaster-approval-protocol:[ \t]*v1[ \t]*$') { $current = @{}; $count++; continue }
        if ($line -match $script:ChkProtocolMarker) { [void]$problems.Add('protocol marker outside a valid protocol block') }
    }
    if ($null -ne $current) { [void]$problems.Add('protocol block is not terminated') }
    if ($count -gt 1) { [void]$problems.Add('more than one protocol block') }

    $result = $null
    if ($null -ne $block) {
        $e = [string]$block['event']
        $tc = [string]$block['target_comment_id']; $td = [string]$block['target_decision_id']; $rd = [string]$block['replacement_decision_id']
        $valid = $false
        if ($e -ceq 'APPROVE') { $valid = ($td -and -not $tc -and -not $rd) }
        elseif ($e -ceq 'REVOKE') { $valid = ($tc -cmatch '^[1-9][0-9]{0,18}$' -and -not $rd) }
        elseif ($e -ceq 'SUPERSEDE') { $valid = ($tc -cmatch '^[1-9][0-9]{0,18}$' -and $rd) }
        if (-not $valid) { [void]$problems.Add('protocol block has an invalid event or field set') }
        elseif ($problems.Count -eq 0) { $result = @{ Event = $e; TargetCommentId = $tc; TargetDecisionId = $td; ReplacementDecisionId = $rd } }
    }
    return @{ Block = $result; Problems = @($problems | Select-Object -Unique) }
}

function Get-ChkThreadPass {
    # One full read of the conversation thread. Follows rel="next" only as "there is one more page": the link must
    # point at the same thread, and the request is rebuilt here so the URL is never taken from the response.
    param($Run, [int]$Thread)
    $res = @{ Ok = $false; Truncated = $false; Reason = ''; Pages = 0; Comments = (New-Object System.Collections.ArrayList); Stamps = @{} }
    $base = '/issues/' + $Thread + '/comments'
    $page = 1
    while ($true) {
        $suffix = $base + '?per_page=100'
        if ($page -gt 1) { $suffix += '&page=' + $page }
        $api = Invoke-ChkApi -Path (Get-ChkRepoPath $Run $suffix) -Context $Run.Ctx
        if (-not $api.Ok) { $res.Reason = 'thread page ' + $page + ' unavailable: ' + (Get-ChkApiReason $api); return $res }
        $res.Pages = $page
        foreach ($c in @(ConvertTo-ChkArray $api.Json)) {
            $id = [string](Get-ChkProp $c 'id')
            if ($id -cnotmatch '^[1-9][0-9]{0,18}$') { $res.Reason = 'thread contains an item without a valid comment id'; return $res }
            $stamp = (Format-ChkDate (Get-ChkProp $c 'updated_at')) + '|' + (Get-ChkBodyHash ([string](Get-ChkProp $c 'body')))
            if ($res.Stamps.ContainsKey($id)) {
                if ($res.Stamps[$id] -cne $stamp) { $res.Reason = 'inconsistent read: comment ' + $id + ' appears with different content'; return $res }
                continue
            }
            $res.Stamps[$id] = $stamp
            [void]$res.Comments.Add($c)
        }
        $next = [regex]::Match([string](Get-ChkHeader $api.Headers 'link'), '<([^>]*)>\s*;\s*rel="next"')
        if ($res.Comments.Count -gt $script:ChkMaxCommentsScanned -or ($next.Success -and ($res.Comments.Count -ge $script:ChkMaxCommentsScanned -or $page -ge $script:ChkMaxPages))) {
            $res.Truncated = $true; $res.Reason = 'thread exceeds the scan bound; completeness cannot be established'; return $res
        }
        if (-not $next.Success) { $res.Ok = $true; return $res }
        $u = $null; $sameThread = $false
        if ([System.Uri]::TryCreate($next.Groups[1].Value, [System.UriKind]::Absolute, [ref]$u) -and $u.Scheme -ceq 'https' -and $u.Host -ceq $script:ChkApiHost -and $u.Port -eq 443 -and -not $u.UserInfo) {
            if ($u.AbsolutePath -ceq (Get-ChkRepoPath $Run $base)) { $sameThread = $true }
            elseif ($u.AbsolutePath -cmatch ('^/repositories/([0-9]+)' + [regex]::Escape($base) + '$')) {
                # GitHub writes Link URLs with the numeric repository id; accept only this repository's id.
                $linkRepo = $Matches[1]
                $probe = Get-ChkRepoProbe $Run
                $sameThread = ($probe.Ok -and $linkRepo -ceq [string](Get-ChkProp $probe.Json 'id'))
            }
        }
        $page++
        if (-not $sameThread -or $u.Query -cnotmatch ('[?&]page=' + $page + '(&|$)')) { $res.Reason = 'pagination link does not point to the next page of the same thread'; return $res }
    }
}

function Resolve-ChkApprovalLifecycle {
    # Evaluates the current lifecycle state of an approval that already passed every v1 check.
    # Only NO_VISIBLE_REVOCATION returns $true.
    param($Run, $Comment, [int]$Thread, [string]$DecisionId)
    $out = $Run.Provenance['approval']
    $user = Get-ChkProp $Comment 'user'
    $actorId = [string](Get-ChkProp $user 'id'); $actorType = [string](Get-ChkProp $user 'type')
    $out['actor_id'] = Get-ChkProp $user 'id'; $out['actor_login'] = [string](Get-ChkProp $user 'login'); $out['actor_type'] = $actorType
    $aid = [string](Get-ChkProp $Comment 'id')
    $approvedAt = Format-ChkDate (Get-ChkProp $Comment 'created_at')
    if ($actorId -cnotmatch '^[1-9][0-9]{0,18}$' -or $actorType -cne 'User') {
        [void]$Run.ScopeIssues.Add('founder approval lifecycle UNVERIFIED: the approval author has no verifiable GitHub user account identity.')
        return $false
    }
    $out['account_verified'] = $true
    $doubts = New-Object System.Collections.ArrayList
    $own = Get-ChkProtocolScan -Body ([string](Get-ChkProp $Comment 'body'))
    $legacy = ($null -eq $own.Block -and $own.Problems.Count -eq 0)
    foreach ($p in $own.Problems) { [void]$doubts.Add('approval comment: ' + $p) }
    if ($null -ne $own.Block -and ($own.Block.Event -cne 'APPROVE' -or $own.Block.TargetDecisionId -cne $DecisionId)) {
        [void]$doubts.Add('approval comment protocol block is not an APPROVE of this decision_id')
    }

    $scan = $out['scan']
    $scan['thread_number'] = $Thread
    $scan['started_at'] = Get-ChkTimestamp $Run.Ctx.Clock
    $first = Get-ChkThreadPass -Run $Run -Thread $Thread
    $scan['pages_read'] = $first.Pages; $scan['comments_read'] = $first.Comments.Count; $scan['truncated'] = $first.Truncated
    if (-not $first.Ok) { [void]$doubts.Add($first.Reason) }
    else {
        # REST has no snapshot: read the thread a second time and require the same comments and content.
        $second = Get-ChkThreadPass -Run $Run -Thread $Thread
        $same = ($second.Ok -and $second.Stamps.Count -eq $first.Stamps.Count)
        if ($same) { foreach ($k in @($first.Stamps.Keys)) { if ($second.Stamps[$k] -cne $first.Stamps[$k]) { $same = $false } } }
        if (-not $same) { [void]$doubts.Add('inconsistent read: the thread changed or became unavailable during the scan') }
        $scan['complete'] = $same
        $singleStamp = (Format-ChkDate (Get-ChkProp $Comment 'updated_at')) + '|' + (Get-ChkBodyHash ([string](Get-ChkProp $Comment 'body')))
        if ($first.Stamps[$aid] -cne $singleStamp) { [void]$doubts.Add('the approval comment is not in this thread as referenced') }
    }
    $scan['completed_at'] = Get-ChkTimestamp $Run.Ctx.Clock

    $revokes = New-Object System.Collections.ArrayList
    $supersedes = New-Object System.Collections.ArrayList
    $allSupersedes = New-Object System.Collections.ArrayList
    $approvals = New-Object System.Collections.ArrayList
    $ignored = New-Object System.Collections.ArrayList
    foreach ($c in $first.Comments) {
        $id = [string](Get-ChkProp $c 'id')
        if ($id -ceq $aid) { continue }
        $parsed = Get-ChkProtocolScan -Body ([string](Get-ChkProp $c 'body'))
        $ev = $parsed.Block
        if ($null -eq $ev -and $parsed.Problems.Count -eq 0) { continue }
        $note = { param([string]$Why) [void]$ignored.Add([ordered]@{ comment_id = Get-ChkProp $c 'id'; actor_id = Get-ChkProp (Get-ChkProp $c 'user') 'id'; reason = $Why }) }
        if ([string](Get-ChkProp (Get-ChkProp $c 'user') 'id') -cne $actorId) { & $note 'other account: untrusted'; continue }
        if ($parsed.Problems.Count -gt 0) { [void]$doubts.Add('comment ' + $id + ': ' + ($parsed.Problems -join '; ')); continue }
        $created = Format-ChkDate (Get-ChkProp $c 'created_at')
        $edited = ((Test-ChkBlank $created) -or (Format-ChkDate (Get-ChkProp $c 'updated_at')) -cne $created)
        if ($ev.Event -ceq 'APPROVE') {
            if ($edited -or [string]::CompareOrdinal($created, $approvedAt) -le 0) { & $note 'APPROVE is edited or not later than the approval' }
            else { [void]$approvals.Add(@{ Id = Get-ChkProp $c 'id'; DecisionId = $ev.TargetDecisionId }) }
            continue
        }
        if ($ev.Event -ceq 'SUPERSEDE') { [void]$allSupersedes.Add($ev) }
        $idMatch = ($ev.TargetCommentId -ceq $aid)
        $decisionMatch = ($ev.TargetDecisionId -ceq $DecisionId)
        if (-not $idMatch -and -not $decisionMatch) { & $note 'targets another approval'; continue }
        if (-not $idMatch -or ($ev.TargetDecisionId -and -not $decisionMatch)) { [void]$doubts.Add('comment ' + $id + ': target_comment_id and target_decision_id disagree'); continue }
        if ($edited) { [void]$doubts.Add('comment ' + $id + ': ' + $ev.Event + ' comment was edited'); continue }
        $order = [string]::CompareOrdinal($created, $approvedAt)
        if ($order -lt 0) { & $note 'created before the approval'; continue }
        if ($order -eq 0) { [void]$doubts.Add('comment ' + $id + ': same timestamp as the approval; order cannot be established'); continue }
        if ($ev.Event -ceq 'REVOKE') { [void]$revokes.Add((Get-ChkProp $c 'id')) }
        else { [void]$supersedes.Add(@{ Id = Get-ChkProp $c 'id'; Replacement = $ev.ReplacementDecisionId }) }
    }

    if ($supersedes.Count -gt 0) {
        $names = @($supersedes | ForEach-Object { $_.Replacement } | Select-Object -Unique)
        $found = @($approvals | Where-Object { $names -ccontains $_.DecisionId })
        $cycle = @($allSupersedes | Where-Object { $_.ReplacementDecisionId -ceq $DecisionId -and $found.Count -eq 1 -and $_.TargetCommentId -ceq [string]$found[0].Id })
        if ($names.Count -ne 1 -or $names[0] -ceq $DecisionId -or $found.Count -ne 1 -or $cycle.Count -gt 0) { [void]$doubts.Add('the replacement approval of SUPERSEDE is missing or ambiguous') }
        else { $out['replacement_comment_id'] = $found[0].Id }
    }
    $out['revoked_by'] = $revokes.ToArray()
    $out['superseded_by'] = @($supersedes | ForEach-Object { $_.Id })
    $out['ignored_events'] = $ignored.ToArray()

    if ($revokes.Count -gt 0 -and $supersedes.Count -gt 0) { [void]$doubts.Add('both REVOKE and SUPERSEDE target this approval') }
    # Legacy stays UNVERIFIED whatever events target it; they are only reported.
    if ($legacy) { [void]$doubts.Add('legacy approval without a techmaster-approval-protocol: v1 APPROVE block; it must be re-approved') }
    if ($doubts.Count -eq 0) {
        if ($revokes.Count -gt 0) { $out['status'] = 'REVOKED' }
        elseif ($supersedes.Count -gt 0) { $out['status'] = 'SUPERSEDED' }
        else { $out['status'] = 'NO_VISIBLE_REVOCATION'; return $true }
    }
    $why = $doubts -join '; '
    if ($out['status'] -cne 'UNVERIFIED') { $why = 'the approval is no longer in effect' }
    [void]$Run.ScopeIssues.Add('founder approval lifecycle ' + $out['status'] + ': ' + $why + '.')
    return $false
}

function Test-ChkFounderApproval {
    # Verifies the approval reference through read-only GET: same-repository Issue/PR comment, approver and
    # decision identifier must match. Anything else is unverifiable => policy scope issue (run UNVERIFIED).
    param($Run)
    $fa = Get-ChkProp $Run.Policy 'founder_approval'
    if ($null -eq $fa) { return }
    foreach ($k in 'decision_id', 'approver', 'approved_at', 'reference') { if (Test-ChkBlank (Get-ChkProp $fa $k)) { return } }
    $ref = [string](Get-ChkProp $fa 'reference')
    $m = [regex]::Match($ref, '^https://github\.com/([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+)/(?:issues|pull)/([1-9]\d{0,8})#issuecomment-(\d+)$')
    if (-not $m.Success -or $m.Groups[1].Value -ine $Run.Repository) {
        [void]$Run.ScopeIssues.Add('founder_approval.reference is not a same-repository Issue/PR comment URL; approval cannot be verified.')
        return
    }
    $api = Invoke-ChkApi -Path (Get-ChkRepoPath $Run ('/issues/comments/' + $m.Groups[3].Value)) -Context $Run.Ctx
    if (-not $api.Ok) { [void]$Run.ScopeIssues.Add('founder_approval.reference could not be verified: ' + (Get-ChkApiReason $api)); return }
    $login = [string](Get-ChkProp (Get-ChkProp $api.Json 'user') 'login')
    $body = [string](Get-ChkProp $api.Json 'body')
    if ($login -ine [string](Get-ChkProp $fa 'approver')) { [void]$Run.ScopeIssues.Add('founder_approval.approver does not match the author of the referenced comment.'); return }
    if ($body.IndexOf([string](Get-ChkProp $fa 'decision_id'), [System.StringComparison]::OrdinalIgnoreCase) -lt 0) { [void]$Run.ScopeIssues.Add('founder_approval.decision_id does not appear in the referenced comment.'); return }
    $decision = Test-ChkApprovalDecision -Body $body
    if (-not $decision.Approved) { [void]$Run.ScopeIssues.Add('founder approval comment is not an APPROVED decision: ' + $decision.Reason); return }
    $ver = [string](Get-ChkProp $Run.Policy 'policy_version')
    if ((Test-ChkBlank $ver) -or $body.IndexOf($ver, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) {
        [void]$Run.ScopeIssues.Add('founder approval comment does not name policy_version ' + $ver + '; the approval is not bound to this policy version.')
        return
    }
    $created = Format-ChkDate (Get-ChkProp $api.Json 'created_at')
    $updated = Format-ChkDate (Get-ChkProp $api.Json 'updated_at')
    $Run.Provenance['approval']['comment_id'] = Get-ChkProp $api.Json 'id'
    $Run.Provenance['approval']['author'] = $login
    $Run.Provenance['approval']['created_at'] = $created
    $Run.Provenance['approval']['updated_at'] = $updated
    $Run.Provenance['approval']['body_sha256'] = Get-ChkBodyHash $body
    $Run.Cache['approval_body'] = $body
    if (-not (Test-ChkBlank $updated) -and ((Test-ChkBlank $created) -or $updated -cne $created)) {
        [void]$Run.ScopeIssues.Add('founder approval comment was edited after it was created; the approved text cannot be tied to this policy version.')
        return
    }
    $approvedAt = ConvertTo-ChkUtcText (Get-ChkProp $fa 'approved_at')
    if ((Test-ChkBlank $approvedAt) -or (Test-ChkBlank $created) -or $approvedAt -cne (ConvertTo-ChkUtcText $created)) {
        [void]$Run.ScopeIssues.Add('founder_approval.approved_at (' + $approvedAt + ') does not equal the referenced comment created_at (' + $created + ').')
        return
    }
    # Content binding: the approval comment must name the exact canonical policy digest and Issue body hash.
    $pb = Get-ChkApprovalBinding -Body $body -Label 'policy_content_sha256'
    $ib = Get-ChkApprovalBinding -Body $body -Label 'issue_body_sha256'
    $Run.Provenance['approval']['approved_policy_content_sha256'] = $(if ($pb.Values.Count -eq 1) { $pb.Values[0] } else { $null })
    $Run.Provenance['approval']['approved_issue_body_sha256'] = $(if ($ib.Values.Count -eq 1) { $ib.Values[0] } else { $null })
    $digest = $Run.Provenance['policy_content_sha256']
    if ($pb.Values.Count -ne 1) {
        [void]$Run.ScopeIssues.Add('founder approval comment must contain exactly one "policy_content_sha256: <64-hex>" line (found ' + $pb.Values.Count + '); this run computed ' + $digest + '.')
        return
    }
    if ($pb.Values[0] -cne $digest) {
        [void]$Run.ScopeIssues.Add('founder approval binds policy_content_sha256 ' + $pb.Values[0] + ' but this policy content is ' + $digest + '; the approval does not cover this policy.')
        return
    }
    if ($ib.Values.Count -ne 1) {
        [void]$Run.ScopeIssues.Add('founder approval comment must contain exactly one "issue_body_sha256: <64-hex>" line (found ' + $ib.Values.Count + ').')
        return
    }
    $Run.Provenance['approval']['verified'] = [bool](Resolve-ChkApprovalLifecycle -Run $Run -Comment $api.Json -Thread ([int]$m.Groups[2].Value) -DecisionId ([string](Get-ChkProp $fa 'decision_id')))
}

# ------------------------------------------------------------------ VAL-01 .. VAL-06
function Test-ChkVal01 {
    param($Run)
    $rule = 'VAL-01'
    $base = @{ RuleId = $rule; Subject = 'main HEAD vs approved baseline'; Reference = 'refs/heads/main'; ExpectedSha = $Run.Baseline; ExpectedCondition = ('main HEAD equals approved baseline ' + $Run.Baseline + ', or has moved without changing any allowlisted path') }
    $main = Get-ChkMainHead $Run
    if (-not $main.Ok) {
        $r = Get-ChkApiReason $main.Api
        [void](Add-ChkFinding $Run ($base + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'main HEAD unavailable'; Reason = $r }))
        return
    }
    $url = Get-ChkCommitUrl $Run $main.Sha
    if ($main.Sha -ceq $Run.Baseline) {
        [void](Add-ChkFinding $Run ($base + @{ CheckResult = 'PASS'; ObservedResult = ('main HEAD = ' + $main.Sha); ObservedSha = $main.Sha; ShaMustMatch = $true; EvidenceUrl = $url; Reason = 'main HEAD equals the approved baseline.' }))
        return
    }
    $cmp = Get-ChkCompare -Run $Run -Base $Run.Baseline -Head $main.Sha
    if (-not $cmp.Ok) {
        [void](Add-ChkFinding $Run ($base + @{ CheckResult = 'UNVERIFIED'; ObservedSha = $main.Sha; ObservedResult = ('main HEAD = ' + $main.Sha + '; comparison unavailable'); Reason = $cmp.Reason }))
        return
    }
    if (@('ahead', 'identical') -cnotcontains $cmp.Status) {
        [void](Add-ChkFinding $Run ($base + @{ CheckResult = 'FAIL'; ObservedSha = $main.Sha; ObservedResult = ('main HEAD = ' + $main.Sha + '; relation to baseline: ' + $cmp.Status); EvidenceUrl = $url; Reason = 'Baseline is not an ancestor of main.' }))
        return
    }
    $allow = Get-ChkAllowlist $Run
    if (-not $allow.Ok) {
        [void](Add-ChkFinding $Run ($base + @{ CheckResult = 'UNVERIFIED'; ObservedSha = $main.Sha; ObservedResult = ('main moved from baseline to ' + $main.Sha); Reason = ('Path intersection requires a verified allowlist. ' + $allow.Reason) }))
        return
    }
    $hit = @($cmp.Paths | Where-Object { $allow.Paths -ccontains $_ } | Select-Object -Unique)
    if ($hit.Count -gt 0) {
        [void](Add-ChkFinding $Run ($base + @{ CheckResult = 'FAIL'; ObservedSha = $main.Sha; ObservedResult = ('main changed allowlisted path(s): ' + ($hit -join ', ')); EvidenceUrl = $url; Reason = 'Baseline drift intersects the allowlist.' }))
        return
    }
    [void](Add-ChkFinding $Run ($base + @{ CheckResult = 'PASS'; ObservedSha = $main.Sha; ObservedResult = ('main moved to ' + $main.Sha + '; ' + $cmp.Paths.Count + ' changed path(s), none on the allowlist'); EvidenceUrl = $url; Reason = 'A moved main alone is not a conflict (ADR-001 VAL-01).' }))
}

function Test-ChkVal02 {
    param($Run)
    $rule = 'VAL-02'
    $ref = 'Issue #' + $Run.IssueNumber
    $issue = Get-ChkIssue -Run $Run -Number $Run.IssueNumber
    $specA = @{ RuleId = $rule; Subject = 'Issue'; Reference = $ref; ExpectedCondition = ('Issue #' + $Run.IssueNumber + ' exists and is a work item (not a pull request)'); ShaApplicability = 'NOT_APPLICABLE'; ShaNaReason = 'Issue state is not bound to a commit.' }
    if (-not $issue.Ok) {
        [void](Add-ChkFinding $Run ($specA + @{ CheckResult = (Get-ChkFailureResult $Run $issue); ObservedResult = 'Issue not retrievable'; Reason = (Get-ChkApiReason $issue) }))
    }
    else {
        $state = [string](Get-ChkProp $issue.Json 'state')
        $url = [string](Get-ChkProp $issue.Json 'html_url')
        if ($null -ne (Get-ChkProp $issue.Json 'pull_request')) {
            [void](Add-ChkFinding $Run ($specA + @{ CheckResult = 'FAIL'; ObservedResult = ('#' + $Run.IssueNumber + ' is a pull request'); EvidenceUrl = $url; Reason = 'The work item number refers to a pull request.' }))
        }
        elseif ($state -ceq 'closed') {
            [void](Add-ChkFinding $Run ($specA + @{ CheckResult = 'PASS'; Severity = 'WARNING'; ObservedResult = 'state=closed'; EvidenceUrl = $url; Reason = 'Closed Issue may still be relevant; reported as a signal for Architect interpretation.' }))
        }
        else {
            [void](Add-ChkFinding $Run ($specA + @{ CheckResult = 'PASS'; ObservedResult = ('state=' + $state); EvidenceUrl = $url; Reason = 'Issue exists.' }))
        }
    }
    $main = Get-ChkMainHead $Run
    $specB = @{ RuleId = $rule; Subject = 'Handoff NEXT'; Reference = $script:ChkHandoffPath; ExpectedCondition = ('Handoff NEXT references work item #' + $Run.IssueNumber) }
    if (-not $main.Ok) { [void](Add-ChkFinding $Run ($specB + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'main HEAD unavailable'; Reason = (Get-ChkApiReason $main.Api) })); return }
    $h = Get-ChkHandoff -Run $Run -Sha $main.Sha
    $specB['ExpectedSha'] = $main.Sha; $specB['ObservedSha'] = $main.Sha; $specB['ShaMustMatch'] = $true; $specB['EvidenceUrl'] = $h.Url
    if (-not $h.Ok) { [void](Add-ChkFinding $Run ($specB + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'handoff unavailable'; Reason = $h.Reason })); return }
    $next = Get-ChkNextSection $h.Text
    if ($null -eq $next) { [void](Add-ChkFinding $Run ($specB + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'NEXT section not found'; Reason = 'Handoff has no NEXT section.' })); return }
    $n = $Run.IssueNumber
    if ($next -match ('(^|[^\w/])#' + $n + '(?!\d)') -or $next -match ('/(issues|pull)/' + $n + '(?!\d)')) {
        [void](Add-ChkFinding $Run ($specB + @{ CheckResult = 'PASS'; ObservedResult = 'NEXT references the work item'; Reason = 'Reference found.' }))
    }
    else {
        [void](Add-ChkFinding $Run ($specB + @{ CheckResult = 'STALE'; ObservedResult = 'NEXT does not reference the work item'; Reason = 'Handoff is stale or mismatched versus live work-item state; reported only, never rewritten (AC-14).' }))
    }
}

function Test-ChkVal03 {
    param($Run)
    $rule = 'VAL-03'
    if ($null -eq $Run.PrNumber) {
        [void](Add-ChkFinding $Run @{ RuleId = $rule; Subject = 'Pull request'; Reference = $null; ExpectedCondition = 'A pull request is supplied and verified'; CheckResult = 'UNVERIFIED'; ObservedResult = 'No -PullRequestNumber supplied'; ShaApplicability = 'NOT_APPLICABLE'; ShaNaReason = 'No pull request.'; Reason = 'Pull request existence, state and changed files cannot be verified without a pull request number.' })
        return
    }
    $ref = 'PR #' + $Run.PrNumber
    $pr = Get-ChkPull -Run $Run
    $specA = @{ RuleId = $rule; Subject = 'Pull request state'; Reference = $ref; ExpectedCondition = 'Pull request exists and targets base branch main'; ShaApplicability = 'NOT_APPLICABLE'; ShaNaReason = 'State is observed, not asserted against a commit.' }
    if (-not $pr.Ok) {
        [void](Add-ChkFinding $Run ($specA + @{ CheckResult = (Get-ChkFailureResult $Run $pr); ObservedResult = 'Pull request not retrievable'; Reason = (Get-ChkApiReason $pr) }))
        return
    }
    $head = [string](Get-ChkProp (Get-ChkProp $pr.Json 'head') 'sha')
    $baseRef = [string](Get-ChkProp (Get-ChkProp $pr.Json 'base') 'ref')
    $obs = ('state=' + (Get-ChkProp $pr.Json 'state') + '; draft=' + (Get-ChkProp $pr.Json 'draft') + '; merged=' + (Get-ChkProp $pr.Json 'merged') + '; base=' + $baseRef + '; head=' + $head)
    $url = [string](Get-ChkProp $pr.Json 'html_url')
    if ($baseRef -ceq 'main') { [void](Add-ChkFinding $Run ($specA + @{ CheckResult = 'PASS'; ObservedResult = $obs; EvidenceUrl = $url; Reason = 'PR state recorded; it never implies merge authorization.' })) }
    else { [void](Add-ChkFinding $Run ($specA + @{ CheckResult = 'FAIL'; ObservedResult = $obs; EvidenceUrl = $url; Reason = 'Base branch is not main.' })) }
    $specB = @{ RuleId = $rule; Subject = 'Pull request changed files'; Reference = $ref; ExpectedCondition = 'Every changed path (including rename sources) is on the Founder-approved allowlist'; ExpectedSha = $head; ShaMustMatch = $true; EvidenceUrl = $url }
    if (-not (Test-ChkSha $head)) { [void](Add-ChkFinding $Run ($specB + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'PR head SHA unavailable'; Reason = 'PR head SHA is not a valid commit SHA.' })); return }
    $allow = Get-ChkAllowlist $Run
    if (-not $allow.Ok) { [void](Add-ChkFinding $Run ($specB + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'allowlist unverified'; Reason = $allow.Reason })); return }
    $files = Get-ChkPullFiles $Run
    if (-not $files.Ok) { [void](Add-ChkFinding $Run ($specB + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'changed files unavailable'; Reason = $files.Reason })); return }
    $again = Get-ChkPull -Run $Run -Fresh
    $head2 = $null
    if ($again.Ok) { $head2 = [string](Get-ChkProp (Get-ChkProp $again.Json 'head') 'sha') }
    if ($head2 -cne $head) {
        [void](Add-ChkFinding $Run ($specB + @{ CheckResult = 'UNVERIFIED'; ObservedSha = $head2; ObservedResult = 'PR head moved while files were being read'; Reason = 'Changed-file evidence is not bound to a single exact head SHA.' }))
        return
    }
    $outside = New-Object System.Collections.ArrayList
    foreach ($f in $files.Files) {
        foreach ($p in @([string](Get-ChkProp $f 'filename'), [string](Get-ChkProp $f 'previous_filename'))) {
            if (-not (Test-ChkBlank $p) -and ($allow.Paths -cnotcontains $p) -and -not $outside.Contains($p)) { [void]$outside.Add($p) }
        }
    }
    if ($outside.Count -gt 0) {
        [void](Add-ChkFinding $Run ($specB + @{ CheckResult = 'FAIL'; ObservedSha = $head2; ObservedResult = ('path(s) outside the allowlist: ' + ($outside -join ', ')); Reason = 'Changed path outside the approved allowlist.' }))
    }
    else {
        [void](Add-ChkFinding $Run ($specB + @{ CheckResult = 'PASS'; ObservedSha = $head2; ObservedResult = ($files.Files.Count.ToString() + ' changed file(s), all on the allowlist'); Reason = 'All changed paths are allowlisted.' }))
    }
}

function Get-ChkCiOutcome {
    param([string]$Status, [string]$Conclusion)
    if ($Status -cne 'completed') { return @{ Result = 'UNVERIFIED'; Text = ('status=' + $Status) } }
    if ($Conclusion -ceq 'success') { return @{ Result = 'PASS'; Text = 'completed/success' } }
    if (@('failure', 'timed_out', 'startup_failure') -ccontains $Conclusion) { return @{ Result = 'FAIL'; Text = ('completed/' + $Conclusion) } }
    return @{ Result = 'UNVERIFIED'; Text = ('completed/' + $Conclusion) }
}

function Test-ChkMandatorySource {
    # Proves that a check is mandatory from retrievable evidence. Supported sources:
    #   { type: 'branch_rules', branch: '<name>', context: '<required status check context>' }
    #       -> GET /repos/{o}/{r}/rules/branches/{branch}: an active required_status_checks rule lists the context.
    #   { type: 'founder_approval' }
    #       -> the verified, content-bound Founder approval comment contains 'mandatory_check: <name>'.
    # Anything else (including free text) is not evidence. Returns @{ Ok; Reason; Evidence; Context; Type }.
    param($Run, $Check)
    $name = [string](Get-ChkProp $Check 'name'); $kind = [string](Get-ChkProp $Check 'kind')
    $src = Get-ChkProp $Check 'mandatory_source'
    $res = @{ Ok = $false; Reason = ''; Evidence = $null; Context = $null; Type = $null }
    if ($src -isnot [System.Management.Automation.PSCustomObject]) { $res.Reason = 'mandatory_source must be a structured, verifiable source object; free text is not evidence.'; return $res }
    $type = [string](Get-ChkProp $src 'type'); $res.Type = $type
    if ($type -ceq 'founder_approval') {
        if ($Run.Provenance['approval']['verified'] -ne $true) { $res.Reason = 'founder_approval source requires a verified, content-bound Founder approval.'; return $res }
        $body = [string]$Run.Cache['approval_body']
        $hit = $false
        foreach ($m in [regex]::Matches($body, '(?im)^[\s>*`_-]*mandatory_check[\s`*]*:[\s`*]*(.+?)[\s`*]*$')) { if ($m.Groups[1].Value.Trim() -ceq $name) { $hit = $true } }
        if (-not $hit) { $res.Reason = 'The verified Founder approval does not contain "mandatory_check: ' + $name + '".'; return $res }
        $res.Ok = $true; $res.Evidence = [string](Get-ChkProp (Get-ChkProp $Run.Policy 'founder_approval') 'reference')
        return $res
    }
    if ($type -cne 'branch_rules') { $res.Reason = "mandatory_source.type must be 'branch_rules' or 'founder_approval'."; return $res }
    $branch = [string](Get-ChkProp $src 'branch'); $context = [string](Get-ChkProp $src 'context'); $res.Context = $context
    if ($branch -cnotmatch '^[A-Za-z0-9._-]+$' -or $branch -ceq '.' -or $branch -ceq '..' -or (Test-ChkBlank $context)) { $res.Reason = 'branch_rules source needs a plain branch name and a required context.'; return $res }
    if ($kind -ceq 'check' -and $context -cne $name) { $res.Reason = 'For a check, the required context must equal the check name.'; return $res }
    $api = Get-ChkCached $Run ('rules:' + $branch) { Invoke-ChkApi -Path (Get-ChkRepoPath $Run ('/rules/branches/' + $branch + '?per_page=100')) -Context $Run.Ctx }
    if (-not $api.Ok) { $res.Reason = 'Branch rules unavailable: ' + (Get-ChkApiReason $api); return $res }
    $rules = @(ConvertTo-ChkArray $api.Json)
    if ($rules.Count -ge 100) { $res.Reason = 'Branch rules exceed the supported page limit.'; return $res }
    $contexts = New-Object System.Collections.ArrayList
    foreach ($rule in $rules) {
        if ([string](Get-ChkProp $rule 'type') -cne 'required_status_checks') { continue }
        foreach ($c in @(ConvertTo-ChkArray (Get-ChkProp (Get-ChkProp $rule 'parameters') 'required_status_checks'))) { [void]$contexts.Add([string](Get-ChkProp $c 'context')) }
    }
    if ($contexts -cnotcontains $context) { $res.Reason = 'Context "' + $context + '" is not a required status check in the active rules for branch ' + $branch + '.'; return $res }
    $res.Ok = $true; $res.Evidence = $api.Url
    return $res
}

function Get-ChkCheckRuns {
    param($Run, [string]$Sha)
    return (Get-ChkCached $Run ('checkruns:' + $Sha) { Invoke-ChkApi -Path (Get-ChkRepoPath $Run ('/commits/' + $Sha + '/check-runs?per_page=100')) -Context $Run.Ctx })
}

function Test-ChkVal04 {
    param($Run)
    $rule = 'VAL-04'
    $ruleMand = ($Run.MandatoryRules -ccontains $rule)
    $checks = @(Get-ChkProp $Run.Policy 'mandatory_checks')
    $checks = @($checks | Where-Object { $null -ne $_ })
    $mandCount = 0
    foreach ($c in $checks) {
        $name = [string](Get-ChkProp $c 'name'); $kind = [string](Get-ChkProp $c 'kind')
        $declaredMand = ((Get-ChkProp $c 'mandatory') -eq $true)
        $isMand = ($ruleMand -and $declaredMand)
        if ($isMand) { $mandCount++ }
        $spec = @{ RuleId = $rule; Subject = ('CI ' + $kind); Reference = $name; Mandatory = $isMand; ShaMustMatch = $true; ExpectedCondition = ($kind + ' "' + $name + '" completed successfully on the exact policy-declared commit SHA') }
        $source = $null
        if ($declaredMand) {
            $source = Test-ChkMandatorySource -Run $Run -Check $c
            if (-not $source.Ok) {
                [void](Add-ChkFinding $Run ($spec + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'mandatory status unproven'; Reason = ('Mandatory source not verified: ' + $source.Reason) }))
                continue
            }
        }
        # The expected SHA is declared by the policy; it is never inferred from the live PR head.
        $sha = [string](Get-ChkProp $c 'expected_sha')
        if (-not (Test-ChkSha $sha)) {
            [void](Add-ChkFinding $Run ($spec + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'expected SHA missing or invalid'; Reason = 'policy mandatory_checks[].expected_sha must declare an exact 40-hex commit SHA; it is never inferred.' }))
            continue
        }
        $spec['ExpectedSha'] = $sha
        $liveHead = $null
        if ($null -ne $Run.PrNumber) { $pr = Get-ChkPull -Run $Run; if ($pr.Ok) { $liveHead = [string](Get-ChkProp (Get-ChkProp $pr.Json 'head') 'sha') } }
        if ($liveHead -and $liveHead -cne $sha) {
            [void](Add-ChkFinding $Run ($spec + @{ CheckResult = 'STALE'; ObservedSha = $liveHead; ObservedResult = ('policy expected SHA ' + $sha + ' is not the live PR head ' + $liveHead); Reason = 'CI evidence for an older SHA does not verify the current head.' }))
            continue
        }
        $found = $null; $api = $null
        if ($kind -ceq 'workflow') {
            $api = Invoke-ChkApi -Path (Get-ChkRepoPath $Run ('/actions/runs?head_sha=' + $sha + '&per_page=100')) -Context $Run.Ctx
            if ($api.Ok) {
                $runs = @(ConvertTo-ChkArray (Get-ChkProp $api.Json 'workflow_runs') | Where-Object { [string](Get-ChkProp $_ 'name') -ceq $name -and [string](Get-ChkProp $_ 'head_sha') -ceq $sha })
                if ($runs.Count -gt 0) { $found = @($runs | Sort-Object -Property @{ Expression = { Format-ChkDate (Get-ChkProp $_ 'created_at') } } -Descending)[0] }
            }
        }
        else {
            $api = Get-ChkCheckRuns -Run $Run -Sha $sha
            if ($api.Ok) {
                $runs = @(ConvertTo-ChkArray (Get-ChkProp $api.Json 'check_runs') | Where-Object { [string](Get-ChkProp $_ 'name') -ceq $name })
                if ($runs.Count -gt 0) { $found = @($runs | Sort-Object -Property @{ Expression = { Format-ChkDate (Get-ChkProp $_ 'started_at') } } -Descending)[0] }
            }
        }
        if (-not $api.Ok) {
            [void](Add-ChkFinding $Run ($spec + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'CI data inaccessible'; Reason = (Get-ChkApiReason $api) }))
            continue
        }
        if ($null -eq $found) {
            $older = $null
            if ($kind -ceq 'workflow') {
                $lk = Invoke-ChkApi -Path (Get-ChkRepoPath $Run '/actions/runs?per_page=100') -Context $Run.Ctx
                if ($lk.Ok) {
                    $cand = @(ConvertTo-ChkArray (Get-ChkProp $lk.Json 'workflow_runs') | Where-Object { [string](Get-ChkProp $_ 'name') -ceq $name -and [string](Get-ChkProp $_ 'head_sha') -cne $sha })
                    if ($cand.Count -gt 0) { $older = @($cand | Sort-Object -Property @{ Expression = { Format-ChkDate (Get-ChkProp $_ 'created_at') } } -Descending)[0] }
                }
            }
            if ($null -ne $older) {
                [void](Add-ChkFinding $Run ($spec + @{ CheckResult = 'STALE'; ObservedSha = [string](Get-ChkProp $older 'head_sha'); ObservedResult = ('only a run on older SHA ' + (Get-ChkProp $older 'head_sha') + ' exists: ' + (Get-ChkProp $older 'conclusion')); EvidenceUrl = [string](Get-ChkProp $older 'html_url'); Reason = 'CI result belongs to an older SHA; it never substitutes for the expected SHA.' }))
            }
            else {
                [void](Add-ChkFinding $Run ($spec + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'no run found for the exact SHA'; Reason = 'Mandatory CI has not run or is not visible for the exact SHA.' }))
            }
            continue
        }
        # A workflow is proven mandatory only if the required context's check run on this SHA belongs to the
        # same check suite as the workflow run.
        if ($declaredMand -and $kind -ceq 'workflow' -and $source.Type -ceq 'branch_rules') {
            $suite = [string](Get-ChkProp $found 'check_suite_id')
            $cr = Get-ChkCheckRuns -Run $Run -Sha $sha
            $linked = $false
            if ($cr.Ok -and -not (Test-ChkBlank $suite)) {
                foreach ($x in @(ConvertTo-ChkArray (Get-ChkProp $cr.Json 'check_runs'))) {
                    if ([string](Get-ChkProp $x 'name') -ceq $source.Context -and [string](Get-ChkProp (Get-ChkProp $x 'check_suite') 'id') -ceq $suite) { $linked = $true }
                }
            }
            if (-not $linked) {
                [void](Add-ChkFinding $Run ($spec + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'required context not linked to the workflow run'; Reason = ('Required context "' + $source.Context + '" has no check run on ' + $sha + ' in the workflow run check suite ' + $suite + '; mandatory status of the workflow is unproven.') }))
                continue
            }
        }
        $out = Get-ChkCiOutcome -Status ([string](Get-ChkProp $found 'status')) -Conclusion ([string](Get-ChkProp $found 'conclusion'))
        $runSha = [string](Get-ChkProp $found 'head_sha')
        if (Test-ChkBlank $runSha) { $runSha = $sha }
        $why = 'Raw CI result preserved: ' + $out.Text
        if ($declaredMand) { $why += '; mandatory source verified (' + $source.Type + ')' }
        [void](Add-ChkFinding $Run ($spec + @{ CheckResult = $out.Result; ObservedSha = $runSha; ObservedResult = $out.Text; EvidenceUrl = [string](Get-ChkProp $found 'html_url'); Reason = $why }))
    }
    if ($ruleMand -and $mandCount -eq 0) {
        [void](Add-ChkFinding $Run @{ RuleId = $rule; Subject = 'Mandatory CI set'; Reference = $null; Mandatory = $true; ExpectedCondition = 'Mandatory checks are explicitly identified with a source proving mandatory status'; CheckResult = 'UNVERIFIED'; ObservedResult = 'no mandatory check established'; ShaApplicability = 'NOT_APPLICABLE'; ShaNaReason = 'No check to evaluate.'; Reason = 'The mandatory CI set cannot be established; PASS is not allowed.' })
    }
}

function Test-ChkVal05 {
    param($Run)
    $rule = 'VAL-05'
    $spec = @{ RuleId = $rule; Subject = 'Handoff NEXT'; Reference = $script:ChkHandoffPath; ShaMustMatch = $true; ExpectedCondition = 'NEXT references resolve; a changed NEXT has Architect/Founder semantic review' }
    $main = Get-ChkMainHead $Run
    if (-not $main.Ok) { [void](Add-ChkFinding $Run ($spec + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'main HEAD unavailable'; Reason = (Get-ChkApiReason $main.Api) })); return }
    $spec['ExpectedSha'] = $main.Sha; $spec['ObservedSha'] = $main.Sha
    $head = Get-ChkHandoff -Run $Run -Sha $main.Sha
    $spec['EvidenceUrl'] = $head.Url
    if (-not $head.Ok) { [void](Add-ChkFinding $Run ($spec + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'handoff unavailable'; Reason = $head.Reason })); return }
    $next = Get-ChkNextSection $head.Text
    if ($null -eq $next) { [void](Add-ChkFinding $Run ($spec + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'NEXT section not found'; Reason = 'Handoff has no NEXT section.' })); return }
    $refs = Get-ChkNextReferences -Text $next -Repository $Run.Repository
    $nums = @($refs.Numbers); $foreign = @($refs.Foreign)
    $total = $nums.Count + $foreign.Count
    if ($total -gt $script:ChkMaxNextReferences) { [void](Add-ChkFinding $Run ($spec + @{ CheckResult = 'UNVERIFIED'; ObservedResult = ($total.ToString() + ' references'); Reason = 'Too many references to verify within the supported limit.' })); return }
    $broken = New-Object System.Collections.ArrayList; $unknown = New-Object System.Collections.ArrayList
    # Cross-repository references are outside this run's single-repository read scope: reported, never PASS.
    foreach ($f in $foreign) { [void]$unknown.Add($f + ' (other repository; not verified)') }
    foreach ($n in $nums) {
        $api = Get-ChkIssue -Run $Run -Number $n
        if ($api.Ok) { continue }
        if ((Get-ChkFailureResult $Run $api) -ceq 'FAIL') { [void]$broken.Add('#' + $n) } else { [void]$unknown.Add('#' + $n) }
    }
    $changed = $false; $changeText = 'NEXT unchanged since baseline'
    if ($main.Sha -cne $Run.Baseline) {
        $baseH = Get-ChkHandoff -Run $Run -Sha $Run.Baseline
        if ($baseH.Ok) {
            $baseNext = Get-ChkNextSection $baseH.Text
            if ((Get-ChkBodyHash ([string]$baseNext)) -cne (Get-ChkBodyHash $next)) { $changed = $true; $changeText = 'NEXT changed since baseline' }
        }
        elseif ($baseH.Missing) { $changed = $true; $changeText = 'handoff did not exist at baseline' }
        else { [void](Add-ChkFinding $Run ($spec + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'baseline handoff unavailable'; Reason = $baseH.Reason })); return }
    }
    if ($broken.Count -gt 0) { [void](Add-ChkFinding $Run ($spec + @{ CheckResult = 'FAIL'; ObservedResult = ('unresolved reference(s): ' + ($broken -join ', ')); Reason = 'NEXT references do not resolve.' })); return }
    if ($unknown.Count -gt 0) { [void](Add-ChkFinding $Run ($spec + @{ CheckResult = 'UNVERIFIED'; ObservedResult = ('unverifiable reference(s): ' + ($unknown -join ', ')); Reason = 'Reference lookup failed or the reference is in another repository.' })); return }
    if ($changed) {
        [void](Add-ChkFinding $Run ($spec + @{ CheckResult = 'UNVERIFIED'; ReviewRequired = $true; ReviewReason = 'NEXT changed since baseline; approval and meaning require Architect review and Founder decision.'; ObservedResult = $changeText; Reason = 'Semantic review is pending; the checker never resolves it.' }))
        return
    }
    [void](Add-ChkFinding $Run ($spec + @{ CheckResult = 'PASS'; ObservedResult = ($changeText + '; ' + $nums.Count + ' reference(s) resolve'); Reason = 'NEXT unchanged and references verified.' }))
}

function Test-ChkVal06 {
    param($Run)
    $rule = 'VAL-06'
    $main = Get-ChkMainHead $Run
    $specA = @{ RuleId = $rule; Subject = 'Handoff modifications on main'; Reference = $script:ChkHandoffPath; ShaMustMatch = $true; ExpectedCondition = 'Handoff unchanged between approved baseline and main HEAD, and its recorded main SHA matches live main' }
    if (-not $main.Ok) { [void](Add-ChkFinding $Run ($specA + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'main HEAD unavailable'; Reason = (Get-ChkApiReason $main.Api) })); return }
    $h = Get-ChkHandoff -Run $Run -Sha $main.Sha
    $specA['ExpectedSha'] = $main.Sha; $specA['ObservedSha'] = $main.Sha; $specA['EvidenceUrl'] = $h.Url
    if (-not $h.Ok) { [void](Add-ChkFinding $Run ($specA + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'handoff unavailable'; Reason = $h.Reason })); return }
    $mainChanged = $false
    if ($main.Sha -cne $Run.Baseline) {
        $b = Get-ChkHandoff -Run $Run -Sha $Run.Baseline
        if ($b.Ok) {
            $names = Get-ChkSectionChanges -BaseText $b.Text -HeadText $h.Text
            if ($names.Count -gt 0) {
                $mainChanged = $true
                [void](Add-ChkFinding $Run ($specA + @{ CheckResult = 'STALE'; ReviewRequired = $true; ReviewReason = 'Handoff edited on main after baseline; Architect must assess NEXT/decision/blocker impact.'; ObservedResult = ('changed section(s): ' + ($names -join ', ')); Reason = 'Handoff modification detected; the checker does not reconcile or restore.' }))
            }
        }
        elseif ($b.Missing) {
            $mainChanged = $true
            [void](Add-ChkFinding $Run ($specA + @{ CheckResult = 'STALE'; ReviewRequired = $true; ReviewReason = 'Handoff did not exist at baseline.'; ObservedResult = 'handoff created after baseline'; Reason = 'Handoff modification detected.' }))
        }
        else { [void](Add-ChkFinding $Run ($specA + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'baseline handoff unavailable'; Reason = $b.Reason })); return }
    }
    $rec = [regex]::Match($h.Text, '`main`\s*=\s*`([0-9a-f]{40})`')
    if ($rec.Success) {
        $recorded = $rec.Groups[1].Value
        $sa = $specA.Clone(); $sa['Subject'] = 'Handoff recorded main SHA'; $sa['ExpectedCondition'] = 'Handoff recorded main SHA equals live main HEAD'; $sa['ObservedSha'] = $recorded
        if ($recorded -ceq $main.Sha) { [void](Add-ChkFinding $Run ($sa + @{ CheckResult = 'PASS'; ObservedResult = ('handoff records main ' + $recorded); Reason = 'Handoff status matches live main.' })) }
        else { [void](Add-ChkFinding $Run ($sa + @{ CheckResult = 'STALE'; ObservedResult = ('handoff records main ' + $recorded + '; live main is ' + $main.Sha); Reason = 'Handoff is stale versus live GitHub state; reported only, never rewritten (AC-14).' })) }
    }
    if (-not $mainChanged) {
        [void](Add-ChkFinding $Run ($specA + @{ CheckResult = 'PASS'; ObservedResult = 'no handoff modification between baseline and main'; Reason = 'Handoff sections unchanged.' }))
    }
    if ($null -ne $Run.PrNumber) {
        $specB = @{ RuleId = $rule; Subject = 'Handoff modifications in PR'; Reference = ('PR #' + $Run.PrNumber); ShaApplicability = 'NOT_APPLICABLE'; ShaNaReason = 'Changed-file list is evidence for VAL-03 head SHA.'; ExpectedCondition = 'PR edits the handoff only if the handoff is allowlisted; concurrent edits are flagged' }
        $files = Get-ChkPullFiles $Run
        if (-not $files.Ok) { [void](Add-ChkFinding $Run ($specB + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'changed files unavailable'; Reason = $files.Reason })); return }
        $touch = @($files.Files | Where-Object { [string](Get-ChkProp $_ 'filename') -ceq $script:ChkHandoffPath -or [string](Get-ChkProp $_ 'previous_filename') -ceq $script:ChkHandoffPath })
        $specB['EvidenceUrl'] = ('https://github.com/' + $Run.Repository + '/pull/' + $Run.PrNumber + '/files')
        if ($touch.Count -eq 0) { [void](Add-ChkFinding $Run ($specB + @{ CheckResult = 'PASS'; ObservedResult = 'PR does not modify the handoff'; Reason = 'No handoff edit in the PR.' })); return }
        $allow = Get-ChkAllowlist $Run
        if (-not $allow.Ok) { [void](Add-ChkFinding $Run ($specB + @{ CheckResult = 'UNVERIFIED'; ObservedResult = 'PR modifies the handoff; allowlist unverified'; Reason = $allow.Reason })); return }
        if ($allow.Paths -cnotcontains $script:ChkHandoffPath) { [void](Add-ChkFinding $Run ($specB + @{ CheckResult = 'FAIL'; ObservedResult = 'PR modifies the handoff outside the allowlist'; Reason = 'Allowlist violation.' })); return }
        if ($mainChanged) { [void](Add-ChkFinding $Run ($specB + @{ CheckResult = 'PASS'; ReviewRequired = $true; ReviewReason = 'Concurrent handoff edits (main and PR).'; ObservedResult = 'PR and main both modify the handoff'; Reason = 'Concurrent edit signal for Architect review.' })) }
        else { [void](Add-ChkFinding $Run ($specB + @{ CheckResult = 'PASS'; ObservedResult = 'PR modifies the allowlisted handoff'; Reason = 'Edit is within the allowlist.' })) }
    }
}

function Add-ChkApplicabilityFinding {
    param($Run, [string]$RuleId, [string]$Result, [string]$Reason, [string]$Evidence)
    $spec = @{ RuleId = $RuleId; Subject = 'Rule applicability'; Reference = 'policy.applicability.' + $RuleId; ExpectedCondition = 'Applicability is established by policy evidence'; CheckResult = $Result; ObservedResult = $Result; SourceType = 'policy'; ShaApplicability = 'NOT_APPLICABLE'; ShaNaReason = 'Rule is not evaluated against a commit.'; Reason = $Reason; EvidenceUrl = $Evidence }
    [void](Add-ChkFinding $Run $spec)
}

function Invoke-ChkRule {
    param($Run, [string]$RuleId)
    $ap = Get-ChkProp (Get-ChkProp $Run.Policy 'applicability') $RuleId
    if ($null -eq $ap) { Add-ChkApplicabilityFinding -Run $Run -RuleId $RuleId -Result 'UNVERIFIED' -Reason 'Applicability is not established by the policy; unproven applicability is never N/A.' -Evidence $null; return }
    $applicable = Get-ChkProp $ap 'applicable'
    $evidence = [string](Get-ChkProp $ap 'evidence')
    $why = [string](Get-ChkProp $ap 'reason')
    if ($applicable -isnot [bool] -or (Test-ChkBlank $evidence)) { Add-ChkApplicabilityFinding -Run $Run -RuleId $RuleId -Result 'UNVERIFIED' -Reason 'Applicability needs a boolean flag and evidence.' -Evidence $null; return }
    if ($applicable -eq $false) {
        if (Test-ChkBlank $why) { Add-ChkApplicabilityFinding -Run $Run -RuleId $RuleId -Result 'UNVERIFIED' -Reason 'N/A requires a rule-based reason.' -Evidence $evidence; return }
        Add-ChkApplicabilityFinding -Run $Run -RuleId $RuleId -Result 'NOT_APPLICABLE' -Reason $why -Evidence $evidence
        return
    }
    switch ($RuleId) {
        'VAL-01' { Test-ChkVal01 $Run }
        'VAL-02' { Test-ChkVal02 $Run }
        'VAL-03' { Test-ChkVal03 $Run }
        'VAL-04' { Test-ChkVal04 $Run }
        'VAL-05' { Test-ChkVal05 $Run }
        'VAL-06' { Test-ChkVal06 $Run }
    }
}

# ------------------------------------------------------------------ canonical result model and reports
function New-ChkResultModel {
    param($Run, [string]$ReportStatus, [string]$PolicyStatus, $StatusReasons, [string]$RunId)
    $policy = $Run.Policy
    $issueObj = $null; $prObj = $null
    if ($Run.Cache.ContainsKey('issue:' + $Run.IssueNumber)) {
        $i = $Run.Cache['issue:' + $Run.IssueNumber]
        if ($i.Ok) { $issueObj = [ordered]@{ number = $Run.IssueNumber; state = [string](Get-ChkProp $i.Json 'state'); url = [string](Get-ChkProp $i.Json 'html_url'); updated_at = (Format-ChkDate (Get-ChkProp $i.Json 'updated_at')); body_sha256 = (Get-ChkBodyHash ([string](Get-ChkProp $i.Json 'body'))) } }
    }
    if ($null -eq $issueObj) { $issueObj = [ordered]@{ number = $Run.IssueNumber; state = $null; url = $null; updated_at = $null; body_sha256 = $null } }
    if ($null -ne $Run.PrNumber) {
        $prObj = [ordered]@{ number = $Run.PrNumber; state = $null; draft = $null; merged = $null; base_ref = $null; head_sha = $null; url = $null }
        if ($Run.Cache.ContainsKey('pull') -and $Run.Cache['pull'].Ok) {
            $j = $Run.Cache['pull'].Json
            $prObj['state'] = [string](Get-ChkProp $j 'state'); $prObj['draft'] = Get-ChkProp $j 'draft'; $prObj['merged'] = Get-ChkProp $j 'merged'
            $prObj['base_ref'] = [string](Get-ChkProp (Get-ChkProp $j 'base') 'ref'); $prObj['head_sha'] = [string](Get-ChkProp (Get-ChkProp $j 'head') 'sha'); $prObj['url'] = [string](Get-ChkProp $j 'html_url')
        }
    }
    $mainSha = $null; $relation = 'not evaluated'
    if ($Run.Cache.ContainsKey('main') -and $Run.Cache['main'].Ok) {
        $mainSha = $Run.Cache['main'].Sha
        if ($mainSha -ceq $Run.Baseline) { $relation = 'equal' } else { $relation = 'moved' }
    }
    $findings = New-Object System.Collections.ArrayList
    foreach ($f in $Run.Findings) { [void]$findings.Add($f) }
    $pending = @($Run.Findings | Where-Object { $_.review.required -eq $true -and $_.review.resolution -ceq 'PENDING' }).Count
    $scopeIssues = New-Object System.Collections.ArrayList
    foreach ($s in $Run.ScopeIssues) { [void]$scopeIssues.Add([string]$s) }
    $reasons = New-Object System.Collections.ArrayList
    foreach ($r in @($StatusReasons)) { [void]$reasons.Add([string]$r) }
    $reqs = New-Object System.Collections.ArrayList
    $retries = 0
    foreach ($e in $Run.Ctx.Evidence) { [void]$reqs.Add($e); $retries += ([int]$e['attempts'] - 1) }
    $faOut = $null
    $fa = Get-ChkProp $policy 'founder_approval'
    if ($null -ne $fa) {
        $faOut = [ordered]@{ decision_id = [string](Get-ChkProp $fa 'decision_id'); approver = [string](Get-ChkProp $fa 'approver'); approved_at = (Format-ChkDate (Get-ChkProp $fa 'approved_at')); reference = [string](Get-ChkProp $fa 'reference') }
    }
    $mc = New-Object System.Collections.ArrayList
    foreach ($c in @(Get-ChkProp $policy 'mandatory_checks')) { if ($null -ne $c) { [void]$mc.Add($c) } }
    return [ordered]@{
        schema_version       = $script:ChkSchemaVersion
        run_id               = $RunId
        report_status        = $ReportStatus
        checked_at           = (Get-ChkTimestamp $Run.Ctx.Clock)
        repository           = [ordered]@{ full_name = $Run.Repository; url = ('https://github.com/' + $Run.Repository) }
        issue                = $issueObj
        pull_request         = $prObj
        baseline             = [ordered]@{ approved_sha = $Run.Baseline; main_head_sha = $mainSha; relation = $relation }
        policy               = [ordered]@{
            policy_status          = $PolicyStatus
            scope                  = [ordered]@{ repository = $Run.Repository; work_item = $Run.IssueNumber; baseline_sha = $Run.Baseline; val_rules = @($Run.ValRules); mandatory_rules = @($Run.MandatoryRules) }
            policy_source          = [string](Get-ChkProp $policy 'policy_source')
            policy_version         = [string](Get-ChkProp $policy 'policy_version')
            content_sha256         = $Run.Provenance['policy_content_sha256']
            founder_approval       = $faOut
            applicability          = Get-ChkProp $policy 'applicability'
            mandatory_checks       = $mc
            scope_issues           = $scopeIssues
            status_reasons         = $reasons
            pending_review_count   = $pending
            provenance             = $Run.Provenance
            authority_notice       = (Get-ChkAuthorityNotice)
        }
        findings             = $findings
        raw_evidence_summary = [ordered]@{ request_count = $reqs.Count; retry_count = $retries; requests = $reqs }
    }
}

function ConvertTo-ChkJson {
    param($Model)
    return (ConvertTo-Json -InputObject $Model -Depth 20)
}

function ConvertTo-ChkMdCell {
    param($Value)
    if ($null -eq $Value) { return '' }
    return (([string]$Value).Replace('|', '\|').Replace("`r", ' ').Replace("`n", ' '))
}

function ConvertTo-ChkMarkdown {
    param($Model)
    $l = New-Object System.Collections.ArrayList
    $p = $Model['policy']
    [void]$l.Add('# Checker v1 report')
    [void]$l.Add('')
    [void]$l.Add('| Field | Value |')
    [void]$l.Add('|---|---|')
    foreach ($row in @(
            @('run_id', $Model['run_id']), @('report_status', $Model['report_status']), @('checked_at', $Model['checked_at']),
            @('repository', $Model['repository']['full_name']), @('issue', ('#' + $Model['issue']['number'] + ' ' + $Model['issue']['state'])),
            @('pull_request', $(if ($null -ne $Model['pull_request']) { '#' + $Model['pull_request']['number'] + ' head ' + $Model['pull_request']['head_sha'] } else { 'none' })),
            @('approved baseline', $Model['baseline']['approved_sha']), @('main HEAD', $Model['baseline']['main_head_sha']),
            @('policy_status', $p['policy_status']), @('policy_version', $p['policy_version']), @('policy content sha256', $p['content_sha256']))) {
        [void]$l.Add('| ' + (ConvertTo-ChkMdCell $row[0]) + ' | ' + (ConvertTo-ChkMdCell $row[1]) + ' |')
    }
    [void]$l.Add('')
    [void]$l.Add('> ' + $p['authority_notice'])
    [void]$l.Add('')
    $ap = $p['provenance']['approval']
    [void]$l.Add('## Approval lifecycle')
    [void]$l.Add('')
    [void]$l.Add('- status: ' + $ap['status'] + ' (verified: ' + $ap['verified'] + ')')
    [void]$l.Add('- account_verified: ' + $ap['account_verified'] + '; actor id: ' + $ap['actor_id'] + '; decision maker: ' + $ap['decision_maker_verification'])
    [void]$l.Add('- scan: thread #' + $ap['scan']['thread_number'] + ', pages ' + $ap['scan']['pages_read'] + ', comments ' + $ap['scan']['comments_read'] + ', complete ' + $ap['scan']['complete'] + ', truncated ' + $ap['scan']['truncated'])
    [void]$l.Add('- revoked_by: ' + (@($ap['revoked_by']) -join ', ') + '; superseded_by: ' + (@($ap['superseded_by']) -join ', '))
    foreach ($r in $ap['residual_limitations']) { [void]$l.Add('- limitation: ' + (ConvertTo-ChkMdCell $r)) }
    [void]$l.Add('')
    [void]$l.Add('## Policy status reasons')
    foreach ($r in $p['status_reasons']) { [void]$l.Add('- ' + (ConvertTo-ChkMdCell $r)) }
    if (@($p['scope_issues']).Count -gt 0) {
        [void]$l.Add('')
        [void]$l.Add('## Policy scope issues')
        foreach ($r in $p['scope_issues']) { [void]$l.Add('- ' + (ConvertTo-ChkMdCell $r)) }
    }
    [void]$l.Add('')
    [void]$l.Add('## Findings')
    [void]$l.Add('')
    [void]$l.Add('| Rule | Subject | Reference | Mandatory | Result | Severity | Expected | Observed | Expected SHA | Observed SHA | Review | Reason |')
    [void]$l.Add('|---|---|---|---|---|---|---|---|---|---|---|---|')
    foreach ($f in $Model['findings']) {
        $cells = @($f['subject'], $f['reference'], $f['mandatory'], $f['check_result'], $f['severity'], $f['expected_condition'], $f['observed_result'], $f['expected_sha'], $f['observed_sha'], $f['review']['resolution'], $f['reason'])
        [void]$l.Add('| ' + $f['rule_id'] + ' | ' + (($cells | ForEach-Object { ConvertTo-ChkMdCell $_ }) -join ' | ') + ' |')
    }
    [void]$l.Add('')
    [void]$l.Add('## Evidence summary')
    [void]$l.Add('')
    [void]$l.Add('Requests: ' + $Model['raw_evidence_summary']['request_count'] + '; retries: ' + $Model['raw_evidence_summary']['retry_count'] + '.')
    foreach ($e in $Model['raw_evidence_summary']['requests']) { [void]$l.Add('- ' + (ConvertTo-ChkMdCell ($e['method'] + ' ' + $e['url'] + ' -> ' + $e['status'] + ' (' + $e['kind'] + ', attempts ' + $e['attempts'] + ')'))) }
    [void]$l.Add('')
    return ($l -join "`n")
}

function Write-ChkReport {
    # Completion protocol: report.md, then manifest.json (hashes computed from the in-memory bytes), then
    # report.json LAST. report.json is the completion marker: if any earlier write fails, no report.json (and so
    # no COMPLETE/PASS report) exists. All writes are create-new; nothing is overwritten, renamed or deleted.
    param([string]$RunDirectory, $Model, [scriptblock]$Writer)
    if (-not $Writer) { $Writer = { param($Path, $Bytes) Write-ChkNewFile -Path $Path -Bytes $Bytes } }
    $enc = New-Object System.Text.UTF8Encoding($false)
    $jsonBytes = $enc.GetBytes((ConvertTo-ChkJson $Model))
    $mdBytes = $enc.GetBytes((ConvertTo-ChkMarkdown $Model))
    $files = New-Object System.Collections.ArrayList
    [void]$files.Add([ordered]@{ name = 'report.json'; bytes = $jsonBytes.Length; sha256 = (Get-ChkSha256Hex $jsonBytes) })
    [void]$files.Add([ordered]@{ name = 'report.md'; bytes = $mdBytes.Length; sha256 = (Get-ChkSha256Hex $mdBytes) })
    $manifest = [ordered]@{ schema_version = $script:ChkSchemaVersion; run_id = $Model['run_id']; completion_marker = 'report.json (written last)'; files = $files }
    $manifestBytes = $enc.GetBytes((ConvertTo-Json -InputObject $manifest -Depth 6))
    & $Writer (Join-Path $RunDirectory 'report.md') $mdBytes
    & $Writer (Join-Path $RunDirectory 'manifest.json') $manifestBytes
    & $Writer (Join-Path $RunDirectory 'report.json') $jsonBytes
}

function Write-ChkIncomplete {
    # Best-effort diagnostic after exit 5: never PASS, never COMPLETE. Uses create-new only.
    param([string]$RunDirectory, [string]$RunId, [string]$Reason, [string[]]$Secrets)
    try {
        $d = [ordered]@{
            schema_version = $script:ChkSchemaVersion; run_id = $RunId; report_status = 'INCOMPLETE'; policy_status = 'UNVERIFIED'; exit_code = 5
            reason = (Protect-ChkText -Text $Reason -Secrets $Secrets)
            note = 'This run did not complete. Do not rely on any other file in this directory as a verification result.'
            authority_notice = (Get-ChkAuthorityNotice)
        }
        Write-ChkNewFile -Path (Join-Path $RunDirectory 'INCOMPLETE.json') -Bytes ((New-Object System.Text.UTF8Encoding($false)).GetBytes((ConvertTo-Json -InputObject $d -Depth 4)))
        return $true
    }
    catch { return $false }
}

function Get-ChkUsage {
    return @(
        'Checker v1 - read-only GitHub consistency CLI (Windows PowerShell 5.1)',
        '',
        'Usage: Invoke-Checker.ps1 -Repository <owner/repo> -IssueNumber <n> -ApprovedBaselineSha <40-hex> -PolicyScope <json> [-PullRequestNumber <n>] [-OutputRoot <dir>] [-Help]',
        '',
        '  -PolicyScope   Policy scope JSON passed directly (no config file): policy_source, policy_version, founder_approval,',
        '                 repository, work_item, baseline_sha, val_rules, mandatory_rules, applicability, allowlist_source, mandatory_checks.',
        '                 founder_approval.reference must be an unedited same-repository comment by the approver, created at approved_at,',
        '                 naming decision_id and policy_version and containing the lines',
        '                   policy_content_sha256: <canonical policy digest without founder_approval; shown in every report>',
        '                   issue_body_sha256: <SHA-256 of the Issue body that holds the allowlist>',
        '                 mandatory_checks[]: name, kind (workflow|check), mandatory, expected_sha (40-hex, never inferred) and',
        "                 mandatory_source {type:'branch_rules',branch,context} or {type:'founder_approval'} (comment line 'mandatory_check: <name>').",
        '  -OutputRoot    Directory outside the repository. Default: %LOCALAPPDATA%\TechMaster-Deploy\Checker\Runs\',
        '                 Each run creates a new unique sub-directory; existing data is never overwritten, appended, truncated or deleted.',
        '',
        ('Authentication: fine-grained read-only token in the process environment variable ' + $script:ChkTokenVariable + ' (never a CLI argument).'),
        '',
        'Exit codes: 0 PASS | 1 CONFLICT | 2 STALE | 3 UNVERIFIED | 4 invalid CLI/policy input | 5 unsafe output or operational failure.',
        (Get-ChkAuthorityNotice)
    )
}

function Invoke-ChkMain {
    [CmdletBinding()]
    param(
        [string]$Repository, [string]$IssueNumber, [string]$ApprovedBaselineSha, [string]$PolicyScope,
        [string]$PullRequestNumber, [string]$OutputRoot, [switch]$Help,
        [scriptblock]$Transport, [scriptblock]$Delay, [scriptblock]$Clock, [string]$RunId,
        [string[]]$RepositoryRoots, [string]$ScriptRoot, [scriptblock]$FileWriter
    )
    $lines = New-Object System.Collections.ArrayList
    $out = @{ ExitCode = 5; ConsoleLines = $lines; RunDirectory = $null; Model = $null }
    $token = [Environment]::GetEnvironmentVariable($script:ChkTokenVariable)
    $secrets = @($token)
    if ($Help) { foreach ($u in (Get-ChkUsage)) { [void]$lines.Add($u) }; $out.ExitCode = 0; return $out }

    # ---- CLI validation (exit 4; never PASS)
    $problems = New-Object System.Collections.ArrayList
    if ($Repository -cnotmatch '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$') { [void]$problems.Add('-Repository must be owner/repo.') }
    $issueInt = 0
    if ($IssueNumber -cnotmatch '^[1-9][0-9]{0,8}$') { [void]$problems.Add('-IssueNumber must be a positive integer.') } else { $issueInt = [int]$IssueNumber }
    $baseSha = ([string]$ApprovedBaselineSha).ToLowerInvariant()
    if (-not (Test-ChkSha $baseSha)) { [void]$problems.Add('-ApprovedBaselineSha must be a 40-character hexadecimal SHA (it is never inferred from main).') }
    if ([string]::IsNullOrWhiteSpace($PolicyScope)) { [void]$problems.Add('-PolicyScope (JSON) is required.') }
    $prInt = $null
    if (-not [string]::IsNullOrEmpty($PullRequestNumber)) {
        if ($PullRequestNumber -cnotmatch '^[1-9][0-9]{0,8}$') { [void]$problems.Add('-PullRequestNumber must be a positive integer.') } else { $prInt = [int]$PullRequestNumber }
    }
    if (-not [string]::IsNullOrEmpty($RunId) -and $RunId -cnotmatch '^[A-Za-z0-9]{8,32}$') { [void]$problems.Add('RunId must be 8-32 alphanumeric characters.') }
    if ($problems.Count -gt 0) {
        foreach ($p in $problems) { [void]$lines.Add('ERROR: ' + (Protect-ChkText -Text $p -Secrets $secrets)) }
        [void]$lines.Add('No report was written. Use -Help for usage.')
        $out.ExitCode = 4
        return $out
    }

    $clockSb = $Clock
    if (-not $clockSb) { $clockSb = { [datetime]::UtcNow } }
    if ([string]::IsNullOrEmpty($RunId)) { $RunId = [Guid]::NewGuid().ToString('N').Substring(0, 12) }
    $now = [datetime](& $clockSb)
    $runName = 'run-' + $now.ToUniversalTime().ToString("yyyyMMdd'T'HHmmss'Z'", [System.Globalization.CultureInfo]::InvariantCulture) + '-' + $RunId

    # ---- output isolation first: collision/unsafe path stops before any network call (exit 5)
    $roots = $RepositoryRoots
    if ($null -eq $roots) { $roots = Get-ChkRepositoryRoots -Start @($ScriptRoot, (Get-Location).Path) }
    $runDir = $null
    try { $runDir = New-ChkRunDirectory -OutputRoot $OutputRoot -RunName $runName -RepositoryRoots $roots }
    catch {
        [void]$lines.Add('ERROR: unsafe or unavailable output location: ' + (Protect-ChkText -Text $_.Exception.Message -Secrets $secrets))
        [void]$lines.Add('No report was written; no existing data was modified.')
        $out.ExitCode = 5
        return $out
    }
    $out.RunDirectory = $runDir

    $ctx = New-ChkContext -Token $token -Transport $Transport -Delay $Delay -Clock $clockSb
    $run = @{
        Repository = $Repository; IssueNumber = $issueInt; PrNumber = $prInt; Baseline = $baseSha; Ctx = $ctx
        Cache = @{}; Findings = (New-Object System.Collections.ArrayList); ScopeIssues = (New-Object System.Collections.ArrayList)
        Policy = $null; PolicySha = $null; ValRules = @(); MandatoryRules = @()
        Provenance = [ordered]@{
            policy_text_sha256 = $null; policy_content_sha256 = $null; policy_version = $null
            approval = [ordered]@{ comment_id = $null; author = $null; created_at = $null; updated_at = $null; body_sha256 = $null; approved_policy_content_sha256 = $null; approved_issue_body_sha256 = $null; verified = $false
                status = 'UNVERIFIED'; account_verified = $false; decision_maker_verification = 'NOT_ESTABLISHED_SHARED_ACCOUNT'
                actor_id = $null; actor_login = $null; actor_type = $null; revoked_by = @(); superseded_by = @(); replacement_comment_id = $null; ignored_events = @()
                scan = [ordered]@{ thread_number = $null; complete = $false; truncated = $false; pages_read = 0; comments_read = 0; max_comments = $script:ChkMaxCommentsScanned; started_at = $null; completed_at = $null }
                residual_limitations = @(
                    'GitHub REST does not show deleted comments; a deleted REVOKE or SUPERSEDE cannot be detected.',
                    'GitHub REST does not show earlier versions of an edited comment.',
                    'The scan covers only the conversation thread of the approval, and only the time window between started_at and completed_at.') }
            allowlist_source = [ordered]@{ issue_number = $null; expected_body_sha256 = $null; observed_body_sha256 = $null; status = 'NOT_CHECKED' }
        }
    }

    $parsed = ConvertFrom-ChkPolicy -Json $PolicyScope -Repository $Repository -IssueNumber $issueInt -BaselineSha $baseSha
    $run.Policy = $parsed.Policy; $run.PolicySha = $parsed.Sha256
    $run.Provenance['policy_text_sha256'] = $parsed.Sha256
    $run.Provenance['policy_content_sha256'] = $parsed.ContentSha256
    $run.Provenance['policy_version'] = [string](Get-ChkProp $parsed.Policy 'policy_version')
    if (-not $parsed.Valid) {
        foreach ($e in $parsed.Errors) { [void]$lines.Add('ERROR: ' + (Protect-ChkText -Text ([string]$e) -Secrets $secrets)) }
        foreach ($e in $parsed.Errors) { [void]$run.ScopeIssues.Add([string]$e) }
        $model = New-ChkResultModel -Run $run -ReportStatus 'INCOMPLETE' -PolicyStatus 'UNVERIFIED' -StatusReasons @('Invalid policy input; the policy was not evaluated and no policy assessment was made.') -RunId $RunId
        $out.Model = $model
        try { Write-ChkReport -RunDirectory $runDir -Model $model -Writer $FileWriter; [void]$lines.Add('Diagnostic (INCOMPLETE) report: ' + $runDir) }
        catch { [void]$lines.Add('Diagnostic report could not be written safely: ' + (Protect-ChkText -Text $_.Exception.Message -Secrets $secrets)) }
        $out.ExitCode = 4
        return $out
    }
    foreach ($s in $parsed.ScopeIssues) { [void]$run.ScopeIssues.Add([string]$s) }
    $run.ValRules = @($run.Policy.val_rules | ForEach-Object { [string]$_ })
    $run.MandatoryRules = @(@(Get-ChkProp $run.Policy 'mandatory_rules') | Where-Object { $null -ne $_ } | ForEach-Object { [string]$_ })

    try {
        [void](Get-ChkRepoProbe $run)
        Test-ChkFounderApproval $run
        Test-ChkAllowlistProvenance $run
        foreach ($rule in $script:ChkRuleIds) {
            if ($run.ValRules -ccontains $rule) { Invoke-ChkRule -Run $run -RuleId $rule }
        }
        $emptyProven = $false
        if ($run.MandatoryRules.Count -eq 0) {
            $emptyProven = (@($script:ChkRuleIds | Where-Object { $r = $_; @($run.Findings | Where-Object { $_.rule_id -ceq $r -and $_.check_result -ceq 'NOT_APPLICABLE' }).Count -gt 0 }).Count -eq $script:ChkRuleIds.Count)
        }
        $status = Get-ChkPolicyStatus -Findings $run.Findings.ToArray() -MandatoryRules $run.MandatoryRules -ScopeIssues $run.ScopeIssues.ToArray() -EmptySetProven $emptyProven
        $model = New-ChkResultModel -Run $run -ReportStatus 'COMPLETE' -PolicyStatus $status.Status -StatusReasons $status.Reasons -RunId $RunId
        $out.Model = $model
        Write-ChkReport -RunDirectory $runDir -Model $model -Writer $FileWriter
    }
    catch {
        $msg = Protect-ChkText -Text $_.Exception.Message -Secrets $secrets
        [void]$lines.Add('ERROR: operational failure: ' + $msg)
        $diag = Write-ChkIncomplete -RunDirectory $runDir -RunId $RunId -Reason $msg -Secrets $secrets
        $out.Model = $null
        [void]$lines.Add('Run directory is INCOMPLETE; no verification result is available and nothing in it may be relied on (diagnostic written: ' + $diag + '): ' + $runDir)
        $out.ExitCode = 5
        return $out
    }
    $out.ExitCode = Get-ChkExitCode $status.Status
    [void]$lines.Add('Checker v1 | run ' + $RunId + ' | ' + $Repository + ' | issue #' + $issueInt)
    foreach ($f in $run.Findings) { [void]$lines.Add('  ' + $f['rule_id'] + ' [' + $f['check_result'] + '] ' + (Protect-ChkText -Text ([string]$f['subject']) -Secrets $secrets)) }
    [void]$lines.Add('policy_status: ' + $status.Status + ' (exit ' + $out.ExitCode + ')')
    [void]$lines.Add('report: ' + $runDir)
    [void]$lines.Add((Get-ChkAuthorityNotice))
    return $out
}
