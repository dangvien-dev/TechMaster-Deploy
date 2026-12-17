# Focused tests for Build-ReleaseCandidate.ps1 and the development workflow. Uses a throwaway repository.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$tool = Join-Path $PSScriptRoot 'Build-ReleaseCandidate.ps1'
$work = Join-Path ([IO.Path]::GetTempPath()) ('rg02-' + [guid]::NewGuid().ToString('N'))
$repo = Join-Path $work 'repo'
$script:passed = 0

function Pass([string]$name) { $script:passed++; Write-Host "PASS $name" }
function Assert([bool]$condition, [string]$name) { if (-not $condition) { throw "FAIL $name" }; Pass $name }
function Assert-Fails([scriptblock]$action, [string]$pattern, [string]$name) {
    $message = ''
    try { & $action | Out-Null } catch { $message = $_.Exception.Message }
    if ($message -notmatch $pattern) { throw "FAIL $name (got: '$message')" }
    Pass $name
}
function Write-Fixture([string]$path, [string]$text) {
    $full = Join-Path $repo $path
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $full))
    [IO.File]::WriteAllText($full, $text)
}
function Save-Commit([string]$message) {
    & git -C $repo add -A
    & git -C $repo -c user.name=rg02 -c user.email=rg02@example.invalid commit -q --allow-empty -m $message
    if ($LASTEXITCODE -ne 0) { throw 'Fixture commit failed.' }
    return (& git -C $repo rev-parse HEAD).Trim()
}

