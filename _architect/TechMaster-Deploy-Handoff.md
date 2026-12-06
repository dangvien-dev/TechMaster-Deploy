# TechMaster Deploy — Current Handoff

**Updated:** 06/12/2026

**Authority:** Root [`CLAUDE.md`](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** release **2.2.33.0**; B2-04 merged via [PR #52](https://github.com/dangvien-dev/TechMaster-Deploy/pull/52); B2-03 merged via [PR #48](https://github.com/dangvien-dev/TechMaster-Deploy/pull/48), including follow-up [PR #49](https://github.com/dangvien-dev/TechMaster-Deploy/pull/49). Earlier: B2-02 at `faf5072`. No version bump.
- **B2-01 Client Connect ([PR #41](https://github.com/dangvien-dev/TechMaster-Deploy/pull/41)): MERGED**, Founder accepted 04/12/2026. Limits: cancel-failure and Registry rollback fault paths are mock/CI only; real cancel return code in the mapped-drive/open-files case was not observed; PrinterConnect forced-overload is out of scope.
- **B2-02 TCP 445 pre-check ([PR #45](https://github.com/dangvien-dev/TechMaster-Deploy/pull/45)): MERGED**, Founder accepted 06/12/2026. MEDIUM; 3000 ms timeout. Failed probe stops before logon/save/shortcut/map. TCP success does not prove a share exists; TCP failure does not prove the server is off.
- **B2-02 evidence/limits:** CI [#47491325258](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47491325258) passed on code-equivalent `468684a`; Founder confirmed VM scenario B passed on that commit. VM drive mapping, refused/unresolvable server through the window, and NetBIOS-only TCP 139 were not evidenced. A DNS lookup still running at timeout cannot be cancelled.
- **Post-merge CI:** [#47593725577](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47593725577) on `faf5072` SUCCESS; WPF and `sync-index` succeeded.
- **B2-03 PrinterConnect forced-overload cleanup ([PRs #48/#49]): MERGED 06/12/2026.** Cleanup result is separate from logon result; only cleanup codes `0`, `2250`, `2401`, `2404` continue/save. Limits: native cleanup codes and unclassified codes are mock-only; no mapped-drive/open-files case; 2401 documented only for `fForce=FALSE`. VM evidence on `1c715d0`, not every scenario repeated after fixes.
- **B2-04 Interactive-user guard WTS fallback ([PR #52]): MERGED 06/12/2026.** Explorer owner then WTS user of same session; fail closed if neither identifies a user. CI [#47620500642](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47620500642) passed on `4fdf20d`; Founder-run Windows 11 VM passed on that commit. Limits: disconnected/RDP, domain-joined and Entra ID sessions not exercised on a real machine; WTS name translation failure is refused; real `WTSFreeMemory` observed only through a fake free routine.

## B01 — LAN Discovery ([PR #54](https://github.com/dangvien-dev/TechMaster-Deploy/pull/54)) — MERGED at `a2c4cbce8f27613efbbf16475c3231f64db04c5b`

- MEDIUM, read-only; limits 256 targets/interface, 16 concurrent probes, 500 ms/probe, 45 s/interface. No version bump (`2.2.33.0`). Founder accepted with limitations; merged.
- **Retained evidence limits:** no real IP printer, so printer indicators are mock/CI only; no Windows VM run on the final code head; over-cap and VPN/virtual adapters in the real UI, Windows 10 and multiple real NICs unverified. Only RFC1918/link-local interfaces are scanned. Open TCP 445/9100/515/631 are indicators only; no ping reply does not prove a host is offline.

## B03 — IP Printer Setup ([Issue #57](https://github.com/dangvien-dev/TechMaster-Deploy/issues/57)) — ACTIVE (Draft PR, awaiting review)

- **Scope/risk:** HIGH, Founder-approved; baseline `a2c4cbc`, `version.txt` stays `2.2.33.0`. Standard TCP/IP port and queue only; driver must already exist in the Print Spooler (`Get-PrinterDriver`). B03 stages, installs or registers no driver (B05, Draft) and does not touch Worker Runspace, Registry, Firewall or SMB.
- **Implemented in `App/PrinterConnect.Core.ps1`:** preflight (admin, address, port, name, spooler driver) and port/queue conflict checks all run before any mutation; deterministic `IP_<addr>[_<port>]` port reused only if address and TCP port match; queue reused only if port and driver match; read-back of exact name, driver and port; TCP probe failure is a warning; rollback removes only a port created by the same run and only if no queue uses it (skipped/failed removal is logged and never forced); A4/default/test-page failures after a verified queue give partial success.
- **Review round 1/2 (REQUEST CHANGES) fixes:** F01 reuse of an existing port also needs Protocol `RAW` and `SNMPEnabled` read as `False` (LPR, SNMP on or unreadable is refused); F02 log failures never block a step, the primary error or the port rollback (rollback outcomes `Succeeded`/`SkippedInUse`/`Failed`); F03 IP mode hides the driver-folder button, refuses `Scan`, lists only spooler-registered drivers and sends no INF.
- **Evidence:** mock/failure-injection tests (B03-AC01..AC09, F01..F03) in `Test-PrinterConnect.ps1` and `Test-PrinterConnectWpf.ps1`. Founder-run Windows 11 real-spooler script (8/8 PASS, 06/12/2026) was on the **earlier** head `278e6ea`; it predates the F01 SNMP/Protocol check and must be re-run on the new head. A4 on the real spooler changed Letter to A4 there. Limits: queue failure was forced by replacing `Add-Printer`; port-removal error, default-printer and test-page steps are unobserved; VM snapshot not confirmed in output; real IP printer validation on the internal machine **not done**. Logs stay on the Founder machine (`_verification-output/`, not committed).

## NEXT

- Architect: independent HIGH-risk review of the B03 Draft PR (max two rounds).
- Founder: run VM-snapshot and real-printer validation; then decide acceptance. No merge is authorized yet.
- B05 (driver staging/registration via `Add-PrinterDriver`) stays Draft and must rebase on the post-B03 baseline.

## Governance boundaries

- Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for MEDIUM/HIGH.
- Maximum two review rounds; after round two Founder decides accept, narrow or cancel. No R3+ without explicit new authorization.
- Architect handles approved documentation, CI/CD and non-core Quick Fixes. Core logic, Update Engine, Worker Runspace and security mechanisms go to Lead Developer with independent Architect review.
- WIP maximum two open PRs; handoff maximum one page, updated in the relevant work PR. No direct commit to `main`; no merge without explicit Founder approval.
- Preserve Windows security: no Everyone/Guest, no Public/Any firewall exposure, no disabling Defender/Firewall/UAC, no weakened print security.
