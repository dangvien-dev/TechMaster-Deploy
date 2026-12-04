# TechMaster Deploy — Current Handoff

**Updated:** 04/12/2026

**Authority:** Root [`CLAUDE.md`](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** release **2.2.33.0**, merge commit `a0472dcd058b94470a22824ecf60d7cfe041fb42` (base of PR #41; release verified from `version.txt`).
- **PR #39: MERGED (04/12/2026).** LAN Share host-side Batch 1 P1 corrections. Reviewed code HEAD `7a31bb6ff9e9d2a68c92f030e41e473a4e70b2df`; CI [#47185084892](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47185084892) succeeded; Founder confirmed VM snapshot and internal-machine validation (logs not inspected). No post-merge CI run was found; do not claim one passed.
- **Batch Execution Protocol v1.0** is in root `CLAUDE.md`. **LAN-01 / ARCH-02 audits:** STOPPED by Founder; historical only.
- **B2-01 — Client Connect reliability and failure handling (PR #41, draft, HIGH, no version bump):** Founder approved scope and risk 04/12/2026. Changed: `LanConnect.Core.ps1`, `LanConnect.Native.cs`, `Test-LanConnect.ps1`, `update-source.json`.
- **B2-01 CI:** latest code head `f677fe5`: run [47380351450](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47380351450) (Windows PowerShell 5.1.26100.33822): `Test-LanConnect` 133 (incl. one Windows-only real-boundary assertion), `Test-PrinterConnect` 102, `Test-LanShareWpf` 37, `Test-Encoding` 144/144, `Build-UpdateIndex -Check` OK. Before round 1: `3e1d30e` run 47375569207 (113 / 102 / 144) and `f535814` run 47356582528 plus the Founder's PS 5.1 run (five steps exit 0).
- **B2-01 review round 1 (Architect, CHANGES REQUIRED, two blocking findings), fixed in `f677fe5`:** **R1-01** — the result of closing the test connection was discarded. `TestConnectionChecked` now returns `Code` + `CleanupProblem`; `ToTestResult` treats 0, 2250, 2401, 2404 as not a problem and keeps any other code, and `Connect-DeployLanShare` throws before the credential is saved (disconnect stays non-forced; PrinterConnect's forced overload unchanged; cleanup code logged). **R1-02** — `Write-DeployDriveMapping` snapshots the six values and kinds of an existing key and restores them on a failed write (values that were absent are removed; one failed restore does not stop the rest and is reported; unreadable key means nothing is written). Mock/CI only; 18 mutation checks all caught. Cleanup classification follows the documented `WNetCancelConnection2` codes: the real code in the mapped-drive / open-files case was never observed because it was discarded; a real cancel failure cannot be induced safely.
- **B2-01 VM evidence** (snapshot VM, PS 5.1, non-elevated; logs `_verification-output/B2-01-vm/`, not committed): wrong password gives 86 and keeps the saved credential (user and `LastWritten` unchanged); the test runs at share level; a credential is saved only after the test returned 0; 1219 also for the same account with a different password; no password in logs. A same-account mapped drive with an open file survived the test with or without force (benefit of the non-forced disconnect not demonstrated).
- **B2-01 internal-machine validation** (Founder, Windows 11 26100.4768, PS 5.1.26100.4768, non-elevated; clone at `f6a129c`, app code = `f535814`; server = the VM `\\192.168.1.166\TestB01`, `TestUserA`; logs `_verification-output/B2-01-internal/`, not committed): wrong password 86 / 1326 saved nothing; **1219 ×5** (four with an Explorer window open on the share, one with `Y:` in use; after the Founder disconnected `Y:` the retry reached the server; cause not isolated); **67 for two problems** (server off ~42 s, share missing ~1 s); success flow test 0 → credential → shortcut → `Y:`, all persisted after sign out/in (`cmdkey` shows Target `192.168.1.166`, Domain Password, `TestUserA`), no password prompt (observation, same account); two failed attempts after saving left the credential unchanged. Block 2 "FAIL 1" was a defect in the check (`Target: <server>` format), not in the product. Not evidenced on a real machine: registry/shortcut failures, registry restore, failed test-connection cleanup, partial success, negative user guard (mock tests only), saved credential vs logon identity (same account), the `3e1d30e` text.
- **B2-01 text changes:** `f535814` — 1219 names a different account *or password*, asks to re-check it and disconnect network drives, restart usually not enough. `3e1d30e` (Founder-approved option B, text only) — 67 also names a powered-off or unreachable share server; 1219 also asks to close Explorer windows open on that computer. `PrinterConnect` shares the helper and shows the same text; no logic changed. The `3e1d30e` text is verified by CI only and has not been seen on a real machine.

## B2-01 frozen scope

- **IN:** UNC validation; test-before-save Credential Manager flow; preserve existing credential on failed login; native connection lifecycle and error 1219; HKCU drive-mapping write/verification/error handling; shortcut and partial-success reporting; focused tests.
- **OUT:** credential/security redesign; WPF redesign/integration; Update Engine/Worker Runspace; printer `0x000003eb`; broad network/IP redesign; LAN Share host-side work.
- **Acceptance:** correct/wrong password; 1219; server/share unavailable; credential replaced only after a successful test; current-user guard; Registry mapping and shortcut failures; partial-success reporting; no secrets in logs.
- **Validation:** focused tests and CI; PS 5.1, native API, Credential Manager and Registry on the snapshot VM; Founder internal-machine validation before acceptance.

## NEXT

- B2-01: Architect review **round 2 (final)**, limited to R1-01, R1-02 and their regression surface; then Founder decides accept / narrow / cancel; merge separately authorized. Claude Code does not merge.
- Backlog (outside frozen scope, not done): (1) the interactive-user guard falls back to the app account when Explorer's owner cannot be read (existing behavior, kept and tested); (2) a TCP 445 reachability check before connecting would tell a powered-off server from a missing share (option C, not approved).
- Stop and request Founder approval before any scope/risk expansion or change to protected components.

## Governance boundaries

- **FOUNDER-DECISION-PROCESS-RESET-01:** Founder owns priority, scope/risk, acceptance and merge; Claude Code is Lead Developer / Primary Executor; ChatGPT is Architect for MEDIUM/HIGH. Risk-based completion path; no Phase Gate; maximum two review rounds.
- **FOUNDER-DECISION-ARCH-SCOPE-01:** Architect handles approved documentation, CI/CD and non-core Quick Fixes; core logic, Update Engine, Worker Runspace and security mechanisms go to the Lead Developer with independent Architect review.
- WIP maximum two open PRs; handoff maximum one page, updated in the relevant work PR. No direct commit to `main`; no merge without explicit Founder approval. Keep Windows security: no Everyone/Guest, no Public/Any firewall exposure, no disabling Defender/Firewall/UAC, no weakened print security.
