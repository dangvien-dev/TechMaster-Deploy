# TechMaster Deploy — Current Handoff

**Updated:** 04/12/2026

**Authority:** Root [`CLAUDE.md`](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** release **2.2.33.0**, merge commit `a0472dcd058b94470a22824ecf60d7cfe041fb42` (base of PR #41; release verified from `version.txt`).
- **PR #39: MERGED (04/12/2026).** LAN Share host-side Batch 1 P1 corrections. Reviewed code HEAD `7a31bb6ff9e9d2a68c92f030e41e473a4e70b2df`; CI [#47185084892](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47185084892) succeeded; Founder confirmed VM snapshot and internal-machine validation (logs not inspected). No post-merge CI run was found; do not claim one passed.
- **Batch Execution Protocol v1.0** is in root `CLAUDE.md`. **LAN-01 / ARCH-02 audits:** STOPPED by Founder; historical only.
- **B2-01 — Client Connect reliability and failure handling (PR #41, draft, HIGH, no version bump):** Founder approved scope and risk 04/12/2026. Changed: `LanConnect.Core.ps1`, `LanConnect.Native.cs` (comment only), `Test-LanConnect.ps1`, `update-source.json`.
- **B2-01 CI:** latest code head `3e1d30e`: run [47375569207](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47375569207) (Windows PowerShell 5.1.26100.33822): `Test-LanConnect` 113, `Test-PrinterConnect` 102, `Test-Encoding` 144/144, `Build-UpdateIndex -Check` OK. Earlier head `f535814`: CI 47356582528 and Founder's Windows PowerShell 5.1 run, all five steps exit 0 (log `_verification-output/B2-01/verify-20261204-214524.log`, not committed; machine and elevation not recorded).
- **B2-01 VM evidence** (snapshot VM, PS 5.1.26100.6584, non-elevated; logs `_verification-output/B2-01-vm/`, not committed): wrong password gives 86 and keeps the saved credential; test runs at share level; a credential is saved only after the test returned 0; three failed attempts left the stored user and `LastWritten` unchanged with no credential events; 1219 also occurs for the **same** account with a different password; no password in logs. With a same-account mapped drive and an open file the test returned 0 and drive and file stayed intact with or without force (benefit of the non-forced disconnect **not** demonstrated); a plain UNC connection of the same account is closed by the test.
- **B2-01 internal-machine validation** (Founder, DANGVIEN, Windows 11 26100.4768, PS 5.1.26100.4768, non-elevated; clone at `f6a129c`, app code = `f535814`; server = the VM `\\192.168.1.166\TestB01`, account `TestUserA`; logs `_verification-output/B2-01-internal/`, not committed):
  - Wrong password: 86 (~23 s) and 1326 (~3 s); each failure saved nothing and the app logs held no password.
  - **1219 ×5:** four with an Explorer window open on the share (`Win32_NetworkConnection` and `net use` listed no connection), one with `Y:` of the same account in use. Not seen after sign out/in. Not isolated: sign out also cleared everything else.
  - **67 for two different problems:** server powered off (ping and TCP 445 unanswered) took ~42 s; share name missing on a running server took ~1 s. Windows gave the same code, so the 67 text could mislead.
  - **Success:** test 0, `credential-saved`, `shortcut-created`, `drive-mapped`. After sign out/in: `Y:` readable, `HKCU\Network\Y` RemotePath correct (UserName 0), shortcut target correct, `cmdkey` shows Target `192.168.1.166`, Domain Password, User `TestUserA`; opening `Y:` and the shortcut asked for no password (Founder observation for the same account and target only).
  - **Credential kept on failure:** after the credential was saved, two failed attempts (1219, 1326) left no `credential-saved` event and the `cmdkey` entry unchanged (target, type, user; password and `LastWritten` are not readable there).
  - Block 2 summary reads "FAIL 1": its Credential Manager check looked for `target=<server>`, the real output is `Target: <server>`. Confirmed from the raw lines in the transcript; check defect, not a product defect.
  - **Open point:** `HKCU\Network\Y` was present at 23:20 (Block 2) and absent at 23:32, and the app log has no event that removes a drive. The cause is not yet confirmed with the Founder (a manual disconnect after the 1219 hint at 23:26 is possible). Treat it as unexplained until confirmed.
  - **Not evidenced on a real machine:** Registry and shortcut write failures and partial success (mock tests only); a negative interactive-user guard case; use of the saved credential at sign-in separate from the logon identity (same account). The app was started unelevated through the `.ps1`, not through the elevated exe.
- **B2-01 text changes:** `f535814` — 1219 names a different account *or password*, asks to re-check it and disconnect network drives, restart usually not enough. `3e1d30e` (Founder-approved option B, text only) — 67 also names a powered-off or unreachable share server; 1219 also asks to close Explorer windows open on that computer. `PrinterConnect` shares the helper and shows the same text; no logic changed. The `3e1d30e` text is verified by CI only and has not been seen on a real machine.

## B2-01 frozen scope

- **IN:** UNC validation; test-before-save Credential Manager flow; preserve existing credential on failed login; native connection lifecycle and error 1219; HKCU drive-mapping write/verification/error handling; shortcut and partial-success reporting; focused tests.
- **OUT:** credential/security redesign; WPF redesign/integration; Update Engine/Worker Runspace; printer `0x000003eb`; broad network/IP redesign; LAN Share host-side work.
- **Acceptance:** correct/wrong password; 1219; server/share unavailable; credential replaced only after a successful test; current-user guard; Registry mapping and shortcut failures; partial-success reporting; no secrets in logs.
- **Validation:** focused tests and CI; PS 5.1, native API, Credential Manager and Registry on the snapshot VM; Founder internal-machine validation before acceptance.

## NEXT

- B2-01: Architect review round 1 against the frozen criteria; Founder acceptance; then separate merge authorization. Claude Code does not merge.
- Backlog (outside frozen scope, not done): (1) the interactive-user guard falls back to the app account when Explorer's owner cannot be read (existing behavior, kept and tested); (2) a TCP 445 reachability check before connecting would tell a powered-off server from a missing share (option C, not approved).
- Stop and request Founder approval before any scope/risk expansion or change to protected components.

## Governance boundaries

- **FOUNDER-DECISION-PROCESS-RESET-01:** Founder owns priority, scope/risk, acceptance and merge; Claude Code is Lead Developer / Primary Executor; ChatGPT is Architect for MEDIUM/HIGH. Risk-based completion path; no Phase Gate; maximum two review rounds.
- **FOUNDER-DECISION-ARCH-SCOPE-01:** Architect handles approved documentation, CI/CD and non-core Quick Fixes; core logic, Update Engine, Worker Runspace and security mechanisms go to the Lead Developer with independent Architect review.
- WIP maximum two open PRs; handoff maximum one page, updated in the relevant work PR. No direct commit to `main`; no merge without explicit Founder approval. Keep Windows security: no Everyone/Guest, no Public/Any firewall exposure, no disabling Defender/Firewall/UAC, no weakened print security.
