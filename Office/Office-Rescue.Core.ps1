# Office Rescue Phase 1: static, read-only document triage. Pure functions over an in-memory copy
# of the selected file: format detection by structure, OOXML package inspection, classification
# and report text. Legacy .doc / .xls parsing lives in Office-Rescue.Cfb.ps1.
. (Join-Path $PSScriptRoot 'Office-Rescue.Cfb.ps1')

$script:OoxmlRelationship = 'http://schemas.openxmlformats.org/package/2006/relationships'
$script:OoxmlMainTypes = @{
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml' = @('docx', 'Word (.docx)', $true, $false)
    'application/vnd.ms-word.document.macroenabled.main+xml'                           = @('docm', 'Word có macro (.docm)', $true, $true)
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml'       = @('xlsx', 'Excel (.xlsx)', $true, $false)
    'application/vnd.ms-excel.sheet.macroenabled.main+xml'                             = @('xlsm', 'Excel có macro (.xlsm)', $true, $true)
    'application/vnd.openxmlformats-officedocument.wordprocessingml.template.main+xml' = @('dotx', 'Word template (.dotx)', $false, $false)
    'application/vnd.ms-word.template.macroenabledtemplate.main+xml'                   = @('dotm', 'Word template có macro (.dotm)', $false, $true)
    'application/vnd.openxmlformats-officedocument.spreadsheetml.template.main+xml'    = @('xltx', 'Excel template (.xltx)', $false, $false)
    'application/vnd.ms-excel.template.macroenabled.main+xml'                          = @('xltm', 'Excel template có macro (.xltm)', $false, $true)
    'application/vnd.ms-excel.addin.macroenabled.main+xml'                             = @('xlam', 'Excel add-in (.xlam)', $false, $true)
    'application/vnd.ms-excel.sheet.binary.macroenabled.main'                          = @('xlsb', 'Excel binary (.xlsb)', $false, $true)
}

function Get-OfficeRescueXmlSettings {
    $settings = New-Object Xml.XmlReaderSettings
    $settings.DtdProcessing = [Xml.DtdProcessing]::Prohibit
    $settings.XmlResolver = $null
    $settings.MaxCharactersFromEntities = 1024
    $settings.MaxCharactersInDocument = $script:OfficeRescueLimits.MaxXmlCharacters
    $settings.IgnoreComments = $true; $settings.IgnoreProcessingInstructions = $true
    $settings.CloseInput = $true
    return $settings
}

function Read-OfficeRescueXml([byte[]]$Bytes) {
    # DTDs are refused, no resolver is attached, so no external entity or network access is possible.
    $document = New-Object Xml.XmlDocument
    $document.XmlResolver = $null
    $reader = [Xml.XmlReader]::Create([IO.MemoryStream]::new($Bytes, $false), (Get-OfficeRescueXmlSettings))
    try { $document.Load($reader) } finally { $reader.Dispose() }
    return $document
}

function Test-OfficeRescueXmlWellFormed([byte[]]$Bytes) {
    $reader = [Xml.XmlReader]::Create([IO.MemoryStream]::new($Bytes, $false), (Get-OfficeRescueXmlSettings))
    try { while ($reader.Read()) { } } finally { $reader.Dispose() }
}

function Get-OfficeRescueFileKind([byte[]]$Bytes) {
    if ($null -eq $Bytes -or $Bytes.Length -eq 0) { return 'Empty' }
    if (Test-OfficeRescueCfbSignature $Bytes) { return 'Cfb' }
    if ($Bytes.Length -ge 4 -and $Bytes[0] -eq 0x50 -and $Bytes[1] -eq 0x4B -and (($Bytes[2] -eq 3 -and $Bytes[3] -eq 4) -or ($Bytes[2] -eq 5 -and $Bytes[3] -eq 6))) { return 'Zip' }
    $head = [Text.Encoding]::ASCII.GetString($Bytes, 0, [Math]::Min(512, $Bytes.Length)).TrimStart([char]0xEF, [char]0xBB, [char]0xBF, ' ', "`r", "`n", "`t")
    if ($head.StartsWith('{\rtf')) { return 'Rtf' }
    if ($head -match '^(?i)(<\?xml|<html|<!doctype html|MIME-Version:)') { return 'Markup' }
    return 'Unknown'
}

