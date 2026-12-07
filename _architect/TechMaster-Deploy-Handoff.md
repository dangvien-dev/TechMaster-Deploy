# TechMaster Deploy — Current Handoff

**Updated:** 07/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** `26c814f` (merge PR #63, Phase 2 Prototype); version `2.2.33.0`. CI baseline run #375 PASS.
- **Open PRs:** chỉ #65, Phase 3 (Issue #64, MEDIUM, Draft). Allowlist 5 file theo Founder amendment A* trong Issue #64.
- **Phase 3:** đã triển khai IA phương án C trong `App/MainWindow.xml`, `App/QuickGuide.md`, `-Section` của `btnCloneHelp`.
- **Founder đổi tên (07/12, trong chat):** trang "Cài đặt" → "Windows & Phần mềm" (dễ nhầm với cài đặt của app); thay tên nhóm 1 ghi trong Issue #64 / AC01. Tiêu đề phân khu `CÀI ĐẶT` giữ nguyên theo amendment A*.
- **Evidence tại `3b66c08` (code `b125f57` + index):** máy thật KY-THUAT, Windows build 26200, PS 5.1.26100.9818, tree clean. 100% và 150%: PASS, FAIL=0; cửa sổ đúng 820×460 ở cả hai mức; nhãn menu không bị cắt; cross-link và hộp thoại đúng (Founder chạy, log + ảnh ở `_verification-output\PHASE3-64\` trên máy Founder). Ở 150%, cỡ 1160×800 bị màn hình giới hạn còn 1160×737.
- **Architect review vòng 1/2** ([comment](https://github.com/dangvien-dev/TechMaster-Deploy/pull/65#issuecomment-7472016678)): AC01–AC05, AC07, AC09 PASS; không yêu cầu sửa code. AC06 REPORTED, AC08 chờ evidence.
- **Founder quyết định AC08** ([comment](https://github.com/dangvien-dev/TechMaster-Deploy/pull/65#issuecomment-7472062697)): chấp nhận REAL_MACHINE `KY-THUAT` thay Windows VM. Chỉ đổi môi trường; ma trận kịch bản giữ nguyên.
- **Ghi nhận:** ở 820×460, menu sidebar chỉ hiện vài mục mỗi lần (cuộn được) vì hai nút cố định ở chân.
- **Backlog:** tên menu cũ còn trong `PrinterConnect.Core.ps1`, `PrinterConnectWindow.xml`, `Overview.UI.ps1` (ngoài allowlist). Riêng B03: `Remove-PrinterPort -Name` thiếu `-ComputerName` trả lỗi 1801 trên một máy kỹ thuật.

## NEXT

1. Founder chạy block evidence AC06 + AC08 trên `KY-THUAT` ở 100% và 150% tại head của commit này; kết quả ghi ở PR #65, không commit thêm để giữ nguyên SHA.
2. Architect kiểm tra transcript, ảnh và ma trận (vòng 2 nếu cần).
3. Merge cần Founder phê duyệt riêng.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; handoff stays within one page and is updated in the relevant work PR. No direct commit to main; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
