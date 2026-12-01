# LAN-01 / RV01-B00-R3 — Finding Resolution Matrix

Bằng chứng tại audit baseline `47e60088296aad8634c5867e7dbd0b516169dad6`. Reviewed PR #17 head `a450ac5c5a6aa8138452cd1bf643e09124c5ebcd`. Bản R3 là gói bằng chứng cục bộ chờ review độc lập.

| Finding | Kết quả xử lý R3 | Trạng thái và điều kiện nghiệm thu |
|---|---|---|
| B00-R01 · P2 | Thay cách kiểm theo danh sách đã kê bằng việc trích xuất độc lập từ blob nguồn. Ledger ghi 5.562 bản ghi AST và 44 vị trí native. Đã ghi hai chuỗi thiếu ở R2 và kiểm cạnh tương tự. | **OPEN**. Reviewer chạy lại generator ở đúng baseline, đối chiếu tập ứng viên, kiểm điểm lựa chọn callee và giới hạn dynamic/catch, kiểm CI của head chứa hồ sơ R3 rồi quyết định. [Inventory](Inventory.md) · [Coverage](Dependency-Coverage-Report.md) |
| B00-R02 · P2 | Kiểm hồi quy tĩnh RPC Enable/Undo, nhánh A4 và rollback HKCU. Thứ tự và phạm vi rollback khớp ma trận R2. | **CLOSED theo review R2**. Kiểm tra trên máy thật nằm ngoài kết quả này. [Mutation Matrix R2](https://github.com/dangvien-dev/TechMaster-Deploy/blob/a450ac5c5a6aa8138452cd1bf643e09124c5ebcd/_architect/LAN-01-RV01-B00-Mutation-Matrix.md#r2--thứ-tự-thay-đổi-theo-source) |
| B00-R03 · P2 | Phạm vi R3 dùng 52 blob inventory ghim ở head R2. Roadmap B01–B08 dẫn quyết định theo chuỗi evidence được chấp nhận ở R1. | **CLOSED theo review R1**. Bản gốc Project Sources vẫn UNVERIFIED. [B00.7](https://github.com/dangvien-dev/TechMaster-Deploy/blob/a450ac5c5a6aa8138452cd1bf643e09124c5ebcd/_architect/LAN-01-RV01-B00.md#b007--phạm-vi-đã-duyệt-của-b01b08) |
| B00-R04 · P3 | Đối chiếu workflow và fixture đã ghi. CI Windows của R2 giữ nguyên provenance. Phiên R3 chạy bộ phân tích nguồn trên Linux. | **CLOSED theo review R1**. Hủy I/O treo, race đóng cửa sổ, và Toshiba máy thật còn UNVERIFIED. [CI R2](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/46632457888) |

[Recurrence Check](Recurrence-Check.md) · [Checkpoint handoff](../TechMaster-Deploy-Handoff.md#lan-01--rv01-b00-r3--next)
