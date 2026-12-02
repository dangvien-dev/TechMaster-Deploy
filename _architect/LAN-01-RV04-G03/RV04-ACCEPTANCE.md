# RV04 — Acceptance criteria

**Trạng thái: DRAFT — Revision 03, chờ Architect review.**

- Không tiêu chí nào tự động đóng G-03. Chỉ Architect đóng G-03, sau review độc lập trên đúng head.
- L157 không được ghi runtime-confirmed cho tới khi có kết quả FN-* thực tế.
- CI xanh không thay thế bằng chứng runtime.
- Không đánh giá cleanup thành công khi `CleanupState` khác `OwnerCompleted`, hoặc khi chưa có event quan sát của harness.

Spec: [RV04-REMEDIATION-SPEC](RV04-REMEDIATION-SPEC.md) · Test: [RV04-TEST-MATRIX](RV04-TEST-MATRIX.md).

## 1. Gate 0 — chưa mở

| ID | Điều kiện | Ai |
|---|---|---|
| G0-1 | Architect phê duyệt spec, có thể kèm sửa đổi; D-4, D-7, D-8, D-9 được quyết định hoặc ghi rõ vẫn OPEN | Architect |
| G0-2 | Founder ban hành chỉ thị triển khai riêng: tệp được sửa, hành động, test được chạy. Không đổi version khi chưa có Founder approval (D-5) | Founder |
| G0-3 | Red run trên baseline (30 test × 3 = 90 process). **Dừng** — không sửa production, báo Architect kèm evidence — nếu bất kỳ điều kiện dưới đây không đạt | Lead chuẩn bị, Founder chạy trên Windows thật |

