# LAN-01 / RV01-B00-R6 — Execution Evidence

Ngày 02/12/2026. Executor: Claude Code. Execution commit `3ffdea9ddfc1b07ecc3fd829ee245888285efe4e` (nhánh `claude/lan-01-rv01-b00-r5`, PR #22). Audit baseline `47e60088296aad8634c5867e7dbd0b516169dad6`. Commit sau execution commit chỉ thêm evidence, ledger và tài liệu không phải input generator (đối chiếu bằng `inputs.txt`).

## Trạng thái

| Run | Người chạy | Kết quả | Thư mục |
|---|---|---|---|
| Run 1 | Executor (Claude Code), container Linux, Python 3.13.18, PowerShell 7.6.0 (binary `d1f628127a6f1e93cee55c0304031519a2c6ae977e7b6bfd26dbd0f76e69182b`) | generator `exit=0`, verdict `PROVEN_APPS_ONLY`; tests 40/40, 0 skipped, `exit=0` | [run-1/](run-1/) |
| Run 2 | Executor, như run 1 | như run 1 | [run-2/](run-2/) |
| So sánh | — | `cmp` 5/5 ledger trùng từng byte; `ledger-sha256.txt` và `inputs.txt` trùng | — |
| Independent rerun | Nguyen Dang Vien (Founder) | host `DangVien` WSL2, Python 3.14.4, cùng binary pwsh; `lan-r6-rerun.sh` → generator `exit=0`, `PROVEN_APPS_ONLY`; tests 40/40 `exit=0`; `ledger-sha256.txt`, `inputs.txt`, `input-blobs.txt` trùng run 1; 5 `.tsv` thô trùng từng byte ledger R6 | [reviewer/](reviewer/) (+ [ledgers/](reviewer/ledgers/), [đối chiếu](reviewer/executor-comparison.txt)) |

SHA-256 năm ledger (run 1 = run 2):

```text
e86e9b782d6472e5c4330723379f96aa2efc3a77c2cdd0d40d5a2ab1a2f6bee9  Scope.tsv
833db90ce1f8db2d62ea9f69c3caa8480f096758fc5976f544af884dbca92b6a  Candidates.tsv
57063ac6c4ca100812da6479f5a4ca1485906efa2b6210843a5bd193d8f97086  NativeBindings.tsv
d8aa9938f0fea0fbff4d18b1eca08e474b3d53026062c968c58c6f6c280c498b  SharedViewEdges.tsv
c413dac315ef313f17e7cf5d03a0785aa8ee638a057e2d151cff2df75a6b4811  AppsCallSites.tsv
```

Bốn SHA đầu trùng ledger R5 (F-01/O-01 đã ACCEPT); chỉ `AppsCallSites.tsv` đổi.

Trong lúc chuẩn bị, commit `566c094` lỡ chứa một file `__pycache__/callers.cpython-313.pyc`. File này được gỡ ở `3ffdea9` trước khi chạy run 1/run 2; không có run nào chạy trên `566c094`.

## Quy trình independent rerun (R6)

Điều kiện:
- PowerShell 7.6.0 có tarball SHA-256 `04517472cf57d7f9cbd93897da9bed467c73ca6063c29d7655ebc20aa1d6023f`.
- Có object `a450ac5c5a6aa8138452cd1bf643e09124c5ebcd`.

Chạy trên checkout sạch của **`3ffdea9`**, không dùng R5:

```bash
git fetch origin claude/lan-01-rv01-b00-r5 a450ac5c5a6aa8138452cd1bf643e09124c5ebcd
git checkout --detach 3ffdea9ddfc1b07ecc3fd829ee245888285efe4e
bash _architect/LAN-01-RV01-B00-R6/Execution-Evidence/run-evidence.sh reviewer /opt/pwsh-7.6.0/pwsh /tmp/lan-r6-reviewer
diff _architect/LAN-01-RV01-B00-R6/Execution-Evidence/reviewer/ledger-sha256.txt <(git show origin/claude/lan-01-rv01-b00-r5:_architect/LAN-01-RV01-B00-R6/Execution-Evidence/run-1/ledger-sha256.txt)
```

Gửi lại cả thư mục `Execution-Evidence/reviewer/` kèm `reviewer-identity.txt` đã lưu và các file `.tsv` trong `/tmp/lan-r6-reviewer`. Architect ghi nhận gói R5 thiếu raw TSV.

Có thể dùng [`lan-r6-rerun.sh`](lan-r6-rerun.sh) để làm trọn quy trình trên WSL/Ubuntu mà không cần sudo hay đăng nhập GitHub: tải và kiểm SHA PowerShell 7.6.0, clone, checkout `3ffdea9`, chạy `run-evidence.sh`, so với run-1, ghi `reviewer-identity.txt` (reviewer tự nhập), đóng gói zip kèm `.tsv`. Script do Executor soạn; reviewer nên đọc trước khi chạy, và `reviewer-identity.txt` ghi lại điều này.

[`run-evidence.sh`](run-evidence.sh) dừng nếu input khác HEAD hoặc thiếu `a450ac5`. Script ghi `environment.txt`, `inputs.txt`, `input-blobs.txt`, `generator.txt`, `tests.txt` và `ledger-sha256.txt`.
