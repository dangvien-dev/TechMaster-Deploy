---
name: pr-handoff-gate
description: Cổng kiểm tra bắt buộc trước khi bàn giao Draft PR của TechMaster-Deploy cho Software Architect. Dùng khi hoàn tất code/test trên một PR để kiểm tra allowlist, encoding, update-source.json và xuất mẫu báo cáo bàn giao gọn.
---

# Cổng Kiểm Tra & Bàn Giao PR (pr-handoff-gate)

Trước khi chốt báo cáo bàn giao Draft PR cho Software Architect (ChatGPT), thực hiện đúng 4 bước sau:

## 1. Khóa phạm vi & Governance
- Chạy `git status --short` và `git diff --name-only origin/main...HEAD`.
- Đối chiếu từng file đã sửa với allowlist của Issue/PR được giao:
  - Không sửa lan sang `version.txt`, `CHANGELOG.md`, `PROGRESS.md`, `CLAUDE.md`, `DESIGN.md` hoặc `Worker` Runspace nếu không được phép rõ ràng.
  - Không commit các thư mục cục bộ (`_verification-output/`, `.continue/`, artifact tạm) vào nhánh PR.
- Đảm bảo PR giữ trạng thái **Draft**, không tự chuyển Ready for review và không tự merge.

## 2. Kiểm tra Encoding & Chuẩn tệp
- `.ps1`: bắt buộc **UTF-8 có BOM** và xuống dòng **LF (`\n`)**, tương thích **Windows PowerShell 5.1**.
- `.cs`: **ASCII** thuần.
- `.md`: **UTF-8 không BOM** và xuống dòng **LF (`\n`)**.
- Chạy kiểm tra encoding của repo (`App/Test-Encoding.ps1` hoặc `App/Test-Ps1Encoding.ps1` nếu có).

## 3. Đồng bộ Index & Test hồi quy
- Nếu có sửa tệp chương trình trong `App/`:
  1. Chạy `App/Build-UpdateIndex.ps1` để cập nhật `update-source.json`.
  2. Chạy `App/Build-UpdateIndex.ps1 -Check` (bắt buộc PASS).
- Chạy các bộ test liên quan trực tiếp đến PR (và `App/Test-DesignRules.ps1` nếu chạm XAML/UI). Không nới test, không bỏ assertion.
- Cập nhật ngắn gọn trạng thái PR ngay trong `_architect/TechMaster-Deploy-Handoff.md` (nếu nằm trong phạm vi PR).

## 4. Mẫu báo cáo bàn giao gửi Architect (tiếng Việt, ngắn gọn)
Xuất đúng cấu trúc sau để Founder copy thẳng sang Architect:

```text
### PR HANDOFF — [Mã Work Item / PR #...]
- **Nhánh:** `<branch>` | **Base:** `<base-sha>` | **HEAD:** `<head-sha>`
- **Trạng thái:** Draft PR (giữ mở, chưa merge, version.txt không đổi)
- **File đã đổi:** `<danh sách ngắn gọn từ git diff --name-only>`
- **Cổng kiểm tra:**
  - Allowlist / Scope: PASS / FAIL
  - Encoding (PS 5.1 BOM+LF): PASS / FAIL
  - Build-UpdateIndex -Check: PASS / N/A
  - Test liên quan & CI: <tên test + kết quả / link CI run>
- **Điểm cần kiểm chứng thật / chờ Founder:** <Windows / VM còn máy mở quyết thật định>
