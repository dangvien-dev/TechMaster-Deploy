# HISTORICAL / SUPERSEDED — Prevention Checklist

**Status:** NOT CURRENT OPERATING CHECKLIST as of 03/12/2026. Retained only as historical audit evidence.

Do not treat PC-LAN-* or PC-AUDIT-* as mandatory gates for current work. Use the risk-based completion path in repository-root [`CLAUDE.md`](../CLAUDE.md). Any additional test/evidence requirement must be tied to a concrete risk or explicitly requested by Founder.

Current work/NEXT: [`TechMaster-Deploy-Handoff.md`](TechMaster-Deploy-Handoff.md).

---

## Historical checklist — reference only

# Prevention Checklist

Trước khi nộp và khi review độc lập, kiểm từng mục liên quan trên đúng baseline và head của batch.

## PC-LAN-001

Lần theo các cạnh gọi từ entry point và đối chiếu hàm, dòng, blob với cây Git tại baseline.

Bằng chứng cần lưu: Inventory ghim commit, bảng caller → callee và kết quả đối chiếu từng cạnh. Quy tắc [PR-LAN-001](PROCESS_RULES.md#pr-lan-001).

## PC-LAN-002

Đối chiếu từng action từ UI tới worker/core và từng điểm thay đổi trạng thái hoặc ghi log.

Bằng chứng cần lưu: Mutation Matrix ghim SHA, tham chiếu dòng theo action và kết quả kiểm tra từng nhánh. Quy tắc [PR-LAN-002](PROCESS_RULES.md#pr-lan-002).

## PC-LAN-003

So từng dòng phạm vi với nguồn quyết định và đánh dấu các chênh lệch hoặc mục chưa đối chiếu.

Bằng chứng cần lưu: Bảng phạm vi → Decision ID → nguồn, kết quả đối chiếu và blocker nếu có. Quy tắc [PR-LAN-003](PROCESS_RULES.md#pr-lan-003).

## PC-LAN-004

So assertion/fixture với claim, kiểm log của các ca đã chạy, ghi rõ các tình huống còn thiếu.

Bằng chứng cần lưu: Coverage matrix, đường dẫn source test, run/log theo SHA và danh sách gap. Quy tắc [PR-LAN-004](PROCESS_RULES.md#pr-lan-004).

## PC-LAN-005

Mở lại từng hồ sơ trên remote tại đúng commit, đối chiếu phạm vi, SHA/blob và quyền truy cập của reviewer.

Bằng chứng cần lưu: URL ghim commit/PR, danh mục tài liệu, head và kết quả đọc lại trên remote. Quy tắc [PR-LAN-005](PROCESS_RULES.md#pr-lan-005).

## PC-LAN-006

Kiểm baseline/allowlist, phiên bản và lệnh phân tích tĩnh; đối chiếu từng candidate với inventory; xác minh caller, callee, file, dòng, blob SHA và batch cho cạnh thuộc phạm vi. Kiểm riêng nhánh lỗi, dynamic invocation và ranh giới native; ghi căn cứ loại trừ, số candidate đã phân loại/chưa xem xét/chưa phân giải và giới hạn. PASS chỉ khi mọi candidate đã được xem xét, các cạnh bắt buộc có bằng chứng và không còn dependency thiết yếu chưa giải quyết. N/A phải có lý do; thiếu công cụ/bằng chứng là UNVERIFIED, không tự chuyển PASS.

Bằng chứng: Dependency Coverage Report và đầu ra phân tích có thể tái kiểm chứng. Quy tắc [PR-LAN-006](PROCESS_RULES.md#pr-lan-006).

## PC-LAN-007

Kiểm tra quyết định ranh giới của Architect trước khi chạy inventory; lần theo entry point, import, loader, tài nguyên bắt buộc, dispatch và hợp đồng dữ liệu. Đối chiếu từng ranh giới với phạm vi Founder, tách bốn loại kiến trúc khỏi category AST, kiểm lý do loại trừ và điều kiện dừng. Không suy diễn OUT_OF_SCOPE từ việc thiếu trong allowlist; kiểm tài nguyên build/runtime bằng chứng phù hợp. PASS chỉ khi các ranh giới liên quan đã được xem xét, có căn cứ và không còn dependency thiết yếu chưa giải quyết; thiếu bằng chứng là UNVERIFIED, ngoài phạm vi là N/A kèm lý do. Báo blocker cho Architect, giữ gate nếu ảnh hưởng nghiệm thu.

Kiểm sequence 007 quyết định ranh giới → 006 coverage scan → phân loại kép và Boundary Matrix → xử lý chênh lệch → independent review. Đối chiếu mỗi dependency candidate theo hai trường riêng và kiểm mapping; bản ghi không phải dependency có N/A kèm lý do. Kiểm các trường hợp OUT_OF_SCOPE kỹ thuật nhưng thuộc ranh giới kiến trúc, source có blob ngoài ranh giới, và đích build/runtime không có blob baseline. Kiểm căn cứ Founder/Architect, lý do blob N/A, định danh và bằng chứng build/runtime thực tế; thiếu bằng chứng là UNVERIFIED cho claim liên quan. Nếu scope/allowlist xung đột hoặc dependency thiết yếu chưa được quyết định, ghi blocker, giữ gate, quay lại quyết định ranh giới và tái chạy coverage bị ảnh hưởng sau phê duyệt phù hợp. Không suy diễn kết quả PASS giữa hai checklist.

Bằng chứng: Dependency Boundary Matrix ghim baseline, quyết định phạm vi, source reference, mapping ledger và kết quả đối chiếu độc lập. Quy tắc [PR-LAN-007](PROCESS_RULES.md#pr-lan-007).

## Recurrence check

Ghi một dòng cho mỗi mục với workstream/batch, baseline và head, Lesson ID, Rule ID, Checklist ID, link bằng chứng, người kiểm và ngày. Dùng PASS khi đã kiểm được, FAIL khi phát hiện lặp lại, UNVERIFIED khi thiếu bằng chứng và N/A kèm lý do khi ngoài phạm vi. So với vòng trước. Với FAIL hoặc UNVERIFIED ảnh hưởng nghiệm thu, ghi finding hoặc blocker, owner và NEXT trong handoff, giữ gate theo trạng thái hiện hành và kiểm lại trên head mới. Lưu cùng hồ sơ batch để reviewer mở trực tiếp từ PR.


## PC-AUDIT-001 — Audit Executor authority and runner gate

Before assigning or accepting an audit batch, verify the current Founder role decision and exact Architect directive. Confirm Work is acting only as temporary Audit Executor, Claude Code remains Lead Developer, and Architect retains independent review. Verify the approved file/action scope, baseline SHA, Test Matrix and stop conditions. Before any runner execution, verify Architect review applies to the exact runner revision and a separate explicit execution authorization exists. Verify original stdout/stderr, actual child exit status, timestamps and evidence persistence are captured without fabrication. Confirm fixture isolation and ownership before write/cleanup. Any missing authorization, baseline mismatch, uncertain ownership or evidence loss is a STOP / UNVERIFIED condition. Executor cannot self-certify, close findings or change Phase Gate.

Rule: [PR-AUDIT-001](PROCESS_RULES.md#pr-audit-001).
