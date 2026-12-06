# TechMaster Deploy — Current Handoff

**Updated:** 06/12/2026

**Authority:** Root [`CLAUDE.md`](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** release **2.2.33.0**; B2-02 merged at `faf50725a646a448fd3e7b08061b64f762cf74df` ([PR #45](https://github.com/dangvien-dev/TechMaster-Deploy/pull/45)). No version bump.
- **B2-01 Client Connect ([PR #41](https://github.com/dangvien-dev/TechMaster-Deploy/pull/41)): MERGED**, Founder accepted 04/12/2026. Remaining evidence limits: cancel-failure and Registry rollback fault paths are mock/CI only; real cancel return code in the mapped-drive/open-files case was not observed; PrinterConnect forced-overload is out of scope.
- **B2-02 TCP 445 pre-check ([PR #45](https://github.com/dangvien-dev/TechMaster-Deploy/pull/45)): MERGED**, Founder accepted 06/12/2026. Risk MEDIUM; timeout 3000 ms. Pre-check runs before SMB authentication in the existing background job; failed probe stops before logon/save/shortcut/map. Error 67 after TCP success is described as a missing/unshared share. PrinterConnect and shared error mapping remain unchanged.
- **B2-02 review/evidence:** Architect round 2/2 PASS for AC03. Pre-merge CI on code-equivalent commit `468684a` passed (run [#47491325258](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47491325258)); Founder confirmed VM scenario B passed on that commit. Other VM scenarios were run on pre-fix code and not repeated; do not claim post-fix VM validation for them.
- **B2-02 limitations:** VM drive mapping, refused/unresolvable server through the window, and NetBIOS-only TCP 139 were not evidenced. A DNS lookup still running at timeout cannot be cancelled; TCP success does not prove the share exists and TCP failure does not prove the server is off.
- **Post-merge CI:** push run [#47593725577](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47593725577) on merge commit `faf5072` was **IN PROGRESS** at this handoff update. Verify its final result; do not infer success from the pre-merge run.

## NEXT

- Verify post-merge CI run #47593725577 to completion and confirm the applicable index-sync check.
- Then Founder selects and explicitly authorizes the next Batch 2 work item. Do not infer authorization from B2-02 merge.
- Backlog only: interactive-user guard fallback when Explorer's owner cannot be read; PrinterConnect forced-overload cleanup result.

## Governance boundaries

- Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for MEDIUM/HIGH.
- Maximum two review rounds; after round two Founder decides accept, narrow or cancel.
- Architect handles approved documentation, CI/CD and non-core Quick Fixes. Core logic, Update Engine, Worker Runspace and security mechanisms go to Lead Developer with independent Architect review.
- WIP maximum two open PRs; handoff maximum one page, updated in the relevant work PR. No direct commit to `main`; no merge without explicit Founder approval.
- Preserve Windows security: no Everyone/Guest, no Public/Any firewall exposure, no disabling Defender/Firewall/UAC, no weakened print security.
