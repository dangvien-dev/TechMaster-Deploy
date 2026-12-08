# TechMaster Deploy — Current Handoff

**Updated:** 08/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main baseline:** `d0841408fbab7df6bb752cf52183d010c1e508b4` (PR #68 merged); version `2.2.33.0`.
- **Open PR (#71 — Issue #69, LOW):** `feat/issue-69-diagnostics-nav` — đổi heading `CẤU HÌNH` → `HỆ THỐNG & THIẾT BỊ`, đưa `Chẩn đoán & Sửa lỗi` (`tabDiagnostics`) lên sau `Cấu hình Windows`, đưa `Cập nhật` (`tabUpdate`) ra khỏi nhóm `HỖ TRỢ` (đặt sau `tabClone`, trước `HỖ TRỢ` để `HỖ TRỢ` chỉ còn `tabSupport`) trong `App/MainWindow.xml`, cập nhật assertion trong `App/Test-Wpf.ps1`. No version change.
- **R2 (Manifest sync):** Tạm dừng sửa `update-source.json`. Đã chạy `App/Build-UpdateIndex.ps1 -Check` và xác nhận thất bại (`exit code 1`: `Danh sách cập nhật chưa khớp mã nguồn`); CI job trong `.github/workflows/windows-smoke.yml` (dòng 326–330) chạy `App/Build-UpdateIndex.ps1 -Check` trên mọi PR. Đề xuất Architect/Founder bổ sung đúng 1 file `update-source.json` vào allowlist của PR #71.
- **Card Grid:** product `App/MainWindow.xml` has no Card Grid / UniformGrid; work remains a standalone prototype.

## NEXT

1. Architect xem xét và phê duyệt bổ sung `update-source.json` vào allowlist của PR #71 (R2).
2. Sau khi được duyệt allowlist, chạy `App/Build-UpdateIndex.ps1` và `-Check`, commit `update-source.json` vào PR #71.
3. Không merge khi chưa có phê duyệt của Founder.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; handoff stays within one page and is updated in the relevant work PR. No direct commit to main; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
