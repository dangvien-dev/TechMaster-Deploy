# TechMaster Deploy — Current Handoff

**Updated:** 21/12/2026
**Authority:** Root [`CLAUDE.md`](../CLAUDE.md) is the sole operating rulebook. This file is a concise status/NEXT snapshot; verify live GitHub state before acting.

## Current state

- **Main baseline:** `main` = `c654aa390de6cdc7ea5e8de5649d2604e48de801`; `version.txt` = `2.2.33.0`. CI `Windows WPF validation` success ([run 50766715878](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/50766715878)).
- **Current work — Issue #92, RG-02 Release Gate (HIGH):** Founder chose it as the next work item on 21/12/2026. Draft PR #93 (`claude/rg-02-release-gate`), partial, synced with `main` `c654aa3` by merge commit (no rebase/force-push). Verify the live head and CI on GitHub.
  - **Founder decision 21/12/2026 (chat): scope narrowed to AC1, AC2, AC5.** AC3, AC4, AC6 moved to [Issue #109](https://github.com/dangvien-dev/TechMaster-Deploy/issues/109) (backlog, not approved; blocked on a separate automation identity). AC7 and the authorization tests in AC8 go with the gate (Lead Developer reading; Architect to confirm). Delivered: read-only workflow, verify-only `verify-index` (replaces `sync-index`), candidate/provenance checks.
  - Review: both rounds used (CLAUDE.md §3); R2 closed the AC5 P1 at `c47f3c7`. The later P2 fixes (`f5bb8d4`, `29a6ed3`, `de4ad5f`) have no recorded review.
  - Evidence: CI success at `ab64e83` (run 50778871655; 46 release-gate tests). **EXECUTION_VERIFIED, WINDOWS_VM (Founder-run, full transcript inspected)** at `ab64e83efe4641027f0bd7ea0673e108dc45f2d1` (4/4 blobs match the repo): guest computer name `DANGVIEN-HYPERV` (Founder's Hyper-V settings screenshot shows VM `TMD-Win11-VM02` on host `DANGVIEN`; the transcript does not name the VM, and a checkpoint taken before the run is not confirmed), Windows PowerShell 5.1.26100.4202, fresh clone, `VerifyIndex`, `Build-UpdateIndex -Check` and `Test-ReleaseGate.ps1` all exit 0, `Release gate tests passed: 46`, working tree clean after; evidence in `C:\Users\ndvie\_verification-output\RG-02\20261222-125015` (outside the repo). Earlier 41/41 at `c47f3c7` is superseded. **EXECUTION_VERIFIED, REAL_MACHINE (Founder-run, full transcript inspected)** at `ab64e83` (same 4 blobs): machine `DANGVIEN`, Windows 11 10.0.26100, Windows PowerShell 5.1.26100.4768, same 3 steps exit 0, 46 passed, tree clean; evidence `C:\Users\Dang Vien\_verification-output\RG-02\20261222-130037` (outside the repo). It exercises the release-gate tooling and workflow text only, not product runtime. NOT RUN: post-merge `verify-index` on `main`.
  - Risk if merged: `main` has no branch protection and nothing auto-syncs the index, so a stale `update-source.json` is only reported after merge. RG-01 ADR is on `main`. Compatibility Bridge remains P0.

- **T1-1 — computer health check (MEDIUM), Issue #116:** Founder approved spec Rev 1.3 on 25/12/2026. Branch `claude/t1-1-health-check`, Draft PR #117. Read-only; Architect code review round 1: REQUEST_CHANGES, F-06 (battery temp cleanup) fixed, waiting for re-check. Real desktop (`a5092d1`) and laptop (`8bcb071`): Founder-run, exit 0, REPORTED (summaries). Windows VM: NOT RUN, Founder waiver recorded in the PR #117 review; not a PASS. Both real-machine runs predate the F-06 fix. DEFERRED: failing or hanging disk, disk with `Wear` above 0, several batteries. T1-1b (direct SMART/NVMe log) is not approved.

## Recently closed

- **T0 — misleading guidance (LOW):** PR #115 merged (`712a461`). #75 items 2-3, #80 item 3 and the #81 root cause stay open. NOT RUN: visual check of the two Fix Driver confirmations.
- **B04-F1, Issue #88 (HIGH): CLOSED.** PR #89 merged (`c78a602`). Founder-accepted limits, not field PASS: F5 full Apply on Absent DEFERRED; F6 Unknown NOT RUN; F3 passed only in the separate C3 run (no runner manifest); client and server were the same machine; TOCTOU not eliminated.
- **Checker v1, Issue #105 (MEDIUM): CLOSED.** PR #106 merged (`7ce90e2`).
- **Approval lifecycle, Issue #107 (MEDIUM): CLOSED.** PR #108 merged by Founder (`c654aa3`). It scans only the approval's own Issue/PR thread; legacy approvals are `UNVERIFIED`.
  - Architect R2 (HEAD `3542964`): P2-01 and P2-02 resolved; Windows PowerShell 5.1 run `PASS=102 FAIL=0 DEFERRED=0` classified REPORTED.
  - **Windows VM at `3542964`: NOT RUN** (earlier VM run at `8f832a8`: `PASS=100 FAIL=0`, REPORTED). The `c654aa3` commit message states Founder accepted this gap for the merge.

## Not proven

- Live Checker smoke test against GitHub: NOT RUN.
- CI does not run `tools/Test-Checker.ps1`.

## NEXT

1. Founder: decide on RG-02 merge (accept the stale-index risk in writing, then separate explicit merge approval). VM and real-machine runs are done.
2. Founder decision pending: whether to authorize a live read-only GitHub smoke test.
3. Founder decision pending: production PolicyScope D3–D10.
4. RG-02 merge needs: green CI on the exact head, both validations, Founder acceptance of the stale-index risk, and separate merge approval. Other open issues: #84, #81, #80, #75, #70.

## Boundaries

Founder owns priority, scope, risk acceptance, work-item acceptance and merge. ChatGPT is Architect; Claude Code is Lead Developer / Primary Executor. No direct commit to `main`, no Draft-to-Ready transition and no merge without explicit Founder approval. Keep this handoff concise; update it only within the relevant work PR.
