# TechMaster Deploy — Current Handoff

**Updated:** 04/12/2026

**Authority:** Root [`CLAUDE.md`](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** release **2.2.33.0** (no version bump); base of B2-02 is `4f4c13481c9fdc19b3ed1969e9bb034ed6805166` (PR #44).
- **B2-01 Client Connect ([PR #41](https://github.com/dangvien-dev/TechMaster-Deploy/pull/41)): MERGED**, Founder accepted 04/12/2026. Limitations unchanged: cancel-failure and Registry rollback fault paths are mock/CI only; real cancel return code in the mapped-drive / open-files case was not observed; PrinterConnect's forced overload is out of scope.
- **B2-02 TCP 445 pre-check ([PR #45](https://github.com/dangvien-dev/TechMaster-Deploy/pull/45), draft, MEDIUM, no version bump):** Founder approved the brief with a 3000 ms timeout (04/12/2026). Code head `3bb92ad6c45421927b6868c4432b43add437f2d5`; later commits on the branch are handoff text only. Changed: `App/LanConnect.Core.ps1` (+45, no line removed), `App/Test-LanConnect.ps1`, `update-source.json`. Not changed: `LanConnect.UI.ps1`, `LanConnect.Native.cs`, `PrinterConnect.*`, auth error mapping (5, 53, 67, 86, 1219, 1326).
- **B2-02 design:** `Connect-DeployLanShare` calls `Test-DeployTcpEndpoint <server> 445` after the input checks and before `Test-DeployShareLogon`. The probe is `ConnectAsync` plus a bounded `Task.Wait` (parameter limited to 1..3000 ms, default 3000, so name resolution and connect share one bound; client disposed in `finally`). Unreachable gives a Vietnamese "SMB qua cổng TCP 445" diagnostic that does not claim the server is off, and nothing is tested, saved, shortcut or mapped. Log event `connect-precheck` holds server, port, outcome, socket error, elapsed and timeout only. It runs inside the existing `Start-DeployWork` background job, so the WPF dispatcher is not blocked. The name is not `Test-DeployTcpPort`: `PrinterConnect.Core.ps1` already defines that name with another contract and loads after `LanConnect.Core.ps1`; a test loads both in app order.
- **B2-02 CI (tests first):** `586641a` run [47447188059](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47447188059) failed at `Test-LanConnect.ps1` because the probe did not exist (intended). Code head `3bb92ad` run [47447463986](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47447463986) SUCCESS (Windows PowerShell 5.1.26100.33822): `Test-LanConnect` 246 (was 133), `Test-PrinterConnect` 102, `Test-LanShareWpf` 37, Encoding all passed, `Build-UpdateIndex -Check` OK. `update-source.json` was patched by hand for the two changed entries (Linux/cloud exception of `release-index-sync`; existing entries only), and CI `-Check` confirms it.
- **B2-02 not evidenced yet:** Windows VM / internal-machine run (Founder block prepared, not run); WPF responsiveness on a real window; a real missing share (67) with valid credentials; a real 3000 ms timeout (CI measured 500 ms real sockets and a never-completing fake client).
- **B2-02 limitations:** a name lookup still running at the timeout cannot be cancelled (the wait ends on time, the result is dropped); a server reachable only through NetBIOS (TCP 139) is now stopped by the pre-check; TCP success does not prove the share exists and TCP failure does not prove the server is off.

## NEXT

- Founder runs the B2-02 VM validation block and returns the full output; Architect reviews PR #45 against AC01–AC08 (round 1 of 2); Founder then accepts, narrows or cancels; merge is separately authorized. Claude Code does not merge.
- Backlog only: interactive-user guard fallback when Explorer's owner cannot be read; PrinterConnect forced-overload cleanup result.

## Governance boundaries

- Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for MEDIUM/HIGH.
- Maximum two review rounds; after round two Founder decides accept, narrow or cancel.
- Architect handles approved documentation, CI/CD and non-core Quick Fixes. Core logic, Update Engine, Worker Runspace and security mechanisms go to Lead Developer with independent Architect review.
- WIP maximum two open PRs; handoff maximum one page, updated in the relevant work PR. No direct commit to `main`; no merge without explicit Founder approval.
- Preserve Windows security: no Everyone/Guest, no Public/Any firewall exposure, no disabling Defender/Firewall/UAC, no weakened print security.
