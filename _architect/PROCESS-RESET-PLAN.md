# Process Reset — Architect / Lead Developer / Founder

**Status:** DRAFT — pending Founder review and merge  
**Date:** 2026-12-03 (Asia/Ho_Chi_Minh)  
**Applies to:** all TechMaster-Deploy workstreams and batches  
**Authority:** subordinate to `FOUNDER-DECISION-ARCH-SCOPE-01`, current `AGENT-GOVERNANCE.md`, and the canonical handoff on `main`.

> This document proposes an operating procedure. It does not amend Founder decisions, agent allocation, product scope, technical gates, Phase Gate, or the current NEXT. It grants no implementation, runtime-execution, commit-to-main, or merge authority.

## 1. Purpose and measurable outcomes

The reset addresses recurring revision loops caused by incomplete acceptance criteria, scope drift, late discovery of negative cases, stale evidence, and parallel workstreams competing for attention.

A batch is considered operationally successful only when:
- its objective and boundaries were approved before execution;
- every requirement maps to evidence and an acceptance check;
- implementation is submitted against one immutable head;
- review findings distinguish defects against the approved contract from newly requested scope;
- the final disposition and NEXT are recorded without silently carrying unresolved work forward.

The goal is not to promise zero defects or one-pass delivery. The goal is to make each revision bounded, explainable, and non-recurring.

## 2. Roles and decision rights

| Role | Accountabilities | Must not |
|---|---|---|
| Founder | Product priority, approval of scope/authority changes, risk acceptance, and merge decision | Be treated as having approved unrequested scope merely by discussing it |
| Software Architect (ChatGPT) | Define architecture boundaries, write bounded directives, challenge assumptions, define acceptance, review exact head independently, record disposition | Implement core business logic, Update Engine, Worker Runspace or security changes; self-certify own implementation; merge without explicit Founder approval |
| Lead Developer (Claude Code) | Implement approved product/code changes, tests and evidence; report blockers and scope changes early | Change scope, acceptance, finding status, Phase Gate or NEXT unilaterally |
| Temporary Audit Executor (ChatGPT Work) | Only evidence/static review/runner-infrastructure tasks explicitly assigned under current Audit Executor Governance | Execute a runner without exact-revision Runner Review Gate and separate execution authorization; modify production logic; self-certify; commit, push or merge |

Existing Founder decisions and role governance take precedence if any wording here conflicts.

## 3. Work item lifecycle

### Gate 0 — Intake and classification

Architect records:
- Workstream ID and one batch objective.
- Why the work is needed and its priority relative to the canonical NEXT.
- Work type: audit, design, documentation/governance, CI/CD, Quick Fix, core implementation, or runtime validation.
- Required decision-maker and executor.
- Dependencies, current gate, and any prohibited actions.

**Exit:** one objective is clear; dependencies and authority are known. Otherwise return for clarification or mark BLOCKED.

### Gate 1 — Baseline and scope lock

Before assignment, Architect publishes a directive with:
- full baseline SHA and target branch;
- explicit read allowlist and write allowlist (use `NONE` for read-only);
- in-scope behavior, files, interfaces and dependencies;
- explicit out-of-scope items and stop boundaries;
- applicable Founder Decision ID and source;
- reusable evidence refs and conditions under which reuse remains valid;
- rollback/recovery expectations for implementation work.

No implicit scope is permitted. A file appearing in an allowlist does not itself authorize a product behavior change. A dependency discovered outside the approved scope is a blocker/change request, not permission to expand.

**Exit:** baseline resolves, scope maps to an approval source, and stop conditions are testable.

### Gate 2 — Design and acceptance contract (before implementation)

Architect and Lead agree on a traceability matrix:

| Requirement ID | Claim / expected behavior | Positive case | Negative / boundary case | Evidence required | Acceptance rule |
|---|---|---|---|---|---|

For each material requirement:
- state preconditions, inputs, outputs and state transitions;
- identify failure paths, cleanup, cancellation, retry, concurrency and recovery where relevant;
- define expected exit status and observable evidence;
- identify existing tests versus tests to add versus tests actually executed;
- specify platform/runtime matrix and known limitations;
- include regression cases for previously accepted behavior affected by the change.

Tests must challenge the design, not merely reproduce its implementation assumptions. Include at least one adversarial/negative case for each meaningful validation or fail-closed rule. Do not count a test as independent proof if its fixture/helper encodes the same unverified assumption as the implementation.

