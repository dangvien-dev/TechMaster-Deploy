# TechMaster Deploy — Current Handoff

**Updated:** 07/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** `13bad2e125579de60e99e53c5bd958cbb299d9ce` (PR #66 merged, prototype R4 Card Grid correction); version `2.2.33.0`.
- **Open PRs:** #68 only — Draft, Issue #67 (LOW): persistent “Thêm” label on the prototype overflow menu. Source at `e12505a`. No product files changed.
- **Card Grid:** product `App/MainWindow.xml` has no Card Grid / UniformGrid; the work so far is prototype only.
- **Evidence (#68):** real machine, PS 5.1 STA, DPI 125%, overflow and non-overflow widths: 96 checks, 0 FAIL; behavior state matches baseline (52/52 lines). Wheel and selection driven programmatically; DPI 100% / 150% not run.
- **Open:** Architect review pending (max two rounds). Not accepted, not merged.

## NEXT

1. Confirm CI passes on the exact PR #68 head.
2. Architect reviews PR #68 independently; Founder decides acceptance and, separately, merge.
3. Backlog: the prototype `README.md` still lists the missing label (outside the Issue #67 allowlist). Any product Card Grid feature requires a separate Founder-approved brief and new AC.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; handoff stays within one page and is updated in the relevant work PR. No direct commit to main; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
