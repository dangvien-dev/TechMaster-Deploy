# Kiểm thử tools/Ask-Ollama.ps1 + tools/Ollama.Core.ps1 trên Windows PowerShell 5.1.
# Không cần Ollama thật: HTTP được thay bằng fixture TCP chạy trên 127.0.0.1 (port ngẫu nhiên).
# Không đổi cấu hình máy: proxy chỉ được giả lập trong process (DefaultWebProxy + biến môi trường process).
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'Ollama.Core.ps1')
$ask = Join-Path $PSScriptRoot 'Ask-Ollama.ps1'

$headSha = (& git -C $root rev-parse HEAD 2>$null)
Write-Host ("PowerShell {0} ({1}), CLR {2}, {3}" -f $PSVersionTable.PSVersion, $PSVersionTable.PSEdition, $PSVersionTable.CLRVersion, [Environment]::OSVersion.VersionString)
Write-Host "HEAD: $headSha"

$script:passes = 0
$script:failures = New-Object System.Collections.Generic.List[string]
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { $script:passes++; Write-Host "PASS: $Name" }
    else { $script:failures.Add("$Name $Detail"); Write-Host "FAIL: $Name $Detail" -ForegroundColor Red }
}
function Get-ErrorText([scriptblock]$Block) {
    try { & $Block | Out-Null; $null } catch { $_.Exception.Message }
}
# So sánh theo ngữ nghĩa: .NET Framework ghi IPv6 trong Uri ở dạng đầy đủ (0000:...:0001).
function Format-Endpoint([Uri]$Uri) {
    $ip = [Net.IPAddress]::Parse($Uri.DnsSafeHost)
    $h = if ($ip.AddressFamily -eq [Net.Sockets.AddressFamily]::InterNetworkV6) { "[$ip]" } else { "$ip" }
    if ($Uri.AbsolutePath -ne '/' -or $Uri.Query -or $Uri.Fragment -or $Uri.UserInfo) { return "unexpected:$($Uri.OriginalString)" }
    "{0}://{1}:{2}/" -f $Uri.Scheme, $h, $Uri.Port
}
function Has([string]$Text, [string]$Part) { $null -ne $Text -and $Text.Contains($Part) }

$fixtureScript = @'
param($listener, $state)
while ($true) {
    try { $client = $listener.AcceptTcpClient() } catch { break }
    try {
        $state.Connections++
        $stream = $client.GetStream()
        $stream.ReadTimeout = 5000
        $head = New-Object System.IO.MemoryStream
        $one = New-Object byte[] 1
        while ($true) {
            $n = $stream.Read($one, 0, 1)
            if ($n -le 0) { break }
            $head.WriteByte($one[0])
            $a = $head.GetBuffer(); $l = [int]$head.Length
            if ($l -ge 4 -and $a[$l - 4] -eq 13 -and $a[$l - 3] -eq 10 -and $a[$l - 2] -eq 13 -and $a[$l - 1] -eq 10) { break }
        }
        $headText = [Text.Encoding]::ASCII.GetString($head.ToArray())
        $len = 0
        if ($headText -match '(?im)^Content-Length:\s*(\d+)') { $len = [int]$Matches[1] }
        $body = New-Object byte[] $len
        $off = 0
        while ($off -lt $len) { $n = $stream.Read($body, $off, $len - $off); if ($n -le 0) { break }; $off += $n }
        [void]$state.Requests.Add([pscustomobject]@{ Head = $headText; Body = [Text.Encoding]::UTF8.GetString($body, 0, $off) })
        $sc = $state.Scenario
        if ($sc.HangSeconds) { Start-Sleep -Seconds $sc.HangSeconds; continue }
        $payload = [Text.Encoding]::UTF8.GetBytes([string]$sc.Body)
        $text = "HTTP/1.1 $($sc.Status)`r`nContent-Type: application/json; charset=utf-8`r`nContent-Length: $($payload.Length)`r`nConnection: close`r`n"
        if ($sc.ExtraHeader) { $text += "$($sc.ExtraHeader)`r`n" }
        $text += "`r`n"
        $hb = [Text.Encoding]::ASCII.GetBytes($text)
        $stream.Write($hb, 0, $hb.Length)
        $stream.Write($payload, 0, $payload.Length)
        $stream.Flush()
    } catch {
        $state.LastError = $_.Exception.Message
    } finally { $client.Close() }
}
'@

