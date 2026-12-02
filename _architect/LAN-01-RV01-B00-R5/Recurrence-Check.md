# LAN-01 / RV01-B00-R5 — Recurrence Check

Người lập: Claude Code (Executor), 02/12/2026, vòng tiếp tục PR #22 (head lúc bắt đầu `3e20dc5adcc0b5722090c282707bdf24bf09424d`, base/main `6e4e0f4a8d6bf1ee3b6ba9de62a39c344f64f5a7`), audit baseline `47e60088296aad8634c5867e7dbd0b516169dad6`. Tự kiểm của Executor, không phải nghiệm thu.

| Lesson | Rule / Checklist | Kết quả vòng này | Bằng chứng |
|---|---|---|---|
| LL-LAN-001 | [PR-LAN-001](../PROCESS_RULES.md#pr-lan-001) / [PC-LAN-001](../PREVENTION_CHECKLIST.md#pc-lan-001) | PASS (thiết kế) | Mọi hàng caller inventory mang file/dòng/cột/blob baseline; manifest vai trò ghim blob của 137 `.ps1`. |
| LL-LAN-002 | PR-LAN-002 / PC-LAN-002 | N/A | Không đổi Mutation Matrix. |
| LL-LAN-003 | PR-LAN-003 / PC-LAN-003 | PASS | Thay đổi theo Directive R5 (FOUNDER_APPROVED) §2–§6; giữ quyết định Architect F-02/O-01/G-03. Không tự mở rộng CORE. |
| LL-LAN-004 | PR-LAN-004 / PC-LAN-004 | PASS (phân tách) / runtime UNVERIFIED | Generator/test EXECUTION_VERIFIED (Executor, `16ebb9f`); review site động SOURCE_VERIFIED; independent rerun và runtime Windows UNVERIFIED. Không dùng Projection hay ledger `8aa284e` làm bằng chứng vòng này. |
| LL-LAN-005 | PR-LAN-005 / PC-LAN-005 | Chờ | Kiểm đọc lại hồ sơ trên remote sau khi push head mới. |
| LL-LAN-006 | [PR-LAN-006](../PROCESS_RULES.md#pr-lan-006) / [PC-LAN-006](../PREVENTION_CHECKLIST.md#pc-lan-006) | **PASS (Executor)**; independent UNVERIFIED | Coverage caller mở rộng sang toàn bộ 137 `.ps1` baseline; run 1/run 2 PowerShell 7.6.0 trên `16ebb9f` exit 0, 5 ledger trùng từng byte; 157 site caller đều có phân loại, 0 UNVERIFIED. |
| LL-LAN-007 | [PR-LAN-007](../PROCESS_RULES.md#pr-lan-007) / [PC-LAN-007](../PREVENTION_CHECKLIST.md#pc-lan-007) | **PASS (Executor)**; independent UNVERIFIED | Chi tiết dưới. |

## LL-LAN-007 — cơ chế ngăn lỗi phân loại tái diễn

| Lỗi cũ | Cơ chế mới | Test chứng minh |
|---|---|---|
| L15–19 bị loại như Apps (F-01) | `check_invariants()` (giữ) + `DECISIONS`/`check_consistency()` | `test_f01_shared_view_site_out_of_scope_fails` |
| Ledger/Matrix/SharedViewEdges/Scope lệch nhau (F-01) | `check_consistency()` đọc bảng quyết định trong Boundary Matrix, blob/boundary Scope, dòng cạnh | `test_shared_edge_contradiction_fails`, `test_scope_disagreeing_with_edge_fails`, `test_matrix_drift_fails` |
| Caller xác định bằng `git grep` + tên `Test-` (F-02) | AST toàn cây + manifest vai trò đối chiếu CI + fail-closed | `RoleManifest.*` (6), `Classification.*` (11), `Verdict.*` (5) trong `test_callers.py` |
| Đảo phân tách O-01 | Invariant theo `context` + đếm site | `test_o01_inversion_fails` |
| Thân Apps bị đưa lại vào scope | Invariant F-02 | `test_f02_apps_body_in_scope_fails` |

Bảy test invariant chạy trên cả ledger R5 hiện hành (run 1, `16ebb9f`) và ledger lịch sử `8aa284e`, đều đạt; generator run 1/run 2 cũng tự kiểm cùng invariant và exit 0. Test extractor chạy bằng PowerShell 7.6.0 và đạt.

Phase Gate **HOLD**. B00-R01 **OPEN**. B01–B08 **NOT OPEN**. F-03 **OPEN** (chờ independent rerun).
