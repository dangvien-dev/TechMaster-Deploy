# TechMaster Deploy — Current Handoff

**Updated:** 08/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main baseline:** `13bad2e125579de60e99e53c5bd958cbb299d9ce`; version `2.2.33.0`.
- **Open PR:** #68 only — Issue #67 (LOW), prototype-only persistent “Thêm” label. No product files changed.
- **Card Grid:** product `App/MainWindow.xml` has no Card Grid / UniformGrid; work remains a standalone prototype.
- **Evidence (#68):** Founder-run real machine, Windows PowerShell 5.1.26100.4768 / STA / DPI 125%; final tested prototype source `813a7c6`: 127 checks, 0 FAIL; behavior parity 52/52 lines. Closed/open screenshots supplied. Wheel and selection were programmatic; DPI 100% / 150% not run; 640 DIP is below prototype MinWidth 820.
- **Review / decision:** Architect rounds 1 and 2 complete; no remaining technical blocker. Current PR head adds only Handoff after the tested prototype source. Founder authorized merge on 08/12/2026; merge execution pending. No version change.

## NEXT

1. Merge PR #68 using the authorized exact head, then verify the merge commit and post-merge CI on `main`.
2. Record the resulting merged-main SHA in the next relevant work PR; do not create a standalone reconciliation PR.
3. Backlog: prototype `README.md` still lists the missing label (outside Issue #67 allowlist). Any product Card Grid feature requires a separate Founder-approved brief and new AC.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; handoff stays within one page and is updated in the relevant work PR. No direct commit to main; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
