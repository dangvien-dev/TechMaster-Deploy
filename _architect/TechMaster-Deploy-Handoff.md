# TechMaster Deploy — Current Handoff

**Updated:** 21/12/2026
**Authority:** Root [`CLAUDE.md`](../CLAUDE.md) is the sole operating rulebook. This file is a concise status/NEXT snapshot; verify live GitHub state before acting.

## Current state

- **Main baseline — SOURCE_VERIFIED:** `main` = `09a2a32393439fcba36dc2d1961bdc1324ba51e6`; `version.txt` = `2.2.33.0`.
- **Current work — Issue #105:** [Checker v1 — read-only GitHub consistency CLI (MEDIUM)](https://github.com/dangvien-dev/TechMaster-Deploy/issues/105), OPEN. Allowlist: the three files under `tools/Checker/` and `tools/Test-Checker.ps1`.
- **PR #106:** [Checker v1](https://github.com/dangvien-dev/TechMaster-Deploy/pull/106), OPEN / Ready for review (Founder decision; Founder marked it Ready on 21/12/2026 00:59 +07) / unmerged. Branch `claude/issue-105-checker-v1`; base `09a2a32393439fcba36dc2d1961bdc1324ba51e6`. Always verify the live PR head and CI from GitHub.
- **Founder acceptance — NARROW ACCEPTANCE:** Founder accepts Checker v1 within the locked Issue #105 scope, including the three Round 1 fixes and approval-revocation heuristic in `989b8c5`. The residual limitation remains explicit: revocation in a separate GitHub comment is not detected; `founder_approval.verified` verifies only the referenced comment under the implemented heuristic and must not be interpreted as global/current approval status. Approval lifecycle/revocation detection is tracked separately as backlog [Issue #107](https://github.com/dangvien-dev/TechMaster-Deploy/issues/107) (not approved; needs Architect specification and Founder approval).
- **Architect Round 2 — COMPLETE:** At PR HEAD `b3f2ffffce37019a7d285737aed55099d95edaec`, all three findings were source-reviewed; no regression found in scope. NEXT interpretations confirmed: cross-repository refs => UNVERIFIED; a closed but extant Issue is resolvable. Approval heuristic limitations are accepted as documented, not solved.
- **Current code SHA:** `989b8c5c53a8daa9f9d100515a542193bed0eab2` also rejects approvals revoked or withdrawn on another line (residual risk disclosed in the Round 2 request); dev host PS 5.1.26100.4768 `PASS=85 FAIL=0 DEFERRED=0` (Red first at `67a6354`).
- **Evidence — EXECUTION_VERIFIED, WINDOWS_VM (Founder-run, full transcript inspected)** at `1a0330ebdebf1f93a3c6b2b643cfed436eec13cb` (code blobs = `989b8c5`, 3/3 match): VM `DANGVIEN-HYPERV`, Windows 11 Pro 10.0.26100, Windows PowerShell 5.1.26100.4202, clone + temporary detached worktree, `Test-Checker.ps1 -RequirePS51` -> `PASS=85 FAIL=0 DEFERRED=0 TOTAL=85`, exit 0 (git-scope test ran). Manifest SHA-256 verified for summary/test log/transcript; worktree removed; clone HEAD/status unchanged. Evidence retained by Founder outside the repository: `C:\Users\ndvie\_verification-output\ISSUE-105-PR106-20261221-005250`.
- **Previous code SHA:** `6c41a8a9002a18916ada0b89fb01864629f66f52` fixes the three Architect findings at `5826f96` (approval APPROVED-marker semantics, full Issue/PR URLs in NEXT, static scope test with the separate Handoff exception). Lead Developer run on the development host, Windows PowerShell 5.1.26100.4768, `Test-Checker.ps1 -RequirePS51`: `PASS=85 FAIL=0 DEFERRED=0`, exit 0 (new tests Red first at `5826f96`).
- **Superseded evidence — EXECUTION_VERIFIED, WINDOWS_VM (Founder-run, transcript inspected)** at `b0513b18a89e39f9ba88bc067a2a240bc104c3cc` (code blobs = `6c41a8a`, 3/3 match; does not cover `989b8c5`): VM `DANGVIEN-HYPERV`, Windows 11 Pro 10.0.26100, Windows PowerShell 5.1.26100.4202, fresh clone + temporary detached worktree, `Test-Checker.ps1 -RequirePS51` -> `PASS=85 FAIL=0 DEFERRED=0 TOTAL=85`, exit 0 (git-scope test ran). Manifest verified; worktree removed; clone HEAD/status unchanged. Evidence retained by Founder outside the repository: `C:\Users\ndvie\_verification-output\ISSUE-105-PR106-20261221-004437`.
- **Superseded evidence — EXECUTION_VERIFIED, WINDOWS_VM** at `399030e` (does not cover `6c41a8a`): `Test-Checker.ps1 -RequirePS51` on Hyper-V VM `TMD-Win11-VM02`, Windows PowerShell 5.1.26100.4202: `PASS=79 FAIL=0 DEFERRED=1 TOTAL=80`, exit 0. Architect accepted it (PR #106 comment 7890935988). The one DEFERRED test (git-scope; not a git checkout) stays DEFERRED; scope verified separately by `git diff`.
- **Not proven:** live GitHub smoke test is NOT RUN. CI `Windows WPF validation` does not run `Test-Checker.ps1`.
- **Execution deviations (Founder-approved, not pre-approved by Architect):** Step 4a changed VM `CheckpointType` Disabled to Standard; Step 7a enabled Guest Service Interface after restore; Step 12 used a replacement restore block. Step 4 failed twice (second was a visibility delay, checkpoint verified) and Step 7 stopped at exit 3 before 7a. `CheckpointType`/GSI originals were captured after restore, just before each change; `AutomaticCheckpointsEnabled=False` before restore. All three were restored and read back.
- **External evidence (retained outside the repository by Founder; nothing committed):** VM evidence ZIP SHA-256 `43ada8ded51bf824f7fa4064a5ee309b58581fcd19ce78696fcadcedd3bfa3a7`, with the host-side step transcripts.
- **Release metadata:** no version bump; `version.txt` stays `2.2.33.0`.

## NEXT

1. Founder decision pending: whether to authorize a live read-only GitHub smoke test.
2. Founder decision pending: production PolicyScope D3–D10.
3. PR #106 is Ready for review by Founder decision. Merge is NOT authorized; it requires separate explicit Founder approval.

## Boundaries

Founder owns priority, scope, risk acceptance, work-item acceptance and merge. ChatGPT is Architect; Claude Code is Lead Developer / Primary Executor. No direct commit to `main`, no Draft-to-Ready transition and no merge without explicit Founder approval. Other independent open PRs: #95, #93, #91; do not modify them under Issue #105. Keep this handoff concise; update it only within the relevant work PR.
