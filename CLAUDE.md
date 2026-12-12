# TechMaster Deploy — Operating Rules

**Authority:** This file at repository root is the single authoritative source of current operating rules for all AI agents and contributors. Updated 04/12/2026 under FOUNDER-DECISION-PROCESS-RESET-01 and Founder approval of Batch Execution Protocol v1.0. Revised 07/12/2026 in PR #60; this revision takes effect only after explicit Founder approval and authorized merge. If another governance, bootstrap, skill, Project Source or historical document conflicts with this file, follow this file and report the conflict; do not revive superseded instructions.

Current work state and NEXT are recorded only in [`_architect/TechMaster-Deploy-Handoff.md`](_architect/TechMaster-Deploy-Handoff.md). That handoff is a one-page status note, not a second rulebook. Read both files directly from GitHub at the current branch/main before starting work.

## 1. Authority and roles

- **Founder** owns priority, scope approval, risk acceptance, acceptance decisions and final merge approval. Explicit Founder approval is also required before changing a work item's gate/status, authorizing work beyond its locked scope, or making a product release/version change. Never infer these approvals from a request to review, draft or prepare a PR.
- **Claude Code** is Lead Developer and Primary Executor. It implements approved product changes, runs available tests and reports concrete blockers.
- **ChatGPT** is Software Architect. It defines architecture/specifications and acceptance criteria, audits/reviews medium- and high-risk work, and may directly handle approved documentation, CI/CD and non-core Quick Fixes.
- There is **no Audit Executor** role. Antigravity and Gemini are not assigned work under the current reset.
- Architect must hand core business logic, Update Engine, Worker Runspace and security-mechanism implementation to the Lead Developer. Architect reviews independently and does not expand approved scope.
- No direct commit to `main`; no merge without explicit Founder approval. Verify exact PR base/head and CI SHA before recommending acceptance or merge.

## 2. Risk-based completion path

Each work item has its own risk classification. There is no project-wide Phase Gate.

| Risk | Typical scope | Minimum completion evidence |
|---|---|---|
| **LOW** | UI text, presentation-only changes, documentation | Relevant CI passes. Founder may review and merge without Architect review. |
| **MEDIUM** | Read-only logic, diagnostics, non-mutating checks | One Architect review and test in a VM. |
| **HIGH** | Update Engine, Worker Runspace, Registry writes, Defender, disks or NTFS | Approved specification before implementation; at most two review rounds; VM snapshot and internal-machine validation. |

If a proposed change crosses its approved risk or scope boundary, stop and obtain Founder approval before proceeding. A green CI run does not grant scope or execution authorization.

## 3. Acceptance and review limits

- Freeze measurable acceptance criteria before implementation. Do not silently change them during review.
- Review against those criteria, regressions and the evidence required by the agreed risk level.
- Maximum **two review rounds per work item**. After round two, Founder decides: accept, narrow scope or cancel. No R3+.
- Lessons or rules discovered later apply prospectively; do not apply them retroactively to reject completed work.
- Never weaken assertions, remove tests, suppress errors, hide exit codes or change behavior outside approved scope merely to obtain a pass.

## 4. Evidence and Windows validation

- Use relevant CI plus the required VM/real-machine test and exported logs/results.
- CI proves only what that workflow actually runs. Documentation-only CI does not prove product runtime behavior.
- Do not require AST inventories, ledgers, mutation matrices, pinned blob hashes or large audit packages unless Founder requests them or a concrete risk makes them necessary.
- Reuse evidence only when its code, inputs, environment and test conditions still match the item under review.
- If the cloud environment lacks Windows PowerShell 5.1, WPF or another required tool, do not stop or mark UNVERIFIED solely for that reason. Give Founder an exact safe command with working directory, PowerShell type, elevation requirement, machine impact (read-only or mutating) and expected output. Inspect returned output before recording a result.
- If Founder cannot/declines to run it, or an explicit directive/authorization forbids execution, record the specific limitation. Never request destructive or out-of-scope commands.

## 5. Founder-run Windows verification commands

Whenever Claude Code or ChatGPT asks the Founder to run a verification command on a real Windows machine, the command must be a **single copy-paste-ready PowerShell block** and must do all of the following:

