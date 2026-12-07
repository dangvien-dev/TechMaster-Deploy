# TechMaster Deploy — Current Handoff

**Updated:** 07/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** `d1259207916ce0e2fcc5bbb2ae4e1f8de72ee27f`; version 2.2.33.0. PR #60 và #61 (IA Phase 1) đã merge.
- **Open PRs:** #59 B03 IP Printer Setup (HIGH, Draft; mock/CI only, còn thiếu Windows 11 VM và máy in IP thật). #63 Phase 2 Prototype (Issue #62, Draft).
- **Phase 2 (LOW):** Architect review 2/2 (comment 7470195772): chưa đủ điều kiện nghiệm thu. Founder chỉ thị khắc phục hẹp F01/F02 (comment 7470586519); không mở R3. Đã sửa tại `d923ed0bbcad3763ace8ecba9b9366c44c4de2d0`. Allowlist 2 file (comment 7469600801).
- **Evidence cho commit này:**
  - SOURCE_VERIFIED (STATIC_SOURCE): XML well-formed; TextBox/ComboBox/CheckBox có viền nét đứt khi disabled; `ComboBox` template có `ContentPresenter` cho `SelectionBoxItem`; không control nào được bật.
  - UNVERIFIED: WPF STA, 100%/150%, 820×460, `Test-DesignRules.ps1`. Kết quả của `c78ac7b` không còn áp dụng.
  - EXECUTION_VERIFIED (Founder-run, `07b130b`): FAIL exit 1, `XamlParseException` (lỗi style `ComboBox`); đã sửa.

## NEXT

- Founder chạy block kiểm chứng ở 100% và 150%, đính kèm `.zip` vào PR #63.
- Founder quyết định nghiệm thu / thu hẹp / dừng; merge cần phê duyệt riêng.
- Preserve B03's outstanding Windows VM/real-printer validation and existing PR scope; do not merge without separate Founder approval.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; handoff stays within one page and is updated in the relevant work PR. No direct commit to main; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
