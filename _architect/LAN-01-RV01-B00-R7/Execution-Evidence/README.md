# LAN-01 / RV01-B00-R7 — Execution Evidence

Ngày 02/12/2026. Executor: Claude Code. Execution commit `ba9166ff3e5def8a0830f7214fb3ab43f2ed70c5` (nhánh `claude/lan-01-rv01-b00-r5`, PR #22). Audit baseline `47e60088296aad8634c5867e7dbd0b516169dad6`. Commit sau execution commit chỉ thêm evidence, ledger và tài liệu không phải input generator (đối chiếu bằng `inputs.txt`).

## Trạng thái

| Run | Người chạy | Kết quả | Thư mục |
|---|---|---|---|
| Run 1 | Executor (Claude Code), container Linux, Python 3.13.18, PowerShell 7.6.0 (binary `d1f628127a6f1e93cee55c0304031519a2c6ae977e7b6bfd26dbd0f76e69182b`) | generator `exit=0`, verdict `PROVEN_APPS_ONLY`; tests 55/55, 0 skipped, `exit=0` | [run-1/](run-1/) |
| Run 2 | Executor, như run 1 | như run 1 | [run-2/](run-2/) |
| So sánh | — | `cmp` 5/5 ledger trùng từng byte; `ledger-sha256.txt` và `inputs.txt` trùng; `input-blobs.txt` trùng R6 | — |
| Independent rerun | Nguyễn Đăng Viên (Founder / Independent Execution Rerun Operator), máy `Ky-Thuat` | host `Ky-Thuat` WSL2, Python 3.14.4, cùng binary pwsh; chạy **thủ công** `run-evidence.sh reviewer` (không dùng `lan-r7-rerun.sh`) → generator `exit=0`, `PROVEN_APPS_ONLY`; tests 55/55 `exit=0`; `ledger-sha256.txt`, `inputs.txt`, `input-blobs.txt` trùng run 1; 5 `.tsv` thô trùng từng byte ledger R7; ghi chú của reviewer: [reviewer-notes.md](reviewer/reviewer-notes.md) | [reviewer/](reviewer/) (+ [ledgers/](reviewer/ledgers/), [đối chiếu](reviewer/executor-comparison.txt)) |

SHA-256 năm ledger (run 1 = run 2 = ledger R6):

```text
e86e9b782d6472e5c4330723379f96aa2efc3a77c2cdd0d40d5a2ab1a2f6bee9  Scope.tsv
833db90ce1f8db2d62ea9f69c3caa8480f096758fc5976f544af884dbca92b6a  Candidates.tsv
57063ac6c4ca100812da6479f5a4ca1485906efa2b6210843a5bd193d8f97086  NativeBindings.tsv
d8aa9938f0fea0fbff4d18b1eca08e474b3d53026062c968c58c6f6c280c498b  SharedViewEdges.tsv
c413dac315ef313f17e7cf5d03a0785aa8ee638a057e2d151cff2df75a6b4811  AppsCallSites.tsv
```

Cả năm SHA trùng R6. Bốn ledger đầu trùng R5 (F-01/O-01 đã ACCEPT). `AppsCallSites.tsv` không đổi vì `Caller-Review.tsv` và `AppsCallSites.tsv` không có dòng `script-invoke` nào, và cả 75 review có target `-` đều là `dynamic-invocation` với operand không chứa `.ps1`, nên luật R7 chấp nhận nguyên bảng review R6. Năm `.tsv` thô của run 1 được commit ở thư mục R7.

55 test = 40 test R6 + 8 test `R7ScriptInvokeTarget` + 7 test invariant chạy thêm trên bộ ledger R6 (ở execution commit thư mục R7 chưa có ledger, nên `test_invariants.py` kiểm bộ R6 và R5).

## Quy trình independent rerun (R7)

Architect ghi caveat F-03 ở R6: người chạy lại dùng script do Executor soạn. Để giảm caveat, reviewer nên tự gõ các lệnh dưới đây (đều là lệnh Git/Python chuẩn), không bắt buộc dùng script helper.

Điều kiện:
- PowerShell 7.6.0 linux-x64, tarball SHA-256 `04517472cf57d7f9cbd93897da9bed467c73ca6063c29d7655ebc20aa1d6023f`.
- Có object `a450ac5c5a6aa8138452cd1bf643e09124c5ebcd`.

Chạy trên checkout sạch của **`ba9166f`**:

```bash
git fetch origin claude/lan-01-rv01-b00-r5 a450ac5c5a6aa8138452cd1bf643e09124c5ebcd
git checkout --detach ba9166ff3e5def8a0830f7214fb3ab43f2ed70c5
bash _architect/LAN-01-RV01-B00-R7/Execution-Evidence/run-evidence.sh reviewer <path>/pwsh-7.6.0/pwsh /tmp/lan-r7-reviewer
diff _architect/LAN-01-RV01-B00-R7/Execution-Evidence/reviewer/ledger-sha256.txt <(git show origin/claude/lan-01-rv01-b00-r5:_architect/LAN-01-RV01-B00-R7/Execution-Evidence/run-1/ledger-sha256.txt)
diff _architect/LAN-01-RV01-B00-R7/Execution-Evidence/reviewer/inputs.txt <(git show origin/claude/lan-01-rv01-b00-r5:_architect/LAN-01-RV01-B00-R7/Execution-Evidence/run-1/inputs.txt)
```

Gửi lại thư mục `Execution-Evidence/reviewer/` kèm `reviewer-identity.txt` do reviewer tự viết (họ tên, vai trò, máy, lệnh đã chạy, nguồn pwsh) và năm file `.tsv` trong `/tmp/lan-r7-reviewer`.

Tùy chọn: [`lan-r7-rerun.sh`](lan-r7-rerun.sh) làm trọn quy trình trên WSL/Ubuntu (tải và kiểm SHA PowerShell 7.6.0, clone, checkout `ba9166f`, chạy `run-evidence.sh`, so với run-1, ghi `reviewer-identity.txt`, đóng gói zip kèm `.tsv`). Script do Executor soạn, chỉ khác bản R6 ở commit và đường dẫn R7; nếu dùng, `reviewer-identity.txt` ghi lại điều này.

[`run-evidence.sh`](run-evidence.sh) dừng nếu input khác HEAD hoặc thiếu `a450ac5`. Script ghi `environment.txt`, `inputs.txt`, `input-blobs.txt`, `generator.txt`, `tests.txt` và `ledger-sha256.txt`.
