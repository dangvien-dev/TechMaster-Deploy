# TechMaster Deploy — Current Handoff

**Updated:** 06/12/2026

**Authority:** Root [`CLAUDE.md`](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** release **2.2.33.0** (`version.txt` unchanged), at `a2c4cbc`. Post-merge CI [47660368291](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47660368291) SUCCESS.
- **Merged:** B2-01 Client Connect ([#41](https://github.com/dangvien-dev/TechMaster-Deploy/pull/41)), B2-02 TCP 445 pre-check ([#45](https://github.com/dangvien-dev/TechMaster-Deploy/pull/45)), B2-03 forced-overload cleanup ([#48](https://github.com/dangvien-dev/TechMaster-Deploy/pull/48)/[#49](https://github.com/dangvien-dev/TechMaster-Deploy/pull/49)), B2-04 interactive-user WTS fallback ([#52](https://github.com/dangvien-dev/TechMaster-Deploy/pull/52)), B01 LAN Discovery ([#54](https://github.com/dangvien-dev/TechMaster-Deploy/pull/54), merge `a2c4cbce8f27613efbbf16475c3231f64db04c5b`).
- **B01 LAN Discovery: MERGED 06/12/2026**, MEDIUM, read-only. Limits 256 targets/interface, 16 concurrent probes, 500 ms/probe, 45 s/interface. The 500 ms contract is on the response (a monotonic completion-callback timestamp; `>=` is late); cleanup time is measured, not promised. Scans only RFC 1918 / link-local interfaces. Open TCP 445/9100/515/631 are indicators only; no ICMP reply does not prove a host is off.
- **B01 evidence limits (accepted by Founder):** no real IP printer (AC05 is mock/CI only); over-cap, VPN/virtual adapters in the real window, Windows 10 and multiple real NICs not evidenced; the cancellation lifecycle of the overall-deadline and start-failure paths is mock evidence; VM runs on later heads covered `Test-LanDiscovery` only (6 of 6 PASS on `ab91d86`).
- **Earlier limits kept:** B2-01 cancel-failure / Registry rollback paths are mock/CI only; B2-02 VM drive mapping and refused/unresolvable server through the window not evidenced; B2-03 native cleanup codes are mock-only; B2-04 disconnected/RDP, domain-joined and Entra ID sessions not evidenced.

## Issue #56 — B01 follow-up: timing-test stability (test-only, in progress)

- **Scope:** test-only; no change to `LanDiscovery.Core.ps1`, `LanDiscovery.Native.cs`, WPF runtime, Worker, cancellation or security code. Branch `claude/test-timing-stability-56`.
- **Delivered:** `Test-LanDiscovery.ps1` now states its timing policy: `[B]` boundary logic uses injected exact completion times (load-independent), `[I]` real timers/sockets are integration coverage with tolerances from measurement. Changed: cancel promptness is measured from the cancel request (bound 400 ms = the probe timeout it must not wait for; measured max 47.9 ms idle / 142.8 ms under load) instead of total scan time; the real-timer clock test uses a 60 ms delay (margin over timers seen firing ~10 ms early on the VM). New `App/Invoke-TimingStability.ps1` repeats suites N times, optionally under CPU load, with calibration, log + JSON; CI runs 3 repeats.
- **Evidence:** see the PR body for exact SHA, CI run and per-layer results. Local (dev machine, 16 cores, PS 5.1): idle 5 of 5 PASS, one busy process per core 6 of 6 PASS (a baseline load run before the change failed 1 of 4 on the cancel-time bound). VM (Founder-run, 1 vCPU, one busy process): first run of `cce7c46` under load failed 4 of 5, on two timing assertions added in this PR (a timer-based cancel lost the race against the probe timeout; a timer callback ran ~120 ms late). Fixed (cancel issued directly with a 5000 ms probe timeout; no upper bound on a callback delay); not reproduced locally with a 1-core emulation (12 of 12 PASS), so a VM re-run is still required. Second VM run on `b1dad8f` (load): 3 of 5 PASS; the 2 failures were `Slow probe creation ... (observed 1)`: with a 40 ms limit every probe expired before the next was created on that VM; the limit is now 400 ms (stronger, not weaker). Third VM run on `0e93986` (Founder-run, Windows, 1 vCPU, PS 5.1, `-Load Cpu`): `Test-LanDiscovery` **5 of 5 PASS** (49-58 s each). The idle VM runs and the timer calibration of that batch were not reported, Idle VM run on `95facf6` (1 vCPU, 5 runs): 4 PASS, 1 FAIL (the cold first run): the disposal-lifetime check measured from when the fake handle object was built, not from the probe's own start, so ~20 ms of cold set-up looked like an early close. The test now measures from the probe's `StartTs` and asserts `>= 500 ms` (stricter than the old `>= 480`). Idle VM re-run on `dca8e3b` (1 vCPU, no load): **5 of 5 PASS** (29 s each); with the loaded run on `0e93986` (5 of 5 PASS) the VM evidence is complete for `Test-LanDiscovery`. The VM timer calibration was not reported.
- **Architect review round 1 (head `66b92a7`) NEEDS FIX on the runner, fixed in this PR, test-only:** F58-01 `Invoke-TimingStability.ps1` now reads the child exit code from the process object (timeout enforced) and counts a run PASS only with exit 0 **and** a valid `PASS: n` line; F58-02 strict parameters (`Runs` 1-50, `LoadWorkers` 0-64, `Tag` one safe folder name that cannot leave `_verification-output`, suites must be `Test-*` files inside `App`, invalid input exits 2 before anything runs); F58-03 a load worker that cannot start fails the batch (exit 1), runs no suite and stops the workers already started. New `App/Test-TimingStability.ps1` (44 assertions, also a CI step) proves each negative path; with the runner mutated to `exit 0` it fails as it should.

## NEXT

- Issue #56: Architect round 2 (limited to F58-01..03) with exact-head CI; Founder decides merge.

## Governance boundaries

- Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for MEDIUM/HIGH.
- Maximum two review rounds; after round two Founder decides accept, narrow or cancel. No R3+ without explicit new authorization.
- Architect handles approved documentation, CI/CD and non-core Quick Fixes. Core logic, Update Engine, Worker Runspace and security mechanisms go to Lead Developer with independent Architect review.
- WIP maximum two open PRs; handoff maximum one page, updated in the relevant work PR. No direct commit to `main`; no merge without explicit Founder approval.
- Preserve Windows security: no Everyone/Guest, no Public/Any firewall exposure, no disabling Defender/Firewall/UAC, no weakened print security.
