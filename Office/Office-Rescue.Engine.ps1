# Office Rescue Phase 1: read-only orchestration. Reads the selected file once through a read-only
# handle, inspects it statically, collects Office / file / path context and correlates Microsoft
# Defender detection history. Never writes the source, the Registry or Defender settings, never
# starts Office or any other process and never resolves links over the network.
. (Join-Path $PSScriptRoot 'Office-Rescue.Core.ps1')
# Reuse the existing read-only AV helpers (threat status text); repair code is not loaded.
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'App/AV.Diagnostics.ps1')

function Set-OfficeRescueProgress($Progress, [string]$Stage) { if ($Progress) { $Progress.Stage = $Stage } }

function Get-OfficeRescueFileSnapshot([string]$Path) {
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    [pscustomobject]@{
        IsLink = (Test-OfficeRescueLink $item); IsFile = ($item -is [IO.FileInfo]); Length = $(if ($item -is [IO.FileInfo]) { [long]$item.Length } else { $null })
        Created = $item.CreationTimeUtc; Modified = $item.LastWriteTimeUtc; Attributes = $item.Attributes; Name = $item.Name; Extension = $item.Extension
    }
}

function Get-OfficeRescueReparseAncestor([string]$Path) {
    # Walks every directory from the root down and checks each one before the next component is
    # resolved, so a symlink / junction / volume mount point that is ALREADY in place is refused
    # before the file is opened. This is a check by path followed by a later open by path, not a
    # handle-based no-follow open: it does not stop a link swapped in after the check (TOCTOU; see
    # Get-OfficeRescuePathRedirect). Reparse points that are not links (OneDrive / cloud files,
    # dedup) do not redirect and are allowed; the cloud-only file check happens later. Returns the
    # first link directory, or '' when none.
    $full = [IO.Path]::GetFullPath($Path)
    $root = [IO.Path]::GetPathRoot($full)
    $current = $root
    $segments = @($full.Substring($root.Length).Split([char[]]'\/', [StringSplitOptions]::RemoveEmptyEntries))
    for ($i = 0; $i -lt $segments.Count - 1; $i++) {
        $current = Join-Path $current $segments[$i]
        if (-not (Test-Path -LiteralPath $current -PathType Container)) { return '' }
        $directory = Get-Item -LiteralPath $current -Force -ErrorAction Stop
        if (Test-OfficeRescueLink $directory) { return $current }
    }
    return ''
}

function Get-OfficeRescuePathRedirect([string]$Path) {
    # R2 P2 (TOCTOU) - DETECTION ONLY, never a race-free guard. Run right after the file was read:
    # returns the first path that is a symlink / junction / mount point at this moment (an ancestor
    # directory or the file itself), or '' when none is. The ancestors are checked by path and the
    # file is then opened by path: Windows PowerShell 5.1 / .NET Framework has no managed no-follow
    # or handle-based open, so a process that can modify the path may swap a link in between. This
    # re-check only makes a swap that is STILL in place discard the read; a swap that is reverted
    # before the re-check, or an open that already followed a link, is not detected.
    $ancestor = Get-OfficeRescueReparseAncestor $Path
    if ($ancestor) { return $ancestor }
    if ((Get-OfficeRescueFileSnapshot $Path).IsLink) { return [IO.Path]::GetFullPath($Path) }
    return ''
}

function Test-OfficeRescueLink($Item) {
    # LinkType (PowerShell 5.1) reads the reparse tag: SymbolicLink, or Junction for junctions and
    # volume mount points. Cloud placeholders and other non-link reparse points report none.
    return ((([int]$Item.Attributes) -band [int][IO.FileAttributes]::ReparsePoint) -and ([string]$Item.LinkType -in 'SymbolicLink', 'Junction'))
}

function Test-OfficeRescueSharingViolation($Exception) {
    while ($Exception) {
        if ($Exception -is [IO.IOException] -and (($Exception.HResult -band 0xFFFF) -in 32, 33)) { return $true }
        $Exception = $Exception.InnerException
    }
    return $false
}

