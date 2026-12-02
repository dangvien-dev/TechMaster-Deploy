# LAN-01 / PR #22 final audit + RV04 design — bàn giao Architect

Lead Developer: Claude Code. Người nhận: Architect (ChatGPT). Thẩm quyền phê duyệt: Founder. Baseline main: `1b50a026707c017a3aaadfe8709ba1008d1f9144`. Version `2.2.31.0` (không đổi).

| Revision | Directive | Head trước khi sửa |
|---|---|---|
| Rev 00 | ARCHITECT DIRECTIVE — NEXT ACTION, PR #22 / LAN-01 / RV03-G03 / RV04 | `1b50a02` (main) |
| Rev 01 | ARCHITECT REVIEW DIRECTIVE — PR #33 / RV04 REVISION 01 | `3adc5f8baf28e953283ee997d3a5c9ffffabc77b` |
| Rev 02 | ARCHITECT DIRECTIVE — RV04 REVISION 02 / PR #33 (R1–R6) | `cb2f987c58000b4cc83dd67b0cd28c453d3d9dd3` |
| **Rev 03** | Architect review Rev 02: REQUEST CHANGES — blocker RC-NS/SC-07 (Rev 02) | `1443de6a538c86a3c52d059d9fb08c1fe416854c` |

Trạng thái:

- **G-03 vẫn OPEN.** L157 vẫn UNVERIFIED (source-predicted).
- Không sửa production, test/harness gốc, `version.txt`, `update-source.json`, handoff canonical, PR #22.
- Không chạy harness G-03/RV04. Gate 0 chưa mở. NEXT ARCH-02 không đổi.
- PR #33 giữ Draft. Sau bàn giao này Lead dừng, chờ Architect review.

## Bàn giao

| # | Hạng mục | Tệp |
|---|---|---|
| 1 | Báo cáo audit PR #22 (Rev 00, không đổi) | [PR22-FINAL-AUDIT.md](PR22-FINAL-AUDIT.md) |
| 2 | Bộ đặc tả RV04 (Rev 03) | [Spec](RV04-REMEDIATION-SPEC.md) · [Test matrix](RV04-TEST-MATRIX.md) · [Acceptance](RV04-ACCEPTANCE.md) · [Implementation plan](RV04-IMPLEMENTATION-PLAN.md) · [Recurrence](RV04-RECURRENCE.md) |
| 3 | Kiểm nhất quán (Rev 03 thêm nhóm 10) | [check_rv04_consistency.py](check_rv04_consistency.py) |
| 4 | SHA-256 manifest | [SHA256SUMS.txt](SHA256SUMS.txt), xem mục "Manifest" |
| 5 | Commit SHA và CI | Mục "Commit và CI" |

## Rev 03 — thay đổi và lý do

Blocker của Architect (review Rev 02 trên head `1443de6`): outer catch Rev 02 phân nhánh theo `$phase -in 'Detach','Stop'`, nhưng `$phase='Complete'` được gán trước lời gọi `Complete-DeployDefaultsTask`. Test số 27 của Rev 02 (hàm hoàn tất ném ngay) vì vậy rơi vào nhánh "chỉ ghi" và không đạt kỳ vọng `NotStarted`/`Unresolved`/`Orphan` Held. Đây là lỗi thiết kế.

| Tệp | Thay đổi |
|---|---|
| `RV04-REMEDIATION-SPEC.md` | §2.4: thêm hai marker. `$detached` gán **sau** khi `$state.Job=$null` trả về. `ReceiveCount=1` là câu lệnh ngay trước lời gọi `Receive-DeployWork`, marker duy nhất cho "Receive đã được gọi". RC-NS định nghĩa lại theo `$detached`∧`ReceiveCount=0`; thêm ca **RC-CE** (`ReceiveCount=1`, ngoại lệ thoát bước hoàn tất: không Receive, không dispose, không đổi `ReceiveOutcome`/`Orphan`/`Status`, `CleanupState` chỉ `$null → Unknown`). §2.6: `Held` không bao giờ ở RC-CE. §3.1: bảng phân nhánh outer catch theo marker, không theo `$phase`; thân outer catch có `try` nội bộ. RQ-14, RQ-15, RQ-17, RQ-18 viết lại. §6: sketch theo marker; catch của bước hoàn tất cũng xử lý `ReceiveCount=0` |
| `RV04-TEST-MATRIX.md` | Test số 27 của Rev 02 tách thành **SC-07a** (`ReceiveCount=0`, Receive=0) và **SC-07b** (`ReceiveCount=1`, Receive=1, không gọi lại). A02, A17, A19, A20, A21 cập nhật cho hai nhánh. Thêm **ST-08** (marker và phân nhánh, phủ cả nhánh `ReceiveCount=0` trong catch của bước hoàn tất). 32 runtime / 8 static / 7 CI = 47; red 30 × 3 = 90, green 32 × 3 = 96 |
| `RV04-ACCEPTANCE.md` | G0-3 N/A = SC-07a, SC-07b. AC-07, AC-24 cập nhật. Thêm điều kiện FAIL về phân nhánh. Trace RQ-05, RQ-14, RQ-15, RQ-17, RQ-18 |
| `RV04-IMPLEMENTATION-PLAN.md` | P5 nêu marker; P6 thêm ST-08; số process 96; thêm rủi ro phân loại sai RC-NS |
| `RV04-RECURRENCE.md` | Thêm dòng Rev 03; số liệu checker mới |
| `check_rv04_consistency.py` | Số mong đợi 32/8/7. Nhóm 3: ID cũ chỉ được nhắc trên dòng ghi rõ "Rev 02". Nhóm 10 mới: hàng SC-07a/SC-07b có đúng số Receive và kỳ vọng; sketch §6 không phân nhánh theo `$phase`, có `$detached` sau lệnh gán, `ReceiveCount = 1` ngay trước Receive; trace RQ-14/15/17/18 phủ cả hai test |
| `README.md`, `SHA256SUMS.txt` | Cập nhật; manifest tính lại |
| `PR22-FINAL-AUDIT.md` | **Không đổi** |

