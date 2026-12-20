# ADR-001: Hybrid Handoff v1 — Draft 5

**Revision:** Draft 5 Revision 1 — independent reviewer and repository-document authority clarifications  
**Project:** TechMaster-Deploy  
**Decision status:** `PROPOSED`  
**Review state:** `FOUNDER_REQUEST_CHANGES_ADDRESSED_PENDING_REVIEW`  
**Founder approval:** `PENDING`  
**Founder role-policy decision:** `PENDING_TRACEABLE_EVIDENCE`  
**Implementation:** `NOT_AUTHORIZED`

> Draft 4 Revision B received the Founder decision `REQUEST_CHANGES`.
> Draft 5 addresses the requested clarification of authority, responsibilities,
> execution authorization and risks.
>
> A prior conversation was understood to confirm the default-advisory / per-Issue
> delegated Quick Fix model. However, no traceable Issue, PR or comment reference
> for that role-policy decision is recorded here. Under INV-02, treat the decision
> as `UNVERIFIED` until the Founder records or links its confirmation in a
> traceable repository record. This does not approve the complete ADR or authorize
> repository changes, checker implementation, governance migration or any Issue.

## 1. Context and problem

`_architect/TechMaster-Deploy-Handoff.md` serves as the coordination snapshot
between work sessions. The Hybrid Handoff proposal separates durable decisions
from live repository state and proposes a read-only consistency checker.

The governance model must also make authority boundaries explicit:

1. Founder owns priority, scope, risk acceptance, work-item acceptance and merge.
2. Architect is advisory by default and does not have standing implementation authority.
3. Lead Developer is the Primary Executor for product implementation.
4. Founder may delegate a specific Quick Fix to Architect for one Issue, with
   a defined scope, allowlist and measurable acceptance criteria.
5. Approval of an ADR, specification, review, Issue closure, PR merge or CI result
   must not be interpreted as implementation authorization.

### 1.1 Governance constraints

- Root `CLAUDE.md` is the sole authoritative operating rulebook.
- Handoff is a concise status/NEXT snapshot, not a second rulebook.
- Founder retains authority over priority, scope, risk acceptance, acceptance,
  governance changes and merge.
- No implementation begins without explicit authorization for the specific work item.
- Core business logic, Update Engine, Worker Runspace and security-mechanism
  implementation remain Lead Developer responsibilities.
- No direct commit to `main`; no merge without explicit Founder approval.

## 2. Decision: Hybrid Handoff v1

**Markdown for Decisions, GitHub for State.**

The proposal has three layers:

1. **Authoritative sources:** query technical state from GitHub and release
   version from `version.txt`.
2. **Intent-based handoff:** retain current work, Founder-approved NEXT,
   active decisions, blockers, transition conditions and source links.
3. **Read-only consistency checker:** collect evidence, evaluate deterministic
   rules and report findings; it does not mutate repository state or make decisions.

### 2.1 Authority matrix

| Decision / activity | Founder | Architect | Lead Developer |
|---|---|---|---|
| Priority and NEXT | Owns and approves | Advises | Reports |
| Scope and allowlist | Approves | Proposes/reviews | Implements approved scope |
| Risk acceptance | Owns | Assesses/advises | Reports technical risk |
| Architecture and specifications | Approves decisions | Authors/recommends | Provides implementation feedback |
| Product implementation | Authorizes | No default execution authority | Primary executor |
| Quick Fix implementation | Explicitly delegates per Issue | May execute only within specific delegation | May execute if assigned/authorized |
| Core logic, Update Engine, Worker Runspace, security | Authorizes | Specifies/reviews | Implements |
| Independent review | Designates/approves an independent reviewer for Architect-executed Quick Fixes; accepts/rejects | Reviews independently when not implementer; cannot review own implementation | Supplies evidence |
| Work-item acceptance | Owns | Recommends | Reports completion |
| Draft-to-Ready / merge | Approves | No independent authority | No independent authority |

This matrix separates decision authority, advisory responsibility and execution
responsibility. Role title or technical capability does not create implementation
authorization.

## 3. Architecture invariants

- **INV-01 State authority:** technical state must be verified from GitHub,
  not inferred from a handoff snapshot.
