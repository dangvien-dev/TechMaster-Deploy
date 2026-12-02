# PR #22 — Final audit (LAN-01 / RV01-B00-R5…R7)

| Mục | Giá trị |
|---|---|
| Directive | ARCHITECT DIRECTIVE — NEXT ACTION, PR #22 / LAN-01 / RV03-G03 / RV04, Giai đoạn A (Founder chuyển vào phiên, 02/12/2026) |
| Người lập | Claude Code (Lead Developer). Đây là audit của Lead, **không** phải review độc lập của Architect |
| PR | [dangvien-dev/TechMaster-Deploy#22](https://github.com/dangvien-dev/TechMaster-Deploy/pull/22) — `docs: LAN-01 RV01-B00-R7 script-invoke review target fail-closed (F-02)` |
| Head branch / SHA | `claude/lan-01-rv01-b00-r5` / `3a7536e94fe063281dc137de0a78e87817bcd53c` |
| Base SHA (metadata PR) | `9b438bc2ab7cfbe611e162df37bb8b8110c382a7` (= merge-base với main) |
| Main hiện tại | `1b50a026707c017a3aaadfe8709ba1008d1f9144` (fetch trong phiên, 02/12/2026) |
| Audit baseline LAN | `47e60088296aad8634c5867e7dbd0b516169dad6` |
| Version | `2.2.31.0` (không đổi) |
| Thao tác trên PR | Không rebase, không force-push, không merge, không đóng, không comment |

Nhãn: **SOURCE_VERIFIED** = Lead đọc trực tiếp từ Git/GitHub API trong phiên; **EXECUTION_VERIFIED (Lead)** = Lead tự chạy trong phiên này; **REPORTED** = chỉ có trong tài liệu/hồ sơ; **UNVERIFIED** = chưa kiểm được, ghi lý do.

## A1. Định danh PR — SOURCE_VERIFIED

`gh api repos/dangvien-dev/TechMaster-Deploy/pulls/22` lúc audit: `state=open`, `draft=true`, `merged=false`, `commits=28`, `changed_files=180`, `additions=45448`, `deletions=0`, `mergeable=null`, `mergeable_state=unknown` (GitHub chưa tính lại sau khi main đổi).

`git fetch origin main claude/lan-01-rv01-b00-r5`: `origin/claude/lan-01-rv01-b00-r5` = `3a7536e…` khớp metadata; `git merge-base origin/main <head>` = `9b438bc…` khớp `base_sha`.

## A2. Mergeability, commit list, CI

### Mergeability — SOURCE_VERIFIED

- So với main `1b50a02`: **28 ahead / 19 behind** (`git log --oneline` hai chiều).
- `git merge-tree --write-tree origin/main origin/claude/lan-01-rv01-b00-r5` → exit 1, **CONFLICT (content) tại `_architect/TechMaster-Deploy-Handoff.md`**. Đây là tệp duy nhất xung đột.
- Nguyên nhân: PR chèn mục `## LAN-01 / RV01-B00-R5 — NEXT` (dòng 104–120 trên head) ngay sau đoạn R4; trên main, các PR #26/#27/#28/#30/#31 chèn các checkpoint Architect vào cùng vùng (main dòng 101–160).
- Nhận xét: review Architect [6150766744](https://github.com/dangvien-dev/TechMaster-Deploy/pull/22#pullrequestreview-6150766744) ghi "mergeable = true" khi main là `8270923`. Kết quả đó không còn đúng với main `1b50a02`.

### Commit list (28, cũ → mới) — SOURCE_VERIFIED

`50a074d` R5 boundary fixes · `a6eb464` O-01 generator · `b072895` merge main · `8aa284e` rebase records on `6e4e0f4` · `3e20dc5` generate R5 ledgers (pwsh 7.6.0) · `9bffbfc` AST caller inventory · `95db88f` run logs `.txt` · `e9d9999` caller review 121 dynamic sites · `f81291b` clean-checkout guard fail-closed · `16ebb9f` R5 execution commit · `1df4944` R5 executor runs · `f9693ac` R5 reviewer rerun · `384b5f1` R5 reviewer identity · `566c094` R6 fail-closed inventory · `3ffdea9` R6 execution commit · `452dcc3` R6 executor runs · `38ce02a` R6 rerun helper · `5f8f7cc` R6 independent rerun · `ba9166f` **R7 execution commit** · `c8818ea` R7 executor runs · `7916058` R7 independent rerun · `297715b` **R7 reviewed head** · `041b4af` record R7 re-review · `5523372` merge main `9b438bc` · `610662b` head sync + Ready · `ce3a24b`, `3d8cf14`, `3a7536e` ghi kết quả CI vào handoff.

Delta sau head đã review `297715b` (không tính merge từ main): `git diff --stat 297715b 041b4af` + `git diff --stat 5523372 3a7536e` → chỉ `LAN-01-RV01-B00-R7/Finding-Resolution-Matrix.md` (+18) và `TechMaster-Deploy-Handoff.md` (+3/−1, +1). Không có tooling, ledger hay test nào đổi sau review R7.

### CI trên head — SOURCE_VERIFIED

| Run | Event | Head SHA | Job | Kết quả |
|---|---|---|---|---|
| [46867570157](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/46867570157) (#181, attempt 1) | `pull_request` | `3a7536e…` | `wpf` | `success` (completed 2026-12-02T11:06:04Z) |
| cùng run | | | `sync-index` | `skipped` (chỉ chạy khi push `main`) |

Giới hạn: run này kiểm merge ref với main lúc 11:04Z (trước khi main có `600b0c5`…`1b50a02`), nên **không** đại diện cho trạng thái merge với main hiện tại. Workflow không chạy `Harness-G03.ps1`/`Run-G03.ps1` và không chạy generator/test Python của R5–R7. CI xanh không chứng minh G-03 hay F-02.

## A3. Đối chiếu R5, R6, R7 với baseline và main

Lead giải nén cây `_architect` của head `3a7536e` bằng `git archive` vào scratchpad và kiểm:

| Kiểm tra | R5 | R6 | R7 | Nhãn |
|---|---|---|---|---|
| `commit:` trong `run-1/environment.txt` | `16ebb9f…` | `3ffdea9…` | `ba9166f…` | SOURCE_VERIFIED |
| SHA-256 của mọi tệp trong `run-1/inputs.txt` so với blob tại execution commit | 0 lệch | 0 lệch | 0 lệch | EXECUTION_VERIFIED (Lead) |
| Tệp input nào đổi giữa execution commit và head `3a7536e` | 0 | 0 | 0 | EXECUTION_VERIFIED (Lead) |
| `input-blobs.txt`: 137 dòng so với `git rev-parse 47e6008:<path>` | 137/137 khớp; baseline có đúng 137 `.ps1` | 137/137 | 137/137 | EXECUTION_VERIFIED (Lead) |
| SHA-256 của `input-blobs.txt` = `input_blobs_sha256` | `a4a98708…16ed` | như R5 | như R5 | EXECUTION_VERIFIED (Lead) |
| `ledger-sha256.txt` run-1 = run-2 = reviewer | khớp | khớp | khớp | EXECUTION_VERIFIED (Lead) |
| `inputs.txt` run-1 = run-2 = reviewer | khớp | khớp | khớp | EXECUTION_VERIFIED (Lead) |
| Tính lại SHA-256 5 ledger đã commit = `ledger-sha256.txt` | 5/5 | 5/5 | 5/5 | EXECUTION_VERIFIED (Lead) |
| `reviewer/ledgers/*.tsv` trùng byte ledger đã commit | — | 5/5 | 5/5 | EXECUTION_VERIFIED (Lead) |

Giá trị ledger: `Scope` `e86e9b78…`, `Candidates` `833db90c…`, `NativeBindings` `57063ac6…`, `SharedViewEdges` `d8aa9938…` giống nhau ở R5/R6/R7. `AppsCallSites`: R5 `cd992c95…`, R6 = R7 `c413dac3…`. Khác biệt R5→R6 là thay đổi F-02 đã được review, không phải trôi dữ liệu.

**Chạy lại test Python R7 trong phiên (Linux, Python 3.13.18, không có pwsh):** `python3 -I -B -m unittest discover -s _architect/LAN-01-RV01-B00-R7/tests` → `Ran 62 tests … OK (skipped=2)`. Hai test bị skip là `test_extractor` (cần `LAN_R5_PWSH`). Evidence R7 ghi 55 test vì lúc chạy tại `ba9166f` chưa có ledger R7, nên `test_invariants.LEDGER_SETS` chỉ có R6 và R5 (2 bộ × 7 test). Tại head đã commit ledger R7 nên có thêm lớp `Recurrence2` (7 test): 55 + 7 = 62. Không mâu thuẫn. EXECUTION_VERIFIED (Lead), có giới hạn.

**Không chạy lại generator với PowerShell 7.6.0:** quyền tải binary pwsh bị từ chối trong phiên cloud này. Generator rerun và 2 test extractor trong phiên này: **UNVERIFIED**, lý do môi trường. Bằng chứng hiện có: Executor run-1/run-2 và independent rerun của Founder (REPORTED, đã được Architect chấp nhận ở review `6146853882` với caveat F-03).

**So với main:** production trên main không đổi kể từ baseline G-03: `App/Defaults.UI.ps1` SHA-256 `77f8de39…a113` và `App/Wpf.Runtime.ps1` `c1f6dcd7…8411` khớp hai hash trong checkpoint Step 5; `git diff 6e4e0f4 HEAD -- App/` rỗng. Vì vậy kết luận R7 vẫn áp dụng được cho main hiện tại.

## A4. Báo cáo, raw evidence, manifest và provenance

| # | Kiểm tra | Kết quả | Nhãn |
|---|---|---|---|
| C-1 | Bảng số liệu trong PR body/handoff (55/55 test, 138 site, `PROVEN_APPS_ONLY`, 5 ledger trùng) khớp raw `tests.txt`, `generator.txt`, `ledger-sha256.txt` | Khớp | SOURCE_VERIFIED |
| C-2 | `reviewer/executor-comparison.txt` R7: SHA-256 bundle `632137d4…`, rerun `run-evidence.sh reviewer` | Nhất quán với `reviewer/environment.txt`. Thông tin bundle là REPORTED (bundle không nằm trong Git) | REPORTED |
| C-3 | Caveat F-03: rerun dùng `run-evidence.sh` do Executor soạn, đồng thời là input của evidence | Vẫn đúng; không thể tự gỡ caveat | Caveat giữ nguyên |
| C-4 | Handoff trên head ghi "Founder yêu cầu chuyển PR #22 sang Ready for review" | Metadata hiện tại là `draft=true` (theo đề nghị của Architect ở review `6150766744`). Câu này đã cũ | **Không nhất quán** (tài liệu) |
| C-5 | Handoff trên head ghi G-03 **UNVERIFIED** theo review R7 | Main (PR #27) đã ghi G-03 tại L150 **CONFIRMED / OPEN**. Hai câu ở hai mốc thời gian khác nhau; khi resolve conflict phải giữ cả hai kèm mốc | Lệch nguồn, cần đồng bộ |
| C-6 | Review [6150989163](https://github.com/dangvien-dev/TechMaster-Deploy/pull/22#pullrequestreview-6150989163) yêu cầu Lead thêm checkpoint "Founder provenance attestation" (5 ý) vào handoff trên nhánh PR | `grep -i "attest\|08:50:12"` trên handoff head: **không có** | **OPEN** |
| C-7 | Gói G-03 (`_architect/LAN-01-RV03-G03/`, vào nhánh qua merge main `9b438bc`): `sha256sum -c Evidence/run-20261202T085942Z/SHA256SUMS.txt` | 60/60 OK; inventory trùng khớp (60 tệp + manifest, không thiếu, không thừa); SHA-256 manifest `80b4de65…baa` khớp số ghi trong `Recurrence-Check.md` | EXECUTION_VERIFIED (Lead) cho bước 1 của chuỗi review độc lập |
| C-8 | Bước 2–5 của chuỗi review độc lập G-03 (đối chiếu raw event, review tĩnh harness, quyết định đủ/không đủ) | Không thực hiện trong directive này; Step 5 của Architect đã có kết quả ACCEPTED WITH CAVEATS trên main | Ngoài phạm vi |

## A5. Phạm vi thay đổi — SOURCE_VERIFIED

`git diff --name-only origin/main...origin/claude/lan-01-rv01-b00-r5 | grep -v '^_architect/'` → rỗng. 180/180 path nằm dưới `_architect/`: `LAN-01-RV01-B00-R5/` 66, `LAN-01-RV01-B00-R6/` 56, `LAN-01-RV01-B00-R7/` 57, `TechMaster-Deploy-Handoff.md` 1. Không chạm `App/`, `version.txt`, `update-source.json`, `CHANGELOG.md`, `PROGRESS.md`, `.github/`. Không có thay đổi production. **PASS**.

Fixture `tests/fixtures/tree/**/*.ps1` là dữ liệu test cho extractor AST, không được nạp vào app và không nằm trong `App/`.

## A6. Blocker còn lại của PR #22

| ID | Blocker | Tệp / dòng | Bằng chứng | Cách xử lý đề xuất | Ai quyết |
|---|---|---|---|---|---|
| **B-1** | Conflict nội dung với main `1b50a02` | `_architect/TechMaster-Deploy-Handoff.md`; head dòng 104–120, main dòng 101–160 | `git merge-tree` exit 1 (A2) | Merge `origin/main` vào nhánh PR (không rebase/force-push). Resolve bằng cách giữ nguyên mọi checkpoint của main, đặt mục R5–R7 thành lịch sử có ngày, không sửa nội dung checkpoint cũ | Founder/Architect cho phép cập nhật nhánh; directive này cấm Lead tự làm |
| **B-2** | Thiếu checkpoint provenance attestation theo review `6150989163` | Handoff trên nhánh PR | C-6 | Thêm checkpoint có ngày, đủ 5 ý: (1) attestation với SHA-256, byte count, thời điểm UTC; (2) giới hạn: không có link/chữ ký ngoài; (3) G-03 theo disposition hiện hành trên main (CONFIRMED / OPEN tại L150; L157 UNVERIFIED); Phase Gate HOLD; (4) R7 F-02 ACCEPT giới hạn ở `297715b`; (5) NEXT là review tính toàn vẹn gói, không phải remediation | Lead thực hiện khi được phép sửa nhánh |
| **B-3** | Câu trạng thái đã cũ trên nhánh PR | Handoff head: bullet "Đồng bộ head PR #22 …" (dòng 120); "G-03 UNVERIFIED" trong các bullet review R5/R6/R7 (dòng 112, 114, 116) | C-4, C-5 | Không sửa dòng lịch sử; thêm dòng đính chính có ngày trong checkpoint B-2 | Lead, gộp với B-2 |
| **B-4** | CI hiện có chỉ phủ merge ref với main cũ | — | A2 | Sau B-1/B-2: CI `Windows WPF validation` chạy lại trên head cuối; ghi run ID và SHA | Tự động khi push |
| **B-5** | Chưa có phê duyệt merge của Founder; Phase Gate HOLD | Handoff main, mục "Governance và NEXT" | Review `6150756005`, `6150989163` | Không merge cho tới khi Founder phê duyệt rõ ràng | Founder |

Không phải blocker nhưng phải giữ nguyên:

- Caveat F-03 (rerun dùng script do Executor soạn).
- G-03 vẫn OPEN. PR #22 chỉ chứa tài liệu R5–R7 và không sửa G-03. Có cho merge PR tài liệu khi G-03 còn OPEN hay không là quyết định của Architect.
- G-06 (vai trò Codex / Work Cloud) chưa có quyết định.

## A7. Kết luận theo tiêu chí

| Tiêu chí (directive mục 2) | Kết luận | Căn cứ |
|---|---|---|
| A.1 Fetch main và PR #22 | **PASS** | A1 |
| A.2a Head/base SHA | **PASS** | A1 |
| A.2b Mergeability với main hiện tại | **FAIL** | Conflict Handoff (B-1) |
| A.2c Commit list | **PASS** | A2 |
| A.2d CI trên đúng head | **PASS** (run 46867570157 success) / **UNVERIFIED** với main hiện tại | A2 |
| A.3 R5/R6/R7 so với baseline và main | **PASS** (ledger, inputs, blob, test Python) / generator pwsh **UNVERIFIED** trong phiên này | A3 |
| A.4 Nhất quán báo cáo, raw evidence, manifest, provenance | **FAIL** (C-4, C-5, C-6 chưa đồng bộ); phần số liệu và manifest **PASS** | A4 |
| A.5 Không có production change ngoài phạm vi | **PASS** | A5 |
| A.6 Danh sách blocker | Đã lập: 5 blocker | A6 |
| A.7 Không rebase/force-push/merge/đóng PR | **PASS** | Không có thao tác ghi nào lên PR #22 |

**Disposition đề xuất cho Architect:** PR #22 **chưa sẵn sàng merge**: giữ HOLD và Draft. Không phát hiện sai lệch nào trong dữ liệu R5–R7 đã được nghiệm thu. Các blocker còn lại đều là đồng bộ governance/handoff (B-1…B-4) và phê duyệt (B-5).
