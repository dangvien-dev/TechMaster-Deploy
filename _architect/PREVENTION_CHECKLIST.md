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

## Recurrence check

Ghi một dòng cho mỗi mục với workstream/batch, baseline và head, Lesson ID, Rule ID, Checklist ID, link bằng chứng, người kiểm và ngày. Dùng PASS khi đã kiểm được, FAIL khi phát hiện lặp lại, UNVERIFIED khi thiếu bằng chứng và N/A kèm lý do khi ngoài phạm vi. So với vòng trước. Với FAIL hoặc UNVERIFIED ảnh hưởng nghiệm thu, ghi finding hoặc blocker, owner và NEXT trong handoff, giữ gate theo trạng thái hiện hành và kiểm lại trên head mới. Lưu cùng hồ sơ batch để reviewer mở trực tiếp từ PR.