- **INV-02 Founder intent:** NEXT and Founder Decisions change only with
  traceable Founder approval or authorization.
- **INV-03 No silent reconciliation:** the checker does not automatically
  edit handoff, NEXT or decisions.
- **INV-04 No regression:** content does not win merely because of timestamp,
  merge order or newer SHA.
- **INV-05 Evidence-based:** missing mandatory evidence cannot produce PASS.
- **INV-06 Governance preservation:** this ADR does not itself modify
  `CLAUDE.md` or create a new mandatory gate.
- **INV-07 Validation != authorization:** PASS does not authorize implementation,
  scope changes, Draft-to-Ready transition or merge.
- **INV-08 Semantic separation:** the checker identifies deterministic signals;
  Architect interprets; Founder decides matters within Founder authority.
- **INV-09 Read-only:** the checker does not create commits, Issues, PRs,
  CI changes or repository mutations.
- **INV-10 Founder Authorization:** no implementation begins without explicit
  Founder authorization for the specific work item.
- **INV-11 Advisory by Default:** Architect is advisory by default. Approval
  of an ADR, specification or review does not authorize implementation.
- **INV-12 Per-Issue Delegation:** Architect may execute a Quick Fix only when
  Founder explicitly delegates that specific Issue with objective, scope,
  file allowlist and measurable acceptance criteria.
- **INV-13 No Implied Authority:** CI PASS, Issue closure, PR merge, document
  approval or prior delegation does not create or extend implementation
  authority for another work item.
- **INV-14 Scope Freeze:** Architect and Lead Developer stop when a change
  would exceed authorized scope, allowlist, risk boundary or acceptance criteria.
- **INV-15 Separation of Duties:** an Architect who implements a change must
  not represent their own implementation review as independent review.
- **INV-16 Independent Reviewer Pre-designation:** every Quick Fix delegated to
  Architect requires a named independent reviewer designated or explicitly
  approved by Founder before implementation starts. The reviewer must review
  the final proposed change before Founder acceptance.

## 4. Validation model

### 4.1 Independent dimensions

| Field | Values | Meaning |
|---|---|---|
| `check_result` | `PASS`, `FAIL`, `UNVERIFIED`, `STALE`, `NOT_APPLICABLE` | Result of an individual check |
| `policy_status` | `PASS`, `STALE`, `CONFLICT`, `UNVERIFIED` | Aggregate policy result |
| `severity` | `INFO`, `WARNING`, `ERROR`, `BLOCKER` | Finding impact |
| `observed_result` | Raw source value | Must not be rewritten as a different result |
| `review.resolution` | `PENDING`, `RESOLVED`, `NOT_APPLICABLE` | Review handling state |

`CONFLICT` may indicate a verified mandatory condition violation; it does not
necessarily mean GitHub itself is inconsistent. `PASS` is limited to the
evaluated policy scope and is never authorization.

### 4.2 Aggregation contract

Before aggregation, determine the policy scope, applicable mandatory checks
and evidence establishing applicability. If the mandatory set is incomplete
or a required condition is unevaluated, the result is `UNVERIFIED`, unless
a verified conflict takes precedence.

Apply in this order:

1. A verified mandatory `FAIL` or in-scope conflict produces `CONFLICT`.
2. Otherwise, a mandatory `UNVERIFIED`, missing required evidence or pending
   semantic review affecting a mandatory condition produces `UNVERIFIED`.
3. Otherwise, unresolved `STALE` evidence affecting policy produces `STALE`.
4. `PASS` is allowed only when scope and mandatory checks are complete,
   all applicable mandatory conditions are verified, and no relevant review
   or stale evidence remains unresolved.

An empty mandatory-check set is not automatically PASS. Applicability must
be established by evidence. Non-mandatory findings remain visible but do not
automatically create a policy conflict.

### 4.3 Fail-closed behavior

For actions that depend on mandatory conditions:

- `CONFLICT` stops the affected action.
- `UNVERIFIED` prevents reliance on an unverified condition.
- `STALE` requires reassessment.

This proposal does not itself enable required status checks or change merge authority.

## 5. Validation rules

### VAL-01: Main and approved baseline

