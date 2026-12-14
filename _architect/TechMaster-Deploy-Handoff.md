# TechMaster Deploy — Current Handoff

**Updated:** 14/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **Current `main`:** `f75dd9709bd540f60df6d0326d9de7f4dc9db816` (verified 13/12/2026); `version.txt` = `2.2.33.0`; push CI run `49062171876` success. Merged: governance PR #83 (`c24dd24`: progressive verification, flexible WIP) and FOUNDER-TEST-01 PR #87 (`f75dd97`: `tools/Founder-Test.ps1`, `tools/profiles/B04.psd1`). Issue #86 is still open. The Architect R2/2 conclusion on PR #87 stands unchanged (NOT APPROVED; Founder-authorized narrow remediation, no R3).
- **B05 (Issue #72) and B05-R2-01 (Issue #74):** both closed; PR #73 `f2ec210`, PR #76 `c339844`. Accepted B05 limitations stay recorded in PR #73 / Issue #72.
- **B04 — Shared Printer (Issue #77, HIGH):** PR #78 OPEN / Draft. Founder approved baseline reconciliation Option A ([comment #7665593109](https://github.com/dangvien-dev/TechMaster-Deploy/pull/78#issuecomment-7665593109)): one normal merge of `main` `f75dd97` into `b04-shared-printer` (parents `7b02b83` and `f75dd97`); no rebase, no force-push, history kept. **Product code under test = `cca5c34541ce33d1f5a1bcae24c53412cd6421e2`**; `App/` and `update-source.json` are byte-identical to it; no version bump. The PR head SHA and the exact-head CI run are recorded in the PR #78 description (a commit cannot name its own CI run).
- **B04 evidence at `cca5c34`:**
  - **CI:** run `49065061818` success on merge head `d00daff` (pre-merge `48606206140` on `cca5c34`). The CI run for this handoff-only commit is recorded in the PR #78 report comment (a commit cannot name its own run).
  - **Block A** (runner `B04-20261214-095611`, `DANGVIEN-LT`, Windows PowerShell 5.1 Desktop, non-elevated): A1 151/151, A2 481, A3 56, A4 451, A5 PASS; exit 4 INCOMPLETE by design. Layer: REPORTED until the package is inspected.
  - **R1-01 on real machines** (Founder decision 14/12 replaces the VM):
    - Setup: client `DANGVIEN-LT` → server `KY-THUAT`, share `TOSHIBA457`, account `print`; field script v2 combines NetUseEnum snapshots with the app's JSONL logs.
    - Results: Case C/A/B PASS (C closes only its own session; A/B report `PRESERVED/PRE_EXISTING` and keep the session and the open handle). Layer: REAL_MACHINE, EXECUTION_VERIFIED. Evidence `evidence-B04-field-20261214-113418` is in PR #78.
  - **Real printer** (Toshiba via `KY-THUAT`): remote query `0x6ba` and Add-Printer `0x709` on every attempt. `Get-Printer -ComputerName KY-THUAT` fails the same way outside the app, so the server's spooler RPC is not reachable (environment). AC05/AC06 field evidence: DEFERRED (owner Founder); server root cause UNVERIFIED; no security policy changed.
  - **Architect review:** R1 = REQUEST FIXES ([comment #7594602794](https://github.com/dangvien-dev/TechMaster-Deploy/pull/78#issuecomment-7594602794)), fixes in `cca5c34`. R2 (last round) is pending on the exact head.
- **B04 limitations and findings:**
  - **F1** (HIGH, Issue #88): each app logon on a Present IPC$ session raises `UseCount` by 1 without releasing it. The session is never closed, and the owner can still close it cleanly.
  - **F2:** when the remote query already failed with RPC, the `0x709` message points the user to the share name (backlog, with #81).
  - **O1:** the `print` and `share` credentials for the same server replace each other on the client.
  - **Mock-only:** 2401/2404, `0x11b`, `0x3eb`.
  - **Unverified:** the `0x00000bcb` root cause.
  - **Race:** the IPC$ check-then-connect race is not claimed eliminated.
- **Office Rescue Phase 1 (Issue #82, MEDIUM):** PR #85 OPEN / Draft.
- **Backlog (not scoped):** #75 Fix Driver wording / ambiguous INF / USB on build 26200; #80 clone duplicate-SID 1326; #81 `0xbcb` wording.

## NEXT

1. Founder: attach the Block A package `B04-20261214-095611` (Lead inspects it to upgrade Block A from REPORTED).
2. Architect: R2 on the exact final head — R1-01..03, F1/F2 classification and directly affected regressions only; no R3.
3. Founder: decide B04 acceptance with the limitations above (F1 → #88, AC05/AC06 field DEFERRED, F2 backlog), then merge. PR #78 stays Draft until then.
4. Founder: approve or revise the Issue #88 brief (stacked on PR #78).

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. No fixed repository-wide PR cap; coordinate WIP by dependencies, scope overlap, ownership, CI and review capacity. Update this handoff in the relevant work PR. No direct commit to `main`; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
