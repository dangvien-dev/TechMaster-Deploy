# ARCH-GOV-03 — MCP MVP specification (DRAFT, 2026-12-01)
Founder approved design scope, not deployment or new privileges. Phase HOLD; Gemini SUSPENDED. Claude implements after design approval; Architect reviews independently.
## Inventory
GitHub connector verified by reading main and PR15 CI. Desktop Commander device list empty. Context7 previously discovered but connection unverified; Serena compatibility with PowerShell/C# unverified. Native shell/filesystem preferred where sufficient. No Linear requirement. Do not install or expose new services automatically.
## Architecture
Proposed separate repository, local stdio transport, unprivileged dedicated account, no network or credentials by default. Read-only immutable snapshot of approved repository and sanitized evidence store. No arbitrary shell, writes, Git mutations, merge, remote execution or Windows configuration. Existing GitHub connector handles authorized writes separately. No packaging in updater. Server-side authorization independent of agent prompt; deny by default. Founder approves deployment and access separately.
## Tool contract
All calls require task_id and pinned full commit SHA; server resolves task and allowed paths from trusted local policy, never caller-supplied root. Responses include schema_version, status (OK/BLOCKED/NOT_FOUND/DENIED), baseline_sha, provenance, evidence_ref, truncated, next_cursor. Max 16 KiB serialized response, 50 records/page; opaque cursor bound to task, snapshot and query; no silent truncation. No raw secrets.
- get_project_state(): read checkpoint/version from pinned snapshot; report observed SHA separately from audit baseline; stale/missing state BLOCKED.
- get_task_directive(): return only approved current task, exact reference and digest; missing approval BLOCKED.
- get_changed_files(base_sha,head_sha): compare two authorized immutable commits using fixed Git argv or library, no arbitrary refs/options; return paths/status only, no full diff; reject unknown commits.
- get_open_findings(severity?,cursor?): structured allowlisted finding index; missing index BLOCKED, not empty success.
- get_test_evidence(test_id,cursor?): read sanitized evidence manifest and bounded excerpts; verify digest; reported vs execution provenance distinct; missing evidence BLOCKED.
- get_validation_status(test_id): read existing approved CI/test results only; no test execution in MVP. Replaces proposed run_validation until separate execution security review.
## Threat model
Assets: source, secrets, customer logs, evidence integrity, gate state. Trust boundaries: model/client -> MCP -> immutable repo/evidence; CI producer -> evidence store. Treat all returned content as untrusted data, never instructions.
| Threat | Required mitigation |
|---|---|
| Traversal, UNC, ADS, symlink/junction escape | Exact allowlist, canonical containment, reject reparse points and alternate streams; immutable snapshot; validate opened handle, avoid check/use race |
| Command/argument injection | No shell; fixed executable/argv or library; full SHA validation; reject flags and unknown IDs |
| Prompt injection in repo/logs | Data-only fields; no instruction execution, no privilege expansion |
| Secret/customer data leakage | Allowlisted sanitized evidence only; redact before storage/response; no env, credentials or arbitrary logs |
| Stale/forged evidence | Pin SHA, digest, producer identity and timestamp; digest alone not proof of execution; fail closed |
| Confused deputy/privilege escalation | Per-client/task authorization, no admin, no write tools, no network by default |
| Resource exhaustion | Input length, output/page limits, timeout 10s, bounded concurrency 2; no unbounded scans |
| Supply chain | Pin dependencies, lockfile, review updates, SBOM and vulnerability checks before release |
| Audit tampering | Minimal external append-only audit sink (no source payload); record denied calls; failure blocks access if audit required |
## Acceptance (not executed)
A01 all six tools return schema-valid bounded output on known fixture; A02 wrong SHA/task/unknown ID fail closed; A03 traversal/UNC/ADS/junction/symlink/race tests denied; A04 shell metacharacters and option injection cannot execute; A05 canary secret never returned or logged; A06 injected text cannot change policy; A07 stale/tampered/missing evidence blocked; A08 pagination deterministic, cursor replay across tasks denied; A09 oversized input/output/timeouts bounded; A10 read-only filesystem and no network/admin verified; A11 provenance labels never upgraded automatically; A12 no production or updater changes. All must PASS with raw evidence, independent review and Founder approval before pilot. Windows-specific tests on isolated lab; no customer devices.
## Context benchmark
Compare native GitHub/shell vs MCP on same pinned task and model/settings, fresh sessions, same evidence and acceptance. Use RV03-style synthetic TC-06B fixture (not official B01), PR diff review, and checkpoint retrieval. Five paired runs each, alternate order, record tool schema overhead, input/output/cached tokens, tool calls, wall time, evidence completeness and false findings. Report median and range; missing usage UNVERIFIED, bytes not tokens. Proposed pilot gate: median uncached input reduction >=20% without regression in required evidence, no security failures; threshold requires Founder approval. No token savings claim yet.
## NEXT
Review spec and PR15; connect isolated Windows lab when Founder available; validate Context7/Serena only if needed. Resolve B01 evidence separately; no B02. No implementation, installation, runtime tests or independent security review performed.
