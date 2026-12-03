# DEPRECATED — Agent Governance v1.0 (historical record)

**Status:** HISTORICAL / SUPERSEDED on 03/12/2026 by FOUNDER-DECISION-PROCESS-RESET-01.

Do not use role allocations, token budgets, Audit Executor rules, Gemini recovery rules, LAN lesson mandates, Phase Gate statements or bootstrap steps in the body below as current instructions. They are preserved only as historical decision/evidence records and may conflict with current Founder decisions.

- **Sole current operating rules:** repository-root [`CLAUDE.md`](../CLAUDE.md).
- **Current work/NEXT:** [`TechMaster-Deploy-Handoff.md`](TechMaster-Deploy-Handoff.md).

No Audit Executor role exists under the current reset. Claude Code is Lead Developer + Primary Executor; ChatGPT is Software Architect for MEDIUM/HIGH work; Antigravity and Gemini are not assigned work.

---

## Historical content — not operational authority

# AI Agent Governance — v1.0

Founder approved 01/12/2026 — FOUNDER_CONFIRMED.

## FOUNDER-DECISION-CONTEXT-BUDGET-01
File allowlist, context isolation, evidence reuse only when baseline and scope remain valid, session reset per batch, incremental review of changes and affected dependencies. No broad scans or automatic next batch. Default planning budget 60K tokens/batch; 40K warning, 60K checkpoint, 80K stop. These are estimates, not enforced provider limits; TPM target 250K is not guaranteed. Record usage if observable; otherwise mark UNVERIFIED. Preserve full evidence outside chat context. Stop on baseline mismatch, blocker, scope expansion or budget exhaustion.

## FOUNDER-DECISION-AGENT-ALLOCATION-01
Claude Code: Lead Developer and Primary Executor (ACTIVE). ChatGPT: Software Architect and Independent Reviewer (ACTIVE). Antigravity: Backup Executor (STANDBY). Gemini CLI: SUSPENDED. Indicative workload allocation 70/25/5/0, not quota. No self-certification of implementation; existing architect scope and Founder merge approval remain mandatory.

## FOUNDER-DECISION-AUDIT-EXECUTOR-02

FOUNDER_CONFIRMED, 01/12/2026. Temporary allocation: ChatGPT Work = Audit Executor; ChatGPT remains Software Architect; Claude Code remains Lead Developer. Antigravity is STANDBY / unavailable until 08/12/2026 (Founder-reported); Gemini CLI remains SUSPENDED with no official batch. This decision supersedes the Antigravity backup/executor allocation only for the temporary Audit Executor assignment. Work may collect evidence, perform approved static review, build/remediate audit runner infrastructure within explicit Architect scope, and execute only after Runner Review Gate plus separate explicit execution authorization. Work cannot modify product logic, Update Engine, Worker Runspace or security mechanisms; cannot self-certify, change findings/matrix/gate, commit, push or merge. See [Audit Executor Governance v1.0.1](AUDIT-EXECUTOR-GOVERNANCE.md).

## FOUNDER-DECISION-AGENT-RECOVERY-01
Gemini CLI receives no official batch while suspended. Founder reports three FAILs and prior suspension; underlying reports and causes not independently verified. Recovery requires root-cause analysis of all three, lessons learned, prevention measures, three consecutive independent qualification PASS results, Architect review and explicit Founder approval. Quota reset does not restore eligibility.

## FOUNDER-DECISION-LAN-LESSONS-01

FOUNDER_CONFIRMED, 01/12/2026. Mọi Agent áp dụng [bài học](LESSONS_LEARNED.md), [quy tắc](PROCESS_RULES.md) và [checklist](PREVENTION_CHECKLIST.md) theo phạm vi batch. Đọc khi bootstrap, lưu hồ sơ và chuỗi Lesson ID → Rule ID → Checklist ID → Evidence theo phiên bản Git. Executor ghi kết quả recurrence check trước khi nộp. Architect kiểm tra độc lập theo head và ghi kết luận trong handoff. Repository là nguồn quản trị chính thức. Project Sources phục vụ bootstrap và tra cứu lịch sử.

## FOUNDER-DECISION-LAN-LESSONS-02

FOUNDER_CONFIRMED, 01/12/2026. Áp dụng LL-LAN-006, [PR-LAN-006](PROCESS_RULES.md#pr-lan-006) và [PC-LAN-006](PREVENTION_CHECKLIST.md#pc-lan-006) cho mọi workstream có kiểm kê dependency. Executor nộp Dependency Coverage Report; Architect kiểm độc lập. Không thay đổi quyền hạn, allowlist, phân công hoặc Phase Gate.

## FOUNDER-DECISION-LAN-LESSONS-03

FOUNDER_CONFIRMED, 01/12/2026. Áp dụng LL-LAN-007, [PR-LAN-007](PROCESS_RULES.md#pr-lan-007) và [PC-LAN-007](PREVENTION_CHECKLIST.md#pc-lan-007) cho mọi workstream có inventory dependency. Architect xác định ranh giới và quy tắc dừng trước khi giao batch; Executor kiểm chứng, lập Dependency Boundary Matrix và báo blocker; Architect review độc lập. Không thay đổi quyền hạn, phạm vi Founder đã duyệt, phân công hoặc Phase Gate.

## Current state
Read TechMaster-Deploy-Handoff.md for current gate, baseline, evidence and NEXT. Use TASK-DIRECTIVE-TEMPLATE.md for bounded tasks. Historical evidence is retrieved on demand, not loaded by default. Preserve lessons learned and recurrence checks under FOUNDER-DECISION-CONTINUOUS-IMPROVEMENT-01.
