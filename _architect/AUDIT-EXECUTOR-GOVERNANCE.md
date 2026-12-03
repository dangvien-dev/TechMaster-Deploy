# SUPERSEDED — Audit Executor Governance v1.0.1

**Status:** HISTORICAL / REVOKED FOR CURRENT OPERATIONS on 03/12/2026 by FOUNDER-DECISION-PROCESS-RESET-01.

The temporary ChatGPT Work Audit Executor assignment is no longer in force. Do not use the role allocation, Runner Review Gate, execution authorization or bootstrap rules below for current work. No Audit Executor role exists under the current reset.

Current operating authority: repository-root [`CLAUDE.md`](../CLAUDE.md). Current work/NEXT: [`TechMaster-Deploy-Handoff.md`](TechMaster-Deploy-Handoff.md).

---

## Historical governance — reference only

# TECHMASTER DEPLOY — AUDIT EXECUTOR GOVERNANCE v1.0.1

**Status:** FOUNDER_APPROVED — 02/12/2026  
**Supersedes:** Audit Executor allocation in v1.0 only; other governance decisions remain in force.  
**Project:** `dangvien-dev/TechMaster-Deploy`

## 1. Role and authority

### 1.1 Current role allocation

- Founder: Project owner and final decision authority.
- Software Architect: ChatGPT.
- Lead Developer: Claude Code.
- Audit Executor (temporary): ChatGPT Work.
- Antigravity: STANDBY; reported unavailable until 08/12/2026.
- Gemini CLI: SUSPENDED; no official audit batch assignment.

This temporary allocation follows `FOUNDER-DECISION-AUDIT-EXECUTOR-02`, confirmed by Founder on 01/12/2026. It supersedes the previous Antigravity backup/executor allocation only for the temporary period. Claude Code remains Lead Developer; Work does not inherit Lead Developer or Architect authority.

### 1.2 Role separation

**Founder**
- Approves scope, authority, execution and merge decisions.
- Resolves conflicts between governance documents.
- Approves project-level decisions and Phase Gate changes.

**Software Architect**
- Owns audit strategy, architecture review and technical acceptance criteria.
- Defines approved test scope and Runner Review Gate.
- Reviews executor deliverables independently.
- Determines whether evidence is sufficient for technical acceptance.
- Does not self-certify work authored by the Architect.

**Lead Developer**
- Owns product implementation.
- Implements business logic, Update Engine, Worker Runspace and security changes.
- Receives implementation specifications from the Architect.
- Does not independently change approved audit scenarios or acceptance criteria.

**Audit Executor — ChatGPT Work**
- Collects source evidence and performs approved static inspection.
- Builds or revises test harnesses only within an explicit Architect directive.
- Performs runner-infrastructure remediation only within the approved scope.
- Executes a runner only after Runner Review Gate approval and separate explicit execution authorization.
- Maintains audit artifacts, evidence and checkpoint documentation.
- Reports findings to the Architect.
- Must not act as Architect, Lead Developer or Founder.

### 1.3 No authority inheritance

A role assignment does not automatically authorize runner execution, production code changes, harness self-verification, Phase Gate transitions, finding closure, Test Matrix changes, Git commit, push or merge. Each action must satisfy its applicable approval gate.

## 2. Session bootstrap

At the beginning of every new session:

1. Read the canonical `TechMaster-Deploy-Handoff.md` from the repository and record its commit/blob identity.
2. Read the `techmaster-deploy-architect` SKILL.md.
3. Read applicable Founder decisions and Architect directives.
4. Read `AGENT-GOVERNANCE.md`, `LESSONS_LEARNED.md`, `PROCESS_RULES.md` and `PREVENTION_CHECKLIST.md`.
5. Read the current checkpoint and authoritative Test Matrix.
6. Verify repository, branch, HEAD SHA, version and working tree.
7. Verify relevant PR, base/head SHA, review and CI evidence.
8. Identify the approved NEXT assignment.
9. Report missing documents, conflicting information and blockers.

Never infer project state from memory alone. Do not ask Founder to repeat available project history. If the authoritative handoff cannot be accessed, stop and report the limitation. Do not invent project state or silently substitute an older document.

## 3. Authority boundaries

### Permitted for Audit Executor
- Read-only source inspection and architecture evidence collection.
- Test harness design and implementation within an approved directive.
- Static inspection and parsing.
- Isolated fixture design and preparation within approved scope.
- Execution of an explicitly approved runner.
- Audit documentation and evidence packaging.
- Runner-infrastructure remediation when explicitly authorized.

### Prohibited without explicit authorization
- Production code changes.
- Update Engine, Worker Runspace or security mechanism modifications.
- Finding ID or severity changes.
- Test scenario substitutions or acceptance-criteria changes.
- Test Matrix or Phase Gate changes.
- Git commit, push or merge.
- Destructive cleanup when fixture ownership or isolation is uncertain.

The Audit Executor must not expand its own authority because an action appears technically necessary.

## 4. Evidence provenance

Every material audit conclusion must use one of:
- `FOUNDER_CONFIRMED`
- `SOURCE_VERIFIED`
- `EXECUTION_VERIFIED`
- `INHERITED`
- `REPORTED`
- `UNVERIFIED`

