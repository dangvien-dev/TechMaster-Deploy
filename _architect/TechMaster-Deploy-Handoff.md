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
- **B2-01 evidence (code head `3cc6f0e`):** CI run [47233721935](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47233721935) (windows-latest, PowerShell 5.1, PR merge ref `f595983`) succeeded: `Test-LanConnect` 109, `Test-PrinterConnect` 102, `Test-LanShareWpf` 37, encoding, release metadata, `Build-UpdateIndex -Check`. Founder ran the verification block on Windows PowerShell 5.1.26100.4768 (machine DANGVIEN, STA, **elevated**) at exact HEAD `3cc6f0e`, clean tree: all five steps exit 0 (`_verification-output/B2-01/verify-20261204-125507.log`, not committed). Earlier Linux pwsh 7.4 shim run is supplementary only. Later commits on this branch are handoff-only.
- **B2-01 still required (HIGH):** manual real-share checks on the VM snapshot and the internal machine, run non-elevated: wrong password keeps the saved credential; error 1219 changes nothing; subfolder path is tested on the share; a file open on the share survives the test connection; mapped drive returns after sign-in. Automated runs do not cover the non-forced disconnect, share-level test or real 1219. The log does not say whether the machine above is the snapshot VM or the internal machine.

## B2-01 frozen scope

- **IN:** UNC validation; test-before-save Credential Manager flow; preserve existing credential on failed login; native connection lifecycle and error 1219; HKCU drive-mapping write/verification/error handling; shortcut and partial-success reporting; focused tests.
- **OUT:** credential/security redesign; WPF redesign/integration; Update Engine/Worker Runspace; printer `0x000003eb`; broad network/IP redesign; LAN Share host-side work.
- **Acceptance:** correct/wrong password; 1219; server/share unavailable; existing credential replacement only after successful test; current-user guard; Registry mapping and shortcut failures; partial-success reporting; no secrets in logs.
- **Validation:** focused tests and relevant CI; Windows PowerShell 5.1/native API/Credential Manager and Registry behavior on snapshot VM; Founder internal-machine validation before acceptance. CI alone is insufficient for HIGH risk.
- **Roles:** Claude Code implements; ChatGPT independently reviews (maximum two rounds); Founder owns acceptance and separate merge approval.

## NEXT

- Founder runs the single Windows PowerShell 5.1 verification block (from the Claude Code completion note) on the VM snapshot, then on the internal machine; check CI on the pushed head.
- Backlog, not done (outside frozen scope): the interactive-user guard still falls back to the app account when Explorer's owner cannot be read (existing behavior, kept and tested).
- Stop and request Founder approval before any scope/risk expansion or changes to protected components.
- Architect reviews against frozen acceptance criteria; Founder decides acceptance and separately authorizes merge.

## Governance boundaries

- **FOUNDER-DECISION-PROCESS-RESET-01:** Founder owns priority, scope/risk approval, acceptance and merge; Claude Code is Lead Developer / Primary Executor; ChatGPT is Architect for MEDIUM/HIGH. Risk-based completion path; no project-wide Phase Gate; maximum two review rounds.
- **FOUNDER-DECISION-ARCH-SCOPE-01:** Architect handles approved documentation, CI/CD and non-core Quick Fixes; core business logic, Update Engine, Worker Runspace and security-mechanism implementation go to Lead Developer for implementation and independent Architect review.
- WIP maximum two open PRs; handoff maximum one page; update it in the relevant work PR, not a separate reconciliation PR.
- No direct commit to `main`; no merge without explicit Founder approval. Preserve Windows security: no Everyone/Guest, no Public/Any firewall exposure, no disabling Defender/Firewall/UAC or weakening print security.
