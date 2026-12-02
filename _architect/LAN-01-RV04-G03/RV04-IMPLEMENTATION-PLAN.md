# RV04 — Implementation plan

**Trạng thái: DRAFT — Revision 01. Không thực hiện bước nào ở đây trước khi có G0-1 (Architect duyệt spec) và G0-2 (chỉ thị triển khai của Founder). Gate 0 chưa mở.** Xem [RV04-ACCEPTANCE](RV04-ACCEPTANCE.md) §1.

## 1. Nguyên tắc

- Test-first: harness RV04 phải tái hiện các ca RED-B và giữ GUARD PASS trên baseline (G0-3) trước khi sửa production.
- Một PR riêng cho implementation, Draft, nhánh mới từ main mới nhất. Không commit main, không merge.
- Không đổi `Wpf.Runtime.ps1`, `Defaults.Core.ps1`, Update Engine, Worker Runspace hay bảo mật. Không thêm cleanup owner thứ hai. Không nới assertion.
- Không bump `version.txt` khi chưa có Founder approval (D-5). Không ghi logger dùng chung (D-3). Không thêm test CI khi D-4 còn OPEN.
- Lead (cloud/Linux) không có Windows PowerShell 5.1 / WPF. Mọi bước runtime do **Founder chạy trên máy Windows thật** theo lệnh chính xác (CLAUDE.md §2). Lead đối chiếu SHA-256 với manifest rồi mới ghi bằng chứng.

## 2. Các bước

| # | Bước | Đầu ra | Ai | Cổng |
|---|---|---|---|---|
| P1 | Tạo nhánh implementation từ main mới nhất; ghi base SHA và SHA-256 `Defaults.UI.ps1`/`Wpf.Runtime.ps1` | `environment` trong hồ sơ | Lead | G0-2 |
| P2 | Viết `Harness-RV04.ps1` + `Run-RV04.ps1` dưới `_architect/LAN-01-RV04-G03/`, dựa trên harness G-03. (a) Anchor AST, fail-closed. (b) Tiêm FINAL, SC-*, RG-01…03. (c) Proxy work cho RC-02…RC-06 và proxy timer cho SC-05a/b, tất cả gọi `Receive-DeployWork` production không sửa. (d) Assertion A01–A20 và phân loại RED-B / RED-I / GUARD / N/A. (e) stdout/stderr + `SHA256SUMS.txt` toàn gói. Không sửa harness G-03 gốc | Script + TEST-PLAN có tiêu chí ghi trước khi chạy | Lead | — |
| P3 | Architect review tĩnh harness: synthetic worker/proxy, không side effect, production read-only, proxy không thay hàm production nào ngoài các điểm tiêm đã liệt kê | Ghi nhận review | Architect | Trước P4 |
| P4 | **Red run trên baseline** (Founder, Windows thật): 29 kịch bản × 3 | Gói `Evidence/red-<UTC>/` | Founder chạy, Lead đối chiếu | G0-3 |
| P5 | Sửa `App/Defaults.UI.ps1` theo spec §3, §4, §6: hàm trợ giúp private; tick có pha và outer guard; IN-FLIGHT/FINAL bọc riêng; Detach → Stop → Receive; ghi `ReceiveOutcome`; Enable từng control. UTF-8 BOM + LF | Commit implementation | Lead | Sau P4 đạt G0-3 |
| P6 | Kiểm tĩnh trên Linux: encoding BOM/LF, `grep` RQ-13, diff phạm vi, không có `Dispose` mới trong `Defaults.UI.ps1`. AST parse PS 5.1 do Founder chạy hoặc do CI | Log | Lead / CI | — |
| P7 | Test tick trong CI: **không làm** khi D-4 còn OPEN | — | — | D-4 |
| P8 | `App/Build-UpdateIndex.ps1` cập nhật `update-source.json`; `-Check` PASS. `version.txt`/`CHANGELOG.md`/`PROGRESS.md` **chỉ** khi Founder phê duyệt riêng (D-5) | Commit index | Lead (CI kiểm) | D-5 |
| P9 | Push, Draft PR, CI `Windows WPF validation` trên head; ghi run ID + SHA. CI không phải bằng chứng runtime | Run ID + SHA | Lead | — |
| P10 | **Green run** (Founder, Windows thật) trên đúng execution commit: 30 kịch bản × 3 | Gói `Evidence/green-<UTC>/` | Founder chạy, Lead đối chiếu | — |
| P11 | Báo cáo: Finding Resolution Matrix G-03 / L157 **tách riêng**, bảng RC (R1), coverage matrix (PR-LAN-004), recurrence, site map, manifest | Hồ sơ | Lead | — |
| P12 | Architect review độc lập trên đúng head; quyết định G-03 / L157 | Review | Architect | Không tự đóng |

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
| Outer guard che lỗi thật | RQ-13/RQ-14: luôn ghi `TickFaults` + hiển thị một lần; AC-03, A15 |
| Đổi thứ tự Detach/Stop làm Receive hai lần hoặc không lần nào | A02/A20 trên mọi ca; SC-05a/b, SC-06, SC-07 |
| Tuyên bố cleanup sai khi Receive lỗi | RQ-15; A17/A18; RC-02…RC-06 |
| Double-dispose | RQ-06; A20 đếm Dispose ngoài `Receive-DeployWork` |
| Thông báo tiến độ đè thông báo kết quả | D-2; A09/A11 |
| Lệch hành vi đường thành công | IF-01, RC-01 so trực tiếp với run baseline (A09, A11, A14) |
| Harness tự gây lỗi | P3 review; ThrowBare; canary timer; red run phải khớp G-03 |
| Proxy timer khác timer thật | Chỉ dùng cho SC-05a/b; ghi giới hạn trong evidence; không dùng để kết luận cơ chế re-arm |
| Kỳ vọng red dự đoán từ source sai | G0-3 dừng trước khi sửa production và báo Architect |
| Cloud session không kiểm được runtime | Founder chạy; Lead chỉ ghi EXECUTION_VERIFIED sau khi đối chiếu manifest |

## 5. Hoàn tác

Implementation là một commit trên `App/Defaults.UI.ps1` (cộng index). Hoàn tác bằng `git revert <commit>` qua PR. Không có thay đổi dữ liệu máy, registry hay cấu hình người dùng.

## 6. Ước lượng

- Diff production dự kiến 60–100 dòng trong một tệp.
- Harness RV04: mở rộng từ harness G-03, thêm proxy work/timer.
- Hai lượt chạy của Founder: red 87 process (29 kịch bản × 3), green 90 process (30 × 3).
