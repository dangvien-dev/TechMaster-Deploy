# RV04 — Implementation plan

**Trạng thái: DRAFT. Không thực hiện bước nào ở đây trước khi có G0-1 (Architect duyệt spec) và G0-2 (chỉ thị triển khai của Founder).** Xem [RV04-ACCEPTANCE](RV04-ACCEPTANCE.md) §1.

## 1. Nguyên tắc

- Test-first: harness RV04 phải tái hiện red trên baseline trước khi sửa production.
- Một PR riêng cho implementation, Draft, nhánh mới từ main mới nhất. Không commit main, không merge.
- Không đổi `Wpf.Runtime.ps1`, `Defaults.Core.ps1`, Update Engine, Worker Runspace hay bảo mật. Không nới assertion.
- Lead (cloud/Linux) không có Windows PowerShell 5.1 / WPF. Mọi bước runtime do **Founder chạy trên máy Windows thật** theo lệnh chính xác (CLAUDE.md §2). Lead đối chiếu SHA-256 với manifest rồi mới ghi bằng chứng.

## 2. Các bước

| # | Bước | Đầu ra | Ai | Cổng |
|---|---|---|---|---|
| P1 | Tạo nhánh `claude/lan-01-rv04-g03-impl` từ main mới nhất; ghi base SHA và SHA-256 `Defaults.UI.ps1`/`Wpf.Runtime.ps1` | `environment` trong hồ sơ | Lead | G0-2 |
| P2 | Viết `Harness-RV04.ps1` + `Run-RV04.ps1` dưới `_architect/LAN-01-RV04-G03/`, dựa trên harness G-03: (a) anchor bằng AST (2 lời gọi, fail-closed); (b) thêm tiêm FINAL, SC-*, RG-01…03; (c) assertion A01–A16; (d) ghi stdout/stderr + `SHA256SUMS.txt` toàn gói. Không sửa harness G-03 gốc | Script + TEST-PLAN có tiêu chí ghi trước khi chạy | Lead | — |
| P3 | Review tĩnh harness với Architect (an toàn: synthetic worker, không side effect, production read-only) | Ghi nhận review | Architect | Trước P4 |
| P4 | **Red run trên baseline** (Founder, Windows thật) | Gói `Evidence/red-<UTC>/` | Founder chạy, Lead đối chiếu | G0-3 |
| P5 | Sửa `App/Defaults.UI.ps1` theo spec §3, §5: hàm trợ giúp private, tick có outer guard, IN-FLIGHT/FINAL bọc riêng, detach→Stop→Receive, Enable từng control. UTF-8 BOM + LF | Commit implementation | Lead | Sau P4 red đúng kỳ vọng |
| P6 | Kiểm tĩnh trên Linux: encoding BOM/LF, `grep` RQ-13, diff phạm vi. AST parse PS 5.1 do Founder chạy hoặc do CI | Log | Lead / CI | — |
| P7 | Nếu D-4 = có: thêm ca tick tối thiểu (IF-02, FN-01, Control) vào `App/Test-DefaultsWpf.ps1` hoặc tệp test mới có trong workflow; assertion giống harness | Test CI | Lead | D-4 |
| P8 | `App/Build-UpdateIndex.ps1` cập nhật `update-source.json`; `-Check` PASS. Nếu D-5 = có: `version.txt`, `CHANGELOG.md`, `PROGRESS.md` | Commit metadata | Lead (CI kiểm) | D-5 |
| P9 | Push, mở Draft PR, CI `Windows WPF validation` success trên head | Run ID + SHA | Lead | — |
| P10 | **Green run** (Founder, Windows thật) trên đúng execution commit | Gói `Evidence/green-<UTC>/` | Founder chạy, Lead đối chiếu | — |
| P11 | Báo cáo: Finding Resolution Matrix G-03 / L157 **tách riêng**, coverage matrix (PR-LAN-004), recurrence, site map, manifest | Hồ sơ | Lead | — |
| P12 | Architect review độc lập trên đúng head; quyết định G-03 / L157 | Review | Architect | Không tự đóng |

## 3. Lệnh dự kiến cho Founder (P4/P10; lệnh cuối cùng sẽ được ghi trong TEST-PLAN khi harness tồn tại)

Chạy trên máy Windows thật, **PowerShell 5.1 thường (không Administrator)**, thư mục gốc repo đã checkout đúng commit. Harness chỉ tạo cửa sổ test và worker giả lập, không đổi cấu hình máy; nó ghi tệp vào thư mục `Evidence/` của repo.

```bash
git fetch origin && git checkout --detach <execution-commit>
```

```bash
powershell -NoProfile -ExecutionPolicy Bypass -File _architect\LAN-01-RV04-G03\Run-RV04.ps1 -Label red
```

Gửi lại: toàn bộ thư mục `_architect/LAN-01-RV04-G03/Evidence/<label>-<UTC>/` (zip), kèm SHA-256 của tệp zip:

```bash
powershell.exe -NoProfile -Command "Get-FileHash -Algorithm SHA256 .\rv04-evidence.zip"
```

## 4. Rủi ro và giảm thiểu

| Rủi ro | Giảm thiểu |
|---|---|
| Outer guard che lỗi thật | RQ-13/RQ-14: luôn ghi `TickFaults` + hiển thị một lần; AC-03, A15 |
| Đổi thứ tự detach/Stop làm Receive hai lần hoặc không lần nào | A02 trên mọi ca, SC-05/SC-06 |
| Thông báo tiến độ đè thông báo kết quả | D-2: ghi chú phụ, giữ `r.Kind`; A09/A11 |
| Lệch hành vi đường thành công | IF-01 so trực tiếp với run baseline (A09, A11, A14) |
| Harness tự gây lỗi | P3 review; ThrowBare; canary timer; red run phải khớp G-03 |
| Cloud session không kiểm được runtime | Founder chạy; Lead chỉ ghi EXECUTION_VERIFIED sau khi đối chiếu manifest |

## 5. Hoàn tác

Implementation là một commit trên `App/Defaults.UI.ps1` (+ index/metadata). Hoàn tác bằng `git revert <commit>` qua PR. Không có thay đổi dữ liệu máy, registry hay cấu hình người dùng.

## 6. Ước lượng

Diff production dự kiến khoảng 40–70 dòng trong một tệp. Harness RV04: mở rộng từ harness G-03. Cần 2 lượt chạy của Founder (red, green), mỗi lượt 21 kịch bản (IF 6, FN 6, SC 6, RG 3) × 3 lần = 63 process.