- Query current `main HEAD`; distinguish it from approved baseline and PR base/head.
- Perform path intersection only when baseline and applicable rules are verified.
- If a mandatory baseline cannot be verified, return `UNVERIFIED`; do not invent one.
- A changed `main HEAD` alone does not automatically create `CONFLICT`
  or invalidate NEXT.

### VAL-02: Work item

Verify Issue existence, current state and reference in NEXT. A closed Issue
may still be relevant to review or post-completion work; the checker reports
signals for Architect interpretation.

### VAL-03: Pull request

Verify PR existence, Draft/Ready/Open/Merged/Closed state, base branch,
head SHA and changed files against the approved allowlist. Never infer
merge authorization from PR state.

### VAL-04: CI on exact SHA

| Observation | `check_result` | Policy implication |
|---|---|---|
| Mandatory CI has not run, is running or is inaccessible | `UNVERIFIED` | `UNVERIFIED` unless a verified conflict takes precedence |
| Mandatory CI failed on exact SHA | `FAIL` | `CONFLICT` |
| Non-mandatory CI failed on exact SHA | `FAIL` | `WARNING` finding; no automatic global conflict |
| Mandatory CI succeeded on exact SHA | `PASS` | Only that check passes; aggregate policy separately |
| CI result belongs to an older SHA | `STALE` or `UNVERIFIED` | Does not verify current head |

Preserve raw CI conclusion, workflow/check identity, observed SHA and evidence link.
Do not infer aggregate PASS from one CI result.

### VAL-05: NEXT

Verify references and approval evidence when NEXT changes. Issue closure or PR
merge alone does not establish that NEXT is correct or authorize its replacement.

### VAL-06: Handoff modifications

Detect handoff edits, NEXT/decision/blocker changes, allowlist violations and
concurrent edits. The checker does not reconcile or restore snapshots.

## 6. Evidence contract

Each finding records the individual check result and sufficient metadata
for audit. The following is illustrative, not live GitHub data:

```yaml
finding:
  rule_id: VAL-04
  subject: PR
  reference: null
  mandatory: null
  check_result: UNVERIFIED
  severity: WARNING
  expected_condition: null
  observed_result: null
  expected_sha: null
  expected_sha_applicability: REQUIRED
  observed_sha: null
  observed_sha_applicability: REQUIRED
  source_type: null
  checked_at: null
  evidence_url: null
  reason: "CI result unavailable"
review:
  required: false
  owner: null
  reason: null
  resolution: NOT_APPLICABLE
policy:
  scope: null
  policy_status: UNVERIFIED
```

- `null` means unknown/unverified, not N/A.
- N/A requires `*_applicability: NOT_APPLICABLE` and a rule-based reason.
- `checked_at` is the actual check time, preferably UTC ISO 8601.
- PASS requires reference, expected condition, observed result, source,
  timestamp, evidence and exact SHA when applicable.
- Freshness depends on identity/SHA and source state, not timestamp alone.
- API errors or missing permissions produce `UNVERIFIED`, never an assumption.
- Reports retain policy scope, mandatory rules, individual findings,
  raw source results and pending review. Never include secrets.

## 7. Semantic review and concurrency

- **CC-01 Scoped changes:** PR changes only handoff portions within approved
  work item and allowlist.
- **CC-02 NEXT ownership:** Issue/PR completion does not authorize Developer
  to change NEXT.
- **CC-03 Latest main:** compare current main, approved decisions and scope
  before accepting changes.
- **CC-04 Deterministic signals:** concurrent NEXT edits, changed decision
  references, relevant blockers and allowlist violations are review triggers,
  not automatic semantic conclusions.
- **CC-05 Authority matrix:** apply §2.1 by data/decision type.
- **CC-06 Post-merge:** bootstrap after merge rechecks live state; pre-merge
  evidence does not prove post-merge state.

Architect evaluates semantic impact and recommends disposition. Matters
involving NEXT, scope, exceptions or Founder decisions are escalated to Founder.
The checker never marks a semantic review `RESOLVED` by itself.

## 8. Operational workflow

