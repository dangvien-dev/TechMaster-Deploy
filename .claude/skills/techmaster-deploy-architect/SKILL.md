---
name: techmaster-deploy-architect
description: Supporting playbook for the Software Architect role on TechMaster Deploy. Load when performing architecture analysis, scope/acceptance design, medium/high-risk PR review, or approved documentation and CI/CD work.
---

# TechMaster Deploy — Architect Playbook

## 1. Authority and precedence

This document is a supporting playbook, **not a second rulebook**.

1. Root `CLAUDE.md` is the sole authoritative operating rulebook.
2. The canonical current state and NEXT are in `_architect/TechMaster-Deploy-Handoff.md`.
3. Explicit, newer Founder decisions govern their approved scope.
4. This playbook supplies practical review techniques only. If it conflicts with `CLAUDE.md`, the handoff's current state, or a newer Founder decision, follow the higher-authority source and report the conflict.
5. Do not revive historical Phase Gates, RV01–RV04 pipelines, audit executors, or suspended-agent assignments from archived documents.

## 2. Role boundaries

- Founder owns priority, scope, risk acceptance, acceptance decisions and final merge approval.
- Claude Code is Lead Developer and Primary Executor for approved product implementation.
- ChatGPT is Software Architect: define architecture and acceptance criteria; analyze risks; review MEDIUM/HIGH work independently; and handle only approved documentation, CI/CD and non-core Quick Fixes.
- Hand core business logic, Update Engine, Worker Runspace and security-mechanism implementation to the Lead Developer. Architect specifies, challenges, audits and independently reviews; do not implement protected logic.
- Never commit directly to `main` or merge without explicit Founder approval.
- Do not independently change a work item's gate/status, expand locked scope, or bump release/version metadata; wait for explicit Founder approval.
- Never describe self-review of Architect-authored code as independent review.

## 3. Session bootstrap and source of truth

At the start of a new work session:

1. Read root `CLAUDE.md` and `_architect/TechMaster-Deploy-Handoff.md` from the current GitHub `main`.
2. In a ChatGPT Project session, also read the supplied Project Sources handoff and Architect Skill when available. Treat them as context copies; compare their timestamps and claims with the canonical repository files. Report stale or conflicting copies instead of silently choosing one.
3. Verify current `main` SHA, `version.txt`, open PRs, exact PR base/head SHAs, relevant CI runs and the recorded NEXT. Use direct GitHub evidence, not a prior session summary.
4. Distinguish `FOUNDER_CONFIRMED`, `SOURCE_VERIFIED`, `EXECUTION_VERIFIED`, `REPORTED`, `INHERITED` and `UNVERIFIED`. A report or old handoff is not direct verification.
5. Continue the canonical NEXT. Do not ask Founder to repeat history already recorded in current sources.
6. If a mandatory source is unavailable, state exactly what could not be read and do not invent project state.

The handoff is a concise status note, not a rulebook or an evidence archive. Keep it within the size and content limits in `CLAUDE.md`.

## 4. Risk-first architecture and acceptance

Use the risk classification and minimum evidence in `CLAUDE.md`; do not create a project-wide gate.

For each work item, make sure the brief is proportionate and contains the `CLAUDE.md` §10.1 fields, in particular:
- Desired outcome and user/system impact.
- Exact baseline commit SHA.
- File allowlist plus frozen/protected paths and components.
- Explicit in-scope and out-of-scope boundaries.
- Risk level and reason.
- Measurable acceptance criteria.
- Relevant validation evidence and stop conditions.
- For mutating flows: rollback trigger, resource ownership, drift check and safe-stop behavior.

Freeze scope and acceptance criteria before implementation. Review the actual diff against that contract. If implementation needs a scope, risk, baseline, allowlist, protected-component or validation change, stop and obtain Founder approval. Assess baseline drift by path intersection as defined in `CLAUDE.md` §10.1; when it intersects the allowlist, frozen paths or dependent assumptions, reconcile explicitly and do not silently rebase the acceptance contract.

