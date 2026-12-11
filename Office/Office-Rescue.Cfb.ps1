# Office Rescue Phase 1: bounded, read-only parsers for OLE Compound File Binary containers
# (MS-CFB), legacy Word .doc (MS-DOC), legacy Excel .xls (MS-XLS) and VBA projects (MS-OVBA).
# Everything works on an in-memory byte[] that the engine read once through a read-only handle.
# Nothing here opens Word / Excel, activates OLE / COM objects, decrypts, extracts to disk or
# follows links. Streams are inspected in place; their contents are never logged.

$script:OfficeRescueLimits = @{
    MaxFileBytes        = 64MB     # whole file is read once into memory for parsing
    MaxStreamBytes      = 64MB     # one CFB stream / one ZIP part
    MaxExaminedBytes    = 256MB    # total bytes copied out of containers for one diagnosis
    MaxSectors          = 1048576  # FAT / chain length ceiling
    MaxDirectoryEntries = 8192
    MaxTreeDepth        = 32
    MaxBiffRecords      = 2000000
    MaxVbaModules       = 256
    MaxVbaSourceBytes   = 4MB      # one decompressed VBA module / dir stream
    MaxZipEntries       = 10000
    MaxZipRatio         = 200      # expanded / compressed, for parts larger than 1 MB
    MaxXmlCharacters    = 64000000
}
$script:CfbMaxRegular = [long]4294967290   # MAXREGSECT 0xFFFFFFFA
$script:CfbDifatSect  = [long]4294967292   # 0xFFFFFFFC
$script:CfbFatSect    = [long]4294967293   # 0xFFFFFFFD
$script:CfbEndOfChain = [long]4294967294   # 0xFFFFFFFE
$script:CfbFree       = [long]4294967295   # 0xFFFFFFFF, also NOSTREAM in directory entries
$script:OfficeRescueAutoRunNames = @(
    'AutoOpen','AutoExec','AutoNew','AutoClose','AutoExit','Document_Open','Document_New','Document_Close',
    'DocumentOpen','DocumentBeforeClose','Auto_Open','Auto_Close','Workbook_Open','Workbook_Activate',
    'Workbook_BeforeClose','Workbook_WindowActivate'
)

function Stop-OfficeRescueParse([string]$Code, [string]$Message) {
    # Codes are stable identifiers for findings; the message is technician-readable Vietnamese.
    throw (New-Object IO.InvalidDataException ('OR:' + $Code + '|' + $Message))
}

function Get-OfficeRescueParseError($ErrorRecord) {
    $exception = $ErrorRecord
    if ($ErrorRecord -is [Management.Automation.ErrorRecord]) { $exception = $ErrorRecord.Exception }
    while ($exception -is [Management.Automation.MethodInvocationException] -and $exception.InnerException) { $exception = $exception.InnerException }
    $message = [string]$exception.Message
    if ($message.StartsWith('OR:')) {
        $parts = $message.Substring(3).Split([char[]]'|', 2)
        $code = $parts[0]
        return [pscustomobject]@{ Code = $code; Message = $parts[1]; Limit = ($code -eq 'LimitExceeded') }
    }
    $text = $message
    if ($text.Length -gt 300) { $text = $text.Substring(0, 300) + '…' }
    return [pscustomobject]@{ Code = $exception.GetType().Name; Message = $text; Limit = $false }
}

function New-OfficeRescueFinding {
    param(
        [ValidateSet('Document','Office','File','Antivirus')][string]$Area,
        # Info: inventory only. Warning: environment problem worth fixing. Review: concrete static indicator.
        # Structure: integrity defect, checks incomplete. Limit: unsupported / encrypted / over-limit, checks incomplete.
        [ValidateSet('Info','Warning','Review','Structure','Limit')][string]$Level,
        [string]$Code, [string]$Message, [string]$Evidence = ''
    )
    if ($Evidence.Length -gt 400) { $Evidence = $Evidence.Substring(0, 400) + '…' }
    [pscustomobject]@{ Area = $Area; Level = $Level; Code = $Code; Message = $Message; Evidence = $Evidence }
}

function Add-OfficeRescueBudget([hashtable]$Budget, [long]$Bytes) {
    if (-not $Budget) { return }
    $Budget.Examined = [long]$Budget.Examined + $Bytes
    if ($Budget.Examined -gt $script:OfficeRescueLimits.MaxExaminedBytes) {
        Stop-OfficeRescueParse 'LimitExceeded' ('Vượt giới hạn tổng dữ liệu được phân tích ({0} MB).' -f [int]($script:OfficeRescueLimits.MaxExaminedBytes / 1MB))
    }
}

function Test-OfficeRescueCfbSignature([byte[]]$Bytes) {
    $signature = [byte[]](0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1)
    if ($null -eq $Bytes -or $Bytes.Length -lt 8) { return $false }
    for ($i = 0; $i -lt 8; $i++) { if ($Bytes[$i] -ne $signature[$i]) { return $false } }
    return $true
}

function Get-CfbU16([byte[]]$Bytes, [long]$Offset) {
    if ($Offset -lt 0 -or $Offset + 2 -gt $Bytes.Length) { Stop-OfficeRescueParse 'OutOfRange' "Đọc vượt cuối dữ liệu tại offset $Offset." }
    return [long][BitConverter]::ToUInt16($Bytes, [int]$Offset)
}
function Get-CfbU32([byte[]]$Bytes, [long]$Offset) {
    if ($Offset -lt 0 -or $Offset + 4 -gt $Bytes.Length) { Stop-OfficeRescueParse 'OutOfRange' "Đọc vượt cuối dữ liệu tại offset $Offset." }
    return [long][BitConverter]::ToUInt32($Bytes, [int]$Offset)
}

function Get-CfbChain($Cfb, [long]$Start, [string]$Label, [switch]$Mini) {
    # Assign arrays directly: "$x = if (...) { $array }" would enumerate them into object[].
    $table = $Cfb.Fat; $limit = $Cfb.SectorCount
    if ($Mini) { $table = $Cfb.MiniFat; $limit = $table.Length }
    $chain = New-Object 'Collections.Generic.List[long]'
    $seen = New-Object 'Collections.Generic.HashSet[long]'
    $sid = $Start
    while ($sid -ne $script:CfbEndOfChain) {
        if ($sid -gt $script:CfbMaxRegular -or $sid -ge $limit -or $sid -ge $table.Length) {
            Stop-OfficeRescueParse 'CfbChain' ('{0}: sector {1} nằm ngoài phạm vi tệp / bảng cấp phát.' -f $Label, $sid)
        }
        if (-not $seen.Add($sid)) { Stop-OfficeRescueParse 'CfbCycle' ('{0}: chuỗi sector lặp vòng tại sector {1}.' -f $Label, $sid) }
        $chain.Add($sid)
        if ($chain.Count -gt $script:OfficeRescueLimits.MaxSectors) { Stop-OfficeRescueParse 'LimitExceeded' ('{0}: chuỗi sector dài vượt giới hạn.' -f $Label) }
        $sid = $table[$sid]
    }
    return ,$chain.ToArray()
}

