# AI Agent Governance — v1.0

Founder approved 01/12/2026 — FOUNDER_CONFIRMED.

## FOUNDER-DECISION-CONTEXT-BUDGET-01
File allowlist, context isolation, evidence reuse only when baseline and scope remain valid, session reset per batch, incremental review of changes and affected dependencies. No broad scans or automatic next batch. Default planning budget 60K tokens/batch; 40K warning, 60K checkpoint, 80K stop. These are estimates, not enforced provider limits; TPM target 250K is not guaranteed. Record usage if observable; otherwise mark UNVERIFIED. Preserve full evidence outside chat context. Stop on baseline mismatch, blocker, scope expansion or budget exhaustion.

## FOUNDER-DECISION-AGENT-ALLOCATION-01
Claude Code: Lead Developer and Primary Executor (ACTIVE). ChatGPT: Software Architect and Independent Reviewer (ACTIVE). Antigravity: Backup Executor (STANDBY). Gemini CLI: SUSPENDED. Indicative workload allocation 70/25/5/0, not quota. No self-certification of implementation; existing architect scope and Founder merge approval remain mandatory.

## FOUNDER-DECISION-AGENT-RECOVERY-01
Gemini CLI receives no official batch while suspended. Founder reports three FAILs and prior suspension; underlying reports and causes not independently verified. Recovery requires root-cause analysis of all three, lessons learned, prevention measures, three consecutive independent qualification PASS results, Architect review and explicit Founder approval. Quota reset does not restore eligibility.

## Transition gate
HOLD. Reconcile latest checkpoint, B01 evidence and suspension records before assigning remaining work to Claude. Main observed 01/12/2026: e6ec2a6f404e8ce321635f589d39b40704782dcc; version.txt 2.2.31.0. PR #12 merged at historical audit baseline 057b1ff264302adad25b31d7224727870318d85e; PR workflow 46349407151 success. Current main CI not verified. Comparison shows only GEMINI.md added; no production changes. Do not silently rebase audit or advance B02.
