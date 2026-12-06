---
name: founder-windows-verification
description: Quy trình chuẩn để Claude Code soạn lệnh kiểm chứng và Founder chạy trên máy Windows thật (PowerShell 5.1): thứ tự bước, điều kiện tiên quyết, exit code chuẩn, khung block, cách dán và đọc kết quả. Dùng khi cần Founder chạy lệnh kiểm chứng hoặc VM / máy nội bộ (CLAUDE.md mục 4-5).
---

# Quy trình Founder chạy kiểm chứng trên Windows

Tài liệu kỹ thuật bổ trợ cho `CLAUDE.md` mục 4-5. Không thay đổi quyền hạn, mức rủi ro, giới hạn review hay yêu cầu bằng chứng; nếu mâu thuẫn thì theo `CLAUDE.md`. Founder không cần đọc code: chỉ làm đúng thứ tự bước và dán lại toàn bộ kết quả.

## 1. Quy trình 4 bước
1. **Một tin nhắn, một danh sách bước đánh số.** Mỗi bước ghi: mục đích; chỉ đọc hay sửa hệ thống (sửa gì); có cần Administrator không; thời gian chạy; file hoặc trạng thái bị đổi; kết quả mong đợi của PASS và ý nghĩa các exit code khác. Không gửi lẻ từng block rải rác.
2. **Chuẩn bị** (liệt kê trước các bước chạy): clone đúng commit (đưa block cập nhật clone khi cần, chạy trước); đóng hẳn app rồi mở lại sau khi cập nhật code; bật máy chủ / VM cần dùng; dùng PowerShell thường trừ khi bước ghi rõ Administrator; không mở sẵn Explorer, ổ đĩa mạng hoặc kết nối tới máy đang kiểm tra; việc HIGH sửa hệ thống thì chụp snapshot VM trước.
3. **Chạy và dán lại.** Founder dán block, chờ xong, dán lại **toàn bộ** output (không cắt, không tóm tắt). Block đã tự copy đường dẫn log và tóm tắt vào clipboard.
4. **Claude đọc output thật** rồi mới kết luận: nói rõ điều gì đã và chưa được chứng minh. Không chạy bước N+1 khi bước N chưa PASS.

## 2. Exit code chuẩn
| Exit | Ý nghĩa |
|---|---|
| 0 | PASS |
| 1 | FAIL hoặc lỗi bất ngờ |
| 2 | Không thấy repo hoặc thiếu công cụ cần thiết |
| 3 | Chưa đủ điều kiện hoặc chưa có dữ liệu. **Không phải lỗi sản phẩm**; block nói rõ cần làm gì rồi chạy lại |
| 4 | Phát hiện cần Claude xem (không phải lỗi của block) |

Block in dòng `Ket qua: ... (exit N)` ở cuối và đặt `$global:LASTEXITCODE`. Bước nhiều phần giữ exit code từng phần và trả nonzero nếu có bước bắt buộc nào lỗi (`CLAUDE.md` mục 5).

## 3. Cấu trúc block (ngoài các yêu cầu của `CLAUDE.md` mục 5)
- Chuỗi in ra dùng tiếng Việt không dấu (ASCII) để khỏi lỗi mã hóa khi dán vào console. Dữ liệu đọc từ file có thể giữ nguyên.
- **Tự kiểm điều kiện tiên quyết ở đầu** (đúng commit, app đã nạp code mới, không elevated khi log nằm trong `LOCALAPPDATA`, VM trả lời): thiếu thì exit 3 kèm đúng bước cần làm.
- Block sửa trạng thái: dừng nếu file đã theo dõi bị sửa, chỉ `--ff-only`, không reset, không xóa nhánh, không đổi file ngoài phạm vi đã ghi.
- Đặt tên file đầu ra theo bước và thời gian, không ghi đè bằng chứng cũ.

