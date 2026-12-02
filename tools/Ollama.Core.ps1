# Logic dùng chung cho tools/Ask-Ollama.ps1 và tools/Test-AskOllama.ps1.
# Ranh giới an toàn: chỉ gọi địa chỉ IP loopback (không phân giải DNS), bỏ qua mọi proxy,
# không theo chuyển hướng HTTP. Mọi kiểm tra địa chỉ chạy trước khi đọc file hoặc gửi request.

$script:OllamaDefaultPort = 11434

function Resolve-OllamaEndpoint {
    param([string]$Url)
    $raw = if ($null -eq $Url) { '' } else { $Url.Trim() }
    if (-not $raw) { throw 'Địa chỉ Ollama không hợp lệ: rỗng.' }
    if ($raw -notmatch '^[A-Za-z][A-Za-z0-9+.-]*://') {
        # OLLAMA_HOST thường là "127.0.0.1:11434", "0.0.0.0", "::1" (không có scheme).
        $bare = $null
        if ($raw.Contains(':') -and -not $raw.StartsWith('[') -and
            [Net.IPAddress]::TryParse($raw, [ref]$bare) -and
            $bare.AddressFamily -eq [Net.Sockets.AddressFamily]::InterNetworkV6) { $raw = "[$raw]" }
        $raw = "http://$raw"
    }
    $uri = $null
    if (-not [Uri]::TryCreate($raw, [UriKind]::Absolute, [ref]$uri)) { throw "Địa chỉ Ollama không hợp lệ: $Url" }
    if ($uri.Scheme -notin 'http', 'https') { throw "Địa chỉ Ollama không hợp lệ (chỉ http/https): $Url" }
    if ($uri.UserInfo) { throw "Địa chỉ Ollama không được chứa thông tin đăng nhập: $Url" }
    if ($uri.AbsolutePath -ne '/' -or $uri.Query -or $uri.Fragment) { throw "Địa chỉ Ollama chỉ gồm host và port: $Url" }

    $m = [regex]::Match($raw, '^[A-Za-z][A-Za-z0-9+.-]*://(?:\[[^\]]*\]|[^/:\[?#]*)(?<colon>:(?<port>[^/?#]*))?')
    $port = $script:OllamaDefaultPort
    if ($m.Groups['colon'].Success) {
        if ($m.Groups['port'].Value -notmatch '^\d{1,5}$' -or $uri.Port -lt 1 -or $uri.Port -gt 65535) {
            throw "Port Ollama không hợp lệ: $Url"
        }
        $port = $uri.Port
    }

    $hostName = $uri.DnsSafeHost
    if ($hostName -eq 'localhost') { $hostName = '127.0.0.1' }  # không phân giải DNS/hosts
    $ip = $null
    if (-not [Net.IPAddress]::TryParse($hostName, [ref]$ip)) {
        throw "Chỉ cho phép Ollama local (localhost/127.0.0.1/::1), không nhận tên miền: $Url"
    }
    # 0.0.0.0 / :: là địa chỉ bind của server; client gọi qua loopback tương ứng.
    if ($ip.Equals([Net.IPAddress]::Any)) { $ip = [Net.IPAddress]::Loopback }
    elseif ($ip.Equals([Net.IPAddress]::IPv6Any)) { $ip = [Net.IPAddress]::IPv6Loopback }
    if (-not [Net.IPAddress]::IsLoopback($ip)) {
        throw "Chỉ cho phép Ollama local (localhost/127.0.0.1/::1), nhận được: $Url"
    }
    $hostText = if ($ip.AddressFamily -eq [Net.Sockets.AddressFamily]::InterNetworkV6) { "[$($ip.ToString())]" } else { $ip.ToString() }
    [Uri]("{0}://{1}:{2}/" -f $uri.Scheme, $hostText, $port)
}

function Assert-OllamaLoopbackUri {
    param([Uri]$Uri)
    $ip = $null
    if (-not $Uri -or -not $Uri.IsAbsoluteUri -or -not [Net.IPAddress]::TryParse($Uri.DnsSafeHost, [ref]$ip) -or
        -not [Net.IPAddress]::IsLoopback($ip)) {
        throw "Từ chối gửi request tới địa chỉ không phải IP loopback: $Uri"
    }
}

function Get-OllamaPrompt {
    param([string]$Prompt, [string[]]$Path, [string]$InputText)
    $parts = New-Object System.Collections.Generic.List[string]
    $parts.Add($Prompt)
    foreach ($p in @($Path | Where-Object { $_ })) {
        if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { throw "Không tìm thấy file: $p" }
        $full = (Resolve-Path -LiteralPath $p).ProviderPath
        $text = [IO.File]::ReadAllText($full, [Text.Encoding]::UTF8)
        $parts.Add("`n--- FILE: $(Split-Path -Leaf $full) ---`n$text")
    }
    if ($InputText) { $parts.Add("`n--- INPUT ---`n$InputText") }
    $parts -join "`n"
}

