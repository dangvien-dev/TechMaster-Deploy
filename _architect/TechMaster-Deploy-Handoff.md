# TechMaster Deploy — Current Handoff

**Updated:** 06/12/2026

**Authority:** Root [`CLAUDE.md`](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** release **2.2.33.0** (no version bump); B2-02 merge commit `faf5072`.
- **B2-01 Client Connect ([PR #41](https://github.com/dangvien-dev/TechMaster-Deploy/pull/41)): MERGED**, Founder accepted 04/12/2026. Limitations unchanged: cancel-failure and Registry rollback fault paths are mock/CI only; real cancel return code in the mapped-drive / open-files case was not observed; PrinterConnect's forced overload is out of scope.
- **B2-02 TCP 445 pre-check ([PR #45](https://github.com/dangvien-dev/TechMaster-Deploy/pull/45)): MERGED** 06/12/2026 as `faf50725a646a448fd3e7b08061b64f762cf74df` (MEDIUM, no version bump). Founder accepted; Architect round 2: AC03 PASS. Post-merge CI run [47593725577](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47593725577): `wpf` and `sync-index` SUCCESS. Code head `5ac4c50`.
- **B2-02 evidence limits:** only VM scenario B (error 67) was re-run after the AC03 fix; the other VM scenarios ran on `8951483`. Not evidenced: drive mapping on the VM; refused / unresolvable server through the window on the VM; NetBIOS-only (TCP 139) server.
- **B2-02 limitations:** a name lookup still running at the timeout cannot be cancelled (the wait ends on time, the result is dropped); a server reachable only through NetBIOS (TCP 139) is now stopped by the pre-check; TCP success does not prove the share exists and TCP failure does not prove the server is off.

## NEXT

- Founder selects and explicitly authorizes the next work item. Do not infer authorization from the B2-02 merge.
- Backlog only: interactive-user guard fallback when Explorer's owner cannot be read; PrinterConnect forced-overload cleanup result.

## Governance boundaries

- Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for MEDIUM/HIGH.
- Maximum two review rounds; after round two Founder decides accept, narrow or cancel.
- Architect handles approved documentation, CI/CD and non-core Quick Fixes. Core logic, Update Engine, Worker Runspace and security mechanisms go to Lead Developer with independent Architect review.
- WIP maximum two open PRs; handoff maximum one page, updated in the relevant work PR. No direct commit to `main`; no merge without explicit Founder approval.
- Preserve Windows security: no Everyone/Guest, no Public/Any firewall exposure, no disabling Defender/Firewall/UAC, no weakened print security.
