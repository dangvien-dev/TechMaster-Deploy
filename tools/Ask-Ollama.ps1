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
    $uri = [Uri]$Url
    if (-not $uri.IsLoopback) { throw "Chỉ cho phép Ollama local (localhost/127.0.0.1), nhận được: $Url" }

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
