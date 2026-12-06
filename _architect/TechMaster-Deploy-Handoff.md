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
- **Evidence:** CI `wpf` PASS on `89a5ae0` (run [47627599329](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47627599329)); not yet rerun on the head after Architect round 1. VM (Windows 11, PS 5.1, non-admin, Founder-run, `2c8fb80`): LanDiscovery 114, Wpf 22, DesignRules 1302 PASS; real /24 scan 40.7-40.8 s, max 16 probes, SMB host found; window responsive; UI Cancel stopped at 15.4 s with a partial-result notice; with ICMP echo blocked the SMB host was still listed through TCP 445 (AC06). `Test-NetworkRun` fails locally only at `icacls` owner (needs elevation).
- **Architect round 1 (fixed, awaiting round 2):** R1 the engine re-derives the subnet, private-range rule and cap from the selected interface and refuses a mismatched or forged plan; a probe finishing at or after 500 ms counts as timed out, compared on fractional milliseconds (no truncation; 500.4 ms is late); the scheduler sleeps only to the nearest probe deadline, spins over the last 35 ms and closes an expired probe before starting the next, so probes are disposed at 500 ms plus scheduling jitter (measured 0-12 ms on the dev machine, test bound 30 ms; a non-real-time OS cannot promise 0); R2 the progress bar keeps its real value on Cancelled / DeadlineReached; `main` `b0824fa` merged.
- **Not evidenced / open:** an IP printer (AC05 is mock/CI only); an over-cap or VPN/virtual interface in the real window; Windows 10 and several real NICs; real-UI check on a personal laptop (Wi-Fi /24, cancel at 20.2 s, bar stays ~60 %, long text wraps) is done; VM run on the later heads (`7dc377b` text wrap and round-1 fixes); Founder confirmation of the RFC 1918 / link-local-only scope.

## NEXT

- B01: Architect review (max 2 rounds), CI on PR head, Founder-run VM and real-LAN validation. Then Founder decides acceptance and merge.

## Governance boundaries

- Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for MEDIUM/HIGH.
- Maximum two review rounds; after round two Founder decides accept, narrow or cancel.
- Architect handles approved documentation, CI/CD and non-core Quick Fixes. Core logic, Update Engine, Worker Runspace and security mechanisms go to Lead Developer with independent Architect review.
- WIP maximum two open PRs; handoff maximum one page, updated in the relevant work PR. No direct commit to `main`; no merge without explicit Founder approval.
- Preserve Windows security: no Everyone/Guest, no Public/Any firewall exposure, no disabling Defender/Firewall/UAC, no weakened print security.