1. Resolve and validate the repository/work directory first. Check that the expected project files exist; if the path is unknown, discover the repository root safely or stop with a clear message. Never silently run from an arbitrary current directory.
2. Create the requested output directory automatically when it does not exist (for example, under a dedicated `_verification-output/<task-id>` folder). Do not assume the directory already exists.
3. Capture the complete command transcript and relevant stdout/stderr into a timestamped log file. Include the command, machine/PowerShell context, the repository commit SHA (`git rev-parse HEAD`) and working-tree state (clean/dirty), exit code and test result; do not swallow errors or overwrite prior evidence.
4. Prepare the returned evidence for one-step handoff: copy the log path and a concise result summary (including the commit SHA) to the Windows clipboard when available, and also print the exact output path and summary to the console. If clipboard access is unavailable, the log file and console output must still be complete.
5. State clearly whether the command is read-only or mutating, whether Administrator is required, the expected duration, and what files or system state it may change.

Use robust PowerShell 5.1-compatible syntax. Prefer `Start-Transcript` plus explicit native-command exit-code capture where applicable; ensure transcript/log finalization occurs in `finally`. For multi-step tests, preserve individual exit codes and report an overall nonzero exit code if any required step fails. Never request destructive or out-of-scope actions.

Do not ask the Founder to manually create folders, edit paths in multiple places, locate logs, or assemble separate outputs. The goal is one paste, one run, one ready-to-send evidence package.

**Founder Verification Runner — usage reference only (FOUNDER-TEST-01; does not change the rules above):** in Windows PowerShell 5.1, from a checkout that contains the runner, run against the clone under test:
`& <runner checkout>\tools\Founder-Test.ps1 -WorkItem <Id> -RepoRoot <clone under test> [-TargetSha <40-char SHA>] [-AllowMutating]`
It reads the data-only profile `tools/profiles/<Id>.psd1`, applies each step's `Admin`/`NonAdmin`/`Any` and `ReadOnly`/`Mutating` gates (a Mutating step also needs a typed `YES` just before it), records manual/hardware scenarios as `NOT RUN`/`DEFERRED`, and writes one `_verification-output\<Id>-<timestamp>\` package with transcript, environment, per-step logs, summary and `manifest.sha256`. With `-TargetSha` the clone is never checked out: steps run in a temporary worktree that is removed afterwards, and the clone's branch/HEAD/status are verified unchanged. Exit 0 PASS, 1 FAIL, 2 BLOCKED, 3 evidence integrity, 4 INCOMPLETE, 5 CLEANUP_FAILED. Check a package with `-VerifyManifest <dir>`; self-tests: `tools/Test-Founder-Test.ps1`.

## 6. Work management and handoff

- There is no fixed repository-wide cap on open PRs. Manage WIP by active workstream, dependency, ownership, CI capacity and review capacity. Parallel PRs are permitted when scopes are independent, baselines and allowlists are clear, and concurrent changes do not conflict. Treat two active implementation PRs as a planning target, not a hard stop; exceed it only with a named owner, rationale, dependency map and review plan. Do not create PRs merely to split review or bypass a blocker.
- Handoff maximum one page: current work, next work, decisions/blockers. No audit history, commit ledger or repeated evidence archive.
- Update the handoff in the relevant work PR. Do not create a separate reconciliation PR.
- Stop expanding governance documents. Prioritize product code, tests and real defects.
- Historical governance and audit records may be retained for provenance, but they are not current operating authority.

## 7. Technical invariants — product work

- **WPF design:** Follow `DESIGN.md` (button/input/CheckBox corner radius, single-line input height 40, aligned controls). `App/Test-DesignRules.ps1` enforces these rules; fix XAML rather than loosening tests.
- **System safety:** Follow the safety principles in `DESIGN.md`: security first, lowest risk, narrowest scope, backup/rollback before system changes. Never disable Windows Update/patching, enable Guest, disable Firewall/Defender/UAC, or force unsigned driver installation.
- **Mutating operations and rollback:** For operations that mutate files, Registry, credentials, network mappings, services, processes or user/system settings, inventory the side effects and snapshot existence, values, types and relevant metadata before mutation. On partial failure, restore the original state only when restoration is still safe; deleting newly written data does not reverse an overwrite. Track ownership of each resource the transaction creates or modifies: rollback may remove what this transaction created, but must not delete pre-existing resources or overwrite legitimate external changes made after the snapshot. Before restoring a value, compare the current state with the state this transaction last wrote. This compare-then-restore step is best-effort, not atomic; a race window remains. If drift is detected or ownership cannot be established, do not overwrite automatically: preserve the resource and report the conflict. For security-relevant resources (Firewall, Defender, permissions/ACL), fail closed or escalate according to that resource's policy instead of silently leaving a weaker state. Report rollback per resource as `RESTORED`, `REMOVED`, `SKIPPED_DRIFT` or `FAILED`, and keep the primary error separate from rollback/cleanup errors. Keep passwords, tokens and other secrets out of logs and evidence; when a credential must be compared, use a fingerprint/hash, never the value.
- **PowerShell compatibility and encoding:** Windows PowerShell 5.1; WPF on STA. `.ps1` files use UTF-8 with BOM and LF. `.cs` files used by Add-Type remain ASCII.
- **Update index:** After changing program files under `App/`, regenerate `update-source.json` with `App/Build-UpdateIndex.ps1`; validate with `App/Build-UpdateIndex.ps1 -Check`.
- **Release metadata:** For an explicitly approved product release, update `version.txt`, `CHANGELOG.md` and `PROGRESS.md` according to the release workflow. Do not bump `version.txt` or otherwise change release metadata without explicit Founder approval. Documentation-only governance changes do not require a product version bump.
- **Tests:** Run `App/Test-DesignRules.ps1` for XAML changes and the relevant test/CI workflow for the touched scope. Do not run destructive system changes on a development machine.

