# TechMaster Deploy — Current Handoff

**Updated:** 04/12/2026

**Authority:** Root [`CLAUDE.md`](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** release **2.2.33.0**, merge commit `a0472dcd058b94470a22824ecf60d7cfe041fb42` (verified as the current main base SHA when PR #41 was opened; release `2.2.33.0` verified from `version.txt`).
- **PR #39: MERGED (04/12/2026).** LAN Share host-side Batch 1 P1 corrections only. Reviewed code HEAD: `7a31bb6ff9e9d2a68c92f030e41e473a4e70b2df`; final PR branch included handoff/description update `be3b2baaaad17b7e6e779a0efac32e39d499f40f`. Merge commit verified on `main`.
- **PR #39 validation:** CI [#47185084892](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47185084892) succeeded on the reviewed PR code head. Founder confirmed VM snapshot and internal-machine validation. Detailed logs/snapshot identifiers were not independently inspected. No separate post-merge push CI run was found; do not claim post-merge CI passed.
- **Batch Execution Protocol v1.0:** Founder approved; integrated into root `CLAUDE.md`. The specialist skill `techmaster-deploy-architect` was not found in the available skill catalog; root `CLAUDE.md` remains authoritative.
- **LAN-01 / ARCH-02 audits:** STOPPED by Founder decision. Historical records only; do not restart.
- **B2-01 — Client Connect reliability and failure handling:** Founder explicitly approved scope and **HIGH** risk on 04/12/2026. Implemented on this PR branch (`LanConnect.Core.ps1`, `LanConnect.Native.cs`, `Test-LanConnect.ps1`, regenerated `update-source.json`); no version bump.
- **B2-01 evidence (code head `f535814`):** CI run [47356582528](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47356582528) (windows-latest, PowerShell 5.1, PR merge ref `886af3d` onto base `a0472dc`) succeeded: `Test-LanConnect` 111, `Test-PrinterConnect` 102, `Test-LanShareWpf` 37, encoding, `Build-UpdateIndex -Check`. Founder ran the verification block on Windows PowerShell 5.1.26100.6584 at exact HEAD `f535814` (repo `C:\Projects\TechMaster-Deploy`): all five steps exit 0 (`_verification-output/B2-01/verify-20261204-214524.log`, not committed; only the summary was returned, so machine and elevation are not recorded). The earlier run at `3cc6f0e` (CI 47233721935; machine DANGVIEN, elevated) also passed; code since then is only the 1219 text and one `LanConnect.Native.cs` comment. Linux pwsh 7.4 shim runs are supplementary only.
- **B2-01 VM evidence (snapshot VM, Windows PowerShell 5.1.26100.6584, non-elevated; logs in `_verification-output/B2-01-vm/`, not committed):** wrong password gives 86 and keeps the saved credential; the test runs at share level (`\\server\share`, not the subfolder); a success saves the credential only after the test returned 0; three failed attempts (other account wrong password 86, same account wrong password 86, same account wrong password while a connection exists 1219) left the stored credential's user and `LastWritten` unchanged and the app log had no credential events; 1219 also occurs for the **same** account with a different password, not only for a different account; logs held no password. With a same-account mapped drive and an open file the test returned 0 and drive and file stayed intact **with or without force**: the non-forced disconnect is harmless but its benefit is **not** demonstrated; a plain UNC connection of the same account is closed by the test.
- **B2-01 not yet evidenced on a real machine (HIGH):** server/share unreachable; Registry and shortcut failure and partial success (mock tests only); interactive-user guard; internal-machine validation. On the VM the persistent drives reconnected under the logon identity, so use of the saved credential at sign-in is not proven.
- **B2-01 change after VM evidence (in `f535814`):** the error 1219 text now names a different account *or password*, tells the user to re-check the password and disconnect network drives, and says a restart usually is not enough (a real same-account wrong-password run was blamed on "another account"). The helper is shared, so `PrinterConnect` shows the same text; no printer logic changed. `Test-LanConnect` was extended to 111 assertions (RED first, mutation-checked); CI and Windows 5.1 pass (above).

## B2-01 frozen scope

- **IN:** UNC validation; test-before-save Credential Manager flow; preserve existing credential on failed login; native connection lifecycle and error 1219; HKCU drive-mapping write/verification/error handling; shortcut and partial-success reporting; focused tests.
- **OUT:** credential/security redesign; WPF redesign/integration; Update Engine/Worker Runspace; printer `0x000003eb`; broad network/IP redesign; LAN Share host-side work.
- **Acceptance:** correct/wrong password; 1219; server/share unavailable; existing credential replacement only after successful test; current-user guard; Registry mapping and shortcut failures; partial-success reporting; no secrets in logs.
- **Validation:** focused tests and relevant CI; Windows PowerShell 5.1/native API/Credential Manager and Registry behavior on snapshot VM; Founder internal-machine validation before acceptance. CI alone is insufficient for HIGH risk.
- **Roles:** Claude Code implements; ChatGPT independently reviews (maximum two rounds); Founder owns acceptance and separate merge approval.

## NEXT

- B2-01: internal-machine validation (HIGH, Founder); Architect review round 1 against the frozen criteria; Founder acceptance, then separate merge authorization. Optional on the VM: unreachable server and a controlled shortcut failure (both mock-only so far).
- Backlog, not done (outside frozen scope): the interactive-user guard still falls back to the app account when Explorer's owner cannot be read (existing behavior, kept and tested).
- Stop and request Founder approval before any scope/risk expansion or changes to protected components.
- Architect reviews against frozen acceptance criteria; Founder decides acceptance and separately authorizes merge.

## Governance boundaries

- **FOUNDER-DECISION-PROCESS-RESET-01:** Founder owns priority, scope/risk approval, acceptance and merge; Claude Code is Lead Developer / Primary Executor; ChatGPT is Architect for MEDIUM/HIGH. Risk-based completion path; no project-wide Phase Gate; maximum two review rounds.
- **FOUNDER-DECISION-ARCH-SCOPE-01:** Architect handles approved documentation, CI/CD and non-core Quick Fixes; core business logic, Update Engine, Worker Runspace and security-mechanism implementation go to Lead Developer for implementation and independent Architect review.
- WIP maximum two open PRs; handoff maximum one page; update it in the relevant work PR, not a separate reconciliation PR.
- No direct commit to `main`; no merge without explicit Founder approval. Preserve Windows security: no Everyone/Guest, no Public/Any firewall exposure, no disabling Defender/Firewall/UAC or weakening print security.
