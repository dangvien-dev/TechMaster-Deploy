# ARCH-02 / RV03-B01 — Evidence Classification Matrix

**Decision:** FOUNDER-DECISION-ARCH-02-PROVENANCE-01  
**Product audit baseline:** `057b1ff264302adad25b31d7224727870318d85e` / `2.2.31.0`  
**Documentation baseline:** main `96f38598a80b72789c562afcf7dec14515d26aad`  
**Status:** prospective replacement record, not an original R3 directive.

| Claim | Available evidence | Classification | Supports | Does not support / gap |
|---|---|---|---|---|
| Original R3 directive content | R3 provenance note SHA `45549a...`; Founder statement | FOUNDER_CONFIRMED + SOURCE_VERIFIED | Original cannot be recovered; note says verbatim text is not on disk | Does not reveal original wording, approval scope or omitted conditions. No reconstruction. |
| R3 existed as a prior revision | R4 directive labels R3 rejected; provenance note references R3 artifacts | INHERITED / REPORTED | Later artifacts refer to R3 history | Does not prove exact R3 content or full approval chain. |
| B01 scope is TC-06B only | General B01 directive, R4 directive and R4 12-test matrix | SOURCE_VERIFIED as surviving artifact content | Preserves TC-06B-only scenario in surviving records | Does not independently authenticate every historical approval event. |
| Baseline/version | R4 and remediation directives, matrix | SOURCE_VERIFIED as surviving artifact content | `057b1ff...` / `2.2.31.0` consistently pinned | Current main is newer; do not silently advance product audit baseline. |
| Four findings and severities | R4 directive and resolution matrix | SOURCE_VERIFIED as surviving artifact content | B01-R3-01/02/03 HIGH; B01-R3-04 MEDIUM | Does not close or prove remediation. |
| Remediation(5) package integrity | ZIP CRC and 20 manifest hash checks | EXECUTION_VERIFIED (integrity only) | Exact package bytes internally intact | Does not prove correctness, approval provenance or runtime safety. |
| PowerShell AST | Static report, Founder clarification, hashes match manifest | FOUNDER_CONFIRMED + SOURCE_VERIFIED | Parse-only PASS, 0 errors for 3 packaged scripts on Windows PowerShell 5.1.26100.4768 Desktop, same session | No runtime behavior; no harness component executed. |
| Runtime environment | Founder clarification | FOUNDER_CONFIRMED | AST and version output were from same PowerShell session; `cls` separated display | Not a harness runtime test. |
| Runner / Fixture Builder / Supervisor / HSV / TC-06B | Static report and checkpoint | SOURCE_VERIFIED as report content; runtime UNVERIFIED | Explicitly records NOT EXECUTED | Runtime behavior remains UNVERIFIED. |
| R4 disposition | Canonical GitHub handoff | SOURCE_VERIFIED | R4 REJECT; Phase Gate HOLD; R5 NOT AUTHORIZED; TC-06B UNVERIFIED | This process does not reverse rejection. |
| R4 RunnerReview identity | Two numbered ZIPs, identical SHA `bf67...` | EXECUTION_VERIFIED (byte identity) | One 17-entry package copy is available | Duplicate copies are not independent corroboration; original R3 review archive not supplied. |
| Supervisor stdout/stderr reopen | Remediation(5) checkpoint/report and source lines 125–126 | SOURCE_VERIFIED as disclosed residual | TOCTOU window is acknowledged | Does not establish runtime exploitability or safety. |
| B01-R3-01 diagnostic compatibility | Previous Architect review | REPORTED pending renewed exact source comparison | Potential mismatch between Runner's explicit consistency diagnostic and updater behavior | Not re-proven by inventory; keep finding open until exact source review. |
| LL-004 | R4 checkpoint/matrix | INHERITED | OPEN | Not closed by provenance process or AST. |
| RV01-01/02/03 and ARCH-08 | R4 records and canonical handoff | INHERITED | HIGH/HIGH/MEDIUM OPEN; ARCH-08 DEFERRED | No closure or new test result. |

## Evidence labels

- FOUNDER_CONFIRMED: direct Founder statement/decision.
- SOURCE_VERIFIED: source bytes/content directly inspected.
- EXECUTION_VERIFIED: operation actually performed in this session, limited to that operation (e.g. ZIP/hash integrity).
- INHERITED: retained from earlier checkpoint without repeating underlying activity.
- REPORTED: report claim not independently re-performed.
- UNVERIFIED: evidence insufficient.

## Gate interpretation

These records accept a documentary basis for preparing a new scope proposal only. They do not upgrade runtime claims, close findings, accept R4, approve the runner, or authorize execution.
