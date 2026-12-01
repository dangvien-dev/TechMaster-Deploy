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

## Quản lý phiên bản và kiểm tra tái diễn

Repository là nguồn chính thức cho quy tắc và hồ sơ phiên bản. Project Sources dùng để bootstrap và tra cứu lịch sử. Đối chiếu theo SHA và workstream khi hai nguồn khác nhau. Ghi chênh lệch vào handoff và giữ HOLD nếu chênh lệch ảnh hưởng phạm vi, bằng chứng hoặc gate.

Sau mỗi vòng review, ghi bài học và nguyên nhân đã xác minh, cập nhật chuỗi Lesson → Rule → Checklist → Evidence qua PR và kiểm lại finding cũ trong phạm vi thay đổi. Giữ lại kết quả cũ theo SHA. Khi tái diễn, dẫn ID gốc, ghi điều kiện tái diễn, owner và NEXT, rồi bổ sung biện pháp phòng ngừa và yêu cầu kiểm tra lại.