1. Read `CLAUDE.md` on current `main`, Architect Skill and handoff.
2. Verify current `main` SHA, version, relevant Issues/PRs and applicable CI.
3. Identify NEXT, approved decisions, work item, scope and baseline.
4. Run the checker and produce evidence-based findings and aggregate status.
5. Architect reviews stale evidence and semantic findings.
6. Founder decides matters within Founder authority.
7. Perform only actions covered by separate, explicit authorization.
8. Before any Architect implementation, verify the per-Issue delegation
   requirements in §9.2, including the pre-designated independent reviewer.
9. For an Architect-executed Quick Fix, obtain the designated review of the
   final PR head and resolve review findings before presenting the work item
   for Founder acceptance.

## 9. Implementation boundaries and execution authorization

### 9.1 Default authority

- Architect is advisory by default.
- Architect may analyze, recommend, write specifications, define acceptance
  criteria, prepare validation plans and conduct independent reviews without
  implementation authority.
- Architect may prepare advisory drafts in the conversation or a private
  working artifact. Architect must not edit, create, delete or commit repository
  documents (including ADRs, handoff, CLAUDE.md or Skills) without explicit
  Founder authorization for the specific work item, exact scope and file
  allowlist. A request to draft, review or prepare content is not repository
  modification authorization.
- Architect must not modify repository files, code, tests, workflows or
  governance merely because a change appears small, safe, documentation-only
  or technically straightforward.
- No implementation authority is implied by ADR approval, specification
  approval, Issue assignment, CI status, PR status, Issue closure or prior work.

### 9.2 Founder delegation for Architect Quick Fix

Founder may delegate a specific Quick Fix to Architect on a per-Issue basis.

The delegation must identify:

1. Issue number and desired outcome.
2. Exact baseline commit SHA.
3. Approved scope and explicit exclusions.
4. Exact file allowlist.
5. Risk classification and rationale.
6. Measurable acceptance criteria.
7. Required validation and evidence.
8. Branch and Draft PR requirements, plus stop conditions.
9. The named independent reviewer, designated or explicitly approved by
   Founder before implementation starts, including confirmation that the
   reviewer is not the implementer and can review the exact change.
10. Explicit statement that Architect is authorized to implement this Issue.

If any required element is missing or ambiguous, authorization is not
effective and Architect remains advisory-only. A reviewer name added after
implementation has started does not satisfy the pre-designation requirement.
If no suitable independent reviewer is available, Architect must not begin
the Quick Fix; the work must remain advisory or be assigned through a
separately authorized execution path.

Authorization is limited to the named Issue. It does not extend to adjacent
defects, additional files, later Issues or future work.

### 9.3 Change control

Architect and Lead Developer must stop and request Founder approval before:

- Changing baseline or file allowlist.
- Expanding scope or acceptance criteria.
- Increasing risk classification or crossing a protected boundary.
- Modifying release/version metadata.
- Changing governance outside the approved work item.
- Marking a Draft PR ready or merging.

### 9.4 Lead Developer execution

Lead Developer remains the Primary Executor for product implementation,
including core business logic, Update Engine, Worker Runspace and security
mechanisms.

Lead Developer implements only Founder-approved work-item scope.
Architect specifies and independently reviews the result where appropriate.

### 9.5 Independent review for Architect-executed Quick Fixes

When Architect is the implementer, an independent reviewer is mandatory:

- Founder must designate or explicitly approve the named reviewer before
  implementation begins. The reviewer identity and designation must be
  recorded in the work-item brief or equivalent traceable authorization.
- The reviewer must not be the Architect implementing the change. The reviewer
  must be sufficiently independent to challenge scope compliance, design,
  changed files, acceptance criteria, tests and material failure paths.
- The reviewer must inspect the final proposed PR head SHA and its complete
  diff, not merely an earlier draft or the Architect's summary.
- The review must produce a traceable disposition (`APPROVE` or
  `REQUEST_CHANGES`) with findings and evidence where applicable.
- Any code or documentation changes after review that alter the reviewed diff
  require the reviewer to re-check the updated head before acceptance.
- The independent review must be complete before Founder work-item acceptance.
  A pending, unavailable or self-review is not sufficient for acceptance.
- Architect may perform self-checks and report test evidence, but must not
  represent those checks as independent review or substitute them for the
  designated reviewer.

### 9.6 Completion and merge

