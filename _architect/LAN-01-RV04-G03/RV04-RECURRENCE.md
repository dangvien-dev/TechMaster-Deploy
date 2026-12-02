# RV04 — Recurrence check (giai đoạn thiết kế, Revision 01)

Workstream LAN-01, batch RV04 (thiết kế). Baseline: main `1b50a026707c017a3aaadfe8709ba1008d1f9144`. Người kiểm: Claude Code (Lead tự kiểm, chưa có review độc lập). Ngày 02/12/2026. Kiểm tĩnh, không chạy runtime. Rev 01 cập nhật sau Architect review directive "PR #33 / RV04 REVISION 01".

## 1. Đối chiếu với chuỗi Lesson → Rule → Checklist hiện có

| Lesson | Rule / Checklist | Áp dụng cho RV04 | Kết quả |
|---|---|---|---|
| [LL-LAN-004](../LESSONS_LEARNED.md) | [PR-LAN-004](../PROCESS_RULES.md#pr-lan-004) / [PC-LAN-004](../PREVENTION_CHECKLIST.md#pc-lan-004) | Tách test hiện có, test sẽ chạy, gap; ghi rõ đóng cửa sổ khi job chạy, giải phóng worker | **PASS (thiết kế)**: [TEST-MATRIX](RV04-TEST-MATRIX.md) §4–§9 tách IN-FLIGHT / FINAL / Receive-cleanup / outer guard / hồi quy / ngoài phạm vi. Giải phóng worker có bảng RC riêng (spec §2.4). G-04 và đóng khi đang chạy ghi UNVERIFIED |
| [LL-LAN-005](../LESSONS_LEARNED.md) | [PR-LAN-005](../PROCESS_RULES.md#pr-lan-005) | Hồ sơ trong Git, ghim SHA | **PASS**: baseline và blob ghim trong spec; [SHA256SUMS.txt](SHA256SUMS.txt) phủ mọi tệp khác trong thư mục |
| Caveat Step 5 (gói thiếu stdout/stderr và manifest) | Handoff main, Step 5 | Gói evidence RV04 | **Đưa vào yêu cầu**: TEST-MATRIX §1 "Gói evidence"; ACCEPTANCE §3 |
| Nhận xét Architect: L150/L157 đánh giá riêng | Recurrence-Check G-03 | Spec/test/acceptance | **PASS**: spec §2.1/§2.2; TEST-MATRIX §4/§5; ACCEPTANCE AC-04/AC-05 và §4 tách verdict |
| Harness ghim số dòng 150 (README G-03 §10) | — | Anchor sau sửa | **Đưa vào yêu cầu**: spec §8, AC-19 (AST, fail-closed) |
| Architect Rev 01 R1: không tuyên bố cleanup khi chưa có bằng chứng; không owner dispose thứ hai | — | Receive/cleanup | **Đưa vào yêu cầu**: spec §1.2, §2.4, RQ-06, RQ-15; A17/A18/A20; AC-06, AC-15 |
| Architect Rev 01 R4: baseline-red phải tái hiện được | — | Gate G0-3 | **Đưa vào yêu cầu**: TEST-MATRIX §3 (RED-B / RED-I / GUARD / N/A); AC-22. RED-I không được tính là tái hiện lỗi |

## 2. Kiểm tính nhất quán Spec ↔ Test ↔ Acceptance ↔ Plan (R4)

Lead tự kiểm tĩnh trên bản Rev 01. Kiểm bằng cách đọc lại và đếm chéo; không có công cụ tự động.

| Kiểm tra | Kết quả |
|---|---|
| 16/16 RQ có ít nhất một test và một AC | **PASS**: [ACCEPTANCE §5](RV04-ACCEPTANCE.md#5-truy-vết-rq--test--acceptance) |
| Mọi test ID dùng trong ACCEPTANCE/PLAN đều có trong TEST-MATRIX (IF-01…06, FN-01…06, RC-01…06, SC-01…04, SC-05a/b, SC-06…08, RG-01…09) | **PASS** |
| Mọi assertion A01–A20 được định nghĩa ở TEST-MATRIX §2 và có RQ | **PASS** |
| Số kịch bản: spec/plan/test khớp (30 green, 29 red) | **PASS** |
| D-1…D-6 khớp giữa spec §9, plan §1/P7/P8 và acceptance G0-1/G0-2/AC-01 | **PASS**: D-4 OPEN ở cả ba; D-5 không bump ở cả ba |
| L157 không được ghi runtime-confirmed ở bất kỳ tài liệu nào | **PASS**: spec §2.2, TEST-MATRIX §5 ghi "dự đoán từ source"; ACCEPTANCE §4 giữ UNVERIFIED |
| G-03 không được ghi closed | **PASS**: mọi tài liệu ghi OPEN |
| CI xanh không được dùng thay runtime evidence | **PASS**: ACCEPTANCE AC-17, §3; PLAN P9; TEST-MATRIX đầu tệp |
| Mỗi kỳ vọng baseline có phân loại và mức tin cậy | **PASS**: TEST-MATRIX §3–§8. IF-02…06 đã quan sát ở G-03; các RED-B khác là dự đoán từ source, chỉ được xác nhận tại G0-3 |

## 3. Quét tĩnh: mẫu tương tự trong các DispatcherTimer khác

`grep -n "New-DeployTimer" App/*.ps1` (trừ định nghĩa và test). Chỉ quét để ghi nhận; **không** sửa và **không** mở rộng phạm vi RV04.

| Tệp:dòng | Gọi UI **trước** `Stop()`/kiểm tra hoàn tất, ngoài `try` (mẫu G-03)? | `Stop()` trước khi `Job=$null`, ngoài try (mẫu S-5)? | UI trong catch/finally không best-effort (mẫu S-1/S-2)? |
|---|---|---|---|
| `App/Defaults.UI.ps1:146` | **Có** (L150) — G-03 | Có (L152) — RV04 xử lý | Có (L177–180) — RV04 xử lý |
| `App/LanAccounts.UI.ps1:79` | Không (L82 return khi chưa xong) | Có (L83) | Có (L93 catch `Set-DeployNotice`; L94 finally `Set-DeployLanAccountsBusy` + `Set-DeployLanAccountsView`) |
| `App/LanConnect.UI.ps1:57` | Không | Có (L61) | Có (L66 `Set-DeployNotice` trong catch) |
| `App/LanShare.UI.ps1:101` | Không | Có (L105) | Có (L112 catch; L113 finally `Set-DeployShareBusy`) |
| `App/NetworkRun.UI.ps1:83` | Không | Có (L87) | Có (L99 catch; L100 finally `Set-DeployNetworkRunBusy`) |
| `App/PrinterConnect.UI.ps1:129` | Không | Có (L133) | Có (L135 catch, L136–138 finally) |
| `App/TechMaster-Deploy.ps1:68/183/390/402`, `App/Update-App.ps1:89`, `App/Update-UI.ps1:44`, `App/Update.Notifications.UI.ps1:57`, `App/AV.Repair.UI.ps1:52`, `App/BasicApps.ps1:28` | Không kiểm (timer cửa sổ chính / Update Engine, ngoài phạm vi) | Không kiểm | Không kiểm |

Kết luận:

- Mẫu G-03 (lời gọi UI trước hoàn tất, ngoài try) **chỉ thấy ở `Defaults.UI.ps1`** trong 6 timer job-polling của các cửa sổ công cụ.
- Mẫu S-5 (`Stop()` trước `Job=$null`) và mẫu thứ cấp S-1/S-2 có ở cả 6. Trong thực tế `DispatcherTimer.Stop()` hầu như không ném, nên S-5 là rủi ro lý thuyết.
- Đây là **ứng viên finding riêng** cho Architect; RV04 không xử lý.

## 4. Candidate / out-of-scope (giữ nguyên trạng thái)

| ID | Nội dung | Trạng thái |
|---|---|---|
| O-1 | L155 `Set-DeployDefaultsView` ném sau Receive → báo sai kết quả như L157 | **Candidate / out-of-scope** (D-6). Không đặc tả, không test trong RV04 |
| O-2 | Mẫu S-1/S-2/S-5 ở 5 timer khác (§3) | Candidate, chờ Architect |
| O-3 | `Pipeline.Dispose` ném → `Space.Dispose` không chạy; ngoại lệ gốc bị thay (Wpf.Runtime.ps1:300) | Đã ghi ở handoff; ngoài phạm vi. RC-05/RC-06 chỉ quan sát và ghi residual |

## 5. Bài học đề xuất (chưa áp dụng)

| ID đề xuất | Bài học | Rule đề xuất | Checklist đề xuất |
|---|---|---|---|
| LL-LAN-008 (đề xuất) | Ngoại lệ thoát khỏi `DispatcherTimer.Tick` làm timer ngừng lên lịch lại mà `IsEnabled` vẫn `True`. Một lời gọi UI ngoài `try` trước bước hoàn tất có thể khóa vòng đời worker | Tick handler polling worker phải có outer guard. Lời gọi UI trong tick phải được cô lập theo pha. Detach Job → Stop → Receive đúng một lần; không tuyên bố cleanup khi chưa có bằng chứng | Với mỗi tick mới hoặc tick bị sửa: liệt kê lời gọi UI trước hoàn tất; chỉ ra try bao nó; có test tiêm lỗi riêng cho từng site |

Theo Architect Rev 01 R5: **không** thêm LL-LAN-008 vào `LESSONS_LEARNED.md`, `PROCESS_RULES.md` hay `PREVENTION_CHECKLIST.md`. Đề xuất chỉ nằm trong tệp này. Rev 01 không sửa ba tệp đó.

## 6. Kiểm lại finding cũ trong phạm vi thay đổi

| Finding | Trạng thái trước | Sau Rev 01 (thiết kế) |
|---|---|---|
| G-03 (L150) | CONFIRMED / OPEN | Đặc tả remediation; **vẫn OPEN** |
| L157 | UNVERIFIED | Đặc tả và test riêng; **vẫn UNVERIFIED** |
| G-04 (I/O treo) | UNVERIFIED | Không đổi, ngoài phạm vi |
| G-09 | UNVERIFIED | Không đổi, ngoài phạm vi |
| F-01/F-02/O-01 (B00-R01) | ACCEPT / CLOSE (source) | Không bị ảnh hưởng. RV04 không đổi caller của `Defaults.UI.ps1`; caller production duy nhất trong `AppsCallSites` vẫn là `Defaults.UI.ps1:103` (worker literal) theo R7. Sau implementation cần kiểm lại số dòng này vì tệp đổi |
| Rủi ro Dispose Pipeline (O-3) | Ghi riêng ở handoff | Không đổi, ngoài phạm vi |
