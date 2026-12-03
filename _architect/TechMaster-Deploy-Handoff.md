# TechMaster Deploy — Current Handoff

**Updated:** 03/12/2026  
**Authority:** Current operating rules are in repository-root [`CLAUDE.md`](../CLAUDE.md). This file records only current work, NEXT and Founder decisions. Commit, PR head and CI history live in Git/GitHub, not here.

## Current state

- Token-efficiency rules proposed in [PR #38](https://github.com/dangvien-dev/TechMaster-Deploy/pull/38): documentation-only change to root `CLAUDE.md`, awaiting Founder review/merge; no CI result or merge claimed.

- Product version on `main`: **2.2.32.0**.
- **G-03 (cleanup timer could stop before receiving the finished worker): DONE.** Merged via PR #35 (HIGH risk path: CI fault injection, one Architect review round with no blocking defect, internal-machine test on KY-THUAT passed 4/4). Architect's non-blocking note on the transient-fault warning was answered in the PR and not changed.
- **LAN-01 and ARCH-02 audits: STOPPED** at their current state by Founder decision. Their records under `_architect/` are historical only. PRs #16, #20, #22 closed.
- PRs previously reported as open have now been closed/merged per Founder; current GitHub open-PR search returned no open PRs. The current branch is the source of truth for this work.

## NEXT

- **Draft plan PR: LAN Share completion + WPF single-line input consistency.** UI rule clarification is LOW risk/documentation; enforcing the rule in `App/Test-DesignRules.ps1` is a test-only follow-up; runtime/XAML fixes are assigned to Claude Code after scope and acceptance are frozen. LAN Share is a separate MEDIUM/HIGH product item depending on whether it changes credentials, firewall, SMB, printer-driver or registry behavior. No security weakening.

## Founder decisions in force

- **FOUNDER-DECISION-PROCESS-RESET-01 (03/12/2026):** no project-wide Phase Gate; each work item uses LOW/MEDIUM/HIGH risk path; acceptance criteria are frozen before implementation; maximum two review rounds; after round two Founder chooses accept, narrow or cancel; lessons apply prospectively only.
- Roles: Founder owns scope/risk/merge; Claude Code = Lead Developer + Primary Executor; ChatGPT = Software Architect for MEDIUM/HIGH. No Audit Executor; Antigravity/Gemini receive no work.
- Evidence is proportionate: relevant CI plus VM/real-machine results and exported logs. No mandatory AST inventory, ledger, mutation matrix or blob pin unless Founder requests it or a concrete risk requires it.
- WIP maximum two open PRs. Handoff maximum one page. Update handoff within the relevant PR; no separate reconciliation PR. Stop expanding governance documents.
- Preserve historical records, but do not treat them as current operating authority.

## Boundaries

No direct commit to `main`, no merge without explicit Founder approval. Core business logic, Update Engine, Worker Runspace and security-mechanism implementation stay with Lead Developer; Architect reviews independently.
