# TechMaster Deploy — Current Handoff

**Updated:** 07/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** `7bc31b999bb8cc7df000487438cf1ce0315a4585` (PR #65 merged); version `2.2.33.0`.
- **Open PRs:** #66 only — Draft, prototype-only R4 Card Grid correction.
- **Phase 3 / PR #65:** merged. AC06 and AC08 evidence and known limitations remain in the merged Phase 3 history.
- **Card Grid finding:** product `App/MainWindow.xml` at main has no Card Grid / UniformGrid. The defect was only in `_architect/prototype/navigation-r4/Run-Prototype.ps1`: its fixed grid width lagged one resize step behind the viewport.
- **PR #66:** base `7bc31b9`. Founder approved the prototype-only scope at `9c7958b`; correction is implemented (script at `19dbca7`; later commits are documentation only). Founder separately permitted this Handoff update. No product files changed.
- **Evidence:** Founder-run real machine, PS 5.1, DPI 100% and 150%: old script 4 FAIL, corrected script 0 FAIL. Details and limits (no real-window screenshot at 150% or 1,013 DIP) are in the prototype `README.md`.
- **Open:** CI result for the PR head is not confirmed. Not accepted, not merged.

## NEXT

1. Confirm CI passes on the exact PR head.
2. Founder decides acceptance and, separately, merge of PR #66.
3. Backlog: the prototype `More` dropdown has no visible label. Any product Card Grid feature requires a separate Founder-approved brief and new AC.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; handoff stays within one page and is updated in the relevant work PR. No direct commit to main; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
