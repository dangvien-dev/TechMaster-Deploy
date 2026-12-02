# RV04 — Recurrence check (giai đoạn thiết kế, Revision 03)

Workstream LAN-01, batch RV04 (thiết kế). Baseline: main `1b50a026707c017a3aaadfe8709ba1008d1f9144`. Người kiểm: Claude Code (Lead tự kiểm, chưa có review độc lập). Ngày 02/12/2026. Kiểm tĩnh, không chạy runtime.

Rev 02 cập nhật sau "ARCHITECT DIRECTIVE — RV04 REVISION 02 / PR #33". Rev 03 cập nhật sau review của Architect trên head `1443de6` (REQUEST CHANGES, blocker RC-NS/SC-07 của Rev 02).

## 1. Đối chiếu với chuỗi Lesson → Rule → Checklist và yêu cầu review

| Nguồn | Áp dụng cho RV04 | Kết quả |
|---|---|---|
| [LL-LAN-004](../LESSONS_LEARNED.md) / [PR-LAN-004](../PROCESS_RULES.md#pr-lan-004) / [PC-LAN-004](../PREVENTION_CHECKLIST.md#pc-lan-004) | Tách test hiện có, test sẽ chạy, gap; đóng cửa sổ khi job chạy; giải phóng worker | **PASS (thiết kế)**. [TEST-MATRIX](RV04-TEST-MATRIX.md) §1 tách runtime / static / CI. §5 liệt kê 32 runtime test theo ID. Giải phóng worker có bảng RC và `CleanupState` (spec §2.4). G-04 ghi UNVERIFIED |
| [LL-LAN-005](../LESSONS_LEARNED.md) / [PR-LAN-005](../PROCESS_RULES.md#pr-lan-005) | Hồ sơ trong Git, ghim SHA | **PASS**: baseline và blob ghim trong spec; [SHA256SUMS.txt](SHA256SUMS.txt) phủ mọi tệp khác |
| Caveat Step 5 (gói thiếu stdout/stderr và manifest) | Gói evidence RV04 | **Đưa vào yêu cầu**: TEST-MATRIX §2; ACCEPTANCE §3 |
| Architect: L150/L157 đánh giá riêng | Spec / test / acceptance | **PASS**: spec §2.1/§2.2; TEST-MATRIX §5.1/§5.2; ACCEPTANCE AC-04/AC-05, §4 |
| Harness G-03 ghim số dòng 150 | Anchor sau sửa | **Đưa vào yêu cầu**: spec §9; ST-01; AC-19 |
| Rev 02 R1 — RC-B / Orphan | Proxy-only vs reachable; chứng minh `IsCompleted` đơn điệu; vòng đời `Orphan`; không retry/dispose; cleanup không xác nhận | **Đưa vào yêu cầu**: spec §2.5 (lập luận + nguồn, tương đương 5.1 UNVERIFIED), §2.6, RQ-17, RQ-18; A19, A21; AC-24 |
| Rev 02 R2 — Stop | Retry có giới hạn, terminal, hiển thị, Close vẫn hoạt động, tách lỗi | **Đưa vào yêu cầu**: spec §3.2; RQ-16; A22, A23; SC-05a/b; ST-05; AC-23; D-8, D-9 OPEN |
| Rev 02 R3 — Dispose | Tách Pipeline.Dispose / Runspace.Dispose; residual khi Runspace không dispose | **Đưa vào yêu cầu**: spec §2.4 (RC-D1, RC-D2), §8 (O-3); RC-05, RC-06, RC-07; không đánh giá cleanup success |
| Rev 02 R4 — Baseline | Mỗi RED-B có cơ sở; không nâng nhãn; RED-I không tính; G0-3 dừng | **Đưa vào yêu cầu**: TEST-MATRIX §4, §5 (cột "Cơ sở"), §5.6; ACCEPTANCE §1 (danh sách ID), §3 |
| Rev 02 R5 — Số lượng | Danh sách test theo ID; tách loại; tổng khớp | **PASS** (số Rev 03): 32 runtime, 8 static, 7 CI; red 90, green 96 process, kiểm bằng script (§2) |
| Rev 02 R6 — Nhất quán và manifest | RQ → Test → Assertion → AC; ID và lớp baseline giữa các tài liệu | **PASS**: script §2, 0 finding |
| Rev 03 — blocker RC-NS/SC-07 (Rev 02) | Phân biệt "đã vào `Complete`" với "Receive đã được gọi"; hai nhánh `ReceiveCount=0`/`1`; không Receive/dispose từ outer catch | **Đưa vào yêu cầu**: spec §2.4 (marker `$detached`, `ReceiveCount`; RC-NS, RC-CE), §2.6, §3.1, §6; RQ-14/15/17/18; A02, A17, A19–A21; SC-07a, SC-07b; ST-08; AC-07, AC-24. Script nhóm 10 |

## 2. Kiểm nhất quán tự động (R6)

Script [check_rv04_consistency.py](check_rv04_consistency.py): Python, chỉ đọc 6 tệp Markdown trong thư mục, không chạy production.

| # | Kiểm tra |
|---|---|
| 1 | Runtime test: các dòng đánh số liên tục 1…N; ID không trùng; mỗi test có lớp baseline; mỗi RED-B có cơ sở `runtime-confirmed` hoặc `source-predicted` |
| 2 | Số lượng: runtime = 32, static = 8, CI = 7. Mọi cụm "`n` test × 3 = `m` process" và mọi "`m` process" trong Test Matrix / Acceptance / Plan / README khớp red (30 × 3 = 90) hoặc green (32 × 3 = 96) |
| 3 | Mọi ID test (`IF`/`FN`/`RC`/`SC`/`RG`/`ST`/`CI`) được nhắc trong 6 tệp đều được định nghĩa |
| 4 | A01–A23 được định nghĩa đủ; mọi assertion được nhắc đều tồn tại |
| 5 | RQ-01…RQ-18 có trong spec. Mỗi RQ có dòng truy vết với test, assertion và AC |
| 6 | Mọi `AC-xx` được nhắc đều được định nghĩa |
| 7 | TEST-MATRIX §5.6 và danh sách G0-3 trong ACCEPTANCE trùng khớp với lớp baseline của từng dòng test |
| 8 | Không có câu tuyên bố đóng G-03, và không có câu nâng L157 lên mức đã quan sát runtime (trừ câu phủ định) |
| 9 | D-1…D-9: trạng thái giống nhau giữa spec §10 và README |
| 10 | Rev 03: hàng SC-07a (Receive 0; `NotStarted`, Held, `Unresolved`) và SC-07b (Receive 1; `Succeeded`, `OwnerCompleted`, `Orphan` `$null`); code block spec §6 không phân nhánh theo `$phase`, có `$detached` sau `$state.Job=$null`, `ReceiveCount = 1` là câu lệnh ngay trước lời gọi Receive duy nhất; trace RQ-14/15/17/18 phủ cả hai test. Nhóm 3: ID đã đổi tên chỉ được nhắc trên dòng ghi rõ "Rev 02" |

Kết quả trên bản Rev 03: `runtime=32 static=8 ci=7 total=47 red=30x3=90 green=32x3=96`, `findings: 0`. (Rev 02: tổng 45, green 31 × 3.) Lệnh và môi trường ghi trong [README](README.md#test-và-kiểm-tra).

Trong lúc soạn Rev 02, lần chạy đầu của script tìm ra các lỗi thật đã được sửa:

- Cơ sở của FN-05 không được nhận diện vì có dấu chấm ngay sau nhãn.
- Còn tham chiếu tới ID hồi quy cũ của Rev 01.
- README chưa cập nhật D-7…D-9.

## 3. Quét tĩnh: mẫu tương tự trong các DispatcherTimer khác

`grep -n "New-DeployTimer" App/*.ps1` (trừ định nghĩa và test). Chỉ ghi nhận; **không** sửa, **không** mở rộng phạm vi RV04.

| Tệp:dòng | UI trước hoàn tất, ngoài `try` (mẫu G-03)? | `Stop()` trước `Job=$null` (S-5)? | UI trong catch/finally không best-effort (S-1/S-2)? |
|---|---|---|---|
| `App/Defaults.UI.ps1:146` | **Có** (L150) — G-03 | Có (L152) — RV04 xử lý | Có (L177–180) — RV04 xử lý |
| `App/LanAccounts.UI.ps1:79` | Không | Có (L83) | Có (L93, L94) |
| `App/LanConnect.UI.ps1:57` | Không | Có (L61) | Có (L66) |
| `App/LanShare.UI.ps1:101` | Không | Có (L105) | Có (L112, L113) |
| `App/NetworkRun.UI.ps1:83` | Không | Có (L87) | Có (L99, L100) |
| `App/PrinterConnect.UI.ps1:129` | Không | Có (L133) | Có (L135, L136–138) |
| Timer cửa sổ chính / Update Engine (`TechMaster-Deploy.ps1`, `Update-*.ps1`, `AV.Repair.UI.ps1`, `BasicApps.ps1`) | Không kiểm (ngoài phạm vi) | Không kiểm | Không kiểm |

Kết luận: mẫu G-03 chỉ thấy ở `Defaults.UI.ps1`. Mẫu S-5 và S-1/S-2 có ở cả 6 timer job-polling. Đây là candidate O-2 cho Architect; RV04 không xử lý.

## 4. Candidate / residual (giữ nguyên trạng thái)

| ID | Nội dung | Trạng thái |
|---|---|---|
| O-1 | L155 `Set-DeployDefaultsView` ném sau Receive → báo sai kết quả | **Candidate / out-of-scope** (D-6). Không đặc tả, không test trong RV04 |
| O-2 | Mẫu S-1/S-2/S-5 ở 5 timer khác (§3) | Candidate, chờ Architect |
| O-3 | `Pipeline.Dispose` ném → `Space.Dispose` không chạy; ngoại lệ gốc bị thay (`Wpf.Runtime.ps1:300`) | Residual đã ghi ở handoff; ngoài phạm vi. RV04 chỉ đánh dấu `CleanupState=Unresolved`, không đánh giá cleanup success |
| R-STOP | `Closed` (L195) gọi `Timer.Stop()` ném → `Timer.Tag` không được xóa; tick no-op | Residual mới (Rev 02); `Closed` ngoài phạm vi |
| `AsyncResult` 5.1 | Tương đương giữa PowerShell mã nguồn mở và Windows PowerShell 5.1 về `IsCompleted` đơn điệu | UNVERIFIED (spec §2.5) |

## 5. Bài học đề xuất (chưa áp dụng)

| ID đề xuất | Bài học | Rule đề xuất | Checklist đề xuất |
|---|---|---|---|
| LL-LAN-008 (đề xuất) | Ngoại lệ thoát khỏi `DispatcherTimer.Tick` làm timer ngừng lên lịch lại mà `IsEnabled` vẫn `True`. Lời gọi UI ngoài `try` trước bước hoàn tất có thể khóa vòng đời worker | Tick polling worker phải có outer guard; cô lập lời gọi UI theo pha; Detach → Stop (có giới hạn) → Receive đúng một lần; không tuyên bố cleanup khi chưa quan sát | Với mỗi tick mới hoặc tick bị sửa: liệt kê lời gọi UI trước hoàn tất; chỉ ra try bao nó; có test tiêm lỗi riêng cho từng site |

Theo Architect Rev 01 R5 và Rev 02: **không** thêm LL-LAN-008 vào `LESSONS_LEARNED.md`, `PROCESS_RULES.md` hay `PREVENTION_CHECKLIST.md`. Rev 02 không sửa ba tệp đó.

## 6. Kiểm lại finding cũ trong phạm vi thay đổi

| Finding | Trạng thái trước | Sau Rev 03 (thiết kế) |
|---|---|---|
| G-03 (L150) | CONFIRMED / OPEN | **Vẫn OPEN** |
| L157 | UNVERIFIED | **Vẫn UNVERIFIED** (source-predicted) |
| G-04, G-09 | UNVERIFIED | Không đổi, ngoài phạm vi |
| F-01/F-02/O-01 (B00-R01) | ACCEPT / CLOSE (source) | Không bị ảnh hưởng. Caller production duy nhất trong `AppsCallSites` vẫn là `Defaults.UI.ps1:103` (worker literal) theo R7. Sau implementation cần kiểm lại số dòng |
| O-3 | Ghi riêng ở handoff | Không đổi; RV04 chỉ phân loại `Unresolved` |
