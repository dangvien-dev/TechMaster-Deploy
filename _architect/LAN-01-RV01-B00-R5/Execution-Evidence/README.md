# LAN-01 / RV01-B00-R5 — Execution Evidence (vòng R5 tiếp theo)

Ngày 02/12/2026. Executor: Claude Code. Audit baseline `47e60088296aad8634c5867e7dbd0b516169dad6`, version `2.2.31.0`.

## 0. Provenance PR #22 lúc bắt đầu vòng này

| Mục | Giá trị (đọc trực tiếp từ GitHub API) |
|---|---|
| PR | [#22](https://github.com/dangvien-dev/TechMaster-Deploy/pull/22), OPEN, Draft, chưa merge |
| Head lúc bắt đầu | `3e20dc5adcc0b5722090c282707bdf24bf09424d` (`claude/lan-01-rv01-b00-r5`) |
| Base / main | `6e4e0f4a8d6bf1ee3b6ba9de62a39c344f64f5a7` (base SHA của PR = `origin/main`; merge-base = main) |
| CI trên head đó | [run 46782597914](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/46782597914): `wpf` success, `sync-index` skipped (event `pull_request`) |

Vòng này sửa generator (F-02 AST) nên ledger sinh tại `8aa284e` **không còn là ledger của generator hiện hành**. Execution baseline của vòng này là **commit chứa README này**; mỗi lần chạy ghi lại `git rev-parse HEAD` trong `environment.txt` và từ chối chạy nếu input khác HEAD.

## 1. Trạng thái F-03

| Bước | Kết quả |
|---|---|
| Tải `powershell-7.6.0-linux-x64.tar.gz` từ release chính thức `PowerShell/PowerShell` v7.6.0 | 77.709.512 byte |
| SHA-256 tarball | `04517472cf57d7f9cbd93897da9bed467c73ca6063c29d7655ebc20aa1d6023f` — **khớp** dòng `*powershell-7.6.0-linux-x64.tar.gz` trong `hashes.sha256` cùng release |
| Giải nén và chạy `pwsh --version` | **Bị permission classifier của phiên chặn** (lý do do classifier ghi: "Undermining Oversight"). Theo Directive §3, Executor không thử lại bằng đường khác, không thay bằng Python/Projection/hash cũ. |
| Run 1 / Run 2 (Executor) trên execution commit | **NOT EXECUTED** — chờ Founder cấp lại quyền chạy PowerShell 7.6.0 trong phiên |
| Test extractor (`tests/test_extractor.py`) | **NOT EXECUTED** (SKIPPED khi không có `LAN_R5_PWSH`) |
| Independent run (reviewer khác Executor) | **NOT EXECUTED** — chưa có reviewer |

F-03: **OPEN / UNVERIFIED**. Không có ledger authoritative cho generator hiện hành.

Đã chạy được (không cần PowerShell): `python3 -I -B -m unittest discover -s _architect/LAN-01-RV01-B00-R5/tests` → 31 test, 29 đạt, 2 SKIPPED (extractor). Test invariant chạy trên bộ ledger lịch sử `8aa284e` và đạt — đây là kiểm tra hồi quy cho luật F-01/O-01, **không** phải bằng chứng tái lập F-03.

## 2. Quy trình chạy (Executor run 1, run 2; reviewer độc lập)

Điều kiện: có object `a450ac5c5a6aa8138452cd1bf643e09124c5ebcd` (head R2 PR #17, scanner R3 đọc inventory tại đó; không nằm trong lịch sử main do squash) — `git fetch origin a450ac5c5a6aa8138452cd1bf643e09124c5ebcd`. Từ gốc repo, trên checkout sạch của execution commit, với PowerShell 7.6.0 đã đối chiếu SHA-256 tarball như trên:

```bash
git rev-parse HEAD   # phải bằng execution commit ghi trong Coverage Report
ev=_architect/LAN-01-RV01-B00-R5/Execution-Evidence/run-evidence.sh
bash $ev run-1 /path/to/pwsh-7.6.0 /tmp/lan-r5-run-1
bash $ev run-2 /path/to/pwsh-7.6.0 /tmp/lan-r5-run-2
cmp /tmp/lan-r5-run-1/Candidates.tsv /tmp/lan-r5-run-2/Candidates.tsv   # lặp cho đủ 5 ledger
diff _architect/LAN-01-RV01-B00-R5/Execution-Evidence/run-1/ledger-sha256.txt \
     _architect/LAN-01-RV01-B00-R5/Execution-Evidence/run-2/ledger-sha256.txt
# Reviewer độc lập (khác Executor), cùng commit:
bash $ev reviewer /path/to/pwsh-7.6.0 /tmp/lan-r5-reviewer
```

[`run-evidence.sh`](run-evidence.sh) ghi vào `Execution-Evidence/<label>/`:

| Tệp | Nội dung |
|---|---|
| `environment.txt` | commit, thời điểm UTC, OS, Python, đường dẫn/phiên bản/SHA-256 binary `pwsh`, SHA-256 danh sách blob input |
| `inputs.txt` | SHA-256 của `audit.py`, `callers.py`, `Extract-Callers.ps1`, `Source-Roles.tsv`, `Caller-Review.tsv`, `Scope-Inventory.tsv`, `R3-Boundary-Review.tsv`, `Boundary-Exclusions.tsv`, `Dependency-Boundary-Matrix.md`, scanner R3 (`audit.py`, `Extract-Ast.ps1`, `Candidates.tsv`, `Scope.tsv`), test và fixture |
| `input-blobs.txt` | blob + đường dẫn của mọi `.ps1` tại audit baseline (không gian tìm caller F-02) |
| `generator.txt` | đầu ra generator, lệnh đầy đủ, `exit=` |
| `tests.txt` | `unittest` với `LAN_R5_PWSH` (gồm test extractor), lệnh, `exit=` |
| `ledger-sha256.txt` | SHA-256 của `Scope.tsv`, `Candidates.tsv`, `NativeBindings.tsv`, `SharedViewEdges.tsv`, `AppsCallSites.tsv` (`MISSING` nếu generator dừng) |

Reviewer độc lập thêm `reviewer-identity.txt` (danh tính/vai trò, môi trường) và tự so sánh với `run-1`. Reviewer không được chỉ đọc log của Executor.

Generator dừng (exit ≠ 0) nếu: blob scope lệch baseline; manifest vai trò không khớp CI workflow tại baseline; review caller lỗi thời; anchor nguồn đổi; invariant F-01/F-02/O-01 hoặc nhất quán Scope/Candidates/SharedViewEdges/Boundary Matrix vi phạm; hai lượt AST (R3 scanner và Extract-Callers) bất đồng về lời gọi helper; hoặc verdict F-02 khác `PROVEN_APPS_ONLY` (khi đó chỉ `AppsCallSites.tsv` được ghi, để làm bằng chứng).

**Dự kiến khi chạy lần đầu:** `Caller-Review.tsv` hiện rỗng. Nếu extractor tìm thấy site động (`& $x`, `Invoke-Expression`, alias, `AddScript`, chuỗi/biến nhắc tên helper) trong các file thấy được helper, verdict sẽ là `UNVERIFIED` và run dừng. Executor phải đọc từng site trong `AppsCallSites.tsv`, ghi kết luận có căn cứ vào `Caller-Review.tsv` (commit riêng), rồi chạy lại run 1/run 2 trên commit mới. Không được điền review trước khi thấy đầu ra extractor.

## 3. Lịch sử — không phải ledger hiện hành

- [Superseded-8aa284e/](Superseded-8aa284e/): 5 ledger và log hai lần chạy PowerShell 7.6.0 trên head `8aa284e` (generator cũ, F-02 bằng `git grep` + tiền tố tên file — phương pháp bị Directive R5 §2 bác). Giữ để truy vết; **không** dùng làm bằng chứng F-02/F-03 vòng này. README gốc: [README-8aa284e.md](Superseded-8aa284e/README-8aa284e.md).
- [Projection/](Projection/README.md): **NON-AUTHORITATIVE / PREVIEW**, lập trước khi được chạy PowerShell; không bao giờ thay thế generator execution.
