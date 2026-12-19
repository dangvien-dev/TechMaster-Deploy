# Office Rescue Phase 1 tests. Windows PowerShell 5.1, no Office / Administrator required.
# All fixtures are synthetic (OOXML, CFB, Word FIB, BIFF8, MS-OVBA) and inert: no real malware.
# Covers parsing, classification, failure paths, source preservation and negative assertions.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'App/Wpf.Runtime.ps1')
. (Join-Path $PSScriptRoot 'Office-Rescue.Engine.ps1')
Add-Type -AssemblyName System.IO.Compression
$script:checks = 0
function Assert($Condition, [string]$Message) { if (-not $Condition) { throw "FAIL: $Message" }; $script:checks++ }
$utf8 = New-Object Text.UTF8Encoding($false)
$EndOfChain = [long]4294967294; $FreeSect = [long]4294967295; $FatSect = [long]4294967293
$temp = Join-Path ([IO.Path]::GetTempPath()) ('tm-office-rescue-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null

function Set-U16([byte[]]$Bytes, [long]$Offset, [long]$Value) { $x = [BitConverter]::GetBytes([uint16]$Value); [Array]::Copy($x, 0, $Bytes, $Offset, 2) }
function Set-U32([byte[]]$Bytes, [long]$Offset, [long]$Value) { $x = [BitConverter]::GetBytes([uint32]$Value); [Array]::Copy($x, 0, $Bytes, $Offset, 4) }
function Join-Bytes { $memory = New-Object IO.MemoryStream; foreach ($part in $args) { $b = [byte[]]$part; $memory.Write($b, 0, $b.Length) }; return ,$memory.ToArray() }
function Get-Ascii([string]$Text) { return ,([Text.Encoding]::GetEncoding(28591).GetBytes($Text)) }
function New-Filled([int]$Length, [int]$Value = 0) { $b = New-Object byte[] $Length; if ($Value) { for ($i = 0; $i -lt $Length; $i++) { $b[$i] = $Value } }; return ,$b }

# ---------- ZIP / OOXML builders ----------
function New-TestZip($Parts) {
    $memory = New-Object IO.MemoryStream
    $zip = New-Object IO.Compression.ZipArchive($memory, [IO.Compression.ZipArchiveMode]::Create, $true)
    try {
        foreach ($name in @($Parts.Keys)) {
            $data = $Parts[$name]; if ($data -is [string]) { $data = $utf8.GetBytes($data) }
            $stream = $zip.CreateEntry($name, [IO.Compression.CompressionLevel]::Optimal).Open()
            try { $stream.Write($data, 0, $data.Length) } finally { $stream.Dispose() }
        }
    } finally { $zip.Dispose() }
    return ,$memory.ToArray()
}
function New-Rels([string[]]$Items) {
    $body = foreach ($item in $Items) {
        $p = $item.Split('|')
        $mode = if ($p.Count -gt 3) { ' TargetMode="' + $p[3] + '"' } else { '' }
        '<Relationship Id="{0}" Type="{1}" Target="{2}"{3}/>' -f $p[0], $p[1], [Security.SecurityElement]::Escape($p[2]), $mode
    }
    return '<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">' + ($body -join '') + '</Relationships>'
}
$R = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships'
$WordMain = 'application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml'
$WordMacro = 'application/vnd.ms-word.document.macroEnabled.main+xml'
$ExcelMain = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml'
$ExcelMacro = 'application/vnd.ms-excel.sheet.macroEnabled.main+xml'
$DocumentXml = '<?xml version="1.0" encoding="UTF-8"?><w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body><w:p><w:r><w:t>BI-MAT-NOI-DUNG-123</w:t></w:r></w:p></w:body></w:document>'
function New-TestOoxml([string]$MainPart, [string]$MainType, $Parts, [hashtable]$Types = @{}, [string[]]$Remove = @()) {
    $overrides = '<Override PartName="/' + $MainPart + '" ContentType="' + $MainType + '"/>' + ((@($Types.Keys) | ForEach-Object { '<Override PartName="/' + $_ + '" ContentType="' + $Types[$_] + '"/>' }) -join '')
    $all = [ordered]@{}
    $all['[Content_Types].xml'] = '<?xml version="1.0" encoding="UTF-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Default Extension="bin" ContentType="application/vnd.ms-office.vbaProject"/>' + $overrides + '</Types>'
    $all['_rels/.rels'] = New-Rels @("rId1|$R/officeDocument|$MainPart")
    foreach ($key in @($Parts.Keys)) { $all[$key] = $Parts[$key] }
    foreach ($key in $Remove) { $all.Remove($key) }
    return ,(New-TestZip $all)
}
function New-TestDocx([string]$MainType = $WordMain, [string[]]$DocumentRels = @(), $Extra = $null, [hashtable]$Types = @{}, [string[]]$Remove = @(), [string]$Body = $DocumentXml) {
    $parts = [ordered]@{ 'word/document.xml' = $Body }
    if ($DocumentRels.Count) { $parts['word/_rels/document.xml.rels'] = New-Rels $DocumentRels }
    if ($Extra) { foreach ($key in @($Extra.Keys)) { $parts[$key] = $Extra[$key] } }
    return ,(New-TestOoxml 'word/document.xml' $MainType $parts $Types $Remove)
}
function New-TestXlsx([string]$MainType = $ExcelMain, [string]$Names = '', $Extra = $null, [string[]]$WorkbookRels = @(), [string]$Sheets = '<sheet name="Sheet1" sheetId="1" r:id="rId1"/>', [hashtable]$Types = @{}) {
    $workbook = '<?xml version="1.0" encoding="UTF-8"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="' + $R + '"><sheets>' + $Sheets + '</sheets>' + $Names + '</workbook>'
    $parts = [ordered]@{
        'xl/workbook.xml' = $workbook
        'xl/_rels/workbook.xml.rels' = (New-Rels (@("rId1|$R/worksheet|worksheets/sheet1.xml") + $WorkbookRels))
        'xl/worksheets/sheet1.xml' = '<?xml version="1.0" encoding="UTF-8"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData><row r="1"><c r="A1" t="inlineStr"><is><t>BI-MAT-NOI-DUNG-123</t></is></c></row></sheetData></worksheet>'
    }
    if ($Extra) { foreach ($key in @($Extra.Keys)) { $parts[$key] = $Extra[$key] } }
    $Types['xl/worksheets/sheet1.xml'] = 'application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml'
    return ,(New-TestOoxml 'xl/workbook.xml' $MainType $parts $Types)
}

# ---------- MS-OVBA builders ----------
function ConvertTo-TestVbaContainer([byte[]]$Data) {
    # Literal-only compressed chunk (valid MS-OVBA); fixtures stay below one chunk.
    if ($Data.Length -gt 3600) { throw 'Test VBA data too large for one chunk.' }
    $body = New-Object IO.MemoryStream
    for ($i = 0; $i -lt $Data.Length; $i += 8) { $body.WriteByte(0); $n = [Math]::Min(8, $Data.Length - $i); $body.Write($Data, $i, $n) }
    $bodyBytes = $body.ToArray()
    $header = 0xB000 -bor ($bodyBytes.Length + 2 - 3)
    return ,(Join-Bytes ([byte[]](1)) ([BitConverter]::GetBytes([uint16]$header)) $bodyBytes)
}
function New-VbaRecord([int]$Id, [byte[]]$Data) { return ,(Join-Bytes ([BitConverter]::GetBytes([uint16]$Id)) ([BitConverter]::GetBytes([uint32]$Data.Length)) $Data) }
function New-TestVbaProject($Modules, [string]$DirMode = '') {
    # DirMode builds malformed dir metadata: Empty, Truncated, Unterminated, CountMismatch, NoOffset.
    # $Modules: ordered name -> VBA source text. Returns the storage tree for New-TestCfb.
    $records = New-Object IO.MemoryStream
    $add = { param([byte[]]$b) $records.Write($b, 0, $b.Length) }
    & $add (New-VbaRecord 0x0001 ([BitConverter]::GetBytes([uint32]1)))
    & $add (New-VbaRecord 0x0002 ([BitConverter]::GetBytes([uint32]0x409)))
    & $add (New-VbaRecord 0x0003 ([BitConverter]::GetBytes([uint16]1252)))
    & $add (New-VbaRecord 0x0004 (Get-Ascii 'VBAProject'))
    & $add (New-VbaRecord 0x0005 (New-Filled 0)); & $add (New-VbaRecord 0x0040 (New-Filled 0))
    & $add (Join-Bytes ([BitConverter]::GetBytes([uint16]9)) ([BitConverter]::GetBytes([uint32]4)) ([BitConverter]::GetBytes([uint32]1)) ([BitConverter]::GetBytes([uint16]0)))
    $declared = $(if ($DirMode -eq 'Empty') { 0 } elseif ($DirMode -eq 'CountMismatch') { $Modules.Count + 1 } else { $Modules.Count })
    & $add (New-VbaRecord 0x000F ([BitConverter]::GetBytes([uint16]$declared)))
    $storage = [ordered]@{}
    $moduleNames = @($Modules.Keys); if ($DirMode -eq 'Empty') { $moduleNames = @() }
    foreach ($name in $moduleNames) {
        & $add (New-VbaRecord 0x0019 (Get-Ascii $name))
        & $add (New-VbaRecord 0x001A (Get-Ascii $name)); & $add (New-VbaRecord 0x0032 ([Text.Encoding]::Unicode.GetBytes($name)))
        if ($DirMode -ne 'NoOffset') { & $add (New-VbaRecord 0x0031 ([BitConverter]::GetBytes([uint32]16))) }
        & $add (New-VbaRecord 0x0021 (New-Filled 0))
        if ($DirMode -ne 'Unterminated') { & $add (New-VbaRecord 0x002B (New-Filled 0)) }
        $storage[$name] = Join-Bytes (New-Filled 16 0xCC) (ConvertTo-TestVbaContainer (Get-Ascii $Modules[$name]))
    }
    $dirBytes = $records.ToArray()
    if ($DirMode -eq 'Truncated') { $cut = New-Object byte[] ($dirBytes.Length - 3); [Array]::Copy($dirBytes, $cut, $cut.Length); $dirBytes = $cut }
    else { $dirBytes = Join-Bytes $dirBytes (New-VbaRecord 0x0010 (New-Filled 0)) }
    $storage['dir'] = ConvertTo-TestVbaContainer $dirBytes
    $storage['_VBA_PROJECT'] = [byte[]](0xCC, 0x61, 0xFF, 0xFF, 0, 0, 0)
    return [ordered]@{ 'VBA' = $storage; 'PROJECT' = (Get-Ascii ('ID="{00000000-0000-0000-0000-000000000000}"' + "`r`n" + 'Module=Module1')) }
}
$BenignVba = [ordered]@{ 'Module1' = "Attribute VB_Name = ""Module1""`r`nSub FormatTable()`r`n    MATKHAU = ""abc""`r`nEnd Sub`r`n" }
$WordAutoVba = [ordered]@{ 'ThisDocument' = "Attribute VB_Name = ""ThisDocument""`r`nPrivate Sub Document_Open()`r`n    MATKHAU = ""abc""`r`nEnd Sub`r`n" }
$ExcelAutoVba = [ordered]@{ 'ThisWorkbook' = "Attribute VB_Name = ""ThisWorkbook""`r`nPrivate Sub Workbook_Open()`r`nEnd Sub`r`n" }

# ---------- MS-CFB writer (v3, 512-byte sectors) ----------
function New-TestCfb($Tree) {
    $entries = New-Object 'Collections.Generic.List[object]'
    $entries.Add(@{ Name = 'Root Entry'; Type = 5; Data = $null; Left = $FreeSect; Right = $FreeSect; Child = $FreeSect; Start = $EndOfChain; Size = 0 })
    function Add-TestKids([int]$ParentIndex, $Node) {
        $ids = @()
        foreach ($name in @($Node.Keys)) {
            $value = $Node[$name]
            $isStream = $value -isnot [Collections.IDictionary]
            # Set Data by assignment: "$(...)" would enumerate a byte[] into object[].
            $entry = @{ Name = [string]$name; Type = 1; Data = $null; Left = $FreeSect; Right = $FreeSect; Child = $FreeSect; Start = $EndOfChain; Size = 0 }
            if ($isStream) { $entry.Type = 2; $entry.Data = [byte[]]$value }
            $entries.Add($entry)
            $id = $entries.Count - 1; $ids += $id
            if (-not $isStream) { Add-TestKids $id $value }
        }
        $sorted = @($ids | Sort-Object @{ Expression = { $entries[$_].Name.Length } }, @{ Expression = { $entries[$_].Name.ToUpperInvariant() } })
        if ($sorted.Count) { $entries[$ParentIndex].Child = $sorted[0]; for ($i = 0; $i -lt $sorted.Count - 1; $i++) { $entries[$sorted[$i]].Right = $sorted[$i + 1] } }
    }
    Add-TestKids 0 $Tree
    $mini = New-Object IO.MemoryStream; $miniFat = New-Object 'Collections.Generic.List[long]'; $regular = New-Object 'Collections.Generic.List[int]'
    for ($i = 1; $i -lt $entries.Count; $i++) {
        $e = $entries[$i]; if ($e.Type -ne 2) { continue }
        $e.Size = $e.Data.Length
        if ($e.Size -eq 0) { continue }
        if ($e.Size -lt 4096) {
            $first = [int]($mini.Length / 64); $n = [int][Math]::Ceiling($e.Size / 64.0)
            for ($k = 0; $k -lt $n; $k++) { $miniFat.Add($(if ($k -lt $n - 1) { $first + $k + 1 } else { $EndOfChain })) }
            $mini.Write($e.Data, 0, $e.Size); while ($mini.Length % 64) { $mini.WriteByte(0) }
            $e.Start = $first
        } else { $regular.Add($i) }
    }
    $miniBytes = $mini.ToArray()
    $dirSectors = [int][Math]::Ceiling($entries.Count * 128 / 512.0)
    $miniFatSectors = [int][Math]::Ceiling($miniFat.Count * 4 / 512.0)
    $miniSectors = [int][Math]::Ceiling($miniBytes.Length / 512.0)
    $body = $dirSectors + $miniFatSectors + $miniSectors
    foreach ($id in $regular) { $body += [int][Math]::Ceiling($entries[$id].Size / 512.0) }
    $fatSectors = 1; while ($fatSectors * 128 -lt $body + $fatSectors) { $fatSectors++ }
    $total = $fatSectors + $body
    $fat = New-Object long[] ($fatSectors * 128); for ($i = 0; $i -lt $fat.Length; $i++) { $fat[$i] = $FreeSect }
    for ($i = 0; $i -lt $fatSectors; $i++) { $fat[$i] = $FatSect }
    $next = $fatSectors
    $chain = { param([int]$Start, [int]$Count) for ($k = 0; $k -lt $Count; $k++) { $fat[$Start + $k] = $(if ($k -lt $Count - 1) { $Start + $k + 1 } else { $EndOfChain }) } }
    $dirStart = $next; & $chain $next $dirSectors; $next += $dirSectors
    $miniFatStart = if ($miniFatSectors) { $next } else { $EndOfChain }; if ($miniFatSectors) { & $chain $next $miniFatSectors; $next += $miniFatSectors }
    if ($miniSectors) { $entries[0].Start = $next; $entries[0].Size = $miniBytes.Length; & $chain $next $miniSectors; $miniStart = $next; $next += $miniSectors }
    foreach ($id in $regular) { $n = [int][Math]::Ceiling($entries[$id].Size / 512.0); $entries[$id].Start = $next; & $chain $next $n; $next += $n }
    $bytes = New-Object byte[] (512 * (1 + $total))
    [Array]::Copy([byte[]](0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1), 0, $bytes, 0, 8)
    Set-U16 $bytes 0x18 0x3E; Set-U16 $bytes 0x1A 3; Set-U16 $bytes 0x1C 0xFFFE; Set-U16 $bytes 0x1E 9; Set-U16 $bytes 0x20 6
    Set-U32 $bytes 0x2C $fatSectors; Set-U32 $bytes 0x30 $dirStart; Set-U32 $bytes 0x38 4096
    Set-U32 $bytes 0x3C $miniFatStart; Set-U32 $bytes 0x40 $miniFatSectors; Set-U32 $bytes 0x44 $EndOfChain; Set-U32 $bytes 0x48 0
    for ($i = 0; $i -lt 109; $i++) { Set-U32 $bytes (0x4C + 4 * $i) $(if ($i -lt $fatSectors) { $i } else { $FreeSect }) }
    for ($i = 0; $i -lt $fat.Length; $i++) { Set-U32 $bytes (512 + 4 * $i) $fat[$i] }
    for ($i = 0; $i -lt $entries.Count; $i++) {
        $e = $entries[$i]; $offset = ($dirStart + 1) * 512 + $i * 128
        $name = [Text.Encoding]::Unicode.GetBytes($e.Name); [Array]::Copy($name, 0, $bytes, $offset, $name.Length)
        Set-U16 $bytes ($offset + 64) ($name.Length + 2); $bytes[$offset + 66] = $e.Type; $bytes[$offset + 67] = 1
        Set-U32 $bytes ($offset + 68) $e.Left; Set-U32 $bytes ($offset + 72) $e.Right; Set-U32 $bytes ($offset + 76) $e.Child
        Set-U32 $bytes ($offset + 116) $e.Start; Set-U32 $bytes ($offset + 120) $e.Size
    }
    for ($i = ($dirStart + 1) * 512 + $entries.Count * 128; $i -lt ($dirStart + 1 + $dirSectors) * 512; $i += 128) { Set-U32 $bytes ($i + 68) $FreeSect; Set-U32 $bytes ($i + 72) $FreeSect; Set-U32 $bytes ($i + 76) $FreeSect }
    if ($miniFatSectors) {
        for ($i = 0; $i -lt $miniFatSectors * 128; $i++) { Set-U32 $bytes (($miniFatStart + 1) * 512 + 4 * $i) $(if ($i -lt $miniFat.Count) { $miniFat[$i] } else { $FreeSect }) }
    }
    if ($miniSectors) { [Array]::Copy($miniBytes, 0, $bytes, ($miniStart + 1) * 512, $miniBytes.Length) }
    foreach ($id in $regular) { [Array]::Copy($entries[$id].Data, 0, $bytes, ($entries[$id].Start + 1) * 512, $entries[$id].Size) }
    $index = @{}; for ($i = 0; $i -lt $entries.Count; $i++) { $index[$entries[$i].Name] = $i }
    return @{ Bytes = $bytes; DirStart = $dirStart; Index = $index; Entries = $entries }
}
function Get-DirOffset($Cfb, [string]$Name) { return ($Cfb.DirStart + 1) * 512 + $Cfb.Index[$Name] * 128 }

# ---------- MS-DOC / MS-XLS builders ----------
function New-TestDoc([int]$NFib = 0xC1, [switch]$Encrypted, [switch]$NoTable, [switch]$BadClx, $Macros = $null, [switch]$Objects, [switch]$EmptyMacros) {
    $fib = New-Filled 1024
    Set-U16 $fib 0 0xA5EC; Set-U16 $fib 2 $NFib
    Set-U16 $fib 0x0A ($(if ($Encrypted) { 0x0300 } else { 0x0200 }))
    Set-U16 $fib 32 14; Set-U16 $fib 62 22; Set-U16 $fib 152 0x5D
    $table = New-Filled 64
    $table[0] = 2; Set-U32 $table 1 16
    Set-U32 $fib 418 0; Set-U32 $fib 422 $(if ($BadClx) { 500 } else { 21 })
    Set-U32 $fib 402 21; Set-U32 $fib 406 10
    $tree = [ordered]@{ 'WordDocument' = $fib; '1Table' = $table; ([string][char]5 + 'SummaryInformation') = (New-Filled 48) }
    if ($NoTable) { $tree.Remove('1Table') }
    if ($Macros) { $tree['Macros'] = New-TestVbaProject $Macros }
    if ($EmptyMacros) { $tree['Macros'] = [ordered]@{ 'PROJECT' = (Get-Ascii 'x') } }
    if ($Objects) { $tree['ObjectPool'] = [ordered]@{ '_1234567890' = [ordered]@{ ([string][char]1 + 'Ole') = (New-Filled 20); ([string][char]3 + 'ObjInfo') = (New-Filled 6); ([string][char]1 + 'Ole10Native') = (New-Filled 40) } } }
    return New-TestCfb $tree
}
function New-BiffRecord([int]$Type, [byte[]]$Data) { return ,(Join-Bytes ([BitConverter]::GetBytes([uint16]$Type)) ([BitConverter]::GetBytes([uint16]$Data.Length)) $Data) }
function New-BiffBof([int]$Kind, [int]$Version = 0x0600) { $d = New-Filled 16; Set-U16 $d 0 $Version; Set-U16 $d 2 $Kind; return ,(New-BiffRecord 0x0809 $d) }
function New-BoundSheet([long]$Offset, [int]$Hidden, [int]$Kind, [string]$Name) { return ,(New-BiffRecord 0x0085 (Join-Bytes ([BitConverter]::GetBytes([uint32]$Offset)) ([byte[]]($Hidden, $Kind, $Name.Length, 0)) (Get-Ascii $Name))) }
function New-TestXls([switch]$MacroSheet, [switch]$VeryHidden, [switch]$AutoOpen, [switch]$External, [switch]$FilePass, [switch]$Truncate, [switch]$BadOffset, [switch]$Biff5, $Vba = $null, [switch]$Objects, [switch]$Filler) {
    $version = if ($Biff5) { 0x0500 } else { 0x0600 }
    $sheets = @(@{ Name = 'Sheet1'; Hidden = 0; Kind = 0; Bof = 0x0010 })
    if ($MacroSheet) { $sheets += @{ Name = 'Macro1'; Hidden = $(if ($VeryHidden) { 2 } else { 0 }); Kind = 1; Bof = 0x0040 } }
    $middle = New-Object IO.MemoryStream
    if ($FilePass) { $b = New-BiffRecord 0x002F (New-Filled 6); $middle.Write($b, 0, $b.Length) }
    $boundLength = 0; foreach ($sheet in $sheets) { $boundLength += 4 + 8 + $sheet.Name.Length }
    $tail = New-Object IO.MemoryStream
    if ($AutoOpen) { $lbl = New-Filled 16; Set-U16 $lbl 0 0x0020; $lbl[3] = 1; $lbl[15] = 1; $b = New-BiffRecord 0x0018 $lbl; $tail.Write($b, 0, $b.Length) }
    if ($External) { $b = New-BiffRecord 0x01AE (Join-Bytes ([BitConverter]::GetBytes([uint16]1)) ([BitConverter]::GetBytes([uint16]5)) ([byte[]](0)) (Get-Ascii 'Book1')); $tail.Write($b, 0, $b.Length) }
    if ($Filler) { $b = New-BiffRecord 0x00E1 (New-Filled 8000); $tail.Write($b, 0, $b.Length) }
    $eof = New-BiffRecord 0x000A (New-Filled 0)
    $bof = New-BiffBof 0x0005 $version
    $globalsLength = $bof.Length + $middle.Length + $boundLength + $tail.Length + $eof.Length
    $substreams = New-Object IO.MemoryStream; $offsets = @()
    foreach ($sheet in $sheets) {
        $offsets += $globalsLength + $substreams.Length
        $b = Join-Bytes (New-BiffBof $sheet.Bof $version) (New-BiffRecord 0x0200 (New-Filled 14)) $eof
        $substreams.Write($b, 0, $b.Length)
    }
    $bound = New-Object IO.MemoryStream
    for ($i = 0; $i -lt $sheets.Count; $i++) {
        $offset = $offsets[$i]; if ($BadOffset -and $i -eq 0) { $offset++ }
        $b = New-BoundSheet $offset $sheets[$i].Hidden $sheets[$i].Kind $sheets[$i].Name; $bound.Write($b, 0, $b.Length)
    }
    $stream = Join-Bytes $bof $middle.ToArray() $bound.ToArray() $tail.ToArray() $eof $substreams.ToArray()
    if ($Truncate) { $cut = New-Object byte[] ($stream.Length - 3); [Array]::Copy($stream, $cut, $cut.Length); $stream = $cut }
    $tree = [ordered]@{ $(if ($Biff5) { 'Book' } else { 'Workbook' }) = $stream; ([string][char]5 + 'SummaryInformation') = (New-Filled 48) }
    if ($Vba) { $tree['_VBA_PROJECT_CUR'] = New-TestVbaProject $Vba }
    if ($Objects) { $tree['MBD0001A2B3'] = [ordered]@{ ([string][char]1 + 'Ole') = (New-Filled 20) } }
    return New-TestCfb $tree
}

# ---------- Fixture runner with source-preservation check (OR1-AC02) ----------
$NoDetections = { @() }
function Get-SourceState([string]$Path) {
    $item = Get-Item -LiteralPath $Path -Force
    return ('{0}|{1}|{2}|{3}|{4}' -f (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash, $item.Length, $item.LastWriteTimeUtc.Ticks, $item.CreationTimeUtc.Ticks, $item.Attributes)
}
function New-Fixture([string]$Name, [byte[]]$Bytes) { $path = Join-Path $temp $Name; [IO.File]::WriteAllBytes($path, $Bytes); return $path }
function Invoke-Fixture([string]$Name, [byte[]]$Bytes, [scriptblock]$Antivirus = $NoDetections, [switch]$WithEnvironment) {
    $path = New-Fixture $Name $Bytes
    $before = Get-SourceState $path
    $report = Invoke-OfficeRescueDiagnosis -Path $path -AntivirusReader $Antivirus -SkipEnvironment:(-not $WithEnvironment)
    Assert ((Get-SourceState $path) -eq $before) "$Name source bytes and metadata unchanged by diagnosis"
    Assert ($report.File.Sha256 -eq (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash) "$Name report carries the file SHA-256"
    return $report
}
function Test-Finding($Report, [string]$Code, [string]$Level = '') { return [bool](@($Report.Findings | Where-Object { $_.Code -eq $Code -and (-not $Level -or $_.Level -eq $Level) }).Count) }
function Get-FindingText($Report) { return ((@($Report.Findings | ForEach-Object { $_.Code + ' ' + $_.Message + ' ' + $_.Evidence })) -join "`n") }

$processName = @('WINWORD', 'EXCEL')
$officeBefore = @(Get-Process -Name $processName -ErrorAction Ignore).Count
$childrenBefore = @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$PID" -ErrorAction Ignore | ForEach-Object ProcessId)
# Temp-folder check is attributed to this process: TEMP / TMP point at a private folder for the
# whole run (runspaces inherit it), so files written by other programs on a busy machine are not
# counted while anything this code writes through the temp path is.
$savedTemp = $env:TEMP; $savedTmp = $env:TMP
$processTemp = Join-Path ([IO.Path]::GetTempPath()) ('tm-office-rescue-proc-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $processTemp | Out-Null
$env:TEMP = $processTemp; $env:TMP = $processTemp
$exclusionsBefore = $null; try { $exclusionsBefore = ((Get-MpPreference -ErrorAction Stop).ExclusionPath -join '|') } catch { }

try {
    # ---- MS-OVBA decompression unit vectors ----
    $vector = [byte[]](0x01, 0x05, 0xB0, 0x08, 0x61, 0x62, 0x63, 0x03, 0x20)
    Assert ([Text.Encoding]::ASCII.GetString((Expand-OfficeRescueVbaContainer $vector 0 $null)) -eq 'abcabcabc') 'MS-OVBA copy token expands correctly'
    $plain = Get-Ascii ('Sub X()' + "`r`n" + ('A' * 700))
    Assert ([Text.Encoding]::ASCII.GetString((Expand-OfficeRescueVbaContainer (ConvertTo-TestVbaContainer $plain) 0 $null)) -eq [Text.Encoding]::ASCII.GetString($plain)) 'MS-OVBA literal chunk round-trips'
    $failed = $null; try { [void](Expand-OfficeRescueVbaContainer ([byte[]](0x01, 0x02, 0xB0, 0x01, 0x00, 0x00)) 0 $null) } catch { $failed = Get-OfficeRescueParseError $_ }
    Assert ($failed -and $failed.Code -eq 'VbaCompression') 'Copy token pointing before the chunk is rejected'
    $failed = $null; try { [void](Expand-OfficeRescueVbaContainer ([byte[]](0x02, 0x00)) 0 $null) } catch { $failed = Get-OfficeRescueParseError $_ }
    Assert ($failed -and $failed.Code -eq 'VbaCompression') 'Missing VBA compression signature is rejected'

    # ---- Classification contract (OR1-AC07, Section 3) ----
    $complete = @{ Supported = $true; Complete = $true }
    $info = New-OfficeRescueFinding Document Info 'Vba.Present' 'x'
    $review = New-OfficeRescueFinding Document Review 'Vba.AutoRun' 'x'
    $structure = New-OfficeRescueFinding Document Structure 'Ooxml.Zip' 'x'
    $av = [pscustomobject]@{ Matches = @([pscustomobject]@{ Threat = 'T' }) }
    Assert ((Get-OfficeRescueClassification @($info) $complete $null) -eq 'CLEAN') 'Macro presence alone is CLEAN-scope, never MALICIOUS / SUSPICIOUS'
    Assert ((Get-OfficeRescueClassification @($info, $review) $complete $null) -eq 'SUSPICIOUS') 'A named static indicator yields SUSPICIOUS'
    Assert ((Get-OfficeRescueClassification @($info, $review) $complete ([pscustomobject]@{ Matches = @() })) -eq 'SUSPICIOUS') 'Without AV match static indicators never yield MALICIOUS'
    Assert ((Get-OfficeRescueClassification @($info) $complete $av) -eq 'MALICIOUS') 'Only a matching AV detection yields MALICIOUS'
    Assert ((Get-OfficeRescueClassification @($info) @{ Supported = $true; Complete = $false } $null) -eq 'UNKNOWN') 'Incomplete checks yield UNKNOWN'
    Assert ((Get-OfficeRescueClassification @($structure) $complete $null) -eq 'UNKNOWN') 'A structural defect prevents CLEAN'
    Assert ((Get-OfficeRescueClassification @() @{ Supported = $false; Complete = $false } $null) -eq 'UNKNOWN') 'Unsupported input is UNKNOWN, not CLEAN'
    Assert ((Get-OfficeRescueVerdictText 'CLEAN') -match 'không bảo đảm') 'CLEAN wording states it is not a guarantee'
    $quiet = [pscustomobject]@{ Classification = 'CLEAN'; Findings = @(
        (New-OfficeRescueFinding File Info 'File.PathLength' 'x'), (New-OfficeRescueFinding File Info 'File.Volume' 'x'),
        (New-OfficeRescueFinding Office Info 'Office.AddIns' 'không có dữ liệu'), (New-OfficeRescueFinding Office Info 'Office.Install' 'x')) }
    $steps = (Get-OfficeRescueNextSteps $quiet) -join "`n"
    Assert ($steps -notmatch 'Sao chép tệp' -and $steps -notmatch 'Safe Mode') 'Info-only path / add-in inventory triggers no copy or Safe Mode advice'
    $noisy = [pscustomobject]@{ Classification = 'CLEAN'; Findings = @(
        (New-OfficeRescueFinding File Warning 'File.PathLength' 'x'), (New-OfficeRescueFinding Office Info 'Office.AddIns' 'x' 'Word: Foo (LoadBehavior 3)')) }
    $steps = (Get-OfficeRescueNextSteps $noisy) -join "`n"
    Assert ($steps -match 'Sao chép tệp' -and $steps -match 'Safe Mode') 'Path warning and loaded add-ins do trigger their advice'

    # ---- OOXML supported formats (OR1-AC03, AC05) ----
    $report = Invoke-Fixture 'valid.docx' (New-TestDocx)
    Assert ($report.Classification -eq 'CLEAN' -and $report.Format.Detected -eq 'docx' -and $report.Coverage.Complete) 'Valid DOCX is parsed completely and CLEAN'
    $text = Format-OfficeRescueReport $report
    Assert ($text -match 'SHA-256' -and $text -match $report.File.Sha256 -and $text -match 'Word \(\.docx\)' -and $text -match 'GIỚI HẠN' -and $text -match 'GỢI Ý') 'Report has identity, actual format, limitations and next steps (OR1-AC15)'
    Assert ($text -notmatch 'BI-MAT-NOI-DUNG-123') 'Report does not leak document text'
    $report = Invoke-Fixture 'valid.xlsx' (New-TestXlsx)
    Assert ($report.Classification -eq 'CLEAN' -and $report.Format.Detected -eq 'xlsx') 'Valid XLSX is parsed and CLEAN'
    $vbaBin = (New-TestCfb (New-TestVbaProject $BenignVba)).Bytes
    $docmRels = @("rId9|http://schemas.microsoft.com/office/2006/relationships/vbaProject|vbaProject.bin")
    $report = Invoke-Fixture 'benign.docm' (New-TestDocx $WordMacro $docmRels ([ordered]@{ 'word/vbaProject.bin' = $vbaBin }))
    Assert ($report.Format.Detected -eq 'docm' -and (Test-Finding $report 'Vba.Present' 'Info') -and -not (Test-Finding $report 'Vba.AutoRun')) 'DOCM VBA project is inventoried with its modules'
    Assert ($report.Classification -eq 'CLEAN') 'Benign macro-enabled DOCM is not SUSPICIOUS / MALICIOUS'
    Assert ((Get-FindingText $report) -match 'Module1' -and (Format-OfficeRescueReport $report) -notmatch 'MATKHAU') 'Module names reported, macro source never'
    $report = Invoke-Fixture 'auto.docm' (New-TestDocx $WordMacro $docmRels ([ordered]@{ 'word/vbaProject.bin' = (New-TestCfb (New-TestVbaProject $WordAutoVba)).Bytes }))
    Assert ((Test-Finding $report 'Vba.AutoRun' 'Review') -and (Get-FindingText $report) -match 'Document_Open' -and $report.Classification -eq 'SUSPICIOUS') 'DOCM Document_Open entry point is SUSPICIOUS, not MALICIOUS'
    Assert ((Format-OfficeRescueReport $report) -notmatch 'MATKHAU') 'Auto-run report does not leak macro source'
    $xlsmRels = @("rId9|http://schemas.microsoft.com/office/2006/relationships/vbaProject|vbaProject.bin")
    $report = Invoke-Fixture 'auto.xlsm' (New-TestXlsx $ExcelMacro '' ([ordered]@{ 'xl/vbaProject.bin' = (New-TestCfb (New-TestVbaProject $ExcelAutoVba)).Bytes }) $xlsmRels)
    Assert ($report.Format.Detected -eq 'xlsm' -and (Get-FindingText $report) -match 'Workbook_Open' -and $report.Classification -eq 'SUSPICIOUS') 'XLSM Workbook_Open entry point is SUSPICIOUS'
    $report = Invoke-Fixture 'autoname.xlsm' (New-TestXlsx $ExcelMacro '<definedNames><definedName name="_xlnm.Auto_Open">Sheet1!$A$1</definedName></definedNames>')
    Assert ((Test-Finding $report 'Xls.AutoOpenName' 'Review') -and $report.Classification -eq 'SUSPICIOUS') 'XLSM Auto_Open defined name is a named indicator'
    $macroSheetType = @{ 'xl/macrosheets/sheet2.xml' = 'application/vnd.ms-excel.macrosheet+xml' }
    $macroSheet = [ordered]@{ 'xl/macrosheets/sheet2.xml' = '<?xml version="1.0"?><xm:macrosheet xmlns:xm="http://schemas.microsoft.com/office/excel/2006/main"/>' }
    $report = Invoke-Fixture 'macrosheet.xlsm' (New-TestXlsx $ExcelMacro '' $macroSheet @("rId2|http://schemas.microsoft.com/office/2006/relationships/xlMacrosheet|macrosheets/sheet2.xml") '<sheet name="Sheet1" sheetId="1" r:id="rId1"/><sheet name="M" sheetId="2" r:id="rId2"/>' $macroSheetType)
    Assert ((Test-Finding $report 'Xls.MacroSheet' 'Info') -and $report.Classification -eq 'CLEAN') 'Visible XLM macro sheet alone is informational'
    $report = Invoke-Fixture 'hidden-macrosheet.xlsm' (New-TestXlsx $ExcelMacro '' $macroSheet @("rId2|http://schemas.microsoft.com/office/2006/relationships/xlMacrosheet|macrosheets/sheet2.xml") '<sheet name="Sheet1" sheetId="1" r:id="rId1"/><sheet name="M" sheetId="2" state="veryHidden" r:id="rId2"/>' @{ 'xl/macrosheets/sheet2.xml' = 'application/vnd.ms-excel.macrosheet+xml' })
    Assert ((Test-Finding $report 'Xls.HiddenMacroSheet' 'Review') -and $report.Classification -eq 'SUSPICIOUS') 'Very hidden XLM macro sheet is SUSPICIOUS'
    $report = Invoke-Fixture 'link.docx' (New-TestDocx $WordMain @("rId5|$R/hyperlink|https://example.com/private/path?token=SECRET|External"))
    Assert ((Test-Finding $report 'Ooxml.Hyperlink' 'Info') -and $report.Classification -eq 'CLEAN') 'Normal external hyperlink is informational'
    Assert ((Get-FindingText $report) -match 'example\.com' -and (Format-OfficeRescueReport $report) -notmatch 'SECRET|private') 'External target shows host only, not path / query'
    $settings = [ordered]@{ 'word/settings.xml' = '<?xml version="1.0"?><w:settings xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"/>'; 'word/_rels/settings.xml.rels' = (New-Rels @("rId1|$R/attachedTemplate|https://example.invalid/t.dotm|External")) }
    $report = Invoke-Fixture 'template.docx' (New-TestDocx $WordMain @("rId3|$R/settings|settings.xml") $settings @{ 'word/settings.xml' = 'application/vnd.openxmlformats-officedocument.wordprocessingml.settings+xml' })
    Assert ((Test-Finding $report 'Ooxml.External.attachedTemplate' 'Review') -and $report.Classification -eq 'SUSPICIOUS') 'Remote attached template is SUSPICIOUS'
    $report = Invoke-Fixture 'remote-ole.docx' (New-TestDocx $WordMain @("rId6|$R/oleObject|\\server\share\o.bin|External"))
    Assert ((Test-Finding $report 'Ooxml.External.oleObject' 'Review') -and (Format-OfficeRescueReport $report) -notmatch 'o\.bin') 'Remote OLE object is SUSPICIOUS with redacted UNC target'
    $report = Invoke-Fixture 'ole.docx' (New-TestDocx $WordMain @("rId7|$R/oleObject|embeddings/oleObject1.bin") ([ordered]@{ 'word/embeddings/oleObject1.bin' = (New-Filled 64) }))
    Assert ((Test-Finding $report 'Ole.Embedded' 'Info') -and $report.Classification -eq 'CLEAN') 'Embedded OLE object is inventoried, informational'
    $report = Invoke-Fixture 'activex.docx' (New-TestDocx $WordMain @("rId8|$R/control|activeX/activeX1.xml") ([ordered]@{ 'word/activeX/activeX1.xml' = '<?xml version="1.0"?><ax:ocx xmlns:ax="http://schemas.microsoft.com/office/2006/activeX"/>'; 'word/activeX/activeX1.bin' = (New-Filled 32) }))
    Assert ((Test-Finding $report 'Ooxml.ActiveX' 'Info') -and $report.Classification -eq 'CLEAN') 'ActiveX control parts are inventoried'
    $report = Invoke-Fixture 'vba-in.docx' (New-TestDocx $WordMain $docmRels ([ordered]@{ 'word/vbaProject.bin' = $vbaBin }))
    Assert ((Test-Finding $report 'Ooxml.MacroInMacroFreeFormat' 'Review')) 'VBA inside a macro-free DOCX is a named indicator'

    # ---- OOXML structural failures (OR1-AC04, AC06) ----
    $valid = New-TestDocx
    $half = New-Object byte[] ([int]($valid.Length / 2)); [Array]::Copy($valid, $half, $half.Length)
    $report = Invoke-Fixture 'truncated.docx' $half
    Assert ($report.Classification -eq 'UNKNOWN' -and @($report.Findings | Where-Object { $_.Area -eq 'Document' -and $_.Level -eq 'Structure' }).Count) 'Malformed ZIP is a structural finding and UNKNOWN'
    $report = Invoke-Fixture 'no-types.docx' (New-TestDocx -Remove @('[Content_Types].xml'))
    Assert ((Test-Finding $report 'Ooxml.ContentTypes' 'Structure') -and $report.Classification -eq 'UNKNOWN') 'Missing [Content_Types].xml is reported'
    $report = Invoke-Fixture 'no-main.docx' (New-TestDocx -Remove @('word/document.xml'))
    Assert ((Test-Finding $report 'Ooxml.BrokenRelationship' 'Structure') -and $report.Classification -eq 'UNKNOWN') 'Missing main part / broken relationship is reported'
    $report = Invoke-Fixture 'bad-rel.docx' (New-TestDocx $WordMain @("rId4|$R/image|media/missing.png"))
    Assert ((Test-Finding $report 'Ooxml.BrokenRelationship' 'Structure')) 'Internal relationship to a missing part is reported'
    $report = Invoke-Fixture 'bad-xml.docx' (New-TestDocx -Body '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>')
    Assert ((Test-Finding $report 'Ooxml.MalformedXml' 'Structure') -and $report.Classification -eq 'UNKNOWN') 'Malformed XML is reported, not a crash'
    $report = Invoke-Fixture 'xxe.docx' (New-TestDocx -Body '<?xml version="1.0"?><!DOCTYPE d [<!ENTITY e SYSTEM "http://127.0.0.1:9/x">]><w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">&e;</w:document>')
    Assert ((Test-Finding $report 'Ooxml.MalformedXml' 'Structure') -and $report.Classification -eq 'UNKNOWN') 'DTD / external entity is refused (no resolution)'
    Assert ((Get-OfficeRescueXmlSettings).DtdProcessing -eq [Xml.DtdProcessing]::Prohibit -and (Get-OfficeRescueXmlSettings).MaxCharactersFromEntities -le 1024) 'XML reader prohibits DTDs and bounds entities'
    $bomb = '<?xml version="1.0"?><a>' + (' ' * 6MB) + '</a>'
    $report = Invoke-Fixture 'bomb.docx' (New-TestDocx -Extra ([ordered]@{ 'word/bomb.xml' = $bomb }))
    Assert ((Test-Finding $report 'Ooxml.LimitExceeded' 'Limit') -and $report.Classification -eq 'UNKNOWN') 'High-compression part stops at the ratio limit'
    $saved = $script:OfficeRescueLimits.MaxZipEntries; $script:OfficeRescueLimits.MaxZipEntries = 2
    try { $report = Invoke-Fixture 'many.docx' (New-TestDocx) } finally { $script:OfficeRescueLimits.MaxZipEntries = $saved }
    Assert ((Test-Finding $report 'Ooxml.LimitExceeded' 'Limit') -and $report.Classification -eq 'UNKNOWN') 'ZIP entry-count limit returns UNKNOWN'
    $report = Invoke-Fixture 'traversal.docx' (New-TestDocx -Extra ([ordered]@{ '../evil.xml' = '<a/>' }))
    Assert ((Test-Finding $report 'Ooxml.PartName' 'Structure') -and -not (Test-Path -LiteralPath (Join-Path (Split-Path -Parent $temp) 'evil.xml'))) 'Path-traversal part name is reported and nothing is extracted'
    $report = Invoke-Fixture 'template.dotx' (New-TestDocx 'application/vnd.openxmlformats-officedocument.wordprocessingml.template.main+xml')
    Assert ((Test-Finding $report 'Ooxml.Unsupported' 'Limit') -and $report.Classification -eq 'UNKNOWN') 'Template variants outside Phase 1 scope are UNKNOWN'
    $report = Invoke-Fixture 'binary.xlsb' (New-TestOoxml 'xl/workbook.bin' 'application/vnd.ms-excel.sheet.binary.macroEnabled.main' ([ordered]@{ 'xl/workbook.bin' = (New-Filled 16) }))
    Assert ($report.Format.Detected -eq 'xlsb' -and $report.Classification -eq 'UNKNOWN') 'XLSB is identified and UNKNOWN'
    $report = Invoke-Fixture 'slides.docx' (New-TestOoxml 'ppt/presentation.xml' 'application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml' ([ordered]@{ 'ppt/presentation.xml' = '<p/>' }))
    Assert ((Test-Finding $report 'Ooxml.Unsupported' 'Limit') -and $report.Classification -eq 'UNKNOWN') 'Non Word / Excel package is UNKNOWN (actual format, not extension)'
    $encrypted = (New-TestCfb ([ordered]@{ 'EncryptionInfo' = (New-Filled 200); 'EncryptedPackage' = (New-Filled 5000) })).Bytes
    $report = Invoke-Fixture 'locked.docx' $encrypted
    Assert ((Test-Finding $report 'Ooxml.Encrypted' 'Limit') -and $report.Classification -eq 'UNKNOWN') 'Password-protected OOXML is UNKNOWN, never CLEAN (OR1-AC14)'

    # ---- Legacy Word .doc (OR1-AC10, AC11, AC13) ----
    $report = Invoke-Fixture 'valid.doc' (New-TestDoc).Bytes
    Assert ($report.Format.Detected -eq 'doc' -and $report.Classification -eq 'CLEAN' -and (Test-Finding $report 'Doc.Structure') -and (Test-Finding $report 'Cfb.Container')) 'Valid .doc: CFB and FIB / table / CLX / DOP verified, CLEAN'
    $report = Invoke-Fixture 'renamed.xls' (New-TestDoc).Bytes
    Assert ($report.Format.Detected -eq 'doc' -and (Test-Finding $report 'Format.ExtensionMismatch')) 'Legacy format is identified by structure, not extension'
    $report = Invoke-Fixture 'macro.doc' (New-TestDoc -Macros $BenignVba).Bytes
    Assert ((Test-Finding $report 'Vba.Present' 'Info') -and $report.Classification -eq 'CLEAN') 'Benign Macros / VBA storage in .doc is informational'
    $report = Invoke-Fixture 'auto.doc' (New-TestDoc -Macros $WordAutoVba).Bytes
    Assert ((Test-Finding $report 'Vba.AutoRun' 'Review') -and $report.Classification -eq 'SUSPICIOUS') '.doc Document_Open is SUSPICIOUS, not MALICIOUS'
    $report = Invoke-Fixture 'objects.doc' (New-TestDoc -Objects).Bytes
    Assert ((Test-Finding $report 'Ole.Embedded' 'Info') -and (Get-FindingText $report) -match 'Ole10Native' -and $report.Classification -eq 'CLEAN') 'ObjectPool objects are enumerated without activation'
    $report = Invoke-Fixture 'encrypted.doc' (New-TestDoc -Encrypted).Bytes
    Assert ((Test-Finding $report 'Doc.Encrypted' 'Limit') -and $report.Classification -eq 'UNKNOWN') 'Encrypted .doc is UNKNOWN'
    $report = Invoke-Fixture 'word95.doc' (New-TestDoc -NFib 0x65).Bytes
    Assert ((Test-Finding $report 'Doc.Version' 'Limit') -and $report.Classification -eq 'UNKNOWN' -and (Test-Finding $report 'Cfb.Container')) 'Unsupported Word binary revision: only CFB validated, UNKNOWN'
    $report = Invoke-Fixture 'no-table.doc' (New-TestDoc -NoTable).Bytes
    Assert ((Test-Finding $report 'Doc.DocTable' 'Structure') -and $report.Classification -eq 'UNKNOWN') 'Missing table stream is reported'
    $report = Invoke-Fixture 'bad-clx.doc' (New-TestDoc -BadClx).Bytes
    Assert ((Test-Finding $report 'Doc.DocClx' 'Structure') -and $report.Classification -eq 'UNKNOWN') 'CLX out of bounds is reported'
    $report = Invoke-Fixture 'macros-novba.doc' (New-TestDoc -EmptyMacros).Bytes
    Assert ((Test-Finding $report 'Doc.MacrosStorage' 'Structure') -and $report.Classification -eq 'UNKNOWN') 'Macros storage without VBA is reported'
    $report = Invoke-Fixture 'other.doc' (New-TestCfb ([ordered]@{ 'Contents' = (New-Filled 100) })).Bytes
    Assert ((Test-Finding $report 'Cfb.Unsupported' 'Limit') -and $report.Classification -eq 'UNKNOWN') 'CFB envelope alone is never CLEAN'

    # ---- Legacy Excel .xls (OR1-AC10, AC12, AC13) ----
    $xls = New-TestXls -Filler
    Assert ($xls.Entries[$xls.Index['Workbook']].Size -ge 4096) 'Fixture covers regular-sector streams'
    $report = Invoke-Fixture 'valid.xls' $xls.Bytes
    Assert ($report.Format.Detected -eq 'xls' -and $report.Classification -eq 'CLEAN' -and (Test-Finding $report 'Xls.Structure')) 'Valid BIFF8 workbook verified and CLEAN'
    $report = Invoke-Fixture 'external.xls' (New-TestXls -External).Bytes
    Assert ((Test-Finding $report 'Xls.ExternalWorkbook' 'Info') -and $report.Classification -eq 'CLEAN') 'SupBook external reference is informational'
    $report = Invoke-Fixture 'macrosheet.xls' (New-TestXls -MacroSheet).Bytes
    Assert ((Test-Finding $report 'Xls.MacroSheet' 'Info') -and $report.Classification -eq 'CLEAN') 'Visible XLM macro sheet in .xls is informational'
    $report = Invoke-Fixture 'hidden.xls' (New-TestXls -MacroSheet -VeryHidden -AutoOpen).Bytes
    Assert ((Test-Finding $report 'Xls.HiddenMacroSheet' 'Review') -and (Test-Finding $report 'Xls.AutoOpenName' 'Review') -and $report.Classification -eq 'SUSPICIOUS') 'Very hidden macro sheet + Auto_Open is SUSPICIOUS, not MALICIOUS'
    $report = Invoke-Fixture 'vba.xls' (New-TestXls -Vba $BenignVba -Objects).Bytes
    Assert ((Test-Finding $report 'Vba.Present' 'Info') -and (Test-Finding $report 'Ole.Embedded') -and $report.Classification -eq 'CLEAN') '_VBA_PROJECT_CUR and MBD objects are inventoried'
    $report = Invoke-Fixture 'auto.xls' (New-TestXls -Vba $ExcelAutoVba).Bytes
    Assert ((Test-Finding $report 'Vba.AutoRun' 'Review') -and $report.Classification -eq 'SUSPICIOUS') '.xls Workbook_Open is SUSPICIOUS'
    $report = Invoke-Fixture 'filepass.xls' (New-TestXls -FilePass).Bytes
    Assert ((Test-Finding $report 'Xls.Encrypted' 'Limit') -and $report.Classification -eq 'UNKNOWN') 'FilePass workbook is UNKNOWN'
    $report = Invoke-Fixture 'truncated.xls' (New-TestXls -Truncate).Bytes
    Assert ((Test-Finding $report 'Xls.BiffRecord' 'Structure') -and $report.Classification -eq 'UNKNOWN') 'Truncated BIFF record is reported'
    $report = Invoke-Fixture 'badoffset.xls' (New-TestXls -BadOffset).Bytes
    Assert ((Test-Finding $report 'Xls.BiffBoundSheet' 'Structure') -and $report.Classification -eq 'UNKNOWN') 'BoundSheet offset not at a BOF is reported'
    $report = Invoke-Fixture 'biff5.xls' (New-TestXls -Biff5).Bytes
    Assert ((Test-Finding $report 'Xls.Version' 'Limit') -and $report.Classification -eq 'UNKNOWN') 'BIFF5 Book stream is recognised but UNKNOWN'

    # ---- CFB container failures (OR1-AC10) ----
    $cfbCases = [ordered]@{}
    $b = (New-TestXls -Filler).Bytes.Clone(); Set-U16 $b 0x1E 10; $cfbCases['header.xls'] = @($b, 'Cfb.CfbHeader')
    $x = New-TestXls -Filler; $b = $x.Bytes.Clone(); $start = $x.Entries[$x.Index['Workbook']].Start; $n = [int][Math]::Ceiling($x.Entries[$x.Index['Workbook']].Size / 512.0)
    Set-U32 $b (512 + 4 * ($start + $n - 1)) $start; $cfbCases['fat-cycle.xls'] = @($b, 'Cfb.CfbCycle')
    $x = New-TestXls -Filler; $b = $x.Bytes.Clone(); Set-U32 $b ((Get-DirOffset $x 'Workbook') + 72) $x.Index['Workbook']; $cfbCases['dir-cycle.xls'] = @($b, 'Cfb.CfbCycle')
    $x = New-TestXls -Filler; $b = $x.Bytes.Clone(); Set-U32 $b ((Get-DirOffset $x 'Root Entry') + 76) 999; $cfbCases['dir-range.xls'] = @($b, 'Cfb.CfbDirectory')
    $x = New-TestXls -Filler; $b = $x.Bytes.Clone(); Set-U32 $b ((Get-DirOffset $x 'Workbook') + 120) ($x.Entries[$x.Index['Workbook']].Size + 2048); $cfbCases['short-chain.xls'] = @($b, 'Cfb.CfbStream')
    $x = New-TestXls -Filler; $b = New-Object byte[] 3000; [Array]::Copy($x.Bytes, $b, 3000); $cfbCases['cut.xls'] = @($b, 'Cfb.')
    $x = New-TestCfb ([ordered]@{ 'Workbook' = (New-TestXls -Filler).Entries[1].Data; 'Filler' = (New-Filled 5000) }); $b = $x.Bytes.Clone()
    Set-U32 $b ((Get-DirOffset $x 'Filler') + 116) $x.Entries[$x.Index['Workbook']].Start; $cfbCases['overlap.xls'] = @($b, 'Cfb.CfbOverlap')
    $x = New-TestXls -Filler; $b = $x.Bytes.Clone(); Set-U32 $b ((Get-DirOffset $x 'Workbook') + 72) $FreeSect; $cfbCases['orphan.xls'] = @($b, 'Cfb.CfbOrphan')
    foreach ($name in @($cfbCases.Keys)) {
        $report = Invoke-Fixture $name ([byte[]]$cfbCases[$name][0])
        $codes = (@($report.Findings | ForEach-Object Code)) -join ','
        Assert ($report.Classification -eq 'UNKNOWN' -and $codes.Contains($cfbCases[$name][1])) "$name fails safely with $($cfbCases[$name][1]) ($codes)"
    }
    # ---- R1 P2: incomplete VBA dir metadata is never treated as inspected ----
    foreach ($mode in 'Empty', 'Truncated', 'Unterminated', 'CountMismatch', 'NoOffset') {
        $bin = (New-TestCfb (New-TestVbaProject $WordAutoVba $mode)).Bytes
        $report = Invoke-Fixture ("vbadir-$mode.docm") (New-TestDocx $WordMacro $docmRels ([ordered]@{ 'word/vbaProject.bin' = $bin }))
        Assert ((Test-Finding $report 'Vba.VbaDir' 'Structure') -and $report.Classification -eq 'UNKNOWN' -and -not (Test-Finding $report 'Vba.AutoRun')) "VBA dir '$mode' forces UNKNOWN, never CLEAN"
    }
    $report = Invoke-Fixture 'vbadir-bad.doc' (New-TestCfb ([ordered]@{ 'WordDocument' = (New-TestDoc).Entries[1].Data; '1Table' = (New-TestDoc).Entries[2].Data; 'Macros' = (New-TestVbaProject $BenignVba 'Unterminated') })).Bytes
    Assert ((Test-Finding $report 'Vba.VbaDir' 'Structure') -and $report.Classification -eq 'UNKNOWN') 'Unterminated module in .doc Macros forces UNKNOWN'
    $saved = $script:OfficeRescueLimits.MaxDirectoryEntries; $script:OfficeRescueLimits.MaxDirectoryEntries = 2
    try { $report = Invoke-Fixture 'dir-limit.doc' (New-TestDoc).Bytes } finally { $script:OfficeRescueLimits.MaxDirectoryEntries = $saved }
    Assert ((Test-Finding $report 'Cfb.LimitExceeded' 'Limit') -and $report.Classification -eq 'UNKNOWN') 'Directory entry limit returns UNKNOWN / LimitExceeded'

    # ---- Unsupported / inaccessible / over-limit (OR1-AC14) ----
    $report = Invoke-Fixture 'rtf.doc' (Get-Ascii '{\rtf1\ansi Hello}')
    Assert ((Test-Finding $report 'Format.Rtf' 'Limit') -and $report.Classification -eq 'UNKNOWN') 'RTF renamed as .doc is identified and UNKNOWN'
    $report = Invoke-Fixture 'empty.xlsx' (New-Filled 0)
    Assert ((Test-Finding $report 'Format.Empty' 'Limit') -and $report.Classification -eq 'UNKNOWN') 'Empty file is UNKNOWN'
    $report = Invoke-Fixture 'random.docx' (New-Filled 300 0x5A)
    Assert ($report.Classification -eq 'UNKNOWN') 'Unrecognised bytes are UNKNOWN'
    $saved = $script:OfficeRescueLimits.MaxFileBytes; $script:OfficeRescueLimits.MaxFileBytes = 1KB
    try { $report = Invoke-Fixture 'big.xls' (New-TestXls -Filler).Bytes } finally { $script:OfficeRescueLimits.MaxFileBytes = $saved }
    Assert ((Test-Finding $report 'File.LimitExceeded' 'Limit') -and $report.Classification -eq 'UNKNOWN' -and $report.File.Sha256) 'Over-limit file is hashed only and UNKNOWN'
    $lockedPath = New-Fixture 'exclusive.docx' (New-TestDocx)
    $lock = [IO.File]::Open($lockedPath, 'Open', 'Read', 'None')
    try { $report = Invoke-OfficeRescueDiagnosis -Path $lockedPath -AntivirusReader $NoDetections -SkipEnvironment } finally { $lock.Dispose() }
    Assert ((Test-Finding $report 'File.Locked' 'Limit') -and $report.Classification -eq 'UNKNOWN') 'Exclusively locked file is UNKNOWN, no crash'
    $inUsePath = New-Fixture 'inuse.docx' (New-TestDocx)
    $before = Get-SourceState $inUsePath
    $writer = [IO.File]::Open($inUsePath, 'Open', 'ReadWrite', 'ReadWrite')
    try { $report = Invoke-OfficeRescueDiagnosis -Path $inUsePath -AntivirusReader $NoDetections -SkipEnvironment } finally { $writer.Dispose() }
    Assert ((Test-Finding $report 'File.InUse' 'Warning') -and $report.Classification -eq 'CLEAN' -and (Get-SourceState $inUsePath) -eq $before) 'File open for writing elsewhere is still read, flagged in use, unchanged'
    $report = Invoke-OfficeRescueDiagnosis -Path (Join-Path $temp 'missing.docx') -AntivirusReader $NoDetections -SkipEnvironment
    Assert ((Test-Finding $report 'File.NotFound' 'Limit') -and $report.Classification -eq 'UNKNOWN') 'Missing file is UNKNOWN'
    $report = Invoke-OfficeRescueDiagnosis -Path 'relative.docx' -AntivirusReader $NoDetections -SkipEnvironment
    Assert ((Test-Finding $report 'File.Path' 'Limit') -and $report.Classification -eq 'UNKNOWN') 'Relative path is refused'
    $report = Invoke-OfficeRescueDiagnosis -Path $temp -AntivirusReader $NoDetections -SkipEnvironment
    Assert ((Test-Finding $report 'File.NotFile' 'Limit') -and $report.Classification -eq 'UNKNOWN') 'Directory is not inspected as a document'

    # ---- Environment context, Unicode and long path (OR1-AC08) ----
    $unicodeFolder = Join-Path $temp 'Tài liệu ơ khách'
    New-Item -ItemType Directory -Path $unicodeFolder | Out-Null
    $longName = ('Báo cáo quyết toán điện mặt trời ' * 3).Trim() + '.docx'
    $longPath = Join-Path $unicodeFolder $longName
    while ($longPath.Length -le 218) { $longName = 'x' + $longName; $longPath = Join-Path $unicodeFolder $longName }
    Assert ($longPath.Length -gt 218 -and $longPath.Length -lt 255) "Long-path fixture length $($longPath.Length)"
    [IO.File]::WriteAllBytes($longPath, (New-TestDocx))
    $before = Get-SourceState $longPath
    $report = Invoke-OfficeRescueDiagnosis -Path $longPath -AntivirusReader $NoDetections
    Assert ((Get-SourceState $longPath) -eq $before -and $report.Classification -eq 'CLEAN') 'Unicode long path is inspected without changing the file'
    Assert ((Test-Finding $report 'File.PathLength' 'Warning')) 'Path longer than 218 characters is flagged'
    foreach ($code in 'Office.Install', 'Office.Running', 'Office.AddIns', 'File.Volume', 'File.Acl') { Assert (Test-Finding $report $code) "Environment field $code is present (value or explicit 'không có dữ liệu')" }
    Assert ((Format-OfficeRescueReport $report) -match 'MÔI TRƯỜNG OFFICE') 'Report has an Office environment section'

    # ---- R1 P2: symlink / junction ancestors that are already in place are refused ----
    $realFolder = Join-Path $temp 'real-folder'; $junction = Join-Path $temp 'junction-folder'
    New-Item -ItemType Directory -Path (Join-Path $realFolder 'sub') | Out-Null
    [IO.File]::WriteAllBytes((Join-Path $realFolder 'via.docx'), (New-TestDocx))
    [IO.File]::WriteAllBytes((Join-Path $realFolder 'sub\deep.docx'), (New-TestDocx))
    New-Item -ItemType Junction -Path $junction -Target $realFolder | Out-Null
    try {
        $report = Invoke-OfficeRescueDiagnosis -Path (Join-Path $junction 'via.docx') -AntivirusReader $NoDetections -SkipEnvironment
        Assert ((Test-Finding $report 'File.ReparsePoint' 'Limit') -and $report.Classification -eq 'UNKNOWN' -and -not $report.File.Sha256 -and (Get-FindingText $report) -match 'junction-folder') 'Junction parent is refused before the file is opened'
        $report = Invoke-OfficeRescueDiagnosis -Path (Join-Path $junction 'sub\deep.docx') -AntivirusReader $NoDetections -SkipEnvironment
        Assert ((Test-Finding $report 'File.ReparsePoint' 'Limit') -and -not $report.File.Sha256) 'Junction anywhere among the ancestors is refused'
        $report = Invoke-OfficeRescueDiagnosis -Path (Join-Path $realFolder 'sub\deep.docx') -AntivirusReader $NoDetections -SkipEnvironment
        Assert ($report.Classification -eq 'CLEAN' -and -not (Test-Finding $report 'File.ReparsePoint')) 'Same file through its real path is inspected (control)'
    } finally { if (Test-Path -LiteralPath $junction) { [IO.Directory]::Delete($junction) } }

    # ---- R2 P2: a link swapped in WHILE the file is read is detected (DETECTION ONLY, not a race-free guard) ----
    # The swap runs from the Progress.Stage setter, which the engine calls right after the read and
    # before the re-check: the file is read through the original folder, then the folder is replaced.
    # A swap that is reverted before the re-check, or an open that already followed a link, is NOT
    # detected; that residual exposure is recorded in the PR / handoff, not asserted away here.
    function New-SwapProgress([scriptblock]$Swap) {
        $state = @{ Done = $false; Stage = ''; Swap = $Swap }
        $progress = New-Object psobject
        $progress | Add-Member -MemberType NoteProperty -Name State -Value $state
        $progress | Add-Member -MemberType ScriptProperty -Name Stage -Value { $this.State.Stage } -SecondValue {
            $this.State.Stage = [string]$args[0]
            if (-not $this.State.Done -and $this.State.Stage -like '*kiểm tra lại đường dẫn*') { $this.State.Done = $true; & $this.State.Swap }
        }
        return $progress
    }
    $raceBase = Join-Path $temp 'race'
    $raceDir = Join-Path $raceBase 'docs'; $raceAway = Join-Path $raceBase 'docs-moved'; $raceOther = Join-Path $raceBase 'other'
    New-Item -ItemType Directory -Path $raceDir, $raceOther | Out-Null
    $racePath = Join-Path $raceDir 'file.docx'
    [IO.File]::WriteAllBytes($racePath, (New-TestDocx))
    [IO.File]::WriteAllBytes((Join-Path $raceOther 'file.docx'), (New-TestDocx $WordMacro))
    $moveAway = { for ($try = 0; $try -lt 20; $try++) { try { [IO.Directory]::Move($raceDir, $raceAway); break } catch { if ($try -eq 19) { throw }; Start-Sleep -Milliseconds 100 } } }
    $report = Invoke-OfficeRescueDiagnosis -Path $racePath -Progress (New-SwapProgress { }) -AntivirusReader $NoDetections -SkipEnvironment
    Assert ($report.Classification -eq 'CLEAN' -and $report.File.Sha256 -and -not (Test-Finding $report 'File.PathChanged') -and -not (Test-Finding $report 'File.PathCheck')) 'Stable path: no swap, still CLEAN with SHA-256 (control)'
    try {
        $progress = New-SwapProgress { & $moveAway; New-Item -ItemType Junction -Path $raceDir -Target $raceOther | Out-Null }
        $report = Invoke-OfficeRescueDiagnosis -Path $racePath -Progress $progress -AntivirusReader $NoDetections -SkipEnvironment
        Assert ($progress.State.Done -and (Test-OfficeRescueLink (Get-Item -LiteralPath $raceDir -Force))) 'Race fixture: the folder became a junction after the file was read'
        Assert ((Test-Finding $report 'File.PathChanged' 'Limit') -and $report.Classification -eq 'UNKNOWN' -and -not $report.File.Sha256 -and -not @($report.Findings | Where-Object Area -eq 'Document').Count -and (Get-FindingText $report) -match '\\race\\docs') 'Junction swapped in after the read: bytes dropped, nothing parsed, hashed or classified, link path named'
        Assert (((Get-OfficeRescueNextSteps $report) -join "`n") -match 'symlink / junction') 'Swap finding carries a path-specific next step'
    } finally {
        if (Test-Path -LiteralPath $raceDir) { if ((Get-Item -LiteralPath $raceDir -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { [IO.Directory]::Delete($raceDir) } }
        if (Test-Path -LiteralPath $raceAway) { [IO.Directory]::Move($raceAway, $raceDir) }
    }
    try {
        $progress = New-SwapProgress { & $moveAway }
        $report = Invoke-OfficeRescueDiagnosis -Path $racePath -Progress $progress -AntivirusReader $NoDetections -SkipEnvironment
        Assert ($progress.State.Done -and (Test-Finding $report 'File.PathCheck' 'Limit') -and $report.Classification -eq 'UNKNOWN' -and -not $report.File.Sha256) 'Folder gone after the read: path cannot be re-checked, fail closed to UNKNOWN without hash'
    } finally { if (Test-Path -LiteralPath $raceAway) { [IO.Directory]::Move($raceAway, $raceDir) } }
    $report = Invoke-OfficeRescueDiagnosis -Path $racePath -Progress (New-SwapProgress { }) -AntivirusReader $NoDetections -SkipEnvironment
    Assert ($report.Classification -eq 'CLEAN' -and $report.File.Sha256) 'Race fixtures restored: same path is CLEAN again (control)'

    # ---- AV correlation (OR1-AC09) ----
    $avPath = New-Fixture 'detected.docm' (New-TestDocx $WordMacro $docmRels ([ordered]@{ 'word/vbaProject.bin' = $vbaBin }))
    $reader = [scriptblock]::Create("@([pscustomobject]@{ ThreatID='1'; Threat='Test:Win32/Sample'; StatusId=3; Status='Đã cách ly (3)'; Time=(Get-Date); Resources=@('file:_' + '$($avPath.Replace("'", "''"))') })")
    $report = Invoke-OfficeRescueDiagnosis -Path $avPath -AntivirusReader $reader -SkipEnvironment
    Assert ($report.Classification -eq 'MALICIOUS' -and (Test-Finding $report 'Av.Detection') -and (Get-FindingText $report) -match 'Test:Win32/Sample' -and (Get-FindingText $report) -match 'cách ly') 'Matching Defender detection is surfaced with source / status and yields MALICIOUS'
    $reader = [scriptblock]::Create("@([pscustomobject]@{ ThreatID='2'; Threat='Test:Container'; StatusId=1; Status='x'; Time=(Get-Date); Resources=@('containerfile:_' + '$($avPath.Replace("'", "''"))' + '->word/vbaProject.bin') })")
    $report = Invoke-OfficeRescueDiagnosis -Path $avPath -AntivirusReader $reader -SkipEnvironment
    Assert ($report.Classification -eq 'MALICIOUS') 'Detection inside the document container matches the file'
    $reader = { @([pscustomobject]@{ ThreatID = '3'; Threat = 'Other'; StatusId = 3; Status = 'x'; Time = (Get-Date); Resources = @('file:_C:\other\file.docm') }) }
    $report = Invoke-OfficeRescueDiagnosis -Path $avPath -AntivirusReader $reader -SkipEnvironment
    Assert ($report.Classification -eq 'CLEAN' -and (Test-Finding $report 'Av.NoMatch') -and (Get-FindingText $report) -match 'Không có nghĩa là tệp an toàn') 'Unrelated detections do not match; no match is not called safe'
    $report = Invoke-OfficeRescueDiagnosis -Path $avPath -AntivirusReader { throw 'Defender unavailable' } -SkipEnvironment
    Assert (-not $report.Antivirus.Available -and (Test-Finding $report 'Av.Unavailable' 'Warning') -and $report.Classification -ne 'MALICIOUS') 'Unavailable AV data is inconclusive, not a verdict'
    $report = Invoke-OfficeRescueDiagnosis -Path $avPath -SkipEnvironment
    Assert ($null -ne $report.Antivirus -and ((Test-Finding $report 'Av.NoMatch') -or (Test-Finding $report 'Av.Unavailable') -or (Test-Finding $report 'Av.Detection'))) 'Real read-only Defender correlation completes on this machine'

    # ---- Background run and cancellation ----
    $big = New-Fixture 'cancel.xls' (New-TestXls -Filler -Vba $BenignVba).Bytes
    $before = Get-SourceState $big
    $work = Start-DeployWork @'
param($directory, $path)
$ErrorActionPreference = 'Stop'
. (Join-Path $directory 'Office-Rescue.Engine.ps1')
Invoke-OfficeRescueDiagnosis -Path $path -SkipEnvironment -AntivirusReader { @() }
'@ @($PSScriptRoot, $big)
    Request-DeployWorkCancel $work
    $deadline = (Get-Date).AddSeconds(60)
    while (-not $work.Async.IsCompleted -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 50 }
    Assert ($work.Async.IsCompleted) 'Cancelled background diagnosis stops within the deadline'
    try { [void](Receive-DeployWork $work) } catch { }
    Assert ((Get-SourceState $big) -eq $before) 'Cancelled diagnosis leaves the source unchanged'
    $work = Start-DeployWork @'
param($directory, $path)
$ErrorActionPreference = 'Stop'
. (Join-Path $directory 'Office-Rescue.Engine.ps1')
Invoke-OfficeRescueDiagnosis -Path $path -SkipEnvironment -AntivirusReader { @() }
'@ @($PSScriptRoot, $big)
    $deadline = (Get-Date).AddSeconds(60)
    while (-not $work.Async.IsCompleted -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 50 }
    $background = @(Receive-DeployWork $work)[-1]
    Assert ($background.Classification -eq 'CLEAN' -and $background.Format.Detected -eq 'xls') 'Diagnosis completes in a background runspace (UI stays responsive)'

    # ---- Negative assertions: no Office / process / write / network / Defender / Registry API (OR1-AC01) ----
    $forbiddenCommands = 'Set-ItemProperty', 'New-ItemProperty', 'Remove-ItemProperty', 'Remove-Item', 'New-Item', 'Set-Content', 'Add-Content', 'Out-File', 'Copy-Item', 'Move-Item', 'Rename-Item', 'Set-Acl', 'Start-Process', 'Invoke-Item', 'Invoke-Expression', 'Invoke-WebRequest', 'Invoke-RestMethod', 'Start-BitsTransfer', 'Set-MpPreference', 'Add-MpPreference', 'Remove-MpPreference', 'Remove-MpThreat', 'Start-MpScan', 'Start-MpWDOScan', 'Update-MpSignature', 'Stop-Process', 'Expand-Archive', 'New-PSDrive', 'Export-Csv', 'Set-Item', 'Clear-Item', 'Clear-Content'
    $forbiddenMembers = 'WriteAllBytes', 'WriteAllText', 'WriteAllLines', 'AppendAllText', 'ExtractToFile', 'ExtractToDirectory', 'CreateEntry', 'CreateSubKey', 'DeleteSubKey', 'DeleteSubKeyTree', 'SetValue', 'DeleteValue', 'SetAccessControl', 'MoveTo', 'CopyTo', 'Delete', 'CreateInstance', 'GetTypeFromProgID', 'DownloadString', 'DownloadFile', 'OpenWrite', 'Kill'
    foreach ($file in 'Office-Rescue.Core.ps1', 'Office-Rescue.Cfb.ps1', 'Office-Rescue.Engine.ps1') {
        $path = Join-Path $PSScriptRoot $file
        $tokens = $null; $errors = $null
        $ast = [Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
        Assert (-not @($errors).Count) "$file parses without errors"
        $commands = @($ast.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() } | Where-Object { $_ })
        $bad = @($commands | Where-Object { $_ -in $forbiddenCommands })
        Assert (-not $bad.Count) "$file calls no mutating / process / network / Defender cmdlet ($($bad -join ', '))"
        $members = @($ast.FindAll({ param($n) $n -is [Management.Automation.Language.InvokeMemberExpressionAst] }, $true) | ForEach-Object { [string]$_.Member.Value })
        $bad = @($members | Where-Object { $_ -in $forbiddenMembers })
        Assert (-not $bad.Count) "$file uses no write / extract / registry-write / COM member ($($bad -join ', '))"
        $source = [IO.File]::ReadAllText($path)
        Assert ($source -notmatch 'FileAccess\]::(Read)?Write|ComObject|Word\.Application|Excel\.Application|AV\.Repair|Process\]::Start|WebClient|HttpClient') "$file opens nothing for write and loads no COM / Office / AV repair / network client"
        Assert (-not @($ast.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'New-Object' -and $n.Extent.Text -match '-Com' }, $true)).Count) "$file creates no COM object"
    }
    $engineSource = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Office-Rescue.Engine.ps1'))
    Assert (@([regex]::Matches($engineSource, '(?m)^\. \(Join-Path')).Count -eq 2 -and $engineSource -match "App/AV\.Diagnostics\.ps1") 'Engine loads only Core and the read-only AV diagnostics helpers'
    $uiSource = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Office-Rescue.ps1'))
    Assert ($uiSource -notmatch 'Select-DeployFile|OpenFileDialog|SaveFileDialog') 'Window has no common file dialog that could run Explorer preview handlers (R1 P1)'
    Assert ($uiSource -notmatch 'Start-Process|ComObject' -and $uiSource -match "LOCALAPPDATA 'TechMaster Deploy\\Office Rescue'") 'Window starts no process and writes reports only under LOCALAPPDATA'
    Assert (@(Get-Process -Name $processName -ErrorAction Ignore).Count -le $officeBefore) 'No Word / Excel process was started'
    $childrenAfter = @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$PID" -ErrorAction Ignore | ForEach-Object ProcessId)
    Assert (-not @($childrenAfter | Where-Object { $_ -notin $childrenBefore }).Count) 'Diagnosis started no child process'
    Assert ([IO.Path]::GetTempPath().TrimEnd('\') -eq $processTemp.TrimEnd('\')) 'Temp path of this process was redirected for the run'
    $newTemp = @(Get-ChildItem -LiteralPath $processTemp -Recurse -Force -ErrorAction Ignore | Where-Object { $_.Name -notlike '__PSScriptPolicyTest_*' } | ForEach-Object Name)
    Assert (-not $newTemp.Count) "Nothing was extracted to this process's temp folder ($($newTemp -join ', '))"
    $fixtureFiles = @(Get-ChildItem -LiteralPath $temp -Recurse -Force -File | Where-Object { $_.Extension -notin '.doc', '.docx', '.docm', '.xls', '.xlsx', '.xlsm', '.dotx', '.xlsb' })
    Assert (-not $fixtureFiles.Count) "No file was extracted beside the fixtures ($(@($fixtureFiles | ForEach-Object Name) -join ', '))"
    if ($null -ne $exclusionsBefore) { Assert (((Get-MpPreference).ExclusionPath -join '|') -eq $exclusionsBefore) 'Defender exclusions unchanged' }
} finally {
    $env:TEMP = $savedTemp; $env:TMP = $savedTmp
    if (Test-Path -LiteralPath $processTemp) { Remove-Item -LiteralPath $processTemp -Recurse -Force }
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Recurse -Force }
}
Write-Host "PASS: $($script:checks) Office Rescue assertions; OOXML / CFB / .doc / .xls fixtures, classification, limits, source preservation, AV correlation and read-only guarantees."