Khung dùng lại (điền các chỗ `<...>`, thân block đặt ở giữa):
```powershell
& {
    # <TASK-ID> - <muc dich>. Windows PowerShell 5.1 thuong. <CHI DOC | SUA ...>. Admin: <khong/co>. Thoi gian: ~<n> giay.
    $ErrorActionPreference = 'Continue'
    $taskId = '<task-id>'
    $knownRoot = 'D:\Projects\TechMaster-Deploy'
    function Test-RepoRoot([string]$Dir) { return ($Dir -and (Test-Path -LiteralPath (Join-Path $Dir 'CLAUDE.md')) -and (Test-Path -LiteralPath (Join-Path (Join-Path $Dir 'App') '<tep dac trung trong App>'))) }
    $root = $null
    $probe = (Get-Location).Path
    for ($i = 0; $i -lt 6 -and $probe; $i++) {
        if (Test-RepoRoot $probe) { $root = $probe; break }
        $parent = Split-Path -Parent $probe
        if (-not $parent -or $parent -eq $probe) { break }
        $probe = $parent
    }
    if (-not $root -and (Test-RepoRoot $knownRoot)) { $root = $knownRoot }
    if (-not $root) { Write-Host 'DUNG: khong thay clone TechMaster-Deploy. cd vao thu muc clone roi dan lai.' -ForegroundColor Red; $global:LASTEXITCODE = 2; return }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $out = Join-Path $root ('_verification-output\' + $taskId)
    New-Item -ItemType Directory -Path $out -Force | Out-Null
    $log = Join-Path $out ('<buoc>-' + $stamp + '.log')
    $summaryFile = Join-Path $out ('<buoc>-summary-' + $stamp + '.txt')
    $rows = New-Object System.Collections.ArrayList
    $summary = ''
    $started = $false
    $overall = 0
    function Add-Row([string]$Text) { [void]$rows.Add($Text); Write-Host $Text }
    try {
        Start-Transcript -Path $log -IncludeInvocationHeader | Out-Null
        $started = $true
        Add-Row ('<TASK-ID> ' + $stamp + ' | ' + $env:COMPUTERNAME + ' | ' + $env:USERNAME + ' | PS ' + $PSVersionTable.PSVersion + ' | Repo: ' + $root)
        # 1) tu kiem dieu kien tien quyet: thieu thi $overall = 3 va Add-Row noi ro buoc can lam
        # 2) cac buoc kiem chung: Add-Row ket qua tung buoc, giu exit code rieng, $overall = 1 neu buoc bat buoc loi
        $summary = '<TASK-ID> ' + $stamp + ' | ' + $env:COMPUTERNAME + ' | TONG: ' + $(if ($overall -eq 0) { 'PASS' } else { 'KHONG DAT / CAN XEM' }) + ' (exit ' + $overall + ')' + [Environment]::NewLine + ($rows -join [Environment]::NewLine)
    }
    catch {
        $overall = 1
        Write-Host ('LOI: ' + $_.Exception.Message) -ForegroundColor Red
        $summary = '<TASK-ID> ' + $stamp + ' | TONG: FAIL (exit 1)' + [Environment]::NewLine + ($rows -join [Environment]::NewLine) + [Environment]::NewLine + 'LOI: ' + $_.Exception.Message
    }
    finally {
        if ($started) { try { Stop-Transcript | Out-Null } catch { } }
        try { [IO.File]::WriteAllText($summaryFile, $summary, (New-Object Text.UTF8Encoding($true))) } catch { }
        $clip = 'unavailable'
        try { Set-Clipboard -Value ($log + [Environment]::NewLine + $summary); $clip = 'da copy log + tom tat vao clipboard' } catch { }
        Write-Host ''
        Write-Host ('Log day du : ' + $log)
        Write-Host ('Tom tat    : ' + $summaryFile)
        Write-Host ('Clipboard  : ' + $clip)
        Write-Host ('Ket qua    : ' + $(if ($overall -eq 0) { 'PASS' } elseif ($overall -eq 3) { 'CHUA CO DU LIEU' } elseif ($overall -eq 4) { 'PHAT HIEN CAN XEM' } else { 'FAIL' }) + ' (exit ' + $overall + ')')
        $global:LASTEXITCODE = $overall
    }
}
```

## 4. Quy tắc cho Claude trước khi gửi block
1. **Không suy diễn định dạng output.** Mọi điều kiện kiểm tra (regex, tên trường) dựa trên output thật đã có; chưa có mẫu thật thì không kết luận FAIL từ giả định, ghi "chưa xác định" và xin output mẫu bằng một block chỉ đọc.
2. **Chạy thử block với dữ liệu giả** cho các nhánh PASS, FAIL, chưa có dữ liệu và dữ liệu hỏng (PowerShell trên Linux nếu cloud không có Windows). Ghi rõ đó chỉ là tín hiệu bổ trợ, không thay Windows PowerShell 5.1.
3. **Không dùng tài nguyên thật của Founder** làm đích kiểm tra (ổ đĩa đang dùng, ví dụ `Z:` là mapping WSL; địa chỉ IP của chính máy; thư mục dữ liệu). Xác định bằng một bước chỉ đọc trước, chọn tài nguyên thử rồi báo rõ.
4. **Không bao giờ hỏi, nhận, in hoặc ghi mật khẩu / secret / SecureString.** Thao tác cần mật khẩu do Founder làm trong app; block chỉ đọc kết quả.
5. **Đọc toàn bộ output và mọi file log liên quan** (không chỉ file mới nhất) rồi mới kết luận. Phân biệt rõ lỗi sản phẩm, lỗi của block và thiếu điều kiện.
6. **Công khai mọi sai lệch** so với kế hoạch đã duyệt (đổi ổ đĩa đích, bước không chạy đúng thiết kế, check của block sai) trong báo cáo, kèm lý do.
7. Môi trường cloud không có Windows PowerShell 5.1 hoặc WPF: theo `CLAUDE.md` mục 4, không dừng và không ghi UNVERIFIED chỉ vì thế; đưa block cho Founder.
8. **Chấm theo hành vi, không khoá vào giá trị gõ tay.** Không lọc kết quả bằng đúng một IP, tên máy hay đường dẫn mà Founder phải tự nhập; xét theo sự kiện trong log (ví dụ cổng không mở và không thử đăng nhập). Chạy thử thêm nhánh Founder nhập giá trị khác nhưng vẫn đúng ý kịch bản.
9. **Chấm cả nội dung thông báo.** Kịch bản có tiêu chí về lời báo thì kiểm câu người dùng thấy (phải có / không được có), không chỉ mã lỗi.
