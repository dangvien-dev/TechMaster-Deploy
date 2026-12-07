# TechMaster Deploy — Current Handoff

**Updated:** 07/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** `7bc31b999bb8cc7df000487438cf1ce0315a4585` (PR #65 merged); version `2.2.33.0`.
- **Open PRs:** #66 only — Draft, prototype-only R4 Card Grid correction.
- **Phase 3 / PR #65:** merged. AC06 and AC08 evidence and known limitations remain in the merged Phase 3 history.
- **Card Grid finding:** product `App/MainWindow.xml` at main has no Card Grid / UniformGrid. Two-column logic is only in `_architect/prototype/navigation-r4/Run-Prototype.ps1`. Founder screenshots report clipping; source confirms the hard-coded 500-DIP breakpoint and diagnostics that do not measure final arranged card bounds.
- **PR #66:** base `7bc31b9`; allowlist is exactly `_architect/prototype/navigation-r4/Run-Prototype.ps1` (UTF-8 BOM, LF) and `_architect/prototype/navigation-r4/README.md`. The ZIP archive has been removed from the PR. `App/Wpf.Runtime.ps1`, product XAML, tests, update index and all product files are excluded.

## NEXT

1. Founder reviews and approves or declines the prototype-only scope in PR #66.
2. If approved, Lead corrects R4 only within the two-file allowlist and returns exact-revision Windows evidence.
3. Any product Card Grid feature requires a separate Founder-approved brief and new AC.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; handoff stays within one page and is updated in the relevant work PR. No direct commit to main; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
