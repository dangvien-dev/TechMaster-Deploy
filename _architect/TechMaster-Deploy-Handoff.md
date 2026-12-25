# TechMaster Deploy — Current Handoff

**Updated:** 25/12/2026
**Authority:** Root [`CLAUDE.md`](../CLAUDE.md) is the sole operating rulebook. This file is a concise status/NEXT snapshot; verify live GitHub state before acting.

## Current state

- **Main baseline:** `main` = `705b17a9df1521040fc781ebba5e8954b1392675`; `version.txt` = `2.2.33.0`. CI `Windows WPF validation` success ([run 51209342228](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/51209342228)).
- **Current work — [Issue #109](https://github.com/dangvien-dev/TechMaster-Deploy/issues/109), RG109 Canary Test 2 (HIGH):** open, **not accepted**. Canary workflows merged in PR #110 and PR #113; CODEOWNERS in PR #112. Results on `main` `705b17a`, branch target `refs/heads/rg109-canary-release` only:
  - Authorized run [51211789887](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/51211789887): success; the App created, verified and removed the ref.
  - Unauthorized run [51212130041](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/51212130041): App federation `DENIED` (HTTP 401); GITHUB_TOKEN ref creation got HTTP 422 `Reference update failed`; ref absent afterwards. The job reported `INCONCLUSIVE` and failed closed.
  - **Attribution of the 422 (25/12/2026): `REJECTED_BY_RULESET`, out-of-band.** Founder-run Rule Insights, reviewed by Architect ([comment](https://github.com/dangvien-dev/TechMaster-Deploy/pull/113#issuecomment-8050801558)); `REPORTED` for Lead, who has not seen the package. Ruleset `30234165` (`RG109-canary-branch`, active); Rule Suite `6031053053`: `github-actions[bot]`, `creation=fail`; suites `6031024615` and `6031024946`: `rg109-canary-publisher[bot]`, `bypass` for create and delete. Package `_verification-output/RG109-422-20261225-072606` on `DANGVIEN-LT` (not committed).
  - The in-job classifier stays unchanged: GITHUB_TOKEN cannot read Rule Insights, and HTTP status/message alone does not identify the cause. Diagnosis: [comment](https://github.com/dangvien-dev/TechMaster-Deploy/pull/113#issuecomment-7974182027).
  - **Open contract Q4 gaps:** tag target NOT RUN; for the branch target the authorized run came before the unauthorized probe, so the required order was not met.
- **Issue #92, RG-02 (HIGH):** PR #93 merged by Founder (`c0dff5d`) for AC1, AC2, AC5; AC3, AC4, AC6 are in #109. Founder accepted the stale-index risk: a mismatched `update-source.json` is reported on `main`, not repaired. Post-merge `verify-index` succeeded on `main` ([run 50988312043](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/50988312043)). The issue is still open. Compatibility Bridge remains P0.

- **T0 — misleading guidance (LOW):** Founder approved 25/12/2026. Branch `claude/t0-misleading-guidance`, Draft PR: message text for 1326 (#80 items 1-2), `0x00000bcb` with the driver already installed (#81) and the two Fix Driver confirmations (#75 item 1, plus the CAB dialog). #75 items 2-3, #80 item 3 and the #81 root cause stay open.

## Recently closed

- **B04-F1, Issue #88 (HIGH): CLOSED.** PR #89 merged (`c78a602`). Founder-accepted limits, not field PASS: F5 full Apply on Absent DEFERRED; F6 Unknown NOT RUN; F3 passed only in the separate C3 run (no runner manifest); client and server were the same machine; TOCTOU not eliminated.
- **Checker v1, Issue #105 (MEDIUM): CLOSED.** PR #106 merged (`7ce90e2`).
- **Approval lifecycle, Issue #107 (MEDIUM): CLOSED.** PR #108 merged by Founder (`c654aa3`). It scans only the approval's own Issue/PR thread; legacy approvals are `UNVERIFIED`.
  - Architect R2 (HEAD `3542964`): P2-01 and P2-02 resolved; Windows PowerShell 5.1 run `PASS=102 FAIL=0 DEFERRED=0` classified REPORTED.
  - **Windows VM at `3542964`: NOT RUN** (earlier VM run at `8f832a8`: `PASS=100 FAIL=0`, REPORTED). The `c654aa3` commit message states Founder accepted this gap for the merge.

## Not proven

- Live Checker smoke test against GitHub: NOT RUN.
- CI does not run `tools/Test-Checker.ps1`.

## NEXT

1. Founder: decide how to handle the two #109 Q4 gaps (authorize further canary runs, or accept the named limitation), then the overall Canary disposition. No dispatch without Founder authorization.
2. Founder: decide whether to close #92 for its narrowed scope.
3. Founder decision pending: whether to authorize a live read-only GitHub smoke test.
4. Founder decision pending: production PolicyScope D3–D10. Other open issues: #84, #81, #80, #75, #70.

## Boundaries

Founder owns priority, scope, risk acceptance, work-item acceptance and merge. ChatGPT is Architect; Claude Code is Lead Developer / Primary Executor. No direct commit to `main`, no Draft-to-Ready transition and no merge without explicit Founder approval. Keep this handoff concise; update it only within the relevant work PR.