try {
    [void][IO.Directory]::CreateDirectory((Join-Path $repo 'App'))
    & git -C $repo init -q
    foreach ($path in '.gitattributes', 'App/Update.Core.ps1', 'App/Build-UpdateIndex.ps1') {
        Copy-Item -LiteralPath (Join-Path $root $path) -Destination (Join-Path $repo $path)
    }
    Write-Fixture 'version.txt' "1.2.3.4`n"
    Write-Fixture 'App/Sample.ps1' "'sample'`n"
    Write-Fixture '_architect/note.md' "not payload`n"
    & (Join-Path $repo 'App/Build-UpdateIndex.ps1')
    $source = Save-Commit 'source'

    & $tool -Mode VerifyIndex -RepoRoot $repo
    Pass 'matching index is accepted'

    $first = Join-Path $work 'c1'; $second = Join-Path $work 'c2'
    $digest = & $tool -Mode Candidate -RepoRoot $repo -SourceCommit $source -ReleaseVersion '1.2.3.4' -CandidateDirectory $first
    $again = & $tool -Mode Candidate -RepoRoot $repo -SourceCommit $source -ReleaseVersion '1.2.3.4' -CandidateDirectory $second
    Assert ($digest -cmatch '^[0-9a-f]{64}$' -and $digest -ceq $again) 'manifest digest is deterministic'
    $paths = @((Get-Content -LiteralPath (Join-Path $first 'manifest.json') -Raw | ConvertFrom-Json).files | ForEach-Object { $_.path })
    Assert ($paths -ccontains 'update-source.json' -and $paths -ccontains 'App/Sample.ps1' -and $paths -cnotcontains '_architect/note.md' -and $paths -cnotcontains '.gitattributes') 'payload matches updater-consumed paths'
    & $tool -Mode VerifyCandidate -RepoRoot $repo -CandidateDirectory $first -ExpectedDigest $digest
    Pass 'untouched candidate verifies'
    & $tool -Mode VerifyPublished -RepoRoot $repo -CandidateDirectory $first -ExpectedDigest $digest -PublishedCommit $source
    Pass 'identical published commit verifies'

    Assert-Fails { & $tool -Mode Candidate -RepoRoot $repo -SourceCommit $source -ReleaseVersion '9.9.9.9' -CandidateDirectory (Join-Path $work 'c3') } 'does not match version' 'version mismatch fails'
    Assert-Fails { & $tool -Mode Candidate -RepoRoot $repo -SourceCommit 'HEAD' -ReleaseVersion '1.2.3.4' -CandidateDirectory (Join-Path $work 'c4') } '40-character' 'moving reference is refused'

    $sample = Join-Path $first 'payload/App/Sample.ps1'
    $saved = [IO.File]::ReadAllBytes($sample)
    [IO.File]::WriteAllText($sample, "'tampered'`n")
    Assert-Fails { & $tool -Mode VerifyCandidate -RepoRoot $repo -CandidateDirectory $first -ExpectedDigest $digest } 'content differs' 'changed payload byte fails'
    Remove-Item -LiteralPath $sample
    Assert-Fails { & $tool -Mode VerifyCandidate -RepoRoot $repo -CandidateDirectory $first -ExpectedDigest $digest } 'missing or extra' 'missing payload file fails'
    [IO.File]::WriteAllBytes($sample, $saved)
    [IO.File]::WriteAllText((Join-Path $first 'payload/App/Extra.ps1'), 'x')
    Assert-Fails { & $tool -Mode VerifyCandidate -RepoRoot $repo -CandidateDirectory $first -ExpectedDigest $digest } 'missing or extra' 'extra payload file fails'
    [IO.File]::AppendAllText((Join-Path $second 'manifest.json'), ' ')
    Assert-Fails { & $tool -Mode VerifyCandidate -RepoRoot $repo -CandidateDirectory $second -ExpectedDigest $digest } 'digest does not match' 'tampered manifest fails'

    Write-Fixture 'App/Sample.ps1' "'changed'`n"
    $changed = Save-Commit 'changed'
    Assert-Fails { & $tool -Mode VerifyPublished -RepoRoot $repo -CandidateDirectory $first -ExpectedDigest $digest -PublishedCommit $changed } 'content differs' 'changed published file fails'
    Assert-Fails { & $tool -Mode VerifyIndex -RepoRoot $repo } 'not byte-identical' 'stale index fails'
    Assert ((& git -C $repo rev-parse HEAD).Trim() -ceq $changed -and -not (& git -C $repo status --porcelain)) 'failed index check changes nothing'

    Write-Fixture 'App/Sample.ps1' "'sample'`n"
    Write-Fixture 'App/Added.ps1' "'added'`n"
    $extra = Save-Commit 'extra'
    Assert-Fails { & $tool -Mode VerifyPublished -RepoRoot $repo -CandidateDirectory $first -ExpectedDigest $digest -PublishedCommit $extra } 'missing or extra' 'partial or extended publication fails'

    # Same entries, different bytes: -Check accepts this, the byte comparison must not.
    Remove-Item -LiteralPath (Join-Path $repo 'App/Added.ps1')
    & (Join-Path $repo 'App/Build-UpdateIndex.ps1')
    [IO.File]::AppendAllText((Join-Path $repo 'update-source.json'), "`n")
    [void](Save-Commit 'reformatted index')
    & (Join-Path $repo 'App/Build-UpdateIndex.ps1') -Check
    & git -C $repo checkout -q -- update-source.json
    Assert-Fails { & $tool -Mode VerifyIndex -RepoRoot $repo } 'not byte-identical' 'reformatted index that passes -Check fails'

    $workflow = [IO.File]::ReadAllText((Join-Path $root '.github/workflows/windows-smoke.yml'))
    Assert ($workflow -match '(?m)^permissions:\r?\n  contents: read\r?$') 'workflow default is read-only'
    Assert ($workflow -notmatch ':\s*write\b') 'no job holds a write permission'
    Assert ($workflow -notmatch 'git\s+(add|commit|push|tag)\b') 'workflow cannot mutate refs'
    Assert ([regex]::Matches($workflow, 'actions/checkout@').Count -eq [regex]::Matches($workflow, 'persist-credentials: false').Count) 'checkout keeps no token'

    Write-Host "Release gate tests passed: $script:passed"
} finally {
    if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
}
exit 0