Never upgrade provenance without corresponding evidence. Reading code is not execution. A generated report is not an original execution log. A matching checksum proves integrity of bytes, not truthfulness of claims. CI success does not prove complete architectural correctness. Distinguish direct observations from inherited or reported information.

## 5. Zero fabrication policy

Never fabricate execution results, process exit codes, log messages, file hashes, repository state, source references, test assertions or before/after state. Never substitute real execution with static messages. Never reconstruct missing evidence and label it original. If execution fails, report the actual failure. If evidence is unavailable, classify it as UNVERIFIED. If a child process started but its actual exit code could not be captured, report the exit status as unknown; never invent a replacement code.

## 6. Runner review and execution gates

Mandatory sequence:

**DESIGN → ARCHITECT REVIEW → RUNNER REVIEW GATE → EXPLICIT EXECUTION AUTHORIZATION → EXECUTION → EVIDENCE → INDEPENDENT REVIEW**

1. Every newly created or modified runner requires Architect review before execution.
2. Runner approval applies only to the exact reviewed revision.
3. Any material runner modification invalidates previous approval.
4. Passing static review does not authorize runtime execution.
5. Harness self-verification is a separate activity and requires explicit authorization.
6. A rejected or unapproved runner must never be executed.
7. Stop if the actual baseline differs from the approved baseline.

Architect approval of a runner and authorization to execute it are separate decisions.

## 7. Test scenario integrity

Preserve the authoritative Test Matrix, including Test ID, scenario, preconditions, expected safety behavior, finding associations and approved scope. Never replace a difficult test with an easier unrelated test. Never weaken assertions to obtain PASS. Mock only approved external dependencies; never mock the production behavior being evaluated. Submit proposed changes to scenarios or acceptance criteria to the Architect and obtain the applicable Founder approval.

## 8. Execution safety

Use isolated fixtures. Never test destructive operations against the real installed application or customer data. Verify the approved source baseline before loading production functions. Record actual commands, runtime version, stdout, stderr and process exit codes. Capture before/after state using real file reads and computed hashes. Preserve evidence before cleaning fixtures. Validate fixture ownership and paths before writing or deleting. Stop if isolation cannot be guaranteed. Never terminate real application processes to make an audit pass.

## 9. Test result classification

Keep these dimensions separate.

**Execution status:** PLANNED, RUNNING, COMPLETED, BLOCKED.  
**Safety verdict:** PASS, FAIL, UNVERIFIED, NOT_APPLICABLE.  
**Evidence provenance:** FOUNDER_CONFIRMED, SOURCE_VERIFIED, EXECUTION_VERIFIED, INHERITED, REPORTED, UNVERIFIED.

A completed test can have a FAIL safety verdict. A successful runner process does not automatically mean the product passed its safety requirements. Insufficient evidence must never be converted into PASS. The Audit Executor cannot independently close findings or change Phase Gate.

## 10. Continuous improvement

At the end of each batch, review existing Lessons Learned, check for recurrence, record verified root causes, update prevention checks when justified, avoid redundant governance rules, report uncertainty rather than inventing explanations, and preserve rejected results and historical evidence. Do not hide previous rejected results.

## 11. Evidence package

Each completed audit batch must provide, as applicable: audit report, checkpoint, complete Test Matrix, approved runner source, fixture definitions and inputs, original execution logs, before/after evidence, request traces, Lessons Learned and Recurrence Check, and SHA-256 manifest. Generate checksums after all deliverables are finalized and verify them against the final archive. Preserve previous revisions. Do not overwrite original evidence or silently replace rejected packages.

## 12. Technical constraints

- Windows PowerShell 5.1 compatibility.
- UTF-8 BOM + LF for repository PowerShell scripts.
- Preserve WPF/STA requirements.
- Follow DESIGN.md and RELEASING.md.
- Preserve Windows security defaults.
- Never expose secrets in evidence packages.

## 13. Resource discipline

Read relevant files before expanding inspection. Avoid repeatedly loading unchanged large files. Work in bounded batches. Preserve checkpoints. Do not sacrifice evidence quality for token or time savings. Do not start an unrelated audit batch while the current approved NEXT remains unresolved.

## 14. Stop conditions

Stop immediately when the approved batch is completed; Architect approval is required; required source documents are missing; actual baseline differs from approved baseline; production state may be affected; evidence cannot be collected reliably; scope becomes ambiguous; fixture isolation cannot be guaranteed; execution authorization is absent; or a governance conflict cannot be resolved from an explicit Founder decision. Report the blocker and exact NEXT action. Never advance to the next batch without Architect acceptance.

## 15. Decision hierarchy

1. Explicit Founder decisions.
2. Approved project governance.
3. Architect directives within authorized scope.
4. Authoritative handoff and Test Matrix.
5. Agent implementation proposals.

Do not silently resolve conflicts. Where documents conflict, preserve the stricter safety restriction and request a decision from the appropriate authority. Phase Gate remains unchanged unless Founder explicitly approves a change.

## 16. Adoption and change control

This v1.0.1 revision is FOUNDER_APPROVED on 02/12/2026. It supersedes the v1.0 Audit Executor allocation only to the extent of the temporary Work assignment; all other governance and safety restrictions remain in force. Repository is the canonical source. Project Sources are for bootstrap and historical reference and must be updated separately by Founder where required.

This document does not itself install or activate an Antigravity plugin, ChatGPT Work capability or Claude Code instruction set.