function Get-OfficeRescueSafeTarget([string]$Target) {
    # External targets are evidence, but paths / query strings may hold personal data: keep scheme and host only.
    if (-not $Target) { return '' }
    if ($Target.StartsWith('\\')) { $parts = $Target.TrimStart('\').Split('\'); return '\\' + (($parts | Select-Object -First 2) -join '\') + '\…' }
    $uri = $null
    if ([Uri]::TryCreate($Target, [UriKind]::Absolute, [ref]$uri)) {
        if ($uri.Scheme -eq 'file') { return 'file:' + $(if ($uri.IsUnc) { '\\' + $uri.Host + '\…' } else { '(đường dẫn cục bộ)' }) }
        if ($uri.Host) { return $uri.Scheme + '://' + $uri.Host + '/…' }
        return $uri.Scheme + ':…'
    }
    return '(đường dẫn tương đối)'
}

function Test-OfficeRescueRemoteTarget([string]$Target) {
    return ($Target -match '^(?i)(https?|ftp|file|smb|webdav)://' -or $Target.StartsWith('\\') -or $Target -match '^(?i)mhtml:')
}

function Resolve-OfficeRescuePartName([string]$SourcePart, [string]$Target) {
    $target = [Uri]::UnescapeDataString(($Target -split '#', 2)[0]).Replace('\', '/')
    if ($target.StartsWith('/')) { $combined = $target.TrimStart('/') }
    else {
        $folder = if ($SourcePart.Contains('/')) { $SourcePart.Substring(0, $SourcePart.LastIndexOf('/') + 1) } else { '' }
        $combined = $folder + $target
    }
    $segments = New-Object 'Collections.Generic.List[string]'
    foreach ($segment in $combined.Split('/')) {
        if ($segment -eq '' -or $segment -eq '.') { continue }
        if ($segment -eq '..') { if ($segments.Count) { $segments.RemoveAt($segments.Count - 1) } else { return $null }; continue }
        $segments.Add($segment)
    }
    return ($segments -join '/')
}

function Read-OfficeRescueZipEntry($Entry, [hashtable]$Budget) {
    $max = $script:OfficeRescueLimits.MaxStreamBytes
    if ($Entry.Length -gt $max) { Stop-OfficeRescueParse 'LimitExceeded' ('Part "{0}" khai báo {1} byte, vượt giới hạn.' -f $Entry.FullName, $Entry.Length) }
    if ($Entry.Length -gt 1MB -and $Entry.CompressedLength -gt 0 -and ($Entry.Length / [double]$Entry.CompressedLength) -gt $script:OfficeRescueLimits.MaxZipRatio) {
        Stop-OfficeRescueParse 'LimitExceeded' ('Part "{0}" có tỉ lệ nén bất thường ({1:N0}:1), dừng để tránh zip bomb.' -f $Entry.FullName, ($Entry.Length / [double]$Entry.CompressedLength))
    }
    $reader = $Entry.Open()
    try {
        $memory = New-Object IO.MemoryStream
        $buffer = New-Object byte[] 65536; $total = [long]0
        while (($read = $reader.Read($buffer, 0, $buffer.Length)) -gt 0) {
            $total += $read
            # The declared length can lie; the actual expanded size is enforced while reading.
            if ($total -gt $max -or $total -gt [Math]::Max([long]$Entry.Length, [long]0)) { Stop-OfficeRescueParse 'LimitExceeded' ('Part "{0}" giải nén dài hơn khai báo / giới hạn.' -f $Entry.FullName) }
            Add-OfficeRescueBudget $Budget $read
            $memory.Write($buffer, 0, $read)
        }
        return ,$memory.ToArray()
    } finally { $reader.Dispose() }
}

function Get-OfficeRescueOoxmlInspection([byte[]]$Bytes, [hashtable]$Budget, [Collections.Generic.List[object]]$Findings) {
    $result = @{ Format = 'zip'; Description = 'ZIP (không phải gói Office)'; Container = $false; Supported = $false; Complete = $false; Encrypted = $false }
    $complete = $true
    Add-Type -AssemblyName System.IO.Compression
    $memory = [IO.MemoryStream]::new($Bytes, $false)
    $zip = $null
    function Add-Structure([string]$Code, [string]$Message, [string]$Evidence = '') { $Findings.Add((New-OfficeRescueFinding Document Structure ('Ooxml.' + $Code) $Message $Evidence)); Set-Variable -Name complete -Value $false -Scope 1 }
    try {
        try {
            $zip = New-Object IO.Compression.ZipArchive($memory, [IO.Compression.ZipArchiveMode]::Read, $false)
            $entries = @($zip.Entries)
        } catch {
            $parseError = Get-OfficeRescueParseError $_
            $Findings.Add((New-OfficeRescueFinding Document Structure 'Ooxml.Zip' ('Gói ZIP hỏng, không đọc được danh mục: ' + $parseError.Message)))
            return $result
        }
        if ($entries.Count -gt $script:OfficeRescueLimits.MaxZipEntries) {
            $Findings.Add((New-OfficeRescueFinding Document Limit 'Ooxml.LimitExceeded' ('Gói có {0} part, vượt giới hạn {1}.' -f $entries.Count, $script:OfficeRescueLimits.MaxZipEntries)))
            return $result
        }
        $result.Container = $true
        $parts = @{}
        foreach ($entry in $entries) {
            $name = $entry.FullName
            if ($name.EndsWith('/') -and $entry.Length -eq 0) { continue }
            if ($name.Contains('\') -or $name.StartsWith('/') -or $name.Contains(':') -or ('/' + $name + '/').Contains('/../')) { Add-Structure 'PartName' 'Tên part không hợp lệ (đường dẫn tuyệt đối / ".." / ký tự cấm). Không giải nén ra đĩa.' $name; continue }
            $key = $name.ToLowerInvariant()
            if ($parts.ContainsKey($key)) { Add-Structure 'DuplicatePart' 'Gói có part trùng tên.' $name; continue }
            $parts[$key] = $entry
        }
        $Findings.Add((New-OfficeRescueFinding Document Info 'Ooxml.Package' ('Gói ZIP đọc được: {0} part.' -f $parts.Count)))
        $read = @{}
        $readPart = {
            param([string]$PartName)
            $key = $PartName.ToLowerInvariant()
            if ($read.ContainsKey($key)) { return ,$read[$key] }
            $bytes = Read-OfficeRescueZipEntry $parts[$key] $Budget
            $read[$key] = $bytes
            return ,$bytes
        }
        # Every XML / relationship part must be well-formed (bounded, DTD prohibited).
        foreach ($key in @($parts.Keys | Sort-Object)) {
            if ($key -notmatch '\.(xml|rels|vml)$') { continue }
            try { Test-OfficeRescueXmlWellFormed (& $readPart $parts[$key].FullName) }
            catch {
                $parseError = Get-OfficeRescueParseError $_
                if ($parseError.Limit) { $Findings.Add((New-OfficeRescueFinding Document Limit 'Ooxml.LimitExceeded' $parseError.Message $parts[$key].FullName)); $complete = $false }
                else { Add-Structure 'MalformedXml' ('XML hỏng / bị từ chối (DTD không được phép): ' + $parseError.Message) $parts[$key].FullName }
            }
        }
        if (-not $parts.ContainsKey('[content_types].xml')) { Add-Structure 'ContentTypes' 'Thiếu [Content_Types].xml.' }
        if (-not $parts.ContainsKey('_rels/.rels')) { Add-Structure 'PackageRels' 'Thiếu _rels/.rels.' }
        $defaults = @{}; $overrides = @{}
        if ($parts.ContainsKey('[content_types].xml')) {
            try {
                $types = Read-OfficeRescueXml (& $readPart '[Content_Types].xml')
                foreach ($node in @($types.DocumentElement.ChildNodes)) {
                    if ($node.LocalName -eq 'Default') { $defaults[([string]$node.GetAttribute('Extension')).ToLowerInvariant()] = ([string]$node.GetAttribute('ContentType')).ToLowerInvariant() }
                    elseif ($node.LocalName -eq 'Override') { $overrides[([string]$node.GetAttribute('PartName')).TrimStart('/').ToLowerInvariant()] = ([string]$node.GetAttribute('ContentType')).ToLowerInvariant() }
                }
            } catch { }
        }
        $contentType = {
            param([string]$PartName)
            $key = $PartName.ToLowerInvariant()
            if ($overrides.ContainsKey($key)) { return $overrides[$key] }
            $extension = if ($key.Contains('.')) { $key.Substring($key.LastIndexOf('.') + 1) } else { '' }
            if ($defaults.ContainsKey($extension)) { return $defaults[$extension] }
            return ''
        }
        foreach ($key in @($parts.Keys)) {
            if ($key -eq '[content_types].xml') { continue }
            if (-not (& $contentType $key)) { Add-Structure 'MissingContentType' 'Part không có content type trong [Content_Types].xml.' $parts[$key].FullName }
        }

        # Relationships of every part.
        $relationships = New-Object 'Collections.Generic.List[object]'
        foreach ($key in @($parts.Keys | Where-Object { $_ -match '(^|/)_rels/[^/]*\.rels$' })) {
            $relsName = $parts[$key].FullName
            $folder = $relsName.Substring(0, $relsName.LastIndexOf('_rels/'))
            $source = $folder + [IO.Path]::GetFileNameWithoutExtension($relsName.Substring($relsName.LastIndexOf('/') + 1))
            if ($relsName -ieq '_rels/.rels') { $source = '' }
            try { $document = Read-OfficeRescueXml (& $readPart $relsName) } catch { continue }
            foreach ($node in @($document.DocumentElement.ChildNodes)) {
                if ($node.LocalName -ne 'Relationship') { continue }
                $relationships.Add([pscustomobject]@{
                    Source = $source; Rels = $relsName; Id = [string]$node.GetAttribute('Id'); Type = [string]$node.GetAttribute('Type')
                    Target = [string]$node.GetAttribute('Target'); External = ([string]$node.GetAttribute('TargetMode') -ieq 'External'); Resolved = $null
                })
            }
        }
        foreach ($relationship in $relationships) {
            if ($relationship.External) { continue }
            if (-not $relationship.Target) { Add-Structure 'Relationship' 'Relationship nội bộ không có Target.' ($relationship.Rels + '#' + $relationship.Id); continue }
            $resolved = Resolve-OfficeRescuePartName $relationship.Source $relationship.Target
            if (-not $resolved) { Add-Structure 'Relationship' 'Relationship trỏ ra ngoài gói (".." vượt gốc).' ($relationship.Rels + '#' + $relationship.Id); continue }
            $relationship.Resolved = $resolved
            if (-not $parts.ContainsKey($resolved.ToLowerInvariant())) { Add-Structure 'BrokenRelationship' 'Relationship trỏ tới part không tồn tại.' ($relationship.Rels + '#' + $relationship.Id + ' → ' + $resolved) }
        }

        # Main part and actual format.
        $main = @($relationships | Where-Object { $_.Source -eq '' -and $_.Type -match '/officeDocument$' -and -not $_.External } | Select-Object -First 1)
        $mainType = ''
        if (-not $main.Count -or -not $main[0].Resolved) { Add-Structure 'MainPart' 'Thiếu relationship officeDocument tới phần nội dung chính.' }
        else {
            $mainType = & $contentType $main[0].Resolved
            if (-not $parts.ContainsKey($main[0].Resolved.ToLowerInvariant())) { $mainType = '' }
        }
        if ($script:OoxmlMainTypes.ContainsKey($mainType)) {
            $known = $script:OoxmlMainTypes[$mainType]
            $result.Format = $known[0]; $result.Description = $known[1]; $result.Supported = [bool]$known[2]; $macroFormat = [bool]$known[3]
            if (-not $result.Supported) { $Findings.Add((New-OfficeRescueFinding Document Limit 'Ooxml.Unsupported' ('Định dạng {0} chưa nằm trong phạm vi Phase 1 (.docx / .docm / .xlsx / .xlsm); chỉ liệt kê thành phần.' -f $known[1]))); $complete = $false }
        } else {
            $macroFormat = $false
            if ($mainType) { $result.Description = 'Gói OPC không phải Word / Excel (' + $mainType + ')' }
            elseif ($parts.ContainsKey('mimetype')) { $result.Description = 'Gói ZIP / ODF (không phải Office Open XML)' }
            $Findings.Add((New-OfficeRescueFinding Document Limit 'Ooxml.Unsupported' ('Không nhận diện được tài liệu Word / Excel trong gói: ' + $result.Description)))
            $complete = $false
        }

        # Active-content inventory. Presence alone is informational.
        $vbaParts = @($parts.Keys | Where-Object { $_ -match '(^|/)vbaproject\.bin$' })
        foreach ($key in $vbaParts) {
            $location = $parts[$key].FullName
            try {
                $vbaBytes = & $readPart $location
                $vbaCfb = Read-OfficeRescueCfb $vbaBytes $Budget $location
                if (Find-CfbItem $vbaCfb 'VBA' 1) { if (-not (Get-OfficeRescueVbaProject $vbaCfb 'VBA' $location $Findings)) { $complete = $false } }
                else { Add-Structure 'VbaStorage' 'vbaProject.bin thiếu storage VBA.' $location }
            } catch {
                $parseError = Get-OfficeRescueParseError $_
                $Findings.Add((New-OfficeRescueFinding Document $(if ($parseError.Limit) { 'Limit' } else { 'Structure' }) ('Vba.' + $parseError.Code) ('vbaProject.bin lỗi: ' + $parseError.Message) $location)); $complete = $false
            }
        }
        if ($vbaParts.Count -and $result.Supported -and -not $macroFormat) {
            $Findings.Add((New-OfficeRescueFinding Document Review 'Ooxml.MacroInMacroFreeFormat' ('Định dạng {0} không cho phép macro nhưng gói vẫn chứa vbaProject.bin.' -f $result.Description)))
        }
        $ole = @($relationships | Where-Object { $_.Type -match '/(oleObject|package)$' -and -not $_.External })
        $embedded = @($parts.Keys | Where-Object { $_ -match '/embeddings/' })
        if ($ole.Count -or $embedded.Count) {
            $evidence = (@($embedded | Select-Object -First 20 | ForEach-Object { $parts[$_].FullName }) -join ', ')
            $Findings.Add((New-OfficeRescueFinding Document Info 'Ole.Embedded' ('Có {0} đối tượng nhúng / OLE ({1} part trong embeddings). Không kích hoạt, không trích xuất.' -f [Math]::Max($ole.Count, $embedded.Count), $embedded.Count) $evidence))
        }
        $activeX = @($parts.Keys | Where-Object { $_ -match '/activex/' })
        if ($activeX.Count -or @($relationships | Where-Object { $_.Type -match '/control$' }).Count) {
            $Findings.Add((New-OfficeRescueFinding Document Info 'Ooxml.ActiveX' ('Có điều khiển ActiveX / form control ({0} part).' -f $activeX.Count) ((@($activeX | Select-Object -First 20 | ForEach-Object { $parts[$_].FullName })) -join ', ')))
        }
        $customUi = @($parts.Keys | Where-Object { $_ -match '^customui/' })
        if ($customUi.Count) { $Findings.Add((New-OfficeRescueFinding Document Info 'Ooxml.CustomUI' 'Có tuỳ biến ribbon (customUI) – callback chỉ chạy khi macro được bật.')) }
        $macroSheets = @($parts.Keys | Where-Object { $_ -match '^xl/macrosheets/' })
        if ($macroSheets.Count) { $Findings.Add((New-OfficeRescueFinding Document Info 'Xls.MacroSheet' ('Có {0} macro sheet Excel 4.0 (XLM). Chỉ có macro sheet không có nghĩa là độc hại.' -f $macroSheets.Count))) }

        # External relationships.
        $external = @($relationships | Where-Object External)
        $links = @($external | Where-Object { $_.Type -match '/hyperlink$' })
        if ($links.Count) { $Findings.Add((New-OfficeRescueFinding Document Info 'Ooxml.Hyperlink' ('Có {0} hyperlink ra ngoài (không mở, không truy cập).' -f $links.Count) ((@($links | Select-Object -First 5 | ForEach-Object { Get-OfficeRescueSafeTarget $_.Target }) | Select-Object -Unique) -join ', '))) }
        foreach ($relationship in @($external | Where-Object { $_.Type -notmatch '/hyperlink$' })) {
            $kind = $relationship.Type.Substring($relationship.Type.LastIndexOf('/') + 1)
            $evidence = $relationship.Rels + '#' + $relationship.Id + ' → ' + (Get-OfficeRescueSafeTarget $relationship.Target)
            $remote = Test-OfficeRescueRemoteTarget $relationship.Target
            if ($kind -in 'attachedTemplate', 'oleObject', 'frame', 'subDocument' -and $remote) {
                $Findings.Add((New-OfficeRescueFinding Document Review ('Ooxml.External.' + $kind) ('Tài liệu tải {0} từ vị trí ngoài khi mở. Kỹ thuật này thường bị lạm dụng để nạp template / đối tượng từ xa.' -f $kind) $evidence))
            } elseif ($kind -in 'externalLinkPath', 'externalLink') {
                $Findings.Add((New-OfficeRescueFinding Document Info 'Ooxml.ExternalWorkbook' 'Liên kết tới workbook ngoài (không mở / không cập nhật). Liên kết hỏng có thể làm Excel chậm khi mở.' $evidence))
            } else {
                $Findings.Add((New-OfficeRescueFinding Document Info ('Ooxml.External.' + $kind) ('Relationship ngoài kiểu {0} (không truy cập).' -f $kind) $evidence))
            }
        }

        # Excel auto-run names and very-hidden macro sheets in workbook.xml (structure only, no cell values).
        if ($result.Format -in 'xlsx', 'xlsm' -and $main.Count -and $main[0].Resolved -and $parts.ContainsKey($main[0].Resolved.ToLowerInvariant())) {
            try {
                $workbook = Read-OfficeRescueXml (& $readPart $main[0].Resolved)
                $autoOpen = 0; $hiddenMacro = 0
                foreach ($node in @($workbook.GetElementsByTagName('definedName', $workbook.DocumentElement.NamespaceURI))) {
                    if ([string]$node.GetAttribute('name') -match '^(_xlnm\.)?Auto_Open') { $autoOpen++ }
                }
                foreach ($node in @($workbook.GetElementsByTagName('sheet', $workbook.DocumentElement.NamespaceURI))) {
                    if ([string]$node.GetAttribute('state') -ne 'veryHidden') { continue }
                    $id = ''
                    foreach ($attribute in $node.Attributes) { if ($attribute.LocalName -eq 'id' -and $attribute.NamespaceURI -match 'relationships') { $id = $attribute.Value } }
                    $target = @($relationships | Where-Object { $_.Source -ieq $main[0].Resolved -and $_.Id -eq $id } | Select-Object -First 1)
                    if ($target.Count -and $target[0].Type -match '/(xlMacrosheet|xlIntlMacrosheet)$') { $hiddenMacro++ }
                }
                if ($autoOpen) { $Findings.Add((New-OfficeRescueFinding Document Review 'Xls.AutoOpenName' 'Workbook định nghĩa tên Auto_Open: macro chạy tự động khi mở nếu macro được bật.')) }
                if ($hiddenMacro) { $Findings.Add((New-OfficeRescueFinding Document Review 'Xls.HiddenMacroSheet' ('Có {0} macro sheet bị ẩn sâu (very hidden).' -f $hiddenMacro))) }
            } catch { }
        }
        if ($result.Supported -and $complete) { $Findings.Add((New-OfficeRescueFinding Document Info 'Ooxml.Structure' ('Cấu trúc gói hợp lệ: content type, relationship và XML của {0} part.' -f $parts.Count))) }
    } catch {
        $parseError = Get-OfficeRescueParseError $_
        $Findings.Add((New-OfficeRescueFinding Document $(if ($parseError.Limit) { 'Limit' } else { 'Structure' }) ('Ooxml.' + $parseError.Code) $parseError.Message))
        $complete = $false
    } finally {
        if ($zip) { $zip.Dispose() }
        $memory.Dispose()
    }
    $result.Complete = $complete -and $result.Supported
    return $result
}

function Get-OfficeRescueDocumentInspection([byte[]]$Bytes, [Collections.Generic.List[object]]$Findings, [hashtable]$Budget) {
    $kind = Get-OfficeRescueFileKind $Bytes
    switch ($kind) {
        'Cfb' { $result = Get-OfficeRescueCfbInspection $Bytes $Budget $Findings; $result.Container = [bool]$result.Container; $result.Kind = 'CFB'; return $result }
        'Zip' { $result = Get-OfficeRescueOoxmlInspection $Bytes $Budget $Findings; $result.Kind = 'ZIP / OPC'; return $result }
    }
    $description = switch ($kind) {
        'Empty'  { 'Tệp rỗng (0 byte)' }
        'Rtf'    { 'Rich Text Format (RTF) đặt tên như tài liệu Office' }
        'Markup' { 'HTML / XML / MHT đặt tên như tài liệu Office' }
        default  { 'Không nhận diện được (không phải CFB / ZIP)' }
    }
    $Findings.Add((New-OfficeRescueFinding Document Limit ('Format.' + $kind) ('Định dạng thực tế: {0}. Chưa hỗ trợ kiểm tra nội dung.' -f $description)))
    return @{ Format = $kind.ToLowerInvariant(); Description = $description; Kind = $kind; Container = $false; Supported = $false; Complete = $false; Encrypted = $false }
}

function Get-OfficeRescueClassification($Findings, $Coverage, $Antivirus) {
    # Section 3 contract. AV evidence alone decides MALICIOUS; static indicators at most SUSPICIOUS;
    # anything not fully inspected is UNKNOWN; CLEAN only when every supported check completed.
    $document = @($Findings | Where-Object { $_.Area -eq 'Document' })
    if ($Antivirus -and @($Antivirus.Matches).Count) { return 'MALICIOUS' }
    if (@($document | Where-Object Level -eq 'Review').Count) { return 'SUSPICIOUS' }
    if (-not ($Coverage -and $Coverage.Supported -and $Coverage.Complete)) { return 'UNKNOWN' }
    if (@($document | Where-Object { $_.Level -in 'Structure', 'Limit' }).Count) { return 'UNKNOWN' }
    return 'CLEAN'
}

function Get-OfficeRescueVerdictText([string]$Classification) {
    switch ($Classification) {
        'MALICIOUS'  { 'MALICIOUS – phần mềm diệt virus đã phát hiện chính tệp này' }
        'SUSPICIOUS' { 'SUSPICIOUS – có dấu hiệu cần xem xét, chưa phải kết luận độc hại' }
        'CLEAN'      { 'CLEAN – không thấy dấu hiệu trong phạm vi đã kiểm tra (không bảo đảm tệp vô hại)' }
        default      { 'UNKNOWN – chưa kiểm tra được đầy đủ, không kết luận' }
    }
}

function Get-OfficeRescueNextSteps($Report) {
    $steps = New-Object 'Collections.Generic.List[string]'
    $codes = @($Report.Findings | ForEach-Object Code)
    # Suggestions follow problems (non-Info findings); Info inventory such as path length or
    # "no add-in data" shares codes with warnings and must not trigger advice by itself.
    $active = @($Report.Findings | Where-Object { $_.Level -ne 'Info' } | ForEach-Object Code)
    $has = { param([string]$Pattern) [bool](@($active | Where-Object { $_ -match $Pattern }).Count) }
    if ($Report.Classification -eq 'MALICIOUS') { $steps.Add('Không mở tệp. Dùng "Chẩn đoán báo virus" của TechMaster để xem chi tiết phát hiện, xử lý theo quy trình AV.') }
    if ($Report.Classification -eq 'SUSPICIOUS') { $steps.Add('Không bật Enable Content / macro khi chưa xác minh người gửi. Có thể quét riêng tệp bằng Microsoft Defender (thao tác thủ công).') }
    if (@($Report.Findings | Where-Object { $_.Area -eq 'Document' -and $_.Level -eq 'Structure' }).Count) { $steps.Add('Tệp có lỗi cấu trúc: giữ bản gốc, thử Word / Excel > Open and Repair trên một BẢN SAO. Sửa tự động thuộc Phase 2.') }
    if (& $has 'Encrypted') { $steps.Add('Tài liệu có mật khẩu: cần người dùng cung cấp mật khẩu và mở bằng Office để kiểm tra; tool không giải mã.') }
    if (& $has '^File\.Locked|^File\.InUse') { $steps.Add('Tệp đang được tiến trình khác giữ: đóng Word / Excel (kể cả tiến trình chạy ngầm) rồi kiểm tra lại.') }
    if (& $has '^File\.(NetworkPath|PathLength|ReadOnly|LowSpace|Offline|Cloud)') { $steps.Add('Sao chép tệp về ổ cục bộ có đủ dung lượng, đường dẫn ngắn rồi mở / lưu thử bản sao.') }
    if (& $has '^File\.(ReparsePoint|PathChanged|PathCheck)') { $steps.Add('Đường dẫn đi qua symlink / junction hoặc đã thay đổi trong lúc kiểm tra: dùng đường dẫn thật của tệp (không qua liên kết), bảo đảm không chương trình nào đang đổi thư mục chứa tệp, rồi kiểm tra lại.') }
    if (@($codes | Where-Object { $_ -eq 'File.Internet' }).Count) { $steps.Add('Tệp tải từ Internet: Office mở ở Protected View và chặn macro; đây là bình thường.') }
    $loaded = @($Report.Findings | Where-Object { $_.Code -in 'Office.AddIns', 'Office.StartupFiles' -and $_.Evidence }).Count
    if ((& $has '^Office\.(NotResponding|NormalTemplate)') -or $loaded) { $steps.Add('Thử mở Word / Excel ở Safe Mode (winword /safe, excel /safe) để loại trừ add-in / template khởi động.') }
    if ($Report.Classification -eq 'UNKNOWN' -and -not $steps.Count) { $steps.Add('Định dạng / trạng thái chưa được hỗ trợ: xác nhận ứng dụng tạo tệp, hoặc lưu lại dưới định dạng .docx / .xlsx trên máy nguồn.') }
    if (-not $steps.Count) { $steps.Add('Không thấy lỗi tài liệu: kiểm tra add-in, máy in mặc định, dung lượng ổ và bản cập nhật Office.') }
    return ,$steps.ToArray()
}

function Format-OfficeRescueReport($Report) {
    $lines = New-Object 'Collections.Generic.List[string]'
    $mark = @{ Info = '–'; Warning = '!'; Review = '!'; Structure = '✗'; Limit = '✗' }
    $lines.Add('OFFICE RESCUE – BÁO CÁO KIỂM TRA TÀI LIỆU (CHỈ ĐỌC)')
    $lines.Add('Thời điểm: ' + $Report.Time)
    $lines.Add('')
    $lines.Add('KẾT LUẬN: ' + (Get-OfficeRescueVerdictText $Report.Classification))
    $lines.Add('')
    $lines.Add('TỆP')
    $lines.Add('  Đường dẫn : ' + $Report.File.Path)
    $lines.Add('  Kích thước: ' + $(if ($null -ne $Report.File.Size) { '{0:N0} byte' -f $Report.File.Size } else { 'không có' }))
    $lines.Add('  Tạo / sửa : ' + $Report.File.Created + ' / ' + $Report.File.Modified)
    $lines.Add('  Thuộc tính: ' + $Report.File.Attributes)
    $lines.Add('  SHA-256   : ' + $(if ($Report.File.Sha256) { $Report.File.Sha256 } else { 'không tính được' }))
    $lines.Add('  Định dạng : ' + $Report.Format.Description + ' (phần mở rộng ' + $Report.File.Extension + ', vỏ ' + $Report.Format.Kind + ')')
    $lines.Add('')
    $lines.Add('ĐÃ KIỂM TRA')
    foreach ($check in $Report.Checks) { $lines.Add('  – ' + $check) }
    foreach ($area in @(@('Document', 'TÀI LIỆU'), @('File', 'TỆP / ĐƯỜNG DẪN / QUYỀN'), @('Office', 'MÔI TRƯỜNG OFFICE'), @('Antivirus', 'DIỆT VIRUS'))) {
        $items = @($Report.Findings | Where-Object Area -eq $area[0])
        $lines.Add('')
        $lines.Add($area[1])
        if (-not $items.Count) { $lines.Add('  – Không có ghi nhận.'); continue }
        foreach ($finding in $items) {
            $lines.Add(('  {0} [{1}] {2}' -f $mark[$finding.Level], $finding.Code, $finding.Message))
            if ($finding.Evidence) { $lines.Add('      ' + $finding.Evidence) }
        }
    }
    $lines.Add('')
    $lines.Add('GIỚI HẠN')
    foreach ($limitation in $Report.Limitations) { $lines.Add('  – ' + $limitation) }
    $lines.Add('')
    $lines.Add('GỢI Ý BƯỚC TIẾP')
    foreach ($step in $Report.NextSteps) { $lines.Add('  – ' + $step) }
    return ($lines -join "`r`n")
}