function Register-CfbSectors($Cfb, [long[]]$Chain, [string]$Label, [switch]$Mini) {
    $owners = if ($Mini) { $Cfb.MiniOwners } else { $Cfb.Owners }
    foreach ($sid in $Chain) {
        if ($owners.ContainsKey($sid)) {
            Stop-OfficeRescueParse 'CfbOverlap' ('Sector {0} vừa thuộc "{1}" vừa thuộc "{2}" (vùng dữ liệu chồng lấn).' -f $sid, $owners[$sid], $Label)
        }
        $owners[$sid] = $Label
    }
}

function Read-CfbSectors($Cfb, [long[]]$Chain, [long]$Size, [string]$Label, [switch]$Mini) {
    $unit = if ($Mini) { 64 } else { $Cfb.SectorSize }
    if ($Size -lt 0 -or $Size -gt $script:OfficeRescueLimits.MaxStreamBytes) { Stop-OfficeRescueParse 'LimitExceeded' ('{0}: kích thước stream {1} byte vượt giới hạn.' -f $Label, $Size) }
    if ([long]$Chain.Length * $unit -lt $Size) { Stop-OfficeRescueParse 'CfbStream' ('{0}: chuỗi sector ngắn hơn kích thước khai báo ({1} byte).' -f $Label, $Size) }
    Add-OfficeRescueBudget $Cfb.Budget $Size
    $source = $Cfb.Bytes
    if ($Mini) { $source = $Cfb.MiniStream }
    $out = New-Object byte[] $Size
    $position = [long]0
    foreach ($sid in $Chain) {
        if ($position -ge $Size) { break }
        $offset = if ($Mini) { $sid * 64 } else { ($sid + 1) * $Cfb.SectorSize }
        $count = [Math]::Min([long]$unit, $Size - $position)
        if ($offset + $count -gt $source.Length) { Stop-OfficeRescueParse 'CfbTruncated' ('{0}: dữ liệu bị cắt cụt (sector {1} vượt cuối tệp).' -f $Label, $sid) }
        [Array]::Copy($source, [long]$offset, $out, $position, $count)
        $position += $count
    }
    return ,$out
}

function Format-CfbName([string]$Name) {
    # Control characters (\x01CompObj, \x05SummaryInformation) are shown as [n].
    $builder = New-Object Text.StringBuilder
    foreach ($character in $Name.ToCharArray()) {
        if ([int]$character -lt 32) { [void]$builder.Append('[' + [int]$character + ']') } else { [void]$builder.Append($character) }
    }
    return $builder.ToString()
}

