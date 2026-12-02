# LAN-01 / RV01-B00-R5 — Execution Evidence

Ngày 02/12/2026. Executor: Claude Code. Base main `6e4e0f4a8d6bf1ee3b6ba9de62a39c344f64f5a7` (PR #21 merge; R5 tạo từ `239d74051e342380b0896662a0eed4e098b35edf`, diff giữa hai commit chỉ thêm báo cáo post-merge), audit baseline `47e60088296aad8634c5867e7dbd0b516169dad6`, version `2.2.31.0`.

## 1. PowerShell 7.6.0 — execution

| Bước | Kết quả |
|---|---|
| Tải `powershell-7.6.0-linux-x64.tar.gz` từ GitHub Release chính thức `PowerShell/PowerShell` v7.6.0 | 77.709.512 byte |
| SHA-256 tarball | `04517472cf57d7f9cbd93897da9bed467c73ca6063c29d7655ebc20aa1d6023f` |
| Đối chiếu `hashes.sha256` của cùng release (UTF-16, chuyển UTF-8) | Dòng `04517472…6023f *powershell-7.6.0-linux-x64.tar.gz` — **khớp** |
| Giải nén và chạy `pwsh --version` lần 1–2 | Bị permission classifier của phiên chặn (review post-merge và R5). Không thử lại, không né kiểm soát. |
| Founder cho phép chạy PowerShell 7.6.0 (02/12/2026) | `pwsh --version` → `PowerShell 7.6.0`, exit 0; binary SHA-256 `d1f628127a6f1e93cee55c0304031519a2c6ae977e7b6bfd26dbd0f76e69182b` |

Trước khi Founder cho phép, F-03 giữ BLOCKED và không có ledger R5. Sau khi được phép, Executor chạy bước 1–2 dưới đây trên head `8aa284e9a9ab6fd5e7060ce938b2f459a8c8698d`:

| Tệp | Nội dung |
|---|---|
| [environment-executor.txt](environment-executor.txt) | Head, thời điểm UTC, OS, Python 3.13.18, PowerShell 7.6.0, SHA-256 tarball/binary, SHA-256 `audit.py` |
| [generator-run-1.log](generator-run-1.log), [generator-run-2.log](generator-run-2.log) | Đầu ra generator, lệnh, `exit=0` |
| [ledger-sha256-run-1.txt](ledger-sha256-run-1.txt), [ledger-sha256-run-2.txt](ledger-sha256-run-2.txt) | SHA-256 của 5 ledger; hai tệp trùng nhau |
| [ledger-reconciliation.txt](ledger-reconciliation.txt) | Đối chiếu R4 → R5 và với Projection |
| [R4-R5-Row-Diff.tsv](R4-R5-Row-Diff.tsv) | 22 hàng thay đổi, lấy từ ledger đã sinh |

Kết quả: **EXECUTION_VERIFIED (Executor)**. F-03 hết BLOCKED nhưng vẫn **OPEN** tới khi bước 3 (reviewer độc lập) hoàn tất; Executor không tự nghiệm thu.

### Quy trình bắt buộc khi có môi trường được phép

Chỉ thực hiện khi PowerShell 7.6.0 thực sự chạy được mà không vượt kiểm soát. Không đưa tệp Projection thành ledger chính thức. Bước 1–2 đã hoàn tất; bước 3 đang chờ.

1. **Executor sinh ledger** từ gốc repo trên head R5, ghi các tệp trong `Execution-Evidence/`:

```bash
r5=_architect/LAN-01-RV01-B00-R5; ev=$r5/Execution-Evidence; pwsh=/path/to/pwsh-7.6.0
{ git rev-parse HEAD; uname -a; python3 --version; "$pwsh" --version; sha256sum "$pwsh"; } > "$ev/environment-executor.txt"
for run in 1 2; do
  out=$(mktemp -d)
  set +e; python3 -I -B "$r5/audit.py" --pwsh "$pwsh" --output "$out" > "$ev/generator-run-$run.log" 2>&1; code=$?; set -e
  echo "command: python3 -I -B $r5/audit.py --pwsh <pwsh-7.6.0> --output <tmp>" >> "$ev/generator-run-$run.log"
  echo "exit=$code" >> "$ev/generator-run-$run.log"
  (cd "$out" && sha256sum Scope.tsv Candidates.tsv NativeBindings.tsv SharedViewEdges.tsv AppsCallSites.tsv) > "$ev/ledger-sha256-run-$run.txt"
  [ "$run" = 1 ] && cp "$out"/{Scope,Candidates,NativeBindings,SharedViewEdges,AppsCallSites}.tsv "$r5/"
done
cmp "$ev/ledger-sha256-run-1.txt" "$ev/ledger-sha256-run-2.txt"
```

2. **Executor đối chiếu**: số liệu boundary và diff từng hàng so với `R4/Candidates.tsv`; nếu khác Projection, ghi khác biệt và giải thích trong Coverage Report.
3. **Reviewer độc lập** (khác Executor) chạy lại cùng lệnh trên cùng head, lưu `environment-reviewer.txt`, `reviewer-run.log` (kèm `exit=`) và `ledger-sha256-reviewer.txt`, `cmp` với run 1. Chỉ sau bước này mới chuyển Architect nghiệm thu.

Đầu ra bắt buộc: `Scope.tsv`, `Candidates.tsv`, `NativeBindings.tsv`, `SharedViewEdges.tsv`, `AppsCallSites.tsv`.

Đầu ra kỳ vọng: `Scope.tsv`, `Candidates.tsv`, `NativeBindings.tsv`, `SharedViewEdges.tsv`, `AppsCallSites.tsv`. Generator fail nếu: blob scope lệch baseline, site R3 lịch sử thiếu/đổi đích, anchor nguồn đổi, invariant F-01/F-02 tái diễn, hoặc `Open-DeployDefaultAppSettings` có caller production ngoài `Defaults.UI.ps1:103` (BLOCKER).

## 2. Hash đầu vào

```text
c7eed3746195c2d10d3486fb2d4c4731298b9118f03820788df0e614ad569f29  LAN-01-RV01-B00-R5/audit.py
e86e9b782d6472e5c4330723379f96aa2efc3a77c2cdd0d40d5a2ab1a2f6bee9  LAN-01-RV01-B00-R5/Scope-Inventory.tsv
a590c3451f03f37b4d0272cda90d0ad51d480c047ab88fe9a8721519c50ba2af  LAN-01-RV01-B00-R5/R3-Boundary-Review.tsv
8a70639efc47fbc03f48b875b95ed9c5ca67d6b6c2a9f132695c0477ebccdde2  LAN-01-RV01-B00-R5/Boundary-Exclusions.tsv
99986a605f2c077eccb04b1de821b488df560facb22105ada6e10e678d845d52  LAN-01-RV01-B00-R3/audit.py
b7899ab09e5a758759c92153bd1d7fa899492dc9c86879dc91d25204b7748ea1  LAN-01-RV01-B00-R3/Candidates.tsv
3d2c48ce492b6972a2b0ccfb17c1258631f9deaccb1edf692c5bfb22386f3a03  LAN-01-RV01-B00-R3/Scope.tsv
563f3bfb5f8e08a4fc8d171b6ae2816d758a28fe25046048d3e129bbe15d6d94  LAN-01-RV01-B00-R4/Candidates.tsv
```

`Scope-Inventory.tsv`, `R3-Boundary-Review.tsv`, `Boundary-Exclusions.tsv` sao từ R4 không đổi (cùng SHA-256 với R4). Scanner R3 không sửa.

## 3. Projection — **không phải ledger R5** (lịch sử, lập trước khi được phép chạy PowerShell)

Thư mục [Projection](Projection/) chứa kết quả chạy `project.py` (Python 3, không PowerShell): nạp `audit.py` R5, áp `architecture()`, `matrix_section()`, `check_invariants()`, `shared_view_edges()` và `apps_call_sites()` lên **các hàng AST của `R4/Candidates.tsv`**. Mục đích duy nhất: cho Architect xem trước tác động của thay đổi luật và kiểm logic/anchor của tooling mới.

Giới hạn: không parse lại source, không chứng minh AST R5 trùng R4, không thay thế lần sinh bằng PowerShell 7.6.0, không dùng để PASS F-03 hay LL-LAN-006.

Lệnh: `python3 -I -B Execution-Evidence/Projection/project.py _architect/LAN-01-RV01-B00-R5 <out>` từ gốc repo. Kết quả (sau quyết định O-01): 5.748 hàng, 22 hàng đổi boundary (F-01 7, F-02 8, O-01 7); hai lần chạy khớp từng byte; invariant và mọi anchor qua; tập caller production của `Open-DeployDefaultAppSettings` = `{App/Defaults.UI.ps1:103}`.

```text
3fa5c4aac5f9b30034936f806021e210a900f58c69081c333789f3eab23412ca  Projected-AppsCallSites.tsv
4903c734f798828251dede595eac8ad0f5d9bec0fd80361b728c1c565d4ec3a8  Projected-Row-Diff.tsv
d8aa9938f0fea0fbff4d18b1eca08e474b3d53026062c968c58c6f6c280c498b  Projected-SharedViewEdges.tsv
f2da8d1fd69b197a415fb8276b2d34648e92d6ba4a507318d2fe6c002b934d89  project.py
```
