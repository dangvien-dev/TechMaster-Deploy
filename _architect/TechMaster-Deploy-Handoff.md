# TechMaster Deploy — Current Handoff

**Updated:** 03/12/2026  
**Authority:** Current operating rules are in repository-root [`CLAUDE.md`](../CLAUDE.md). This file records only current work, NEXT and Founder decisions.

## Current work

- **PR #34 — governance/bootstrap cleanup:** OPEN, Draft, not merged. This PR is being completed to make the new Process Reset effective across every active bootstrap entry point and prevent stale HOLD/NEXT text from being read as current.
- **G-03 — `App/Defaults.UI.ps1`:** HIGH risk product defect. Architect-approved remediation design exists; Claude Code is the implementation owner. Implementation PR is not yet recorded as open in this handoff. Architect will perform one focused behavioral review after Lead submits the implementation.
- Product version remains **2.2.31.0** unless a product release change is separately approved.

## NEXT

1. Finish and verify PR #34 cross-document cleanup: root `CLAUDE.md` is the sole operating authority; Gemini and legacy governance/bootstrap files point to it or are explicitly marked historical; this handoff contains no superseded Phase Gate HOLD or old audit NEXT.
2. Founder reviews and decides whether to merge PR #34. No merge is authorized by this handoff.
3. Claude Code implements G-03 in a separate PR against the approved design. HIGH-risk validation requires a VM snapshot, VM test, internal-machine test and exported logs. Architect performs one focused behavioral review.

## Founder decisions in force

- **FOUNDER-DECISION-PROCESS-RESET-01 (03/12/2026):** remove project-wide Phase Gate; classify each work item LOW/MEDIUM/HIGH; freeze acceptance criteria before implementation; maximum two review rounds; after round two Founder chooses accept, narrow or cancel; lessons apply prospectively only.
- Roles: Founder owns scope/risk/merge; Claude Code = Lead Developer + Primary Executor; ChatGPT = Software Architect for MEDIUM/HIGH. No Audit Executor; Antigravity/Gemini receive no work.
- Evidence is proportionate: relevant CI plus VM/real-machine results and exported logs. No mandatory AST inventory, ledger, mutation matrix or blob pin unless Founder requests it or a concrete risk requires it.
- WIP maximum two PRs. Handoff maximum one page. Update handoff within the relevant PR; no separate reconciliation PR. Stop expanding governance documents.
- Preserve historical records, but do not treat them as current operating authority.

## Boundaries

No direct commit to `main`, no merge without explicit Founder approval. G-03 implementation remains with Lead Developer; Architect does not modify core logic, Update Engine, Worker Runspace or security mechanisms.
