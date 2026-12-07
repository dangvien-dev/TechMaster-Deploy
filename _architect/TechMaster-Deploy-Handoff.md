# TechMaster Deploy — Current Handoff

**Updated:** 07/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** `d1259207916ce0e2fcc5bbb2ae4e1f8de72ee27f`; version 2.2.33.0. PR #60 và #61 (IA Phase 1) đã merge.
- **Open PRs:** #59 B03 IP Printer Setup (HIGH, Draft; mock/CI only, còn thiếu Windows 11 VM và máy in IP thật). #63 Phase 2 Prototype (Issue #62, Draft).
- **Phase 2 (LOW):** M1–M3 của review vòng 1 đã sửa; prototype cuối cùng đổi tại `c78ac7b` (các commit sau chỉ sửa handoff). Chờ review vòng 2. Allowlist 2 file (comment 7469600801).
- **Evidence tại `c78ac7b8806c354261e30aea7fc486bd576ba040`:**
  - EXECUTION_VERIFIED (REAL_MACHINE, Founder-run, KY-THUAT, PS 5.1.26100.9818): scale 100% (log `20261207-093636`) và 150% (`20261207-094141`) đều exit 0; mỗi lượt 40 ảnh, gồm 820×460; `Test-DesignRules.ps1` 2432 assertion PASS trên bản sao tạm (không phải CI).
  - CI/INTEGRATION: job `wpf` success, `sync-index` skipped; CI không kiểm tra `_architect/prototype/`.
  - Giới hạn: ở 150%, cửa sổ 1160×800 bị màn hình giới hạn chiều cao. Ô nhập / CheckBox chưa nối nhìn gần giống control đang bật, phân biệt chủ yếu nhờ dòng "BẢN MẪU".

## NEXT

- Founder đính kèm 2 file `.zip` bằng chứng vào PR #63.
- Architect review vòng 2 (vòng cuối) trên head PR; sau đó Founder quyết định nghiệm thu / merge.
- Preserve B03's outstanding Windows VM/real-printer validation and existing PR scope; do not merge without separate Founder approval.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; handoff stays within one page and is updated in the relevant work PR. No direct commit to main; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