function Read-OfficeRescueCfb([byte[]]$Bytes, [hashtable]$Budget, [string]$Label = 'CFB') {
    # Validates the header, DIFAT / FAT, MiniFAT, directory tree and every stream chain.
    # Throws Stop-OfficeRescueParse on the first structural defect; returns the parsed container.
    if ($null -eq $Bytes -or $Bytes.Length -lt 512) { Stop-OfficeRescueParse 'CfbTruncated' "$Label`: ngắn hơn header CFB 512 byte." }
    if (-not (Test-OfficeRescueCfbSignature $Bytes)) { Stop-OfficeRescueParse 'CfbSignature' "$Label`: sai chữ ký CFB." }
    $major = Get-CfbU16 $Bytes 0x1A; $order = Get-CfbU16 $Bytes 0x1C; $shift = Get-CfbU16 $Bytes 0x1E; $miniShift = Get-CfbU16 $Bytes 0x20
    if ($order -ne 0xFFFE) { Stop-OfficeRescueParse 'CfbHeader' "$Label`: byte order không hợp lệ." }
    if (-not (($major -eq 3 -and $shift -eq 9) -or ($major -eq 4 -and $shift -eq 12))) { Stop-OfficeRescueParse 'CfbHeader' ('{0}: phiên bản {1} / sector shift {2} không hợp lệ.' -f $Label, $major, $shift) }
    if ($miniShift -ne 6) { Stop-OfficeRescueParse 'CfbHeader' "$Label`: mini sector shift không hợp lệ." }
    $sectorSize = [long](1 -shl [int]$shift)
    if ($Bytes.Length -lt $sectorSize) { Stop-OfficeRescueParse 'CfbTruncated' "$Label`: ngắn hơn header." }
    $numDirectory = Get-CfbU32 $Bytes 0x28; $numFat = Get-CfbU32 $Bytes 0x2C; $firstDirectory = Get-CfbU32 $Bytes 0x30
    $cutoff = Get-CfbU32 $Bytes 0x38; $firstMiniFat = Get-CfbU32 $Bytes 0x3C; $numMiniFat = Get-CfbU32 $Bytes 0x40
    $firstDifat = Get-CfbU32 $Bytes 0x44; $numDifat = Get-CfbU32 $Bytes 0x48
    if ($cutoff -ne 4096) { Stop-OfficeRescueParse 'CfbHeader' "$Label`: mini stream cutoff khác 4096." }
    if ($major -eq 3 -and $numDirectory -ne 0) { Stop-OfficeRescueParse 'CfbHeader' "$Label`: số sector thư mục phải bằng 0 với CFB v3." }
    $sectorCount = [long][Math]::Ceiling(($Bytes.Length - $sectorSize) / [double]$sectorSize)
    if ($sectorCount -gt $script:OfficeRescueLimits.MaxSectors) { Stop-OfficeRescueParse 'LimitExceeded' "$Label`: số sector vượt giới hạn." }
    if ($numFat -lt 1 -or $numFat -gt $sectorCount) { Stop-OfficeRescueParse 'CfbFat' ('{0}: số FAT sector {1} không hợp lệ.' -f $Label, $numFat) }
    if ($numDifat -gt $sectorCount -or $numMiniFat -gt $sectorCount) { Stop-OfficeRescueParse 'CfbHeader' "$Label`: số sector DIFAT / MiniFAT vượt kích thước tệp." }

    $cfb = @{
        Label = $Label; Bytes = $Bytes; Budget = $Budget; Major = $major; SectorSize = $sectorSize; SectorCount = $sectorCount
        Fat = $null; MiniFat = (New-Object long[] 0); MiniStream = (New-Object byte[] 0)
        Owners = @{}; MiniOwners = @{}; Entries = @(); Items = @(); Notes = (New-Object 'Collections.Generic.List[string]')
    }
    # DIFAT: 109 entries in the header, then a bounded DIFAT sector chain.
    $fatSectors = New-Object 'Collections.Generic.List[long]'
    for ($i = 0; $i -lt 109 -and $fatSectors.Count -lt $numFat; $i++) { $fatSectors.Add((Get-CfbU32 $Bytes (0x4C + 4 * $i))) }
    $difat = $firstDifat; $difatSeen = New-Object 'Collections.Generic.HashSet[long]'
    $perDifat = [long]($sectorSize / 4) - 1
    while ($fatSectors.Count -lt $numFat) {
        if ($difat -ge $sectorCount -or $difat -gt $script:CfbMaxRegular) { Stop-OfficeRescueParse 'CfbDifat' "$Label`: chuỗi DIFAT kết thúc sớm hoặc trỏ ngoài tệp." }
        if (-not $difatSeen.Add($difat)) { Stop-OfficeRescueParse 'CfbCycle' "$Label`: chuỗi DIFAT lặp vòng." }
        if ($difatSeen.Count -gt $numDifat) { Stop-OfficeRescueParse 'CfbDifat' "$Label`: chuỗi DIFAT dài hơn khai báo." }
        $base = ($difat + 1) * $sectorSize
        for ($j = 0; $j -lt $perDifat -and $fatSectors.Count -lt $numFat; $j++) { $fatSectors.Add((Get-CfbU32 $Bytes ($base + 4 * $j))) }
        $difat = Get-CfbU32 $Bytes ($base + 4 * $perDifat)
    }
    $perFat = [long]($sectorSize / 4)
    $fat = New-Object long[] ([long]$numFat * $perFat)
    $fatIndex = 0
    foreach ($sid in $fatSectors) {
        if ($sid -ge $sectorCount -or $sid -gt $script:CfbMaxRegular) { Stop-OfficeRescueParse 'CfbFat' ('{0}: FAT sector {1} nằm ngoài tệp.' -f $Label, $sid) }
        if ($cfb.Owners.ContainsKey($sid)) { Stop-OfficeRescueParse 'CfbOverlap' ('{0}: FAT sector {1} khai báo trùng.' -f $Label, $sid) }
        $cfb.Owners[$sid] = 'FAT'
        $base = ($sid + 1) * $sectorSize
        if ($base + $sectorSize -gt $Bytes.Length) { Stop-OfficeRescueParse 'CfbTruncated' "$Label`: FAT sector bị cắt cụt." }
        for ($j = 0; $j -lt $perFat; $j++) { $fat[$fatIndex] = [long][BitConverter]::ToUInt32($Bytes, [int]($base + 4 * $j)); $fatIndex++ }
    }
    foreach ($sid in $difatSeen) { if ($cfb.Owners.ContainsKey($sid)) { Stop-OfficeRescueParse 'CfbOverlap' "$Label`: DIFAT sector trùng FAT sector." }; $cfb.Owners[$sid] = 'DIFAT' }
    $cfb.Fat = $fat

    # Directory entries.
    $directoryChain = Get-CfbChain $cfb $firstDirectory 'Directory'
    Register-CfbSectors $cfb $directoryChain 'Directory'
    $entryCount = [long]$directoryChain.Length * $sectorSize / 128
    if ($entryCount -gt $script:OfficeRescueLimits.MaxDirectoryEntries) { Stop-OfficeRescueParse 'LimitExceeded' ('{0}: thư mục có hơn {1} mục.' -f $Label, $script:OfficeRescueLimits.MaxDirectoryEntries) }
    $directory = Read-CfbSectors $cfb $directoryChain ([long]$directoryChain.Length * $sectorSize) 'Directory'
    $entries = New-Object 'Collections.Generic.List[object]'
    for ($i = 0; $i -lt $entryCount; $i++) {
        $base = $i * 128
        $type = [int]$directory[$base + 66]
        if ($type -eq 0) { $entries.Add($null); continue }
        if ($type -notin 1, 2, 5) { Stop-OfficeRescueParse 'CfbDirectory' ('{0}: mục thư mục {1} có loại {2} không hợp lệ.' -f $Label, $i, $type) }
        $nameLength = Get-CfbU16 $directory ($base + 64)
        if ($nameLength -lt 2 -or $nameLength -gt 64 -or ($nameLength % 2) -ne 0) { Stop-OfficeRescueParse 'CfbDirectory' ('{0}: tên mục thư mục {1} có độ dài không hợp lệ.' -f $Label, $i) }
        $sizeLow = Get-CfbU32 $directory ($base + 120); $sizeHigh = Get-CfbU32 $directory ($base + 124)
        $size = if ($major -eq 3) { $sizeLow } else { $sizeHigh * 4294967296 + $sizeLow }
        $entries.Add([pscustomobject]@{
            Id = $i; Type = $type; Name = [Text.Encoding]::Unicode.GetString($directory, $base, [int]$nameLength - 2)
            Left = (Get-CfbU32 $directory ($base + 68)); Right = (Get-CfbU32 $directory ($base + 72)); Child = (Get-CfbU32 $directory ($base + 76))
            Start = (Get-CfbU32 $directory ($base + 116)); Size = $size; Path = ''; Depth = 0
        })
    }
    if ($entries.Count -lt 1 -or $null -eq $entries[0] -or $entries[0].Type -ne 5) { Stop-OfficeRescueParse 'CfbDirectory' "$Label`: thiếu Root Entry." }
    $cfb.Entries = $entries.ToArray()

    # Tree walk: each entry may be reached once; any cycle / shared node / bad reference stops.
    $visited = New-Object 'Collections.Generic.HashSet[long]'
    [void]$visited.Add(0)
    $items = New-Object 'Collections.Generic.List[object]'
    $storages = New-Object Collections.Stack
    $storages.Push(@(0, '', 0))
    while ($storages.Count) {
        $frame = $storages.Pop(); $parent = $cfb.Entries[$frame[0]]; $prefix = $frame[1]; $depth = $frame[2]
        if ($depth -gt $script:OfficeRescueLimits.MaxTreeDepth) { Stop-OfficeRescueParse 'LimitExceeded' "$Label`: cây thư mục lồng quá sâu." }
        $siblings = New-Object Collections.Stack
        if ($parent.Child -ne $script:CfbFree) { $siblings.Push($parent.Child) }
        while ($siblings.Count) {
            $id = [long]$siblings.Pop()
            if ($id -ge $cfb.Entries.Length -or $null -eq $cfb.Entries[$id]) { Stop-OfficeRescueParse 'CfbDirectory' ('{0}: cây thư mục tham chiếu mục {1} không tồn tại.' -f $Label, $id) }
            if (-not $visited.Add($id)) { Stop-OfficeRescueParse 'CfbCycle' ('{0}: cây thư mục tham chiếu lặp mục {1}.' -f $Label, $id) }
            $entry = $cfb.Entries[$id]
            if ($entry.Type -notin 1, 2) { Stop-OfficeRescueParse 'CfbDirectory' ('{0}: mục con {1} có loại không hợp lệ.' -f $Label, $id) }
            $entry.Path = if ($prefix) { $prefix + '/' + $entry.Name } else { $entry.Name }
            $entry.Depth = $depth
            $items.Add($entry)
            if ($entry.Left -ne $script:CfbFree) { $siblings.Push($entry.Left) }
            if ($entry.Right -ne $script:CfbFree) { $siblings.Push($entry.Right) }
            if ($entry.Type -eq 1) { $storages.Push(@($id, $entry.Path, ($depth + 1))) }
        }
    }
    $cfb.Items = $items.ToArray()
    $unreached = @($cfb.Entries | Where-Object { $null -ne $_ -and -not $visited.Contains([long]$_.Id) }).Count
    # An active entry outside the tree would be skipped by every later check: never a silent note.
    if ($unreached) { Stop-OfficeRescueParse 'CfbOrphan' ('{0}: {1} mục thư mục (storage / stream) không nằm trong cây; nội dung của chúng không được kiểm tra.' -f $Label, $unreached) }

    # Mini stream (owned by Root Entry) and MiniFAT.
    $root = $cfb.Entries[0]
    if ($numMiniFat -gt 0) {
        $miniFatChain = Get-CfbChain $cfb $firstMiniFat 'MiniFAT'
        Register-CfbSectors $cfb $miniFatChain 'MiniFAT'
        $miniFatBytes = Read-CfbSectors $cfb $miniFatChain ([long]$miniFatChain.Length * $sectorSize) 'MiniFAT'
        $miniFat = New-Object long[] ($miniFatBytes.Length / 4)
        for ($j = 0; $j -lt $miniFat.Length; $j++) { $miniFat[$j] = [long][BitConverter]::ToUInt32($miniFatBytes, [int](4 * $j)) }
        $cfb.MiniFat = $miniFat
    }
    if ($root.Size -gt 0) {
        $miniChain = Get-CfbChain $cfb $root.Start 'Mini stream'
        Register-CfbSectors $cfb $miniChain 'Mini stream'
        $cfb.MiniStream = Read-CfbSectors $cfb $miniChain $root.Size 'Mini stream'
    }
    # Validate every stream chain now so structural defects are found even in unread streams.
    foreach ($item in @($cfb.Items | Where-Object Type -eq 2)) {
        if ($item.Size -gt $script:OfficeRescueLimits.MaxStreamBytes) { Stop-OfficeRescueParse 'LimitExceeded' ('Stream "{0}" lớn {1} byte, vượt giới hạn.' -f (Format-CfbName $item.Path), $item.Size) }
        if ($item.Size -eq 0) { continue }
        $mini = $item.Size -lt 4096
        $chain = Get-CfbChain $cfb $item.Start (Format-CfbName $item.Path) -Mini:$mini
        $unit = if ($mini) { 64 } else { $sectorSize }
        if ([long]$chain.Length * $unit -lt $item.Size) { Stop-OfficeRescueParse 'CfbStream' ('Stream "{0}": chuỗi sector ngắn hơn kích thước khai báo.' -f (Format-CfbName $item.Path)) }
        if ($mini) {
            foreach ($sid in $chain) { if (($sid + 1) * 64 -gt $cfb.MiniStream.Length) { Stop-OfficeRescueParse 'CfbStream' ('Stream "{0}": mini sector vượt cuối mini stream.' -f (Format-CfbName $item.Path)) } }
            Register-CfbSectors $cfb $chain (Format-CfbName $item.Path) -Mini
        } else {
            $needed = [long][Math]::Ceiling($item.Size / [double]$sectorSize)
            for ($k = 0; $k -lt $needed; $k++) {
                $count = [Math]::Min($sectorSize, $item.Size - $k * $sectorSize)
                if (($chain[$k] + 1) * $sectorSize + $count -gt $Bytes.Length) { Stop-OfficeRescueParse 'CfbTruncated' ('Stream "{0}" bị cắt cụt.' -f (Format-CfbName $item.Path)) }
            }
            Register-CfbSectors $cfb $chain (Format-CfbName $item.Path)
        }
        $item | Add-Member -NotePropertyName Chain -NotePropertyValue $chain -Force
        $item | Add-Member -NotePropertyName Mini -NotePropertyValue $mini -Force
    }
    return $cfb
}