**Exit:** every requirement has a measurable acceptance rule and evidence plan; unresolved assumptions are explicit. Founder approval is required before implementation when the work changes product scope, core behavior, security, Update Engine, Worker Runspace, runtime execution authority, or any other matter reserved to Founder.

### Gate 3 — Execution in one bounded batch

Lead works only against the approved baseline and allowlist.

Required behavior:
- do not silently skip unknown, dynamic, unresolved or unsupported cases; classify them as BLOCKED/UNVERIFIED and report them;
- do not weaken assertions, delete tests, suppress errors, mask exit codes or change verdict logic to obtain a green result;
- do not expand into adjacent workstreams;
- preserve raw logs, test output, tool/runtime versions, timestamps, input identities and artifact hashes where applicable;
- record exact commands and environment for non-obvious checks;
- reuse prior evidence only if baseline, inputs, scope and execution conditions still match.

If the baseline changes, stop and request a re-baseline. If the work uncovers an out-of-scope dependency, security concern or acceptance gap, stop the affected portion and raise a Change Request.

### Gate 4 — Submission contract

Lead submits one review package containing:
1. Objective, directive ID and approved scope.
2. Baseline SHA, branch and exact final head SHA.
3. Changed-file list with each path classified as in-scope or exception.
4. Requirement-to-test-to-evidence traceability matrix.
5. Tests: command, environment, expected result, actual result, exit code and run URL/artifact.
6. Negative and regression results, including failures intentionally expected.
7. Recurrence check: Lesson ID → Rule ID → Checklist ID → evidence, or N/A with reason.
8. Known limitations, unresolved items, residual risks and requested decisions.
9. Explicit statement that no unapproved scope was changed.

A summary saying “all tests pass” is insufficient without exact-head evidence.

### Gate 5 — Independent Architect review

Architect reviews the exact submitted head and checks:
- base/head and changed paths;
- every acceptance criterion against its evidence;
- negative cases and regression coverage;
- failure paths and dependency boundaries;
- recurrence controls and whether prior findings reappeared;
- CI runs tied to the exact head (PR CI and post-merge push CI remain distinct);
- whether evidence supports the strength of each claim.

Architect records one disposition:
- **ACCEPT** — all in-scope acceptance criteria are met on the reviewed head.
- **ACCEPT WITH CAVEATS** — acceptance is supported, with explicitly bounded residuals that do not violate a required criterion or gate.
- **RETURN FOR REVISION** — an in-scope acceptance criterion fails or evidence is inadequate.
- **HOLD** — authority, provenance, baseline, dependency boundary, CI or another required precondition is unresolved.
- **REJECT** — the proposed approach/package is unsuitable or violates a required constraint.

A disposition applies only to the exact head reviewed. Any later commit requires impact analysis; material changes require re-review of affected criteria and dependencies. CI success alone is not architecture acceptance.

### Gate 6 — Revision control and Change Requests

Every review comment must be classified:

| Class | Meaning | Handling |
|---|---|---|
| A — Acceptance defect | Violates a frozen requirement or exposes a regression | Lead fixes within the existing scope; preserve finding ID and add regression evidence |
| B — Evidence gap | Claim may be correct but proof is missing or not tied to the exact head | Supply/re-run only the affected evidence |
| C — New requirement | New behavior, file, dependency, quality bar or acceptance rule not in the approved contract | Separate Change Request; do not silently add to the current batch |
| D — External blocker | Missing approval, unavailable environment/tool, provenance gap or dependency outside scope | STOP/HOLD; name owner and required decision |

A revision must cite the finding/requirement it resolves. It must not rewrite unrelated accepted material. Architect must not introduce new acceptance criteria retroactively. If new evidence reveals a genuine safety/security or architectural risk, record it as a blocker and seek Founder direction rather than hiding it to preserve scope.

No fixed number of revisions is promised. Instead, every revision is bounded to named findings, and repeated failure of the same criterion triggers root-cause analysis and a new prevention control before another attempt.

### Gate 7 — Founder decision and closeout

After Architect disposition, Founder decides whether to merge or otherwise proceed. Before merge, verify exact expected head, base, required CI, review disposition and explicit Founder approval.

