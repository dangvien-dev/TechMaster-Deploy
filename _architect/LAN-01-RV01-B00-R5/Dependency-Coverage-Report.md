# LAN-01 / RV01-B00-R5 — Dependency Coverage Report

Ngày 02/12/2026. Base main `6e4e0f4a8d6bf1ee3b6ba9de62a39c344f64f5a7` (PR #21 merge; R5 tạo từ `239d74051e342380b0896662a0eed4e098b35edf`, diff giữa hai commit chỉ thêm báo cáo post-merge), audit baseline `47e60088296aad8634c5867e7dbd0b516169dad6`, version `2.2.31.0`. R5 được định danh bằng commit chứa báo cáo này trên Draft PR R5.

## Trạng thái thực thi

| Hạng mục | Kết quả |
|---|---|
| PowerShell | 7.6.0 linux-x64 từ release chính thức; SHA-256 tarball `04517472…6023f` khớp `hashes.sha256`; binary `d1f62812…9182b`. Founder cho phép chạy ngày 02/12/2026. |
| Head | `8aa284e9a9ab6fd5e7060ce938b2f459a8c8698d` (base main `6e4e0f4`) |
| Lệnh | `python3 -I -B _architect/LAN-01-RV01-B00-R5/audit.py --pwsh <pwsh-7.6.0> --output <tmp>` (Python 3.13.18) |
| Exit code | Run 1: `0`; run 2: `0` ([log 1](Execution-Evidence/generator-run-1.log), [log 2](Execution-Evidence/generator-run-2.log), [môi trường](Execution-Evidence/environment-executor.txt)) |
| Ledger R5 | `Scope.tsv`, `Candidates.tsv`, `NativeBindings.tsv`, `SharedViewEdges.tsv`, `AppsCallSites.tsv` — sinh bởi run 1 |
| Tái lập | Hai lần chạy khớp từng byte (danh sách SHA-256 trùng) — **EXECUTION_VERIFIED (Executor)** |
| Tái chạy độc lập | **UNVERIFIED** — chờ reviewer khác Executor |

SHA-256 ledger R5:

```text
e86e9b782d6472e5c4330723379f96aa2efc3a77c2cdd0d40d5a2ab1a2f6bee9  Scope.tsv
833db90ce1f8db2d62ea9f69c3caa8480f096758fc5976f544af884dbca92b6a  Candidates.tsv
57063ac6c4ca100812da6479f5a4ca1485906efa2b6210843a5bd193d8f97086  NativeBindings.tsv
d8aa9938f0fea0fbff4d18b1eca08e474b3d53026062c968c58c6f6c280c498b  SharedViewEdges.tsv
3fa5c4aac5f9b30034936f806021e210a900f58c69081c333789f3eab23412ca  AppsCallSites.tsv
```

Số liệu generator: 81 mục scope (37 AST, 37 boundary, 4 native, 3 runtime); 5.748 bản ghi AST; category INTERNAL 2.799, EXTERNAL 2.758, WINDOWS_CMDLET 83, OUT_OF_SCOPE 53, NATIVE_API 33, DYNAMIC 22; 206 bản ghi trong catch; 44 native; 74 review lịch sử (52/17/3/2); 7 cạnh SharedViewEdges; 27 site AppsCallSites.

## Thay đổi generator R4 → R5

| Hàm | Thay đổi | Ảnh hưởng dự kiến |
|---|---|---|
| `architecture()` | Thứ tự: progress L150/L157 → shared-view (L13–26, 154, 155) → **O-01 site cấp cao nhất L132/184/185/190** → Apps-only UI → **caller `Open-DeployDefaultAppSettings` trong Defaults.Core** → luật R4 còn lại. Tập Apps-only bỏ L15/17/18/19. | F-01, F-02, O-01 |
| `check_invariants()` (mới) | Fail nếu site L13–26 không CORE, site trong thân/call site `Open-DeployDefaultAppSettings` không OUT_OF_SCOPE, hoặc phân tách O-01 tại L132/184/185/190 (cấp cao nhất CORE, `scriptblock:` OUT_OF_SCOPE) bị đảo. | Chống tái diễn LL-LAN-007 |
| `apps_call_sites()` (mới) | `git grep -w -F` toàn cây baseline cho 5 helper Apps; phân loại definition / production-call / test-fixture; production-call phải có trong Candidates; tập caller production của `Open-DeployDefaultAppSettings` phải là `{App/Defaults.UI.ps1:103}`, khác thì **BLOCKER**. Ghi `AppsCallSites.tsv`. | F-02 |
| `shared_view_edges()` | Thêm cột `evidence`; ghi `Test-DeployDefaultAppChoice` vào cạnh L13–26; thêm 3 cạnh G-03 và anchor L112/148/194/195, `Wpf.Runtime.ps1:292–300`; fail nếu Defaults.UI gọi `Request-DeployWorkCancel`. | G-03 |
| Không đổi | `load_scope`, `matrix_section`, scanner R3, `R3-Boundary-Review.tsv`, `Scope-Inventory.tsv` | — |

## So sánh R4 → R5 (ledger đã sinh)

Đối chiếu `R4/Candidates.tsv` với `R5/Candidates.tsv` ([đối chiếu](Execution-Evidence/ledger-reconciliation.txt)): cùng 5.748 hàng, cùng thứ tự và cột; 0 hàng khác ngoài `boundary`, `boundary_rationale`, `matrix_section`. `Scope.tsv` và `NativeBindings.tsv` trùng từng byte với R4.

| Boundary | R4 | R5 | Δ | Giải thích |
|---|---|---|---|---|
| CORE_DEPENDENCY | 4.694 | 4.702 | +8 | +7 (L15–19) +7 (O-01) −6 (thân `Open-DeployDefaultAppSettings`) |
| CONTRACT_DEPENDENCY | 244 | 242 | −2 | `Start-Process` L104, L105 trong thân Apps |
| BOOTSTRAP_DEPENDENCY | 114 | 114 | 0 | |
| OUT_OF_SCOPE | 78 | 72 | −6 | −7 (F-01) −7 (O-01) +8 (F-02) |
| N/A (structural) | 618 | 618 | 0 | catch L105 giữ N/A |
| Tổng | 5.748 | 5.748 | 0 | Số site, category AST, blob không đổi |

22 hàng đổi boundary, liệt kê ở [R4-R5-Row-Diff.tsv](Execution-Evidence/R4-R5-Row-Diff.tsv). `matrix_section` đổi theo: L15–19 và 7 site O-01 `exclusions` → `printer-defaults`; thân Apps `printer-defaults`/`contracts` → `exclusions`. SharedViewEdges: 4 → 7 cạnh. AppsCallSites: 27 site (5 definition, 8 production-call, 14 test-fixture).

Ledger đã sinh trùng Projection trước đó: tập 22 hàng thay đổi giống hệt; `SharedViewEdges.tsv` và `AppsCallSites.tsv` trùng từng byte với tệp projection. Projection giữ làm lịch sử, không phải ledger chính thức.

## Giới hạn

Giữ nguyên giới hạn R4: AST/lexical không chứng minh runtime call graph; WPF event/FindName, scope worker, wrapper native, progress callback, payload nâng quyền, EXE/PowerShell host, I/O treo, race đóng cửa sổ, máy thật, Toshiba `0x000003eb`, Printer/SMB mạng khách và Project Sources gốc vẫn **UNVERIFIED**. CI chỉ chứng minh các bước workflow.