function Read-OfficeRescueSource([string]$Path, [long]$Length, [Collections.Generic.List[object]]$Findings) {
    # Returns @{ Bytes; Sha256 }. Bytes is $null when the content is not parsed (over limit / unreadable).
    $result = @{ Bytes = $null; Sha256 = '' }
    $share = [IO.FileShare]'ReadWrite, Delete'
    try {
        $stream = [IO.FileStream]::new($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, $share, 65536, [IO.FileOptions]::SequentialScan)
    } catch {
        $inner = $_.Exception; while ($inner.InnerException) { $inner = $inner.InnerException }
        if (Test-OfficeRescueSharingViolation $_.Exception) { $Findings.Add((New-OfficeRescueFinding File Limit 'File.Locked' 'Tệp đang bị tiến trình khác khoá độc quyền, không đọc được.')) }
        elseif ($inner -is [UnauthorizedAccessException]) { $Findings.Add((New-OfficeRescueFinding File Limit 'File.AccessDenied' 'Không có quyền đọc tệp (ACL / chính sách).')) }
        else { $Findings.Add((New-OfficeRescueFinding File Limit 'File.Unreadable' ('Không mở được tệp để đọc: ' + $inner.Message))) }
        return $result
    }
    try {
        $sha = [Security.Cryptography.SHA256]::Create()
        try {
            if ($stream.Length -gt $script:OfficeRescueLimits.MaxFileBytes) {
                $hash = $sha.ComputeHash($stream)
                $Findings.Add((New-OfficeRescueFinding File Limit 'File.LimitExceeded' ('Tệp lớn {0:N0} MB, vượt giới hạn phân tích {1} MB. Chỉ tính SHA-256.' -f ($stream.Length / 1MB), [int]($script:OfficeRescueLimits.MaxFileBytes / 1MB))))
            } else {
                $bytes = New-Object byte[] $stream.Length
                $offset = 0
                while ($offset -lt $bytes.Length) {
                    $count = $stream.Read($bytes, $offset, $bytes.Length - $offset)
                    if ($count -le 0) { break }
                    $offset += $count
                }
                if ($offset -ne $bytes.Length) { $Findings.Add((New-OfficeRescueFinding File Limit 'File.ChangedDuringRead' 'Tệp thay đổi kích thước trong lúc đọc.')); return $result }
                $hash = $sha.ComputeHash($bytes)
                $result.Bytes = $bytes
            }
            $result.Sha256 = [BitConverter]::ToString($hash).Replace('-', '')
        } finally { $sha.Dispose() }
    } catch {
        $Findings.Add((New-OfficeRescueFinding File Limit 'File.Unreadable' ('Lỗi khi đọc tệp: ' + $_.Exception.GetBaseException().Message)))
        $result.Bytes = $null
    } finally { $stream.Dispose() }
    # Read-only probe: another process holding a write handle (usually Word / Excel) refuses FileShare.Read.
    try { $probe = [IO.FileStream]::new($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read); $probe.Dispose() }
    catch { if (Test-OfficeRescueSharingViolation $_.Exception) { $Findings.Add((New-OfficeRescueFinding File Warning 'File.InUse' 'Tệp đang được ứng dụng khác mở để ghi (thường là Word / Excel hoặc đồng bộ OneDrive). Lưu đè có thể bị từ chối.')) } }
    return $result
}

