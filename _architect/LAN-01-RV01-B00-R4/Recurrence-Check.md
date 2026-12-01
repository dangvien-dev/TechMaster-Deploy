# LAN-01 / RV01-B00-R4 — Recurrence Check

Người rà nguồn/lập R4: Codex, 01/12/2026 (Asia/Saigon). Audit baseline `47e60088296aad8634c5867e7dbd0b516169dad6`, reviewed R3 head `c92bb8ded28e9227f1e10647d6081240dc375f89`. Kết quả ghi ở mức nguồn/thực thi đã kiểm; nghiệm thu độc lập thuộc reviewer sau khi có R4 head trên PR.

| Lesson | Rule / checklist | Bằng chứng R4 và kết quả |
|---|---|---|
| LL-LAN-001 | [PR-LAN-001](../PROCESS_RULES.md#pr-lan-001) / [PC-LAN-001](../PREVENTION_CHECKLIST.md#pc-lan-001) | SOURCE_VERIFIED: lần theo Defaults từ entry tới UI, worker, logger và native; kiểm Init/catch và A4 giữ trong ledger. Kiểm icon/loader và điểm tải gián tiếp bằng matrix. B00-R01 chờ đối chiếu độc lập. |
| LL-LAN-002 | [PR-LAN-002](../PROCESS_RULES.md#pr-lan-002) / [PC-LAN-002](../PREVENTION_CHECKLIST.md#pc-lan-002) | SOURCE_VERIFIED: đối chiếu riêng Printer/A4/default, Cleanup queue/device/Spooler, xác nhận, dữ liệu ghi log, quyền và rollback. RPC giữ kết quả nguồn R3. |
| LL-LAN-003 | [PR-LAN-003](../PROCESS_RULES.md#pr-lan-003) / [PC-LAN-003](../PREVENTION_CHECKLIST.md#pc-lan-003) | SOURCE_VERIFIED tại repo: ánh xạ B00.7 và quyết định R4 tới catalog, ghi nguyên nhân dừng truy vết ở Apps/ARCH-02. Project Sources gốc UNVERIFIED. |
| LL-LAN-004 | [PR-LAN-004](../PROCESS_RULES.md#pr-lan-004) / [PC-LAN-004](../PREVENTION_CHECKLIST.md#pc-lan-004) | SOURCE_VERIFIED: Windows workflow gọi Test-Defaults/Test-DefaultsWpf và Test-WpfRuntime. Fixture WPF kiểm mode, từ chối xác nhận, tiến độ và việc khóa UI. Linux R4 chỉ chạy analyzer và kiểm shape XML/JSON. Gap I/O, race đóng, Windows UAC và máy thật giữ UNVERIFIED. |
| LL-LAN-005 | [PR-LAN-005](../PROCESS_RULES.md#pr-lan-005) / [PC-LAN-005](../PREVENTION_CHECKLIST.md#pc-lan-005) | R3 SOURCE_VERIFIED qua fetch đúng SHA. Hồ sơ R4 định danh bằng commit chứa thư mục này; kiểm remote và CI sau khi cập nhật PR. |
| LL-LAN-006 | [PR-LAN-006](../PROCESS_RULES.md#pr-lan-006) / [PC-LAN-006](../PREVENTION_CHECKLIST.md#pc-lan-006) | EXECUTION_VERIFIED với 74 review lịch sử và ledger R4. SOURCE_VERIFIED với các cạnh bổ sung, báo riêng host/contract và giới hạn lexical. Completeness cuối cùng chờ reviewer độc lập. |

[Boundary Matrix](Dependency-Boundary-Matrix.md) · [Scope Inventory](Scope-Inventory.md) · [Coverage Report](Dependency-Coverage-Report.md) · [Resolution Matrix](Finding-Resolution-Matrix.md).

## LL-LAN-006 — Kiểm lại view dùng chung sau review R4

[LL-LAN-006](../LESSONS_LEARNED.md) → [PR-LAN-006](../PROCESS_RULES.md#pr-lan-006) → [PC-LAN-006](../PREVENTION_CHECKLIST.md#pc-lan-006).

- SOURCE_VERIFIED trên baseline: L110 tạo snapshot; L154–155 chuyển kết quả cuối đến view; L13–26 cập nhật Browser/Pdf dù mode Printer/Cleanup ẩn card ở L123–132; L176–180 xử lý lỗi và phục hồi controls. Site logic chọn app mặc định vẫn ngoài nghiệp vụ đã duyệt.
- EXECUTION_VERIFIED cho analyzer: so hai lần sinh bằng PowerShell 7.6.0, cả bốn ledger khớp. So với R4 đã review `7d96243f1d413b7591c427b3c8d76e3cd29e7747`, chín site đổi nhóm kiến trúc và ba cạnh dùng chung được ghi riêng. [Kết quả đối chiếu](Dependency-Coverage-Report.md).
- Kiểm chứng runtime về exception khi bind/render từng control vẫn UNVERIFIED. Architect kiểm độc lập trước khi quyết định nghiệm thu. B00-R01 OPEN, B01 chưa mở, Phase Gate HOLD. Merge cần Founder phê duyệt. ARCH-02 giữ NEXT riêng RV03-B01 / TC-06B.

## LL-LAN-007 — Đối chiếu sau đồng bộ governance

[LL-LAN-007](../LESSONS_LEARNED.md) → [PR-LAN-007](../PROCESS_RULES.md#pr-lan-007) → [PC-LAN-007](../PREVENTION_CHECKLIST.md#pc-lan-007), từ PR #19 tại main `445805ffda297167129a4fe9f930aabecca41324`.

| Bước checklist | Kết quả tại audit baseline `47e60088296aad8634c5867e7dbd0b516169dad6` |
|---|---|
| 007 quyết định trước inventory | SOURCE_VERIFIED trong hồ sơ: Founder duyệt phạm vi B00.7, Architect xác định ranh giới khi giao R4, gồm Printer/Cleanup, bootstrap và các contract. Apps và Update Engine dừng ở điểm giao. |
| 006 coverage scan | EXECUTION_VERIFIED bởi Executor thay thế: generator PowerShell 7.6.0 trên audit baseline, giữ scope 78 blob và ba contract build/host. Kết quả kiểm độc lập về tái tạo trước sync vẫn REPORTED theo checkpoint Architect. |
| Phân loại kép và mapping | 5.748 hàng AST có category kỹ thuật riêng. 5.130 site có boundary thuộc bốn nhóm; 618 mốc cấu trúc N/A có lý do. Mỗi hàng AST, 44 call site native và ba cạnh view có `matrix_section` trỏ vào [Boundary Matrix](Dependency-Boundary-Matrix.md#ánh-xạ-ledger-theo-pr-lan-007). |
| Xử lý chênh lệch | Rà lại toàn bộ 74 site loại trừ lịch sử, gồm ví dụ `Info.UI.ps1` → `Get-DeployVersion` có category OUT_OF_SCOPE và boundary CONTRACT. Chín site xử lý view ẩn giữ CORE. Source nằm ngoài phạm vi vẫn ghi blob/căn cứ; package manifest, EXE và PowerShell host có blob N/A kèm lý do và hợp đồng. Thiếu digest/log runtime phù hợp vẫn UNVERIFIED, không suy diễn từ build. |
| Independent review | Architect đã SOURCE_VERIFIED phần bổ sung view tại `e170d1d`. Head sau đồng bộ cần Architect rà lại diff, tái tạo ledger, đối chiếu Boundary Matrix, Coverage Report và Windows CI trước khi quyết định nghiệm thu. PC-LAN-007 chưa PASS ở mức closure. |

Phase Gate **HOLD**. B00-R01 **OPEN**, B00 chưa nghiệm thu, B01 chưa mở. Founder duyệt merge.

### Cleanup trước Receive — đối chiếu bổ sung LL-LAN-006 và LL-LAN-007

SOURCE_VERIFIED ở baseline `47e6008`: lời gọi tiến độ L150 đứng trước điều kiện hoàn tất và trước try/finally. Nếu lỗi thoát ra, tick chưa dừng timer, chưa xóa job, chưa Receive và chưa phục hồi controls. Lời gọi tiến độ L157 và render Browser/Pdf L155 ở trong try. Điểm giao Dispatcher thuộc bootstrap ở `TechMaster-Deploy.ps1:458–465`; handler báo lỗi và đánh dấu Handled nếu được WPF gọi. [Boundary Matrix](Dependency-Boundary-Matrix.md#printer-defaults) · [Cạnh nguồn](SharedViewEdges.tsv).

EXECUTION_VERIFIED cho generator PowerShell 7.6.0: bốn ledger khớp qua hai lần sinh; đối chiếu với `4694900` chỉ thay hai rationale và thêm một cạnh lỗi. Windows runtime, khả năng phục hồi qua tick sau và nghiệm thu độc lập của head mới vẫn UNVERIFIED. B00-R01 OPEN, B01 chưa mở, Phase Gate HOLD.
