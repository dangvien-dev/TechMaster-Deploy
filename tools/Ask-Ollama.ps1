<#
.SYNOPSIS
    Gửi tác vụ tốn token (tóm tắt log, nháp CHANGELOG, dịch, rà soát sơ bộ) cho Ollama chạy local.
.EXAMPLE
    .\tools\Ask-Ollama.ps1 -Prompt 'Tóm tắt các lỗi chính' -Path .\build.log
.EXAMPLE
    git diff | .\tools\Ask-Ollama.ps1 -Prompt 'Viết nháp mục CHANGELOG tiếng Việt cho diff này'
.NOTES
    Công cụ dev, không thuộc gói cập nhật. Chỉ gọi tới máy local; không gửi dữ liệu ra ngoài.
    Kết quả là bản nháp: luôn kiểm tra lại trước khi đưa vào mã nguồn.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Prompt,
    [string[]]$Path,
    [Parameter(ValueFromPipeline)][string]$InputObject,
    [string]$Model = $(if ($env:OLLAMA_MODEL) { $env:OLLAMA_MODEL } else { 'qwen2.5-coder:14b' }),
    [string]$Url = $(if ($env:OLLAMA_HOST) { $env:OLLAMA_HOST } else { 'http://localhost:11434' }),
    [string]$System = 'Bạn là trợ lý kỹ thuật. Trả lời ngắn gọn bằng tiếng Việt; giữ nguyên thuật ngữ kỹ thuật, tên file, lệnh và code bằng tiếng Anh.',
    [int]$ContextSize = 16384,
    [int]$TimeoutSec = 600
)
begin {
    $ErrorActionPreference = 'Stop'
    $piped = New-Object System.Text.StringBuilder
}
process {
    if ($null -ne $InputObject) { [void]$piped.AppendLine($InputObject) }
}
end {
    # OLLAMA_HOST thường ở dạng "127.0.0.1:11434" hoặc "0.0.0.0" (không có scheme/port) -> chuẩn hóa.
    $raw = $Url.Trim()
    if ($raw -notmatch '^[a-zA-Z][a-zA-Z0-9+.-]*://') { $raw = "http://$raw" }
    $uri = $null
    if (-not [Uri]::TryCreate($raw, [UriKind]::Absolute, [ref]$uri) -or $uri.Scheme -notin 'http', 'https') {
        throw "Địa chỉ Ollama không hợp lệ: $Url"
    }
    $hostName = $uri.Host
    if ($hostName -in '0.0.0.0', '[::]', '::') { $hostName = '127.0.0.1' }  # địa chỉ bind của server, client gọi qua loopback
    $port = if ($raw -match '://(\[[^\]]*\]|[^/:\[]*):\d+') { $uri.Port } else { 11434 }
    $builder = New-Object UriBuilder($uri.Scheme, $hostName, $port)
    $uri = $builder.Uri
    if (-not $uri.IsLoopback) { throw "Chỉ cho phép Ollama local (localhost/127.0.0.1), nhận được: $Url" }
    $Url = $uri.GetLeftPart([UriPartial]::Authority)

    $parts = New-Object System.Collections.Generic.List[string]
    $parts.Add($Prompt)
    foreach ($p in $Path) {
        foreach ($item in (Resolve-Path -LiteralPath $p)) {
            $text = [IO.File]::ReadAllText($item.ProviderPath, [Text.Encoding]::UTF8)
            $parts.Add("`n--- FILE: $(Split-Path -Leaf $item.ProviderPath) ---`n$text")
        }
    }
    if ($piped.Length -gt 0) { $parts.Add("`n--- INPUT ---`n$($piped.ToString())") }

    $body = [ordered]@{
        model   = $Model
        system  = $System
        prompt  = ($parts -join "`n")
        stream  = $false
        options = @{ num_ctx = $ContextSize; temperature = 0.2 }
    } | ConvertTo-Json -Depth 4
    # Escape ký tự ngoài ASCII thành \uXXXX để tiếng Việt không bị lỗi bảng mã trên PowerShell 5.1.
    $body = [regex]::Replace($body, '[^\x00-\x7F]', { param($m) '\u{0:x4}' -f [int][char]$m.Value })
    $bytes = [Text.Encoding]::UTF8.GetBytes($body)

    try {
        $resp = Invoke-WebRequest -Uri ($Url.TrimEnd('/') + '/api/generate') -Method Post -Body $bytes `
            -ContentType 'application/json; charset=utf-8' -TimeoutSec $TimeoutSec -UseBasicParsing
    } catch {
        throw "Không gọi được Ollama tại $Url. Kiểm tra 'ollama serve' và model '$Model'. Chi tiết: $($_.Exception.Message)"
    }
    $json = [Text.Encoding]::UTF8.GetString($resp.RawContentStream.ToArray()) | ConvertFrom-Json
    $json.response
}
