<#
.SYNOPSIS
    Gửi tác vụ tốn token (tóm tắt log, nháp CHANGELOG, dịch, rà soát sơ bộ) cho Ollama chạy local.
.EXAMPLE
    .\tools\Ask-Ollama.ps1 -Prompt 'Tóm tắt các lỗi chính' -Path .\build.log
.EXAMPLE
    git diff | .\tools\Ask-Ollama.ps1 -Prompt 'Viết nháp mục CHANGELOG tiếng Việt cho diff này'
.NOTES
    Công cụ dev, không thuộc gói cập nhật. Chỉ gửi tới IP loopback (localhost được đổi thành 127.0.0.1,
    không phân giải DNS), bỏ qua proxy hệ thống và không theo chuyển hướng HTTP. Kiểm thử: tools/Test-AskOllama.ps1.
    Kết quả là bản nháp: luôn kiểm tra lại trước khi đưa vào mã nguồn.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Prompt,
    [string[]]$Path,
    [Parameter(ValueFromPipeline)][string]$InputObject,
    [string]$Model = $(if ($env:OLLAMA_MODEL) { $env:OLLAMA_MODEL } else { 'qwen2.5-coder:14b' }),
    [string]$Url = $(if ($env:OLLAMA_HOST) { $env:OLLAMA_HOST } else { 'http://127.0.0.1:11434' }),
    [string]$System = 'Bạn là trợ lý kỹ thuật. Trả lời ngắn gọn bằng tiếng Việt; giữ nguyên thuật ngữ kỹ thuật, tên file, lệnh và code bằng tiếng Anh.',
    [int]$ContextSize = 16384,
    [ValidateRange(1, 3600)][int]$TimeoutSec = 600
)
begin {
    $ErrorActionPreference = 'Stop'
    . (Join-Path $PSScriptRoot 'Ollama.Core.ps1')
    $piped = New-Object System.Collections.Generic.List[string]
}
process {
    if ($null -ne $InputObject) { $piped.Add($InputObject) }
}
end {
    $inputText = if ($piped.Count) { $piped -join "`n" } else { $null }
    Invoke-AskOllama -Prompt $Prompt -Path $Path -InputText $inputText -Model $Model -Url $Url `
        -System $System -ContextSize $ContextSize -TimeoutSec $TimeoutSec
}
