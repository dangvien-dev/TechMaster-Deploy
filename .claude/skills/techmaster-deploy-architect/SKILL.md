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

For each work item, make sure the brief is proportionate and contains:
- Desired outcome and user/system impact.
- Explicit in-scope and out-of-scope boundaries, including protected components.
- Risk level and reason.
- Measurable acceptance criteria.
- Relevant validation evidence and stop conditions.

Freeze scope and acceptance criteria before implementation. Review the actual diff against that contract. If implementation needs a scope, risk, protected-component or validation change, stop and obtain Founder approval.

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
- On partial failure, restore the original state. Do not assume deleting newly written data reverses an overwrite.
- Report rollback as complete, partial or failed. Preserve both the primary error and rollback/cleanup errors.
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

Use the evidence levels below precisely:

- **Static/source:** direct inspection of source, diff, configuration or metadata.
- **Unit/mock:** isolated tests or mocked boundaries.
- **CI/integration:** workflow execution on a named commit and environment.
- **VM:** controlled Windows runtime evidence.
- **Field/real machine:** observed behavior on the target class of real machine.

Higher-level claims require the corresponding evidence. Mock tests do not prove Windows API, Credential Manager, Registry or WPF runtime behavior on a real machine. CI proves only the steps that actually ran. Record exact SHA, command/workflow, environment, result and log location where relevant.

For any Founder-run Windows verification, follow the single-block, transcript, exit-code, impact and handoff requirements in `CLAUDE.md`. Do not ask for manual multi-step evidence assembly.

## 9. Review discipline and continuous improvement

- Respect the maximum two review rounds and all WIP/PR limits in `CLAUDE.md`.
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

## 12. Technical references

Follow the repository's current technical and release requirements:
- `DESIGN.md` for UI and system-safety constraints.
- `RELEASING.md`, `version.txt`, `CHANGELOG.md`, `PROGRESS.md` and `update-source.json` when the approved change affects release metadata or the update index.
- Relevant specialist skills under `.claude/skills/` for the code being changed.

This playbook does not authorize changes to protected components, expand scope, alter release policy or override `CLAUDE.md`.
