# RV04 — Acceptance criteria

**Trạng thái: DRAFT — Revision 01, chờ Architect review.**

- Không tiêu chí nào dưới đây tự động đóng G-03. Chỉ Architect đóng G-03, sau review độc lập trên đúng head.
- L157 không được ghi là runtime-confirmed cho tới khi có kết quả FN-* thực tế.
- CI xanh không thay thế bằng chứng runtime.

Spec: [RV04-REMEDIATION-SPEC](RV04-REMEDIATION-SPEC.md) · Test: [RV04-TEST-MATRIX](RV04-TEST-MATRIX.md).

## 1. Cổng trước triển khai (Gate 0) — chưa mở

| ID | Điều kiện | Ai |
|---|---|---|
| G0-1 | Architect phê duyệt spec, có thể kèm sửa đổi; D-4 được quyết định hoặc ghi rõ vẫn OPEN | Architect |
| G0-2 | Founder ban hành chỉ thị triển khai riêng, ghi rõ: tệp được sửa, hành động, test được chạy. Version không đổi nếu chưa có Founder approval (D-5) | Founder |
| G0-3 | Red run trên baseline. (a) Mọi test **RED-B** phải tái hiện hành vi lỗi như kỳ vọng. (b) Mọi test **GUARD** phải PASS. (c) Test RED-I chỉ được ghi nhận, không tính là tái hiện. Nếu (a) hoặc (b) không đạt: dừng, không sửa production, báo Architect kèm evidence | Lead chuẩn bị, Founder chạy trên Windows thật |

## 2. Tiêu chí nghiệm thu implementation

| ID | Tiêu chí | Bằng chứng bắt buộc | Nhãn tối thiểu |
|---|---|---|---|
| AC-01 | Chỉ `App/Defaults.UI.ps1` (và test/index được phép) thay đổi; không đổi `version.txt` khi chưa có Founder approval | `git diff --name-only <base>...<head>` | SOURCE_VERIFIED |
| AC-02 | Thay đổi gói gọn trong tick, tối đa 4 hàm trợ giúp private và phần khởi tạo state trong `Start-DeployDefaultsTask` | Diff hunk-by-hunk, review tĩnh | SOURCE_VERIFIED |
| AC-03 | Không có catch rỗng, `SilentlyContinue` hay `$null=` để bỏ ngoại lệ trong code mới; mọi catch mới ghi `ProgressFault`/`TickFaults` | `grep` + review | SOURCE_VERIFIED |
| AC-04 | IN-FLIGHT: IF-01…IF-06 PASS 3/3 | Gói evidence + `SHA256SUMS.txt` 100% tệp | EXECUTION_VERIFIED trên Windows thật |
| AC-05 | FINAL: FN-01…FN-06 PASS 3/3, báo cáo **tách riêng** khỏi AC-04 | như AC-04 | EXECUTION_VERIFIED |
| AC-06 | Receive/cleanup: RC-01…RC-06 PASS 3/3; `ReceiveOutcome` đúng bảng §2.4 của spec; không khẳng định cleanup khi chưa có quan sát | như AC-04 | EXECUTION_VERIFIED |
| AC-07 | Outer guard / Stop / reporter / thứ cấp: SC-01…SC-08 PASS 3/3; SC-06 chứng minh polling tiếp tục trước detach; SC-05a/b và SC-07 chứng minh không Receive lần hai sau detach | như AC-04 | EXECUTION_VERIFIED |
| AC-08 | Không Dispatcher unhandled exception từ tick ở mọi ca (A01) | events JSONL | EXECUTION_VERIFIED |
| AC-09 | Receive ≤ 1 lần; Job không bị bỏ trước khi giao cho Receive; không dispose ngoài `Receive-DeployWork` (A02, A05, A20) | events JSONL | EXECUTION_VERIFIED |
| AC-10 | Cleanup theo owner: worker thật → Pipeline disposed + Runspace `Closed` (A03, A04); proxy → số lần Dispose đúng bảng RC | events JSONL | EXECUTION_VERIFIED |
| AC-11 | Timer không chạy vô hạn (A06; SC-05b theo kỳ vọng riêng của RC-E) và không chết trước hoàn tất (A13) | events JSONL | EXECUTION_VERIFIED |
| AC-12 | UI phục hồi ở success, failure và `NotStarted`; đóng được bằng nút `Đóng` và nút X (A07, A08) | events JSONL | EXECUTION_VERIFIED |
| AC-13 | Kết quả worker không bị lỗi tiến độ thay thế (A09, A11) | events JSONL + so với Control | EXECUTION_VERIFIED |
| AC-14 | Lỗi được ghi nhận, thông báo đúng 1 lần (A10, A15) | events JSONL | EXECUTION_VERIFIED |
| AC-15 | Không tuyên bố cleanup sai (A17, A18, A19) | events JSONL + text notice | EXECUTION_VERIFIED |
| AC-16 | Hồi quy RG-01…RG-09 PASS | log + CI run ID trên đúng head | EXECUTION_VERIFIED (RG-04…RG-08 có thể qua workflow) |
| AC-17 | CI `Windows WPF validation` success trên head cuối, ghi run ID + SHA. **Không** thay thế AC-04…AC-15 | GitHub checks | SOURCE_VERIFIED |
| AC-18 | SHA-256 production trước = sau mỗi run harness (A16) | environment/events | EXECUTION_VERIFIED |
| AC-19 | Ánh xạ call site: dòng baseline 150/157 → dòng mới, blob SHA cả hai; AST đếm đúng 2 lời gọi | `site-map.txt` | SOURCE_VERIFIED |
| AC-20 | Chuẩn tệp: UTF-8 BOM, LF; `Build-UpdateIndex.ps1 -Check` PASS | CI | EXECUTION_VERIFIED (workflow) |
| AC-21 | Assertion của harness G-03 và RV04 **không** bị nới. Mọi thay đổi assertion so với bản được duyệt phải được Architect duyệt **trước** khi chạy | Diff harness | SOURCE_VERIFIED |
| AC-22 | Gate G0-3 đạt: RED-B tái hiện, GUARD PASS trên baseline, kèm evidence red | Gói evidence red | EXECUTION_VERIFIED |

