<# RG-02: release candidate and provenance checks. Never pushes, tags or publishes.
   Candidate       build payload + canonical manifest + detached SHA-256 from one commit
   VerifyCandidate check a candidate folder against an expected manifest digest
   VerifyPublished check a commit's payload against an approved manifest
   VerifyIndex     require update-source.json to equal the generator output, byte for byte as git stores it #>
param(
    [Parameter(Mandatory = $true)][ValidateSet('Candidate', 'VerifyCandidate', 'VerifyPublished', 'VerifyIndex')][string]$Mode,
    [string]$RepoRoot = '',
    [string]$SourceCommit = '',
    [string]$ReleaseVersion = '',
    [string]$CandidateDirectory = '',
    [string]$ExpectedDigest = '',
    [string]$PublishedCommit = ''
)
$ErrorActionPreference = 'Stop'
if (-not $RepoRoot) { $RepoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot) }
$RepoRoot = [IO.Path]::GetFullPath($RepoRoot)

# Read git output as bytes: the PowerShell pipeline would re-encode file content.
function Invoke-GitBytes([string]$arguments) {
    $info = New-Object Diagnostics.ProcessStartInfo
    $info.FileName = 'git'
    $info.Arguments = '-C "' + $RepoRoot + '" ' + $arguments
    $info.UseShellExecute = $false
    $info.RedirectStandardOutput = $true
    $process = [Diagnostics.Process]::Start($info)
    $memory = New-Object IO.MemoryStream
    try {
        $process.StandardOutput.BaseStream.CopyTo($memory)
        $process.WaitForExit()
        if ($process.ExitCode -ne 0) { throw "git failed ($($process.ExitCode)): $arguments" }
        return ,$memory.ToArray()
    } finally { $memory.Dispose(); $process.Dispose() }
}

function Get-GitText([string]$arguments) {
    [byte[]]$bytes = Invoke-GitBytes $arguments
    return [Text.Encoding]::UTF8.GetString($bytes)
}

function Get-Sha256([byte[]]$bytes) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($sha.ComputeHash($bytes))).Replace('-', '').ToLowerInvariant() }
    finally { $sha.Dispose() }
}

function Assert-Commit([string]$commit) {
    if ($commit -cnotmatch '^[0-9a-f]{40}$') { throw 'A full 40-character lowercase commit SHA is required.' }
    if ((Get-GitText "cat-file -t $commit").Trim() -cne 'commit') { throw "Not a commit: $commit" }
}

# Git paths are case-sensitive, Windows names are not by default. Reject exact duplicates and any
# file or folder that differs only by case, instead of letting one entry overwrite another.
function Assert-NoPathCollision([string[]]$paths) {
    $exact = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    $folded = New-Object 'Collections.Generic.Dictionary[string,object]' ([StringComparer]::OrdinalIgnoreCase)
    foreach ($path in $paths) {
        if (-not $path) { throw 'Empty path.' }
        if (-not $exact.Add($path)) { throw "Duplicate path: '$path'" }
        $parts = $path.Split('/')
        $prefix = ''
        for ($i = 0; $i -lt $parts.Length; $i++) {
            if ($i) { $prefix += '/' + $parts[$i] } else { $prefix = $parts[0] }
            $isFile = $i -eq $parts.Length - 1
            $known = $null
            if (-not $folded.TryGetValue($prefix, [ref]$known)) {
                $folded.Add($prefix, [pscustomobject]@{ name = $prefix; isFile = $isFile; path = $path })
            } elseif (-not [string]::Equals($known.name, $prefix, [StringComparison]::Ordinal) -or $known.isFile -or $isFile) {
                throw "Windows path collision: '$($known.path)' and '$path'"
            }
        }
    }
}