function Find-CfbItem($Cfb, [string]$Path, [int]$Type = 0) {
    foreach ($item in $Cfb.Items) {
        if ([string]::Equals($item.Path, $Path, [StringComparison]::OrdinalIgnoreCase) -and ($Type -eq 0 -or $item.Type -eq $Type)) { return $item }
    }
    return $null
}

function Get-CfbChildItems($Cfb, [string]$Path) {
    $prefix = if ($Path) { $Path + '/' } else { '' }
    @($Cfb.Items | Where-Object { $_.Path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -and $_.Path.Substring($prefix.Length).IndexOf('/') -lt 0 -and $_.Path.Length -gt $prefix.Length })
}

function Read-CfbStream($Cfb, $Item) {
    if ($Item.Type -ne 2) { Stop-OfficeRescueParse 'CfbStream' 'Mục được đọc không phải stream.' }
    if ($Item.Size -eq 0) { return ,(New-Object byte[] 0) }
    return ,(Read-CfbSectors $Cfb $Item.Chain $Item.Size (Format-CfbName $Item.Path) -Mini:$Item.Mini)
}

function Expand-OfficeRescueVbaContainer([byte[]]$Data, [long]$Offset, [hashtable]$Budget) {
    # MS-OVBA 2.4.1 decompression, bounded by MaxVbaSourceBytes. Output is used only to look for
    # entry-point names; it is never returned to the report or logged.
    $max = $script:OfficeRescueLimits.MaxVbaSourceBytes
    if ($Offset -lt 0 -or $Offset -ge $Data.Length -or $Data[$Offset] -ne 1) { Stop-OfficeRescueParse 'VbaCompression' 'Thiếu chữ ký vùng nén VBA.' }
    $out = New-Object 'Collections.Generic.List[byte]'
    $position = $Offset + 1
    while ($position -lt $Data.Length) {
        if ($position + 2 -gt $Data.Length) { Stop-OfficeRescueParse 'VbaCompression' 'Header chunk VBA bị cắt cụt.' }
        $header = [int][BitConverter]::ToUInt16($Data, [int]$position)
        if ((($header -shr 12) -band 7) -ne 3) { Stop-OfficeRescueParse 'VbaCompression' 'Chữ ký chunk VBA không hợp lệ.' }
        $chunkEnd = [Math]::Min([long]$Data.Length, $position + ($header -band 0x0FFF) + 3)
        $position += 2
        $chunkStart = $out.Count
        if ((($header -shr 15) -band 1) -eq 0) {
            if ($position + 4096 -gt $Data.Length) { Stop-OfficeRescueParse 'VbaCompression' 'Chunk VBA không nén bị cắt cụt.' }
            for ($k = 0; $k -lt 4096; $k++) { $out.Add($Data[$position + $k]) }
            $position += 4096
        } else {
            while ($position -lt $chunkEnd) {
                $flags = [int]$Data[$position]; $position++
                for ($bit = 0; $bit -lt 8 -and $position -lt $chunkEnd; $bit++) {
                    if ((($flags -shr $bit) -band 1) -eq 0) { $out.Add($Data[$position]); $position++; continue }
                    if ($position + 2 -gt $chunkEnd) { Stop-OfficeRescueParse 'VbaCompression' 'Copy token VBA bị cắt cụt.' }
                    $token = [int][BitConverter]::ToUInt16($Data, [int]$position); $position += 2
                    $distance = $out.Count - $chunkStart
                    $bitCount = 4
                    while ((1 -shl $bitCount) -lt $distance -and $bitCount -lt 12) { $bitCount++ }
                    $lengthMask = 0xFFFF -shr $bitCount
                    $length = ($token -band $lengthMask) + 3
                    $back = ($token -shr (16 - $bitCount)) + 1
                    if ($back -gt $distance) { Stop-OfficeRescueParse 'VbaCompression' 'Copy token VBA trỏ ra ngoài chunk.' }
                    $from = $out.Count - $back
                    for ($k = 0; $k -lt $length; $k++) { $out.Add($out[$from + $k]) }
                }
            }
        }
        if ($out.Count -gt $max) { Stop-OfficeRescueParse 'LimitExceeded' 'Mã VBA giải nén vượt giới hạn.' }
    }
    Add-OfficeRescueBudget $Budget $out.Count
    return ,$out.ToArray()
}