$script:fixtures = New-Object System.Collections.Generic.List[object]
function Start-Fixture([hashtable]$Scenario) {
    $listener = New-Object Net.Sockets.TcpListener([Net.IPAddress]::Loopback, 0)
    $listener.Start()
    $state = [hashtable]::Synchronized(@{ Connections = 0; Requests = (New-Object System.Collections.ArrayList); Scenario = $Scenario; LastError = $null })
    $ps = [powershell]::Create()
    [void]$ps.AddScript($fixtureScript).AddArgument($listener).AddArgument($state)
    $handle = $ps.BeginInvoke()
    $f = [pscustomobject]@{ Listener = $listener; State = $state; PS = $ps; Handle = $handle; Port = $listener.LocalEndpoint.Port }
    $script:fixtures.Add($f)
    $f
}
function Stop-Fixture($F) {
    try { $F.Listener.Stop() } catch { }
    try { $F.PS.Stop() } catch { }
    try { $F.PS.Dispose() } catch { }
}

Add-Type -TypeDefinition @'
public class TmAlwaysProxy : System.Net.IWebProxy {
    private readonly System.Uri _proxy;
    public TmAlwaysProxy(System.Uri proxy) { _proxy = proxy; }
    public System.Net.ICredentials Credentials { get; set; }
    public System.Uri GetProxy(System.Uri destination) { return _proxy; }
    public bool IsBypassed(System.Uri host) { return false; }
}
'@

