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

## B01 — LAN Discovery ([PR #54](https://github.com/dangvien-dev/TechMaster-Deploy/pull/54)) — FOUNDER ACCEPTED WITH LIMITATIONS

- **Scope/risk:** MEDIUM, read-only; approved limits remain 256 targets/interface, max 16 concurrent probes, 500 ms/probe, 45 s/interface. No version bump; `version.txt` remains `2.2.33.0`.
- **Founder decision 06/12/2026:** accept B01 with the limitations and evidence gaps below explicitly retained. This is acceptance only; **no merge approval is recorded**. PR #54 remains open.
- **Review boundary:** Architect review completed at round 2/2 on head `250dfb4`; that review did not accept the work because AC07 boundary handling remained defective and evidence/policy gaps were open. Lead subsequently pushed `365dfd9` to use fractional elapsed milliseconds and classify `>= 500 ms` as timed out, with boundary tests. This post-review code change was **not independently reviewed**; no third review round is authorized. CI run [#47632576539](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47632576539) succeeded on exact code head `365dfd9957396f9f49c295e9489931f8bed2dfc7`. This is CI evidence, not an Architect source-review PASS or VM validation.
- **AC07 closure (Engineering Directive, comment 7455244975):** a probe is accepted only if its recorded completion time is before `StartedAt + limit` (`>=` is late). Completion is timestamped on the completing thread by `App/LanDiscovery.Native.cs` (`Stopwatch.GetTimestamp`, first writer wins); the scheduler's observation time and disposal time are measured separately (`ObservedMs`, `DisposeMs`) and never decide the outcome. This fixes the CI regression (on-time answers discarded when the scheduler was busy). Handles are closed once (idempotent), expired probes are closed before new ones start. Tests: exact boundary, on-time-but-observed-late, late-but-observed-later, 640-probe completion/deadline race, deadline / user-cancel / overall-deadline / start-failure / normal lifecycle with cancel delivered to a pending fake operation, slow creation vs the 16 cap. Measured on the dev machine: dispose lag over 500 ms for 48 silent probes 0.1-5.7 ms (avg 0.6). The 500 ms contract is on the response; managed cleanup at exactly 500.000 ms is not promised. Not covered: a deterministic real pending-connect timeout (needs routed traffic). No VM run on this head; not yet independently reviewed.
- **Other review findings corrected before round 2:** AC03 engine-side subnet/plan validation and partial-result progress behavior passed source review. Base/index synchronization passed; CI [#47629846030](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47629846030) succeeded on `250dfb4`.
- **Accepted implementation constraint / policy caveat:** implementation scans only RFC1918/link-local interfaces and skips public-address interfaces. Founder acceptance records this behavior for B01; it does not establish that this stricter address-class restriction was explicitly part of the frozen AC.
- **Evidence gaps retained:** no real IP printer was available, so AC05 printer indicators are mock/CI only; no Windows VM run on the corrected code head `365dfd9`; previous Founder VM evidence is on older `2c8fb80` and must not be represented as current-head validation. Over-cap and VPN/virtual adapter behavior in the real UI, Windows 10, multiple real NIC scenarios and a real printer remain unverified. CI does not replace VM or field evidence.
- **Interpretation limits:** open TCP 445/9100/515/631 are service indicators only; they do not prove a share, printer model or driver. No ICMP reply does not prove a host is offline. Windows may report a refused connection later than the 500 ms probe window, so a closed port can appear as no response.
- **PR state:** current branch is `claude/lan-discovery-b01-5f2467`; latest code commit recorded above. Handoff is updated in this same PR, not a separate reconciliation PR. Keep PR open until Founder explicitly approves merge.

## NEXT

- Founder: decide whether to explicitly approve merge of B01 PR #54, or leave it open. No merge is authorized by the acceptance decision alone.
- After B01 disposition, Founder sets the next work item.

## Governance boundaries

- Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for MEDIUM/HIGH.
- Maximum two review rounds; after round two Founder decides accept, narrow or cancel. No R3+ without explicit new authorization.
- Architect handles approved documentation, CI/CD and non-core Quick Fixes. Core logic, Update Engine, Worker Runspace and security mechanisms go to Lead Developer with independent Architect review.
- WIP maximum two open PRs; handoff maximum one page, updated in the relevant work PR. No direct commit to `main`; no merge without explicit Founder approval.
- Preserve Windows security: no Everyone/Guest, no Public/Any firewall exposure, no disabling Defender/Firewall/UAC, no weakened print security.
