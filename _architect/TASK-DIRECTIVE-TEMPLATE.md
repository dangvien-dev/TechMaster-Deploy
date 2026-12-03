# HISTORICAL / OPTIONAL — Task Directive Template

**Status:** NOT A REQUIRED GOVERNANCE TEMPLATE as of 03/12/2026.

Do not require this template, token budgets, recurrence checks or audit-specific fields for current tasks. Use the simplest task brief that states objective, approved scope, risk, frozen acceptance criteria, tests/evidence and stop conditions as appropriate to the work. Follow repository-root [`CLAUDE.md`](../CLAUDE.md).

Current work/NEXT: [`TechMaster-Deploy-Handoff.md`](TechMaster-Deploy-Handoff.md).

---

## Historical template — reference only

# Task directive — ARCH-GOV-02

Read AGENT-GOVERNANCE.md and applicable role rules in SKILL.md once per session. Use current checkpoint; retrieve historical evidence only when needed. Do not repeat standing rules in directives.

```text
TASK / OWNER:
MODE: AUDIT_ONLY | IMPLEMENT | VERIFY
BASELINE: full SHA; expected branch/worktree
OBJECTIVE:
ALLOWED_READ / ALLOWED_WRITE: explicit paths (NONE if read-only)
INPUT_EVIDENCE: exact refs, provenance, reuse conditions
EXECUTE: ordered actions and tests, environment
ACCEPTANCE: measurable positive/negative cases
OUTPUT: PASS/FAIL/BLOCKED; file/line/SHA; raw evidence refs;
        findings; lessons/recurrence check; checkpoint; usage if observable
STOP: completion, blocker, baseline/scope mismatch, budget limit
```

No automatic next batch. Request approval before expanding scope. For implementation, specify rollback and regression impact; for independent review, inspect changes and affected dependencies, not only diff. Keep evidence outside prompt; no fabricated test results. Target 200–500 words for ordinary directives; complex specifications may exceed this. Budget per governance, not a provider guarantee.

## Validation
Compare old and new directives with identical task inputs and tokenizer/provider usage if available. Record input/output tokens, cache status, completeness and recurrence checks. Word/byte counts are proxies only. No savings claim without measurement.
