# TechMaster Deploy — Current Handoff

**Updated:** 08/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main baseline:** `91aa0a7ecada25a63405e3fe2ea24f0a86bccef6` (PR #71 merged); B05 approved baseline `13bad2e125579de60e99e53c5bd958cbb299d9ce`, version `2.2.33.0` (unchanged).
- **B05 — Driver Detection & Installation (Issue #72, HIGH):** Branch `feat/b05-driver-detection-install` — triển khai AC01–AC12 trong allowlist: hoàn thiện parser INF (`Class`/`ClassGuid`, UTF-8 không BOM, UTF-16 BE), báo cáo đường dẫn/INF không đọc được khi quét thư mục, tách thao tác `Cài driver` riêng ở chế độ IP (`pnputil` → `Add-PrinterDriver` → readback `Get-PrinterDriver`, giữ nguyên `Add-DeployIpPrinter` chỉ port/queue), ghi trạng thái `Staged`/`Registered`/`Applied`/`Verified` và exit `3010` không tự reboot, bổ sung giới hạn 2.000 INF, từ chối ứng viên mơ hồ/CompatibleID-only và kiểm tra SHA-256 drift trong `FixClone/DriverFix.Engine.ps1`.
- **Review R1 (Architect): NOT ACCEPTED — đã sửa, chờ R2.** R1-01: nguồn CAB/thư mục thủ công chỉ stage INF khớp duy nhất Hardware ID của thiết bị đang lỗi (tối đa 4 vòng); R1-02: chọn một Models section theo phiên bản Windows cho mỗi dòng Manufacturer; R1-03: `PrinterEnvironment` phải khớp chính xác.
- **Validation:** Kết quả CI xem tại check `wpf` của PR head. Chưa chạy Windows 11 VM snapshot và máy thật với máy in IP (chờ Founder thực hiện).

## NEXT

1. CI `Windows WPF validation` xanh trên exact PR head.
2. Founder kiểm chứng Windows 11 VM snapshot và máy kỹ thuật thật với máy in IP.
3. Architect review vòng 2 (vòng cuối); không merge khi chưa có phê duyệt của Founder.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; handoff stays within one page and is updated in the relevant work PR. No direct commit to main; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
