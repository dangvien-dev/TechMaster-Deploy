# RV04 — Acceptance criteria

**Trạng thái: DRAFT, chờ Architect review.** Không tiêu chí nào dưới đây đóng G-03 một cách tự động. Chỉ Architect đóng G-03, sau review độc lập trên đúng head.

Spec: [RV04-REMEDIATION-SPEC](RV04-REMEDIATION-SPEC.md) · Test: [RV04-TEST-MATRIX](RV04-TEST-MATRIX.md).

## 1. Cổng trước triển khai (Gate 0)

| ID | Điều kiện | Ai |
|---|---|---|
| G0-1 | Architect phê duyệt spec, có thể kèm sửa đổi; chốt D-1…D-6 | Architect |
| G0-2 | Founder ban hành chỉ thị triển khai riêng, ghi rõ: tệp được sửa, hành động, test được chạy, có/không đổi version (D-5) | Founder |
| G0-3 | Harness RV04 chạy trên **baseline** tái hiện red: IF-02…IF-06 FAIL như G-03, FN-01…FN-05 FAIL A09/A11, IF-01 PASS. Nếu FN-* không FAIL trên baseline thì dừng: phân tích source L157 sai, báo Architect trước khi sửa | Lead chuẩn bị, Founder chạy trên Windows thật |

## 2. Tiêu chí nghiệm thu implementation

| ID | Tiêu chí | Bằng chứng bắt buộc | Nhãn tối thiểu |
|---|---|---|---|
| AC-01 | Chỉ `App/Defaults.UI.ps1` (và test/index/metadata được phép) thay đổi | `git diff --name-only <base>...<head>`; không có `Wpf.Runtime.ps1`, `Defaults.Core.ps1`, XAML, Update Engine | SOURCE_VERIFIED |
| AC-02 | Thay đổi gói gọn trong tick `New-DeployDefaultsWindow`, các hàm trợ giúp mới và phần khởi tạo state trong `Start-DeployDefaultsTask` | Diff hunk-by-hunk, review tĩnh | SOURCE_VERIFIED |
| AC-03 | Không có catch rỗng, `SilentlyContinue` hay `$null=` để bỏ ngoại lệ trong code mới (RQ-13) | `grep` + review | SOURCE_VERIFIED |
| AC-04 | IN-FLIGHT: IF-01…IF-06 **PASS 3/3** mỗi kịch bản | Gói evidence + `SHA256SUMS.txt` 100% tệp | EXECUTION_VERIFIED trên Windows thật |
| AC-05 | FINAL: FN-01…FN-06 **PASS 3/3**, đánh giá và báo cáo **tách riêng** khỏi AC-04 | như AC-04 | EXECUTION_VERIFIED |
| AC-06 | Lỗi thứ cấp: SC-01…SC-06 PASS 3/3 | như AC-04 | EXECUTION_VERIFIED |
| AC-07 | Không Dispatcher unhandled exception từ tick này ở mọi ca (A01) | events JSONL | EXECUTION_VERIFIED |
| AC-08 | Receive đúng 1 lần, Job không bị bỏ trước cleanup, Pipeline/Runspace dispose theo owner (A02–A05) | events JSONL | EXECUTION_VERIFIED |
| AC-09 | Timer không chạy vô hạn: `IsEnabled=False`, 0 tick trong 6 s sau hoàn tất (A06) | events JSONL | EXECUTION_VERIFIED |
| AC-10 | UI phục hồi ở cả success và failure; đóng được bằng nút `Đóng` và nút X (A07, A08) | events JSONL | EXECUTION_VERIFIED |
| AC-11 | Kết quả worker không bị thay bởi lỗi tiến độ (A09, A11) | events JSONL + so text/kind với Control | EXECUTION_VERIFIED |
| AC-12 | Lỗi được ghi nhận, hiện đúng 1 lần (A10, A15) | events JSONL | EXECUTION_VERIFIED |
| AC-13 | Hồi quy RG-01…RG-09 PASS | log test + CI run ID trên đúng head | EXECUTION_VERIFIED (workflow) cho RG-04…RG-08 |
| AC-14 | CI `Windows WPF validation` success trên head cuối, ghi run ID + SHA. CI xanh **không** thay thế AC-04…AC-12 | GitHub checks | SOURCE_VERIFIED |
| AC-15 | Production SHA-256 trước = sau mỗi run harness (A16); harness không sửa tệp production | events/environment | EXECUTION_VERIFIED |
| AC-16 | Ánh xạ call site: dòng baseline 150/157 → dòng mới, blob SHA cả hai bên; AST đếm đúng 2 lời gọi | evidence `site-map.txt` | SOURCE_VERIFIED |
| AC-17 | Tuân thủ chuẩn tệp: UTF-8 BOM, LF; `Build-UpdateIndex.ps1 -Check` PASS | CI | EXECUTION_VERIFIED (workflow) |
| AC-18 | Assertion của harness G-03 và RV04 **không** bị nới. Mọi thay đổi assertion phải có lý do và được Architect duyệt trước khi chạy | Diff harness so với bản được duyệt | SOURCE_VERIFIED |

## 3. Điều kiện FAIL (bất kỳ điều kiện nào → RETURN FOR REVISION)

- Bất kỳ `dispatcher-unhandled` nào từ tick Defaults.
- Receive = 0 hoặc > 1 lần trong bất kỳ run nào.
- Job còn giữ, hoặc Runspace khác `Closed`, sau cửa sổ quan sát.
- Timer còn tick sau hoàn tất, hoặc ngừng tick trước hoàn tất.
- `Status` hiện thông điệp lỗi tiêm thay cho kết quả worker ở ca FN-*.
- Thông báo tiến độ lặp > 1 lần trong một job.
- Có thay đổi ngoài phạm vi AC-01/AC-02.
- Gói evidence thiếu tệp so với manifest, hoặc manifest không phủ toàn bộ tệp.

## 4. Kết luận theo finding sau RV04 (đề xuất, Architect quyết định)

| Finding | Điều kiện đề xuất để Architect cân nhắc CLOSE | Nếu chưa đạt |
|---|---|---|
| G-03 (IN-FLIGHT, L150 baseline) | AC-01…AC-04, AC-07…AC-10, AC-12, AC-14…AC-18 PASS + Architect review độc lập trên đúng head | Giữ OPEN |
| L157 (FINAL) | AC-05, AC-11, AC-12 PASS + review độc lập. Ghi verdict **riêng**, không suy ra từ G-03 | Giữ UNVERIFIED/OPEN |
| Lỗi thứ cấp S-1/S-2 | AC-06 PASS | Ghi thành gap |
| Gap còn lại | G-04, nâng quyền, nguồn ngoại lệ tự nhiên, timer khác, O-1 (L155) | Giữ UNVERIFIED, không đóng theo |

Phase Gate giữ **HOLD** cho tới khi Founder quyết định khác. RV04 không mở B01 và không đổi NEXT ARCH-02.
