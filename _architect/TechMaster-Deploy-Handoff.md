# TechMaster Deploy — Current Handoff

**Updated:** 17/12/2026.  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file is a concise status/NEXT snapshot; newer GitHub PR, commit and CI state takes precedence.

## Current state

- **Verified repository snapshot (17/12/2026):** `main` = `6fe08d976da00e269333f1fad53acbcea07c9005` (PR #90 merge); `version.txt` = `2.2.33.0`. PR #90 is MERGED. Verify newer GitHub state directly before acting.
- **Governance / verification:** PR #83 and PR #87 (FOUNDER-TEST-01) are merged. Issue #86 remains OPEN; do not infer issue closure from PR #87 merge.
- **B05:** Issue #72 and B05-R2-01 Issue #74 are closed; PR #73 (`f2ec210`) and PR #76 (`c339844`) merged. Accepted B05 limitations remain in their original records.
- **B04 — Shared Printer (Issue #77, HIGH):** PR #78 merged (`ff4b03d`). AC05/AC06 field evidence remains DEFERRED (server spooler RPC unreachable; owner Founder).
- **B04-F1 (Issue #88, HIGH):** PR #89 is **MERGED** at `c78a6021eaa7a9a705b0495768bd71ccef0a6ea9` (squash merge, 16/12/2026). Founder explicitly accepted the named residual limits and authorized merge. Issue #88 remains OPEN.
  - **Founder-run field evidence** at `7f49979`, REAL_MACHINE ([PR evidence](https://github.com/dangvien-dev/TechMaster-Deploy/pull/89#issuecomment-7775590941)): F0, F1, F2, F4, F5-ABSENT-AUTH-CLEANUP and F7 runner package = PASS. F3 runner result = INCONCLUSIVE; isolated C3 rerun after share-permission fix = PASS by transcript, without runner manifest. F5 full Apply on Absent = DEFERRED. F6 Unknown = NOT RUN (mock/CI only). Do not aggregate these into a single field PASS.
  - **Environment boundary:** client and server roles were on the same machine (`DANGVIEN`); this is not separate remote-server validation. Check-then-connect TOCTOU race remains.
  - **CI:** PR-head Windows WPF run `49834439703` succeeded on PR head `af0002a9587870a3404b54169195d820a2da15dc`. Post-merge Windows WPF run `49836051709` succeeded on merge SHA `c78a6021eaa7a9a705b0495768bd71ccef0a6ea9` ([run](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/49836051709)). This CI result does not upgrade deferred/unrun SMB field scenarios.
- **B04 residual backlog:** F2 (`0x709` text after RPC query failure; Issue #81); O1 (print/share credentials for one server replace each other); mock-only 2401/2404, `0x11b`, `0x3eb`; `0x00000bcb` root cause unverified.
- **Office Rescue Phase 1 (Issue #82, MEDIUM):** PR #85 remains OPEN / Draft; current observed head `77b6dfd18896a1041d2fa74783eac91444e58b71`, base `main` at `6fe08d976da00e269333f1fad53acbcea07c9005`. Exact-head Windows WPF CI run `49943334549` = success; field/VM evidence and Founder decisions remain as recorded on PR #85.
- **Release Governance RG-01:** PR #91 remains OPEN / Draft / unmerged and documentation-only. After the final R2 review identified the generated-index approval-binding gap, Founder selected the narrow/correct migration-policy option (17/12/2026). ADR §7.1 now requires `update-source.json` in the same approved PR candidate, passing `App/Build-UpdateIndex.ps1 -Check`, and post-merge `sync-index` no-op; any generated bot commit is an unapproved distribution/policy breach requiring stop and fresh approval. This is a documentation correction, not R3; the two-round review limit is exhausted. ADR §7.1 also requires the index to be byte-identical to Windows PowerShell 5.1 output and the approved head to be up to date with `main`. Verify the exact PR head and its CI on GitHub. PR #91 remains Draft; no merge. RG-02–RG-04, updater changes, CI/CD changes, source switching and release publication remain unauthorized. Compatibility Bridge remains P0.
- **Other open issue:** Issue #86 remains OPEN although PR #87 is merged. Preserve its issue state until explicitly resolved.
- **Architect Playbook:** B04-F1 lessons are added in PR #90 alongside this handoff reconciliation. Lessons are prospective and proportionate; they do not create a universal evidence gate or retroactively alter B04-F1 acceptance.

## NEXT

1. Continue Office Rescue Phase 1 through PR #85 within its approved read-only triage scope; review its exact current head and required MEDIUM evidence before acceptance.
2. Founder to inspect the corrected RG-01 ADR §7.1 and decide disposition of PR #91 using the new exact head and CI evidence; do not start R3. Keep PR #91 Draft/unmerged unless separately authorized. RG-02–RG-04 require separate Founder approval.
3. Keep Issue #88 and Issue #86 open until their remaining tracking/closure requirements are explicitly resolved; do not infer issue closure from merged PRs.
4. For B04-F1, preserve the accepted residual obligations as recorded above; do not claim remote-server validation, F5 full Apply, F6 Unknown or TOCTOU elimination.
5. PR #90 is MERGED at `6fe08d976da00e269333f1fad53acbcea07c9005`; its handoff reconciliation is reflected in the verified repository snapshot.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. No fixed repository-wide PR cap; coordinate WIP by dependencies, scope overlap, ownership, CI and review capacity. Update this handoff in the relevant work PR, not a standalone reconciliation PR. No direct commit to `main`; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
