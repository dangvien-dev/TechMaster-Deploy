# TechMaster Deploy — Current Handoff

**Updated:** 10/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **Main baseline:** `88de1cb8ddfbc6d092ea201e39ba28f601b488e1`; version `2.2.33.0`. B05 (PR #73) and B05-R2-01 (PR #76) are merged; Issue #72 stays open for its accepted limitations.
- **B04 — Shared Printer (Issue #77, HIGH):** Founder approved the brief, AC01–AC09 and allowlist (Option A) on 10/12/2026. Lead implementation is in the B04 work PR (branch `b04-shared-printer`, draft): UNC preflight (system shares refused); SMB 445 / RPC 135 / ping / remote query reported separately and SMB-closed stops logon, save and query; Guest / no-account refused; server logon test and check-session close are no longer forced, so 2401 / 2404 are reported as a connection still in use and other close codes as failures; server query returns Found / NotFound / Failed (Rpc, Access, Network, Query) and a query failure never reads as a missing share or allows a guessed driver install; read-back requires exactly one connection (name or server-printer alias); `0x000003eb` shows observed data and next check, root cause UNVERIFIED; failures list what stays on the machine (credential, driver, connection), nothing is rolled back. B05 install API reused unchanged.
- **B04 evidence (code `3595b73`):** exact-head Windows CI PASS; Block A on Windows 11 build 26200 PS 5.1 PASS (452 / 56 / 451 assertions); Windows VM run (Founder, 10/12) PASS for AC01, AC02, AC03, AC04 (close code 0), AC05 (Found / NotFound), AC06 (idempotent, case-insensitive), AC08, AC09 — details in PR #78 comment. Mock-only: 2401/2404, query failure, Add-Printer 0x709/0x11b/0x3eb, B05 folder install, RPC over TCP (client had named pipes). Toshiba `0x000003eb` on real hardware stays UNVERIFIED. Real-hardware run (11/12, Canon LBP2900 on physical `DANGVIEN` → client VM): AC02–AC05, AC07 stage logging, AC08 PASS; `Add-Printer` returned `0x00000bcb` with the same driver 3.30.0.0 already installed — root cause UNVERIFIED (client policies `PackagePointAndPrintServerList=1`, `RestrictDriverInstallationToAdministrators=0` noted, not changed). AC07 stays frozen (0x709/0x11b/0x3eb); 0xbcb wording → backlog #81.
- **Found during verification:** 1326 between clones with duplicate machine SID on Windows 11 24H2+ (Event 6167) — backlog #80; misleading 0xbcb text when the same driver is installed — backlog #81. Neither is in B04.
- **Backlog (Issue #75, not scoped):** Fix Driver confirmation wording, ambiguous-INF skip logging, USB missing-driver classification on build 26200.
- **Scope/version:** no product version bump.

## NEXT

1. Architect review R1 of PR #78 (maximum two review rounds).
2. Founder decides whether the mock-only items and the unresolved real-hardware 0xbcb are accepted as limitations of B04.
3. Founder acceptance and separate merge decision.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; update this handoff in the relevant work PR. No direct commit to `main`; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