function Get-OfficeRescueVbaModules([byte[]]$Dir) {
    # MS-OVBA 2.3.4.2 dir stream records: Id (2), Size (4), data. PROJECTVERSION (0x0009) is the
    # only record whose Size field does not cover its data.
    # Incomplete metadata must fail: a truncated / unterminated dir, a module without its stream
    # name, offset or terminator, or a module count different from PROJECTMODULES.
    $modules = New-Object 'Collections.Generic.List[object]'
    $position = 0; $current = $null; $records = 0; $declared = $null; $terminated = $false
    while ($position + 6 -le $Dir.Length) {
        $records++
        if ($records -gt 100000) { Stop-OfficeRescueParse 'LimitExceeded' 'dir stream VBA có quá nhiều record.' }
        $id = Get-CfbU16 $Dir $position; $size = Get-CfbU32 $Dir ($position + 2)
        if ($id -eq 0x0009) { $position += 12; continue }
        $position += 6
        if ($position + $size -gt $Dir.Length) { Stop-OfficeRescueParse 'VbaDir' ('Record 0x{0:X4} của dir stream VBA vượt cuối dữ liệu.' -f $id) }
        switch ($id) {
            0x000F { if ($size -ne 2) { Stop-OfficeRescueParse 'VbaDir' 'PROJECTMODULES có kích thước sai.' }; $declared = Get-CfbU16 $Dir $position }
            0x0019 {
                if ($current) { Stop-OfficeRescueParse 'VbaDir' ('Module "{0}" thiếu record kết thúc.' -f $current.Name) }
                $current = @{ Name = [Text.Encoding]::GetEncoding(28591).GetString($Dir, $position, [int]$size); Stream = ''; Offset = [long]-1 }
            }
            0x001A { if ($current) { $current.Stream = [Text.Encoding]::GetEncoding(28591).GetString($Dir, $position, [int]$size) } }
            0x0032 { if ($current -and $size -gt 0) { $current.Stream = [Text.Encoding]::Unicode.GetString($Dir, $position, [int]$size) } }
            0x0031 { if ($current -and $size -ge 4) { $current.Offset = Get-CfbU32 $Dir $position } }
            0x002B {
                if (-not $current) { Stop-OfficeRescueParse 'VbaDir' 'Record kết thúc module không có module tương ứng.' }
                if (-not $current.Name -or -not $current.Stream -or $current.Offset -lt 0) { Stop-OfficeRescueParse 'VbaDir' ('Module "{0}" thiếu tên stream hoặc offset mã nguồn.' -f $current.Name) }
                $modules.Add([pscustomobject]$current); $current = $null
            }
        }
        if ($id -eq 0x0010) { $terminated = $true; break }
        if ($modules.Count -gt $script:OfficeRescueLimits.MaxVbaModules) { Stop-OfficeRescueParse 'LimitExceeded' 'VBA project có quá nhiều module.' }
        $position += $size
    }
    if (-not $terminated) { Stop-OfficeRescueParse 'VbaDir' 'dir stream VBA bị cắt cụt (thiếu record kết thúc).' }
    if ($current) { Stop-OfficeRescueParse 'VbaDir' ('Module "{0}" thiếu record kết thúc.' -f $current.Name) }
    if ($null -eq $declared) { Stop-OfficeRescueParse 'VbaDir' 'dir stream VBA thiếu PROJECTMODULES.' }
    if ($declared -lt 1 -or $modules.Count -lt 1) { Stop-OfficeRescueParse 'VbaDir' 'VBA project không có module nào: không xác định được điểm tự chạy.' }
    if ($modules.Count -ne $declared) { Stop-OfficeRescueParse 'VbaDir' ('PROJECTMODULES khai báo {0} module nhưng dir chỉ có {1}.' -f $declared, $modules.Count) }
    return ,$modules.ToArray()
}

function Get-OfficeRescueVbaProject($Cfb, [string]$VbaStorage, [string]$Location, [Collections.Generic.List[object]]$Findings) {
    # Returns $true when the VBA project was inspected completely (module list and entry points).
    $names = New-Object 'Collections.Generic.List[string]'
    $autoRun = New-Object 'Collections.Generic.List[string]'
    $pattern = '(?im)^[ \t]*(?:(?:Public|Private|Friend|Static)[ \t]+)*(?:Sub|Function)[ \t]+(' + ($script:OfficeRescueAutoRunNames -join '|') + ')\b'
    try {
        $dirItem = Find-CfbItem $Cfb ($VbaStorage + '/dir') 2
        if (-not $dirItem) { Stop-OfficeRescueParse 'VbaDir' 'VBA storage thiếu stream dir.' }
        $dir = Expand-OfficeRescueVbaContainer (Read-CfbStream $Cfb $dirItem) 0 $Cfb.Budget
        foreach ($module in (Get-OfficeRescueVbaModules $dir)) {
            [void]$names.Add($module.Name)
            $streamItem = Find-CfbItem $Cfb ($VbaStorage + '/' + $module.Stream) 2
            if (-not $streamItem) { Stop-OfficeRescueParse 'VbaModule' ('Module "{0}" không có stream tương ứng.' -f $module.Name) }
            $source = Expand-OfficeRescueVbaContainer (Read-CfbStream $Cfb $streamItem) $module.Offset $Cfb.Budget
            $text = [Text.Encoding]::GetEncoding(28591).GetString($source)
            foreach ($match in [regex]::Matches($text, $pattern)) { [void]$autoRun.Add($module.Name + '.' + $match.Groups[1].Value) }
            $text = $null; $source = $null
        }
    } catch {
        $parseError = Get-OfficeRescueParseError $_
        $level = if ($parseError.Limit) { 'Limit' } else { 'Structure' }
        $Findings.Add((New-OfficeRescueFinding Document $level ('Vba.' + $parseError.Code) ('Không kiểm tra hết VBA project ({0}): {1}' -f $Location, $parseError.Message) $Location))
        $Findings.Add((New-OfficeRescueFinding Document Info 'Vba.Present' ('Có VBA project ({0}); chưa xác định được điểm tự chạy.' -f $Location) ('Module đã đọc: ' + ($names -join ', '))))
        return $false
    }
    $Findings.Add((New-OfficeRescueFinding Document Info 'Vba.Present' ('Có VBA project ({0}), {1} module. Chỉ có macro không có nghĩa là độc hại.' -f $Location, $names.Count) ('Module: ' + ($names -join ', '))))
    if ($autoRun.Count) {
        $Findings.Add((New-OfficeRescueFinding Document Review 'Vba.AutoRun' 'VBA có thủ tục tự chạy khi mở / đóng tài liệu. Cần xem nguồn gốc macro trước khi bật nội dung.' ('Điểm tự chạy: ' + (($autoRun | Select-Object -Unique) -join ', '))))
    }
    return $true
}

