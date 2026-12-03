# HISTORICAL / NON-BINDING — Lessons Learned

**Status:** Historical LAN-01 lessons retained for reference. As of 03/12/2026, they are not automatic requirements or retroactive rejection criteria.

Under FOUNDER-DECISION-PROCESS-RESET-01, new lessons/rules apply prospectively to later work only. Do not impose LL-LAN-* → PR-LAN-* → PC-LAN-* traceability or recurrence reports unless Founder explicitly requests them or a concrete risk justifies them.

Current operating rules: repository-root [`CLAUDE.md`](../CLAUDE.md). Current work/NEXT: [`TechMaster-Deploy-Handoff.md`](TechMaster-Deploy-Handoff.md).

---

## Historical lesson register — reference only

# Lessons Learned

Áp dụng FOUNDER-DECISION-LAN-LESSONS-01 (FOUNDER_CONFIRMED, 01/12/2026) trong quy trình Continuous Improvement hiện hành của toàn dự án. Nguồn gốc bài học là [review B00](https://github.com/dangvien-dev/TechMaster-Deploy/pull/17#pullrequestreview-6129646287) và [hồ sơ R1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/35d050988826380a5777ae359567c0fcad04b02d/_architect/LAN-01-RV01-B00-R1.md).

| Lesson ID | Nguồn | Bài học | Rule ID | Checklist ID | Bằng chứng kiểm tra cần lưu |
| --- | --- | --- | --- | --- | --- |
| LL-LAN-001 | B00-R01 | Inventory cấp tệp bỏ sót các cạnh gọi chung ở cấp hàm, gồm logging và loader/runtime. | [PR-LAN-001](PROCESS_RULES.md#pr-lan-001) | [PC-LAN-001](PREVENTION_CHECKLIST.md#pc-lan-001) | Inventory ghim commit, bảng caller → callee và kết quả đối chiếu từng cạnh. |
| LL-LAN-002 | B00-R02 | Gộp các action làm khuất khác biệt về thay đổi trạng thái, xác nhận và hoàn tác. | [PR-LAN-002](PROCESS_RULES.md#pr-lan-002) | [PC-LAN-002](PREVENTION_CHECKLIST.md#pc-lan-002) | Mutation Matrix ghim SHA, tham chiếu dòng theo action và kết quả kiểm tra từng nhánh. |
| LL-LAN-003 | B00-R03 | Bảng phân batch thiếu nguồn có thể đối chiếu cho từng phạm vi được duyệt. | [PR-LAN-003](PROCESS_RULES.md#pr-lan-003) | [PC-LAN-003](PREVENTION_CHECKLIST.md#pc-lan-003) | Bảng phạm vi → Decision ID → nguồn, kết quả đối chiếu và blocker nếu có. |
| LL-LAN-004 | B00-R04 | Mô tả Worker chưa tách test hiện có, test đã chạy và khoảng trống. | [PR-LAN-004](PROCESS_RULES.md#pr-lan-004) | [PC-LAN-004](PREVENTION_CHECKLIST.md#pc-lan-004) | Coverage matrix, đường dẫn source test, run/log theo SHA và danh sách gap. |
| LL-LAN-005 | B00 / handoff | Hồ sơ chỉ có ở máy cục bộ khiến reviewer không thể đối chiếu độc lập. | [PR-LAN-005](PROCESS_RULES.md#pr-lan-005) | [PC-LAN-005](PREVENTION_CHECKLIST.md#pc-lan-005) | URL ghim commit/PR, danh mục tài liệu, head và kết quả đọc lại trên remote. |
| LL-LAN-006 | [B00-R2 review](https://github.com/dangvien-dev/TechMaster-Deploy/pull/17#pullrequestreview-6130028993) | 52/52 blob đúng nhưng vẫn thiếu cạnh Init/catch và A4: tính chính xác không chứng minh tính đầy đủ. | [PR-LAN-006](PROCESS_RULES.md#pr-lan-006) | [PC-LAN-006](PREVENTION_CHECKLIST.md#pc-lan-006) | Dependency Coverage Report ghim baseline, danh sách candidate, đối chiếu và giới hạn. |
| LL-LAN-007 | [B00-R3 evidence](https://github.com/dangvien-dev/TechMaster-Deploy/tree/c92bb8ded28e9227f1e10647d6081240dc375f89/_architect/LAN-01-RV01-B00-R3) và quyết định Architect R4 | Công cụ phân tích tái tạo đúng ledger trong phạm vi cũ vẫn có thể bỏ sót dependency thiết yếu nếu ranh giới đầu vào chưa đầy đủ. | [PR-LAN-007](PROCESS_RULES.md#pr-lan-007) | [PC-LAN-007](PREVENTION_CHECKLIST.md#pc-lan-007) | Dependency Boundary Matrix ghim baseline, entry point, cạnh, lý do phân loại, điều kiện dừng và kết quả review. |

Mỗi bài học được tích hợp khi có đủ Lesson ID → Rule ID → Checklist ID → bằng chứng kiểm tra có thể mở lại. Review B00 và hồ sơ R1 là bằng chứng nguồn. Kết quả kiểm tra áp dụng cho từng batch được ghi riêng theo head, với provenance và trạng thái thực tế. Các finding B00 vẫn chờ Architect nghiệm thu tại PR #17.

Bản ghi trên repo bắt đầu với quyết định này. Hồ sơ lịch sử trong Project Sources cần được đối chiếu trước khi nhập bổ sung. Giữ ID, nguồn và lịch sử thay đổi của các bài học đã có.