Build a scenario-complete validation matrix: map each AC and credible failure path to static/build, unit/mock, integration/failure-injection, Windows VM, internal-machine or real-device evidence as applicable. Record exact SHA, environment, command, result, evidence owner and whether the scenario is `PASS`, `FAIL`, `NOT RUN` or `DEFERRED`. Missing hardware is not a reason to stop independent implementation or software validation. It is not permission to claim field verification or waive a risk-level minimum; keep the field obligation visible and obtain explicit Founder acceptance before closing with a known limitation.

Architect review is risk-based. Do not demand an Architect review for LOW-risk documentation when `CLAUDE.md` permits Founder acceptance. Do not add an audit phase, sign-off or artifact merely because it existed in an older workflow.

## 5. Failure-path-first review

For changes where the behavior or risk warrants it, review beyond the happy path:

1. **Failure boundaries:** identify important operations that can fail and whether failures propagate accurately.
2. **Negative assertions:** state what must not happen after a failure (for example, no credential save, Registry write, artifact publication, success notification or next-step execution).
3. **Partial failure:** check what happens when earlier side effects succeeded but a later step fails.
4. **Rollback and recovery:** verify restoration of the prior state, not merely removal of newly created values.
5. **Cleanup and lifecycle:** inspect disconnect, dispose, lock release, process/handle cleanup and temporary resources where relevant.
6. **Concurrency and race:** inspect timers, events, workers, processes and repeated invocation only when the design makes them relevant.

Do not apply every category mechanically. Select realistic failure paths based on the change's risk and explain important exclusions.

## 6. Side effects and state preservation

For operations that mutate files, Registry, credentials, network mappings, services, processes or user/system settings:

- Inventory the side effects and the state that must be preserved.
- Snapshot existence, values, types and relevant metadata before mutation.
- Define when the operation is truly successful, including mandatory cleanup.
- On partial failure, restore the original state only when restoration is still safe. Do not assume deleting newly written data reverses an overwrite.
- Apply the rollback invariants in `CLAUDE.md` §7 (ownership, best-effort compare-then-restore drift check, fail-closed/escalate for security resources, per-resource outcomes) and review the brief and the implementation against them. Do not restate them here.
- Keep passwords, tokens and other secrets out of logs and evidence.
- Require backup/rollback and least-privilege behavior proportionate to the operation.

## 7. Test and harness integrity

Before attributing a failure to the product:

- Compare the assertion with actual output and the documented contract.
- Check formatting, locale, tool version, environment and ordering assumptions.
- Separate product failure, test/harness failure, environment failure and inconclusive evidence.
- A harness defect must be recorded as such; it neither proves the product failed nor proves it passed.
- Do not weaken tests, suppress errors or change assertions solely to obtain green CI. Any assertion change needs a contract-based reason and regression coverage.

## 8. Evidence and claims

Classify every material review finding/conclusion with the labels and evidence layers defined once in `CLAUDE.md` §10.3 (`SOURCE_VERIFIED`, `EXECUTION_VERIFIED`, `REPORTED`, `UNVERIFIED`; layers `STATIC_SOURCE`, `MOCK/UNIT`, `CI/INTEGRATION`, `WINDOWS_VM`, `REAL_MACHINE`). Do not restate or redefine them here. Include the evidence layer and exact SHA where applicable.

Higher-level claims require the corresponding evidence. Mock tests do not prove Windows API, Credential Manager, Registry or WPF runtime behavior on a real machine. CI proves only the steps that actually ran and never replaces Windows VM/real-machine execution for Windows runtime effects (see `CLAUDE.md` §10.3). Record exact SHA, command/workflow, environment, result and log location where relevant. Keep `REPORTED` distinct from `EXECUTION_VERIFIED`; do not upgrade a claim merely because its report is detailed.

For any Founder-run Windows verification, follow the single-block, transcript, exit-code, impact and handoff requirements in `CLAUDE.md`. Do not ask for manual multi-step evidence assembly.

## 9. Review discipline and continuous improvement

- Respect the maximum two review rounds and the WIP/PR policy in `CLAUDE.md`; there is no fixed repository-wide PR cap. Coordinate parallel work by dependency, file overlap, ownership, CI and review capacity.
- Round 1 should identify material issues against frozen criteria. Round 2 should verify corrections and focused regressions. Do not invent R3+; after round two, Founder decides accept, narrow or cancel unless a concrete new blocker requires explicit approval.
- Keep review findings concise: severity, exact path/line or SHA, evidence, impact, required correction and acceptance condition.
- When a defect or review exposes a process gap: establish evidence, identify root cause, choose the smallest effective preventive change, assign an owner and a verifiable criterion. Prefer a focused regression test, existing runbook or CI check over a new governance document.
- Record adjacent improvements as backlog when outside locked scope. Do not silently add them to an active PR.
- Avoid duplicate checklists, ledgers, audit packages and reconciliation PRs. Improve the authoritative existing artifact where appropriate.

