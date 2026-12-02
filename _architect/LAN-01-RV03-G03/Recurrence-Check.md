# LAN-01 / RV03-G03 — Recurrence check

Workstream LAN-01, batch RV03-G03. Baseline được kiểm: `6e4e0f4a8d6bf1ee3b6ba9de62a39c344f64f5a7`. Hồ sơ: commit `fa19dac80d69dcbdc53fa0a20218a40a2a93f2fd` trên nhánh `claude/lan-01-rv03-g03`. Người kiểm: Claude Code (Executor tự kiểm, chưa có review độc lập). Ngày 02/12/2026.

Bổ sung sau khi mở Draft PR 25: [chỉ thị và nguồn gốc](DIRECTIVE-PROVENANCE.md), coverage theo call site, kết quả CI.

| Lesson | Rule / Checklist | Kết quả | Bằng chứng |
|---|---|---|---|
| [LL-LAN-004](../LESSONS_LEARNED.md) | [PR-LAN-004](../PROCESS_RULES.md#pr-lan-004) / [PC-LAN-004](../PREVENTION_CHECKLIST.md#pc-lan-004) | **PASS** cho việc tách test hiện có, test đã chạy và khoảng trống trong batch này | Bảng coverage dưới đây, [log run](Evidence/run-20261202T085942Z/), [log test hiện có](Evidence/existing-tests/Test-WpfRuntime.txt), [README mục 11](README.md) |

So với vòng trước: post-merge review ghi LL-LAN-004 "PASS cho phân tách test; runtime UNVERIFIED" và nêu thiếu test tick / L150 / Closing. Batch này đã có bằng chứng runtime cho ba điểm đó. I/O treo (G-04) vẫn UNVERIFIED.

## Coverage matrix

| Test | Loại / fixture | Kiểm được | Không kiểm | Đã chạy |
|---|---|---|---|---|
| [`App/Test-WpfRuntime.ps1`](../../App/Test-WpfRuntime.ps1) | Runspace thật, không UI | Tham số, kết quả, lỗi worker, cancel | Timer, Closing; không assert trạng thái dispose | Tại `6e4e0f4`, PS 5.1 STA, 02/12/2026: PASS. CI run 175 trên `e0485e9`: success |
| [`App/Test-DefaultsWpf.ps1`](../../App/Test-DefaultsWpf.ps1) | Cửa sổ thật; `Start-DeployWork` bị stub; gọi trực tiếp hàm tiến độ rồi dừng timer | Routing nút, khóa UI, nội dung tiến độ | Không chạy tick, không ném lỗi, không đóng cửa sổ khi job chạy | **Không chạy lại trên máy local** (có gọi API gỡ thiết bị native, dù theo thiết kế bị từ chối). CI run 175 trên `e0485e9`: success. CI trên baseline: chỉ REPORTED trong handoff |
| [Harness RV03-G03](Harness-G03.ps1) | Cửa sổ, timer, Dispatcher, runspace thật; worker giả lập; fault injection | Tick, ngoại lệ, Job, Closing/Closed, Receive, dispose | Xem gap | 18/18 ca hợp lệ: Control PASS; 15 ca fault FAIL TC-01…05 |

## Coverage theo call site: L150 và L157

`Defaults.UI.ps1` gọi `Update-DeployCleanupProgressView` ở ba nơi: dòng 87 (trước khi tạo worker, ngoài phạm vi G-03), dòng 150 và dòng 157 (trong tick). Kết quả của một nơi không dùng để kết luận nơi khác.

| | L150 | L157 |
|---|---|---|
| Vị trí | Trước `Stop()` (L152) và `Receive-DeployWork` (L154), ngoài `try` | Sau `Receive-DeployWork`, trong `try` (L153) / `catch` (L176) / `finally` (L180) |
| Đường thành công, runtime | Control 3/3 (8 lời gọi mỗi ca) | Control 3/3 (1 lời gọi mỗi ca) |
| Đường lỗi, runtime | **15/15 ca fault**: 12 ca tiêm bằng wrapper, 3 ca `DataFault` (hàm production tự ném) | **0/18 ca**: không tiêm lỗi và không ngoại lệ nào phát sinh ở đây |
| Hậu quả khi ném | Đã quan sát: timer ngừng, `Job` còn giữ, `Closing` bị hủy, không Receive/dispose | Phân tích source, **chưa test**: Receive và dispose đã xong, timer đã dừng; nhảy sang `catch`, bỏ qua `CleanupBar=100`, thông báo kết quả và đường dẫn log |
| Trạng thái | Lỗi lifecycle xác nhận, **OPEN** | Đường lỗi **UNVERIFIED** |
| Hướng xử lý theo Architect | Ưu tiên | Đánh giá riêng |

- Nguồn đếm: sự kiện `progress-update-call` và `dispatcher-unhandled` trong [log run](Evidence/run-20261202T085942Z/). 12 ca fault dùng wrapper cũng có 1 lời gọi L157 không lỗi trong probe nhân quả (hành động của harness, không tính vào verdict). 3 ca `DataFault` không có wrapper nên log không ghi lời gọi theo dòng.
- Wrapper của harness chỉ tiêm lỗi khi caller là dòng 150. Ở `DataFault`, probe trả `Percent` về giá trị hợp lệ trước khi chạy lại tick, nên L157 không nhận dữ liệu lỗi.
- CI không phủ hai vị trí này: `Test-DefaultsWpf.ps1` dừng timer, không bơm message loop và gọi trực tiếp hàm tiến độ; tìm trong các file `Test-*.ps1` không thấy test nào khác nạp `Defaults.UI.ps1` hay mở cửa sổ này.
- Nhận xét của Architect (Founder chuyển, 02/12/2026): L150 ưu tiên, L157 đánh giá riêng, không mặc định cùng cách sửa hay cùng mức ưu tiên; mỗi vị trí phải có test riêng và "không được lấy kết quả test L150 để tuyên bố L157 đã được nghiệm thu"; đặc tả RV04 sẽ yêu cầu ghi lỗi best-effort, không làm gián đoạn cleanup. Phương án A ở [README mục 10](README.md) viết trước nhận xét này nên đang gộp hai dòng.

## CI trên head của Draft PR

| Mục | Giá trị |
|---|---|
| Workflow | Windows WPF validation, [run 46851262258](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/46851262258) (số 175, attempt 1) |
| Sự kiện / head | `pull_request` / `e0485e93640673755eae78986b3389a163d1c501` |
| Kết quả | `completed` / **`success`**, 09:28:00–09:29:53Z ngày 02/12/2026 |
| Job | `wpf`: success, gồm `Test-WpfRuntime`, `Test-DefaultsWpf`, `Test-DesignRules`, `Build-UpdateIndex -Check` và build. `sync-index`: skipped (chỉ chạy khi push `main`) |
| Mã được kiểm | Workflow dùng checkout mặc định (merge ref của PR). `refs/pull/25/merge` lúc đọc là `00a5a37`, tree `175eafc` trùng tree của `e0485e9`; không đối chiếu với log checkout |
| Không phủ | Harness G-03 không nằm trong workflow. CI xanh không phải kiểm chứng lại kết quả G-03 |

Đây là CI của `e0485e9`. Commit thêm mục này tạo head mới có run CI riêng, xem trên PR.

## Gap còn lại

| Gap | Nhãn | Owner / NEXT |
|---|---|---|
| Đóng cửa sổ khi job đang chạy, đường bình thường (không fault) | UNVERIFIED | Control chỉ thử đóng sau khi xong |
| Hủy khi I/O treo (G-04) | UNVERIFIED, ngoài phạm vi | Architect |
| Token nâng quyền, cửa sổ có owner, thao tác người thật | UNVERIFIED | Architect quyết định có cần test bổ sung |
| Nguồn ngoại lệ tự nhiên ở dòng 150 | UNVERIFIED | Architect |
| Đường lỗi ở dòng 157 | UNVERIFIED | Architect: đặc tả RV04, test riêng |
| Lỗi máy thật / Printer / SMB (G-09) | UNVERIFIED, ngoài phạm vi | — |
| Review độc lập trên đúng head của PR | UNVERIFIED | Architect |
| Lỗi lifecycle G-03 | **Xác nhận, OPEN** | Architect đặc tả và phê duyệt remediation; không đóng bằng việc harness chạy thành công |

## Đọc lại từ remote (PC-LAN-005)

Sau khi push, fetch `origin/claude/lan-01-rv03-g03` tại `fa19dac80d69dcbdc53fa0a20218a40a2a93f2fd` và đọc blob từ remote ref, ngày 02/12/2026, Executor tự kiểm:

- 71 file dưới `_architect/LAN-01-RV03-G03/`; không có thay đổi nào ngoài thư mục này so với baseline.
- 60/60 hash trong `SHA256SUMS.txt` khớp blob; SHA-256 của `SHA256SUMS.txt` là `80b4de650816224554207b80520a21ddf8a564efc565f85aff6dd6d25cd8ebaa`.
- `Harness-G03.ps1`, `Run-G03.ps1`, `Probe-EndInvokeIndicator.ps1`, `TEST-PLAN.md` đúng SHA-256 ở [README mục 4](README.md).
- `main` giữ `6e4e0f4`; head PR #22 giữ `041b4af91b90855866c1cacf73db2ad0aa521922`.

Kết quả: **PASS** cho đọc lại từ remote. Commit thêm mục này (`e0485e9`) chỉ sửa file recurrence này. Đọc lại cho commit bổ sung sau đó được báo cáo ngoài file, để không đổi head thêm lần nữa.