## 8. Specialist implementation references

Read only the reference relevant to the current role or code being changed:
- `.claude/skills/techmaster-deploy-architect/SKILL.md` when acting as Software Architect for architecture analysis, acceptance design, MEDIUM/HIGH review, or approved documentation/CI work. It is a supporting playbook only; this `CLAUDE.md` remains the sole operating rulebook.
- `.claude/skills/wpf-powershell-runner/SKILL.md` for Runspace, PowerShell execution or Update transactions.
- `.claude/skills/release-index-sync/SKILL.md` for update-source index, version, release metadata or related CI changes.

These references do not override the authority, risk, review or approval rules in this file.

## 9. Token-efficient execution

- Work from the approved task scope; inspect the smallest relevant file set and direct dependencies. Do not scan the whole repository without a concrete reason.
- Use progressive disclosure: read specialist skills, historical records, long logs and adjacent modules only when the task requires them.
- Reuse prior findings, test results and artifacts only when the relevant source revision, inputs and environment still match. Otherwise revalidate the affected part.
- Prefer targeted diffs, focused searches and filtered log excerpts over dumping full files, repository trees or complete logs into context. Keep full evidence in files/artifacts.
- Run the smallest relevant test set first; expand testing when changes, failures or risk justify it. Never skip required acceptance, safety, regression or real-machine validation to save tokens.
- Avoid duplicate exploration, repeated summaries and unnecessary subagents. Delegate only genuinely independent work whose parallel benefit exceeds its context and coordination cost.
- Keep progress notes compact and durable: objective, scope, files changed, checks/results, blockers and next action. Do not preserve exploratory dead ends unless they explain a decision.
- If context becomes unreliable or a task changes materially, checkpoint durable work and start a clean task context rather than carrying unrelated history forward.
- Token budgets are advisory, not correctness gates. Report usage only when the tool exposes reliable measurements; otherwise mark it unmeasured. Stop for scope, safety or approval blockers, never merely to meet an arbitrary token target.

## 10. Batch Execution Protocol v1.0

Apply this protocol to each approved batch work item. It is an execution checklist within the existing **risk-based completion path**, not a new project-wide Phase Gate and not a reason to add governance paperwork.

### 10.1 Work-item brief and scope lock

Before implementation, the work item must have a concise, reviewable brief containing:
- **Objective / outcome:** the user-visible or technical result required.
- **In scope / out of scope:** permitted behavior and boundaries; identify protected areas and dependencies.
- **Risk level:** LOW, MEDIUM or HIGH under Section 2, with the reason for that classification.
- **Baseline:** exact starting commit SHA for implementation and review. A moved `origin/main` is not by itself a stop condition: compare the paths changed between the baseline and `origin/main` with the file allowlist, frozen paths and the assumptions/acceptance criteria that depend on them. Stop and reconcile only when they intersect or the change invalidates the brief.
- **File allowlist:** paths permitted to change; list protected/frozen paths and components that must not change. Generated files (for example `update-source.json`, regenerated by `App/Build-UpdateIndex.ps1` after `App/` changes) are allowed only if the brief names them; if a named generated file also changed on `origin/main`, regenerate and re-check it with the script rather than hand-merging. If Section 7 requires a regeneration whose file is not named, the brief is incomplete: stop and request the allowlist change.
- **Rollback (mutating flows only):** rollback trigger, resource ownership, drift check and safe-stop/escalation behavior, applying the rollback invariants in Section 7.
- **Acceptance criteria:** measurable pass/fail conditions, including relevant failure and regression cases.
- **Validation plan:** a scenario-complete test matrix mapping every acceptance criterion and credible failure scenario to the appropriate layer (static/build, unit/mock, integration/failure-injection, Windows VM, internal machine or real device), required CI, evidence owner and stop conditions. Record the exact SHA, environment, command/workflow and result for each executed layer. Keep device-dependent scenarios visible even when hardware is unavailable.
- **Stop conditions:** blockers, unexpected state changes, security concerns, allowlist violations, baseline drift that intersects the allowlist/frozen paths or invalidates the brief, or any need to cross scope/risk boundaries.

