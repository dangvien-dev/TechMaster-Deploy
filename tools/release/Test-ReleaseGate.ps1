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

# Commit a tree with extra entries through a private index, so case-only paths never touch NTFS.
function New-TreeCommit([string]$base, [string[]]$paths, [string]$mode = '100644', [string]$blob = '') {
    if (-not $blob) { $blob = (& git -C $repo rev-parse "${base}:App/Sample.ps1").Trim() }
    $env:GIT_INDEX_FILE = Join-Path $work ('index-' + [guid]::NewGuid().ToString('N'))
    try {
        & git -C $repo read-tree $base
        foreach ($path in $paths) {
            & git -C $repo update-index --add --cacheinfo "$mode,$blob,$path"
            if ($LASTEXITCODE -ne 0) { throw "Cannot add fixture entry $path" }
        }
        $tree = (& git -C $repo write-tree).Trim()
        return (& git -C $repo -c user.name=rg02 -c user.email=rg02@example.invalid commit-tree $tree -p $base -m fixture).Trim()
    } finally { Remove-Item Env:GIT_INDEX_FILE }
}
function New-Candidate([string]$commit, [string]$directory) {
    return & $tool -Mode Candidate -RepoRoot $repo -SourceCommit $commit -ReleaseVersion '1.2.3.4' -CandidateDirectory $directory
}
function Assert-BuildRejected([string]$commit, [string]$pattern, [string]$name) {
    $directory = Join-Path $work ('rejected-' + [guid]::NewGuid().ToString('N'))
    Assert-Fails { New-Candidate $commit $directory } $pattern $name
    Assert (-not (Test-Path -LiteralPath $directory)) "$name leaves no artifact"
}

