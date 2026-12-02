# RV04 — Recurrence check (giai đoạn thiết kế)

Workstream LAN-01, batch RV04 (thiết kế). Baseline: main `1b50a026707c017a3aaadfe8709ba1008d1f9144`. Người kiểm: Claude Code (Lead tự kiểm, chưa có review độc lập). Ngày 02/12/2026. Kiểm tĩnh, không chạy runtime.

## 1. Đối chiếu với chuỗi Lesson → Rule → Checklist hiện có

| Lesson | Rule / Checklist | Áp dụng cho RV04 | Kết quả |
|---|---|---|---|
| [LL-LAN-004](../LESSONS_LEARNED.md) | [PR-LAN-004](../PROCESS_RULES.md#pr-lan-004) / [PC-LAN-004](../PREVENTION_CHECKLIST.md#pc-lan-004) | Tách test hiện có, test sẽ chạy, gap; ghi rõ đóng cửa sổ khi job chạy, giải phóng worker | **PASS (thiết kế)**: [TEST-MATRIX](RV04-TEST-MATRIX.md) §3–§7 tách IN-FLIGHT/FINAL/thứ cấp/hồi quy/ngoài phạm vi; G-04 và đóng khi đang chạy ghi UNVERIFIED |
| [LL-LAN-005](../LESSONS_LEARNED.md) | [PR-LAN-005](../PROCESS_RULES.md#pr-lan-005) | Hồ sơ trong Git, ghim SHA | **PASS**: thư mục này, baseline và blob ghim trong spec; [SHA256SUMS.txt](SHA256SUMS.txt) |
| Caveat Step 5 (gói thiếu stdout/stderr và manifest) | Handoff main, Step 5 | Gói evidence RV04 | **Đưa vào yêu cầu**: TEST-MATRIX §1 "Gói evidence"; ACCEPTANCE §3 |
| Nhận xét Architect: L150/L157 đánh giá riêng | Recurrence-Check G-03 | Spec/test/acceptance | **PASS**: spec §2.1/§2.2, TEST-MATRIX §3/§4, ACCEPTANCE AC-04/AC-05 và §4 tách verdict |
| Harness ghim số dòng 150 (README G-03 §10) | — | Anchor sau sửa | **Đưa vào yêu cầu**: spec §7, AC-16 (AST, fail-closed) |

## 2. Quét tĩnh: mẫu tương tự trong các DispatcherTimer khác

`grep -n "New-DeployTimer" App/*.ps1` (trừ định nghĩa và test). Chỉ quét để ghi nhận; **không** sửa và **không** mở rộng phạm vi RV04.

| Tệp:dòng | Gọi UI **trước** `Stop()`/kiểm tra hoàn tất, ngoài `try` (mẫu G-03)? | UI trong catch/finally không best-effort (mẫu S-1/S-2)? |
|---|---|---|
| `App/Defaults.UI.ps1:146` | **Có** (L150) — G-03 | Có (L177–180) — RV04 xử lý |
| `App/LanAccounts.UI.ps1:79` | Không (L82 return khi chưa xong) | Có (L93 catch `Set-DeployNotice`; L94 finally `Set-DeployLanAccountsBusy` + `Set-DeployLanAccountsView`) |
| `App/LanConnect.UI.ps1:57` | Không | Có (L66 `Set-DeployNotice` trong catch) |
| `App/LanShare.UI.ps1:101` | Không | Có (L112 catch; L113 finally `Set-DeployShareBusy`) |
| `App/NetworkRun.UI.ps1:83` | Không | Có (L99 catch; L100 finally `Set-DeployNetworkRunBusy`) |
| `App/PrinterConnect.UI.ps1:129` | Không | Có (L135 catch, L136–138 finally) |
| `App/TechMaster-Deploy.ps1:68/183/390/402`, `App/Update-App.ps1:89`, `App/Update-UI.ps1:44`, `App/Update.Notifications.UI.ps1:57`, `App/AV.Repair.UI.ps1:52`, `App/BasicApps.ps1:28` | Không kiểm (timer cửa sổ chính / Update Engine, ngoài phạm vi) | Không kiểm |

Kết luận: mẫu G-03 (lời gọi UI trước hoàn tất và ngoài try) **chỉ thấy ở `Defaults.UI.ps1`** trong 6 timer job-polling của các cửa sổ công cụ. Mẫu thứ cấp (UI trong catch/finally có thể ném làm timer chết, nhưng sau `Stop()`, nên không khóa vòng đời) có ở nhiều nơi. Đây là **ứng viên finding riêng** cho Architect; RV04 không xử lý.

## 3. Bài học đề xuất (chưa áp dụng, chờ Architect/Founder)

| ID đề xuất | Bài học | Rule đề xuất | Checklist đề xuất |
|---|---|---|---|
| LL-LAN-008 (đề xuất) | Ngoại lệ thoát khỏi `DispatcherTimer.Tick` làm timer ngừng lên lịch lại mà `IsEnabled` vẫn `True`. Một lời gọi UI ngoài `try` trước bước hoàn tất có thể khóa vòng đời worker | Tick handler polling worker phải có outer guard. Lời gọi UI trong tick phải được cô lập theo giai đoạn (trước / sau hoàn tất). Detach Job → Stop → Receive đúng một lần | Với mỗi tick mới hoặc tick bị sửa: liệt kê lời gọi UI trước hoàn tất; chỉ ra try bao nó; có test tiêm lỗi riêng cho từng site |

Việc thêm vào `LESSONS_LEARNED.md` / `PROCESS_RULES.md` / `PREVENTION_CHECKLIST.md` cần PR riêng sau quyết định của Architect. Lead không tự thêm.

## 4. Kiểm lại finding cũ trong phạm vi thay đổi

| Finding | Trạng thái trước | Ảnh hưởng của RV04 (thiết kế) |
|---|---|---|
| G-03 (L150) | CONFIRMED / OPEN | Đặc tả remediation; **vẫn OPEN** |
| L157 | UNVERIFIED | Đặc tả và test riêng; **vẫn UNVERIFIED** |
| G-04 (I/O treo) | UNVERIFIED | Không đổi, ngoài phạm vi |
| G-09 | UNVERIFIED | Không đổi, ngoài phạm vi |
| F-01/F-02/O-01 (B00-R01) | ACCEPT / CLOSE (source) | Không bị ảnh hưởng. RV04 không đổi caller của `Defaults.UI.ps1`; caller production duy nhất trong `AppsCallSites` vẫn là `Defaults.UI.ps1:103` (worker literal) theo R7. Sau implementation cần kiểm lại số dòng này vì tệp đổi |
| Rủi ro Dispose Pipeline ném → Runspace không dispose | Ghi riêng ở handoff | Không đổi, ngoài phạm vi (Wpf.Runtime.ps1) |