function Get-OfficeRescueCfbObjects($Cfb, [string]$Storage, [string]$Location, [Collections.Generic.List[object]]$Findings) {
    # Inventory of embedded OLE object storages; their streams are never read.
    $objects = @(Get-CfbChildItems $Cfb $Storage | Where-Object Type -eq 1)
    if (-not $objects.Count) { return }
    $native = @($objects | Where-Object { Find-CfbItem $Cfb ($_.Path + '/' + [char]1 + 'Ole10Native') 2 }).Count
    $evidence = (@($objects | Select-Object -First 20 | ForEach-Object { Format-CfbName $_.Path }) -join ', ')
    $Findings.Add((New-OfficeRescueFinding Document Info 'Ole.Embedded' ('Có {0} đối tượng OLE nhúng ({1}){2}. Không kích hoạt, không trích xuất.' -f $objects.Count, $Location, $(if ($native) { ", $native gói tệp nhúng (Ole10Native)" } else { '' })) $evidence))
}

function Get-OfficeRescueDocInspection($Cfb, [Collections.Generic.List[object]]$Findings) {
    # MS-DOC: FIB (FibBase, csw/cslw/cbRgFcLcb), table stream selection, CLX and DOP bounds.
    $result = @{ Format = 'doc'; Description = 'Word 97–2003 (.doc, MS-DOC)'; Supported = $false; Complete = $false; Encrypted = $false }
    $complete = $true
    $word = Find-CfbItem $Cfb 'WordDocument' 2
    try {
        $fib = Read-CfbStream $Cfb $word
        if ($fib.Length -lt 154) { Stop-OfficeRescueParse 'DocFib' 'Stream WordDocument ngắn hơn FIB tối thiểu.' }
        if ((Get-CfbU16 $fib 0) -ne 0xA5EC) { Stop-OfficeRescueParse 'DocFib' 'FIB sai chữ ký wIdent.' }
        $nFib = Get-CfbU16 $fib 2
        if ($nFib -lt 0x00C1) {
            $Findings.Add((New-OfficeRescueFinding Document Limit 'Doc.Version' ('Word nhị phân bản cũ (nFib 0x{0:X4}, Word 6 / 95) chưa được hỗ trợ kiểm tra cấu trúc.' -f $nFib)))
            $complete = $false
        } else {
            $result.Supported = $true
            $flags = Get-CfbU16 $fib 0x0A
            if (($flags -band 0x0100) -ne 0 -or ($flags -band 0x8000) -ne 0) {
                $result.Encrypted = $true; $complete = $false
                $Findings.Add((New-OfficeRescueFinding Document Limit 'Doc.Encrypted' 'Tài liệu .doc được mã hoá / làm rối (fEncrypted / fObfuscated). Không giải mã nên không kiểm tra được nội dung.'))
            }
            if ((Get-CfbU16 $fib 32) -ne 14) { Stop-OfficeRescueParse 'DocFib' 'FIB: csw khác 14.' }
            if ((Get-CfbU16 $fib 62) -ne 22) { Stop-OfficeRescueParse 'DocFib' 'FIB: cslw khác 22.' }
            $cbRgFcLcb = Get-CfbU16 $fib 152
            if ($cbRgFcLcb -notin 0x5D, 0x6C, 0x88, 0xA4, 0xB7) { Stop-OfficeRescueParse 'DocFib' ('FIB: cbRgFcLcb 0x{0:X} không thuộc bản Word được hỗ trợ.' -f $cbRgFcLcb) }
            if (154 + $cbRgFcLcb * 8 + 2 -gt $fib.Length) { Stop-OfficeRescueParse 'DocFib' 'FIB vượt cuối stream WordDocument.' }
            $tableName = if (($flags -band 0x0200) -ne 0) { '1Table' } else { '0Table' }
            $tableItem = Find-CfbItem $Cfb $tableName 2
            if (-not $tableItem) { Stop-OfficeRescueParse 'DocTable' ('Thiếu stream {0} mà FIB tham chiếu.' -f $tableName) }
            if (-not $result.Encrypted) {
                $table = Read-CfbStream $Cfb $tableItem
                $fcClx = Get-CfbU32 $fib 418; $lcbClx = Get-CfbU32 $fib 422
                if ($lcbClx -lt 5 -or $fcClx + $lcbClx -gt $table.Length) { Stop-OfficeRescueParse 'DocClx' ('CLX (bảng piece) nằm ngoài stream {0}.' -f $tableName) }
                $position = $fcClx; $end = $fcClx + $lcbClx; $steps = 0
                while ($position -lt $end -and $table[$position] -eq 0x01) {
                    $steps++; if ($steps -gt 100000) { Stop-OfficeRescueParse 'LimitExceeded' 'CLX có quá nhiều Prc.' }
                    if ($position + 3 -gt $end) { Stop-OfficeRescueParse 'DocClx' 'CLX: Prc bị cắt cụt.' }
                    $cb = [int][BitConverter]::ToInt16($table, [int]($position + 1))
                    if ($cb -lt 0 -or $position + 3 + $cb -gt $end) { Stop-OfficeRescueParse 'DocClx' 'CLX: Prc vượt biên.' }
                    $position += 3 + $cb
                }
                if ($position -ge $end -or $table[$position] -ne 0x02) { Stop-OfficeRescueParse 'DocClx' 'CLX thiếu Pcdt.' }
                $lcbPcd = Get-CfbU32 $table ($position + 1)
                if ($lcbPcd -lt 16 -or (($lcbPcd - 4) % 12) -ne 0 -or $position + 5 + $lcbPcd -gt $end) { Stop-OfficeRescueParse 'DocClx' 'CLX: PlcPcd có kích thước không hợp lệ.' }
                $fcDop = Get-CfbU32 $fib 402; $lcbDop = Get-CfbU32 $fib 406
                if ($lcbDop -gt 0 -and $fcDop + $lcbDop -gt $table.Length) { Stop-OfficeRescueParse 'DocDop' ('DOP nằm ngoài stream {0}.' -f $tableName) }
                $table = $null
            }
            $Findings.Add((New-OfficeRescueFinding Document Info 'Doc.Structure' ('FIB hợp lệ (nFib 0x{0:X4}), bảng {1}, CLX / DOP trong biên.' -f $nFib, $tableName)))
        }
    } catch {
        $parseError = Get-OfficeRescueParseError $_
        $Findings.Add((New-OfficeRescueFinding Document $(if ($parseError.Limit) { 'Limit' } else { 'Structure' }) ('Doc.' + $parseError.Code) $parseError.Message))
        $complete = $false
    }
    $macros = Find-CfbItem $Cfb 'Macros' 1
    if ($macros) {
        if (Find-CfbItem $Cfb 'Macros/VBA' 1) { if (-not (Get-OfficeRescueVbaProject $Cfb 'Macros/VBA' 'Macros/VBA' $Findings)) { $complete = $false } }
        else { $Findings.Add((New-OfficeRescueFinding Document Structure 'Doc.MacrosStorage' 'Có storage Macros nhưng thiếu VBA.')); $complete = $false }
    }
    Get-OfficeRescueCfbObjects $Cfb 'ObjectPool' 'ObjectPool' $Findings
    $result.Complete = $complete -and $result.Supported
    return $result
}

