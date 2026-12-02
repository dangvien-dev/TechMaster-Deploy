# LAN-01 / RV01-B00-R6 — Dependency Coverage Report

Ngày 02/12/2026. Executor: Claude Code. R6 chỉ đổi F-02 so với [Coverage R5](../LAN-01-RV01-B00-R5/Dependency-Coverage-Report.md).

| Mục | Giá trị |
|---|---|
| Execution commit | `3ffdea9ddfc1b07ecc3fd829ee245888285efe4e` |
| Head R5 đã review | `384b5f12fd4fc1e7b30612ec9591af66f3803763` (Architect review `6144982851`) |
| Base / main | `6e4e0f4a8d6bf1ee3b6ba9de62a39c344f64f5a7` |
| Audit baseline | `47e60088296aad8634c5867e7dbd0b516169dad6`, version `2.2.31.0` |
| PowerShell | 7.6.0, binary `d1f628127a6f1e93cee55c0304031519a2c6ae977e7b6bfd26dbd0f76e69182b` |
| Input blobs | 137 `.ps1` baseline, SHA-256 danh sách `a4a987080144f91de2ab53e5237c098aa72290b3a036c2ff621d04812fcf16ed` (không đổi) |
| Hash generator/input | [run-1/inputs.txt](Execution-Evidence/run-1/inputs.txt) |
| Run 1 / Run 2 (Executor) | exit 0 / 0; tests 40/40; 5/5 ledger trùng từng byte |
| Independent rerun | Nguyen Dang Vien (Founder), host `DangVien` WSL2, Python 3.14.4, cùng binary pwsh; `lan-r6-rerun.sh` → generator `exit=0`, `PROVEN_APPS_ONLY`; tests 40/40 `exit=0`; `ledger-sha256.txt`, `inputs.txt`, `input-blobs.txt` trùng run 1; 5 `.tsv` thô trùng từng byte ledger R6 ([reviewer/](Execution-Evidence/reviewer/)) |

## Ledger

| Ledger | SHA-256 | So với R5 |
|---|---|---|
| `Scope.tsv` | `e86e9b78…` | trùng |
| `Candidates.tsv` | `833db90c…` | trùng (5.748 site, boundary không đổi) |
| `NativeBindings.tsv` | `57063ac6…` | trùng |
| `SharedViewEdges.tsv` | `d8aa9938…` | trùng |
| `AppsCallSites.tsv` | `c413dac315ef313f17e7cf5d03a0785aa8ee638a057e2d151cff2df75a6b4811` | đổi: 138 site (R5: 157) |

Input của F-01/O-01 trùng byte với R5: `Dependency-Boundary-Matrix.md`, `Scope-Inventory.tsv`, `R3-Boundary-Review.tsv`, `Boundary-Exclusions.tsv`, `Source-Roles.tsv`. Scanner R3 không đổi.

## F-02 — AppsCallSites.tsv

| Classification | Số site |
|---|---|
| APPS_BRANCH_CALLER | 1 (`App/Defaults.UI.ps1:103`, worker:95) |
| PRODUCTION_CALLER | 8 (helper ở lại scope) |
| DEFINITION | 5 |
| TEST_CALLER / TEST_DOUBLE_DEFINITION / TEST_ONLY | 11 / 3 / 12 |
| REVIEWED_NOT_CALLER | 98 (75 dynamic-invocation, 11 dynamic-load, 11 dynamic-member, 1 worker-dynamic) |
| BLOCKER / UNVERIFIED | 0 |

Verdict **PROVEN_APPS_ONLY**. Ngoài 98 site trên, [Caller-Review.tsv](Caller-Review.tsv) có 16 review cạnh. Mỗi review cạnh ghi target của một dynamic load hoặc lời gọi script; target này quyết định file chứa nó không thấy helper.

Tổng giảm từ 157 site (R5) xuống 138. Nguyên nhân: 11 site R5 nay là cạnh đã phân giải; các file mà load đã có target thì ra khỏi phạm vi; có thêm 6 site mới. Danh sách đầy đủ nằm trong hai ledger, có thể so trực tiếp.

## Còn UNVERIFIED

- Review 114 dòng (98 site + 16 cạnh) là đánh giá của Executor theo source (SOURCE_VERIFIED), chờ Architect kiểm. Đúng sai của 16 target cạnh quyết định phạm vi nên cần được kiểm riêng.
- `App/Repair-Update.ps1:28` nạp `Update.Core.ps1` tải về lúc chạy; target ghi `App/Update.Core.ps1` theo URL của chính repo, còn nội dung runtime nằm ngoài baseline.
- Giới hạn R4/R5 giữ nguyên: AST/lexical không chứng minh runtime call graph; G-03 runtime; máy thật; Project Sources gốc.