$temp = Join-Path ([IO.Path]::GetTempPath()) ('tm-ollama-' + [guid]::NewGuid().ToString('N'))
$oldProxy = [Net.WebRequest]::DefaultWebProxy
$envNames = 'HTTP_PROXY', 'HTTPS_PROXY', 'ALL_PROXY', 'NO_PROXY'
$envBackup = @{}
foreach ($n in $envNames) { $envBackup[$n] = [Environment]::GetEnvironmentVariable($n, 'Process') }
try {
    New-Item -ItemType Directory -Path $temp | Out-Null

    # ---------- 1. Chuẩn hóa địa chỉ và ranh giới loopback ----------
    $accept = @(
        @('localhost', 'http://127.0.0.1:11434/'),
        @('LOCALHOST', 'http://127.0.0.1:11434/'),
        @('localhost:8080', 'http://127.0.0.1:8080/'),
        @('http://localhost:11434', 'http://127.0.0.1:11434/'),
        @('127.0.0.1', 'http://127.0.0.1:11434/'),
        @('127.0.0.1:11434', 'http://127.0.0.1:11434/'),
        @('http://127.0.0.1:11434/', 'http://127.0.0.1:11434/'),
        @(' http://127.0.0.1:8080 ', 'http://127.0.0.1:8080/'),
        @('::1', 'http://[::1]:11434/'),
        @('[::1]', 'http://[::1]:11434/'),
        @('[::1]:8080', 'http://[::1]:8080/'),
        @('http://[::1]:11434', 'http://[::1]:11434/'),
        @('0.0.0.0', 'http://127.0.0.1:11434/'),
        @('0.0.0.0:8080', 'http://127.0.0.1:8080/'),
        @('http://0.0.0.0:11434', 'http://127.0.0.1:11434/'),
        @('::', 'http://[::1]:11434/'),
        @('[::]', 'http://[::1]:11434/'),
        @('[::]:11434', 'http://[::1]:11434/'),
        @('https://127.0.0.1:8443', 'https://127.0.0.1:8443/')
    )
    foreach ($case in $accept) {
        $got = $null
        $err = Get-ErrorText { $script:resolved = Resolve-OllamaEndpoint $case[0] }
        if (-not $err) { $got = Format-Endpoint $script:resolved }
        Check "endpoint accept '$($case[0])' -> $($case[1])" ($got -ceq $case[1]) "got='$got' err='$err'"
    }

    $reject = @(
        '', '   ', 'http://', 'ftp://127.0.0.1', 'file:///C:/x', 'not a url',
        'http://127.0.0.1:99999', 'http://127.0.0.1:0', 'http://127.0.0.1:', 'http://127.0.0.1:abc',
        'http://user:pw@127.0.0.1:11434', 'http://127.0.0.1:11434/api', 'http://127.0.0.1:11434/?x=1', 'http://127.0.0.1:11434/#f',
        '192.168.1.10', '192.168.1.10:11434', 'http://10.0.0.5:11434', '8.8.8.8', '169.254.1.1',
        '2001:db8::1', '[2001:db8::1]', 'http://[fe80::1]:11434', '[::ffff:192.168.1.10]',
        'example.com', 'http://ollama.example.com:11434', 'localhost.example.com', 'http://127.0.0.1.nip.io:11434'
    )
    $script:transportCalls = 0
    $countingTransport = { param($u, $j, $t) $script:transportCalls++; [pscustomobject]@{ Status = 200; Body = '{"response":"x"}' } }
    foreach ($bad in $reject) {
        $script:transportCalls = 0
        $err = Get-ErrorText { Invoke-AskOllama -Prompt 'p' -Model 'm' -Url $bad -Transport $countingTransport }
        Check "endpoint reject '$bad' without HTTP call" ([bool]$err -and $script:transportCalls -eq 0) "err='$err' calls=$($script:transportCalls)"
    }
    $script:transportCalls = 0
    $out = Invoke-AskOllama -Prompt 'p' -Model 'm' -Url 'localhost' -Transport $countingTransport
    Check 'accepted endpoint reaches transport exactly once' ($out -ceq 'x' -and $script:transportCalls -eq 1)

    foreach ($u in 'http://192.0.2.1:11434/', 'http://localhost:11434/', 'http://example.com/') {
        $err = Get-ErrorText { New-OllamaWebRequest -BaseUri ([Uri]$u) -TimeoutSec 1 }
        Check "transport refuses non-IP-loopback base '$u'" (Has $err 'loopback') "err='$err'"
    }

    $req = New-OllamaWebRequest -BaseUri (Resolve-OllamaEndpoint '127.0.0.1:11434') -TimeoutSec 7
    Check 'request bypasses every proxy (Proxy = null)' ($null -eq $req.Proxy)
    Check 'request does not follow redirects' (-not $req.AllowAutoRedirect)
    Check 'request target is /api/generate on 127.0.0.1' ($req.RequestUri.AbsoluteUri -ceq 'http://127.0.0.1:11434/api/generate')
    Check 'request timeouts follow -TimeoutSec' ($req.Timeout -eq 7000 -and $req.ReadWriteTimeout -eq 7000)

    # ---------- 2. Ghép prompt, file, pipeline, UTF-8 ----------
    $f1 = Join-Path $temp 'lỗi-máy-in.txt'
    $f2 = Join-Path $temp 'nhật ký.log'
    [IO.File]::WriteAllText($f1, "Lỗi: không kết nối được máy in`n", (New-Object Text.UTF8Encoding($true)))
    [IO.File]::WriteAllText($f2, "Dòng hai — ổn định ✓ 😀`n", (New-Object Text.UTF8Encoding($false)))
    $prompt = Get-OllamaPrompt -Prompt 'Tóm tắt' -Path @($f1, $f2) -InputText "dòng A`ndòng B"
    $i1 = $prompt.IndexOf('Lỗi: không kết nối được máy in'); $i2 = $prompt.IndexOf('Dòng hai — ổn định ✓ 😀'); $i3 = $prompt.IndexOf("dòng A`ndòng B")
    Check 'prompt keeps both files (BOM and no BOM) and pipeline text in order' ($prompt.StartsWith('Tóm tắt') -and $i1 -gt 0 -and $i2 -gt $i1 -and $i3 -gt $i2) "i=$i1,$i2,$i3"
    Check 'prompt does not keep a BOM character' (-not $prompt.Contains([string][char]0xFEFF))

    $json = New-OllamaRequestBody -Model 'qwen' -System 'Hệ thống tiếng Việt' -Prompt $prompt -ContextSize 4096
    Check 'request body is pure ASCII' ($json -notmatch '[^\x00-\x7F]')
    $obj = $json | ConvertFrom-Json
    Check 'request body round-trips Vietnamese prompt exactly' ($obj.prompt -ceq $prompt)
    Check 'request body round-trips system/model/options' ($obj.system -ceq 'Hệ thống tiếng Việt' -and $obj.model -ceq 'qwen' -and $obj.stream -eq $false -and $obj.options.num_ctx -eq 4096)

    $script:transportCalls = 0
    $missing = Join-Path $temp 'khong-ton-tai.txt'
    $err = Get-ErrorText { Invoke-AskOllama -Prompt 'p' -Model 'm' -Url '127.0.0.1' -Path @($f1, $missing) -Transport $countingTransport }
    Check 'missing file fails before HTTP call' ((Has $err 'Không tìm thấy file') -and $script:transportCalls -eq 0) "err='$err'"
    $err = Get-ErrorText { Invoke-AskOllama -Prompt 'p' -Model 'm' -Url '127.0.0.1' -Path $temp -Transport $countingTransport }
    Check 'directory path is rejected before HTTP call' ((Has $err 'Không tìm thấy file') -and $script:transportCalls -eq 0) "err='$err'"
    $err = Get-ErrorText { Invoke-AskOllama -Prompt 'p' -Model 'm' -Url '192.168.1.10' -Path $missing -Transport $countingTransport }
    Check 'non-local endpoint is rejected before reading files' (Has $err 'Chỉ cho phép Ollama local') "err='$err'"

    # ---------- 3. Phân tích phản hồi ----------
    Check 'response field is returned' ((ConvertFrom-OllamaResponse -Status 200 -Body '{"response":"Xin chào"}') -ceq 'Xin chào')
    $cases = @(
        @(200, 'not json', 'không phải JSON'),
        @(200, '', 'không phải JSON'),
        @(200, '{"done":true}', "thiếu trường 'response'"),
        @(200, '[1,2]', "thiếu trường 'response'"),
        @(404, '{"error":"model \"x\" not found"}', 'HTTP 404: model "x" not found'),
        @(500, 'oops', 'HTTP 500'),
        @(302, '', 'HTTP 302')
    )
    foreach ($c in $cases) {
        $err = Get-ErrorText { ConvertFrom-OllamaResponse -Status $c[0] -Body $c[1] }
        Check "response HTTP $($c[0]) '$($c[1])' is rejected" (Has $err $c[2]) "err='$err'"
    }

    # ---------- 4. Chạy thật Ask-Ollama.ps1 qua HTTP loopback, có proxy giả trong process ----------
    $ok = Start-Fixture @{ Status = '200 OK'; Body = '{"model":"qwen-test","response":"Xin chào từ fixture","done":true}' }
    $proxy = Start-Fixture @{ Status = '502 Bad Gateway'; Body = '{"error":"proxy"}' }
    $proxyUri = [Uri]"http://127.0.0.1:$($proxy.Port)/"

    function Invoke-ControlRequest([string]$Target) {
        $c = [Net.HttpWebRequest][Net.WebRequest]::Create($Target)
        $c.Proxy = New-Object TmAlwaysProxy($proxyUri)
        $c.Timeout = 5000
        $c.KeepAlive = $false
        try { $r = $c.GetResponse(); $st = [int]$r.StatusCode; $r.Close(); $st }
        catch {
            $ex = $_.Exception; while ($ex -and $ex -isnot [Net.WebException]) { $ex = $ex.InnerException }
            if ($ex -and $ex.Response) { $st = [int]$ex.Response.StatusCode; $ex.Response.Close(); $st } else { -1 }
        }
    }
    # Đối chứng 1 (bắt buộc): proxy giả thực sự nhận request khi .NET dùng nó (đích không phải loopback,
    # 192.0.2.1 là TEST-NET, không bao giờ được kết nối trực tiếp vì proxy giả trả lời thay).
    $st = Invoke-ControlRequest 'http://192.0.2.1/control'
    $proxyHead = if ($proxy.State.Requests.Count) { $proxy.State.Requests[0].Head } else { '' }
    Check 'control: fake proxy intercepts requests routed through it' ($st -eq 502 -and $proxy.State.Connections -eq 1 -and $proxyHead.StartsWith('GET http://192.0.2.1/control')) "status=$st proxy=$($proxy.State.Connections) head='$proxyHead'"
    # Đối chứng 2 (thông tin): request loopback thường, không có Proxy = null, có đi qua proxy không.
    $ctl = Start-Fixture @{ Status = '200 OK'; Body = '{}' }
    $before = $proxy.State.Connections
    $st = Invoke-ControlRequest "http://127.0.0.1:$($ctl.Port)/control"
    $platformProxiesLoopback = $proxy.State.Connections -gt $before
    Write-Host "INFO: without Proxy = null, a loopback request with a non-bypassing IWebProxy went through the proxy: $platformProxiesLoopback (status=$st)"
    $proxyBase = $proxy.State.Connections

    [Net.WebRequest]::DefaultWebProxy = New-Object TmAlwaysProxy($proxyUri)
    foreach ($n in 'HTTP_PROXY', 'HTTPS_PROXY', 'ALL_PROXY') { [Environment]::SetEnvironmentVariable($n, $proxyUri.AbsoluteUri, 'Process') }
    [Environment]::SetEnvironmentVariable('NO_PROXY', $null, 'Process')

    $out = 'dòng A', 'dòng B' | & $ask -Prompt 'Tóm tắt' -Path $f1, $f2 -Url "127.0.0.1:$($ok.Port)" -Model 'qwen-test' -TimeoutSec 15
    Check 'Ask-Ollama.ps1 returns the UTF-8 response' ($out -ceq 'Xin chào từ fixture') "out='$out' fixtureErr='$($ok.State.LastError)'"
    Check 'request reached loopback target directly, never the proxy' ($ok.State.Requests.Count -eq 1 -and $proxy.State.Connections -eq $proxyBase) "target=$($ok.State.Requests.Count) proxy=$($proxy.State.Connections)"
    if ($ok.State.Requests.Count -ge 1) {
        $sent = $ok.State.Requests[0]
        Check 'wire: POST /api/generate with Host 127.0.0.1' ($sent.Head.StartsWith('POST /api/generate HTTP/1.1') -and $sent.Head -match "(?im)^Host:\s*127\.0\.0\.1:$($ok.Port)\s*$") $sent.Head
        Check 'wire: no Expect: 100-continue' ($sent.Head -notmatch '(?im)^Expect:')
        Check 'wire: body is pure ASCII' ($sent.Body -notmatch '[^\x00-\x7F]')
        $wire = $sent.Body | ConvertFrom-Json
        $wp = [string]$wire.prompt
        Check 'wire: prompt has Vietnamese prompt, both files and pipeline lines' ((Has $wp 'Tóm tắt') -and (Has $wp 'Lỗi: không kết nối được máy in') -and (Has $wp 'Dòng hai — ổn định ✓ 😀') -and (Has $wp "dòng A`ndòng B"))
        Check 'wire: model and stream=false' ($wire.model -ceq 'qwen-test' -and $wire.stream -eq $false)
    }

    $out = & $ask -Prompt 'Xin chào' -Url "http://localhost:$($ok.Port)" -Model 'qwen-test' -TimeoutSec 15
    Check 'localhost maps to 127.0.0.1 and still bypasses proxy' ($out -ceq 'Xin chào từ fixture' -and $ok.State.Requests.Count -eq 2 -and $proxy.State.Connections -eq $proxyBase)

    $before = $ok.State.Connections
    $err = Get-ErrorText { & $ask -Prompt 'p' -Path $missing -Url "127.0.0.1:$($ok.Port)" -Model 'm' }
    Check 'wrapper: missing file never sends a request' ((Has $err 'Không tìm thấy file') -and $ok.State.Connections -eq $before) "err='$err'"
    $err = Get-ErrorText { & $ask -Prompt 'p' -Url 'http://192.168.1.10:11434' -Model 'm' -TimeoutSec 2 }
    Check 'wrapper: non-local endpoint is rejected' (Has $err 'Chỉ cho phép Ollama local') "err='$err'"
    $err = Get-ErrorText { & $ask -Prompt 'p' -Url 'ollama.example.com' -Model 'm' -TimeoutSec 2 }
    Check 'wrapper: DNS name is rejected' (Has $err 'không nhận tên miền') "err='$err'"
    Check 'proxy never received any request from the script' ($proxy.State.Connections -eq $proxyBase)

    $scenarios = @(
        @{ Name = 'malformed JSON'; Scenario = @{ Status = '200 OK'; Body = 'not json' }; Expect = 'không phải JSON' },
        @{ Name = 'missing response field'; Scenario = @{ Status = '200 OK'; Body = '{"done":true}' }; Expect = "thiếu trường 'response'" },
        @{ Name = 'Ollama error JSON'; Scenario = @{ Status = '404 Not Found'; Body = '{"error":"model \"qwen-test\" not found"}' }; Expect = 'HTTP 404: model "qwen-test" not found' },
        @{ Name = 'redirect is not followed'; Scenario = @{ Status = '302 Found'; Body = ''; ExtraHeader = 'Location: http://192.0.2.1/api/generate' }; Expect = 'HTTP 302' }
    )
    foreach ($s in $scenarios) {
        $f = Start-Fixture $s.Scenario
        $err = Get-ErrorText { & $ask -Prompt 'p' -Url "127.0.0.1:$($f.Port)" -Model 'qwen-test' -TimeoutSec 10 }
        Check "wrapper: $($s.Name)" ((Has $err $s.Expect) -and $f.State.Requests.Count -eq 1) "err='$err' requests=$($f.State.Requests.Count)"
        Stop-Fixture $f
    }

    $probe = New-Object Net.Sockets.TcpListener([Net.IPAddress]::Loopback, 0)
    $probe.Start(); $deadPort = $probe.LocalEndpoint.Port; $probe.Stop()
    $err = Get-ErrorText { & $ask -Prompt 'p' -Url "127.0.0.1:$deadPort" -Model 'm' -TimeoutSec 20 }
    Check 'wrapper: Ollama unavailable gives a clear error' (Has $err 'Không gọi được Ollama') "err='$err'"

    $hang = Start-Fixture @{ HangSeconds = 30 }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $err = Get-ErrorText { & $ask -Prompt 'p' -Url "127.0.0.1:$($hang.Port)" -Model 'm' -TimeoutSec 2 }
    $sw.Stop()
    Check 'wrapper: timeout is reported within the limit' ((Has $err 'Hết thời gian chờ') -and $sw.Elapsed.TotalSeconds -lt 15) "err='$err' elapsed=$([int]$sw.Elapsed.TotalSeconds)s"
} finally {
    [Net.WebRequest]::DefaultWebProxy = $oldProxy
    foreach ($n in $envNames) { [Environment]::SetEnvironmentVariable($n, $envBackup[$n], 'Process') }
    foreach ($f in $script:fixtures) { Stop-Fixture $f }
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Recurse -Force }
}

Write-Host ''
Write-Host "Ask-Ollama: $($script:passes) passed, $($script:failures.Count) failed (PowerShell $($PSVersionTable.PSVersion), HEAD $headSha)"
if ($script:failures.Count -gt 0) { throw "Ask-Ollama tests failed:`n - " + ($script:failures -join "`n - ") }