function Get-OfficeRescueXlsInspection($Cfb, [Collections.Generic.List[object]]$Findings) {
    # MS-XLS: BIFF record boundaries, globals / sheet substreams (BOF/EOF), BoundSheet8 offsets,
    # FilePass, macro-sheet / VBA indicators, Auto_Open names and SupBook external references.
    $result = @{ Format = 'xls'; Description = 'Excel 97–2003 (.xls, BIFF8)'; Supported = $false; Complete = $false; Encrypted = $false }
    $complete = $true
    $stream = Find-CfbItem $Cfb 'Workbook' 2
    if (-not $stream) { $stream = Find-CfbItem $Cfb 'Book' 2 }
    try {
        $data = Read-CfbStream $Cfb $stream
        if ($data.Length -lt 8 -or (Get-CfbU16 $data 0) -ne 0x0809) { Stop-OfficeRescueParse 'BiffBof' ('Stream {0} không bắt đầu bằng BOF.' -f $stream.Name) }
        $version = Get-CfbU16 $data 4
        if ($version -eq 0x0600) { $result.Supported = $true }
        elseif ($version -eq 0x0500) {
            $result.Description = 'Excel 5.0 / 95 (.xls, BIFF5)'
            $Findings.Add((New-OfficeRescueFinding Document Limit 'Xls.Version' 'BIFF5 (Excel 5.0 / 95): chỉ kiểm tra biên record và substream, chưa kiểm tra tên tự chạy / tham chiếu ngoài.'))
            $complete = $false
        } else { Stop-OfficeRescueParse 'BiffVersion' ('Phiên bản BIFF 0x{0:X4} chưa được hỗ trợ.' -f $version) }
        $bofOffsets = New-Object 'Collections.Generic.HashSet[long]'
        $sheets = New-Object 'Collections.Generic.List[object]'
        $position = [long]0; $records = 0; $depth = 0; $substreams = 0; $inGlobals = $false
        $autoOpen = 0; $external = 0; $macroBof = 0; $connections = 0
        while ($position -lt $data.Length) {
            if ($depth -eq 0 -and $substreams -gt 0) {
                $rest = $data.Length - $position; $zero = $true
                for ($k = $position; $k -lt $data.Length -and $k -lt $position + 4096; $k++) { if ($data[$k] -ne 0) { $zero = $false; break } }
                if ($zero -and $rest -le 4096) { break }
            }
            if ($position + 4 -gt $data.Length) { Stop-OfficeRescueParse 'BiffRecord' ('Header record bị cắt cụt tại offset {0}.' -f $position) }
            $type = Get-CfbU16 $data $position; $length = Get-CfbU16 $data ($position + 2)
            if ($length -gt 8224) { Stop-OfficeRescueParse 'BiffRecord' ('Record 0x{0:X4} tại offset {1} dài {2} byte (> 8224).' -f $type, $position, $length) }
            if ($position + 4 + $length -gt $data.Length) { Stop-OfficeRescueParse 'BiffRecord' ('Record 0x{0:X4} tại offset {1} vượt cuối stream.' -f $type, $position) }
            $records++
            if ($records -gt $script:OfficeRescueLimits.MaxBiffRecords) { Stop-OfficeRescueParse 'LimitExceeded' 'Workbook có quá nhiều record.' }
            $body = $position + 4
            if ($depth -eq 0 -and $type -ne 0x0809) { Stop-OfficeRescueParse 'BiffSubstream' ('Record 0x{0:X4} nằm ngoài substream (offset {1}).' -f $type, $position) }
            if ($type -eq 0x0809) {
                if ($length -lt 4) { Stop-OfficeRescueParse 'BiffBof' 'BOF quá ngắn.' }
                if ($depth -eq 0) { [void]$bofOffsets.Add($position); $substreams++; $inGlobals = ($substreams -eq 1) }
                if ((Get-CfbU16 $data ($body + 2)) -eq 0x0040) { $macroBof++ }
                $depth++
                if ($depth -gt 8) { Stop-OfficeRescueParse 'BiffSubstream' 'Substream lồng quá sâu.' }
            } elseif ($type -eq 0x000A) {
                $depth--
                if ($depth -eq 0) { $inGlobals = $false }
            } elseif ($inGlobals -and $depth -eq 1) {
                switch ($type) {
                    0x002F {
                        $result.Encrypted = $true; $complete = $false
                        $Findings.Add((New-OfficeRescueFinding Document Limit 'Xls.Encrypted' 'Workbook được mã hoá (FilePass). Không giải mã nên không kiểm tra được phần còn lại.'))
                    }
                    0x0085 {
                        if ($length -lt 8) { Stop-OfficeRescueParse 'BiffBoundSheet' 'BoundSheet quá ngắn.' }
                        $sheets.Add([pscustomobject]@{ Offset = (Get-CfbU32 $data $body); Hidden = [int]($data[$body + 4] -band 3); Kind = [int]$data[$body + 5] })
                    }
                    0x0018 {
                        if ($result.Supported -and $length -ge 15) {
                            $nameFlags = Get-CfbU16 $data $body; $cch = [int]$data[$body + 3]
                            $high = ($data[$body + 14] -band 1) -eq 1
                            if (($nameFlags -band 0x0020) -ne 0) {
                                $code = if ($high) { Get-CfbU16 $data ($body + 15) } else { [long]$data[$body + 15] }
                                if ($code -eq 1) { $autoOpen++ }
                            } elseif ($cch -gt 0) {
                                $bytes = if ($high) { 2 * $cch } else { $cch }
                                if (15 + $bytes -le $length) {
                                    $name = if ($high) { [Text.Encoding]::Unicode.GetString($data, [int]($body + 15), $bytes) } else { [Text.Encoding]::GetEncoding(28591).GetString($data, [int]($body + 15), $bytes) }
                                    if ($name -match '^Auto_Open') { $autoOpen++ }
                                }
                            }
                        }
                    }
                    0x01AE {
                        if ($result.Supported -and $length -ge 4) {
                            $cch = Get-CfbU16 $data ($body + 2)
                            if ($cch -ne 0x0401 -and $cch -ne 0x3A01) { $external++ }
                        }
                    }
                    0x0876 { $connections++ }
                }
            }
            if ($depth -lt 0) { Stop-OfficeRescueParse 'BiffSubstream' ('EOF thừa tại offset {0}.' -f $position) }
            $position = $body + $length
            if ($result.Encrypted) { break }
        }
        if (-not $result.Encrypted) {
            if ($depth -ne 0) { Stop-OfficeRescueParse 'BiffSubstream' 'Substream không có EOF tương ứng (thiếu / cắt cụt).' }
            if (-not $sheets.Count) { Stop-OfficeRescueParse 'BiffBoundSheet' 'Workbook không có sheet (BoundSheet).' }
            foreach ($sheet in $sheets) { if (-not $bofOffsets.Contains([long]$sheet.Offset)) { Stop-OfficeRescueParse 'BiffBoundSheet' ('BoundSheet trỏ tới offset {0} không phải đầu substream.' -f $sheet.Offset) } }
            if ($substreams -ne $sheets.Count + 1) { Stop-OfficeRescueParse 'BiffSubstream' ('Số substream ({0}) không khớp số sheet ({1}).' -f ($substreams - 1), $sheets.Count) }
        }
        $macroSheets = @($sheets | Where-Object { $_.Kind -eq 1 })
        $vbaSheets = @($sheets | Where-Object { $_.Kind -eq 6 })
        if ($macroSheets.Count -or $macroBof) {
            $Findings.Add((New-OfficeRescueFinding Document Info 'Xls.MacroSheet' ('Có {0} macro sheet Excel 4.0 (XLM). Chỉ có macro sheet không có nghĩa là độc hại.' -f [Math]::Max($macroSheets.Count, $macroBof))))
            $veryHidden = @($macroSheets | Where-Object { $_.Hidden -eq 2 }).Count
            if ($veryHidden) { $Findings.Add((New-OfficeRescueFinding Document Review 'Xls.HiddenMacroSheet' ('Có {0} macro sheet bị ẩn sâu (very hidden): không hiện trong Excel, thường dùng để giấu macro XLM.' -f $veryHidden))) }
        }
        if ($vbaSheets.Count) { $Findings.Add((New-OfficeRescueFinding Document Info 'Xls.ModuleSheet' ('Có {0} sheet module VBA kiểu Excel 5.' -f $vbaSheets.Count))) }
        if ($autoOpen) { $Findings.Add((New-OfficeRescueFinding Document Review 'Xls.AutoOpenName' 'Workbook định nghĩa tên Auto_Open: macro chạy tự động khi mở nếu macro được bật.')) }
        if ($external) { $Findings.Add((New-OfficeRescueFinding Document Info 'Xls.ExternalWorkbook' ('Có {0} liên kết tới workbook ngoài (SupBook). Không mở / không cập nhật liên kết; liên kết hỏng có thể làm Excel chậm khi mở.' -f $external))) }
        if ($connections) { $Findings.Add((New-OfficeRescueFinding Document Info 'Xls.DataConnection' ('Có {0} kết nối dữ liệu ngoài (DCONN).' -f $connections))) }
        if ($result.Supported -and -not $result.Encrypted) {
            $Findings.Add((New-OfficeRescueFinding Document Info 'Xls.Structure' ('BIFF8 hợp lệ: {0} record, {1} sheet, BOF / EOF cân bằng.' -f $records, $sheets.Count)))
        }
    } catch {
        $parseError = Get-OfficeRescueParseError $_
        $Findings.Add((New-OfficeRescueFinding Document $(if ($parseError.Limit) { 'Limit' } else { 'Structure' }) ('Xls.' + $parseError.Code) $parseError.Message))
        $complete = $false
    }
    if (Find-CfbItem $Cfb '_VBA_PROJECT_CUR' 1) {
        if (Find-CfbItem $Cfb '_VBA_PROJECT_CUR/VBA' 1) { if (-not (Get-OfficeRescueVbaProject $Cfb '_VBA_PROJECT_CUR/VBA' '_VBA_PROJECT_CUR/VBA' $Findings)) { $complete = $false } }
        else { $Findings.Add((New-OfficeRescueFinding Document Structure 'Xls.VbaStorage' 'Có _VBA_PROJECT_CUR nhưng thiếu VBA.')); $complete = $false }
    }
    $objects = @($Cfb.Items | Where-Object { $_.Type -eq 1 -and $_.Depth -eq 0 -and $_.Name -like 'MBD*' })
    if ($objects.Count) {
        $Findings.Add((New-OfficeRescueFinding Document Info 'Ole.Embedded' ('Có {0} đối tượng OLE nhúng (MBD*). Không kích hoạt, không trích xuất.' -f $objects.Count) ((@($objects | Select-Object -First 20 | ForEach-Object Name)) -join ', ')))
    }
    $result.Complete = $complete -and $result.Supported
    return $result
}