Freeze scope and acceptance criteria before implementation. Do not start implementation on material ambiguity; ask Founder/Architect to resolve it first.

### 10.2 Implementation and change control

- Lead Developer implements only the approved scope and reports changed paths, rationale and evidence.
- If implementation reveals an out-of-scope defect or a useful adjacent improvement, record it as a separate backlog item. Do not silently include it in the current PR.
- If a necessary change would alter scope, acceptance criteria, risk classification, protected components, file allowlist, baseline assumptions or validation requirements, stop and request explicit Founder approval before proceeding.
- Do not independently change work-item gate/status, release version or acceptance state; record the proposed change and wait for the appropriate Founder decision.
- Keep each PR focused on one coherent outcome. Avoid unrelated refactors, opportunistic cleanup and speculative hardening.

### 10.3 Validation, review and acceptance

- Run the smallest relevant tests first, then the full validation required by the item's risk level. The validation plan must cover every agreed acceptance criterion and credible failure path. Use static/build, unit/mock, integration/failure-injection, Windows VM, internal-machine and real-device layers as applicable; state what each layer proves and does not prove.
- **Progressive verification:** report implementation completion, software verification and field verification as distinct evidence dimensions. `Implementation Complete` means the scoped change is implemented; `Software Verified` means the applicable automated/integration/VM checks passed; `Field Verified` means the relevant real-machine/device scenarios were executed. These labels do not independently waive the risk minimums or release gates in §2.
- **No environment-wait blocker:** unavailable hardware or a field scenario must not stop independent implementation, mock/CI/VM work, or unrelated work items. Continue work that does not depend on the blocked scenario and track the deferred scenario with its owner, reason, exact required environment and planned verification.
- **Deferred field evidence:** never mark an unrun scenario PASS or imply hardware coverage from a mock. A device-dependent acceptance criterion remains `NOT RUN` / `DEFERRED` until executed. Do not close or release the work item while required risk-level evidence is missing unless Founder explicitly accepts the named limitation and its residual risk; record that decision and the remaining verification obligation. Founder acceptance of a limitation is not a claim that the field test passed.
- Classify every material review conclusion using `SOURCE_VERIFIED`, `EXECUTION_VERIFIED`, `REPORTED` or `UNVERIFIED`. `SOURCE_VERIFIED` means direct inspection of the cited source/revision; `EXECUTION_VERIFIED` means direct observation of the named command/test on the stated environment and SHA, or, for Founder-run Windows evidence, inspection of a complete Section 5 transcript for that SHA marked as Founder-run; `REPORTED` means another actor/system reports the result but the Architect has not independently verified it; `UNVERIFIED` means evidence is absent, incomplete or insufficient. Add the evidence layer (`STATIC_SOURCE`, `MOCK/UNIT`, `CI/INTEGRATION`, `WINDOWS_VM` or `REAL_MACHINE`) where relevant; the layer says what was exercised and does not by itself set the classification. A report without a transcript or output sufficient to inspect stays `REPORTED` and is never upgraded because it is detailed.
- Report exact tested commit SHA, commands/workflows, results, environment and links/locations for logs. Distinguish CI evidence from VM and real-machine evidence; never imply a test ran when it did not. A green CI run or mock test proves only the behavior exercised by that CI/mock harness and never substitutes for Windows VM/real-machine validation when the AC concerns Windows runtime effects (system state, network, printers, drivers, Registry, Credential Manager, WPF runtime).
- Architect review is independent and risk-based as defined in Sections 1–3; do not impose an unnecessary Architect gate on LOW-risk work.
- The existing maximum of **two review rounds** applies. Round 2 is limited to verifying requested corrections and any directly affected regression surface. After round 2, stop and ask Founder to accept, narrow or cancel.
- Close the item only when its risk-appropriate evidence is complete, known limitations are explicit, Founder acceptance is recorded where required, and merge is separately authorized by Founder.

### 10.4 Completion note

At completion, provide a compact report: objective, scope delivered, files/PR and final SHA, checks and evidence, deviations/limitations, acceptance/merge state, and next authorized action. Do not create a separate scorecard or audit package by default. Track cycle time or rework only when it helps diagnose a concrete delivery problem.
