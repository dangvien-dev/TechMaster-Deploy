. (Join-Path $PSScriptRoot 'Core.ps1')
function Start-Task($Action) {
    $job = Start-DeployWork @'
param($core,$action)
. $core
if($action -eq 'Browser'){Open-DeployDefaultAppSettings $action}
'@ @((Join-Path $PSScriptRoot 'Core.ps1'),$Action)
}
& { Test-DeployDefaultAppChoice 'inline' }
& $handler
Set-Alias oda Open-DeployDefaultAppSettings
Invoke-Expression $text
$copy = ${function:Open-DeployDefaultAppSettings}
& (Join-Path $PSScriptRoot 'ScriptB.ps1')
Start-DeployWork $payload @()
. (Join-Path $directory 'Core.ps1')
& .\ScriptB.ps1
