# TechMaster Deploy — Current Handoff

**Updated:** 07/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** `26c814f` (merge PR #63, Phase 2 Prototype); version `2.2.33.0`. CI baseline run #375 PASS.
- **Open PRs:** #65, Phase 3 (Issue #64, MEDIUM; allowlist 5 file theo amendment A*) và #66 (Draft, Architect brief ADR-UI-001; cũng sửa file handoff này, cần đồng bộ sau khi #65 merge).
- **Phase 3:** đã triển khai IA phương án C trong `App/MainWindow.xml`, `App/QuickGuide.md`, `-Section` của `btnCloneHelp`.
- **Founder đổi tên (07/12, trong chat):** trang "Cài đặt" → "Windows & Phần mềm" (dễ nhầm với cài đặt của app); thay tên nhóm 1 ghi trong Issue #64 / AC01. Tiêu đề phân khu `CÀI ĐẶT` giữ nguyên theo amendment A*.
- **Review:** Architect vòng 1/2 ([comment](https://github.com/dangvien-dev/TechMaster-Deploy/pull/65#issuecomment-7472016678)): AC01–AC05, AC07, AC09 PASS; không yêu cầu sửa code.
- **AC06: EXECUTION_VERIFIED PASS. AC08: EXECUTION_VERIFIED PASS** trên REAL_MACHINE `DANGVIEN` ([ghi nhận](https://github.com/dangvien-dev/TechMaster-Deploy/pull/65#issuecomment-7484218936); máy được Founder duyệt thay `KY-THUAT` tại [comment](https://github.com/dangvien-dev/TechMaster-Deploy/pull/65#issuecomment-7483979498)).
  - Exact HEAD `34b347214fe690d3e309ffbcd1fb74f24c9e45b2`, tree clean; Windows 11 Pro build 26100, PS 5.1.26100.4768; 100% và 150%: exit 0, FAIL=0; cửa sổ đúng 820×460; 18 tác vụ đại diện PASS; 15 hạng mục trạng thái máy không đổi.
  - **Giới hạn:** không kiểm tra thay đổi trong `TEMP` / `LOCALAPPDATA`; trang Cập nhật chỉ kiểm tra điều hướng, không chạy updater.
- **Merge:** Founder đã phê duyệt merge PR #65 (07/12/2026).
- **Ghi nhận:** ở 820×460, menu sidebar chỉ hiện vài mục mỗi lần (cuộn được) vì hai nút cố định ở chân.
- **Backlog:** tên menu cũ còn trong `PrinterConnect.Core.ps1`, `PrinterConnectWindow.xml`, `Overview.UI.ps1` (ngoài allowlist). Riêng B03: `Remove-PrinterPort -Name` thiếu `-ComputerName` trả lỗi 1801 trên một máy kỹ thuật.

## NEXT

1. Architect kiểm tra handoff, exact head và CI lần cuối.
2. Hoàn tất merge PR #65 (Founder đã phê duyệt).

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; handoff stays within one page and is updated in the relevant work PR. No direct commit to main; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
