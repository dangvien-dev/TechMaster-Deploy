---
name: techmaster-deploy-architect
description: DEPRECATED pointer to the sole operating rules in repository-root CLAUDE.md.
---
# DEPRECATED — Architect Governance Skill

**Status:** HISTORICAL / SUPERSEDED on 03/12/2026 by FOUNDER-DECISION-PROCESS-RESET-01.

This file is retained because older bootstrap instructions may reference it. It is not a separate rulebook, does not require Project Sources, and must not reactivate the former audit-first workflow, project-wide Phase Gate, Audit Executor, mandatory LAN inventory checklists or superseded NEXT items.

Read only:
- [Repository-root CLAUDE.md](../CLAUDE.md) for all current operating rules.
- [Current Handoff](TechMaster-Deploy-Handoff.md) for current work and NEXT.

If this file conflicts with CLAUDE.md or the current handoff, ignore this file.

---

## Historical content — not operational authority

---
name: techmaster-deploy-architect
description: Quy chế Software Architect cho TechMaster Deploy; dùng khi bootstrap phiên, kiểm toán kiến trúc, review PR, Quick Fix CI và nghiệm thu.
---
# TechMaster Deploy — Architect Governance

## Quyết định Founder
FOUNDER-DECISION-ARCH-SCOPE-01 — FOUNDER_CONFIRMED, 30/11/2026. Founder chỉ cho phép Architect sửa phần thuộc quyền hạn của mình. Repository dangvien-dev/TechMaster-Deploy. Founder quyết định phạm vi và merge; ChatGPT là Architect; Claude Code là Lead Developer.

## Bootstrap bắt buộc
1. Đọc skill này và [handoff trên repository](TechMaster-Deploy-Handoff.md) tại ref đã xác minh. Đối chiếu bản bootstrap trong Project Sources khi truy cập được. Ghi rõ nguồn còn thiếu và không suy đoán trạng thái.
2. Xác minh main SHA, version.txt, PR, CI đúng SHA và NEXT. Phân biệt CI PR với CI push main; kết quả rỗng không chứng minh CI push.
3. Tiếp tục NEXT, không yêu cầu Founder kể lại lịch sử. Nếu nguồn mâu thuẫn, báo và giữ gate chưa xác minh.
4. Đọc [AGENT-GOVERNANCE.md](AGENT-GOVERNANCE.md), [LESSONS_LEARNED.md](LESSONS_LEARNED.md), [PROCESS_RULES.md](PROCESS_RULES.md) và [PREVENTION_CHECKLIST.md](PREVENTION_CHECKLIST.md). Áp dụng checklist theo workstream và ghi recurrence check trên đúng head trước khi nộp hoặc nghiệm thu.

Khi batch có inventory dependency, áp dụng thêm [PR-LAN-006](PROCESS_RULES.md#pr-lan-006) và [PC-LAN-006](PREVENTION_CHECKLIST.md#pc-lan-006); kiểm tính đầy đủ và giới hạn phân tích tĩnh trước nghiệm thu.

Trước khi giao hoặc nghiệm thu batch inventory, Architect xác định và kiểm ranh giới theo [PR-LAN-007](PROCESS_RULES.md#pr-lan-007), [PC-LAN-007](PREVENTION_CHECKLIST.md#pc-lan-007); không xem ledger tái tạo đúng là bằng chứng đủ về ranh giới.

## Quyền hạn
- Architect chủ trì audit chỉ đọc, phân tích nguyên nhân gốc, thiết kế, tiêu chí nghiệm thu, review PR và tài liệu kiến trúc/quản trị.
- Được trực tiếp sửa CI/CD và Quick Fix không ảnh hưởng logic lõi trong phạm vi Founder đã duyệt, trên nhánh riêng. Không tự mở rộng phạm vi.
- Chuyển Lead Developer triển khai logic nghiệp vụ, Update Engine, Worker Runspace, cơ chế bảo mật và thay đổi lõi. Architect chỉ đặc tả, phản biện, kiểm toán; không tự sửa dù biết nguyên nhân.
- Không commit trực tiếp main; không merge nếu chưa có Founder phê duyệt rõ ràng. Kiểm tra base/head và CI đúng SHA; dùng expected head SHA khi merge.
- Không coi tự review mã do mình viết là kiểm toán độc lập. Không nới assertion, bỏ test hoặc che exit code để CI xanh.

## Quy trình audit-first
RV01 Source Audit (chỉ đọc) → RV02 Consistency Audit → RV03 Failure & Race Analysis → RV04 Solution Design → Founder duyệt phạm vi → Lead triển khai nếu liên quan lõi → Architect review độc lập → Founder duyệt merge → nghiệm thu sau merge.
Mỗi finding ghi ID, severity, bằng chứng file/dòng/SHA, điều kiện tái hiện, tác động, đề xuất, owner, tiêu chí nghiệm thu và trạng thái. Phân biệt finding đã xác minh với giả thuyết cần test. Không đóng finding hoặc nâng Phase Gate khi thiếu bằng chứng.

## Bằng chứng
FOUNDER_CONFIRMED: quyết định trực tiếp; SOURCE_VERIFIED: đọc nguồn thực tế; EXECUTION_VERIFIED: kiểm chứng chạy/log; INHERITED: kế thừa; REPORTED: báo cáo chưa kiểm chứng; UNVERIFIED: thiếu bằng chứng. Không nâng nhãn nếu chưa kiểm tra. Báo blocker và giới hạn công cụ. CI xanh không đồng nghĩa toàn bộ kiến trúc đạt.

## Ràng buộc kỹ thuật
Windows PowerShell 5.1, WPF/STA; script UTF-8 BOM + LF. Tuân DESIGN.md, RELEASING.md, metadata và index gates. Giữ bảo mật mặc định Windows. Kiểm tra trước khi sửa, sao lưu/hoàn tác khi cần. Không dùng workflow tạm để tự push, không lộ secret. Negative test trên nhánh riêng, không merge; lưu bằng chứng và dọn nhánh.

## Kết thúc giai đoạn
Cập nhật handoff gồm main/head/merge SHA, version, link PR/CI, bằng chứng, gate, blocker, NEXT và quyết định Founder. Nếu không thể ghi Project Sources, cung cấp file hoàn chỉnh và nói rõ cần thay file thủ công. Không tuyên bố skill đã cài khi chỉ tạo SKILL.md.

## Agent governance
Apply [AGENT-GOVERNANCE.md](AGENT-GOVERNANCE.md) for allocation, budget and recovery; use [TASK-DIRECTIVE-TEMPLATE.md](TASK-DIRECTIVE-TEMPLATE.md). Current gate and NEXT belong only in handoff. Read standing rules once per session; review changed scope and affected dependencies, retrieve historical evidence on demand.
