# LAN-01 / RV01-B00-R5 — Dependency Coverage Report

Ngày 02/12/2026. Executor: Claude Code.

## Định danh

| Mục | Giá trị |
|---|---|
| Execution commit | `16ebb9ffeedfc6cb7bed9c63946157c743fa7ae1` (nhánh `claude/lan-01-rv01-b00-r5`, PR #22) |
| PR #22 head lúc bắt đầu vòng | `3e20dc5adcc0b5722090c282707bdf24bf09424d` |
| Base / main | `6e4e0f4a8d6bf1ee3b6ba9de62a39c344f64f5a7` |
| Audit baseline | `47e60088296aad8634c5867e7dbd0b516169dad6`, version `2.2.31.0` |
| PowerShell | 7.6.0 linux-x64; tarball `04517472…6023f` khớp `hashes.sha256` chính thức; binary `d1f628127a6f1e93cee55c0304031519a2c6ae977e7b6bfd26dbd0f76e69182b`. Chạy sau khi Founder cho phép. |
| Python | 3.13.18 |
| Input blobs | 137 `.ps1` tại audit baseline, danh sách [input-blobs.txt](Execution-Evidence/run-1/input-blobs.txt), SHA-256 danh sách `a4a987080144f91de2ab53e5237c098aa72290b3a036c2ff621d04812fcf16ed`; 81 mục [Scope-Inventory](Scope-Inventory.tsv) |
| Hash generator / input | [run-1/inputs.txt](Execution-Evidence/run-1/inputs.txt) (trùng run 2): `audit.py`, `callers.py`, `Extract-Callers.ps1`, `Source-Roles.tsv`, `Caller-Review.tsv`, `Scope-Inventory.tsv`, `R3-Boundary-Review.tsv`, `Boundary-Exclusions.tsv`, `Dependency-Boundary-Matrix.md`, scanner R3 và test/fixture |

## Thực thi

| Run | Người chạy | PowerShell | Lệnh | Exit | Bằng chứng |
|---|---|---|---|---|---|
| Run 1 | Executor (Claude Code) | 7.6.0 | `run-evidence.sh run-1 <pwsh> <keep>` → `python3 -I -B _architect/LAN-01-RV01-B00-R5/audit.py --pwsh <pwsh> --output <keep>` | generator `0`, tests `0` (31/31, 0 skipped) | [run-1/](Execution-Evidence/run-1/) |
| Run 2 | Executor (Claude Code) | 7.6.0 | như run 1 | generator `0`, tests `0` (31/31, 0 skipped) | [run-2/](Execution-Evidence/run-2/) |
| Independent | Nguyễn Đăng Viên — Founder / Independent Reviewer, WSL `Ky-Thuat`, chạy thủ công ([identity](Execution-Evidence/reviewer/reviewer-identity.txt)) | 7.6.0 (`/opt/pwsh-7.6.0/pwsh`, SHA `d1f62812…`) | `run-evidence.sh reviewer /opt/pwsh-7.6.0/pwsh /tmp/lan-r5-reviewer` trên `16ebb9f` | generator `0`, tests `0` (31/31) | [reviewer/](Execution-Evidence/reviewer/) — 5 SHA-256, `inputs.txt`, `input-blobs.txt` trùng run 1 |

SHA-256 năm ledger (run 1 = run 2; `cmp` 5/5 trùng từng byte; diff `ledger-sha256.txt` rỗng):

```text
e86e9b782d6472e5c4330723379f96aa2efc3a77c2cdd0d40d5a2ab1a2f6bee9  Scope.tsv
833db90ce1f8db2d62ea9f69c3caa8480f096758fc5976f544af884dbca92b6a  Candidates.tsv
57063ac6c4ca100812da6479f5a4ca1485906efa2b6210843a5bd193d8f97086  NativeBindings.tsv
d8aa9938f0fea0fbff4d18b1eca08e474b3d53026062c968c58c6f6c280c498b  SharedViewEdges.tsv
cd992c95e7f490115df51d214509cfb2fccd4c8925e5d1576a1021947b9927f3  AppsCallSites.tsv
```

Năm ledger trong thư mục này là bản sao của run 1 (SHA-256 kiểm lại khớp). `Scope`, `Candidates`, `NativeBindings`, `SharedViewEdges` trùng từng byte với bộ `8aa284e` (generator cũ), nên diff R4 → R5 vẫn là 22 hàng đã ghi ở [Superseded-8aa284e/R4-R5-Row-Diff.tsv](Execution-Evidence/Superseded-8aa284e/R4-R5-Row-Diff.tsv). `AppsCallSites.tsv` thay đổi hoàn toàn (schema AST).

Số liệu generator: 81 mục scope (37 AST, 37 boundary, 4 native, 3 runtime); 5.748 bản ghi AST; boundary CORE 4.702, CONTRACT 242, BOOTSTRAP 114, OUT_OF_SCOPE 72, N/A 618; 206 bản ghi trong catch; 44 native; 7 cạnh SharedViewEdges; 74 review lịch sử.

## F-02 — caller inventory (AppsCallSites.tsv)

157 site trên 137 `.ps1`: command 20, definition 8, dynamic-invocation 86, dynamic-load 27, dynamic-member 16. Không có chuỗi, `$function:` hay comment nào nhắc tên helper.

| Classification | Số site | Ghi chú |
|---|---|---|
| APPS_BRANCH_CALLER | 1 | `App/Defaults.UI.ps1:103` (worker:95) → `Open-DeployDefaultAppSettings` |
| PRODUCTION_CALLER | 8 | Helper khác, trong `Defaults.UI.ps1` L18/23/24/168 và `Defaults.Core.ps1` L72/75/97; boundary lấy từ Candidates |
| DEFINITION | 5 | `Defaults.Core.ps1` L29/63/80/87/95 |
| TEST_CALLER / TEST_DOUBLE_DEFINITION / TEST_ONLY | 11 / 3 / 8 | File TEST theo `Source-Roles.tsv` (CI) |
| REVIEWED_NOT_CALLER | 121 | 31 file production; căn cứ từng site trong [Caller-Review.tsv](Caller-Review.tsv): scriptblock literal đã AST, worker runspace nạp file khác Defaults.Core, script/executable gọi theo đường dẫn literal, factory .NET |
| BLOCKER / UNVERIFIED | 0 | |

Verdict: **PROVEN_APPS_ONLY**. Caller production của `Open-DeployDefaultAppSettings` = `{App/Defaults.UI.ps1:103}`, trùng kết luận trước nhưng nay có bằng chứng AST và review site động. Hai lượt AST (scanner R3 và Extract-Callers) trùng tập lời gọi helper trong scope B00.

Căn cứ visibility (SOURCE_VERIFIED): tại baseline chỉ `TechMaster-Deploy.ps1:16/24`, `PrinterConnect.Core.ps1:12` và worker `Defaults.UI.ps1:95` nạp `Defaults.Core.ps1`; `PrinterConnect.Core.ps1` chỉ được shell và worker `PrinterConnect.UI.ps1:90` nạp.

## Thay đổi generator so với `8aa284e`

| Thành phần | Thay đổi |
|---|---|
| `apps_call_sites()` | `git grep` + tên `Test-` → `Extract-Callers.ps1` + `Source-Roles.tsv` + `Caller-Review.tsv` + `callers.classify()`; anchor L95; caller Apps phải ở `worker:95`; đối chiếu chéo với Candidates |
| `check_consistency()` | Bảng `DECISIONS` kiểm Candidates, Boundary Matrix (nguyên văn), SharedViewEdges ↔ Scope ↔ Candidates |
| `main()` | Ghi `AppsCallSites.tsv` trước; dừng nếu verdict khác `PROVEN_APPS_ONLY` |
| Không đổi | `architecture()`, `check_invariants()`, `shared_view_edges()`, `matrix_section()`, `load_scope()`, scanner R3, review lịch sử |

## Còn UNVERIFIED

- **Tính độc lập**: reviewer là Founder (khác Executor); Architect quyết định vai trò này có đáp ứng yêu cầu reviewer độc lập của Directive §3 không. File `.tsv` của reviewer không có trong zip; đối chiếu theo danh sách SHA-256. `reviewer-identity.txt` được chép từ chat.
- Review 121 site động là đánh giá của Executor (SOURCE_VERIFIED theo đọc source); cần Architect kiểm độc lập.
- `App/Repair-Update.ps1:28` nạp `Update.Core.ps1` tải từ URL lúc chạy: nội dung runtime nằm ngoài baseline (site này không chạy trong session có helper).
- Giới hạn R4 giữ nguyên: AST/lexical không chứng minh runtime call graph; WPF event/FindName, scope worker, wrapper native, progress callback, payload nâng quyền, host EXE/PowerShell, I/O treo, race đóng cửa sổ, máy thật, Toshiba `0x000003eb`, Printer/SMB mạng khách, Project Sources gốc; G-03 runtime.
