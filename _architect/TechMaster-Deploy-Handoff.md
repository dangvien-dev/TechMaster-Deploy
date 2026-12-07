# TechMaster Deploy — Current Handoff

**Updated:** 07/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** `d1259207916ce0e2fcc5bbb2ae4e1f8de72ee27f`; version 2.2.33.0. PR #60 và #61 (IA Phase 1) đã merge.
- **Open PRs:** #59 B03 IP Printer Setup (HIGH, Draft; mock/CI only, còn thiếu Windows 11 VM và máy in IP thật). #63 Phase 2 Prototype (Issue #62, Draft).
- **Phase 2 (LOW):** đã sửa M1–M3 của review vòng 1 và lỗi padding `TextBox`, chrome `ComboBox`; prototype tại `cadf2cc761dad0b4f7b86bf23a1b08fed133a830`; chờ review vòng 2. Founder duyệt allowlist 2 file (prototype + handoff), comment 7469600801.
- **Evidence cho commit prototype mới:**
  - SOURCE_VERIFIED (STATIC_SOURCE): XML well-formed; 12/12 ô nhập nằm trực tiếp trong `RoundedClip`; contrast chữ control chưa nối tính từ mã màu ≥ 4.9:1.
  - UNVERIFIED trên commit này: WPF load/layout, ảnh 100%/150%, 820×460, `Test-DesignRules.ps1` trên bản sao tạm. Chưa có CI result được ghi nhận.
  - Founder-run 100% (KY-THUAT) PASS exit 0 trên `5f6e1f2`, trước bản sửa `ComboBox`; cần chạy lại.
  - Kết quả Windows của `64a708a` (Issue #62, comment 7468918701) không còn áp dụng cho commit mới.

## NEXT

- Founder chạy block kiểm chứng Windows tại máy 100% và 150%, đính kèm log + ảnh vào PR.
- Architect review vòng 2 trên đúng head; sau đó Founder quyết định nghiệm thu / merge.
- Preserve B03's outstanding Windows VM/real-printer validation and existing PR scope; do not merge without separate Founder approval.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; handoff stays within one page and is updated in the relevant work PR. No direct commit to main; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
