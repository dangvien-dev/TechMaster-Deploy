# LAN-01 / RV01-B00-R7 — Finding Resolution Matrix

Ngày 02/12/2026. Executor: Claude Code. Nguồn: [Architect review R6](https://github.com/dangvien-dev/TechMaster-Deploy/pull/22#pullrequestreview-6145843895) (id `6145843895`, reviewed head `5f8f7cce9032d2face2bcd25c547912c360e1b26`, execution commit R6 `3ffdea9`): F-01 ACCEPT, O-01 ACCEPT, F-03 ACCEPT WITH PROVENANCE CAVEAT, G-03 UNVERIFIED, **F-02 RETURN FOR REVISION** (review `script-invoke` có thể ghi `-` và làm rơi cạnh gọi script). Execution commit R7 `ba9166ff3e5def8a0830f7214fb3ab43f2ed70c5`; audit baseline `47e60088296aad8634c5867e7dbd0b516169dad6`; version `2.2.31.0`.

R7 chỉ sửa tooling audit F-02. Hồ sơ R6 giữ nguyên ở [LAN-01-RV01-B00-R6](../LAN-01-RV01-B00-R6/Finding-Resolution-Matrix.md) làm bản Architect đã review.

## F-02 — xử lý từng yêu cầu R7 của Architect

| # | Yêu cầu | Thay đổi R7 | Regression test |
|---|---|---|---|
| 1 | Review `script-invoke` phải ghi một `.ps1` có trong baseline; từ chối `-` | [callers.py](callers.py) `load_reviews()`: `-` chỉ hợp lệ cho `NOT_A_SCRIPT_KINDS = {"dynamic-invocation"}`; `script-invoke`, `load`, `dynamic-load` ghi `-` → `ValueError`. Target có tên phải kết thúc `.ps1` và nằm trong cây baseline; không truyền cây thì bị từ chối. Thêm lớp chặn ở `load_graph()`: review `-` cho cạnh không phải `dynamic-invocation` (kể cả review không qua `load_reviews()`) → `ValueError "cannot drop its script target"` | `test_script_invoke_review_with_dash_is_rejected`, `test_dash_is_rejected_for_every_load_kind`, `test_named_target_must_be_a_baseline_ps1`, `test_graph_never_drops_a_script_invoke_edge` |
| 2 | Chỉ cho `-` với `dynamic-invocation` khi reviewer đã xác định operand không phải script | Như trên, cộng: review `dynamic-invocation` ghi `-` mà operand chứa `.ps1` (không phân biệt hoa thường) → `ValueError "Operand names a script"`. Rationale vẫn bắt buộc | `test_dash_is_allowed_only_for_a_non_script_dynamic_invocation` |
| 3 | Sửa `target_for()` để fixture `script-invoke` ghi script thật | [tests/test_callers.py](tests/test_callers.py) `target_for()`: `script-invoke` lấy từ `fx.SCRIPT_TARGETS` (`lib/Ui.ps1:17` → `lib/ScriptB.ps1`), site không có trong bảng → `KeyError` (fail-closed); chỉ `dynamic-invocation` nhận `-`. `test_all_sites_reviewed_proves_apps_only` nay chạy với target thật | `test_fixture_review_names_the_real_script_target`, `test_all_sites_reviewed_proves_apps_only` |
| 4 | Negative test: `script-invoke` + `target="-"` bị từ chối | Qua `run()` (luồng đầy đủ) và trực tiếp `load_reviews()` | `test_script_invoke_review_with_dash_is_rejected` |
| 5 | Test graph: script được gọi vào visibility; site động trong script đó không bị bỏ sót | Fixture bỏ `lib/Ui.ps1:14` để `lib/Ui.ps1:17` là cạnh duy nhất tới `lib/ScriptB.ps1`. Review target thật thêm cạnh `invoke`, `visible_files()` chứa `lib/ScriptB.ps1`; site `lib/ScriptB.ps1:1` hiện ra `UNVERIFIED` và giữ verdict `UNVERIFIED`; chỉ khi review cả site đó verdict mới là `PROVEN_APPS_ONLY` | `test_reviewed_script_invoke_puts_its_target_in_view`, `test_dynamic_site_inside_the_invoked_script_is_not_silently_omitted` |
| 6 | Chạy lại generator, full test, hai lần Executor và independent rerun trên execution commit mới; giữ 5 TSV thô, so input và hash ledger | Run 1/run 2 trên `ba9166f`: exit 0, 55/55 test, 5 ledger trùng từng byte và trùng R6; `inputs.txt` trùng giữa hai run; `input-blobs.txt` trùng R6. Năm `.tsv` thô run 1 commit ở thư mục R7. Independent rerun (Nguyễn Đăng Viên (Founder / Independent Execution Rerun Operator), máy `Ky-Thuat`, lệnh thủ công, không dùng script helper): exit 0, 55/55, `ledger-sha256.txt`/`inputs.txt`/`input-blobs.txt` trùng run 1, 5 `.tsv` thô trùng byte | [Execution Evidence](Execution-Evidence/README.md) |

Kiểm ngược: chạy 8 test `R7ScriptInvokeTarget` với `callers.py` của R6 cho 5 FAIL: `script-invoke` + `-` được chấp nhận; `load_graph()` làm rơi cạnh; `-` được nhận dù operand nêu `.ps1`; target không phải `.ps1` hoặc thiếu cây baseline được nhận; `-` cho load kind (R6 đã từ chối, chỉ khác thông báo lỗi). Ba test graph dương tính PASS trên cả hai bản. Với `callers.py` R7 cả 8 PASS.

## Kết quả trên baseline

`Caller-Review.tsv` không đổi so với R6 (trùng byte) và qua luật R7: 0 review `script-invoke`, 75 review `-` đều là `dynamic-invocation` không nêu `.ps1`, 27 target đều là `.ps1` baseline. `AppsCallSites.tsv` trùng byte R6: 138 site, 0 BLOCKER, 0 UNVERIFIED, verdict **PROVEN_APPS_ONLY**. Caller production duy nhất của `Open-DeployDefaultAppSettings` vẫn là `App/Defaults.UI.ps1:103` (worker:95).

## Disposition

| Finding | R7 | Trạng thái đề xuất |
|---|---|---|
| F-01 | Không đổi; input và bốn ledger ổn định trùng byte R5/R6 | Giữ ACCEPT |
| F-02 | Như trên. Tooling/test EXECUTION_VERIFIED (Executor) | Chờ Architect review |
| F-03 | Run 1/run 2 Executor và independent rerun trên `ba9166f` khớp; rerun chạy bằng lệnh thủ công (`run-evidence.sh`), không dùng script helper do Executor soạn; gói có raw TSV; reviewer: Nguyễn Đăng Viên (Founder / Independent Execution Rerun Operator) | Chờ Architect review |
| O-01 | Không đổi | Giữ ACCEPT |
| G-03 | Không đổi | UNVERIFIED |
| B00-R01 | Phụ thuộc F-02 | OPEN |
| B00-R02/R03/R04 | — | Giữ CLOSED |

Không đổi production, Worker Runspace, Update Engine, bảo mật hay `version.txt`. Phase Gate **HOLD**. B01–B08 **NOT OPEN**. PR #22 giữ Draft.

## Quyết định Architect (re-review R7)

Nguồn: [Architect re-review R7](https://github.com/dangvien-dev/TechMaster-Deploy/pull/22#pullrequestreview-6146853882) (id `6146853882`, reviewed head `297715be6e5a4861a87c83aca7dba7bb284c5a9f`, CI `46836578986` success).

| Mục | Architect disposition |
|---|---|
| F-01 | ACCEPT (giữ từ R5) |
| F-02 | **ACCEPT** — R7 đóng lỗi fail-open của R6 |
| F-03 | **ACCEPT WITH PROVENANCE CAVEAT** — rerun Founder là lần chạy riêng trên host riêng, gọi tay, nhưng vẫn dùng `run-evidence.sh` do Executor soạn (cũng là input của evidence); quy trình chưa độc lập hoàn toàn với orchestration của Executor. Giữ caveat trong hồ sơ; không mở lại F-02 |
| O-01 | ACCEPT (giữ) |
| G-03 | **UNVERIFIED** — source audit không chứng minh hành vi runtime |
| B00-R01 | **CLOSE** cho phạm vi nghiệm thu source/inventory, giữ caveat provenance và runtime |
| B00-R02/R03/R04 | CLOSED (giữ) |
| Phase Gate | **HOLD** |
| B01–B08 | **NOT OPEN** |

Không có phép mở B01, đổi hành vi production hay merge. Batch tiếp theo cần chỉ thị Founder riêng.
