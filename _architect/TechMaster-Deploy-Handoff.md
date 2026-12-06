# TechMaster Deploy — Current Handoff

**Updated:** 06/12/2026

**Authority:** Root [`CLAUDE.md`](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** release **2.2.33.0** (no version bump); base of B2-02 is `4f4c13481c9fdc19b3ed1969e9bb034ed6805166` (PR #44).
- **B2-01 Client Connect ([PR #41](https://github.com/dangvien-dev/TechMaster-Deploy/pull/41)): MERGED**, Founder accepted 04/12/2026. Limitations unchanged: cancel-failure and Registry rollback fault paths are mock/CI only; real cancel return code in the mapped-drive / open-files case was not observed; PrinterConnect's forced overload is out of scope.
- **B2-02 TCP 445 pre-check ([PR #45](https://github.com/dangvien-dev/TechMaster-Deploy/pull/45), draft, MEDIUM, no version bump):** Founder approved the brief with a 3000 ms timeout (04/12/2026). Code head `5ac4c508a1a7421c845d7f51fb72358d32685326` (round 1 AC03 fix); later commits are handoff text only. Changed: `App/LanConnect.Core.ps1` (+45, no line removed), `App/Test-LanConnect.ps1`, `update-source.json`. Not changed: `LanConnect.UI.ps1`, `LanConnect.Native.cs`, `PrinterConnect.*`, auth error mapping (5, 53, 86, 1219, 1326) and the shared `Get-DeployShareLogonError`; only the Connect flow words error 67 differently (share missing or not shared).
- **B2-02 design:** `Connect-DeployLanShare` runs `Test-DeployTcpEndpoint <server> 445` (bounded 1..3000 ms, default 3000; client disposed in `finally`) before `Test-DeployShareLogon`, inside the existing `Start-DeployWork` job (UI thread never waits). Unreachable stops with a Vietnamese TCP 445 diagnostic that does not claim the server is off; nothing is tested, saved, shortcut or mapped. Not named `Test-DeployTcpPort`: `PrinterConnect.Core.ps1` already defines that name and loads after `LanConnect.Core.ps1`.
- **B2-02 CI (tests first):** `586641a` run [47447188059](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47447188059) failed at `Test-LanConnect.ps1` because the probe did not exist (intended). Code head `3bb92ad` run [47447463986](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47447463986) SUCCESS (Windows PowerShell 5.1.26100.33822): `Test-LanConnect` 246 (was 133), `Test-PrinterConnect` 102, `Test-LanShareWpf` 37, Encoding all passed, `Build-UpdateIndex -Check` OK. `update-source.json` entries for the two changed files were patched by hand (Linux/cloud exception of `release-index-sync`); CI `-Check` confirms them.
- **B2-02 VM (05/12/2026, VirtualBox, Windows 10.0.26200, PS 5.1.26100.6584, non-admin, head `8951483`, Founder-run):** Encoding, `Test-LanConnect`, `Test-PrinterConnect`, `Test-LanShareWpf` exit 0. Unreachable 445: TimedOut 3053 ms, no logon, nothing saved. Missing share: TCP open, error 67, not saved. Valid logon: code 0, saved, shortcut created. Saved password removed. Founder: window did not freeze. Script reported exit 3 only because it expected `192.0.2.1` and another unreachable address was used (script defect; case checked by hand from the log). Full log stays on the VM.
- **B2-02 dev machine (05/12/2026, PS 5.1.26100.4768):** same four tests pass (246 / 102 / 37, Encoding 144/144), `Build-UpdateIndex -Check` OK; real probe timed out at 3002-3007 ms; CI on head `8951483` run [47447919015](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47447919015) success.
- **B2-02 Architect review (round 1/2 and 2/2, 05–06/12/2026):** Round 1 found AC03 ambiguity; Lead Developer fixed it only in the Connect flow. Round 2: **AC03 PASS**. Dev machine: `Test-LanConnect` 245, PrinterConnect 102, LanShare WPF 37, Encoding 144/144, index check OK. VM scenario B re-run by Founder on `468684a` (06/12/2026): PASS; TCP 445 open 106 ms, SMB error 67 after ~21 s showed the share-specific message, nothing saved. CI on `468684a` run [47491325258](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47491325258) success. Other VM scenarios were run on pre-fix code `8951483` and were not repeated; do not claim post-fix VM validation for them.
- **B2-02 not evidenced:** drive mapping on the VM; refused / unresolvable server through the window on the VM; NetBIOS-only (TCP 139) server. A lookup of a nonexistent short name took ~2.67 s of the 3 s bound.
- **B2-02 limitations:** a name lookup still running at the timeout cannot be cancelled (the wait ends on time, the result is dropped); a server reachable only through NetBIOS (TCP 139) is now stopped by the pre-check; TCP success does not prove the share exists and TCP failure does not prove the server is off.

## NEXT

- **Founder ACCEPTED B2-02 on 06/12/2026**, with the limitations recorded above. Merge of PR #45 is **not yet authorized**; it needs a separate explicit Founder instruction. Claude Code does not merge without it.
- After merge: verify the `main` CI run, including `sync-index`.
- Backlog only: interactive-user guard fallback when Explorer's owner cannot be read; PrinterConnect forced-overload cleanup result.

## Governance boundaries

- Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for MEDIUM/HIGH.
- Maximum two review rounds; after round two Founder decides accept, narrow or cancel.
- Architect handles approved documentation, CI/CD and non-core Quick Fixes. Core logic, Update Engine, Worker Runspace and security mechanisms go to Lead Developer with independent Architect review.
- WIP maximum two open PRs; handoff maximum one page, updated in the relevant work PR. No direct commit to `main`; no merge without explicit Founder approval.
- Preserve Windows security: no Everyone/Guest, no Public/Any firewall exposure, no disabling Defender/Firewall/UAC, no weakened print security.
