# LAN-01 / RV01-B00-R5 — Recurrence Check

Người lập: Claude Code (Executor), 02/12/2026. Base main `6e4e0f4a8d6bf1ee3b6ba9de62a39c344f64f5a7` (PR #21 merge; R5 tạo từ `239d74051e342380b0896662a0eed4e098b35edf`, diff giữa hai commit chỉ thêm báo cáo post-merge), audit baseline `47e60088296aad8634c5867e7dbd0b516169dad6`. Kết quả là tự kiểm của Executor, không phải nghiệm thu; Architect kiểm độc lập trên head R5.

| Lesson | Rule / Checklist | Kết quả R5 | Bằng chứng |
|---|---|---|---|
| LL-LAN-001 | [PR-LAN-001](../PROCESS_RULES.md#pr-lan-001) / [PC-LAN-001](../PREVENTION_CHECKLIST.md#pc-lan-001) | PASS (cạnh bổ sung) | Mọi cạnh R5 có file/dòng/blob baseline: `Defaults.UI.ps1` `32ecd7c`, `Defaults.Core.ps1` `416d9bb`, `Wpf.Runtime.ps1` `6703ea4`, shell `f77567b`. Generator ghim anchor theo blob. |
| LL-LAN-002 | PR-LAN-002 / PC-LAN-002 | N/A | R5 không đổi Mutation Matrix; không phát hiện mutation mới. |
| LL-LAN-003 | PR-LAN-003 / PC-LAN-003 | PASS | Quyết định F-01/F-02 có nguồn: Directive R5 FOUNDER_APPROVED. O-01 được Architect quyết định ngày 02/12/2026 sau khi R5 báo cáo; R5 không tự mở rộng trước quyết định. |
| LL-LAN-004 | PR-LAN-004 / PC-LAN-004 | PASS (phân tách) / runtime UNVERIFIED | G-03 tách SOURCE_VERIFIED và UNVERIFIED; Test-DefaultsWpf không chạy tick timer hay ném lỗi L150 (gap cho RV03). |
| LL-LAN-005 | PR-LAN-005 / PC-LAN-005 | Chờ PR | Hồ sơ R5 trong Git; kiểm đọc lại remote sau khi push head R5. |
| LL-LAN-006 | [PR-LAN-006](../PROCESS_RULES.md#pr-lan-006) / [PC-LAN-006](../PREVENTION_CHECKLIST.md#pc-lan-006) | **PASS (Executor)**; tái chạy độc lập UNVERIFIED | Generator chạy bằng PowerShell 7.6.0 trên head `8aa284e`, 2 lần `exit=0`, 5 ledger khớp SHA-256 ([Execution Evidence](Execution-Evidence/README.md)). Mọi candidate có category và boundary; 74 review lịch sử giữ nguyên. PASS cuối cần reviewer độc lập chạy lại. |
| LL-LAN-007 | [PR-LAN-007](../PROCESS_RULES.md#pr-lan-007) / [PC-LAN-007](../PREVENTION_CHECKLIST.md#pc-lan-007) | **PASS (Executor)**; review độc lập chờ | Xem chi tiết dưới. |

## LL-LAN-007 — lỗi phân loại cũ có tái diễn không

| Bước PC-LAN-007 | R5 |
|---|---|
| 007 quyết định ranh giới trước inventory | SOURCE_VERIFIED: Directive R5 chốt L15–19 CORE, `Open-DeployDefaultAppSettings` OUT_OF_SCOPE theo caller, `Get-DeployRegisteredDefaultApps` CORE theo đường Snapshot. Quyết định Architect O-01: dựng cửa sổ/chuyển mode ở L132/184/185/190 là CORE, thân handler Apps OUT_OF_SCOPE. |
| 006 coverage scan | EXECUTION_VERIFIED (Executor): 5.748 AST, 44 native, 7 cạnh view, 27 site Apps; hai lần sinh khớp. |
| Phân loại kép và mapping | Category AST không đổi; boundary theo đường gọi. Đã thêm cơ chế phòng ngừa: `check_invariants()` làm run fail nếu L13–26 khác CORE, site Apps-only khác OUT_OF_SCOPE, hoặc phân tách O-01 (cấp cao nhất CORE / scriptblock OUT_OF_SCOPE) bị đảo; `apps_call_sites()` fail BLOCKER nếu xuất hiện caller production ngoài nhánh Apps. Lần sinh PowerShell 7.6.0 chạy qua toàn bộ invariant và anchor (exit 0), tức lỗi phân loại cũ không tái diễn trên ledger R5. |
| Xử lý chênh lệch | Ledger R5: 22 hàng đổi (F-01 7, F-02 8, O-01 7), trùng Projection; 0 hàng đổi ngoài cột boundary/rationale/section; caller set = `{App/Defaults.UI.ps1:103}`. Các hàng OUT_OF_SCOPE còn lại của `Defaults.UI.ps1` trong ledger R5 (12 hàng) đều nằm trong nhánh chỉ chạy ở Apps: L70, L72 (`if($Action -in 'Browser','Pdf')`), L103 (worker `else` → `Open-DeployDefaultAppSettings`), L138 (case `'Apps'`), L168 (vòng `Pending`, chỉ ghi ở L163 sau Browser/Pdf), và thân handler `scriptblock:184/185/190`. |
| Independent review | Chờ reviewer độc lập (khác Executor) chạy lại generator trên cùng head, sau đó Architect review trên head PR. |

So với vòng trước (post-merge review): LL-LAN-007 FAIL → PASS ở mức Executor (ledger sinh lại, invariant qua); LL-LAN-006 UNVERIFIED → PASS ở mức Executor. Cả hai chờ tái chạy độc lập trước khi Architect nghiệm thu.

Phase Gate **HOLD**. B00-R01 **OPEN**. B01 chưa mở. F-03: Executor đã chạy; chờ reviewer độc lập.
