# LAN-01 / RV01-B00 — Post-merge Independent Acceptance Review

Ngày 02/12/2026. Người kiểm: Claude Code (Primary Executor) theo ARCHITECT DIRECTIVE LAN-01 / RV01-B00 post-merge. Báo cáo chỉ đọc; không sửa production, version, baseline hay NEXT ARCH-02. Không mở B01.

Giới hạn độc lập: Claude Code là Executor được giao; hồ sơ R2–R4 ghi người lập là Codex (xem G-06). Báo cáo này là kiểm toán độc lập với hồ sơ R4, **không** thay quyết định nghiệm thu của Architect hoặc phê duyệt Founder.

## 1. Repository state và provenance

| Mục | Kết quả | Nhãn |
|---|---|---|
| main | `239d74051e342380b0896662a0eed4e098b35edf` (`git ls-remote`/`gh api commits/main`) | SOURCE_VERIFIED |
| Parent của merge | `445805ffda297167129a4fe9f930aabecca41324` (PR #19 merge commit) | SOURCE_VERIFIED |
| PR #17 | closed, merged 2026-12-01T14:33:03Z, `merge_commit_sha` = main, head `d6224eb0452f7d09b43a6635c52a76b9786e88d2`, merged by Founder account | SOURCE_VERIFIED |
| Tree | `239d740^{tree}` = `d6224eb^{tree}` = `e77f23466af02e927814f50215c18e931e54ac79` — squash merge không thêm/bớt nội dung so với head đã duyệt | SOURCE_VERIFIED |
| PR #19 | merged, merge commit `445805f`, head `5ca1563` | SOURCE_VERIFIED |
| version.txt trên main | `2.2.31.0` | SOURCE_VERIFIED |
| Phạm vi diff PR #17 | `445805f..239d740`: 28 tệp, tất cả dưới `_architect/`. `47e6008..239d740`: không có tệp nào ngoài `_architect/` | SOURCE_VERIFIED |
| Blob drift | 78/78 blob trong `Scope-Inventory.tsv` giống nhau ở audit baseline `47e6008` và main `239d740` → mọi file:dòng của R4 vẫn đúng trên main | SOURCE_VERIFIED |
| CI push main | Run `46668684260` "Windows WPF validation", event `push`, `head_sha` = `239d740`, success. Job `wpf` success (gồm `Test-Defaults`, `Test-DefaultsWpf`, `Test-WpfRuntime`, `Test-DesignRules`); bước `Build-UpdateIndex.ps1 -Check` **skipped** theo điều kiện `if` trên push main. Job `sync-index`: "Update index is already synchronized", không push | EXECUTION_VERIFIED (chỉ phạm vi workflow) |
| CI PR head | Run `46667684686` (pull_request, `d6224eb`) success, `Build-UpdateIndex.ps1 -Check` success | EXECUTION_VERIFIED |

Lịch sử checkpoint trong PR #17 (`47e6008..d6224eb`): `498547c` B00 → `35d0509` R1 → `a450ac5` R2 → `c92bb8d` R3 → `7d96243` R4 → `e170d1d` shared view → `4694900` merge governance #19 → `d6224eb` Cleanup trước Receive. Review chính thức trên PR: 5 review (COMMENTED) tại `498547c`, `35d0509`, `a450ac5` (×2), `c92bb8d`. **Không có review nào được ghi trên PR cho các head R4** (`7d96243`, `e170d1d`, `4694900`, `d6224eb`); xác nhận Architect tại `e170d1d`/`4694900` chỉ có trong handoff → REPORTED.

## 2. Finding status matrix

| Finding | Kiểm độc lập | Trạng thái đề xuất |
|---|---|---|
| B00-R01 · Printer UI/worker/lifecycle | Đường Shell → `Show-DeployDefaults` → XAML → Start-DeployDefaultsTask → worker literal → Defaults.Core → log → mutation → Receive/Dispose khớp source baseline (`Defaults.UI.ps1:67–199`, `Defaults.Core.ps1:67–150`, `Wpf.Runtime.ps1:264–301`). L150 nằm ngoài try/finally đúng như R4 mô tả. **Nhưng** ledger phân loại sai ranh giới ở đường render dùng chung (F-01, F-02) và còn hậu quả L150 chưa ghi (G-03). | **OPEN** |
| B00-R01 · Bootstrap | `TechMaster-Deploy.ps1:449–473` (Closing, ContentRendered, Dispatcher handler chỉ khi không ValidateOnly, finally dọn timer/probe) khớp matrix. | Không phát hiện sai lệch mới; phụ thuộc F-03 |
| B00-R01 · Contract | `update-source.json` baseline: version `2.2.31.0`, 191 mục, 191 path duy nhất (không phân biệt hoa thường), sha 40 hex. 34 `x:Name` trong `DefaultsWindow.xml` chứa đủ control Printer/Cleanup được tham chiếu. Ba đích RUNTIME (`release:*`, `host:powershell.exe`) đúng là blob N/A, runtime UNVERIFIED. | Không phát hiện sai lệch mới; runtime UNVERIFIED |
| B00-R02 | Spot-check `Set-DeployPrinterDefaults` L108–150: Admin → tên duy nhất → A4 đọc/ghi/đọc lại có log → mặc định ghi HKCU + native → đọc lại; catch chỉ khôi phục HKCU, không hoàn tác A4/queue cũ — khớp matrix. | **CLOSED** giữ nguyên, có căn cứ |
| B00-R03 | Ánh xạ B00.7 → quyết định ranh giới R4 có trong repo; Project Sources gốc vẫn UNVERIFIED (đã ghi rõ). | **CLOSED** giữ nguyên, kèm giới hạn đã ghi |
| B00-R04 | Test-DefaultsWpf (103 dòng) stub `Start-DeployWork`/`Confirm-Box`, gọi trực tiếp `Update-DeployCleanupProgressView` rồi dừng timer — không chạy tick timer, không ném lỗi tại L150, không thử Closing khi job chạy. Khớp mô tả gap của R4. | **CLOSED** giữ nguyên (gap đã liệt kê) |

### Findings mới của review này

| ID | Severity | Bằng chứng | Tác động | Owner | Remediation |
|---|---|---|---|---|---|
| F-01 | MEDIUM | `audit.py` hàm `architecture()` kiểm luật Apps (dòng 15,17,18,19…) **trước** luật view dùng chung 13–26. Kết quả `Candidates.tsv`: `Defaults.UI.ps1` L15/17/18/19 (7 site, gồm `Test-DeployDefaultAppChoice` → `Defaults.Core.ps1:87`) = OUT_OF_SCOPE, trong khi `SharedViewEdges.tsv` và Boundary Matrix khẳng định L13–26 là CORE vì chạy ở mọi lần render Printer/Cleanup (`Set-DeployDefaultsView` L155). | Ledger và Boundary Matrix mâu thuẫn; một cạnh trên đường render Printer/Cleanup bị loại trừ không có căn cứ. Đây là tái diễn mẫu LL-LAN-006/007: ledger tái tạo đúng nhưng luật ranh giới sai. | Executor (R5) + Architect quyết định ranh giới | Architect quyết định: site Apps-selection trong vòng render dùng chung là CORE (đường dữ liệu/lỗi) hay CONTRACT điểm giao Apps; sửa thứ tự luật, sinh lại ledger, ghi diff hàng thay đổi. |
| F-02 | LOW | `Defaults.Core.ps1:95–106` (thân `Open-DeployDefaultAppSettings`, chỉ gọi từ nhánh Apps L103 đã OUT_OF_SCOPE) có 6 site CORE_DEPENDENCY/`printer-defaults` (cùng 2 site `Start-Process` CONTRACT_DEPENDENCY), mâu thuẫn `Boundary-Exclusions.tsv` "Defaults Apps logic OUT_OF_SCOPE". | Boundary theo tệp mặc định thay vì theo đường gọi; làm sai lệch số liệu CORE và matrix_section. | Executor (R5) | Phân loại theo caller: thân hàm chỉ thuộc nhánh Apps → OUT_OF_SCOPE kèm lý do; giữ `Get-DeployRegisteredDefaultApps` L29–61 là CORE vì snapshot L72 chạy cả Printer/Cleanup. |
| F-03 | MEDIUM (process) | Không có bộ máy PowerShell 7.6.0 trong phiên này (cài đặt bị permission chặn); review này **không** tái chạy generator. Không có review PR ghi nhận cho head R4. | PC-LAN-006 yêu cầu đầu ra tái kiểm chứng được; hiện chỉ có Executor tự báo hai lần sinh khớp. | Architect / reviewer có pwsh 7.6.0 | Tái chạy lệnh trong Coverage Report trên `239d740`, so `cmp` bốn ledger, ghi run/log. |

## 3. Recurrence LL-LAN-001 → LL-LAN-007

Workstream LAN-01 / RV01-B00, baseline `47e6008`, head kiểm `239d740`, người kiểm Claude Code, 02/12/2026.

| Lesson | Rule / Checklist | Kết quả | Căn cứ |
|---|---|---|---|
| LL-LAN-001 | PR-LAN-001 / PC-LAN-001 | **PASS** (cạnh liệt kê) | 5.748/5.748 hàng có `blob` khớp Scope; 78/78 blob khớp baseline; các cạnh Defaults đã đối chiếu dòng ở mục 2. |
| LL-LAN-002 | PR-LAN-002 / PC-LAN-002 | **PASS** | Spot-check Printer A4/default và Cleanup khớp source. |
| LL-LAN-003 | PR-LAN-003 / PC-LAN-003 | **PASS** trong repo; Project Sources **UNVERIFIED** | Không ảnh hưởng closure vì đã ghi rõ và B00.7 có trên repo. |
| LL-LAN-004 | PR-LAN-004 / PC-LAN-004 | **PASS** cho phân tách test; runtime **UNVERIFIED** | CI chỉ chứng minh các bước workflow; không có test tick/L150/Closing/I/O treo. |
| LL-LAN-005 | PR-LAN-005 / PC-LAN-005 | **PASS** | Toàn bộ hồ sơ R1–R4 đọc lại được trên main `239d740`; tree = head PR. |
| LL-LAN-006 | PR-LAN-006 / PC-LAN-006 | **UNVERIFIED** (tái tạo) | SHA-256 bốn ledger khớp Coverage Report; số liệu kind/category/boundary khớp; 74/74 site R3 có review; nhưng generator chưa được tái chạy độc lập (F-03). |
| LL-LAN-007 | PR-LAN-007 / PC-LAN-007 | **FAIL** | F-01/F-02: boundary trong ledger mâu thuẫn Boundary Matrix/Exclusions ở chính đường Defaults. |

Dependency Printer Defaults (UI → XAML → Worker → Core → Logger → Mutation → Receive/Dispose): chuỗi có trong matrix và source; lỗi ở boundary của bước render (F-01). Cleanup trước Receive / Dispatcher: đúng như R4, thêm G-03. Bootstrap (loader, icon, version, module loading) và Contract (manifest, launcher, runtime resources): không phát hiện sai lệch. Dynamic invocation (22 DYNAMIC) và native (44 site, 8 DLL) có mapping đầy đủ; hành vi runtime UNVERIFIED.

## 4. Bằng chứng source / CI

Lệnh tái kiểm (chạy trên Linux, Python 3, Git; không thực thi production script):

```bash
git rev-parse 239d740^{tree} d6224eb^{tree}
git diff --name-only 47e6008 239d740 | grep -v '^_architect/'   # rỗng
sha256sum _architect/LAN-01-RV01-B00-R4/{Scope,Candidates,NativeBindings,SharedViewEdges}.tsv
# Python: so blob Scope-Inventory với git rev-parse <sha>:<path> tại 47e6008 và 239d740,
# đếm kind/category/boundary/matrix_section, kiểm blob từng hàng Candidates,
# lọc Candidates theo App/Defaults.UI.ps1 L1–27, L101–157 và App/Defaults.Core.ps1 L1–107.
gh api repos/dangvien-dev/TechMaster-Deploy/actions/runs/46668684260/jobs
```

Kết quả chính: SHA-256 bốn ledger trùng giá trị Coverage Report (`e86e9b78…`, `563f3bfb…`, `57063ac6…`, `76b6b547…`). Số liệu trùng báo cáo: 5.748 AST; boundary 4.694 / 244 / 114 / 78 / 618 N/A; 206 bản ghi catch; 44 native.

CI `46668684260` **không** chứng minh: runtime Windows trên mọi thiết bị, hủy I/O treo, race đóng cửa sổ, Toshiba `0x000003eb`, hành vi Printer/SMB trên mạng khách hàng → giữ **UNVERIFIED**.

## 5. Gap còn lại

| ID | Gap | Nhãn | Owner |
|---|---|---|---|
| G-01 | F-01: boundary L15–19 / `Test-DeployDefaultAppChoice` | FAIL | Architect + Executor |
| G-02 | F-02: boundary thân `Open-DeployDefaultAppSettings` | FAIL | Executor |
| G-03 | Hậu quả L150 chưa ghi trong matrix: khi lỗi thoát, timer **không** dừng nên tick sau lặp lại L150 (có thể lặp MessageBox mỗi 200 ms qua handler shell); `state.Job` giữ nguyên nên Closing L194 hủy đóng cửa sổ vĩnh viễn; runspace/pipeline không được Receive/Dispose. Giả thuyết từ source, cần test Windows. | UNVERIFIED (hypothesis) | Executor ghi vào matrix; RV03 test |
| G-04 | Defaults không gọi `Request-DeployWorkCancel`; I/O treo → modal không đóng được. Đã ghi trong R4, chưa test. | UNVERIFIED | RV03 |
| G-05 | Tái chạy generator pwsh 7.6.0 độc lập (F-03) | UNVERIFIED | Architect / reviewer |
| G-06 | Governance: R2/R3/R4 ghi người lập "Codex"; `AGENT-GOVERNANCE.md` (AGENT-ALLOCATION-01) chỉ liệt kê Claude Code, ChatGPT, Antigravity, Gemini. "Work Cloud" trong chỉ thị cũng chưa có trong governance. | Mâu thuẫn governance | Founder / Architect |
| G-07 | Handoff trên main còn trạng thái trước merge: "PR #17 … OPEN, chưa merge", governance main `150e7c3`; Boundary Matrix/Coverage header ghi main `150e7c3`; `LESSONS_LEARNED.md` "chờ nghiệm thu tại PR #17" (PR đã đóng). | Handoff không nhất quán | Architect |
| G-08 | Không có review PR cho head R4; xác nhận Architect R4 chỉ REPORTED trong handoff. | REPORTED | Architect |
| G-09 | Runtime Windows, Toshiba `0x000003eb`, Printer/SMB mạng khách, Project Sources gốc | UNVERIFIED | Ngoài B00 (RV03 / Founder) |

## 6. Kết luận

Acceptance Gate:

- B00-R01 giải quyết bằng bằng chứng độc lập — **không đạt** (F-01, F-02, F-03).
- B00-R02/R03/R04 giữ CLOSED có căn cứ — **đạt**.
- Dependency Boundary Matrix đầy đủ — **không đạt** (mâu thuẫn ledger ↔ matrix; G-03 chưa ghi).
- Coverage Report và ledger tái kiểm chứng được — **một phần** (hash/count đạt; tái chạy UNVERIFIED).
- Recurrence không còn FAIL/UNVERIFIED ảnh hưởng closure — **không đạt** (LL-LAN-007 FAIL, LL-LAN-006 UNVERIFIED).
- Handoff và governance nhất quán — **không đạt** (G-06, G-07).

**REJECT — Giữ HOLD.** B00-R01 OPEN. Finding: F-01, F-02, F-03; gap G-03, G-06, G-07, G-08. Owner và remediation như bảng mục 2 và 5.

## 7. NEXT và điều kiện mở B01

NEXT LAN-01 (chờ Architect giao chỉ thị R5, không tự thực hiện):

1. Architect quyết định ranh giới cho site Apps-selection trong `Set-DeployDefaultsView` (F-01) theo PR-LAN-007 bước 1.
2. Executor R5: sửa thứ tự luật `architecture()`, phân loại thân `Open-DeployDefaultAppSettings` theo caller, bổ sung G-03 vào Boundary Matrix/SharedViewEdges, sinh lại ledger, ghi diff hàng và SHA-256 mới, recurrence LL-LAN-006/007.
3. Reviewer có pwsh 7.6.0 tái chạy generator trên head R5, ghi log; Architect ghi review trên PR.
4. Architect cập nhật handoff sau merge (G-07); Founder/Architect làm rõ vai trò Codex / Work Cloud trong AGENT-GOVERNANCE (G-06).

Điều kiện mở B01: F-01/F-02 CLOSED bằng ledger mới; tái tạo độc lập PASS; LL-LAN-006/007 PASS trên head mới; handoff và governance nhất quán; Architect ACCEPT B00; **Founder phê duyệt rõ ràng** mở B01. Runtime UNVERIFIED (G-04, G-09) chuyển sang kế hoạch test RV03, không chặn B00 nếu được ghi là gap.

ARCH-02 giữ baseline `057b1ff264302adad25b31d7224727870318d85e` và NEXT RV03-B01 / TC-06B. B01–B08 chưa mở. Phase Gate **HOLD**.
