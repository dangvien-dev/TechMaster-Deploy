param(
    [ValidateSet("revision", "patch", "minor", "major")]
    [string]$Part = "patch",
    [string]$Note = "",
    [switch]$SkipIndex
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$versionPath = Join-Path $repoRoot "version.txt"
$changelogPath = Join-Path $repoRoot "CHANGELOG.md"
$progressPath = Join-Path $repoRoot "PROGRESS.md"
$buildIndexScript = Join-Path $repoRoot "App\Build-UpdateIndex.ps1"

function Write-Utf8BomLf {
    param(
        [string]$Path,
        [string]$Content
    )
    $normalized = ($Content -replace "`r`n", "`n") -replace "`r", "`n"
    $utf8Bom = New-Object System.Text.UTF8Encoding($true)
    [System.IO.File]::WriteAllText($Path, $normalized, $utf8Bom)
}

if (-not (Test-Path -LiteralPath $versionPath)) {
    throw "Khong tim thay file version.txt tai: $versionPath"
}

$currentRaw = (Get-Content -LiteralPath $versionPath -Raw).Trim()
$cleanVer = $currentRaw.TrimStart("v", "V")
$parts = $cleanVer.Split(".")


if ($cleanVer -notmatch '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$') {
    throw "Invalid version format: '$currentRaw'. Expected X.X.X.X"
}

[int]$major = $parts[0]
[int]$minor = $parts[1]
[int]$patch = $parts[2]
[int]$revision = $parts[3]

switch ($Part) {
    "major" {
        $major += 1
        $minor = 0
        $patch = 0
        $revision = 0
    }

    "minor" {
        $minor += 1
        $patch = 0
        $revision = 0
    }

    "patch" {
        $patch += 1
        $revision = 0
    }

    "revision" {
        $revision += 1
    }
}

$newVersion = "$major.$minor.$patch.$revision"
$today = Get-Date -Format "yyyy-MM-dd"
$bullet = if ([string]::IsNullOrWhiteSpace($Note)) { "- Cập nhật phiên bản $newVersion." } else { "- $Note" }

# Prepare PROGRESS.md before writing any release metadata.
$entryProgress = "## Phiên bản $newVersion ($today)`n$bullet`n`n"
$releaseDate = Get-Date -Format "dd/MM/yyyy"
$progressHeading = "# Tiến độ TechMaster Deploy"
$progressBody = ""
if (Test-Path -LiteralPath $progressPath) {
    $oldProgress = [IO.File]::ReadAllText($progressPath, [Text.UTF8Encoding]::new($false, $true))
    $oldProgress = $oldProgress.Replace("`r`n", "`n").Replace("`r", "`n")
    $expectedHeading = $progressHeading + "`n"
    if (-not $oldProgress.StartsWith($expectedHeading, [StringComparison]::Ordinal)) {
        throw "Invalid PROGRESS.md heading."
    }
    $progressBody = $oldProgress.Substring($expectedHeading.Length).TrimStart("`n")
    if ($progressBody -match '\ACập nhật ngày [0-9]{2}/[0-9]{2}/[0-9]{4}\.\n') {
        $progressBody = $progressBody.Substring($Matches[0].Length).TrimStart("`n")
    }
}
$progressContent = $progressHeading + "`n`nCập nhật ngày $releaseDate.`n`n" + $entryProgress + $progressBody

# 1. Ghi version.txt (UTF-8 BOM + LF)
Write-Utf8BomLf -Path $versionPath -Content "$newVersion`n"


# 2. Cap nhat CHANGELOG.md
$entryChangelog = "## $newVersion — $releaseDate`n`n$bullet`n`n"

if (Test-Path -LiteralPath $changelogPath) {
    $oldChangelog = [IO.File]::ReadAllText(
        $changelogPath,
        [Text.Encoding]::UTF8
    )

    $oldChangelog = $oldChangelog.Replace("`r`n", "`n")
    $oldChangelog = $oldChangelog.Replace("`r", "`n")

    if ($oldChangelog -match '\A(#[ \t]+[^\n]+\n)') {
        $heading = $Matches[1]
        $body = $oldChangelog.Substring($heading.Length)
        $body = $body.TrimStart("`n")

        $content = $heading + "`n" + $entryChangelog + $body
    }
    else {
        throw "Invalid CHANGELOG.md heading."
    }

    Write-Utf8BomLf -Path $changelogPath -Content $content
}
else {
    Write-Utf8BomLf -Path $changelogPath -Content (
        "# Có gì mới trong TechMaster Deploy?`n`n" +
        $entryChangelog
    )
}

# 3. Cap nhat PROGRESS.md
Write-Utf8BomLf -Path $progressPath -Content $progressContent

# 4. Đồng bộ update-source.json và kiểm tra bằng -Check
if (-not $SkipIndex) {
    if (-not (Test-Path -LiteralPath $buildIndexScript)) {
        throw "Build-UpdateIndex.ps1 not found."
    }

    & $buildIndexScript
    & $buildIndexScript -Check
}

Write-Host "Da nang phien ban: $currentRaw -> $newVersion"