function New-OllamaRequestBody {
    param([string]$Model, [string]$System, [string]$Prompt, [int]$ContextSize)
    $json = [ordered]@{
        model   = $Model
        system  = $System
        prompt  = $Prompt
        stream  = $false
        options = [ordered]@{ num_ctx = $ContextSize; temperature = 0.2 }
    } | ConvertTo-Json -Depth 4 -Compress
    # Escape ký tự ngoài ASCII thành \uXXXX: body thuần ASCII, không phụ thuộc bảng mã của PowerShell 5.1.
    [regex]::Replace($json, '[^\x00-\x7F]', { param($m) '\u{0:x4}' -f [int][char]$m.Value })
}

function New-OllamaWebRequest {
    param([Uri]$BaseUri, [int]$TimeoutSec)
    Assert-OllamaLoopbackUri $BaseUri
    $target = New-Object Uri($BaseUri, 'api/generate')
    Assert-OllamaLoopbackUri $target
    $req = [Net.HttpWebRequest][Net.WebRequest]::Create($target)
    $req.Method = 'POST'
    $req.ContentType = 'application/json; charset=utf-8'
    $req.Accept = 'application/json'
    $req.Proxy = $null              # không dùng proxy hệ thống / DefaultWebProxy: đi thẳng loopback
    $req.AllowAutoRedirect = $false # không để server chuyển hướng request ra ngoài
    $req.UseDefaultCredentials = $false
    $req.KeepAlive = $false
    $req.ServicePoint.Expect100Continue = $false
    $req.Timeout = $TimeoutSec * 1000
    $req.ReadWriteTimeout = $TimeoutSec * 1000
    $req
}

function Invoke-OllamaHttp {
    param([Uri]$BaseUri, [string]$Json, [int]$TimeoutSec)
    $req = New-OllamaWebRequest -BaseUri $BaseUri -TimeoutSec $TimeoutSec
    [byte[]]$bytes = [Text.Encoding]::ASCII.GetBytes($Json)
    $req.ContentLength = $bytes.Length

    $resp = $null
    try {
        $stream = $req.GetRequestStream()
        try { $stream.Write($bytes, 0, $bytes.Length) } finally { $stream.Dispose() }
        $resp = $req.GetResponse()
    } catch {
        $ex = $_.Exception
        while ($ex -and $ex -isnot [Net.WebException]) { $ex = $ex.InnerException }
        if ($ex -and $ex.Response) { $resp = $ex.Response }
        elseif ($ex -and $ex.Status -eq [Net.WebExceptionStatus]::Timeout) {
            throw "Hết thời gian chờ Ollama tại $BaseUri sau $TimeoutSec giây."
        } else {
            $detail = if ($ex) { "$($ex.Status): $($ex.Message)" } else { $_.Exception.Message }
            throw "Không gọi được Ollama tại $BaseUri. Kiểm tra 'ollama serve'. Chi tiết: $detail"
        }
    }
    try {
        $status = [int]$resp.StatusCode
        $reader = New-Object IO.StreamReader($resp.GetResponseStream(), [Text.Encoding]::UTF8)
        try { $text = $reader.ReadToEnd() }
        catch { throw "Hết thời gian chờ hoặc mất kết nối khi đọc phản hồi Ollama tại $BaseUri." }
        finally { $reader.Dispose() }
    } finally { $resp.Close() }
    [pscustomobject]@{ Status = $status; Body = $text }
}

function ConvertFrom-OllamaResponse {
    param([int]$Status, [string]$Body)
    $obj = $null
    if (-not [string]::IsNullOrWhiteSpace($Body)) {
        try { $obj = $Body | ConvertFrom-Json } catch { $obj = $null }
    }
    if ($Status -lt 200 -or $Status -ge 300) {
        $msg = if ($obj -and $obj.PSObject.Properties.Name -contains 'error') { $obj.error } else { 'không có chi tiết' }
        throw "Ollama trả về HTTP ${Status}: $msg"
    }
    if ($null -eq $obj) { throw "Phản hồi Ollama không phải JSON hợp lệ (HTTP $Status)." }
    if (@($obj.PSObject.Properties.Name) -notcontains 'response') {
        throw "Phản hồi Ollama thiếu trường 'response'."
    }
    [string]$obj.response
}

function Invoke-AskOllama {
    param(
        [string]$Prompt,
        [string[]]$Path,
        [string]$InputText,
        [string]$Model,
        [string]$Url,
        [string]$System,
        [int]$ContextSize = 16384,
        [int]$TimeoutSec = 600,
        [scriptblock]$Transport
    )
    if ([string]::IsNullOrWhiteSpace($Prompt)) { throw 'Thiếu -Prompt.' }
    if ([string]::IsNullOrWhiteSpace($Model)) { throw 'Thiếu -Model.' }
    if ($TimeoutSec -lt 1 -or $TimeoutSec -gt 3600) { throw 'TimeoutSec phải trong khoảng 1..3600.' }
    $base = Resolve-OllamaEndpoint $Url   # chặn địa chỉ ngoài trước khi đọc file hay gửi request
    $full = Get-OllamaPrompt -Prompt $Prompt -Path $Path -InputText $InputText
    $json = New-OllamaRequestBody -Model $Model -System $System -Prompt $full -ContextSize $ContextSize
    if (-not $Transport) { $Transport = { param($u, $j, $t) Invoke-OllamaHttp -BaseUri $u -Json $j -TimeoutSec $t } }
    $result = & $Transport $base $json $TimeoutSec
    ConvertFrom-OllamaResponse -Status $result.Status -Body $result.Body
}
