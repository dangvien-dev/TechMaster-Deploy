# TechMaster Deploy — Current Handoff

**Updated:** 25/12/2026
**Authority:** Root [`CLAUDE.md`](../CLAUDE.md) is the sole operating rulebook. This file is a concise status/NEXT snapshot; verify live GitHub state before acting.

## Current state

- **Main baseline:** `main` = `712a461612ab60d10513d72a1c7ca044aead0e5f`; `version.txt` = `2.2.33.0`. CI `Windows WPF validation` success ([run 51740071767](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/51740071767)).
- **Current work — [Issue #109](https://github.com/dangvien-dev/TechMaster-Deploy/issues/109), RG109 Canary Test 2 (HIGH):** open, **not accepted**. Test 2B ran on 25/12/2026 on `main` `705b17a`, authorized by Founder ([decision](https://github.com/dangvien-dev/TechMaster-Deploy/issues/109#issuecomment-8057986701)); [plan Rev 2](https://github.com/dangvien-dev/TechMaster-Deploy/issues/109#issuecomment-8057740316), [final record](https://github.com/dangvien-dev/TechMaster-Deploy/issues/109#issuecomment-8058549500).

  | Run | Target | Result |
  |---|---|---|
  | R1 [51737487919](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/51737487919) | branch, unauthorized | MET; Rule Suite `6086620970`, ruleset `30234165` |
  | R2 [51738352449](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/51738352449) | branch, authorized | MET; created, verified, removed |
  | R3 [51738603661](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/51738603661) | tag, unauthorized | MET; Rule Suite `6086726843`, ruleset `30234282` |
  | R4 [51739244047](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/51739244047) | tag, authorized | **NOT MET**: `cleanup=FAILED` |

  - **R4:** the App did delete the tag (HTTP 204; suite `6086796995`), but the job's single read right after the delete still returned it. An outdated read is the likely cause, not proven. **Founder accepted R4 with this deviation on 25/12/2026** ([decision, option A](https://github.com/dangvien-dev/TechMaster-Deploy/issues/109#issuecomment-8058680134)). That covers this deviation only: not a pass, not Q4, not Issue #109.
  - R1 and R3 stay `INCONCLUSIVE` in the job; `REJECTED_BY_RULESET` is an out-of-band attribution from Founder-run Rule Insights (summaries inspected, `REPORTED`). The same applies to the earlier run `51212130041` ([Architect review](https://github.com/dangvien-dev/TechMaster-Deploy/pull/113#issuecomment-8050801558)).
  - **Contract Q4, branch:** R1 then R2 on the same exact ref, both MET.
  - **Contract Q4, tag: OPEN** ([Architect review](https://github.com/dangvien-dev/TechMaster-Deploy/issues/109#issuecomment-8058737783)). Q4 needs the same exact target to be denied and then allowed; R3 and R4 used two different tags. The contract also puts `run_id` in the tag name ([items 1, 3 and 4](https://github.com/dangvien-dev/TechMaster-Deploy/issues/109#issuecomment-7971756977)), so no two runs can share a tag as written.
  - **Limits:** ref creation only; update and deletion by GITHUB_TOKEN not tested. AC6 and AC8 are not claimed as fully met. `main` moved to `712a461` before the final collection, against the planned freeze; all four runs used `705b17a`. Architect confirmed run and ref state independently, but cannot read Rule Suites.
  - No canary ref is left. Rulesets, Environment and workflows are unchanged.
  - The tag gap and the post-delete check are now in [Issue #118](https://github.com/dangvien-dev/TechMaster-Deploy/issues/118).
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

1. [Issue #118](https://github.com/dangvien-dev/TechMaster-Deploy/issues/118) (HIGH, **proposed, not approved**): prove one exact tag is denied and then allowed, and fix the canary re-read checks. Founder chose this on 25/12/2026 (chat). Next: Architect amends the tag naming in the contract and reviews the brief; then Founder decides. No workflow change or dispatch before that. The overall Canary disposition (#109) follows.
2. Founder: decide whether to close #92 for its narrowed scope.
3. Founder decision pending: whether to authorize a live read-only GitHub smoke test.
4. Founder decision pending: production PolicyScope D3–D10. Other open issues: #84, #81, #80, #75, #70.

## Boundaries

Founder owns priority, scope, risk acceptance, work-item acceptance and merge. ChatGPT is Architect; Claude Code is Lead Developer / Primary Executor. No direct commit to `main`, no Draft-to-Ready transition and no merge without explicit Founder approval. Keep this handoff concise; update it only within the relevant work PR.