Không thêm cleanup owner thứ hai. Không sửa `Wpf.Runtime.ps1`. Không đổi D-1…D-9.

## Rev 02 — thay đổi và lý do (lịch sử)

| Tệp | Thay đổi | Mục directive |
|---|---|---|
| `RV04-REMEDIATION-SPEC.md` | Thêm nhãn cơ sở (runtime-confirmed / source-predicted / proxy-only). §1.2 đánh dấu các điểm (a)–(e) của `Receive-DeployWork`. §2.4: tách `ReceiveOutcome` và `CleanupState` (`OwnerCompleted` / `PartialObserved` / `Unresolved` / `Unknown`, không giá trị nào là "đã xác nhận"); thêm RC-D1, RC-D2, RC-NS. §2.5: lập luận RC-B là proxy-only (gán `Async` duy nhất ở `Wpf.Runtime.ps1:281`; `AsyncResult.IsCompleted` có `private set`, chỉ gán `true`), tương đương 5.1 UNVERIFIED. §2.6: vòng đời `Orphan` (None → Held → Released; owner; cấm dispose/retry). §3.2: chính sách Stop có giới hạn (4 lần thử, terminal `Failed`, `StopFaults` riêng, chứng minh Close vẫn hoạt động, residual R-STOP). RQ-16 viết lại; thêm RQ-17, RQ-18. §8 residual. §10 thêm D-7, D-8, D-9 | R1, R2, R3 |
| `RV04-TEST-MATRIX.md` | §1 tách 3 loại kiểm tra. §5 liệt kê **31 runtime test** đánh số, mỗi test có lớp baseline + cơ sở + kỳ vọng baseline + số Receive. Thêm RC-07 (Space.Dispose ném); RC-03 chuyển sang action `Printer`; RC-01 đổi sang kind `Attention`. §5.6 tổng hợp theo lớp. §6: 7 static check (ST-01…ST-07). §7: 7 CI check (CI-01…CI-07). Thêm A21–A23. Tổng red 90 / green 93 theo Rev 02 (Rev 03: 96) | R1–R5 |
| `RV04-ACCEPTANCE.md` | G0-3 liệt kê ID theo lớp và điều kiện dừng. AC-06 mở rộng; thêm AC-23 (Stop), AC-24 (`CleanupState`/`Orphan`). AC-17/19/20/21 trỏ CI/ST. §3 thêm điều kiện FAIL. §5 truy vết RQ-01…RQ-18 | R1, R2, R4, R6 |
| `RV04-IMPLEMENTATION-PLAN.md` | Thêm cột "Kiểm tra liên quan" (ST/CI). Số process 90/93. Rủi ro retry Stop vô hạn, lẫn lỗi Stop | R2, R5 |
| `RV04-RECURRENCE.md` | Đối chiếu R1–R6; mô tả script kiểm nhất quán và kết quả; thêm R-STOP và tương đương `AsyncResult` 5.1 vào residual; LL-LAN-008 vẫn chỉ là đề xuất | R5, R6 |
| `check_rv04_consistency.py` | Mới: kiểm tự động 9 nhóm nhất quán | R6 |
| `README.md` | Viết lại cho Rev 02 | Delivery |
| `SHA256SUMS.txt` | Tính lại cho toàn bộ tệp | R6 |
| `PR22-FINAL-AUDIT.md` | **Không đổi** | Ngoài phạm vi |

## Quyết định