Implementation completion, software verification, field verification,
Founder acceptance and merge authorization are separate states.

Architect may report completion and recommend acceptance. Founder retains
final acceptance and merge authority where required.

For an Architect-executed Quick Fix, Founder acceptance is blocked until the
independent reviewer designated before implementation has completed review of
the final proposed change. Founder acceptance and merge authorization remain
separate decisions.

## 10. Consequences and risks

### Benefits

- Reduces duplicated/stale state.
- Improves traceability and auditability.
- Preserves Founder authority.
- Allows narrowly delegated Quick Fix execution without granting standing
  implementation authority to Architect.

### Trade-offs

- Depends on GitHub availability and permissions.
- Requires maintenance of the checker and its policy rules.
- Semantic review remains a human responsibility.
- Per-Issue delegation adds an explicit authorization step before Architect
  implementation.

### Risk register

| Risk | Consequence | Control |
|---|---|---|
| API unavailable or permission missing | State cannot be verified | Return `UNVERIFIED` |
| Mandatory CI fails | Work item does not satisfy mandatory policy | Return `CONFLICT` |
| Non-mandatory CI fails | A relevant warning exists | Preserve finding; no automatic policy conflict |
| Required baseline missing | Scope comparison is unreliable | Return `UNVERIFIED` |
| Pending semantic review | Policy may remain unresolved | Escalate to Architect/Founder as applicable |
| Concurrent edits | Handoff or NEXT may regress | Deterministic triggers and human review |
| False positive | Incorrect blocker | Evidence review; no automatic source mutation |
| Architect implements without delegation | Founder authority is bypassed | Advisory by default; verify explicit authorization |
| Delegation lacks allowlist | Unintended files may change | Do not begin until brief is complete |
| Delegation reused for another Issue | Scope creep | Bind authorization to one Issue |
| Architect implements and self-approves | Review independence is lost | Founder pre-designates an independent reviewer; no acceptance without completed review |
| Lead Developer expands scope | Unapproved risk enters the change | Stop and escalate |
| CI PASS mistaken for approval | Unauthorized action | Separate validation and authorization states |
| Governance sources diverge | Agents apply inconsistent authority | Reconcile rulebook, Skill and handoff through approved migration |

## 11. Alternatives considered

- **Manual snapshots:** not selected because they duplicate live state and become stale.
- **Fully automated handoff:** not selected because automation could alter Founder intent.
- **GitHub-only handoff:** not selected because durable decisions and transition intent
  still need concise documentation.
- **Hybrid Handoff v1:** selected as the proposed balance between live state,
  durable intent and read-only validation.

## 12. Rollout and governance migration

1. Founder reviews Draft 5 and decides `APPROVE`, `REQUEST_CHANGES` or `REJECT`.
2. Governance migration is prepared as a separate, explicitly scoped work item.
3. Migration reconciles root `CLAUDE.md`, Architect Skill and canonical handoff
   with the ADR and confirmed Founder decision.
4. Repository changes require their own Founder-approved baseline, allowlist,
   acceptance criteria and implementation authorization.
5. This ADR does not authorize checker implementation, enforcement,
   required status checks or product implementation.
6. After governance migration is accepted and merged, future Architect Quick Fixes
   still require separate per-Issue delegation.

### Rollback boundary

If the checker is unreliable, stop relying on its output for technical gates
and return to manual verification from authoritative sources. Preserve Founder
Decisions, NEXT and governance. Do not automatically roll back repository state
or change branch protection.

## 13. Acceptance criteria

### Architecture

- [ ] Authority matrix is defined by decision/data type.
- [ ] Root `CLAUDE.md` remains the sole operating rulebook.
- [ ] PASS does not grant implementation or merge authorization.
- [ ] `check_result`, `policy_status`, `severity` and raw result remain distinct.
- [ ] Mandatory policy scope is complete before aggregate PASS.
- [ ] Unknown is distinct from NOT_APPLICABLE.
- [ ] Evidence includes expected/observed result, SHA, source and timestamp.
- [ ] Semantic review separates checker, Architect and Founder responsibilities.
- [ ] Baseline/path intersection runs only when required inputs are verified.
- [ ] Handoff remains concise and does not become a second rulebook.
- [ ] Rollout, enforcement and governance migration require separate approval.

