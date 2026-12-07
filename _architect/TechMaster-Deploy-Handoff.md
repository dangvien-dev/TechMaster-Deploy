# TechMaster Deploy — Current Handoff

**Updated:** 07/12/2026

**Authority:** Root [`CLAUDE.md`](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** release **2.2.33.0** (`version.txt` unchanged), at `4d052aec9b7a7a0f4c6a4cc9f5bcc15fa2fcc6a7` (governance [PR #60](https://github.com/dangvien-dev/TechMaster-Deploy/pull/60)). Post-merge CI [47717057575](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47717057575) still in progress when this was written.
- **Merged:** B2-01 Client Connect ([#41](https://github.com/dangvien-dev/TechMaster-Deploy/pull/41)), B2-02 TCP 445 pre-check ([#45](https://github.com/dangvien-dev/TechMaster-Deploy/pull/45)), B2-03 forced-overload cleanup ([#48](https://github.com/dangvien-dev/TechMaster-Deploy/pull/48)/[#49](https://github.com/dangvien-dev/TechMaster-Deploy/pull/49)), B2-04 interactive-user WTS fallback ([#52](https://github.com/dangvien-dev/TechMaster-Deploy/pull/52)), B01 LAN Discovery ([#54](https://github.com/dangvien-dev/TechMaster-Deploy/pull/54), merge `a2c4cbce8f27613efbbf16475c3231f64db04c5b`).
- **B01 LAN Discovery: MERGED 06/12/2026**, MEDIUM, read-only. Limits 256 targets/interface, 16 concurrent probes, 500 ms/probe, 45 s/interface. The 500 ms contract is on the response (a monotonic completion-callback timestamp; `>=` is late); cleanup time is measured, not promised. Scans only RFC 1918 / link-local interfaces. Open TCP 445/9100/515/631 are indicators only; no ICMP reply does not prove a host is off.
- **B01 evidence limits (accepted by Founder):** no real IP printer (AC05 is mock/CI only); over-cap, VPN/virtual adapters in the real window, Windows 10 and multiple real NICs not evidenced; the cancellation lifecycle of the overall-deadline and start-failure paths is mock evidence; VM runs on later heads covered `Test-LanDiscovery` only (6 of 6 PASS on `ab91d86`).
- **Earlier limits kept:** B2-01 cancel-failure / Registry rollback paths are mock/CI only; B2-02 VM drive mapping and refused/unresolvable server through the window not evidenced; B2-03 native cleanup codes are mock-only; B2-04 disconnected/RDP, domain-joined and Entra ID sessions not evidenced.

## Issue #56 — B01 timing-test stability ([PR #58](https://github.com/dangvien-dev/TechMaster-Deploy/pull/58)) — MERGED (test-only)

- No change to LAN discovery product code, WPF runtime, Worker, cancellation or security code. `Test-LanDiscovery.ps1` states its timing policy (`[B]` injected exact times, `[I]` real timers/sockets with measured tolerances); new `App/Invoke-TimingStability.ps1` repeats suites (optionally under CPU load) and `App/Test-TimingStability.ps1` proves its negative paths. Founder-run VM (1 vCPU): `Test-LanDiscovery` 5 of 5 PASS idle and 5 of 5 under load on the final heads. Architect round 1 findings F58-01..03 fixed in the PR. Details live in the PR body.

## B03 — IP Printer Setup ([Issue #57](https://github.com/dangvien-dev/TechMaster-Deploy/issues/57), [PR #59](https://github.com/dangvien-dev/TechMaster-Deploy/pull/59)) — ACTIVE (Draft, BLOCKED on round 2 finding)

- **Scope/risk:** HIGH, Founder-approved; `version.txt` stays `2.2.33.0`. Standard TCP/IP port and queue only; the driver must already exist in the Print Spooler (`Get-PrinterDriver`). B03 stages, installs or registers no driver (B05, Draft) and does not touch Worker Runspace, Registry, Firewall or SMB.
- **Implemented in `App/PrinterConnect.Core.ps1`:** all validation and port/queue conflict checks run before any mutation; deterministic `IP_<addr>[_<port>]` port reused only if address, TCP port, Protocol `RAW` and `SNMPEnabled=False` all read back and match; queue reused only if port and driver match; read-back of exact name, driver and port; a failed TCP probe is a warning; rollback removes only a port created by the same run and only if no queue uses it (`Succeeded`/`SkippedInUse`/`Failed`, never forced); log failures never block a step or the rollback; A4/default/test-page failures after a verified queue give partial success. IP mode hides the driver-folder button, refuses `Scan` and lists only spooler-registered drivers.
- **Review:** Architect round 1/2 REQUEST CHANGES (F01 port identity, F02 log isolation, F03 IP-mode folder UI) fixed. Round 2/2 on `2170da4`: BLOCKED, B03-R2-F01 (`Protocol` said to be numeric, citing `Win32_TCPIPPrinterPort`). **Lead disputes; product code unchanged:** `Get-PrinterPort` returns `ROOT/StandardCimv2` port classes, not that class, and the real-spooler run below passed new-port read-back and re-run reuse, both of which require `[string]Protocol -ceq 'RAW'`. **Read-only check done (Founder-run, Windows PowerShell 5.1, 07/12/2026):** 6 TCP/IP ports; `Protocol` is `...TcpIpPort.ProtocolEnum` printing `RAW`; CIM class `MSFT_TcpIpPrinterPort`; 0 ports where the printed `RAW` fails `[string]$Protocol -ceq 'RAW'`. Only the summary line was seen by Lead; the per-port output is on the Founder machine. Finding left for Founder/Architect decision (no round 3).
- **Evidence:** mock/failure-injection tests in `Test-PrinterConnect.ps1` and `Test-PrinterConnectWpf.ps1`; CI on `1824176` passed. Founder-run Windows 11 real-spooler script on `1824176` (06/12/2026): 10 of 10 PASS (new port/queue, re-run, port/queue conflicts, unregistered driver, rollback of a new port, rollback skipped when in use, LPR and SNMP-on ports refused, pre-existing resources unchanged). Limits: queue failure was forced by replacing `Add-Printer`; port-removal error, default-printer and test-page steps unobserved; VM snapshot not confirmed in output; Logs stay on the Founder machine.
- **Real IP printer (Founder-run, internal machine, `192.168.1.201`, driver `TOSHIBA Universal Printer 2`, 07/12/2026, head `368a29e`, product code same as `1824176`):** two runs of the 6-case script, both `6 cases, 0 FAIL, exit 0`, TCP 9100 reachable. Run 2 with `PrintTestPage=True`: the Founder reports the printer printed the test sheet. Limits: Lead has seen only the summary lines, not the result/transcript files; whether the port pre-existed is not recorded here; default-printer step not exercised; the script removes its test queue afterwards.

## NEXT

- Founder: decide on B03-R2-F01 using the type check above (no round 3). Real-printer validation is done (above); it also read `Protocol` back as `RAW` on real ports. No merge is authorized.
- B05 (driver staging/registration via `Add-PrinterDriver`) stays Draft and must take the post-B03 baseline.

## Governance boundaries

- Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for MEDIUM/HIGH.
- Maximum two review rounds; after round two Founder decides accept, narrow or cancel. No R3+ without explicit new authorization.
- Architect handles approved documentation, CI/CD and non-core Quick Fixes. Core logic, Update Engine, Worker Runspace and security mechanisms go to Lead Developer with independent Architect review.
- WIP maximum two open PRs; handoff maximum one page, updated in the relevant work PR. No direct commit to `main`; no merge without explicit Founder approval.
- Preserve Windows security: no Everyone/Guest, no Public/Any firewall exposure, no disabling Defender/Firewall/UAC, no weakened print security.
