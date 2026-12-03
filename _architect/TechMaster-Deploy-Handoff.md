# TechMaster Deploy — Current Handoff

**Updated:** 03/12/2026  
**Authority:** Current operating rules are in repository-root [`CLAUDE.md`](../CLAUDE.md). This file records only current work, NEXT and Founder decisions.

## Current work

- **PR #34 — governance/bootstrap cleanup:** OPEN, Draft, not merged. This PR aligns all current bootstrap entry points with FOUNDER-DECISION-PROCESS-RESET-01. CI must pass on its exact final head; Founder decides merge.
- **PR #35 — G-03 remediation:** OPEN, Ready for review, not merged. Head `c7ecfc87f95dadb148b422d7dcc317d5d1a25405`. Claude Code changed `App/Defaults.UI.ps1` and `App/Test-DefaultsWpf.ps1`, with release metadata for version `2.2.32.0`. Windows WPF CI #218 passed on this exact head. VM snapshot / internal-machine validation remains outstanding per PR description.
- **Main baseline:** `1b50a026707c017a3aaadfe8709ba1008d1f9144`; main product version `2.2.31.0`. PR #35's version is not on main unless/ until merged.

## NEXT

1. Finish the cross-document bootstrap review of PR #34 and verify CI on its exact final head. Founder decides whether to merge it.
2. Architect performs the single focused behavioral review of PR #35 against the approved G-03 design and frozen acceptance criteria. Do not expand into `Wpf.Runtime.ps1`, `Defaults.Core.ps1`, Update Engine, Worker Runspace logic or security.
3. Complete HIGH-risk validation for PR #35: VM snapshot, VM test and internal-machine test, with exported logs. Founder decides accept/narrow/cancel and merge.

## Founder decisions in force

- **FOUNDER-DECISION-PROCESS-RESET-01 (03/12/2026):** no project-wide Phase Gate; each work item uses LOW/MEDIUM/HIGH risk path; acceptance criteria are frozen before implementation; maximum two review rounds; after round two Founder chooses accept, narrow or cancel; lessons apply prospectively only.
- Roles: Founder owns scope/risk/merge; Claude Code = Lead Developer + Primary Executor; ChatGPT = Software Architect for MEDIUM/HIGH. No Audit Executor; Antigravity/Gemini receive no work.
- Evidence is proportionate: relevant CI plus VM/real-machine results and exported logs. No mandatory AST inventory, ledger, mutation matrix or blob pin unless Founder requests it or a concrete risk requires it.
- WIP maximum two open PRs. Handoff maximum one page. Update handoff within the relevant PR; no separate reconciliation PR. Stop expanding governance documents.
- Preserve historical records, but do not treat them as current operating authority.

## Boundaries

No direct commit to `main`, no merge without explicit Founder approval. G-03 implementation remains with Lead Developer; Architect reviews independently and does not modify core logic, Update Engine, Worker Runspace or security mechanisms.