function Get-OfficeRescueOfficeContext([Collections.Generic.List[object]]$Findings) {
    $installs = New-Object 'Collections.Generic.List[string]'
    try {
        $c2r = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration' -ErrorAction Stop
        if ($c2r.VersionToReport) { $installs.Add(('Click-to-Run {0} {1} ({2})' -f $c2r.VersionToReport, $c2r.Platform, $c2r.ProductReleaseIds)) }
    } catch { }
    foreach ($root in @(@('HKLM:\SOFTWARE\Microsoft\Office', $(if ([Environment]::Is64BitOperatingSystem) { 'x64' } else { 'x86' })), @('HKLM:\SOFTWARE\WOW6432Node\Microsoft\Office', 'x86'))) {
        foreach ($version in '16.0', '15.0', '14.0', '12.0') {
            foreach ($app in 'Word', 'Excel') {
                try {
                    $installRoot = Get-ItemProperty -LiteralPath ('{0}\{1}\{2}\InstallRoot' -f $root[0], $version, $app) -ErrorAction Stop
                    if ($installRoot.Path) { $installs.Add(('{0} {1} {2} (InstallRoot)' -f $app, $version, $root[1])) }
                } catch { }
            }
        }
    }
    if ($installs.Count) { $Findings.Add((New-OfficeRescueFinding Office Info 'Office.Install' ('Office đã cài: ' + (($installs | Select-Object -Unique) -join '; ')))) }
    else { $Findings.Add((New-OfficeRescueFinding Office Info 'Office.Install' 'Phiên bản / bitness Office: không có dữ liệu (không tìm thấy khoá cài đặt Click-to-Run / MSI).')) }

    $processes = @(Get-Process -Name WINWORD, EXCEL -ErrorAction Ignore)
    if ($processes.Count) {
        $descriptions = foreach ($process in $processes) {
            $responding = 'không rõ'; $started = 'không rõ'
            try { $responding = if ($process.Responding) { 'đang phản hồi' } else { 'KHÔNG PHẢN HỒI' } } catch { }
            try { $started = $process.StartTime.ToString('HH:mm dd/MM') } catch { }
            '{0} PID {1}, {2}, {3:N0} MB, mở lúc {4}' -f $process.ProcessName, $process.Id, $responding, ($process.WorkingSet64 / 1MB), $started
        }
        $Findings.Add((New-OfficeRescueFinding Office Info 'Office.Running' ('Word / Excel đang chạy: {0} tiến trình.' -f $processes.Count) ($descriptions -join '; ')))
        $hung = @($processes | Where-Object { try { -not $_.Responding } catch { $false } })
        if ($hung.Count) { $Findings.Add((New-OfficeRescueFinding Office Warning 'Office.NotResponding' ('{0} tiến trình Word / Excel không phản hồi. Tool không đóng tiến trình.' -f $hung.Count))) }
    } else { $Findings.Add((New-OfficeRescueFinding Office Info 'Office.Running' 'Không có tiến trình Word / Excel đang chạy.')) }

    $addIns = New-Object 'Collections.Generic.List[string]'
    foreach ($app in 'Word', 'Excel') {
        foreach ($hive in 'HKCU:\Software\Microsoft\Office', 'HKLM:\SOFTWARE\Microsoft\Office', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Office') {
            $key = '{0}\{1}\Addins' -f $hive, $app
            try {
                foreach ($child in @(Get-ChildItem -LiteralPath $key -ErrorAction Stop)) {
                    $properties = Get-ItemProperty -LiteralPath $child.PSPath -ErrorAction Stop
                    $addIns.Add(('{0}: {1} (LoadBehavior {2})' -f $app, $(if ($properties.FriendlyName) { $properties.FriendlyName } else { $child.PSChildName }), $properties.LoadBehavior))
                }
            } catch { }
        }
    }
    if ($addIns.Count) { $Findings.Add((New-OfficeRescueFinding Office Info 'Office.AddIns' ('{0} add-in COM đã đăng ký (chỉ liệt kê, không tắt).' -f $addIns.Count) (($addIns | Select-Object -First 25) -join '; '))) }
    else { $Findings.Add((New-OfficeRescueFinding Office Info 'Office.AddIns' 'Add-in COM Word / Excel: không có dữ liệu đăng ký.')) }

    $startup = New-Object 'Collections.Generic.List[string]'
    if ($env:APPDATA) {
        foreach ($folder in @((Join-Path $env:APPDATA 'Microsoft\Word\STARTUP'), (Join-Path $env:APPDATA 'Microsoft\Excel\XLSTART'))) {
            try { foreach ($file in @(Get-ChildItem -LiteralPath $folder -File -Force -ErrorAction Stop)) { $startup.Add($file.Name) } } catch { }
        }
        try {
            $normal = Get-Item -LiteralPath (Join-Path $env:APPDATA 'Microsoft\Templates\Normal.dotm') -Force -ErrorAction Stop
            $level = if ($normal.Length -gt 1MB) { 'Warning' } else { 'Info' }
            $Findings.Add((New-OfficeRescueFinding Office $level 'Office.NormalTemplate' ('Normal.dotm {0:N0} KB, sửa {1:dd/MM/yyyy}{2}.' -f ($normal.Length / 1KB), $normal.LastWriteTime, $(if ($level -eq 'Warning') { ' – lớn bất thường, có thể làm Word chậm' } else { '' }))))
        } catch { }
    }
    if ($startup.Count) { $Findings.Add((New-OfficeRescueFinding Office Info 'Office.StartupFiles' ('{0} tệp trong thư mục khởi động Word / Excel (STARTUP / XLSTART).' -f $startup.Count) (($startup | Select-Object -First 20) -join ', '))) }
}

