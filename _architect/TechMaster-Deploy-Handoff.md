# TechMaster Deploy — Current Handoff

**Updated:** 08/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main baseline:** `d0841408fbab7df6bb752cf52183d010c1e508b4` (PR #68 merged); version `2.2.33.0`.
- **Open PR (#71 — Issue #69, LOW):** `feat/issue-69-diagnostics-nav` — approved 4-file allowlist (`App/MainWindow.xml`, `App/Test-Wpf.ps1`, `update-source.json`, `App/QuickGuide.md`). Đổi heading `CẤU HÌNH` → `HỆ THỐNG & THIẾT BỊ`, đưa `Chẩn đoán & Sửa lỗi` (`tabDiagnostics`) lên sau `Cấu hình Windows`, đưa `Cập nhật` (`tabUpdate`) ra khỏi nhóm `HỖ TRỢ` (đặt sau `tabClone`, trước `HỖ TRỢ` để `HỖ TRỢ` chỉ còn `tabSupport`) trong `App/MainWindow.xml`; cập nhật assertion trong `App/Test-Wpf.ps1`; đồng bộ mô tả và thứ tự mục trong `App/QuickGuide.md` để khớp `App/Test-Info.ps1`; đồng bộ `update-source.json` bằng `App/Build-UpdateIndex.ps1`. No version change.
- **Validation:** Đã chạy `App/Build-UpdateIndex.ps1` (`exit 0`, 199 tệp), `App/Build-UpdateIndex.ps1 -Check` (`exit 0`), `App/Test-Info.ps1` (`PASS: 26 documentation assertions`) và `App/Test-Wpf.ps1` (`PASS: 414 native WPF assertions`) trên exact final HEAD.
- **Card Grid:** product `App/MainWindow.xml` has no Card Grid / UniformGrid; work remains a standalone prototype.

## NEXT

1. Chờ CI `Windows WPF validation` trên exact final HEAD của PR #71 hoàn tất xanh.
2. Architect review lại PR #71. Không merge khi chưa có phê duyệt của Founder.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; handoff stays within one page and is updated in the relevant work PR. No direct commit to main; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
