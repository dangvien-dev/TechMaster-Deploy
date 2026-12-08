# TechMaster Deploy — Current Handoff

**Updated:** 08/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main baseline:** `d0841408fbab7df6bb752cf52183d010c1e508b4` (PR #68 merged); version `2.2.33.0`.
- **Active branch (Issue #69, LOW):** `feat/issue-69-diagnostics-nav` — đổi heading `CẤU HÌNH` → `HỆ THỐNG & THIẾT BỊ`, đưa `Chẩn đoán & Sửa lỗi` (`tabDiagnostics`) lên sau `Cấu hình Windows` trong `App/MainWindow.xml`, cập nhật assertion trong `App/Test-Wpf.ps1`. No version change.
- **Card Grid:** product `App/MainWindow.xml` has no Card Grid / UniformGrid; work remains a standalone prototype.

## NEXT

1. Architect review PR liên kết Issue #69 trên nhánh `feat/issue-69-diagnostics-nav`.
2. Không merge khi chưa có phê duyệt của Founder.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; handoff stays within one page and is updated in the relevant work PR. No direct commit to main; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
