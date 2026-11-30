
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$utf8 = [System.Text.UTF8Encoding]::new($false, $true)

$files = @(& git -C $root ls-files -- '*.ps1')

if ($LASTEXITCODE -ne 0) {
    throw 'Failed to enumerate PowerShell scripts.'
}

$passed = 0
$failed = 0

foreach ($file in $files) {
    $path = Join-Path $root $file
    $issues = @()

    [byte[]]$bytes = [System.IO.File]::ReadAllBytes($path)

    # Check UTF-8 BOM
    if ($bytes.Length -lt 3 -or
        $bytes[0] -ne 0xEF -or
        $bytes[1] -ne 0xBB -or
        $bytes[2] -ne 0xBF) {

        $issues += 'Missing UTF-8 BOM'
    }

    # Check valid UTF-8
    try {
        $content = $utf8.GetString($bytes)

        # Check LF-only line endings
        if ($content.Contains("`r")) {
            $issues += 'CRLF or CR line endings detected'
        }
    }
    catch {
        $issues += 'Invalid UTF-8 encoding'
    }

    if ($issues.Count -gt 0) {
        $failed++
        Write-Host "FAIL: $file" -ForegroundColor Red

        foreach ($issue in $issues) {
            Write-Host "  - $issue"
        }
    }
    else {
        $passed++
        Write-Host "PASS: $file" -ForegroundColor Green
    }
}

Write-Host ''
Write-Host '===== ENCODING SUMMARY ====='
Write-Host "Total : $($files.Count)"
Write-Host "Passed: $passed"
Write-Host "Failed: $failed"

if ($failed -gt 0) {
    throw "$failed PowerShell script(s) violate encoding rules."
}

Write-Host 'All PowerShell scripts passed.' -ForegroundColor Green
