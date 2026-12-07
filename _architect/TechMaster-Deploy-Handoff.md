# TechMaster Deploy — Current Handoff

**Updated:** 07/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** `26c814f` (merge PR #63, Phase 2 Prototype); version `2.2.33.0`. CI baseline run #375 PASS.
- **Open PRs:** chỉ #65, Phase 3 (Issue #64, MEDIUM, Draft). Allowlist 5 file theo Founder amendment A* trong Issue #64.
- **Phase 3:** đã triển khai IA phương án C trong `App/MainWindow.xml`, `App/QuickGuide.md`, `-Section` của `btnCloneHelp`.
- **Founder đổi tên (07/12, trong chat):** trang "Cài đặt" → "Windows & Phần mềm" (dễ nhầm với cài đặt của app); thay tên nhóm 1 ghi trong Issue #64 / AC01. Tiêu đề phân khu `CÀI ĐẶT` giữ nguyên theo amendment A*.
- **Evidence tại `b67576c` (trước đổi tên):** CI run #378 PASS. Máy thật KY-THUAT: 100% PASS ở 820×460 và 1160×800; 150% các kiểm tra điều hướng PASS nhưng cửa sổ bị maximize (1295×687) nên **chưa kiểm chứng 820×460 ở 150%**. Ảnh cho thấy nhãn "Bản quyền & Biên bản" bị cắt ở sidebar (AC06), đã sửa bằng padding phải của mục menu.
- **Chưa xong tại head mới:** tái sinh `update-source.json`, CI, chạy lại AC06 / AC08. AC08 hiện có evidence máy thật, không phải VM: Founder quyết định có chấp nhận không.
- **Backlog:** tên menu cũ còn trong `PrinterConnect.Core.ps1`, `PrinterConnectWindow.xml`, `Overview.UI.ps1` (ngoài allowlist). Riêng B03: `Remove-PrinterPort -Name` thiếu `-ComputerName` trả lỗi 1801 trên một máy kỹ thuật.

## NEXT

1. Founder chạy một lệnh (tái sinh index rồi kiểm tra AC) ở 100%, chạy lại ở 150%; xác nhận CI PASS trên head mới.
2. Founder quyết định AC08 (máy thật hay VM).
3. Architect review (tối đa 2 vòng). Merge cần Founder phê duyệt riêng.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; handoff stays within one page and is updated in the relevant work PR. No direct commit to main; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
