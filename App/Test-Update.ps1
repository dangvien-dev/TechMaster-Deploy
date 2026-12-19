# Real ZIP/file transactions in a disposable folder; no network or Windows app execution.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Update.Core.ps1')
$script:checks = 0
function Assert($condition, [string]$message) {
    if (-not $condition) { throw "FAIL: $message" }
    $script:checks++
}
function Expect-Failure([scriptblock]$action, [string]$pattern) {
    $caught = ''
    try { & $action | Out-Null } catch { $caught = $_.Exception.Message }
    Assert ($caught -match $pattern) "Expected $pattern; got: $caught"
}
function Put([string]$path, [string]$text) {
    New-Item -ItemType Directory -Path (Split-Path -Parent $path) -Force | Out-Null
    [IO.File]::WriteAllText($path, $text, [Text.UTF8Encoding]::new($false))
}
function New-TestPayload([string]$path, [string]$version, [switch]$Old) {
    Put (Join-Path $path 'version.txt') $version
    Put (Join-Path $path 'App/TechMaster-Deploy.ps1') ('# app ' + $version)
    Put (Join-Path $path 'TechMaster Deploy.exe') 'fake launcher; never executed'
    Put (Join-Path $path 'BienBan/Logo.svg') 'default release logo'
    if ($Old) { Put (Join-Path $path 'App/Obsolete.ps1') 'old file' }
    else { Put (Join-Path $path 'App/Added.ps1') 'new file' }
    $files = @(Get-ChildItem -LiteralPath $path -File -Recurse | ForEach-Object {
        $relative = $_.FullName.Substring($path.Length + 1).Replace('\', '/')
        [pscustomobject]@{ path = $relative; sha256 = (Get-DeployHash $_.FullName); preserve = ($relative -eq 'BienBan/Logo.svg') }
    })
    Write-DeployJson ([pscustomobject]@{ schema = 1; product = 'TechMaster.Deploy'; version = $version; files = $files }) (Join-Path $path 'update-package.json')
}
$temp = Join-Path ([IO.Path]::GetTempPath()) ('tm-updates-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null
try {
    $stage = Join-Path $temp 'stage'
    $payload = Join-Path $stage 'TechMaster-Deploy'
    New-TestPayload $payload '1.2.0.0'
    $zipPath = Join-Path $temp 'release.zip'
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    New-DeployArchive $stage $zipPath
    $extracted = Join-Path $temp 'extracted'
    $m = Expand-DeployPackage $zipPath $extracted (Get-DeployHash $zipPath)
    Assert ($m.version -eq '1.2.0.0' -and (Get-DeployVersion $extracted) -eq [version]'1.2.0.0') 'Valid ZIP extracted and all content hashes verified'
    $canonicalZip = Join-Path $temp 'canonical.zip'
    New-DeployArchive $stage $canonicalZip
    $canonicalArchive = [IO.Compression.ZipFile]::OpenRead($canonicalZip)
    try { Assert (@($canonicalArchive.Entries | Where-Object { $_.FullName.Contains('\') }).Count -eq 0) 'Release writer uses portable forward-slash entries on .NET Framework and modern .NET' }
    finally { $canonicalArchive.Dispose() }
    $legacyZip = Join-Path $temp 'windows-legacy.zip'
    $legacyArchive = [IO.Compression.ZipFile]::Open($legacyZip, [IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($source in (Get-ChildItem -LiteralPath $stage -Recurse -File)) {
            $name = $source.FullName.Substring($stage.Length + 1).Replace('/','\')
            [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($legacyArchive,$source.FullName,$name) | Out-Null
        }
    } finally { $legacyArchive.Dispose() }
    $legacyManifest = Expand-DeployPackage $legacyZip (Join-Path $temp 'legacy-zip-out')
    Assert ($legacyManifest.version -eq '1.2.0.0') 'Reader accepts legacy Windows ZIP separators after safe normalization'
    $legacyArchive = [IO.Compression.ZipFile]::Open($legacyZip, [IO.Compression.ZipArchiveMode]::Update)
    try {
        $duplicate = $legacyArchive.CreateEntry('TechMaster-Deploy/App/TechMaster-Deploy.ps1')
        $writer = New-Object IO.StreamWriter($duplicate.Open()); $writer.Write('duplicate'); $writer.Dispose()
    } finally { $legacyArchive.Dispose() }
    Expect-Failure { Expand-DeployPackage $legacyZip (Join-Path $temp 'mixed-duplicates') } 'không khai báo hoặc trùng'
    Expect-Failure { Expand-DeployPackage $zipPath (Join-Path $temp 'wrong-sha') ('0' * 64) } 'SHA256'
    Expect-Failure { Expand-DeployPackage $zipPath $extracted } 'đã tồn tại'
    foreach ($badPath in @('../outside.ps1', 'App/../../outside.ps1', 'App\evil.ps1', 'App/a:stream.ps1', 'App/CON.ps1', 'App/file.ps1 ', 'BienBan/BienBan-Config.json', 'BienBan/Logo.svg', 'Office/ODT/setup.exe', 'FixClone/Reinstall/user.ps1', '.updates/receipt.json')) {
        Expect-Failure { Assert-DeployPath $badPath } 'không hợp lệ|ngoài phạm vi'
    }
    $evilZip = Join-Path $temp 'evil.zip'
    [IO.File]::Copy($zipPath, $evilZip)
    $archive = [IO.Compression.ZipFile]::Open($evilZip, [IO.Compression.ZipArchiveMode]::Update)
    try {
        $entry = $archive.CreateEntry('TechMaster-Deploy/../outside.ps1')
        $writer = New-Object IO.StreamWriter($entry.Open()); $writer.Write('evil'); $writer.Dispose()
    } finally { $archive.Dispose() }
    Expect-Failure { Expand-DeployPackage $evilZip (Join-Path $temp 'evil-out') } 'không khai báo'
    Assert (-not (Test-Path (Join-Path $temp 'outside.ps1'))) 'Zip traversal created nothing outside extraction root'
    $badContentZip = Join-Path $temp 'bad-content.zip'
    [IO.File]::Copy($zipPath, $badContentZip)
    $archive = [IO.Compression.ZipFile]::Open($badContentZip, [IO.Compression.ZipArchiveMode]::Update)
    try {
        $archive.GetEntry('TechMaster-Deploy/App/TechMaster-Deploy.ps1').Delete()
        $entry = $archive.CreateEntry('TechMaster-Deploy/App/TechMaster-Deploy.ps1')
        $writer = New-Object IO.StreamWriter($entry.Open()); $writer.Write('changed bytes'); $writer.Dispose()
    } finally { $archive.Dispose() }
    Expect-Failure { Expand-DeployPackage $badContentZip (Join-Path $temp 'bad-content-out') } 'SHA256 tệp'

    $root = Join-Path $temp 'installed'
    New-TestPayload $root '1.1.0.0' -Old
    $userFiles = @('BienBan/BienBan-Config.json', 'BienBan/Logo.svg', 'BienBan/Logo.png', 'BienBan/BienBan/customer.html', 'KhoOffice/data.bin', 'Office/ODT/setup.exe', 'FixClone/Logs/user.log', 'FixClone/Reinstall/installer.exe', 'desktop.ini')
    foreach ($path in $userFiles) { Put (Join-Path $root $path) ('personal ' + $path) }
    $plan = Get-DeployUpdatePlan $root $extracted
    Assert (-not $plan.firstUpdate -and $plan.to -eq '1.2.0.0') 'Normal upgrade plan uses installed manifest'
    Assert ('TechMaster Deploy.exe' -notin $plan.changes.path) 'Unchanged launcher is not copied'
    Assert ('App/Obsolete.ps1' -in $plan.changes.path) 'Removed managed source is included in transaction'
    Put (Join-Path $root 'App/TechMaster-Deploy.ps1') 'custom local edit'
    Expect-Failure { Get-DeployUpdatePlan $root $extracted } 'sửa riêng'
    Put (Join-Path $root 'App/TechMaster-Deploy.ps1') '# app 1.1.0.0'
    $backup = Install-DeployUpdate $root $extracted
    Assert ((Get-DeployVersion $root) -eq [version]'1.2.0.0') 'Upgrade installed actual version files'
    Assert (-not (Test-Path (Join-Path $root 'App/Obsolete.ps1')) -and (Test-Path (Join-Path $root 'App/Added.ps1'))) 'Obsolete file removed; new file installed'
    foreach ($path in $userFiles) { Assert ([IO.File]::ReadAllText((Join-Path $root $path)) -ceq ('personal ' + $path)) "User data retained: $path" }
    $history = @(Get-DeployHistory $root)
    Assert ($history.Count -eq 1 -and $history[0].Status -eq 'installed' -and $history[0].To -eq '1.2.0.0') 'History records successful version transaction'
    Expect-Failure { Get-DeployUpdatePlan $root $extracted } 'không mới hơn'
    Put (Join-Path $root 'App/TechMaster-Deploy.ps1') 'edit after update'
    Expect-Failure { Undo-DeployUpdate $root $backup } 'thay đổi sau cập nhật'
    Put (Join-Path $root 'App/TechMaster-Deploy.ps1') '# app 1.2.0.0'
    Undo-DeployUpdate $root $backup
    Assert ((Get-DeployVersion $root) -eq [version]'1.1.0.0') 'Rollback restores prior version'
    Assert ((Test-Path (Join-Path $root 'App/Obsolete.ps1')) -and -not (Test-Path (Join-Path $root 'App/Added.ps1'))) 'Rollback restores deleted files and removes only updater-created files'
    Assert ((@(Get-DeployHistory $root))[0].Status -eq 'rolled-back') 'History marks completed rollback'
    foreach ($path in $userFiles) { Assert ([IO.File]::ReadAllText((Join-Path $root $path)) -ceq ('personal ' + $path)) "Rollback keeps user data: $path" }

    # Cause a failure after the first write; exercise actual automatic restore.
    $script:realSet = ${function:Set-DeployFile}
    $script:writeCount = 0
    function Set-DeployFile([string]$source, [string]$target) {
        $script:writeCount++
        if ($script:writeCount -eq 2) { throw 'simulated disk failure' }
        & $script:realSet $source $target
    }
    Expect-Failure { Install-DeployUpdate $root $extracted } 'đã khôi phục bản cũ'
    Assert ((Get-DeployVersion $root) -eq [version]'1.1.0.0' -and [IO.File]::ReadAllText((Join-Path $root 'App/TechMaster-Deploy.ps1')) -eq '# app 1.1.0.0') 'Partial upgrade failure restores original source and version'
    Set-Item Function:Set-DeployFile $script:realSet
    $hold = [IO.File]::Open((Join-Path $root '.updates/update.lock'), [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
    try { Expect-Failure { Install-DeployUpdate $root $extracted } 'used by another|another process|process cannot|sharing|being used|in use' }
    finally { $hold.Dispose() }
    Put (Join-Path $extracted 'App/TechMaster-Deploy.ps1') 'changed after validation'
    Expect-Failure { Install-DeployUpdate $root $extracted } 'Gói đã thay đổi'
    Assert ((Get-DeployVersion $root) -eq [version]'1.1.0.0') 'Staging drift aborts before any version change'
    Put (Join-Path $extracted 'App/TechMaster-Deploy.ps1') '# app 1.2.0.0'
    $newBackup = Install-DeployUpdate $root $extracted
    Put (Join-Path $newBackup 'before/version.txt') 'broken backup'
    Expect-Failure { Undo-DeployUpdate $root $newBackup } 'Bản sao lưu không khớp'
    Assert ((Get-DeployVersion $root) -eq [version]'1.2.0.0') 'Corrupt backup does not trigger partial rollback'
    Put (Join-Path $newBackup 'before/version.txt') '1.1.0.0'
    Undo-DeployUpdate $root $newBackup

    # Migration from a ZIP delivered before versioning existed.
    $legacy = Join-Path $temp 'legacy'
    Put (Join-Path $legacy 'App/TechMaster-Deploy.ps1') 'old unversioned app'
    Put (Join-Path $legacy 'BienBan/BienBan-Config.json') 'legacy config'
    $legacyPlan = Get-DeployUpdatePlan $legacy $extracted
    Assert ($legacyPlan.firstUpdate -and $legacyPlan.from -eq '0.0.0.0') 'First update can adopt legacy app with an explicit backup'
    $legacyBackup = Install-DeployUpdate $legacy $extracted
    Undo-DeployUpdate $legacy $legacyBackup
    Assert ([IO.File]::ReadAllText((Join-Path $legacy 'App/TechMaster-Deploy.ps1')) -eq 'old unversioned app' -and -not (Test-Path (Join-Path $legacy 'version.txt'))) 'Legacy rollback restores unversioned app exactly'
    Assert ([IO.File]::ReadAllText((Join-Path $legacy 'BienBan/BienBan-Config.json')) -eq 'legacy config') 'Migration and rollback preserve legacy config'

    # The actual UI starter must encode paths correctly, including Vietnamese,
    # spaces, apostrophes and characters that would be PowerShell syntax.
    $savedLocalAppData = $env:LOCALAPPDATA
    $savedSystemRoot = $env:SystemRoot
    try {
        $env:LOCALAPPDATA = Join-Path $temp 'local data'
        $env:SystemRoot = Join-Path $temp 'windows'
        $Root = Join-Path $temp "Người dùng's app"
        $chosenZip = Join-Path $temp "Bản mới's [1].zip"
        $script:officeRun = $null; $script:basicAppRun = $null; $script:mediaDownload = $null; $script:updateProcess = $null
        $form = [pscustomobject]@{ IsEnabled = $true }
        $tabs = [pscustomobject]@{ IsEnabled = $true }
        $header = [pscustomobject]@{ IsEnabled = $true }
        $btnRefresh = [pscustomobject]@{ IsEnabled = $true }
        $Navigation = [pscustomobject]@{ IsEnabled = $true }
        $updateTimer = [pscustomobject]@{ Active = $false }
        $updateTimer | Add-Member ScriptMethod Start { $this.Active = $true }
        function Set-Status($message) {}
        function Stop-DeployUpdateProbe {}
        function Show-DeployMessage($message) { throw $message }
        function Start-Process($FilePath, $ArgumentList, $WorkingDirectory, $WindowStyle) {
            $script:startedArguments = $ArgumentList
            [pscustomobject]@{ Handle = 1 }
        }
        $tokens = $null; $parseErrors = $null
        $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'Update-UI.ps1'), [ref]$tokens, [ref]$parseErrors)
        $busy = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Set-DeployUpdateBusy' }, $true)
        Invoke-Expression $busy.Extent.Text
        $starter = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Start-DeployUpdater' }, $true)
        # Surface errors in the test runner instead of opening a WinForms dialog.
        $starterText = [regex]::Replace($starter.Extent.Text, '(?m)^\s*\[void\]\[System.Windows.Forms.MessageBox\].*$', 'throw')
        $starterText = $starterText.Replace('$PSScriptRoot', ("'" + $PSScriptRoot.Replace("'", "''") + "'"))
        Invoke-Expression $starterText
        Start-DeployUpdater 'Local' $chosenZip
        $base64 = $script:startedArguments -replace '^.*-EncodedCommand ', ''
        $decoded = [Text.Encoding]::Unicode.GetString([Convert]::FromBase64String($base64))
        Assert ($decoded.Contains("-Root '" + $Root.Replace("'", "''") + "'") -and $decoded.Contains("-PackagePath '" + $chosenZip.Replace("'", "''") + "'")) 'GUI starter preserves Unicode, whitespace and apostrophes without command injection'
        $tokens = $null; $parseErrors = $null
        [void][Management.Automation.Language.Parser]::ParseInput($decoded, [ref]$tokens, [ref]$parseErrors)
        Assert ($parseErrors.Count -eq 0 -and $form.IsEnabled -and -not $tabs.IsEnabled -and $header.IsEnabled -and -not $btnRefresh.IsEnabled -and $updateTimer.Active) 'Encoded updater command parses; controls are blocked while main window remains closable'
        Assert ($decoded.Contains("-CloseRequestPath '" + $script:updateCloseRequest.Replace("'", "''") + "'")) 'Updater receives the unique per-run close request path'
    } finally { $env:LOCALAPPDATA = $savedLocalAppData; $env:SystemRoot = $savedSystemRoot }

    # Issue #94: read-only update steps run inline in the main window. Apply and
    # Rollback must never be reachable there; they stay in the updater process.
    $savedInlineLocal = $env:LOCALAPPDATA
    try {
        $env:LOCALAPPDATA = Join-Path $temp 'inline local'
        New-Item -ItemType Directory -Path $env:LOCALAPPDATA -Force | Out-Null
        $Root = Join-Path $temp 'inline root'
        $inlineTokens = $null; $inlineErrors = $null
        $inlineAst = [Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'Update-UI.ps1'), [ref]$inlineTokens, [ref]$inlineErrors)
        $inlineFunctions = @($inlineAst.FindAll({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] }, $true))
        foreach ($inlineName in 'Get-DeployUpdateInlineView', 'Set-DeployUpdateInlineView', 'Remove-DeployUpdateInlineWork', 'Start-DeployUpdateInline', 'Update-DeployUpdateInline', 'Stop-DeployUpdateInline') {
            $inlineNode = @($inlineFunctions | Where-Object { $_.Name -ceq $inlineName })
            Assert ($inlineNode.Count -eq 1) "Update-UI.ps1 defines $inlineName"
            Invoke-Expression ($inlineNode[0].Extent.Text.Replace('$PSScriptRoot', ("'" + $PSScriptRoot.Replace("'", "''") + "'")))
        }
        function New-InlineControl { [pscustomobject]@{ Text = ''; Kind = ''; Visibility = 'Collapsed'; IsEnabled = $true; Tag = ''; Content = ''; Value = 0; IsIndeterminate = $false; ItemsSource = $null } }
        foreach ($inlineControl in 'updInline', 'updHeading', 'updCurrent', 'updNew', 'updMessage', 'updProgress', 'updContinue', 'updHistoryBox', 'updHistory', 'checkUpdate', 'localUpdate', 'historyUpdate', 'rollbackUpdate') {
            Set-Variable -Name $inlineControl -Value (New-InlineControl) -Scope Script
        }
        $updateInlineTimer = [pscustomobject]@{ Active = $false }
        $updateInlineTimer | Add-Member ScriptMethod Start { $this.Active = $true }
        $updateInlineTimer | Add-Member ScriptMethod Stop { $this.Active = $false }
        function Set-DeployNotice($control, [string]$Text, [string]$Kind = 'Info') { $control.Text = $Text; $control.Kind = $Kind }
        function Set-DeployUpdateAvailability([bool]$available, [string]$version = '') { $script:badgeCalls += , @($available, $version) }
        function Show-DeployUpdater { $script:inlineShown++ }
        function Start-DeployWork([string]$code, [object[]]$arguments = @()) {
            $script:inlineCode = $code; $script:inlineArgs = $arguments; $script:inlineStarted++
            $script:inlineAsync = [pscustomobject]@{ IsCompleted = $false; AsyncWaitHandle = [pscustomobject]@{} }
            $script:inlineAsync.AsyncWaitHandle | Add-Member ScriptMethod WaitOne { param($milliseconds) $script:inlineWaitedMs = $milliseconds; if ($script:inlineWorkerStops) { $script:inlineAsync.IsCompleted = $true }; return [bool]$script:inlineWorkerStops }
            return @{ Async = $script:inlineAsync; Cancelled = $false }
        }
        function Receive-DeployWork($work) {
            $script:inlineReceived++
            if ($work.Cancelled) { throw 'pipeline stopped' }
            if ($script:inlineFail) { throw $script:inlineFail }
            return @($script:inlineItems)
        }
        function Request-DeployWorkCancel($work) { if (-not $work.Async.IsCompleted -and -not $work.Cancelled) { $work.Cancelled = $true; $script:inlineCancelled = $true } }
        $script:updateProcess = $null; $script:startedArguments = $null
        $script:updateInline = @{ Job = $null; Work = ''; Operation = ''; Release = $null; State = 'Idle' }
        $script:inlineReceived = 0; $script:inlineWorkerStops = $true; $script:inlineWaitedMs = 0
        $script:inlineStarted = 0; $script:inlineShown = 0; $script:inlineFail = ''; $script:inlineCancelled = $false; $script:badgeCalls = @()
        $inlineBase = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'TechMaster Deploy/Update Inline'))
        function Complete-InlineFixture($result, [string]$current = '2.2.33.0') {
            $script:inlineAsync.IsCompleted = $true; $script:inlineFail = ''
            $script:inlineItems = @([pscustomobject]@{ Result = $result; Current = $current })
            Update-DeployUpdateInline
        }

        # Check: busy state, own work directory, no updater process, no overlapping start.
        Start-DeployUpdateInline 'Check'
        $inlineWork = [string]$script:inlineArgs[3]
        Assert ($script:inlineStarted -eq 1 -and $script:inlineArgs[1] -ceq 'Check' -and $script:inlineArgs[2] -ceq $Root) 'Inline Check starts one worker for the current application root'
        Assert ([IO.Path]::GetFullPath($inlineWork).StartsWith($inlineBase + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase) -and (Test-Path -LiteralPath $inlineWork -PathType Container)) 'Inline work directory is private to the inline step'
        Assert ($null -eq $script:startedArguments -and $script:inlineCode -match 'Invoke-DeployUpdateTask' -and $script:inlineCode -notmatch 'Close-DeployForUpdate|Install-DeployUpdate|Undo-DeployUpdate') 'Inline worker uses the shared engine task and never launches or runs a transaction'
        Assert ($updateInlineTimer.Active -and $updInline.Visibility -ceq 'Visible' -and $updProgress.IsIndeterminate -and $script:updateInline.State -ceq 'Checking') 'Inline Check shows a visible busy state'
        Assert ($updMessage.Text -match 'chưa tải' -and $updProgress.Value -eq 0) 'Indeterminate progress is a processing state, not a download percentage'
        Assert (-not $checkUpdate.IsEnabled -and -not $localUpdate.IsEnabled -and -not $historyUpdate.IsEnabled -and -not $rollbackUpdate.IsEnabled) 'Inline actions are blocked while a step is running'
        Start-DeployUpdateInline 'History'
        Assert ($script:inlineStarted -eq 1) 'A second inline step cannot overlap a running one'

        # Available: shows current and new versions; hands off to the updater only on request.
        Complete-InlineFixture ([pscustomobject]@{ state = 'Available'; message = 'Đã có phiên bản 9.0.0.0'; release = [pscustomobject]@{ version = '9.0.0.0' } })
        Assert ($script:updateInline.State -ceq 'Available' -and $updCurrent.Text -ceq '2.2.33.0' -and $updNew.Text -ceq '9.0.0.0' -and $updMessage.Text -match '9\.0\.0\.0') 'Inline view shows the current and the new version separately'
        Assert ($updContinue.Visibility -ceq 'Visible' -and $updContinue.Tag -ceq 'Online' -and $script:badgeCalls.Count -eq 1 -and $script:badgeCalls[0][0] -eq $true -and $script:badgeCalls[0][1] -ceq '9.0.0.0') 'Available result offers the updater window and lights the badge'
        Assert (-not $updateInlineTimer.Active -and $null -eq $script:updateInline.Job -and $checkUpdate.IsEnabled -and $localUpdate.IsEnabled -and $historyUpdate.IsEnabled -and $rollbackUpdate.IsEnabled -and -not $updProgress.IsIndeterminate) 'Finished inline step releases timer, job and actions'
        Assert (-not (Test-Path -LiteralPath $inlineWork)) 'Inline work directory is removed after the step'
        Assert ($script:inlineShown -eq 0 -and $null -eq $script:startedArguments) 'Inline results never open or start the updater by themselves'

        # Latest from Check clears the badge; a missing backup from RollbackInfo must not.
        $script:inlineStarted = 0
        Start-DeployUpdateInline 'Check'; $script:badgeCalls = @()
        Complete-InlineFixture ([pscustomobject]@{ state = 'Latest'; message = 'Bạn đang dùng phiên bản mới nhất.' })
        Assert ($script:updateInline.State -ceq 'Latest' -and $updContinue.Visibility -ceq 'Collapsed' -and $script:badgeCalls.Count -eq 1 -and $script:badgeCalls[0][0] -eq $false) 'Latest result hides the continue action and clears the badge'
        Start-DeployUpdateInline 'RollbackInfo'; $script:badgeCalls = @()
        Complete-InlineFixture ([pscustomobject]@{ state = 'Latest'; message = 'Chưa có bản sao lưu phù hợp để khôi phục.' })
        Assert ($script:badgeCalls.Count -eq 0 -and $updContinue.Visibility -ceq 'Collapsed') 'No-backup result of RollbackInfo does not change the update badge'
        Start-DeployUpdateInline 'RollbackInfo'
        Complete-InlineFixture ([pscustomobject]@{ state = 'RollbackReady'; message = 'Khôi phục từ 2.2.33.0 về 2.2.32.0'; backup = 'x' })
        Assert ($script:updateInline.State -ceq 'RollbackReady' -and $updContinue.Tag -ceq 'Rollback' -and $updContinue.Visibility -ceq 'Visible' -and $script:badgeCalls.Count -eq 0) 'Rollback info offers the updater, whose own confirmation still guards the rollback'

        # History: rows are shown inline.
        Start-DeployUpdateInline 'History'
        Complete-InlineFixture ([pscustomobject]@{ state = 'History'; message = 'Các lần cập nhật trên máy này.'; rows = @([pscustomobject]@{ Date = '2026-12-01'; From = '2.2.32.0'; To = '2.2.33.0'; Status = 'Đã cập nhật' }) })
        Assert (@($updHistory.ItemsSource).Count -eq 1 -and $updHistoryBox.Visibility -ceq 'Visible' -and $updContinue.Visibility -ceq 'Collapsed') 'History rows are displayed inline without an updater window'

        # Failure: explicit error, no success claim, cleanup and unlocked actions.
        Start-DeployUpdateInline 'Check'
        $failedWork = [string]$script:inlineArgs[3]
        $script:inlineAsync.IsCompleted = $true; $script:inlineFail = 'offline'
        Update-DeployUpdateInline
        Assert ($script:updateInline.State -ceq 'Error' -and $updMessage.Text -match 'offline' -and $updMessage.Kind -ceq 'Error' -and $updContinue.Visibility -ceq 'Collapsed') 'A failed inline step is reported as an error without a success claim'
        Assert (-not (Test-Path -LiteralPath $failedWork) -and $checkUpdate.IsEnabled -and $null -eq $script:updateInline.Job) 'A failed inline step still cleans up and unlocks actions'
        $script:inlineFail = ''

        # Retry after Error: actions are enabled again and a new private directory is used.
        $startedBeforeRetry = $script:inlineStarted
        Start-DeployUpdateInline 'Check'
        Assert ($script:inlineStarted -eq $startedBeforeRetry + 1 -and $script:updateInline.State -ceq 'Checking' -and $updMessage.Kind -ceq 'Working' -and [string]$script:inlineArgs[3] -cne $failedWork) 'A failed step can be retried with a new private work directory'
        Complete-InlineFixture ([pscustomobject]@{ state = 'Latest'; message = 'Đã kiểm tra lại.' })
        Assert ($script:updateInline.State -ceq 'Latest') 'Retry replaces the earlier error with the new result'

        # Only read-only operations are accepted.
        $beforeStarts = $script:inlineStarted
        foreach ($blocked in 'Apply', 'Rollback', 'PrepareOnline', 'PrepareLocal') {
            $threw = $false
            try { Start-DeployUpdateInline $blocked } catch { $threw = $true }
            Assert ($threw) "Inline updater refuses the $blocked operation"
        }
        Assert ($script:inlineStarted -eq $beforeStarts) 'Refused operations start no worker'

        # A running updater window takes precedence; closing the main window cancels inline work.
        $script:updateProcess = [pscustomobject]@{}
        Start-DeployUpdateInline 'Check'
        Assert ($script:inlineShown -eq 1 -and $script:inlineStarted -eq $beforeStarts) 'An open updater window is recalled instead of starting an inline step'
        $script:updateProcess = $null

        # Closing the window while the worker runs: cancel, wait for the stop, release the
        # pipeline/runspace once, then remove only this step's own directory.
        $script:inlineWorkerStops = $true; $script:inlineCancelled = $false; $receivedBefore = $script:inlineReceived
        Start-DeployUpdateInline 'Check'
        $closeWork = [string]$script:inlineArgs[3]
        Assert (Test-Path -LiteralPath $closeWork -PathType Container) 'Work directory exists while the worker runs'
        Stop-DeployUpdateInline
        Assert ($script:inlineCancelled -and -not $updateInlineTimer.Active -and $null -eq $script:updateInline.Job) 'Closing the main window cancels a running inline step'
        Assert ($script:inlineReceived -eq $receivedBefore + 1) 'Closing the window releases the stopped worker pipeline and runspace exactly once'
        Assert (-not (Test-Path -LiteralPath $closeWork) -and $script:updateInline.Work -ceq '') 'Closing the window removes the step directory after the worker stopped'

        # A worker that has not stopped in time keeps its directory and is not disposed under it.
        $script:inlineWorkerStops = $false; $script:inlineCancelled = $false; $receivedBefore = $script:inlineReceived; $script:inlineWaitedMs = 0
        Start-DeployUpdateInline 'Check'
        $busyWork = [string]$script:inlineArgs[3]
        Stop-DeployUpdateInline
        Assert ($script:inlineCancelled -and $script:inlineReceived -eq $receivedBefore -and (Test-Path -LiteralPath $busyWork -PathType Container)) 'A worker that has not stopped keeps its directory and runspace'
        Assert ($script:inlineWaitedMs -gt 0 -and $script:inlineWaitedMs -le 5000) 'Waiting for the worker to stop is bounded'
    } finally { $env:LOCALAPPDATA = $savedInlineLocal }
} finally { Remove-Item -LiteralPath $temp -Recurse -Force }
Write-Host "PASS: $script:checks updater assertions; real ZIP, install, preservation and rollback transactions."
