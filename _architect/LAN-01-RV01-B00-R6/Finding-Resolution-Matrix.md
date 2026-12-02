# LAN-01 / RV01-B00-R6 — Finding Resolution Matrix

Ngày 02/12/2026. Executor: Claude Code. Nguồn: [Architect review R5](https://github.com/dangvien-dev/TechMaster-Deploy/pull/22#pullrequestreview-6144982851) (id `6144982851`, reviewed head `384b5f12fd4fc1e7b30612ec9591af66f3803763`): F-01 ACCEPT, O-01 ACCEPT, F-03 ACCEPT WITH PROVENANCE CAVEAT, G-03 UNVERIFIED, **F-02 RETURN FOR REVISION**. Execution commit R6 `3ffdea9ddfc1b07ecc3fd829ee245888285efe4e`; audit baseline `47e60088296aad8634c5867e7dbd0b516169dad6`; base/main `6e4e0f4a8d6bf1ee3b6ba9de62a39c344f64f5a7`; version `2.2.31.0`.

R6 chỉ sửa F-02. Hồ sơ R5 giữ nguyên ở [LAN-01-RV01-B00-R5](../LAN-01-RV01-B00-R5/Finding-Resolution-Matrix.md) làm bản Architect đã review.

## F-02 — xử lý từng yêu cầu của Architect

| # | Yêu cầu | Thay đổi R6 | Regression test |
|---|---|---|---|
| 1 | Worker argument không phải literal phải là UNVERIFIED, không silently skip | [Extract-Callers.ps1](Extract-Callers.ps1): `Start-DeployWork`/`Start-UiWork` có code không phải `StringConstantExpressionAst` (biến, expression, thiếu đối số) sinh bản ghi `worker-dynamic`. [callers.py](callers.py) xếp loại này vào code sinh từ chuỗi: liệt kê **bất kể** file có thấy helper hay không, `UNVERIFIED` nếu chưa review | `test_non_literal_worker_code_is_unverified`, `test_code_from_strings_is_listed_where_the_helper_is_not_visible`; extractor: `lib/Ui.ps1:15`, `other/Runner.ps1:1` |
| 2 | Visibility graph theo cạnh gọi script, cả path literal lẫn động/không phân giải | Extractor sinh `script-invoke` cho lời gọi script theo tên `.ps1`. `load_graph()` trả hai loại cạnh `load` và `invoke`; `visible_files()` lan visibility tiến qua cả hai (script được gọi chạy ở scope con, thấy function của caller). Site gọi script không phân giải được là `UNVERIFIED`; review của nó phải ghi `target`, và graph đi theo target đó | `test_script_invoked_by_a_helper_session_is_visible`, `test_without_the_invocation_edge_script_b_is_out_of_view`, `test_unresolved_script_target_is_unverified_and_its_review_adds_the_edge` |
| 3 | Script target/path/content không xác định phải UNVERIFIED | Resolver chỉ chấp nhận ba dạng đường dẫn hiểu trọn vẹn: `(Join-Path $PSScriptRoot '<x>.ps1')`, `(Join-Path (Split-Path -Parent $PSScriptRoot) '<x>.ps1')`, `"$PSScriptRoot\<x>.ps1"`, cộng bảng `LATE_IMPORTS` của R3. Dạng khác, như `Join-Path $directory …` hay `'x.ps1'` tương đối theo thư mục hiện hành, là không phân giải. **Lỗi fail-open của R5**: regex cũ lấy tên `.ps1` literal rồi ghép với thư mục của file, nên `Join-Path $directory 'X.ps1'` bị phân giải sai. Review cạnh phải có `target` là script baseline, hoặc `-` khi không phải script; dynamic load luôn phải có script | `test_path_form_not_understood_does_not_resolve`, `test_review_targets_are_validated`, `test_reviewed_load_decides_the_edge_and_stays_in_use` |
| 4 | Regression tests | 9 test mới trong lớp `R6FailClosed` và fixture `lib/ScriptB.ps1`, `other/Runner.ps1`, `lib/Ui.ps1` L14–17. Tổng 40 test, gồm 2 test extractor chạy PowerShell 7.6.0 | [tests/](tests/) |
| 5 | Chạy lại generator, toàn bộ tests, hai lần execution và independent rerun trên commit mới | Run 1/run 2 trên `3ffdea9`: exit 0, 40/40 test, 5 ledger trùng từng byte. Independent rerun (Founder, WSL2 `DangVien`): exit 0, 40/40, 5 SHA-256 và inputs trùng run 1, 5 `.tsv` thô trùng byte | [Execution Evidence](Execution-Evidence/README.md) |

## Kết quả F-02 trên baseline

Lần chạy thử đầu với review rỗng theo luật R6 cho 116 site mở và 0 BLOCKER. So với R5:

- **6 site mới**:
  - `App/TechMaster-Deploy.ps1:62` (worker `$code`);
  - 4 dynamic-load dạng `Join-Path $directory` ở `App/Update-App.ps1:69/70` và `Office/Office-Cleanup.ps1:27/28`, bị R5 phân giải sai;
  - `FixClone/New-Unattend.ps1:32`, vào phạm vi nhờ cạnh gọi script.
- **11 site R5** nay được resolver chặt phân giải thành cạnh.

Executor đọc source cho từng site và ghi review cùng `target`. Kết quả cuối: [AppsCallSites.tsv](AppsCallSites.tsv) có 138 site, 0 BLOCKER, 0 UNVERIFIED, verdict **PROVEN_APPS_ONLY**. Caller production duy nhất của `Open-DeployDefaultAppSettings` vẫn là `App/Defaults.UI.ps1:103` (worker:95).

[Caller-Review.tsv](Caller-Review.tsv) có 114 dòng:

- 98 site đang trong phạm vi: 75 dynamic-invocation, 11 dynamic-load, 11 dynamic-member, 1 worker-dynamic.
- 16 review cạnh (load hoặc gọi script) trong các file mà, khi target đã xác định, không còn thấy helper. Các review này vẫn được tính là đang dùng vì chúng quyết định cạnh của graph.

## Disposition

| Finding | R6 | Trạng thái đề xuất |
|---|---|---|
| F-01 | Không đổi. Input (`Dependency-Boundary-Matrix.md`, `Scope-Inventory.tsv`, `R3-Boundary-Review.tsv`, `Boundary-Exclusions.tsv`, `Source-Roles.tsv`) trùng byte với R5; `Scope/Candidates/NativeBindings/SharedViewEdges.tsv` trùng byte với ledger R5 | Giữ ACCEPT |
| F-02 | Như trên. AST/inventory EXECUTION_VERIFIED (Executor); review site động SOURCE_VERIFIED (Executor) | Chờ Architect review |
| F-03 | Run 1/run 2 Executor và independent rerun trên `3ffdea9` khớp; gói reviewer có raw TSV (caveat R5 về TSV đã xử lý) | Chờ Architect review |
| O-01 | Không đổi (như F-01) | Giữ ACCEPT |
| G-03 | Không đổi | UNVERIFIED |
| B00-R01 | Phụ thuộc F-02 | OPEN |
| B00-R02/R03/R04 | — | Giữ CLOSED |

Không đổi production, Worker Runspace, Update Engine, bảo mật hay `version.txt`. Phase Gate **HOLD**. B01–B08 **NOT OPEN**. PR #22 giữ Draft.
