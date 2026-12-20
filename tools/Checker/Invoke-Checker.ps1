#Requires -Version 5.1
<#
.SYNOPSIS
    Checker v1 - read-only GitHub consistency CLI (Work Item #105). Windows PowerShell 5.1.
.DESCRIPTION
    Evaluates VAL-01..VAL-06 (ADR-001) from live GitHub state and writes one canonical result as JSON
    and Markdown into a new unique run directory OUTSIDE the repository.

    Authentication: fine-grained read-only token in the process environment variable
    TECHMASTER_DEPLOY_GITHUB_TOKEN. The token is never accepted as an argument and never printed.

    Exit codes: 0 PASS | 1 CONFLICT | 2 STALE | 3 UNVERIFIED | 4 invalid CLI/policy input |
                5 unsafe output or serious operational failure.
    A PASS never authorizes implementation, Ready, merge, governance or CI/CD changes.
.PARAMETER Repository
    owner/repo
.PARAMETER IssueNumber
    Approved work item (Issue) number.
.PARAMETER ApprovedBaselineSha
    40-character approved baseline commit SHA (never inferred from main).
.PARAMETER PolicyScope
    Policy scope JSON text passed directly (no config file).
.PARAMETER PullRequestNumber
    Optional pull request number.
.PARAMETER OutputRoot
    Optional output directory outside the repository (default %LOCALAPPDATA%\TechMaster-Deploy\Checker\Runs\).
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [string]$Repository,
    [string]$IssueNumber,
    [string]$ApprovedBaselineSha,
    [string]$PolicyScope,
    [string]$PullRequestNumber,
    [string]$OutputRoot,
    [switch]$Help,
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$UnknownArguments
)

$ErrorActionPreference = 'Stop'
try {
    . (Join-Path $PSScriptRoot 'Checker.Core.ps1')
    if ($UnknownArguments -and $UnknownArguments.Count -gt 0) {
        Write-Host 'ERROR: unknown or positional arguments are not accepted. Use -Help for usage.'
        exit 4
    }
    $result = Invoke-ChkMain -Repository $Repository -IssueNumber $IssueNumber -ApprovedBaselineSha $ApprovedBaselineSha `
        -PolicyScope $PolicyScope -PullRequestNumber $PullRequestNumber -OutputRoot $OutputRoot -Help:$Help -ScriptRoot $PSScriptRoot
    foreach ($line in $result.ConsoleLines) { Write-Host $line }
    exit $result.ExitCode
}
catch {
    $text = $_.Exception.Message
    if (Get-Command Protect-ChkText -ErrorAction SilentlyContinue) {
        $text = Protect-ChkText -Text $text -Secrets @([Environment]::GetEnvironmentVariable('TECHMASTER_DEPLOY_GITHUB_TOKEN'))
    }
    Write-Host ('ERROR: Checker failed: ' + $text)
    exit 5
}
