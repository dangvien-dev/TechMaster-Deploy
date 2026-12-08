# TechMaster Deploy — Current Handoff

**Updated:** 08/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main baseline:** `91aa0a7ecada25a63405e3fe2ea24f0a86bccef6` (PR #71 merged); B05 approved baseline `13bad2e125579de60e99e53c5bd958cbb299d9ce`, version `2.2.33.0` (unchanged).
- **B05 — Driver Detection & Installation (Issue #72, HIGH):** Branch `feat/b05-driver-detection-install` — triển khai AC01–AC12 trong allowlist: hoàn thiện parser INF (`Class`/`ClassGuid`, UTF-8 không BOM, UTF-16 BE), báo cáo đường dẫn/INF không đọc được khi quét thư mục, tách thao tác `Cài driver` riêng ở chế độ IP (`pnputil` → `Add-PrinterDriver` → readback `Get-PrinterDriver`, giữ nguyên `Add-DeployIpPrinter` chỉ port/queue), ghi trạng thái `Staged`/`Registered`/`Applied`/`Verified` và exit `3010` không tự reboot, bổ sung giới hạn 2.000 INF, từ chối ứng viên mơ hồ/CompatibleID-only và kiểm tra SHA-256 drift trong `FixClone/DriverFix.Engine.ps1`.
- **Validation:** Đã chạy đầy đủ Unit/Mock failure-injection, WPF STA, `App/Test-DesignRules.ps1`, `App/Test-Info.ps1`, `App/Build-UpdateIndex.ps1` và `-Check` trên exact HEAD. Chưa chạy Windows 11 VM snapshot và máy thật với máy in IP (chờ Founder thực hiện).

## NEXT

1. Chờ CI trên exact PR head của B05 hoàn tất xanh.
2. Founder thực hiện kiểm chứng Windows 11 VM snapshot và máy kỹ thuật thật với máy in IP.
3. Architect review độc lập tối đa 2 vòng; không merge khi chưa có phê duyệt của Founder.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; handoff stays within one page and is updated in the relevant work PR. No direct commit to main; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
