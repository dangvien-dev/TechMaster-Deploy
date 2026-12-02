# LAN-01 / RV01-B00-R7 — Dependency Coverage Report

Ngày 02/12/2026. Executor: Claude Code. R7 chỉ đổi luật kiểm `target` của review cạnh trong F-02 so với [Coverage R6](../LAN-01-RV01-B00-R6/Dependency-Coverage-Report.md).

| Mục | Giá trị |
|---|---|
| Execution commit | `ba9166ff3e5def8a0830f7214fb3ab43f2ed70c5` |
| Head R6 đã review | `5f8f7cce9032d2face2bcd25c547912c360e1b26` (Architect review `6145843895`) |
| Audit baseline | `47e60088296aad8634c5867e7dbd0b516169dad6`, version `2.2.31.0` |
| PowerShell | 7.6.0, binary `d1f628127a6f1e93cee55c0304031519a2c6ae977e7b6bfd26dbd0f76e69182b` |
| Input blobs | 137 `.ps1` baseline, SHA-256 danh sách `a4a987080144f91de2ab53e5237c098aa72290b3a036c2ff621d04812fcf16ed` (không đổi) |
| Hash generator/input | [run-1/inputs.txt](Execution-Evidence/run-1/inputs.txt) |
| Run 1 / Run 2 (Executor) | exit 0 / 0; tests 55/55; 5/5 ledger trùng từng byte |
| Independent rerun | host `Ky-Thuat` WSL2, Python 3.14.4, cùng binary pwsh; chạy **thủ công** `run-evidence.sh reviewer` (không dùng `lan-r7-rerun.sh`) → generator `exit=0`, `PROVEN_APPS_ONLY`; tests 55/55 `exit=0`; `ledger-sha256.txt`, `inputs.txt`, `input-blobs.txt` trùng run 1; 5 `.tsv` thô trùng từng byte ledger R7. `reviewer-identity.txt` còn placeholder ở dòng `Reviewer:` (chưa ghi họ tên/vai trò) ([reviewer/](Execution-Evidence/reviewer/)) |

## Ledger

| Ledger | SHA-256 | So với R6 |
|---|---|---|
| `Scope.tsv` | `e86e9b78…` | trùng (trùng R5) |
| `Candidates.tsv` | `833db90c…` | trùng (trùng R5) |
| `NativeBindings.tsv` | `57063ac6…` | trùng (trùng R5) |
| `SharedViewEdges.tsv` | `d8aa9938…` | trùng (trùng R5) |
| `AppsCallSites.tsv` | `c413dac315ef313f17e7cf5d03a0785aa8ee638a057e2d151cff2df75a6b4811` | trùng: 138 site |

Input không đổi so với R6 (trùng byte): `Caller-Review.tsv`, `Source-Roles.tsv`, `Scope-Inventory.tsv`, `R3-Boundary-Review.tsv`, `Boundary-Exclusions.tsv`, `Dependency-Boundary-Matrix.md`, `Extract-Callers.ps1`. Đổi: `callers.py` (luật target), `audit.py` (chỉ docstring), tests, `run-evidence.sh` (đường dẫn R7). Scanner R3 không đổi.

## F-02 — AppsCallSites.tsv

Phân loại giữ như R6: 1 APPS_BRANCH_CALLER (`App/Defaults.UI.ps1:103`, worker:95), 8 PRODUCTION_CALLER, 5 DEFINITION, 11/3/12 TEST_CALLER/TEST_DOUBLE_DEFINITION/TEST_ONLY, 98 REVIEWED_NOT_CALLER; 0 BLOCKER, 0 UNVERIFIED. Verdict **PROVEN_APPS_ONLY**.

Áp luật R7 lên [Caller-Review.tsv](Caller-Review.tsv) (114 dòng): 0 review `script-invoke`; 75 review target `-`, tất cả là `dynamic-invocation`, không operand nào chứa `.ps1`; 27 review có target, đều là `.ps1` trong baseline; 12 review `dynamic-member`/`worker-dynamic` không có target. Generator nạp bảng bằng `load_reviews()` mới không lỗi.

## Còn UNVERIFIED

- Review 114 dòng là đánh giá của Executor theo source (SOURCE_VERIFIED), Architect đã kiểm ở R6.
- `-` của 75 `dynamic-invocation` vẫn dựa trên rationale của reviewer (executable, scriptblock, .NET); code chỉ chặn trường hợp operand tự nêu `.ps1`.
- Giới hạn R4/R5/R6 giữ nguyên: AST/lexical không chứng minh runtime call graph; G-03 runtime; máy thật; Project Sources gốc.
