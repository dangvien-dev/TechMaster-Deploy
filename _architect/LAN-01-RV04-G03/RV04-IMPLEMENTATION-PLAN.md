# RV04 — Implementation plan

**Trạng thái: DRAFT — Revision 03.** Không thực hiện bước nào ở đây trước khi có G0-1 (Architect duyệt spec) và G0-2 (chỉ thị triển khai của Founder). Gate 0 chưa mở. Xem [RV04-ACCEPTANCE](RV04-ACCEPTANCE.md) §1.

## 1. Nguyên tắc

- Test-first: G0-3 phải đạt (RED-B tái hiện, GUARD PASS) trước khi sửa production.
- Một PR riêng cho implementation, Draft, nhánh mới từ main mới nhất. Không commit main, không merge.
- Không đổi `Wpf.Runtime.ps1`, `Defaults.Core.ps1`, Update Engine, Worker Runspace hay bảo mật.
- Không thêm cleanup owner thứ hai. Không retry Receive. Không retry Stop quá giới hạn (D-9). Không nới assertion.
- Không bump `version.txt` khi chưa có Founder approval (D-5). Không ghi logger dùng chung (D-3). Không thêm test CI khi D-4 còn OPEN.
- Lead (cloud/Linux) không có Windows PowerShell 5.1 / WPF. Mọi bước runtime do **Founder chạy trên máy Windows thật** theo lệnh chính xác (CLAUDE.md §2). Lead đối chiếu SHA-256 với manifest rồi mới ghi bằng chứng.

## 2. Các bước

