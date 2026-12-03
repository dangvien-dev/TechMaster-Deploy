# DECISION RECORD — Founder-confirmed Process Reset

**Status:** FOUNDER_CONFIRMED — 03/12/2026. This file records the decision and rationale; it is not a parallel operating manual. The sole current operating rules are in repository-root [`CLAUDE.md`](../CLAUDE.md). Current work/NEXT is in [`TechMaster-Deploy-Handoff.md`](TechMaster-Deploy-Handoff.md).

Do not use this document instead of CLAUDE.md for task execution. If wording differs, CLAUDE.md controls.

---

# Founder-confirmed Process Reset — TechMaster Deploy

**Status:** FOUNDER_CONFIRMED — 03/12/2026  
**Purpose:** One short operating reference for Founder, Architect and Lead. This records the Founder decision; it does not create a new approval gate or expand anyone's authority.

## 1. Authority and roles

- Founder owns priority, scope approval, risk acceptance and the final merge decision.
- Claude Code is Lead Developer and Primary Executor: implements approved work, runs the tests available to it, and reports concrete blockers.
- ChatGPT is Software Architect: defines/reviews architecture for medium- and high-risk work, writes acceptance criteria, and independently reviews the submitted change.
- No Audit Executor role. Antigravity/Gemini are not assigned work under this reset.
- CLAUDE.md at repository root is the single source of operating rules. AGENT-GOVERNANCE.md, Project Sources and skills must point to it rather than duplicate or override it.
- Existing technical safety constraints in DESIGN.md and code-specific instructions remain applicable. This reset does not authorize unsafe system changes.

## 2. Classify each work item by risk

| Risk | Examples | Minimum completion path |
|---|---|---|
| LOW | UI text, presentation-only changes, documentation | Relevant CI passes; Founder may review and merge without Architect review |
| MEDIUM | Read-only logic, diagnostics, non-mutating checks | One Architect review and test in a VM |
| HIGH | Update Engine, Worker Runspace, Registry writes, Defender, disks or NTFS | Approved specification first; no more than two review rounds; VM snapshot and internal-machine validation |

If scope or behavior crosses a risk boundary, stop and obtain the required approval before continuing. Do not infer authorization from a green CI run.

## 3. Freeze acceptance criteria; bound review

- Acceptance criteria are agreed before implementation and remain fixed for that work item.
- Review only defects against those criteria, regressions, or evidence required by the agreed risk level.
- Maximum two review rounds per work item. After round two, Founder chooses accept, narrow scope, or cancel. Do not create R3+.
- New lessons, rules or checklist items apply to later work; do not apply them retroactively to reject an already completed item.
- Do not weaken tests, suppress errors, hide exit codes or change product behavior outside the approved scope to obtain a pass.

## 4. Evidence that is proportionate to the work

- Minimum acceptance evidence is relevant CI plus the required VM or real-machine test, with exported logs/results.
- CI proves only what that workflow actually runs. A documentation-only CI pass is not proof of product runtime behavior.
- Do not require AST inventories, ledgers, mutation matrices, pinned blob hashes or large audit packages unless the Founder explicitly asks for them or a concrete risk makes one necessary.
- Reuse evidence only when it still applies to the same code, inputs and test conditions.

### When the execution environment lacks a Windows tool

Follow the Lead's operating instruction: do not stop at “tool unavailable” or mark a check UNVERIFIED solely because the cloud session lacks Windows PowerShell 5.1, WPF or another local tool. Give the Founder an exact, safe command to run on the Windows machine, including working directory, PowerShell type, whether Administrator is required, whether it changes the machine, and the output to return. Then inspect the returned output before recording the result.

Exception: if the Founder or an explicit execution authorization forbids the test, or the Founder cannot/declines to run it, record the item as not verified and state that specific reason. Never ask the Founder to run a destructive or out-of-scope command.

## 5. Work in progress and handoff

- Keep at most two open PRs in progress.
- Handoff is one page maximum: current work, next work, and decisions/blockers only. Do not turn it into an audit archive or repeat commit histories.
- Update handoff in the relevant work PR; do not open a separate reconciliation PR.
- Stop creating new governance documents. Spend effort on product code, tests and fixing real defects.
- Preserve historical records when needed, but do not treat archived procedures as current authority.

## 6. Current execution priority

1. G-03 remediation in App/Defaults.UI.ps1: HIGH risk. Claude implements against the Architect-approved design; Architect performs one focused behavioral review on the PR. Required validation follows the HIGH-risk path above.
2. One bounded governance-cleanup PR may align CLAUDE.md, AGENT-GOVERNANCE.md, the one-page HANDOFF.md, and archive legacy _architect/ material without deleting history. Do not create a separate process proposal or reconciliation PR.
3. PRs #16, #20, #22, and #28 are not active work under this reset; follow their current GitHub disposition.

## 7. Explicit limits

This reset does not authorize an unapproved product change, a direct commit to main, or a merge without the Founder's decision. It removes the project-wide Phase Gate; each work item uses only the risk-appropriate checks above.