## 3. Điều kiện FAIL (bất kỳ điều kiện nào → RETURN FOR REVISION)

- Bất kỳ `dispatcher-unhandled` nào từ tick Defaults.
- Receive > 1 lần trong bất kỳ run nào. Receive = 0 ở ca không phải SC-07.
- Có lần gọi `Dispose` từ ngoài `Receive-DeployWork`.
- Job còn giữ, hoặc Runspace khác `Closed` ở ca worker thật không có tiêm Dispose, sau cửa sổ quan sát.
- Timer còn tick sau hoàn tất (trừ SC-05b theo kỳ vọng riêng), hoặc ngừng tick trước hoàn tất.
- `Status` hiện thông điệp lỗi tiêm thay cho kết quả worker ở ca FN-*.
- Thông báo tiến độ lặp > 1 lần trong một job.
- Notice hoặc state khẳng định đã dọn dẹp ở RC-B/C/D/NotStarted.
- Có thay đổi ngoài phạm vi AC-01/AC-02.
- Gói evidence thiếu tệp so với manifest, hoặc manifest không phủ toàn bộ tệp.
- Dùng CI xanh làm bằng chứng cho AC-04…AC-15.

## 4. Kết luận theo finding sau RV04 (đề xuất, Architect quyết định)

| Finding | Điều kiện đề xuất để Architect cân nhắc CLOSE | Nếu chưa đạt |
|---|---|---|
| G-03 (IN-FLIGHT, L150 baseline) | AC-01…AC-04, AC-07…AC-12, AC-14, AC-17…AC-22 PASS + Architect review độc lập trên đúng head | Giữ OPEN |
| L157 (FINAL) | AC-05, AC-13, AC-14 PASS + review độc lập. Verdict **riêng**, không suy ra từ G-03 | Giữ UNVERIFIED/OPEN |
| Receive/cleanup honesty (R1) | AC-06, AC-15 PASS | Ghi gap |
| Lỗi thứ cấp S-1…S-5 | AC-07 PASS | Ghi gap |
| Gap còn lại | G-04, nâng quyền, nguồn ngoại lệ tự nhiên, timer khác, O-1 (L155), residual Dispose Pipeline, D-4 | Giữ UNVERIFIED / OPEN, không đóng theo |

Phase Gate giữ **HOLD** cho tới khi Founder quyết định khác. RV04 không mở B01, không mở Gate 0 và không đổi NEXT ARCH-02.

## 5. Truy vết RQ → test → acceptance

Mỗi RQ có ít nhất một test và một AC.

| RQ | Test | Assertion | AC |
|---|---|---|---|
| RQ-01 | Mọi test | A01 | AC-08 |
| RQ-02 | IF-02…IF-06 | A13 | AC-04, AC-11 |
| RQ-03 | IF-02…IF-06, FN-01…FN-06, SC-04 | A10 | AC-14 |
| RQ-04 | IF-04 (và A13 ở IF-02/03) | A10, A13 | AC-04, AC-14 |
| RQ-05 | Mọi test; SC-05a/b, SC-06, SC-07 | A02, A05, A20 | AC-07, AC-09 |
| RQ-06 | Mọi test; RC-02…RC-06 | A03, A04, A20 | AC-06, AC-09, AC-10 |
| RQ-07 | FN-01…FN-06 | A09, A11 | AC-05, AC-13 |
| RQ-08 | RC-03…RC-06, SC-01, SC-02, SC-08 | A08, A12, A15 | AC-06, AC-07 |
| RQ-09 | SC-03 và mọi test | A08 | AC-07, AC-12 |
| RQ-10 | Mọi test; SC-05a/b, SC-06 | A06, A13 | AC-11 |
| RQ-11 | Mọi test | A05, A07 | AC-12 |
| RQ-12 | IF-01, RC-01, RG-01…RG-03 | A09, A14 | AC-13, AC-16 |
| RQ-13 | SC-02…SC-08 + review tĩnh | A15 | AC-03, AC-14 |
| RQ-14 | SC-05a/b, SC-06, SC-07 | A15, A19 | AC-07 |
| RQ-15 | RC-01…RC-06, SC-07 | A17, A18, A19 | AC-06, AC-15 |
| RQ-16 | SC-05a/b | A15, A20 | AC-07, AC-11 |