function Get-OfficeRescueCfbInspection([byte[]]$Bytes, [hashtable]$Budget, [Collections.Generic.List[object]]$Findings) {
    # Identify the legacy format by its streams, never by extension.
    $result = @{ Format = 'cfb'; Description = 'OLE Compound File (không rõ ứng dụng)'; Container = $false; Supported = $false; Complete = $false; Encrypted = $false }
    try { $cfb = Read-OfficeRescueCfb $Bytes $Budget 'CFB' }
    catch {
        $parseError = Get-OfficeRescueParseError $_
        $Findings.Add((New-OfficeRescueFinding Document $(if ($parseError.Limit) { 'Limit' } else { 'Structure' }) ('Cfb.' + $parseError.Code) ('Vỏ CFB lỗi: ' + $parseError.Message)))
        return $result
    }
    $result.Container = $true
    $streams = @($cfb.Items | Where-Object Type -eq 2).Count; $storages = @($cfb.Items | Where-Object Type -eq 1).Count
    $Findings.Add((New-OfficeRescueFinding Document Info 'Cfb.Container' ('Vỏ CFB v{0} hợp lệ: {1} stream, {2} storage.' -f $cfb.Major, $streams, $storages) ((@($cfb.Items | Where-Object Depth -eq 0 | Select-Object -First 30 | ForEach-Object { Format-CfbName $_.Path })) -join ', ')))
    foreach ($note in $cfb.Notes) { $Findings.Add((New-OfficeRescueFinding Document Info 'Cfb.Note' $note)) }
    if ((Find-CfbItem $cfb 'EncryptionInfo' 2) -and (Find-CfbItem $cfb 'EncryptedPackage' 2)) {
        $result.Format = 'ooxml-encrypted'; $result.Description = 'Tài liệu Office mới được mã hoá bằng mật khẩu (EncryptedPackage)'; $result.Encrypted = $true
        $Findings.Add((New-OfficeRescueFinding Document Limit 'Ooxml.Encrypted' 'Tài liệu được bảo vệ bằng mật khẩu (Agile / Standard Encryption). Không giải mã nên không kiểm tra được nội dung.'))
        return $result
    }
    if (Find-CfbItem $cfb 'WordDocument' 2) { $inner = Get-OfficeRescueDocInspection $cfb $Findings }
    elseif ((Find-CfbItem $cfb 'Workbook' 2) -or (Find-CfbItem $cfb 'Book' 2)) { $inner = Get-OfficeRescueXlsInspection $cfb $Findings }
    else {
        if (Find-CfbItem $cfb 'PowerPoint Document' 2) { $result.Description = 'PowerPoint 97–2003 (.ppt)' }
        $Findings.Add((New-OfficeRescueFinding Document Limit 'Cfb.Unsupported' ('Chỉ kiểm tra được vỏ CFB: {0} chưa được hỗ trợ kiểm tra nội dung.' -f $result.Description)))
        return $result
    }
    foreach ($key in 'Format','Description','Supported','Complete','Encrypted') { $result[$key] = $inner[$key] }
    return $result
}