function Get-OfficeRescuePathContext([string]$Path, $Snapshot, [Collections.Generic.List[object]]$Findings) {
    $Findings.Add((New-OfficeRescueFinding File Info 'File.PathLength' ('Độ dài đường dẫn {0} ký tự.' -f $Path.Length)))
    if ($Path.Length -gt 218) { $Findings.Add((New-OfficeRescueFinding File Warning 'File.PathLength' 'Đường dẫn dài hơn 218 ký tự: Excel có thể không mở / không lưu được.')) }
    $attributes = [int]$Snapshot.Attributes
    if ($attributes -band [int][IO.FileAttributes]::ReadOnly) { $Findings.Add((New-OfficeRescueFinding File Warning 'File.ReadOnly' 'Tệp có thuộc tính Read-only: Word / Excel không lưu đè được.')) }
    if ($Path.StartsWith('\\')) {
        $Findings.Add((New-OfficeRescueFinding File Warning 'File.NetworkPath' 'Tệp nằm trên thư mục mạng (UNC): mạng chập chờn có thể làm treo khi mở / lưu.'))
        $Findings.Add((New-OfficeRescueFinding File Info 'File.Volume' 'Dung lượng trống của thư mục mạng: không có dữ liệu (không truy vấn máy chủ).'))
    } else {
        try {
            $drive = [IO.DriveInfo]::new([IO.Path]::GetPathRoot($Path))
            if ($drive.DriveType -eq 'Network') { $Findings.Add((New-OfficeRescueFinding File Warning 'File.NetworkPath' ('Tệp nằm trên ổ mạng {0}: mạng chập chờn có thể làm treo khi mở / lưu.' -f $drive.Name))) }
            if ($drive.DriveType -eq 'Removable') { $Findings.Add((New-OfficeRescueFinding File Info 'File.Removable' ('Tệp nằm trên ổ di động {0}.' -f $drive.Name))) }
            if ($drive.IsReady) {
                $Findings.Add((New-OfficeRescueFinding File Info 'File.Volume' ('Ổ {0} ({1}, {2}) còn trống {3:N1} / {4:N1} GB.' -f $drive.Name, $drive.DriveType, $drive.DriveFormat, ($drive.AvailableFreeSpace / 1GB), ($drive.TotalSize / 1GB))))
                if ($drive.AvailableFreeSpace -lt 1GB) { $Findings.Add((New-OfficeRescueFinding File Warning 'File.LowSpace' ('Ổ {0} còn dưới 1 GB: Office có thể không lưu được (cần chỗ cho tệp tạm).' -f $drive.Name))) }
            } else { $Findings.Add((New-OfficeRescueFinding File Info 'File.Volume' ('Ổ {0}: chưa sẵn sàng, không có dữ liệu dung lượng.' -f $drive.Name))) }
        } catch { $Findings.Add((New-OfficeRescueFinding File Info 'File.Volume' 'Dung lượng ổ chứa tệp: không có dữ liệu.')) }
    }
    try {
        $system = [IO.DriveInfo]::new($env:SystemDrive + '\')
        if ($system.IsReady -and $system.AvailableFreeSpace -lt 2GB) { $Findings.Add((New-OfficeRescueFinding File Warning 'File.LowSpace' ('Ổ hệ thống {0} còn {1:N1} GB: thư mục tạm của Office có thể đầy.' -f $system.Name, ($system.AvailableFreeSpace / 1GB)))) }
    } catch { }
    try {
        $acl = Get-Acl -LiteralPath $Path -ErrorAction Stop
        $rules = @($acl.Access | Select-Object -First 8 | ForEach-Object { '{0}: {1} ({2})' -f $_.IdentityReference, $_.FileSystemRights, $_.AccessControlType })
        $Findings.Add((New-OfficeRescueFinding File Info 'File.Acl' ('Chủ sở hữu: {0}; {1} quyền.' -f $acl.Owner, @($acl.Access).Count) ($rules -join '; ')))
        if (@($acl.Access | Where-Object { $_.AccessControlType -eq 'Deny' }).Count) { $Findings.Add((New-OfficeRescueFinding File Warning 'File.DenyAce' 'ACL có quyền Deny: một số tài khoản có thể không mở / lưu được.')) }
    } catch { $Findings.Add((New-OfficeRescueFinding File Info 'File.Acl' 'ACL: không có dữ liệu (không đọc được quyền).')) }
    try {
        $zone = (Get-Content -LiteralPath $Path -Stream 'Zone.Identifier' -ErrorAction Stop) -join "`n"
        if ($zone -match 'ZoneId=(\d)') {
            $id = [int]$Matches[1]
            if ($id -ge 3) { $Findings.Add((New-OfficeRescueFinding File Info 'File.Internet' ('Tệp có Mark of the Web (ZoneId={0}): tải từ Internet / email.' -f $id))) }
        }
    } catch { }
    $folder = Split-Path -Parent $Path; $name = Split-Path -Leaf $Path
    $candidates = @('~$' + $name)
    if ($name.Length -gt 2) { $candidates += '~$' + $name.Substring(2) }
    if ($name.Length -gt 1) { $candidates += '~$' + $name.Substring(1) }
    foreach ($candidate in ($candidates | Select-Object -Unique)) {
        try { if (Test-Path -LiteralPath (Join-Path $folder $candidate) -PathType Leaf) { $Findings.Add((New-OfficeRescueFinding File Info 'File.OwnerFile' 'Có tệp khoá ~$ cùng thư mục: tài liệu đang mở ở máy khác hoặc lần trước Office bị đóng đột ngột.' $candidate)); break } } catch { }
    }
}

function Get-OfficeRescueDefenderDetections {
    $names = @{}
    try { foreach ($threat in @(Get-MpThreat -ErrorAction Stop)) { $names[[string]$threat.ThreatID] = [string]$threat.ThreatName } } catch { }
    @(Get-MpThreatDetection -ErrorAction Stop | ForEach-Object {
        $id = [string]$_.ThreatID
        $statusId = if ($null -ne $_.ThreatStatusID) { [int]$_.ThreatStatusID } else { 0 }
        [pscustomobject]@{
            ThreatID = $id; Threat = $(if ($names.ContainsKey($id)) { $names[$id] } else { 'ThreatID ' + $id })
            StatusId = $statusId; Status = (Get-AvThreatStatusText $statusId); Time = $_.InitialDetectionTime
            Resources = @($_.Resources | ForEach-Object { [string]$_ })
        }
    })
}

function Get-OfficeRescueAntivirusEvidence([string]$Path, [scriptblock]$Reader, [Collections.Generic.List[object]]$Findings) {
    $evidence = [pscustomobject]@{ Available = $false; Source = 'Microsoft Defender – lịch sử phát hiện (Get-MpThreatDetection, chỉ đọc)'; Matches = @(); Total = 0 }
    try {
        $detections = @(if ($Reader) { & $Reader } else { Get-OfficeRescueDefenderDetections })
        $evidence.Available = $true; $evidence.Total = $detections.Count
    } catch {
        $Findings.Add((New-OfficeRescueFinding Antivirus Warning 'Av.Unavailable' 'Không đọc được lịch sử phát hiện Microsoft Defender (Defender tắt, bị AV khác thay thế hoặc thiếu quyền). Diệt virus: không kết luận.' $_.Exception.GetBaseException().Message))
        return $evidence
    }
    $full = $Path
    try { $full = [IO.Path]::GetFullPath($Path) } catch { }
    $hits = New-Object 'Collections.Generic.List[object]'
    foreach ($detection in $detections) {
        foreach ($resource in @($detection.Resources)) {
            $candidate = ([string]$resource) -replace '^[A-Za-z]+:_', ''
            if ($candidate -ieq $full -or $candidate.StartsWith($full + '->', [StringComparison]::OrdinalIgnoreCase)) {
                $hits.Add([pscustomobject]@{ Threat = $detection.Threat; Status = $detection.Status; Time = $detection.Time; Resource = $candidate }); break
            }
        }
    }
    $evidence.Matches = $hits.ToArray()
    if ($hits.Count) {
        foreach ($match in $hits) { $Findings.Add((New-OfficeRescueFinding Antivirus Review 'Av.Detection' ('Microsoft Defender đã phát hiện tệp này: {0} – {1}.' -f $match.Threat, $match.Status) ('Thời điểm: ' + $match.Time + '; nguồn: ' + $evidence.Source))) }
    } else {
        $Findings.Add((New-OfficeRescueFinding Antivirus Info 'Av.NoMatch' ('Không có phát hiện Defender nào khớp tệp này (đã xem {0} phát hiện). Không có nghĩa là tệp an toàn.' -f $detections.Count)))
    }
    return $evidence
}

function Invoke-OfficeRescueDiagnosis {
    param([string]$Path = '', $Progress = $null, [scriptblock]$AntivirusReader = $null, [switch]$SkipEnvironment)
    $findings = New-Object 'Collections.Generic.List[object]'
    $checks = New-Object 'Collections.Generic.List[string]'
    $limitations = New-Object 'Collections.Generic.List[string]'
    $budget = @{ Examined = [long]0 }
    $file = [ordered]@{ Path = $Path; Name = ''; Extension = ''; Size = $null; Created = 'không có'; Modified = 'không có'; Attributes = 'không có'; Sha256 = '' }
    $coverage = @{ Format = 'unknown'; Description = 'Chưa xác định'; Kind = '–'; Container = $false; Supported = $false; Complete = $false; Encrypted = $false }
    $antivirus = $null
    $snapshot = $null
    Set-OfficeRescueProgress $Progress 'Đang đọc thông tin tệp…'
    $ancestor = $null
    if (-not $Path -or -not [IO.Path]::IsPathRooted($Path)) {
        $findings.Add((New-OfficeRescueFinding File Limit 'File.Path' 'Cần đường dẫn đầy đủ tới tệp.'))
    } else {
        $ancestor = $null
        try { $ancestor = Get-OfficeRescueReparseAncestor $Path }
        catch { $findings.Add((New-OfficeRescueFinding File Limit 'File.PathCheck' ('Không kiểm tra được các thư mục cha của đường dẫn: ' + $_.Exception.GetBaseException().Message))) }
        if ($ancestor) { $findings.Add((New-OfficeRescueFinding File Limit 'File.ReparsePoint' 'Một thư mục cha là symlink / junction / mount point: không theo liên kết, không đọc tệp.' $ancestor)) }
    }
    if ($null -ne $ancestor -and -not $ancestor) {
        try { $snapshot = Get-OfficeRescueFileSnapshot $Path }
        catch { $findings.Add((New-OfficeRescueFinding File Limit 'File.NotFound' ('Không tìm thấy / không đọc được thông tin tệp: ' + $_.Exception.GetBaseException().Message))) }
    }
    if ($snapshot) {
        $file.Name = $snapshot.Name; $file.Extension = $(if ($snapshot.Extension) { $snapshot.Extension.ToLowerInvariant() } else { '(không có)' })
        $file.Created = $snapshot.Created.ToLocalTime().ToString('dd/MM/yyyy HH:mm:ss'); $file.Modified = $snapshot.Modified.ToLocalTime().ToString('dd/MM/yyyy HH:mm:ss')
        $file.Attributes = [string]$snapshot.Attributes; $file.Size = $snapshot.Length
        $attributes = [int]$snapshot.Attributes
        if (-not $snapshot.IsFile) { $findings.Add((New-OfficeRescueFinding File Limit 'File.NotFile' 'Đường dẫn là thư mục, không phải tệp.')) }
        elseif ($snapshot.IsLink) { $findings.Add((New-OfficeRescueFinding File Limit 'File.ReparsePoint' 'Tệp là symlink: không theo liên kết, không đọc nội dung.')) }
        elseif (($attributes -band 0x00400000) -or ($attributes -band 0x00040000) -or ($attributes -band [int][IO.FileAttributes]::Offline)) {
            $findings.Add((New-OfficeRescueFinding File Limit 'File.CloudPlaceholder' 'Tệp chỉ có trên đám mây / offline (OneDrive Files On-Demand): đọc sẽ tải tệp qua mạng nên không đọc. Chọn "Always keep on this device" rồi kiểm tra lại.'))
        } else {
            if ($attributes -band [int][IO.FileAttributes]::ReparsePoint) { $findings.Add((New-OfficeRescueFinding File Info 'File.ReparseOther' 'Tệp có reparse point không phải liên kết (thường là OneDrive / đồng bộ đám mây, đã có sẵn trên máy).')) }
            $checks.Add('Định danh tệp: kích thước, thời gian, thuộc tính, SHA-256 – đọc một lần qua handle chỉ đọc.')
            $source = Read-OfficeRescueSource $Path ([long]$snapshot.Length) $findings
            $file.Sha256 = $source.Sha256
            if ($source.Sha256) {
                # Anything read through a path that is now a link (or cannot be re-checked) is dropped
                # before it is parsed, hashed into the report or classified. Detection only, see
                # Get-OfficeRescuePathRedirect.
                Set-OfficeRescueProgress $Progress 'Đang kiểm tra lại đường dẫn…'
                $redirect = $null
                try { $redirect = Get-OfficeRescuePathRedirect $Path }
                catch { $findings.Add((New-OfficeRescueFinding File Limit 'File.PathCheck' ('Không kiểm tra lại được đường dẫn sau khi đọc tệp: ' + $_.Exception.GetBaseException().Message))) }
                if ($redirect) { $findings.Add((New-OfficeRescueFinding File Limit 'File.PathChanged' 'Đường dẫn trở thành symlink / junction trong lúc đọc tệp: bỏ kết quả đọc, không phân tích.' $redirect)) }
                if ($null -eq $redirect -or $redirect) { $source.Bytes = $null; $file.Sha256 = '' }
            }
            if ($null -ne $source.Bytes) {
                Set-OfficeRescueProgress $Progress 'Đang phân tích cấu trúc tài liệu…'
                $checks.Add('Nhận diện định dạng theo cấu trúc (chữ ký CFB / ZIP), không theo phần mở rộng.')
                try { $coverage = Get-OfficeRescueDocumentInspection $source.Bytes $findings $budget }
                catch {
                    $parseError = Get-OfficeRescueParseError $_
                    $findings.Add((New-OfficeRescueFinding Document $(if ($parseError.Limit) { 'Limit' } else { 'Structure' }) ('Document.' + $parseError.Code) ('Dừng phân tích: ' + $parseError.Message)))
                    $coverage.Complete = $false
                }
                switch ($coverage.Kind) {
                    'ZIP / OPC' {
                        $checks.Add('OOXML: danh mục ZIP, tên part, giới hạn giải nén, [Content_Types].xml, relationship, XML (cấm DTD / entity ngoài).')
                        $checks.Add('OOXML: VBA project và điểm tự chạy, OLE / đối tượng nhúng, ActiveX, relationship ngoài, macro sheet, tên Auto_Open.')
                    }
                    'CFB' {
                        $checks.Add('CFB: header, DIFAT / FAT / MiniFAT, cây thư mục, biên stream, vòng lặp và vùng chồng lấn.')
                        if ($coverage.Format -eq 'doc') { $checks.Add('Word .doc: FIB, bảng 0Table / 1Table, CLX, DOP, Macros / VBA, ObjectPool.') }
                        if ($coverage.Format -eq 'xls') { $checks.Add('Excel .xls: BOF / EOF, biên record BIFF, BoundSheet, FilePass, macro sheet, Auto_Open, SupBook, VBA.') }
                    }
                }
                $expected = @{ doc = '.doc'; xls = '.xls'; docx = '.docx'; docm = '.docm'; xlsx = '.xlsx'; xlsm = '.xlsm'; dotx = '.dotx'; dotm = '.dotm'; xltx = '.xltx'; xltm = '.xltm'; xlam = '.xlam'; xlsb = '.xlsb' }
                if ($expected.ContainsKey($coverage.Format) -and $expected[$coverage.Format] -ne $file.Extension) {
                    $findings.Add((New-OfficeRescueFinding Document Warning 'Format.ExtensionMismatch' ('Phần mở rộng {0} không khớp nội dung thực tế ({1}).' -f $file.Extension, $coverage.Description)))
                }
            }
        }
        if (-not $SkipEnvironment) {
            Set-OfficeRescueProgress $Progress 'Đang đọc môi trường Office và đường dẫn…'
            $checks.Add('Tệp / đường dẫn: độ dài, ổ đĩa, dung lượng trống, thuộc tính, ACL, Mark of the Web, tệp khoá ~$.')
            try { Get-OfficeRescuePathContext $Path $snapshot $findings } catch { $findings.Add((New-OfficeRescueFinding File Info 'File.Context' 'Thông tin đường dẫn: không có dữ liệu.')) }
        }
    }
    if (-not $SkipEnvironment) {
        $checks.Add('Môi trường Office: phiên bản / bitness, tiến trình Word / Excel, add-in COM, thư mục khởi động, Normal.dotm.')
        try { Get-OfficeRescueOfficeContext $findings } catch { $findings.Add((New-OfficeRescueFinding Office Info 'Office.Context' 'Môi trường Office: không có dữ liệu.')) }
    }
    Set-OfficeRescueProgress $Progress 'Đang đối chiếu lịch sử Microsoft Defender…'
    $checks.Add('Diệt virus: đối chiếu lịch sử phát hiện Microsoft Defender theo đường dẫn tệp (chỉ đọc).')
    $antivirus = Get-OfficeRescueAntivirusEvidence $Path $AntivirusReader $findings
    if ($snapshot) {
        try {
            $after = Get-OfficeRescueFileSnapshot $Path
            if ($after.Length -ne $snapshot.Length -or $after.Modified -ne $snapshot.Modified -or $after.Created -ne $snapshot.Created -or $after.Attributes -ne $snapshot.Attributes) {
                $findings.Add((New-OfficeRescueFinding File Warning 'File.ChangedDuringCheck' 'Tệp bị thay đổi bởi chương trình khác trong lúc kiểm tra; kết quả có thể không khớp bản hiện tại.'))
            }
        } catch { }
    }
    $limitations.Add('Phân tích tĩnh: không mở tài liệu bằng Word / Excel, không chạy macro, không tính công thức, không kích hoạt OLE / COM, không truy cập liên kết ngoài.')
    $limitations.Add('Không đọc nội dung chữ / ô và mã trường (field code, DDE); chỉ kiểm tra cấu trúc và các thành phần chủ động.')
    $limitations.Add('Điểm tự chạy VBA được nhận diện theo tên thủ tục chuẩn (AutoOpen, Document_Open, Workbook_Open…); macro bị làm rối hoặc dùng sự kiện ActiveX có thể không được nhận diện.')
    $limitations.Add('Chỉ đối chiếu lịch sử Microsoft Defender; các phần mềm diệt virus khác không được đối chiếu.')
    if ($coverage.Format -in 'doc', 'xls', 'cfb') { $limitations.Add('Với .doc / .xls, CLEAN chỉ khi cả vỏ CFB và cấu trúc Word / BIFF được hỗ trợ đều kiểm tra xong.') }
    $limitations.Add('CLEAN không bảo đảm tệp vô hại; chỉ phản ánh phạm vi kiểm tra ở trên.')
    $classification = Get-OfficeRescueClassification $findings $coverage $antivirus
    $report = [pscustomobject]@{
        Schema = 1; Tool = 'TechMaster Office Rescue Phase 1'; Time = (Get-Date).ToString('dd/MM/yyyy HH:mm:ss')
        File = [pscustomobject]$file
        Format = [pscustomobject]@{ Detected = $coverage.Format; Description = $coverage.Description; Kind = $coverage.Kind }
        Coverage = [pscustomobject]@{ Container = [bool]$coverage.Container; Supported = [bool]$coverage.Supported; Complete = [bool]$coverage.Complete; Encrypted = [bool]$coverage.Encrypted }
        Checks = $checks.ToArray(); Findings = $findings.ToArray(); Antivirus = $antivirus
        Classification = $classification; Limitations = $limitations.ToArray(); NextSteps = @()
        ExaminedBytes = [long]$budget.Examined
    }
    $report.NextSteps = Get-OfficeRescueNextSteps $report
    Set-OfficeRescueProgress $Progress 'Hoàn tất.'
    return $report
}
