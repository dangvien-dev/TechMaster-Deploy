# LAN-01 / RV01-B00-R4 — Finding Resolution Matrix

| Finding | Bằng chứng trên audit baseline | Trạng thái |
|---|---|---|
| B00-R01 · Printer UI, worker và lifecycle | Bổ sung Defaults UI/XAML, nối nút → handler → worker → core/logger → mutation, receive và dispose. Ghi ranh giới Apps và đường lỗi tiến độ Cleanup trước Receive qua điểm giao Dispatcher. Windows runtime UNVERIFIED. | **OPEN**, chờ review độc lập. |
| B00-R01 · Bootstrap | Ghim tệp cần nạp, tài nguyên và chuỗi nạp dùng chung. Ghi failure propagation và điều kiện bàn giao. | **OPEN**, chờ review độc lập. |
| B00-R01 · Contract và historical exclusions | Ghi manifest, launcher và Help; tái phân loại 74 điểm R3. Giữ giới hạn ARCH-02. | **OPEN**, chờ review độc lập. |
| B00-R02 | Đối chiếu A4/default/RPC với ma trận R2; hồ sơ R4 thêm action Cleanup và mô tả rollback theo nguồn. | **CLOSED** theo R2. |
| B00-R03 | Ánh xạ tới B00.7 và quyết định ranh giới R4. Project Sources gốc chưa xác minh. | **CLOSED** theo R1. |
| B00-R04 | Tách fixture hiện có, CI lịch sử, tái chạy AST và giới hạn hủy/race/máy thật. | **CLOSED** theo R1. |

[Boundary Matrix](Dependency-Boundary-Matrix.md) · [Ledger](Candidates.tsv) · [Coverage](Dependency-Coverage-Report.md) · [Recurrence Check](Recurrence-Check.md).

Phase Gate **HOLD**. B00 chờ nghiệm thu, B01 chưa mở.