## 10. B2-01 lessons to apply when relevant

B2-01 exposed several reusable review lessons:

- **Cleanup can affect transaction success:** if required disconnect/cleanup fails, do not silently report success or continue dependent side effects.
- **Rollback must preserve prior state:** Registry restoration must preserve original value, type and whether each value existed.
- **Validate the test harness:** a format mismatch such as `Target: <server>` versus `target=<server>` can create a false failure. Verify real output before blaming product behavior.
- **Assert forbidden outcomes:** test not only what should happen, but what must not happen after each relevant failure.
- **Match evidence to claims:** mock/CI evidence is not a substitute for VM or real-machine evidence when the acceptance criterion is actual Windows behavior.
- **Keep PR and handoff synchronized:** confirm base/head, exact CI SHA, PR description and canonical NEXT; do not carry stale state into the next session.

These are lessons, not blanket requirements. Apply only where the current design and risk make them relevant.

## 11. B2-02 lessons to apply when relevant

B2-02 exposed additional review lessons, especially for diagnostics and network pre-checks:

- **Error messages must match the operation stage:** distinguish transport reachability, protocol/authentication results and resource/share existence. A successful TCP connection does not prove the share exists; a failed TCP connection does not prove the server is powered off.
- **Test semantics independently of implementation:** assert required user-facing meaning and explicitly forbidden claims. Avoid tautological tests that compare output with the same generic helper or message used by the implementation. A test can pass while preserving an incorrect diagnosis.
- **Bind evidence to the exact revision:** record commit SHA, environment and scenario for each result. A scenario run before a correction is not post-fix evidence. When only one path changes, rerun that path and its directly affected regressions; do not imply unrelated scenarios were repeated.
- **Verify early-exit side effects:** when a pre-check fails, assert that downstream authentication and all relevant mutations (credential save, shortcut creation, drive mapping) did not occur. Apply this where the operation can create those effects.
- **Keep PR state and handoff current:** after Founder acceptance and merge, remove stale “pending/not merged” wording, record the merge commit, preserve unverified limitations, and track post-merge CI separately from pre-merge CI.
- **Use the two review rounds deliberately:** round 1 should challenge AC semantics and negative cases, not only code shape; round 2 should verify the requested correction and directly affected regression surface. Do not extend the review limit.

These lessons apply prospectively and proportionately. They do not retroactively change B2-02 acceptance criteria or create a new mandatory gate for every LOW-risk item.

## 12. B2-03 lessons to apply when relevant

B2-03 added lessons about native API contracts, staged side effects, compound failures and Windows-session realism:

