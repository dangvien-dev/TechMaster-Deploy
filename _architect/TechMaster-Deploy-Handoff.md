# TechMaster Deploy — Current Handoff

**Updated:** 11/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **Current `main`:** `c24dd24eaa29d124f742bdedbc32721eb846d0da` (PR #83 governance merge: progressive verification and flexible WIP policy, now in force); `version.txt` = `2.2.33.0`; push CI run `48682461727` success (directly verified 11/12/2026).
- **B05 (Issue #72) and B05-R2-01 (Issue #74):** both issues closed; PR #73 merged as `f2ec210`, PR #76 as `c339844`. Accepted B05 limitations stay recorded in PR #73 / Issue #72 (VM-only and INF-parse-only real-machine evidence).
- **B04 — Shared Printer (Issue #77, HIGH):** PR #78 OPEN / Draft; base `main` @ `88de1cb`; head `7b02b839ed042dcf314b6a4d15c21119ac51119d`. **Product code under test = `cca5c34541ce33d1f5a1bcae24c53412cd6421e2`** (`7b02b83` changes only this handoff on that branch; no CI run on `7b02b83`; CI `48606206140` success on `cca5c34`). Windows VM / real-hardware evidence in PR #78 is still at earlier product SHA `3595b73`; the R1 re-run is pending.
- **FOUNDER-TEST-01 — Founder Verification Runner (Issue #86, MEDIUM):** PR #87 OPEN / Draft from `feature/founder-test-01` (base `main` @ `c24dd24`). Adds `tools/Founder-Test.ps1`, `tools/profiles/B04.psd1`, `tools/Test-Founder-Test.ps1` and a ≤10-line CLAUDE.md usage note. No product, PR #78 or release-metadata change. Architect R1 (cleanup/restore) corrections applied: `-TargetSha` temporary worktree, clone never checked out, cleanup/restore status in evidence, exit 5 on cleanup failure; Architect review R2 (final round) pending; Windows 11 VM pilot pending until R2.
- **Office Rescue Phase 1 (Issue #82, MEDIUM):** PR #85 OPEN / Draft (`office-rescue-phase1`).
- **Backlog (not scoped):** #75 Fix Driver wording / ambiguous INF / USB on 26200; #80 clone duplicate-SID 1326; #81 0xbcb wording.
- **Scope/version:** product version remains `2.2.33.0`.

## NEXT

1. Architect review round 2 of PR #87, limited to the R1 cleanup/restore corrections and directly affected regressions; after R2 Founder decides accept, narrow or cancel.
2. Founder runs the FOUNDER-TEST-01 Windows 11 VM pilot block from PR #87 (runner from `git archive`, self-tests incl. interactive YES/NO, B04 profile via `-TargetSha cca5c34`) and returns the summary; acceptance and merge are separate Founder decisions.
3. B04: R1-01 ownership block (PR #78 Step 2) and real-printer scenarios at `cca5c34` remain Founder-owned and outside the runner pilot; keep PR #78 Draft until its own evidence and Founder acceptance are complete.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. No fixed repository-wide PR cap; coordinate WIP by dependencies, scope overlap, ownership, CI and review capacity. Update this handoff in the relevant work PR. No direct commit to `main`; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
