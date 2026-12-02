# LAN-01 / RV03-G03 — Recurrence check

Workstream LAN-01, batch RV03-G03. Baseline được kiểm: `6e4e0f4a8d6bf1ee3b6ba9de62a39c344f64f5a7`. Hồ sơ: commit `fa19dac80d69dcbdc53fa0a20218a40a2a93f2fd` trên nhánh `claude/lan-01-rv03-g03`. Người kiểm: Claude Code (Executor tự kiểm, chưa có review độc lập). Ngày 02/12/2026.

| Lesson | Rule / Checklist | Kết quả | Bằng chứng |
|---|---|---|---|
| [LL-LAN-004](../LESSONS_LEARNED.md) | [PR-LAN-004](../PROCESS_RULES.md#pr-lan-004) / [PC-LAN-004](../PREVENTION_CHECKLIST.md#pc-lan-004) | **PASS** cho việc tách test hiện có, test đã chạy và khoảng trống trong batch này | Bảng coverage dưới đây, [log run](Evidence/run-20261202T085942Z/), [log test hiện có](Evidence/existing-tests/Test-WpfRuntime.txt), [README mục 11](README.md) |

So với vòng trước: post-merge review ghi LL-LAN-004 "PASS cho phân tách test; runtime UNVERIFIED" và nêu thiếu test tick / L150 / Closing. Batch này đã có bằng chứng runtime cho ba điểm đó. I/O treo (G-04) vẫn UNVERIFIED.

## Coverage matrix

| Test | Loại / fixture | Kiểm được | Không kiểm | Đã chạy |
|---|---|---|---|---|
| [`App/Test-WpfRuntime.ps1`](../../App/Test-WpfRuntime.ps1) | Runspace thật, không UI | Tham số, kết quả, lỗi worker, cancel | Timer, Closing; không assert trạng thái dispose | Tại `6e4e0f4`, PS 5.1 STA, 02/12/2026: PASS |
| [`App/Test-DefaultsWpf.ps1`](../../App/Test-DefaultsWpf.ps1) | Cửa sổ thật; `Start-DeployWork` bị stub; gọi trực tiếp hàm tiến độ rồi dừng timer | Routing nút, khóa UI, nội dung tiến độ | Không chạy tick, không ném lỗi, không đóng cửa sổ khi job chạy | **Không chạy lại** trong batch này (có gọi API gỡ thiết bị native, dù theo thiết kế bị từ chối). CI trên baseline: chỉ REPORTED trong handoff |
| [Harness RV03-G03](Harness-G03.ps1) | Cửa sổ, timer, Dispatcher, runspace thật; worker giả lập; fault injection | Tick, ngoại lệ, Job, Closing/Closed, Receive, dispose | Xem gap | 18/18 ca hợp lệ: Control PASS; 15 ca fault FAIL TC-01…05 |

## Gap còn lại

| Gap | Nhãn | Owner / NEXT |
|---|---|---|
| Đóng cửa sổ khi job đang chạy, đường bình thường (không fault) | UNVERIFIED | Control chỉ thử đóng sau khi xong |
| Hủy khi I/O treo (G-04) | UNVERIFIED, ngoài phạm vi | Architect |
| Token nâng quyền, cửa sổ có owner, thao tác người thật | UNVERIFIED | Architect quyết định có cần test bổ sung |
| Nguồn ngoại lệ tự nhiên ở dòng 150 | UNVERIFIED | Architect |
| Lỗi máy thật / Printer / SMB (G-09) | UNVERIFIED, ngoài phạm vi | — |
| Review độc lập trên đúng head của PR | UNVERIFIED | Architect |
| Lỗi lifecycle G-03 | **Xác nhận, OPEN** | Architect đặc tả và phê duyệt remediation; không đóng bằng việc harness chạy thành công |

## Đọc lại từ remote (PC-LAN-005)

Sau khi push, fetch `origin/claude/lan-01-rv03-g03` tại `fa19dac80d69dcbdc53fa0a20218a40a2a93f2fd` và đọc blob từ remote ref, ngày 02/12/2026, Executor tự kiểm:

- 71 file dưới `_architect/LAN-01-RV03-G03/`; không có thay đổi nào ngoài thư mục này so với baseline.
- 60/60 hash trong `SHA256SUMS.txt` khớp blob; SHA-256 của `SHA256SUMS.txt` là `80b4de650816224554207b80520a21ddf8a564efc565f85aff6dd6d25cd8ebaa`.
- `Harness-G03.ps1`, `Run-G03.ps1`, `Probe-EndInvokeIndicator.ps1`, `TEST-PLAN.md` đúng SHA-256 ở [README mục 4](README.md).
- `main` giữ `6e4e0f4`; head PR #22 giữ `041b4af91b90855866c1cacf73db2ad0aa521922`.

Kết quả: **PASS** cho đọc lại từ remote. Commit chứa mục này chỉ sửa file recurrence này.