Điều kiện G0-3 (danh sách ID khớp [TEST-MATRIX §5.6](RV04-TEST-MATRIX.md#56-tổng-hợp-theo-lớp-baseline)):

| Điều kiện | ID | Yêu cầu |
|---|---|---|
| RED-B runtime-confirmed tái hiện | IF-02, IF-03, IF-04, IF-05, IF-06 | Tái hiện đúng hành vi lỗi ở cột "Kỳ vọng baseline", 3/3 |
| RED-B source-predicted tái hiện | FN-01, FN-02, FN-03, FN-04, FN-05, FN-06, SC-02, SC-03, SC-04, SC-05a, SC-05b, SC-06, SC-08 | Tái hiện đúng hành vi lỗi, 3/3. Kết quả ghi là "quan sát lần đầu tại G0-3", không ghi ngược thành runtime-confirmed trước đó |
| GUARD PASS | IF-01, RC-01, RG-01, RG-02, RG-03 | PASS các assertion ở cột "Kỳ vọng baseline", 3/3 |
| GUARD+RED-I: phần GUARD PASS | RC-02, RC-03, RC-04, RC-05, RC-06, RC-07, SC-01 | Phần GUARD PASS 3/3. Phần RED-I (A17–A23) FAIL do thiếu field và **không** được tính là tái hiện lỗi |
| N/A | SC-07a, SC-07b | Không chạy |
| Static trước red run | ST-01, ST-06 | PASS |

## 2. Tiêu chí nghiệm thu implementation

| ID | Tiêu chí | Kiểm tra | Nhãn tối thiểu |
|---|---|---|---|
| AC-01 | Chỉ `App/Defaults.UI.ps1` (và index/test được phép) thay đổi; `version.txt` không đổi khi chưa có Founder approval | ST-03 | SOURCE_VERIFIED |
| AC-02 | Thay đổi gói gọn trong tick, tối đa 5 hàm trợ giúp private và phần khởi tạo state trong `Start-DeployDefaultsTask` | ST-03 + review hunk | SOURCE_VERIFIED |
| AC-03 | Không che lỗi (RQ-13) | ST-02 | SOURCE_VERIFIED |
| AC-04 | IN-FLIGHT: IF-01…IF-06 PASS 3/3 | Runtime | EXECUTION_VERIFIED trên Windows thật |
| AC-05 | FINAL: FN-01…FN-06 PASS 3/3, báo cáo **tách riêng** khỏi AC-04 | Runtime | EXECUTION_VERIFIED |
| AC-06 | Receive/cleanup: RC-01…RC-07 PASS 3/3; `ReceiveOutcome`, `CleanupState` đúng spec §2.4 | Runtime | EXECUTION_VERIFIED |
| AC-07 | Outer guard / reporter / thứ cấp: SC-01…SC-04, SC-06, SC-07a, SC-07b, SC-08 PASS 3/3; SC-06 chứng minh polling tiếp tục trước detach; SC-07a chứng minh nhánh `ReceiveCount=0` ghi `NotStarted`/`Unresolved`/`Orphan` Held và mở control; SC-07b chứng minh nhánh `ReceiveCount=1` không gọi lại Receive, không dispose, không ghi đè `ReceiveOutcome`/`CleanupState`; ST-08 PASS | Runtime + static | EXECUTION_VERIFIED + SOURCE_VERIFIED |
| AC-08 | Không Dispatcher unhandled exception (A01) ở mọi runtime test | Runtime | EXECUTION_VERIFIED |
| AC-09 | Receive đúng số lần; không Receive sau detach; không Dispose/EndInvoke ngoài owner (A02, A05, A20); ST-04 PASS | Runtime + static | EXECUTION_VERIFIED + SOURCE_VERIFIED |
| AC-10 | Cleanup theo owner: worker thật và Receive trả về bình thường → Pipeline disposed + Runspace `Closed` quan sát (A03, A04); proxy → bộ đếm đúng | Runtime | EXECUTION_VERIFIED |
| AC-11 | Timer không chạy vô hạn có tác dụng (A06, A22) và không chết trước hoàn tất (A13) | Runtime | EXECUTION_VERIFIED |
| AC-12 | UI phục hồi ở mọi `ReceiveOutcome`; đóng được bằng nút `Đóng` và nút X (A07, A08) | Runtime | EXECUTION_VERIFIED |
| AC-13 | Kết quả worker không bị lỗi tiến độ thay thế (A09, A11) | Runtime | EXECUTION_VERIFIED |
| AC-14 | Lỗi được ghi nhận, thông báo đúng 1 lần (A10, A15) | Runtime | EXECUTION_VERIFIED |
| AC-15 | Không tuyên bố cleanup sai (A17, A18) | Runtime | EXECUTION_VERIFIED |
| AC-16 | Hồi quy runtime RG-01…RG-03 PASS 3/3 | Runtime | EXECUTION_VERIFIED |
| AC-17 | CI-01…CI-07 success trên head cuối, ghi run ID + SHA. **Không** thay thế AC-04…AC-16, AC-23, AC-24 | GitHub checks | SOURCE_VERIFIED (workflow) |
| AC-18 | SHA-256 production trước = sau mỗi run (A16) | Runtime | EXECUTION_VERIFIED |
| AC-19 | Ánh xạ call site: ST-01 PASS trước red run và trước green run | Static | SOURCE_VERIFIED |
| AC-20 | Chuẩn tệp và parse: CI-01 PASS; ST-07 PASS | CI + static | EXECUTION_VERIFIED |
| AC-21 | Assertion không bị nới so với bản Architect duyệt: ST-06 PASS trước mỗi lượt | Static | SOURCE_VERIFIED |
| AC-22 | Gate G0-3 đạt theo §1 | Runtime red | EXECUTION_VERIFIED |
| AC-23 | Chính sách Stop: SC-05a, SC-05b PASS 3/3 (A22, A23); Close được khi Stop liên tục lỗi (A07 ở SC-05b); ST-05 PASS | Runtime + static | EXECUTION_VERIFIED |
| AC-24 | `CleanupState` và vòng đời `Orphan` đúng (A19, A21) ở RC-01…RC-07, SC-07a, SC-07b | Runtime | EXECUTION_VERIFIED |

## 3. Điều kiện FAIL (bất kỳ điều kiện nào → RETURN FOR REVISION)

- Bất kỳ `dispatcher-unhandled` nào từ tick Defaults.
- Receive khác số lần kỳ vọng; Receive sau detach; Dispose/EndInvoke từ ngoài `Receive-DeployWork`.
- Outer catch phân nhánh theo `$phase` thay vì `$detached`/`ReceiveCount`; `NotStarted` khi `ReceiveCount=1`; outer catch ghi đè `ReceiveOutcome`/`CleanupState`/`Orphan` khi `ReceiveCount=1`.
- `CleanupState=OwnerCompleted` khi Receive không trả về bình thường; bất kỳ notice/field nào nói cleanup đã xác nhận.
- `Orphan` bị dispose, bị retry, hoặc chặn `Closing`.
- Lời gọi `Stop()` từ tick > 4 trong một job; còn lời gọi `Stop()`, fault mới hoặc thay đổi UI sau `StopState=Failed`; lỗi Stop làm đổi `Status`/`CleanupStatus`.
- Job còn giữ sau cửa sổ quan sát; timer ngừng tick trước hoàn tất.
- `Status` hiện thông điệp lỗi tiêm thay kết quả worker ở FN-*.
- Thông báo tiến độ lặp > 1 lần trong một job.
- Thay đổi ngoài phạm vi AC-01/AC-02.
- Gói evidence thiếu tệp so với manifest, hoặc manifest không phủ toàn bộ tệp.
- Dùng CI xanh làm bằng chứng runtime; nâng source-predicted thành runtime-confirmed; tính RED-I là tái hiện lỗi.

## 4. Kết luận theo finding sau RV04 (đề xuất, Architect quyết định)

| Finding | Điều kiện đề xuất để Architect cân nhắc CLOSE | Nếu chưa đạt |
|---|---|---|
| G-03 (IN-FLIGHT, L150 baseline) | AC-01…AC-04, AC-07…AC-12, AC-14, AC-17…AC-23 PASS + review độc lập trên đúng head | Giữ OPEN |
| L157 (FINAL) | AC-05, AC-13, AC-14 PASS + review độc lập. Verdict **riêng** | Giữ UNVERIFIED/OPEN |
| Receive/cleanup honesty | AC-06, AC-15, AC-24 PASS | Ghi gap |
| Stop policy | AC-23 PASS | Ghi gap |
| Residual còn lại | G-04, nâng quyền, nguồn ngoại lệ tự nhiên, timer khác, O-1, O-3, R-STOP, tương đương `AsyncResult` 5.1, D-4 | Giữ UNVERIFIED/OPEN; không đóng theo; không đánh giá cleanup success ở O-3 |

Phase Gate giữ **HOLD**. RV04 không mở B01, không mở Gate 0 và không đổi NEXT ARCH-02.

## 5. Truy vết RQ → test → assertion → acceptance

| RQ | Test | Assertion | AC |
|---|---|---|---|
| RQ-01 | Mọi runtime test | A01 | AC-08 |
| RQ-02 | IF-02, IF-03, IF-04, IF-05, IF-06 | A13 | AC-04, AC-11 |
| RQ-03 | IF-02…IF-06, FN-01…FN-06, SC-04 | A10 | AC-14 |
| RQ-04 | IF-04 (và A13 ở IF-02, IF-03) | A10, A13 | AC-04, AC-14 |
| RQ-05 | Mọi runtime test; SC-05a, SC-05b, SC-06, SC-07a, SC-07b | A02, A05, A20 | AC-07, AC-09 |
| RQ-06 | Mọi runtime test; RC-02…RC-07; ST-04 | A03, A04, A20 | AC-06, AC-09, AC-10 |
| RQ-07 | FN-01…FN-06 | A09, A11 | AC-05, AC-13 |
| RQ-08 | RC-03…RC-07, SC-01, SC-02, SC-08 | A08, A12, A15 | AC-06, AC-07 |
| RQ-09 | SC-03 và mọi runtime test | A08 | AC-07, AC-12 |
| RQ-10 | Mọi runtime test; SC-05a, SC-05b, SC-06 | A06, A13, A22 | AC-11 |
| RQ-11 | Mọi runtime test; SC-05b | A05, A07 | AC-12, AC-23 |
| RQ-12 | IF-01, RC-01, RG-01, RG-02, RG-03 | A09, A14 | AC-13, AC-16 |
| RQ-13 | SC-02, SC-03, SC-04, SC-06, SC-08; ST-02 | A15 | AC-03, AC-14 |
| RQ-14 | SC-06, SC-07a, SC-07b; ST-08 | A15, A17, A19, A20, A21 | AC-07 |
| RQ-15 | RC-01…RC-07, SC-01, SC-07a, SC-07b; ST-08 | A17, A18 | AC-06, AC-07, AC-15 |
| RQ-16 | SC-05a, SC-05b; ST-05 | A22, A23 | AC-23 |
| RQ-17 | RC-01…RC-07, SC-07a, SC-07b | A18, A21 | AC-15, AC-24 |
| RQ-18 | RC-02, SC-07a (Held); SC-07b và mọi runtime test còn lại (`$null`) | A19 | AC-24 |
