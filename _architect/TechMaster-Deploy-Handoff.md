# TechMaster Deploy — Current Handoff

**Updated:** 10/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **Main baseline:** `88de1cb8ddfbc6d092ea201e39ba28f601b488e1`; version `2.2.33.0`. B05 (PR #73) and B05-R2-01 (PR #76) are merged; Issue #72 stays open for its accepted limitations.
- **B04 — Shared Printer (Issue #77, HIGH):** Founder approved the brief, AC01–AC09 and allowlist (Option A) on 10/12/2026. Lead implementation is in the B04 work PR (branch `b04-shared-printer`, draft): UNC preflight (system shares refused); SMB 445 / RPC 135 / ping / remote query reported separately and SMB-closed stops logon, save and query; Guest / no-account refused; server logon test and check-session close are no longer forced, so 2401 / 2404 are reported as a connection still in use and other close codes as failures; server query returns Found / NotFound / Failed (Rpc, Access, Network, Query) and a query failure never reads as a missing share or allows a guessed driver install; read-back requires exactly one connection (name or server-printer alias); `0x000003eb` shows observed data and next check, root cause UNVERIFIED; failures list what stays on the machine (credential, driver, connection), nothing is rolled back. B05 install API reused unchanged.
- **B04 evidence so far:** mock/failure-injection suite passes locally on PowerShell 7 Linux with an identity shim (`REPORTED` by Lead, not authoritative). Exact-head Windows CI, Windows 11 VM print-server run and internal-machine run are pending. Toshiba `0x000003eb` on real hardware remains UNVERIFIED.
- **Backlog (Issue #75, not scoped):** Fix Driver confirmation wording, ambiguous-INF skip logging, USB missing-driver classification on build 26200.
- **Scope/version:** no product version bump.

## NEXT

1. Exact-head CI on the B04 PR; fix only in-scope failures.
2. Founder runs the Section 5 VM verification block from the PR (print server VM + client VM, snapshot first) and attaches the transcript.
3. Architect review R1 of the B04 PR (maximum two rounds); then Founder acceptance and separate merge decision.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; update this handoff in the relevant work PR. No direct commit to `main`; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
