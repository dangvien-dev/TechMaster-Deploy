# LAN-01 / RV01-B00-R5 — Dependency Coverage Report

Ngày 02/12/2026. Base main `6e4e0f4a8d6bf1ee3b6ba9de62a39c344f64f5a7` (PR #21 merge; R5 tạo từ `239d74051e342380b0896662a0eed4e098b35edf`, diff giữa hai commit chỉ thêm báo cáo post-merge), audit baseline `47e60088296aad8634c5867e7dbd0b516169dad6`, version `2.2.31.0`. R5 được định danh bằng commit chứa báo cáo này trên Draft PR R5.

## Trạng thái thực thi

| Hạng mục | Kết quả |
|---|---|
| PowerShell | 7.6.0 linux-x64, SHA-256 `04517472…6023f` khớp `hashes.sha256` chính thức. **Không chạy được**: permission classifier của phiên chặn. |
| Lệnh generator | `python3 -I -B _architect/LAN-01-RV01-B00-R5/audit.py --pwsh <pwsh-7.6.0> --output <dir>` — **chưa chạy** |
| Exit code / log | Không có |
| Ledger R5 (`Scope.tsv`, `Candidates.tsv`, `NativeBindings.tsv`, `SharedViewEdges.tsv`, `AppsCallSites.tsv`) | **Chưa sinh** — không sao chép từ R4, không thay bằng Python |
| SHA-256 ledger R5 | Không có |
| Reproducibility | **UNVERIFIED** |

Chi tiết: [Execution Evidence](Execution-Evidence/README.md).

## Thay đổi generator R4 → R5

| Hàm | Thay đổi | Ảnh hưởng dự kiến |
|---|---|---|
| `architecture()` | Thứ tự: progress L150/L157 → shared-view (L13–26, 154, 155) → **O-01 site cấp cao nhất L132/184/185/190** → Apps-only UI → **caller `Open-DeployDefaultAppSettings` trong Defaults.Core** → luật R4 còn lại. Tập Apps-only bỏ L15/17/18/19. | F-01, F-02, O-01 |
| `check_invariants()` (mới) | Fail nếu site L13–26 không CORE, site trong thân/call site `Open-DeployDefaultAppSettings` không OUT_OF_SCOPE, hoặc phân tách O-01 tại L132/184/185/190 (cấp cao nhất CORE, `scriptblock:` OUT_OF_SCOPE) bị đảo. | Chống tái diễn LL-LAN-007 |
| `apps_call_sites()` (mới) | `git grep -w -F` toàn cây baseline cho 5 helper Apps; phân loại definition / production-call / test-fixture; production-call phải có trong Candidates; tập caller production của `Open-DeployDefaultAppSettings` phải là `{App/Defaults.UI.ps1:103}`, khác thì **BLOCKER**. Ghi `AppsCallSites.tsv`. | F-02 |
| `shared_view_edges()` | Thêm cột `evidence`; ghi `Test-DeployDefaultAppChoice` vào cạnh L13–26; thêm 3 cạnh G-03 và anchor L112/148/194/195, `Wpf.Runtime.ps1:292–300`; fail nếu Defaults.UI gọi `Request-DeployWorkCancel`. | G-03 |
| Không đổi | `load_scope`, `matrix_section`, scanner R3, `R3-Boundary-Review.tsv`, `Scope-Inventory.tsv` | — |

## So sánh R4 → R5 (PROJECTION, không phải kết quả generator)

Áp logic R5 lên các hàng AST của `R4/Candidates.tsv` (giả định AST không đổi — cùng blob, cùng scanner, chưa kiểm bằng PowerShell):

| Boundary | R4 (đã sinh) | R5 projection | Δ | Giải thích |
|---|---|---|---|---|
| CORE_DEPENDENCY | 4.694 | 4.702 | +8 | +7 (L15–19) +7 (O-01) −6 (thân `Open-DeployDefaultAppSettings`) |
| CONTRACT_DEPENDENCY | 244 | 242 | −2 | `Start-Process` L104, L105 trong thân Apps |
| BOOTSTRAP_DEPENDENCY | 114 | 114 | 0 | |
| OUT_OF_SCOPE | 78 | 72 | −6 | −7 (F-01) −7 (O-01) +8 (F-02) |
| N/A (structural) | 618 | 618 | 0 | catch L105 giữ N/A |
| Tổng | 5.748 | 5.748 | 0 | Số site, category AST, blob không đổi |

22 hàng đổi boundary, liệt kê ở [Projected-Row-Diff.tsv](Execution-Evidence/Projection/Projected-Row-Diff.tsv). `matrix_section` đổi theo: L15–19 và 7 site O-01 `exclusions` → `printer-defaults`; thân Apps `printer-defaults`/`contracts` → `exclusions`. SharedViewEdges: 4 → 7 cạnh. AppsCallSites: 27 site (5 definition, 8 production-call, 14 test-fixture).

Các số trên **phải** được xác nhận lại bằng lần sinh PowerShell 7.6.0; nếu lệch, ghi diff thực tế và giải thích.

## Giới hạn

Giữ nguyên giới hạn R4: AST/lexical không chứng minh runtime call graph; WPF event/FindName, scope worker, wrapper native, progress callback, payload nâng quyền, EXE/PowerShell host, I/O treo, race đóng cửa sổ, máy thật, Toshiba `0x000003eb`, Printer/SMB mạng khách và Project Sources gốc vẫn **UNVERIFIED**. CI chỉ chứng minh các bước workflow.
