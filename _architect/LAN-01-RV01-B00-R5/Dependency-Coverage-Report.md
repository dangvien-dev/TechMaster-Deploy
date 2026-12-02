# LAN-01 / RV01-B00-R5 — Dependency Coverage Report

Ngày 02/12/2026. Executor: Claude Code.

## Định danh

| Mục | Giá trị |
|---|---|
| Execution commit | Commit chứa báo cáo này trên nhánh `claude/lan-01-rv01-b00-r5` (PR #22). Mỗi run ghi `git rev-parse HEAD` vào `Execution-Evidence/<label>/environment.txt`. |
| PR #22 head lúc bắt đầu vòng | `3e20dc5adcc0b5722090c282707bdf24bf09424d` |
| Base / main | `6e4e0f4a8d6bf1ee3b6ba9de62a39c344f64f5a7` |
| Audit baseline | `47e60088296aad8634c5867e7dbd0b516169dad6`, version `2.2.31.0` |
| Input blobs | 137 `.ps1` tại audit baseline (danh sách sinh bởi `git ls-tree`, SHA-256 danh sách `a4a987080144f91de2ab53e5237c098aa72290b3a036c2ff621d04812fcf16ed`) và 81 mục [Scope-Inventory](Scope-Inventory.tsv) (không đổi) |
| PowerShell | 7.6.0 linux-x64, tarball `04517472…6023f` khớp `hashes.sha256` chính thức. **Chưa chạy được trong phiên này** (permission classifier). |

Hash generator/input tại execution commit được ghi theo từng run trong `inputs.txt` (do script tính, không chép tay). Tham chiếu khi soạn báo cáo: `audit.py` `2cb591a2…`, `callers.py` `a82ea9da…`, `Extract-Callers.ps1` `a9e547c1…`, `Source-Roles.tsv` `423b4d39…`, `Caller-Review.tsv` `92240bac…` (chỉ header), scanner R3 `audit.py` `99986a60…` / `Extract-Ast.ps1` `d6b21538…` (không đổi). Nếu khác `inputs.txt` của run, `inputs.txt` là chuẩn.

## Thực thi

| Run | Người chạy | PowerShell | Lệnh | Exit | SHA-256 5 ledger |
|---|---|---|---|---|---|
| Run 1 | Executor | 7.6.0 | `run-evidence.sh run-1 …` | **NOT EXECUTED** | — |
| Run 2 | Executor | 7.6.0 | `run-evidence.sh run-2 …` | **NOT EXECUTED** | — |
| Independent | Reviewer khác Executor (chưa chỉ định) | 7.6.0 | `run-evidence.sh reviewer …` | **NOT EXECUTED** | — |
| Unit test Python | Executor | không cần | `python3 -I -B -m unittest discover -s _architect/LAN-01-RV01-B00-R5/tests` | `0` — 31 test, 29 đạt, 2 SKIPPED (extractor) | — |

Không có ledger authoritative cho generator hiện hành. Năm ledger sinh tại `8aa284e` bằng generator cũ nằm ở [Superseded-8aa284e](Execution-Evidence/Superseded-8aa284e/) (lịch sử). Projection ở [Projection](Execution-Evidence/Projection/README.md) là NON-AUTHORITATIVE / PREVIEW.

## Thay đổi generator so với `8aa284e`

| Thành phần | Thay đổi | Ảnh hưởng dự kiến lên ledger |
|---|---|---|
| `apps_call_sites()` | Thay `git grep -w -F` + `Path.name.startswith("Test-")` bằng `Extract-Callers.ps1` (AST + token, toàn bộ 137 `.ps1`), `Source-Roles.tsv` (đối chiếu CI), `Caller-Review.tsv`, `callers.classify()`. Thêm anchor L95 (worker literal) và yêu cầu caller Apps có context `worker:95`. Đối chiếu chéo với lời gọi helper trong Candidates. | `AppsCallSites.tsv` đổi schema: `helper, file, line, column, blob, role, caller, context, syntax, classification, status, boundary, operand, note`; thêm site động/chuỗi có thể gọi helper. |
| `check_consistency()` (mới) | F-01: bảng `DECISIONS` kiểm Candidates, Boundary Matrix (nguyên văn), SharedViewEdges ↔ Scope ↔ Candidates. | Không đổi nội dung; run dừng nếu lệch. |
| `main()` | Ghi `AppsCallSites.tsv` trước, dừng nếu verdict khác `PROVEN_APPS_ONLY`; in thống kê classification/status và verdict. | Khi dừng: chỉ có `AppsCallSites.tsv`. |
| Không đổi | `architecture()`, `check_invariants()`, `shared_view_edges()`, `matrix_section()`, `load_scope()`, scanner R3, review lịch sử | `Scope`, `Candidates`, `NativeBindings`, `SharedViewEdges` dự kiến trùng từng byte với `8aa284e` nếu verdict PROVEN — **giả thuyết, cần run xác nhận**. |

## Còn UNVERIFIED

- Toàn bộ thực thi generator hiện hành (run 1, run 2, independent) và test extractor.
- Caller inventory AST của baseline: số site động/chuỗi trong session thấy helper, và verdict F-02. Có thể cần review từng site trước khi verdict đạt.
- Reviewer độc lập: chưa có danh tính/vai trò.
- CI trên head mới của PR #22 (kiểm sau khi push).
- Giới hạn R4 giữ nguyên: AST/lexical không chứng minh runtime call graph; WPF event/FindName, scope worker, wrapper native, progress callback, payload nâng quyền, host EXE/PowerShell, I/O treo, race đóng cửa sổ, máy thật, Toshiba `0x000003eb`, Printer/SMB mạng khách, Project Sources gốc; G-03 runtime.