# Payload = update-source.json plus every tracked path the updater accepts. The rule is
# taken from Assert-DeployPath at $definitionCommit, so it cannot drift from the updater.
function Get-PayloadEntries([string]$commit, [string]$definitionCommit) {
    $source = (Get-GitText "cat-file blob ${definitionCommit}:App/Update.Core.ps1").TrimStart([char]0xfeff)
    $errors = $null; $tokens = $null
    $ast = [Management.Automation.Language.Parser]::ParseInput($source, [ref]$tokens, [ref]$errors)
    $found = @($ast.FindAll({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -ceq 'Assert-DeployPath' }, $true))
    if ($errors.Count -or $found.Count -ne 1) { throw 'Cannot read Assert-DeployPath from the approved commit.' }
    . ([scriptblock]::Create($found[0].Extent.Text))

    $records = @(foreach ($record in ((Get-GitText "ls-tree -r -z --full-tree $commit") -split [char]0)) {
        if (-not $record) { continue }
        if ($record -cnotmatch '^(\d{6}) (\w+) ([0-9a-f]{40})\t(.+)$') { throw 'Unexpected ls-tree record.' }
        [pscustomobject]@{ mode = $Matches[1]; type = $Matches[2]; blob = $Matches[3]; path = $Matches[4] }
    })
    # The whole tree is checked: a release commit must be checkable out on Windows.
    Assert-NoPathCollision @($records | ForEach-Object { $_.path })

    $entries = New-Object 'Collections.Generic.Dictionary[string,object]' ([StringComparer]::Ordinal)
    foreach ($record in $records) {
        $path = $record.path
        if ($path -cne 'update-source.json') {
            # A rejected path is not payload; a broken rule must stop the build, not drop files.
            try { Assert-DeployPath $path }
            catch [Management.Automation.CommandNotFoundException] { throw }
            catch { continue }
        }
        if ($record.type -cne 'blob' -or $record.mode -cnotin '100644', '100755') { throw "Unsupported payload entry: $path ($($record.mode))" }
        $entries.Add($path, $record)
    }
    $names = New-Object string[] $entries.Count
    $entries.Keys.CopyTo($names, 0)
    [Array]::Sort($names, [StringComparer]::Ordinal)
    foreach ($name in $names) { $entries[$name] }
}

function Read-ApprovedManifest {
    if ($ExpectedDigest -cnotmatch '^[0-9a-f]{64}$') { throw 'An expected manifest SHA-256 digest is required.' }
    [byte[]]$bytes = [IO.File]::ReadAllBytes((Join-Path $CandidateDirectory 'manifest.json'))
    if ((Get-Sha256 $bytes) -cne $ExpectedDigest) { throw 'Manifest digest does not match the expected digest.' }
    $manifest = [Text.Encoding]::UTF8.GetString($bytes) | ConvertFrom-Json
    Assert-NoPathCollision @($manifest.files | ForEach-Object { $_.path })
    return $manifest
}

if ($Mode -eq 'Candidate') {
    Assert-Commit $SourceCommit
    $version = (Get-GitText "cat-file blob ${SourceCommit}:version.txt").TrimStart([char]0xfeff).Trim()
    if ($version -cnotmatch '^\d+\.\d+\.\d+\.\d+$') { throw 'version.txt at the source commit is invalid.' }
    if ($ReleaseVersion -cne $version) { throw "Release version '$ReleaseVersion' does not match version.txt '$version'." }
    if (-not $CandidateDirectory -or (Test-Path -LiteralPath $CandidateDirectory)) { throw 'CandidateDirectory must be a new folder.' }
    $CandidateDirectory = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($CandidateDirectory)

    $files = @()
    foreach ($entry in @(Get-PayloadEntries $SourceCommit $SourceCommit)) {
        [byte[]]$bytes = Invoke-GitBytes "cat-file blob $($entry.blob)"
        $target = Join-Path (Join-Path $CandidateDirectory 'payload') $entry.path
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $target))
        [IO.File]::WriteAllBytes($target, $bytes)
        # Paths passed Assert-DeployPath, so they contain no quote, backslash or control character.
        $files += '{"path":"' + $entry.path + '","mode":"' + $entry.mode + '","size":' + $bytes.Length + ',"sha256":"' + (Get-Sha256 $bytes) + '"}'
    }
    if (-not $files.Count) { throw 'The payload is empty.' }
    $json = '{"schema":1,"product":"TechMaster.Deploy","sourceCommit":"' + $SourceCommit + '","releaseVersion":"' + $version +
        '","target":{"branch":"release","tag":"v' + $version + '"},"files":[' + ($files -join ',') + ']}' + "`n"
    [byte[]]$manifest = (New-Object Text.UTF8Encoding($false)).GetBytes($json)
    [IO.File]::WriteAllBytes((Join-Path $CandidateDirectory 'manifest.json'), $manifest)
    $digest = Get-Sha256 $manifest
    [IO.File]::WriteAllText((Join-Path $CandidateDirectory 'manifest.sha256'), $digest + "`n")
    return $digest
}