| ID | Nội dung | Trạng thái |
|---|---|---|
| D-1 | Tiếp tục thử vẽ tiến độ sau lỗi IN-FLIGHT, chỉ giới hạn thông báo | Tiếp nhận |
| D-2 | Ghi chú lỗi FINAL là ghi chú phụ; bảo toàn Message/Kind/log path | Tiếp nhận |
| D-3 | Không ghi logger dùng chung | Tiếp nhận |
| D-4 | Test tick trong CI: chờ review khả năng WPF Dispatcher trên CI | OPEN |
| D-5 | Không bump version khi chưa có Founder approval | Tiếp nhận |
| D-6 | L155 ngoài RV04, ghi O-1 riêng | Tiếp nhận |
| D-7 | Ghi chú hiển thị khi `CleanupState=Unresolved` (đề xuất Rev 02) | OPEN |
| D-8 | Hiển thị khi `StopState=Failed`: một dòng ở `Log` (đề xuất Rev 02) | OPEN |
| D-9 | Giới hạn Stop 4 lần thử (đề xuất Rev 02) | OPEN |

Ngoài các mục trên:

- Gate 0 (G0-1/G0-2): **OPEN**, chưa mở.
- PR #22 B-1…B-5: **OPEN**, không thuộc Rev 02.
- Các quyết định "Tiếp nhận" là định hướng review, **không** phải quyền triển khai.

## Test và kiểm tra

| Hạng mục | Đã chạy? | Kết quả / lý do |
|---|---|---|
| 32 runtime process test của RV04 | **Không** | Directive cấm chạy harness; harness RV04 chưa tồn tại |
| Harness G-03 | **Không** | Directive cấm |
| 8 static check (ST-01…ST-08) | **Không** | Áp dụng cho implementation; chưa có code |
| 7 CI check (CI-01…CI-07) cho implementation | **Không** | Chưa có implementation. CI của PR #33 chạy workflow trên tài liệu, không phải các check này theo nghĩa RV04 |
| `check_rv04_consistency.py` | **Có** | `runtime=32 static=8 ci=7 total=47 red=30x3=90 green=32x3=96`, `findings: 0` |
| `sha256sum -c SHA256SUMS.txt` + so inventory | **Có** | Xem mục "Manifest" |
| Đọc nguồn `AsyncResult.cs` (PowerShell mã nguồn mở) cho spec §2.5 | **Có** | Đọc qua web; nhánh `master`, 02/12/2026. Không kiểm được Windows PowerShell 5.1 |
| `grep` gán `Async` trong `App/` | **Có** | Một vị trí: `Wpf.Runtime.ps1:281` |

Lệnh và môi trường:

- Thư mục: `_architect/LAN-01-RV04-G03/`.
- Session cloud Linux, Python 3.13.18, GNU coreutils.

```bash
python3 -I check_rv04_consistency.py
```

```bash
sha256sum -c SHA256SUMS.txt
```

```bash
diff <(ls | grep -v '^SHA256SUMS.txt$' | sort) <(awk '{print $2}' SHA256SUMS.txt | sort)
```

## Manifest

- `SHA256SUMS.txt` phủ **mọi** tệp trong thư mục trừ chính nó: **8 tệp**. Giá trị hash nằm trong tệp đó; không chép vào README để tránh tham chiếu vòng.
- Tạo bằng `sha256sum $(ls | grep -v '^SHA256SUMS.txt$' | sort) > SHA256SUMS.txt`.
- Kết quả: **8/8 OK**, inventory khớp chính xác (không thiếu, không thừa).
- SHA-256 của chính `SHA256SUMS.txt` ghi trong mô tả PR #33.

## Commit và CI

| Head | Nội dung | CI `Windows WPF validation` |
|---|---|---|
| `3adc5f8baf28e953283ee997d3a5c9ffffabc77b` | Rev 00 | Run [46941251951](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/46941251951): `wpf` success, `sync-index` skipped |
| `cb2f987c58000b4cc83dd67b0cd28c453d3d9dd3` | Rev 01 | **Không tìm thấy run** qua API (`actions/runs?head_sha=…` trả 0, `check-runs` rỗng) khi kiểm tra lúc bắt đầu Rev 02 |
| `1443de6a538c86a3c52d059d9fb08c1fe416854c` | Rev 02 | Run [46948027964](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/46948027964) (#212): `wpf` success, `sync-index` skipped (theo review của Architect) |
| Commit Rev 03 | Rev 03 (tệp này) | Ghi trong mô tả PR #33 sau khi push. Commit chứa tệp này không tự ghi được SHA của chính nó |

CI của PR này chỉ kiểm thay đổi tài liệu và workflow chung. **Không** phải bằng chứng runtime cho G-03 hay RV04.
