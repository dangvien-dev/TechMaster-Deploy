# LAN-01 / RV01-B00-R7 — Recurrence Check

Người lập: Claude Code (Executor), 02/12/2026. Execution commit `ba9166ff3e5def8a0830f7214fb3ab43f2ed70c5`. Tự kiểm, không phải nghiệm thu. Các dòng không nêu dưới đây giữ như [R6](../LAN-01-RV01-B00-R6/Recurrence-Check.md).

| Lesson | Kết quả R7 | Bằng chứng |
|---|---|---|
| LL-LAN-004 | PASS (phân tách) | Generator/test EXECUTION_VERIFIED (Executor); independent rerun EXECUTION_VERIFIED (máy `Ky-Thuat`, lệnh thủ công; danh tính reviewer chưa điền) |
| LL-LAN-006 | PASS (Executor + independent rerun) | Run 1/run 2 và rerun `Ky-Thuat` trên `ba9166f` khớp; 138 site đều có phân loại, 0 UNVERIFIED |
| LL-LAN-007 | PASS (Executor) | Năm ledger trùng byte R6; invariant chạy trên ledger R6 và R5 |

## Lỗi F-02 của R6 và cơ chế chặn tái diễn

| Lỗi R6 (Architect review `6145843895`) | Cơ chế R7 | Test |
|---|---|---|
| Review `script-invoke` ghi `-` → không có cạnh, site vẫn VERIFIED | `load_reviews()` chỉ nhận `-` cho `dynamic-invocation`; `load_graph()` từ chối `-` cho mọi cạnh khác | `test_script_invoke_review_with_dash_is_rejected`, `test_dash_is_rejected_for_every_load_kind`, `test_graph_never_drops_a_script_invoke_edge` |
| `-` cho `dynamic-invocation` mà operand là đường dẫn script | Operand chứa `.ps1` thì `-` bị từ chối | `test_dash_is_allowed_only_for_a_non_script_dynamic_invocation` |
| Test helper `target_for()` tái tạo đúng ca sai nên 40/40 không chứng minh bất biến | `target_for()` trả script thật, site lạ → `KeyError`; test kiểm không còn review `-` ngoài `dynamic-invocation` | `test_fixture_review_names_the_real_script_target`, `test_all_sites_reviewed_proves_apps_only` |
| Chưa có test chứng minh site trong script được gọi không bị bỏ sót | Test graph với cạnh duy nhất từ review | `test_reviewed_script_invoke_puts_its_target_in_view`, `test_dynamic_site_inside_the_invoked_script_is_not_silently_omitted` |

Phase Gate **HOLD**. B00-R01 **OPEN**. B01–B08 **NOT OPEN**.