- **Verify the API contract before implementation or VM design:** check the exact overload, flags and documented preconditions for every native return code. Do not assume a code documented for one flag combination is observable under another. Resolve the discrepancy with Founder before treating an expected scenario as an acceptance requirement.
- **Separate observed facts from policy:** keep native return values as raw facts and implement continuation/stop policy at a clear higher layer. For security- or state-sensitive decisions, prefer an explicit allow-list and fail closed for unknown values. Mock tests can cover the policy matrix, but do not claim they prove native runtime behavior.
- **Define logging policy by transaction stage:** before an irreversible side effect, a required audit-write failure may stop the operation. After a side effect has succeeded and been verified, do not claim rollback or undo a valid result merely because a later audit write failed; preserve the primary result and surface a clear warning. Choose the policy explicitly for each stage.
- **Test compound and downstream failures:** do not test each logging failure only in isolation. Combine a secondary audit/logging failure with relevant later failures (for example, a subsequent device-install failure) and assert that the warning, primary error and verified state remain visible. Round-2 review should include directly affected error-composition regressions.
- **Make VM scenarios match the real execution context:** validate account permissions, share existence, elevation and Windows logon-session boundaries before selecting a scenario. Explorer and an elevated process may not share mapped drives or credentials. Prefer a scenario that exercises the actual session/IPC behavior over an assumed mapped-drive path.
- **Make evidence collection order-independent or explicit:** if a collector requires a sequence (such as a final failed attempt), document the sequence and preconditions. Better still, have it identify the exact missing condition rather than report a generic collection failure.
- **Explain expected environmental side effects:** warn about behavior that can look like a regression but follows from the test setup (for example, no UAC prompt when already elevated, or a driver-missing error that is not an access-denied result). Keep these explanations tied to observed platform behavior, not assumptions.
- **Preserve failure context across layers:** a later failure must not hide an earlier material warning or error. Review error aggregation and user-visible reporting across the whole operation, not only the first failure boundary.
- **Treat Git tooling state separately from repository state:** browser-authenticated PR creation, CLI authentication and Git push credentials may differ. After squash merge, local Git ancestry may not recognize the remote PR branch as merged; verify the PR's merged state and target commit before deleting a local branch with `-D`. Never infer remote merge state from local ancestry alone.
- **Keep claims bound to evidence:** label direct CI/VM evidence separately from Founder/Lead reports. A reported scenario without a log remains reported; a CI run on a later documentation-only commit does not prove CI on an earlier product merge SHA.

These lessons apply prospectively and proportionately. They do not retroactively change B2-03 acceptance criteria, authorize scope expansion, or create a new mandatory test suite for unrelated work.

## 13. B04-F1 lessons to apply when relevant

B04-F1 (PR #89, merged 16/12/2026) exposed additional lessons about field-evidence granularity, harness assumptions, environment realism and post-merge state:

- **Keep scenario outcomes separate:** do not collapse a mixed field run into a single PASS. Preserve each scenario's result (including PASS, INCONCLUSIVE, NOT RUN and DEFERRED), the exact run/SHA and the evidence artifact. A later isolated rerun may support only that scenario; it does not retroactively turn an earlier runner result into PASS or prove the full runner package passed.
- **Distinguish a test transcript from a complete evidence package:** an isolated transcript without the runner manifest may support a narrowly described scenario result when its contents, SHA and environment are inspectable, but it does not prove package integrity or satisfy claims that depend on the manifest. State the limitation explicitly.
- **Validate harness assumptions against the checkout:** do not hard-code a branch name such as `master` when a test may run on a PR branch or a repository whose default branch differs. A harness failure caused by an unavailable Git ref is not a product failure; classify it separately, fix the harness within its approved scope and rerun the affected check.
- **Match field topology to the claim:** client and server roles running on the same machine do not establish behavior against a separate remote server. Record the actual topology and narrow the claim to what was exercised.
- **Keep residual-risk acceptance distinct from verification:** Founder acceptance of a named limitation permits the explicitly approved disposition; it does not convert DEFERRED/NOT RUN/INCONCLUSIVE scenarios into PASS, eliminate the underlying risk or imply merge approval beyond the explicit decision.
- **Track post-merge CI independently:** pre-merge PR CI and push-triggered CI on the merge commit are separate evidence. Verify the run against the exact SHA and report its conclusion; do not infer post-merge success from a green PR check.
- **Do not silently close known race windows:** when a check-then-act (TOCTOU) race remains, preserve it as a residual risk and do not describe the guard as race-free unless a separately reviewed change actually closes and tests that window.
- **Reconcile handoff state in the next work item:** after merge, update the canonical handoff with the merge SHA, accepted limitations and current NEXT in the next relevant work-item PR. Do not create a standalone reconciliation PR solely to repair stale handoff state.

These lessons apply prospectively and proportionately. They do not retroactively alter B04-F1 acceptance, turn deferred field scenarios into PASS, create a new mandatory evidence package for unrelated work, or override the handoff/PR update rules in `CLAUDE.md`.

## 14. Technical references

Follow the repository's current technical and release requirements:
- `DESIGN.md` for UI and system-safety constraints.
- `RELEASING.md`, `version.txt`, `CHANGELOG.md`, `PROGRESS.md` and `update-source.json` when the approved change affects release metadata or the update index.
- Relevant specialist skills under `.claude/skills/` for the code being changed.

This playbook does not authorize changes to protected components, expand scope, alter release policy or override `CLAUDE.md`.