try {
    [void][IO.Directory]::CreateDirectory((Join-Path $repo 'App'))
    & git -C $repo init -q
    & git -C $repo config core.ignorecase false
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

    # AC5: Git path identity and Windows collisions.
    $collision = New-TreeCommit $source @('App/sample.ps1')
    $listed = @(& git -C $repo ls-tree -r --name-only $collision)
    Assert ($listed -ccontains 'App/Sample.ps1' -and $listed -ccontains 'App/sample.ps1') 'fixture tree holds both spellings'
    Assert-BuildRejected $collision "Windows path collision: 'App/Sample\.ps1' and 'App/sample\.ps1'" 'case-only file collision is rejected'
    $hidden = New-TreeCommit $source @('App/SAMPLE.ps1')
    Assert-Fails { & $tool -Mode VerifyPublished -RepoRoot $repo -CandidateDirectory $first -ExpectedDigest $digest -PublishedCommit $hidden } 'Windows path collision' 'published case-only extra file is rejected'
    Assert-BuildRejected (New-TreeCommit $source @('App/Module/Tool.ps1', 'App/module/Other.ps1')) 'Windows path collision' 'case-only directory collision is rejected'
    Assert-BuildRejected (New-TreeCommit $source @('app/Other.ps1')) 'Windows path collision' 'case-only payload folder collision is rejected'

    $many = New-TreeCommit $source @('App/Sample2.ps1', 'App/Sample.cs', 'Office/Sample.ps1')
    $manyDirectory = Join-Path $work 'many'
    $manyDigest = New-Candidate $many $manyDirectory
    $manyPaths = @((Get-Content -LiteralPath (Join-Path $manyDirectory 'manifest.json') -Raw | ConvertFrom-Json).files | ForEach-Object { $_.path })
    $expected = 'App/Build-UpdateIndex.ps1|App/Sample.cs|App/Sample.ps1|App/Sample2.ps1|App/Update.Core.ps1|Office/Sample.ps1|update-source.json|version.txt'
    Assert (($manyPaths -join '|') -ceq $expected) 'manifest lists every payload path exactly'
    & $tool -Mode VerifyCandidate -RepoRoot $repo -CandidateDirectory $manyDirectory -ExpectedDigest $manyDigest
    Pass 'valid multi-file candidate verifies'

    $manifestPath = Join-Path $manyDirectory 'manifest.json'
    $valid = [IO.File]::ReadAllText($manifestPath)
    $entry = [regex]::Match($valid, '\{"path":"App/Sample\.ps1"[^}]*\}').Value
    foreach ($case in @(
            @{ name = 'exact duplicate manifest path'; extra = $entry; pattern = 'Duplicate path' },
            @{ name = 'case-only duplicate manifest path'; extra = $entry.Replace('App/Sample.ps1', 'App/sample.ps1'); pattern = 'Windows path collision' })) {
        [IO.File]::WriteAllText($manifestPath, $valid.Replace($entry, "$entry,$($case.extra)"))
        $bad = (Get-FileHash -LiteralPath $manifestPath -Algorithm SHA256).Hash.ToLowerInvariant()
        Assert-Fails { & $tool -Mode VerifyCandidate -RepoRoot $repo -CandidateDirectory $manyDirectory -ExpectedDigest $bad } $case.pattern "$($case.name) fails candidate check"
        Assert-Fails { & $tool -Mode VerifyPublished -RepoRoot $repo -CandidateDirectory $manyDirectory -ExpectedDigest $bad -PublishedCommit $many } $case.pattern "$($case.name) fails published check"
    }

    Assert-BuildRejected (New-TreeCommit $source @('App/Link.ps1') '120000') 'Unsupported payload entry' 'symlink payload entry is rejected'
    $brokenRule = Join-Path $work 'broken-rule.ps1'
    [IO.File]::WriteAllText($brokenRule, 'function Assert-DeployPath([string]$path) { Invoke-MissingHelper $path }')
    $brokenBlob = (& git -C $repo hash-object -w --no-filters $brokenRule).Trim()
    Assert-BuildRejected (New-TreeCommit $source @('App/Update.Core.ps1') '100644' $brokenBlob) 'Invoke-MissingHelper' 'broken path rule does not silently drop files'

    $childDirectory = Join-Path $work 'child'
    $childOutput = & {
        $ErrorActionPreference = 'Continue'
        powershell.exe -NoProfile -ExecutionPolicy Bypass -File $tool -Mode Candidate -RepoRoot $repo -SourceCommit $collision -ReleaseVersion '1.2.3.4' -CandidateDirectory $childDirectory 2>&1
    }
    $childCode = $LASTEXITCODE
    $childText = (@($childOutput) | ForEach-Object { "$_" }) -join ''
    Assert ($childCode -ne 0 -and $childText -match 'collision' -and -not (Test-Path -LiteralPath $childDirectory)) 'rejected build exits non-zero without an artifact'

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
    & git -C $repo rm -q -- App/Added.ps1
    & (Join-Path $repo 'App/Build-UpdateIndex.ps1')
    [IO.File]::AppendAllText((Join-Path $repo 'update-source.json'), "`n")
    [void](Save-Commit 'reformatted index')
    & (Join-Path $repo 'App/Build-UpdateIndex.ps1') -Check
    & git -C $repo checkout -q -- update-source.json
    Assert-Fails { & $tool -Mode VerifyIndex -RepoRoot $repo } 'not byte-identical' 'reformatted index that passes -Check fails'

    $workflow = [IO.File]::ReadAllText((Join-Path $root '.github/workflows/windows-smoke.yml'))
    Assert ($workflow -match '(?m)^permissions:\r?\n  contents: read\r?$') 'workflow default is read-only'
    Assert ($workflow -notmatch ':\s*write\b') 'no job holds a write permission'
    Assert ($workflow -notmatch 'git\s+(?:(?:-C|-c|--git-dir|--work-tree)(?:\s+|=)(?:"[^"]*"|''[^'']*''|\S+)\s+|--\S+\s+)*(add|commit|push|tag|update-ref|branch|fetch|merge|reset)\b') 'workflow cannot mutate refs'
    foreach ($sample in 'git push origin main', 'git -C repo push', 'git -c user.name=x -C ../r commit -m x', 'git --git-dir=.git tag v1', 'git -C "a b" update-ref refs/heads/x HEAD') {
        Assert ($sample -match 'git\s+(?:(?:-C|-c|--git-dir|--work-tree)(?:\s+|=)(?:"[^"]*"|''[^'']*''|\S+)\s+|--\S+\s+)*(add|commit|push|tag|update-ref|branch|fetch|merge|reset)\b') "ref-mutation detector flags: $sample"
    }
    Assert ([regex]::Matches($workflow, 'actions/checkout@').Count -eq [regex]::Matches($workflow, 'persist-credentials: false').Count) 'checkout keeps no token'

    # Completeness on the real repository, not only on the fixture.
    $realHead = (& git -C $root rev-parse HEAD).Trim()
    $realVersion = [IO.File]::ReadAllText((Join-Path $root 'version.txt')).Trim()
    $real = Join-Path $work 'real'
    $realDigest = & $tool -Mode Candidate -RepoRoot $root -SourceCommit $realHead -ReleaseVersion $realVersion -CandidateDirectory $real
    $realPaths = @((Get-Content -LiteralPath (Join-Path $real 'manifest.json') -Raw | ConvertFrom-Json).files | ForEach-Object { $_.path })
    $indexPaths = @((Get-Content -LiteralPath (Join-Path $root 'update-source.json') -Raw | ConvertFrom-Json).files | ForEach-Object { $_.path })
    $missing = @($indexPaths | Where-Object { $realPaths -cnotcontains $_ })
    Assert ($indexPaths.Count -gt 0 -and -not $missing.Count -and $realPaths -ccontains 'update-source.json') "real repository manifest covers all $($indexPaths.Count) indexed files ($($realPaths.Count) entries)"
    & $tool -Mode VerifyPublished -RepoRoot $root -CandidateDirectory $real -ExpectedDigest $realDigest -PublishedCommit $realHead
    Pass 'real repository candidate verifies against its commit'

    Write-Host "Release gate tests passed: $script:passed"
} finally {
    if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
}
exit 0