### Governance and authority

- [ ] Founder owns priority, scope, risk acceptance, work-item acceptance and merge.
- [ ] Architect is advisory by default.
- [ ] Architect Quick Fix execution requires explicit per-Issue delegation.
- [ ] Delegation binds Issue, objective, baseline, scope, allowlist, risk,
      acceptance criteria and validation.
- [ ] Missing or ambiguous delegation means `NOT_AUTHORIZED`.
- [ ] Delegation cannot be transferred to another Issue.
- [ ] Scope, allowlist and acceptance changes require Founder approval.
- [ ] Core logic, Update Engine, Worker Runspace and security implementation
      remain Lead Developer responsibilities.
- [ ] Self-review is not represented as independent review.
- [ ] Every Architect-executed Quick Fix has a named independent reviewer
      designated/approved by Founder before implementation begins.
- [ ] The designated reviewer inspects the final PR head; any later diff change
      is re-reviewed; review is complete before Founder acceptance.
- [ ] No independent reviewer means Architect Quick Fix execution cannot start.
- [ ] CI PASS, PR merge and Issue closure do not create authorization.
- [ ] Governance migration is separate from ADR approval.
- [ ] No repository or product implementation is authorized by this ADR.

### Future implementation tests — not authorized by this ADR

- [ ] Exact SHA matching and head drift.
- [ ] Mandatory CI fail/pending and non-mandatory CI fail.
- [ ] Missing evidence/API permission and unknown vs N/A.
- [ ] Empty mandatory set and mixed aggregate outcomes.
- [ ] Pending semantic review.
- [ ] Concurrent NEXT edits and scope/allowlist violations.
- [ ] No repository mutation by the read-only checker.

## 14. Decision request and status

**Proposed decision:** Adopt Hybrid Handoff v1 with explicit Founder authority,
an advisory-by-default Architect role and per-Issue delegated Quick Fix execution.

**Founder role-policy decision — traceability pending:**

The proposed default-advisory / per-Issue delegation model remains the design
proposal. The prior conversational confirmation is not treated as a verified
repository decision until a traceable Founder confirmation is linked or recorded
in an Issue, PR or comment. Architect remains advisory-only unless a specific
Quick Fix receives separate, explicit Founder authorization.

**Still pending:**

- Founder approval of the complete ADR Draft 5, including the mandatory
  pre-designated independent reviewer requirement for Architect Quick Fixes.
- Authorization for governance migration.
- Any implementation authorization for a specific Issue.

```yaml
adr_id: ADR-001
title: Hybrid Handoff v1
revision: Draft 5
decision_status: PROPOSED
review_state: FOUNDER_REQUEST_CHANGES_ADDRESSED_PENDING_REVIEW
founder_role_policy: PENDING_TRACEABLE_EVIDENCE
founder_adr_approval: PENDING
implementation_authorized: false
repository_changes_authorized: false
governance_migration_authorized: false
checker_implementation: false
enforcement_changes: false
issue_creation_authorized: false
pr_creation_authorized: false
merge_authorized: false
next_gate: Founder Review of Draft 5
```

## 15. Internal review record

**Review scope:** Draft 5 incorporates the Founder-requested clarification of
authority, responsibility, execution authorization and risk. This is a
document-level proposal review, not a repository implementation audit.

| Finding | Draft 5 treatment |
|---|---|
| Architect implementation authority was ambiguous | Advisory-by-default rule and explicit per-Issue delegation |
| Quick Fix approval could be interpreted as standing permission | Delegation bound to one Issue |
| Scope/allowlist could be expanded implicitly | Stop-and-escalate change control |
| Architect could review own implementation | Self-check separated from independent review; named independent reviewer designated before execution and required before acceptance |
| CI/Issue/PR state could be mistaken for authorization | Explicit no-implied-authority invariant |
| Governance sources could diverge | Separate governance migration work item |

**Review status:** `DRAFT_PREPARED_FOR_FOUNDER_REVIEW`.

**Next gate:** Founder `APPROVE / REQUEST_CHANGES / REJECT`.

Approval of this ADR does not itself authorize repository changes,
governance migration, checker implementation, enforcement or product work.