if ($Mode -eq 'VerifyCandidate') {
    $CandidateDirectory = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($CandidateDirectory)
    $manifest = Read-ApprovedManifest
    $payload = Join-Path $CandidateDirectory 'payload'
    $actual = New-Object 'Collections.Generic.Dictionary[string,object]' ([StringComparer]::Ordinal)
    foreach ($file in [IO.Directory]::GetFiles($payload, '*', [IO.SearchOption]::AllDirectories)) {
        $actual.Add($file.Substring($payload.Length + 1).Replace('\', '/'), $file)
    }
    if ($actual.Count -ne @($manifest.files).Count) { throw 'Candidate has missing or extra files.' }
    foreach ($item in $manifest.files) {
        if (-not $actual.ContainsKey($item.path)) { throw "Candidate is missing: $($item.path)" }
        [byte[]]$bytes = [IO.File]::ReadAllBytes($actual[$item.path])
        if ($bytes.Length -ne [long]$item.size -or (Get-Sha256 $bytes) -cne $item.sha256) { throw "Candidate content differs: $($item.path)" }
    }
    return
}

if ($Mode -eq 'VerifyPublished') {
    $CandidateDirectory = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($CandidateDirectory)
    $manifest = Read-ApprovedManifest
    Assert-Commit $PublishedCommit
    Assert-Commit $manifest.sourceCommit
    $published = New-Object 'Collections.Generic.Dictionary[string,object]' ([StringComparer]::Ordinal)
    foreach ($entry in @(Get-PayloadEntries $PublishedCommit $manifest.sourceCommit)) { $published.Add($entry.path, $entry) }
    if ($published.Count -ne @($manifest.files).Count) { throw 'Published commit has missing or extra payload files.' }
    foreach ($item in $manifest.files) {
        $entry = $null
        if (-not $published.TryGetValue($item.path, [ref]$entry)) { throw "Published commit is missing: $($item.path)" }
        [byte[]]$bytes = Invoke-GitBytes "cat-file blob $($entry.blob)"
        if ($entry.mode -cne $item.mode -or $bytes.Length -ne [long]$item.size -or (Get-Sha256 $bytes) -cne $item.sha256) {
            throw "Published content differs: $($item.path)"
        }
    }
    return
}

# VerifyIndex: compare what git would store, then put the working file back.
$index = Join-Path $RepoRoot 'update-source.json'
$committed = (Get-GitText 'rev-parse HEAD:update-source.json').Trim()
[byte[]]$original = [IO.File]::ReadAllBytes($index)
try {
    & (Join-Path $RepoRoot 'App/Build-UpdateIndex.ps1')
    $generated = (Get-GitText 'hash-object --path=update-source.json update-source.json').Trim()
} finally { [IO.File]::WriteAllBytes($index, $original) }
if ($generated -cne $committed) {
    throw "update-source.json is not byte-identical to the generator output (committed $committed, generated $generated). Regenerate it with Windows PowerShell 5.1 in the same PR; nothing is committed automatically."
}
Write-Host 'update-source.json is byte-identical to the generator output.'