After merge, record:
- PR number, merged head and merge commit;
- main SHA and product version;
- PR CI and post-merge push CI separately;
- changed paths and release impact;
- findings closed versus still open;
- Phase Gate and NEXT, unchanged unless the authorized decision explicitly changes them.

If the PR is not merged, retain its status and do not describe the proposal as effective governance.

## 4. Change Request format

A Change Request must state:
- CR ID and originating batch;
- reason and evidence for the new requirement;
- affected scope/files/dependencies and risk;
- impact on schedule, tests, evidence and other workstreams;
- whether the current batch must stop;
- proposed new baseline and acceptance delta;
- Founder decision required.

Approved changes create a new directive revision or a new batch. The prior directive and evidence remain immutable history.

## 5. Definition of Ready

A batch is not ready to start unless all applicable items are true:
- [ ] Objective and workstream are singular and prioritized.
- [ ] Founder approval/source is linked where required.
- [ ] Baseline SHA and branch are known.
- [ ] Read/write allowlists and exclusions are explicit.
- [ ] Dependencies and stop boundaries are recorded.
- [ ] Requirements have positive, negative/boundary and regression acceptance cases.
- [ ] Test environment, commands and evidence outputs are specified.
- [ ] Risks, rollback and stop conditions are stated.
- [ ] Owner and reviewer are distinct where independent review is required.

Any unmet mandatory item means **NOT READY**; do not start implementation.

## 6. Definition of Done

A batch is not done until:
- [ ] Final head is immutable and identified.
- [ ] Changed paths match the approved allowlist or have an approved CR.
- [ ] Every requirement is ACCEPTED, explicitly NOT APPLICABLE with reason, or remains OPEN/BLOCKED.
- [ ] Tests and evidence are tied to the exact head and environment.
- [ ] Negative and regression tests are accounted for.
- [ ] Recurrence check is recorded.
- [ ] Architect disposition is recorded on that exact head.
- [ ] Founder merge/proceed decision is recorded.
- [ ] Handoff states current baseline, gate, blockers and NEXT.

“Code complete”, “CI green”, “documents updated” and “PR mergeable” are not synonyms for Done.

## 7. Workstream and context isolation

- One active execution batch per Lead Developer unless Founder explicitly approves parallel batches with separate owners and baselines.
- Keep separate workstream IDs, directives, branches, evidence folders and handoff sections.
- Do not combine PRs merely because they share a finding or documentation theme.
- At session start, load current handoff and standing governance once; retrieve historical evidence only when needed.
- At each batch checkpoint, preserve a compact state: objective, baseline, head, gate, findings, evidence refs, decisions and NEXT.
- Apply the existing context budget and stop conditions in `AGENT-GOVERNANCE.md`; token estimates are not guaranteed provider limits.

## 8. Metrics for the reset

For each batch, record:
- first-review acceptance rate;
- number of revision rounds by finding class;
- repeated findings (same Lesson ID or root cause);
- scope-change requests and unapproved scope deviations (target: zero);
- evidence gaps discovered at review;
- elapsed time from directive approval to Architect disposition;
- percentage of tests with exact-head evidence.

Do not optimize for green CI count or document volume. Review these measures after three completed batches; do not claim improvement before there is a comparable baseline.

## 9. Initial rollout

1. Founder reviews this draft and decides whether to adopt it.
2. If adopted, Architect integrates the approved operational rules into `PROCESS_RULES.md`, `PREVENTION_CHECKLIST.md` and `TASK-DIRECTIVE-TEMPLATE.md` through a separate documentation PR.
3. Pilot on one bounded, non-production governance/documentation batch first.
4. Review the pilot evidence and revise the procedure through a new PR if needed.
5. Only then apply it to subsequent product implementation batches.

The rollout does not reorder the canonical technical NEXT or authorize work on PR #22, PR #33, ARCH-02, TC-06B, G-03 runtime, R5, or any other gated activity.

## 10. Explicit non-effects

This proposal does not:
- change agent allocation or temporary Audit Executor governance;
- amend `FOUNDER-DECISION-ARCH-SCOPE-01` or any other Founder decision;
- close findings, change severity, alter Test Matrices or move Phase Gate;
- authorize product/core/security changes, runner execution or deployment;
- authorize commit to `main`, merge, release or branch cleanup;
- replace the canonical handoff or existing Lessons/Rules/Checklists.

**NEXT:** Founder reviews this draft PR. Until adoption, existing canonical governance and the current handoff remain authoritative.
