# TechMaster Deploy — Current Handoff

**Updated:** 11/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **Current `main`:** `88de1cb8ddfbc6d092ea201e39ba28f601b488e1`; `version.txt` = `2.2.33.0` (directly verified 11/12/2026).
- **B05 — Driver Detection & Installation (Issue #72, HIGH):** PR #73 merged as `f2ec210d524abbc9a3d89cfdb069d92456661672`. Founder accepted B05 with limitations at Architect review R2/2. Retained limitations: R1-01 VM-only evidence; R1-02 real-machine evidence covers INF read/parse only; prior VM/technician runs remain REPORTED; technician-machine default printer changed. Issue #72 remains open for its accepted limitations.
- **B05-R2-01 (Issue #74, HIGH):** PR #76 merged 09/12/2026; merge commit `c33984428fb932339b40d8db7893a78af608853f`. Exact-head CI, failure-injection and Founder Windows VM evidence are recorded in the PR. Issue #74 closed by merge.
- **B04 — Shared Printer (Issue #77, HIGH):** PR #78 is OPEN / Draft; base `main` @ `88de1cb8ddfbc6d092ea201e39ba28f601b488e1`; head `cca5c34541ce33d1f5a1bcae24c53412cd6421e2`. Architect R1 fixes are on this head. CI run `48606206140` succeeded; Windows VM and real-hardware evidence in the PR body currently refer to earlier product SHA `3595b73` and require the specified R1 re-run. No merge authorization is implied.
- **Office Rescue Phase 1 — read-only Word/Excel triage (Issue #82, MEDIUM):** Founder-approved 11/12/2026 and started on Founder instruction while B04 waits for R1 re-verification (independent scope; no shared paths). Draft PR #85 on branch `office-rescue-phase1`, base `main` @ `c24dd24`. Delivers `Office/Office-Rescue.{Cfb,Core,Engine}.ps1`, window `Office/Office-Rescue.{ps1,xml}`, entry `btnOfficeRescue` in the Office area and `Office/Test-OfficeRescue.ps1` (run from `App/Test-Wpf.ps1`; `.github/workflows` is outside the allowlist). Status: Implementation Complete; Software Verified (CI + Founder laptop run OR1-VM PASS at `27597be`, UI step reported OK); Office-environment read on a machine with Office DEFERRED (laptop has no Office). Pending: one Architect review; Founder decides laptop-instead-of-VM and merge with the deferred item. No version bump.
- **Backlog (Issue #75, not scoped):** Fix Driver confirmation wording, ambiguous-INF skip logging, and USB missing-driver classification on Windows build 26200.
- **Scope/version:** product version remains `2.2.33.0`; governance-only changes do not bump product version.

## NEXT

1. Complete the R1-specific Windows VM / real-machine verification for PR #78 at exact head `cca5c34541ce33d1f5a1bcae24c53412cd6421e`; keep it Draft until required evidence and Founder acceptance are complete.
2. Architect reviews the exact PR #78 head and evidence; Founder separately decides acceptance and merge.
3. PR #85 (Office Rescue): Architect review; optional OR1-VM re-run on a machine with Office; Founder decides acceptance / merge.
4. Apply the newly approved progressive-verification and WIP policy only after its governance PR is merged; do not treat approval alone as a code merge or retroactive waiver of B04's frozen AC.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. No fixed repository-wide PR cap; coordinate WIP by dependencies, scope overlap, ownership, CI and review capacity. Update this handoff in the relevant work PR. No direct commit to `main`; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
