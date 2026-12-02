# LAN-01 / RV01-B00-R6 — Recurrence Check

Người lập: Claude Code (Executor), 02/12/2026. Execution commit `3ffdea9ddfc1b07ecc3fd829ee245888285efe4e`. Tự kiểm, không phải nghiệm thu. Các dòng không nêu dưới đây giữ như [R5](../LAN-01-RV01-B00-R5/Recurrence-Check.md).

| Lesson | Kết quả R6 | Bằng chứng |
|---|---|---|
| LL-LAN-004 | PASS (phân tách) | Generator/test EXECUTION_VERIFIED (Executor); review site động và cạnh SOURCE_VERIFIED; independent rerun EXECUTION_VERIFIED (Founder, WSL2) |
| LL-LAN-006 | PASS (Executor + independent rerun) | Run 1/run 2 và rerun Founder trên `3ffdea9` khớp; 138 site đều có phân loại, 0 UNVERIFIED |
| LL-LAN-007 | PASS (Executor) | Ledger F-01/O-01 trùng byte R5; invariant chạy trên ledger R6 và R5 |

## Lỗi F-02 của R5 và cơ chế chặn tái diễn

| Lỗi R5 (Architect review `6144982851`) | Cơ chế R6 | Test |
|---|---|---|
| Worker argument không literal bị `continue` | Bản ghi `worker-dynamic`, liệt kê bất kể visibility | `test_non_literal_worker_code_is_unverified`, `test_code_from_strings_is_listed_where_the_helper_is_not_visible` |
| Visibility không theo `& Script.ps1` | Cạnh `invoke`, gồm cạnh từ review có `target` | `test_script_invoked_by_a_helper_session_is_visible`, `test_without_the_invocation_edge_script_b_is_out_of_view`, `test_unresolved_script_target_is_unverified_and_its_review_adds_the_edge` |
| Script/path không xác định bị coi là không có caller (gồm resolver R5 ghép tên `.ps1` vào thư mục file) | Resolver chỉ nhận dạng đường dẫn hiểu trọn vẹn; review cạnh bắt buộc `target` | `test_path_form_not_understood_does_not_resolve`, `test_review_targets_are_validated`, `test_reviewed_load_decides_the_edge_and_stays_in_use` |

Phase Gate **HOLD**. B00-R01 **OPEN**. B01–B08 **NOT OPEN**.
