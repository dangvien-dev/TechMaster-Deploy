$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$versionPath = Join-Path $root 'version.txt'
$changelogPath = Join-Path $root 'CHANGELOG.md'
$utf8 = [Text.UTF8Encoding]::new($false, $true)

function Assert-Metadata($condition, $message) {
    if (-not $condition) {
        throw "FAIL: $message"
    }

    Write-Host "PASS: $message"
}

$version = [IO.File]::ReadAllText(
    $versionPath, $utf8
).Trim()

$content = [IO.File]::ReadAllText(
    $changelogPath, $utf8
)

$lines = @($content -split '\r?\n')

Assert-Metadata (
    $version -match '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$'
) 'Version has four components'

Assert-Metadata (
    $lines[0] -match '^#[ \t]+\S'
) 'Changelog starts with a document heading'

Assert-Metadata (
    $content -notmatch '(?i)</?CodeBlock\b'
) 'Changelog contains no accidental CodeBlock tags'

$headings = @(
    $lines | Where-Object { $_ -match '^##\s+' }
)

Assert-Metadata (
    $headings.Count -gt 0
) 'Changelog contains release headings'

$versions = @()
$pattern = '^##\s+([0-9]+(?:\.[0-9]+){1,3})\s*[\u2014\u2013-]\s*\S.+$'

foreach ($heading in $headings) {
    if ($heading -notmatch $pattern) {
        throw "FAIL: Invalid release heading: $heading"
    }

    $versions += $Matches[1]
}

Write-Host 'PASS: All release headings are valid'

Assert-Metadata (
    $versions[0] -ceq $version
) 'Latest changelog entry matches version.txt'

$duplicates = @(
    $versions |
        Group-Object |
        Where-Object { $_.Count -gt 1 }
)

Assert-Metadata (
    $duplicates.Count -eq 0
) 'No duplicate release versions'

$latestVersion = [version]$version
$newer = @(
    $versions |
        Where-Object { [version]$_ -gt $latestVersion }
)

Assert-Metadata (
    $newer.Count -eq 0
) 'No release is newer than version.txt'

$inLatest = $false
$notes = 0

foreach ($line in $lines) {
    if ($line -match '^##\s+') {
        if ($inLatest) {
            break
        }

        $inLatest = $true
        continue
    }

    if ($inLatest -and $line -match '^\s*-\s+\S') {
        $notes++
    }
}

Assert-Metadata (
    $notes -gt 0
) 'Latest release contains release notes'

$progressPath = Join-Path $root 'PROGRESS.md'
$progress = [IO.File]::ReadAllText($progressPath, $utf8)
$progressLines = @($progress -split '\r?\n')
Assert-Metadata (
    $progressLines[0] -ceq '# Tiến độ TechMaster Deploy'
) 'Progress starts with its document heading'
$progressReleases = @(
    $progressLines | Where-Object { $_ -match '^## Phiên bản\s+' }
)
Assert-Metadata (
    $progressReleases.Count -gt 0
) 'Progress contains release entries'
$progressPattern = '^## Phiên bản ([0-9]+\.[0-9]+\.[0-9]+\.[0-9]+) \([0-9]{4}-[0-9]{2}-[0-9]{2}\)
Write-Host "Release headings: $($versions.Count)"
Write-Host 'RELEASE METADATA: PASS'

Assert-Metadata (
    $progressReleases[0] -cmatch $progressPattern
) 'Latest progress release heading is valid'
Assert-Metadata (
    $Matches[1] -ceq $version
) 'Latest progress release matches version.txt'

Write-Host "Version: $version"
Write-Host "Release headings: $($versions.Count)"
Write-Host 'RELEASE METADATA: PASS'
