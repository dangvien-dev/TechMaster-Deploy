# HISTORICAL / SUPERSEDED — Process Rules

**Status:** NOT CURRENT OPERATING RULES as of 03/12/2026. This file is retained for historical LAN-01 audit provenance only.

Do not apply PR-LAN-* requirements, recurrence-check mandates, AST coverage procedures, ledger or Boundary Matrix requirements to current work unless Founder explicitly requests them for that work. They do not override risk-based acceptance in repository-root [`CLAUDE.md`](../CLAUDE.md).

Current work/NEXT: [`TechMaster-Deploy-Handoff.md`](TechMaster-Deploy-Handoff.md).

---

## Historical rules — reference only

# Process Rules

Các quy tắc sau áp dụng cho mọi workstream theo [FOUNDER-DECISION-LAN-LESSONS-01](AGENT-GOVERNANCE.md#founder-decision-lan-lessons-01). Executor lập bằng chứng trước khi nộp. Architect kiểm tra độc lập trên đúng head trước khi nghiệm thu.

## PR-LAN-001

Lập inventory các dependency bị ảnh hưởng theo cạnh caller → callee. Ghi tên hàm, đường dẫn, dòng, blob SHA, commit baseline và batch/owner. Đối chiếu cả hàm dùng chung và điểm nạp runtime trong allowlist.

Thực hiện [PC-LAN-001](PREVENTION_CHECKLIST.md#pc-lan-001).

## PR-LAN-002

Lập Mutation Matrix theo từng thao tác. Ghi trigger, quyền và điểm nâng quyền, xác nhận, đích và dữ liệu thay đổi, backup, rollback, dữ liệu vào log và xử lý lỗi. Ghi rõ mục không áp dụng và căn cứ.

Thực hiện [PC-LAN-002](PREVENTION_CHECKLIST.md#pc-lan-002).

## PR-LAN-003

Gắn Founder Decision ID và nguồn phê duyệt với từng mục phạm vi. Phân biệt phạm vi Founder duyệt với allowlist kỹ thuật do Architect lập. Đánh dấu phần thiếu nguồn là UNVERIFIED và giữ gate tương ứng.

Thực hiện [PC-LAN-003](PREVENTION_CHECKLIST.md#pc-lan-003).

## PR-LAN-004

Tách test hiện có và loại test, test đã chạy ở đúng SHA/môi trường, và các khoảng trống. Ghi rõ hủy khi I/O treo, đóng cửa sổ khi job còn chạy, giải phóng worker hoặc lỗi máy thật khi liên quan.

Thực hiện [PC-LAN-004](PREVENTION_CHECKLIST.md#pc-lan-004).

## PR-LAN-005

Lưu báo cáo, inventory, ma trận, checkpoint và kết quả recurrence trong Git hoặc dẫn tới bằng chứng được quản lý phiên bản. Ghi workstream, batch, baseline, commit/head, PR và provenance. Duy trì lịch sử bằng cập nhật qua PR và ghi rõ tài liệu thay thế. Loại bỏ bí mật và dữ liệu khách hàng khỏi hồ sơ.

Thực hiện [PC-LAN-005](PREVENTION_CHECKLIST.md#pc-lan-005).

## PR-LAN-006

Theo FOUNDER-DECISION-LAN-LESSONS-02, mọi batch có kiểm kê dependency phải kiểm tra tính đầy đủ trong allowlist đã duyệt, không chỉ xác minh các cạnh đã liệt kê. Dùng AST hoặc công cụ phân tích tĩnh tương đương không thực thi production script; ghi phiên bản công cụ, lệnh, baseline, entry point và phạm vi. Trích xuất candidate từ định nghĩa hàm, lời gọi, import/dot-source và nhánh lỗi; đối chiếu inventory và phân loại INTERNAL, WINDOWS_CMDLET, NATIVE_API, DYNAMIC, EXTERNAL hoặc OUT_OF_SCOPE. Kiểm tra thủ công lời gọi động, reflection, native API và ranh giới; ghi lý do loại trừ hoặc chưa phân giải. Không tự mở rộng allowlist; báo blocker nếu dependency thiết yếu vượt phạm vi. Không tuyên bố AST chứng minh toàn bộ runtime call graph. Không nghiệm thu khi còn candidate chưa xem xét hoặc dependency thiết yếu chưa giải quyết. Thực hiện [PC-LAN-006](PREVENTION_CHECKLIST.md#pc-lan-006).

## PR-LAN-007

Theo FOUNDER-DECISION-LAN-LESSONS-03, trước khi giao batch kiểm kê dependency, Architect xác định entry point, phạm vi được Founder duyệt, allowlist kỹ thuật và quy tắc dừng. Executor kiểm chứng ranh giới từ source và báo blocker nếu phát hiện dependency thiết yếu chưa được duyệt; không tự mở rộng phạm vi. Phân loại ranh giới độc lập với category AST của PR-LAN-006:

- CORE_DEPENDENCY: truy vết đầy đủ các cạnh nghiệp vụ liên quan trong phạm vi, kể cả nhánh lỗi.
- BOOTSTRAP_DEPENDENCY: ghi điều kiện nạp, tài nguyên bắt buộc, failure propagation và điểm bàn giao; dừng trước logic nội bộ của feature lân cận.
- CONTRACT_DEPENDENCY: kiểm hợp đồng giao tiếp, dữ liệu đầu vào/đầu ra, điều kiện lỗi và điểm bàn giao; không tự mở rộng sang workstream khác.
- OUT_OF_SCOPE: ghi căn cứ loại trừ theo phạm vi đã duyệt; việc không có trong allowlist tự nó không phải căn cứ loại trừ.

Lưu Dependency Boundary Matrix có caller/site, đích, loại, lý do, điều kiện dừng, file/dòng/blob/baseline nếu có, batch/owner và provenance. Với tài nguyên tạo khi build hoặc runtime, ghi hợp đồng và nguồn bằng chứng thực tế; không giả định blob tồn tại. Không nghiệm thu closure khi còn dependency thiết yếu hoặc ranh giới chưa giải quyết. Architect chịu trách nhiệm quyết định ranh giới trong phạm vi được duyệt; nếu cần mở rộng phạm vi Founder thì xin phê duyệt trước. Thực hiện [PC-LAN-007](PREVENTION_CHECKLIST.md#pc-lan-007).

### Trình tự bắt buộc PR-LAN-006 / PR-LAN-007

1. Architect ghi quyết định ranh giới ban đầu theo PR-LAN-007, phạm vi Founder đã duyệt và allowlist kỹ thuật trước inventory.
2. Executor chạy coverage scan theo PR-LAN-006 và lập candidate ledger.
3. Mỗi dependency candidate được đối chiếu theo hai trường riêng: category kỹ thuật PR-LAN-006 và boundary type PR-LAN-007. Lưu ánh xạ từ ledger sang Dependency Boundary Matrix; bản ghi cấu trúc không phải dependency được đánh dấu N/A kèm lý do.
4. Đối chiếu bằng chứng và giải quyết chênh lệch trước independent review. OUT_OF_SCOPE kỹ thuật không suy ra OUT_OF_SCOPE kiến trúc (và ngược lại); thiếu trong allowlist không phải căn cứ loại trừ. Cần quyết định ranh giới của Architect dựa trên phạm vi Founder đã duyệt. Nếu phát hiện dependency thiết yếu hoặc xung đột giữa phạm vi Founder và allowlist, báo blocker, giữ gate, quay lại bước 1; chỉ mở rộng phạm vi Founder khi có phê duyệt rõ ràng. Không tự downgrade. Sau thay đổi ranh giới/allowlist phải chạy lại phần coverage bị ảnh hưởng.
5. Reviewer độc lập đối chiếu cả Coverage Report lẫn Boundary Matrix trên đúng baseline/head trước khi nghiệm thu.

Áp dụng yêu cầu file/dòng/blob SHA của PR-LAN-001 và PR-LAN-006 cho source có thể định danh tại baseline. Với đích build/runtime không có blob baseline, ghi source caller nếu có, hợp đồng và lý do blob N/A; xác minh bằng chứng build/runtime thực tế có định danh phiên bản, môi trường, run/artifact hoặc digest phù hợp. Thiếu bằng chứng thì đánh dấu UNVERIFIED cho claim liên quan, không tự PASS; việc có bằng chứng hợp đồng tĩnh không chứng minh hành vi runtime. Source có blob nhưng ngoài ranh giới vẫn ghi bằng chứng nguồn và lý do loại trừ, không đánh đồng với tài nguyên chưa sinh.

## Quản lý phiên bản và kiểm tra tái diễn

Repository là nguồn chính thức cho quy tắc và hồ sơ phiên bản. Project Sources dùng để bootstrap và tra cứu lịch sử. Đối chiếu theo SHA và workstream khi hai nguồn khác nhau. Ghi chênh lệch vào handoff và giữ HOLD nếu chênh lệch ảnh hưởng phạm vi, bằng chứng hoặc gate.

Sau mỗi vòng review, ghi bài học và nguyên nhân đã xác minh, cập nhật chuỗi Lesson → Rule → Checklist → Evidence qua PR và kiểm lại finding cũ trong phạm vi thay đổi. Giữ lại kết quả cũ theo SHA. Khi tái diễn, dẫn ID gốc, ghi điều kiện tái diễn, owner và NEXT, rồi bổ sung biện pháp phòng ngừa và yêu cầu kiểm tra lại.


## PR-AUDIT-001 — Temporary Audit Executor governance

Apply [FOUNDER-DECISION-AUDIT-EXECUTOR-02](AGENT-GOVERNANCE.md#founder-decision-audit-executor-02) and [Audit Executor Governance v1.0.1](AUDIT-EXECUTOR-GOVERNANCE.md). ChatGPT Work is the temporary Audit Executor; ChatGPT remains Architect and Claude Code remains Lead Developer. The executor may perform only the bounded evidence, static inspection, harness/runner-infrastructure and documentation work explicitly assigned by an Architect directive. Runner execution requires both review of the exact runner revision and separate explicit execution authorization. No role assignment implies permission to modify production logic, Update Engine, Worker Runspace or security mechanisms, change findings/Test Matrix/Phase Gate, self-certify, commit, push or merge. If source provenance, baseline, scope, isolation or authorization is uncertain, stop and report UNVERIFIED. Preserve original evidence and rejected artifacts. Apply [PC-AUDIT-001](PREVENTION_CHECKLIST.md#pc-audit-001).
