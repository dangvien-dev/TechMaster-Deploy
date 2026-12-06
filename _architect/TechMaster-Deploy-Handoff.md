# TechMaster Deploy — Current Handoff

**Updated:** 06/12/2026

**Authority:** Root [`CLAUDE.md`](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** release **2.2.33.0**; B2-02 merged at `faf50725a646a448fd3e7b08061b64f762cf74df` ([PR #45](https://github.com/dangvien-dev/TechMaster-Deploy/pull/45)). No version bump.
- **B2-01 Client Connect ([PR #41](https://github.com/dangvien-dev/TechMaster-Deploy/pull/41)): MERGED**, Founder accepted 04/12/2026. Remaining evidence limits: cancel-failure and Registry rollback fault paths are mock/CI only; real cancel return code in the mapped-drive/open-files case was not observed; PrinterConnect forced-overload is out of scope.
- **B2-02 TCP 445 pre-check ([PR #45](https://github.com/dangvien-dev/TechMaster-Deploy/pull/45)): MERGED**, Founder accepted 06/12/2026. Risk MEDIUM; timeout 3000 ms. Pre-check runs before SMB authentication in the existing background job; failed probe stops before logon/save/shortcut/map. Error 67 after TCP success is described as a missing/unshared share. PrinterConnect and shared error mapping remain unchanged.
- **B2-02 review/evidence:** Architect round 2/2 PASS for AC03. Pre-merge CI on code-equivalent commit `468684a` passed (run [#47491325258](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47491325258)); Founder confirmed VM scenario B passed on that commit. Other VM scenarios were run on pre-fix code and not repeated; do not claim post-fix VM validation for them.
- **B2-02 limitations:** VM drive mapping, refused/unresolvable server through the window, and NetBIOS-only TCP 139 were not evidenced. A DNS lookup still running at timeout cannot be cancelled; TCP success does not prove the share exists and TCP failure does not prove the server is off.
- **Post-merge CI:** run [#47593725577](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47593725577) on merge commit `faf5072` **SUCCESS**; WPF and `sync-index` jobs both succeeded. The WPF job's direct `Build-UpdateIndex -Check` step was skipped because index synchronization ran in the dedicated successful job.

## B2-03 — PrinterConnect forced-overload cleanup result (in review, not merged)

- **Scope/risk:** Founder-approved brief, MEDIUM. Draft [PR #48](https://github.com/dangvien-dev/TechMaster-Deploy/pull/48), branch `claude/printerconnect-cleanup-result-ffdade`. No version bump.
- **Delivered:** the four-argument `TestConnection` returns logon and cleanup results separately. After a successful logon only cleanup `0`, `2250`, `2401`, `2404` save the credential and continue; anything else stops before save. `logon-test` logs both codes, class and both decisions; new `credential-saved` event. No UI message added for `2401`/`2404` (log only).
- **Evidence (local, Windows 11 26100, PowerShell 5.1, non-admin):** PrinterConnect 160, PrinterConnect WPF 52, LanConnect 245, LanShare 178, LanShare WPF 37, DesignRules, Encoding, ReleaseMetadata, update index: PASS. Native loopback with a non-existent user: logon `1326`, cleanup not attempted, no credential written.
- **VM evidence (06/12/2026, Windows 11 VM, commit `1c715d0`, app elevated, Founder-run blocks):** correct password: logon `0`, cleanup `0` (SUCCESS), saved, continued (later stopped by missing client driver `0x00000bcb`, unrelated). Wrong account `prints`: logon `1326`, cleanup not attempted, nothing saved, existing credential `print` kept (evidence block PASS, exit 0, failure was the last attempt). Server unreachable: logon `64`, same stop. No password field in any log.
- **Known effect (force=true, Founder-accepted):** with `\\server\IPC$` opened beforehand in the same elevated session, the account test closed it (present before, absent after, cleanup `0`). No mapped-drive/open-file case was tested; Explorer drives live in another logon session.
- **Not verified (AC09 partial):** native cleanup `2250`, `2401`, `2404` and unclassified codes were not observed; those branches are mock only.
- **Scenario D (Check connection regression):** Founder confirmed PASS on the VM (behaves as before); reported by Founder, no log captured.
- **Review R1-01 (round 1) fixed:** a failed `credential-saved` log write after a verified save no longer aborts setup. The saved password is kept (no rollback is claimed, the old one cannot be restored), setup continues, and the result is `Attention` with a visible line naming the missing record. A failed `logon-test` write still stops before any save. Test added (PrinterConnect now 165 assertions, PASS); round 2 pending.
- **Review R2-01 follow-up (separate PR into the B2-03 branch):** when the `credential-saved` record fails and `Add-Printer` then also fails, the final error now carries the connect failure and the record warning (saved password kept, no rollback). PrinterConnect 170 assertions PASS.
- **Founder decision (06/12/2026):** keep the forced disconnect (`force=true`, unchanged behavior). Microsoft documents `ERROR_OPEN_FILES` (2401) only for `fForce=FALSE`, so 2401 is not expected natively; its policy branch stays and is covered by mock tests only.

## NEXT

- Founder: run B2-03 VM / real-machine scenarios. Architect: independent review (round 1 of 2). No merge without Founder approval.
- Backlog only: interactive-user guard fallback when Explorer's owner cannot be read (B2-04 candidate).

## Governance boundaries

- Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for MEDIUM/HIGH.
- Maximum two review rounds; after round two Founder decides accept, narrow or cancel.
- Architect handles approved documentation, CI/CD and non-core Quick Fixes. Core logic, Update Engine, Worker Runspace and security mechanisms go to Lead Developer with independent Architect review.
- WIP maximum two open PRs; handoff maximum one page, updated in the relevant work PR. No direct commit to `main`; no merge without explicit Founder approval.
- Preserve Windows security: no Everyone/Guest, no Public/Any firewall exposure, no disabling Defender/Firewall/UAC, no weakened print security.