| # | Bước | Kiểm tra liên quan | Đầu ra | Ai | Cổng |
|---|---|---|---|---|---|
| P1 | Tạo nhánh implementation từ main mới nhất; ghi base SHA và SHA-256 `Defaults.UI.ps1`/`Wpf.Runtime.ps1` | — | `environment` | Lead | G0-2 |
| P2 | Viết `Harness-RV04.ps1` + `Run-RV04.ps1` dưới `_architect/LAN-01-RV04-G03/`, dựa trên harness G-03. (a) Anchor AST, fail-closed. (b) 32 runtime test theo [TEST-MATRIX §5](RV04-TEST-MATRIX.md#5-danh-sách-runtime-process-test-32-test). (c) Proxy work (`Async`, `Pipeline`, `Space` kèm `RunspaceStateInfo`) và proxy timer, gọi `Receive-DeployWork` production không sửa. (d) Assertion A01–A23 và lớp baseline. (e) stdout/stderr + `SHA256SUMS.txt` toàn gói. Không sửa harness G-03 gốc | ST-01 | Script + TEST-PLAN có tiêu chí ghi trước khi chạy | Lead | — |
| P3 | Architect review tĩnh harness: synthetic worker/proxy, không side effect, production read-only, điểm tiêm đúng danh sách | ST-06 | Ghi nhận review | Architect | Trước P4 |
| P4 | **Red run trên baseline** (Founder, Windows thật): 30 test × 3 = **90 process** | ST-01, ST-06; G0-3 | Gói `Evidence/red-<UTC>/` | Founder chạy, Lead đối chiếu | G0-3 |
| P5 | Sửa `App/Defaults.UI.ps1` theo spec §2.4–§4, §6: hàm trợ giúp private; tick có pha và outer guard; IN-FLIGHT/FINAL bọc riêng; Detach (`$detached` sau lệnh gán) → Stop (chính sách §3.2) → Receive (`ReceiveCount=1` ngay trước lời gọi); outer catch phân nhánh theo `$detached`/`ReceiveCount`; `ReceiveOutcome`, `CleanupState` (probe chỉ-đọc), `Orphan`; Enable từng control. UTF-8 BOM + LF | — | Commit implementation | Lead | Sau P4 đạt G0-3 |
| P6 | Kiểm tĩnh sau sửa | ST-02, ST-03, ST-04, ST-05, ST-08; ST-07 (Founder, PS 5.1); ST-01 lại trên code mới | Log | Lead / Founder | — |
| P7 | Test tick trong CI: **không làm** khi D-4 còn OPEN | — | — | — | D-4 |
| P8 | `App/Build-UpdateIndex.ps1` cập nhật `update-source.json`. `version.txt`/`CHANGELOG.md`/`PROGRESS.md` **chỉ** khi Founder phê duyệt riêng (D-5) | ST-03 | Commit index | Lead | D-5 |
| P9 | Push, Draft PR; CI trên head, ghi run ID + SHA. CI không phải bằng chứng runtime | CI-01…CI-07 | Run ID + SHA | Lead | — |
| P10 | **Green run** (Founder, Windows thật) trên đúng execution commit: 32 test × 3 = **96 process** | ST-06 | Gói `Evidence/green-<UTC>/` | Founder chạy, Lead đối chiếu | — |
| P11 | Báo cáo: Finding Resolution Matrix G-03 / L157 **tách riêng**; bảng RC với `ReceiveOutcome`/`CleanupState` quan sát được; residual O-3/R-STOP; coverage matrix (PR-LAN-004); recurrence; site map; manifest | — | Hồ sơ | Lead | — |
| P12 | Architect review độc lập trên đúng head; quyết định G-03 / L157 | — | Review | Architect | Không tự đóng |

## 3. Lệnh dự kiến cho Founder (P4/P10)

Lệnh cuối cùng sẽ được ghi trong TEST-PLAN khi harness tồn tại; dưới đây là dạng dự kiến.

Chạy trên máy Windows thật, **Windows PowerShell 5.1 thường (không Administrator)**, tại thư mục gốc repo đã checkout đúng commit. Harness chỉ tạo cửa sổ test và worker/proxy giả lập, không đổi cấu hình máy. Nó ghi tệp vào thư mục `Evidence/` của repo.

```bash
git fetch origin && git checkout --detach <execution-commit>
```

```bash
powershell -NoProfile -ExecutionPolicy Bypass -File _architect\LAN-01-RV04-G03\Run-RV04.ps1 -Label red
```

Gửi lại toàn bộ thư mục `_architect\LAN-01-RV04-G03\Evidence\<label>-<UTC>\` (zip), kèm SHA-256 của tệp zip:

```bash
powershell -NoProfile -Command "Get-FileHash -Algorithm SHA256 .\rv04-evidence.zip"
```

## 4. Rủi ro và giảm thiểu

| Rủi ro | Giảm thiểu |
|---|---|
| Outer guard che lỗi thật | RQ-13/RQ-14; ST-02; A15 |
| Receive hai lần hoặc không lần nào | A02/A20; SC-05a/b, SC-06, SC-07a, SC-07b; ST-04 |
| Outer catch phân loại sai RC-NS vì dựa vào `$phase` (blocker Rev 02) | Marker `$detached`/`ReceiveCount` (spec §2.4, §3.1); SC-07a, SC-07b; ST-08; A17, A19–A21 |
| Tuyên bố cleanup sai | RQ-15/RQ-17; A18/A21; RC-02…RC-07 |
| Double-dispose | RQ-06; A20; ST-04 |
| Retry Stop vô hạn | RQ-16 (tối đa 4 lần thử, terminal `Failed`); A22; ST-05 |
| Lỗi Stop lẫn với lỗi worker/Receive | `StopFaults` tách riêng; A23 |
| Thông báo tiến độ đè kết quả | D-2; A09/A11 |
| Lệch hành vi đường thành công | IF-01, RC-01, RG-01…RG-03 so với run baseline |
| Harness tự gây lỗi | P3; ThrowBare; canary timer; G0-3 |
| Proxy timer khác timer thật | Chỉ dùng cho SC-05a/b; ghi giới hạn |
| Kỳ vọng red source-predicted sai | G0-3 dừng trước khi sửa production |
| Cloud session không kiểm được runtime | Founder chạy; Lead chỉ ghi EXECUTION_VERIFIED sau khi đối chiếu manifest |

## 5. Hoàn tác

Implementation là một commit trên `App/Defaults.UI.ps1` (cộng index). Hoàn tác bằng `git revert <commit>` qua PR. Không thay đổi dữ liệu máy, registry hay cấu hình người dùng.

## 6. Ước lượng

| Hạng mục | Số |
|---|---|
| Runtime process test | 32 |
| Red run | 30 test × 3 = 90 process |
| Green run | 32 test × 3 = 96 process |
| Static check | 8 (ST-01…ST-08) |
| CI / workflow check | 7 (CI-01…CI-07) |
| Diff production dự kiến | 80–130 dòng trong một tệp |
