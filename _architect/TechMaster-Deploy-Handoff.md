# TechMaster Deploy — Current Handoff

**Updated:** 06/12/2026 (B01 draft)

**Authority:** Root [`CLAUDE.md`](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** release **2.2.33.0**; B2-04 merged via [PR #52](https://github.com/dangvien-dev/TechMaster-Deploy/pull/52) (squash; merge commit in the PR); B2-03 merged at `3f2a0c4` ([PR #48](https://github.com/dangvien-dev/TechMaster-Deploy/pull/48), squash, includes follow-up [PR #49](https://github.com/dangvien-dev/TechMaster-Deploy/pull/49)). Earlier: B2-02 at `faf5072`. No version bump.
- **B2-01 Client Connect ([PR #41](https://github.com/dangvien-dev/TechMaster-Deploy/pull/41)): MERGED**, Founder accepted 04/12/2026. Remaining evidence limits: cancel-failure and Registry rollback fault paths are mock/CI only; real cancel return code in the mapped-drive/open-files case was not observed; PrinterConnect forced-overload is out of scope.
- **B2-02 TCP 445 pre-check ([PR #45](https://github.com/dangvien-dev/TechMaster-Deploy/pull/45)): MERGED**, Founder accepted 06/12/2026. Risk MEDIUM; timeout 3000 ms. Pre-check runs before SMB authentication in the existing background job; failed probe stops before logon/save/shortcut/map. Error 67 after TCP success is described as a missing/unshared share. PrinterConnect and shared error mapping remain unchanged.
- **B2-02 review/evidence:** Architect round 2/2 PASS for AC03. Pre-merge CI on code-equivalent commit `468684a` passed (run [#47491325258](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47491325258)); Founder confirmed VM scenario B passed on that commit. Other VM scenarios were run on pre-fix code and not repeated; do not claim post-fix VM validation for them.
- **B2-02 limitations:** VM drive mapping, refused/unresolvable server through the window, and NetBIOS-only TCP 139 were not evidenced. A DNS lookup still running at timeout cannot be cancelled; TCP success does not prove the share exists and TCP failure does not prove the server is off.
- **Post-merge CI:** run [#47593725577](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47593725577) on merge commit `faf5072` **SUCCESS**; WPF and `sync-index` jobs both succeeded. The WPF job's direct `Build-UpdateIndex -Check` step was skipped because index synchronization ran in the dedicated successful job.

## B2-03 — PrinterConnect forced-overload cleanup result (MERGED 06/12/2026)

- **Scope/risk:** Founder-approved brief, MEDIUM. Founder approved merge of #48 and #49 on 06/12/2026. Architect: round 1 found R1-01 (fixed); the bounded R2-01 follow-up (#49) got a source review PASS. No version bump.
- **Delivered:** the four-argument `TestConnection` returns logon and cleanup results separately. After a successful logon only cleanup `0`, `2250`, `2401`, `2404` save the credential and continue; anything else stops before save. `logon-test` logs both codes, class and both decisions; new `credential-saved` event. A failed `logon-test` log write stops before any save; a failed `credential-saved` write keeps the verified save (no rollback claimed) and shows a visible warning, also when `Add-Printer` then fails.
- **Evidence:** local tests PASS (PrinterConnect 170, WPF 52, LanConnect 245, LanShare 178/37, Encoding, index). VM (Windows 11, commit `1c715d0`, elevated, Founder-run): correct password logon `0` / cleanup `0`, saved and continued; wrong account `1326`, nothing saved, old credential kept; unreachable server `64`, same stop; no password in logs. Scenario D reported PASS by Founder (no log). CI for the post-merge `main` commit and for #49 was not checked by Lead.
- **Limits:** native cleanup `2250`, `2401`, `2404` and unclassified codes were never observed (mock only). Founder kept `force=true`: it closes a `\server\IPC$` connection opened beforehand in the same session (observed). No mapped-drive/open-files case tested; Explorer drives live in another logon session. 2401 is documented only for `fForce=FALSE`.

## B2-04 — Interactive-user guard WTS fallback (MERGED 06/12/2026, [PR #52](https://github.com/dangvien-dev/TechMaster-Deploy/pull/52))

- **Scope/risk:** Founder-approved 06/12/2026, HIGH. Explorer owner first, then the WTS user of the same session; if neither names anyone the guard fails closed and never falls back to the process identity. LAN Connect, LAN Remove and Shared Printer stop before any side effect. No version bump.
- **Review/acceptance:** Architect round 1 found R1-01 (a positive session id that does not exist was `ApiFailed`); fixed (Win32 87 / 7022 give `InvalidSession`). Round 2/2 was not held: the Founder accepted and approved the merge on 06/12/2026. Do not record a round-2 PASS.
- **Evidence:** CI run [47620500642](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47620500642) on `4fdf20d` success (wpf 63/63). VM (Windows 11 Pro 26200, Founder-run, "Snapshot 2" taken before the run per Founder) on `4fdf20d`: LanConnect 451, PrinterConnect 222, real WTS vs Explorer and `InvalidSession` for session 99999 PASS; log attached in the PR. The final head adds only this handoff and the index.
- **Limits:** disconnected / RDP, domain-joined and Entra ID sessions were not exercised on a real machine; an account whose WTS name does not translate is refused (fail closed). The real `WTSFreeMemory` is observed only through a fake free routine.

## B01 — LAN Discovery ([Issue #53](https://github.com/dangvien-dev/TechMaster-Deploy/issues/53), Draft PR)

- **Scope/risk:** Founder-approved MEDIUM, read-only. Base `db00dc7` (2.2.33.0), no version bump. New `LanDiscovery.Core.ps1` / `.UI.ps1` / `LanDiscoveryWindow.xml`, one main-window button, two CI steps. Worker, `Wpf.Runtime.ps1` and shared cancellation untouched: progress is a synchronized table, cancel is the scan's own `CancellationToken`.
- **Behaviour:** one selected active IPv4 interface; only its directly attached private subnet; over 256 addresses = skipped whole with a message. TCP 445 / 9100 / 515 / 631 = SMB / RAW / LPR / IPP indicators. Ping runs second, only for hosts with no TCP answer, and only adds evidence. 16 probes, 500 ms per probe, 45 s per interface.
- **Decisions for Architect/Founder:** (1) only RFC 1918 / link-local interfaces are scanned (public subnets skipped: "no Internet"); (2) Windows reports a refused TCP connection only after ~2 s (measured), so within 500 ms a closed port looks like a silent one and hosts are found by open port or ping only; (3) on a mostly empty /24 the TCP phase takes ~32 s and ping up to ~8 s more, close to the 45 s bound (ping is cut first, reported as incomplete).
- **Evidence:** local (PS 5.1, not elevated): LanDiscovery 114, LanDiscoveryWpf 22, DesignRules 1302, Wpf 409, LanConnect 451, LanShare 178, LanShareWpf 37, PrinterConnect 222, PrinterConnectWpf 52 PASS; `Test-NetworkRun` fails locally only at `icacls` owner (needs elevation). CI `wpf` PASS on `2c8fb80` (run 47626139468, incl. NetworkRun); CI for the later head not checked. VM (Windows 11, PS 5.1.26100, non-admin, Founder-run, `2c8fb80`): LanDiscovery 114, Wpf 22, DesignRules 1302 PASS; real /24 scan 40.8 s and 40.7 s, max 16 probes, 253 targets, SMB host found; window stayed responsive; Cancel in the UI stopped at 15.4 s with a partial-result notice; with ICMP echo blocked on the SMB host (ping 100% lost) it was still listed through TCP 445 (AC06). Wrapping fix for long text (`7dc377b`) not re-viewed on the VM.
- **Not evidenced:** an IP printer (none on the subnet; AC05 is mock/CI only), an over-cap or VPN/virtual interface in the real window, Windows 10, multiple real NICs.

## NEXT

- B01: Architect review (max 2 rounds), CI on PR head, Founder-run VM and real-LAN validation. Then Founder decides acceptance and merge.

## Governance boundaries

- Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for MEDIUM/HIGH.
- Maximum two review rounds; after round two Founder decides accept, narrow or cancel.
- Architect handles approved documentation, CI/CD and non-core Quick Fixes. Core logic, Update Engine, Worker Runspace and security mechanisms go to Lead Developer with independent Architect review.
- WIP maximum two open PRs; handoff maximum one page, updated in the relevant work PR. No direct commit to `main`; no merge without explicit Founder approval.
- Preserve Windows security: no Everyone/Guest, no Public/Any firewall exposure, no disabling Defender/Firewall/UAC, no weakened print security.
