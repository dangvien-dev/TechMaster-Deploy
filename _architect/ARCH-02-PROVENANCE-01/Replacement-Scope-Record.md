# ARCH-02 / RV03-B01 — Replacement Scope Record

**Record ID:** `ARCH-02-PROVENANCE-01-SCOPE-R0`  
**Authority:** FOUNDER-DECISION-ARCH-02-PROVENANCE-01 (FOUNDER_CONFIRMED, 2026-12-03)  
**Prepared by:** Software Architect  
**Documentation baseline:** `96f38598a80b72789c562afcf7dec14515d26aad`  
**Product audit baseline:** `057b1ff264302adad25b31d7224727870318d85e` / `2.2.31.0`  
**Status:** DRAFT FOR FOUNDER RATIFICATION — NOT AN EXECUTION AUTHORIZATION

## 1. Purpose

The original verbatim approved R3 directive is unrecoverable. Founder approved a controlled alternative provenance process. This prospective record defines an evidence-bounded working scope from surviving artifacts. It is not a reconstruction, replacement copy, or retroactive authentication of the missing R3 directive.

## 2. Authority and constraints

1. Founder remains final authority for project scope, execution and merge.
2. ChatGPT remains Software Architect; Claude Code remains Lead Developer; ChatGPT Work is temporary Audit Executor under canonical governance.
3. Scope is limited to the surviving R4 directive/matrix evidence; no test scenario or acceptance criteria are broadened.
4. No production source, Update Engine, Worker Runspace or security mechanism changes are authorized.
5. No Runner, Fixture Builder, Supervisor, HSV or product test execution is authorized.
6. No R5 preparation, B02–B06 work, commit to main or merge is authorized.

## 3. Working scope supported by surviving artifacts

### 3.1 Baseline and scenario

- Audit baseline: `057b1ff264302adad25b31d7224727870318d85e`.
- Product version: `2.2.31.0`.
- Scenario: TC-06B only.
- Existing four approved mock boundaries and positive control are to be preserved as described by surviving R4 artifacts. Exact boundary implementation must be checked against the packaged source before any Runner Review Gate decision.
- Preserve the complete R4 12-test matrix unchanged. TC-13 through TC-23 remain planned B02–B06 cases.

### 3.2 Finding register — preserved, not closed

| Finding | Severity | Surviving R4 description | Status |
|---|---|---|---|
| B01-R3-01 | HIGH | False PASS prevention; explicit consistency rejection, unknown/insufficient evidence cannot PASS, complete positive control and installed-state comparison | OPEN |
| B01-R3-02 | HIGH | Fixture/evidence isolation; unique output, path/reparse validation, ownership and safe cleanup | OPEN |
| B01-R3-03 | HIGH | Original evidence capture; raw stdout/stderr, actual child exit status, timestamps, preflight and incremental evidence | OPEN |
| B01-R3-04 | MEDIUM | Immutable baseline binding; pin commit/version, verify loaded bytes/dependencies, distinguish mutex contention | OPEN |

Finding IDs and severities are retained from surviving R4 records. The missing R3 directive's complete original rationale is not reproduced.

### 3.3 Required evidence for future static review

- Exact archive SHA-256 and member/manifest integrity.
- Exact script hashes and parse evidence on target Windows PowerShell version.
- Source/line mapping for each finding against pinned baseline and exact remediation package.
- Mock boundary map; show production behavior under evaluation is not mocked.
- Fixture/evidence path and ownership design.
- Supervisor process-state and raw-stream capture design.
- Baseline object and loaded-byte binding.
- Residual risk register, including Supervisor stdout/stderr reopen TOCTOU at `Run-TC06B-Supervisor.ps1#L125-L126`.
- Complete unchanged 12-test matrix and HSV plan labelled NOT EXECUTED.

## 4. Unrecoverable / excluded evidence

- Original R3 directive body and exact approval metadata: UNRECOVERABLE / UNVERIFIED.
- Original R3 RunnerReview archive bytes: not supplied; UNVERIFIED.
- Any historical approval condition not independently present in surviving artifacts: excluded unless Founder separately confirms in writing.
- Runtime behavior of harness components and TC-06B: UNVERIFIED.

No later R4 text may be presented as proof of missing R3 wording.

## 5. Current static observations and unresolved items

- Remediation(5) archive integrity and 20/20 manifest hashes: PASS for byte integrity only.
- Three PowerShell AST parses: Founder-reported PASS, 0 errors, script hashes match manifest, Windows PowerShell 5.1.26100.4768 Desktop; parse-only.
- Runtime execution: NOT EXECUTED.
- Known residual: Supervisor stdout/stderr logs are created with `CreateNew` then reopened; TOCTOU window remains.
- Previous Architect review reported a possible mismatch between Runner's explicit consistency-diagnostic requirement and baseline updater behavior. This must be re-established by exact source comparison before a review conclusion.
- R4 remains REJECT until a new exact-revision review decision.

## 6. Review and ratification sequence

1. Architect completes source-level static review of Remediation(5) against this record and surviving R4 requirements.
2. Architect records each finding ACCEPT / RETURN / UNVERIFIED with exact file, line, SHA and rationale.
3. Required runner changes go to the authorized executor/Lead within role boundaries. Any modified runner requires new exact-revision review.
4. Architect issues a separate Runner Review Gate decision for an exact immutable runner revision.
5. Founder reviews and ratifies this replacement scope record and any proposed gate transition.
6. Even after ratification and Runner Review Gate approval, execution requires separate explicit Founder Execution Authorization naming exact revision, environment, allowed actions, evidence and stop conditions.

## 7. Current disposition

- Replacement scope: DRAFT; Founder ratification pending.
- R4: REJECT.
- Runner Review Gate: NOT APPROVED.
- Phase Gate: HOLD.
- TC-06B: UNVERIFIED / NOT EXECUTED.
- R5 preparation: NOT AUTHORIZED.
- B02–B06: HOLD.
- LL-004: OPEN.
- RV01-01 HIGH / OPEN; RV01-02 HIGH / OPEN; RV01-03 MEDIUM / OPEN.
- ARCH-08: DEFERRED.

## 8. Stop conditions

Stop if exact baseline cannot be checked out, package bytes differ, source references cannot be reconciled, mock boundaries cannot be proven, evidence persistence/fixture ownership is uncertain, runner changes after review, or an action touches production logic or exceeds this scope.
