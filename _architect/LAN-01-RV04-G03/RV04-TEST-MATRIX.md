# RV04 — Test matrix

**Trạng thái: DRAFT — Revision 03, chờ Architect review.**

- Chưa chạy test nào. Không chạy harness G-03/RV04 trong giai đoạn này.
- CI xanh của PR tài liệu không phải bằng chứng runtime.

Spec: [RV04-REMEDIATION-SPEC](RV04-REMEDIATION-SPEC.md). Nghiệm thu: [RV04-ACCEPTANCE](RV04-ACCEPTANCE.md).

## 1. Ba loại kiểm tra

| Loại | Tiền tố ID | Chạy ở đâu | Tính vào số process × 3? |
|---|---|---|---|
| Runtime process test | `IF`, `FN`, `RC`, `SC`, `RG` | Harness RV04, Windows thật, PS 5.1 STA, mỗi lần một process | **Có** |
| Static check | `ST` | Đọc source/diff/AST; không chạy production | Không |
| CI / workflow check | `CI` | Bước của workflow `Windows WPF validation` trên đúng head | Không |

## 2. Môi trường và fixture (runtime)

| Mục | Yêu cầu |
|---|---|
| Host | Windows 10/11 thật, Windows PowerShell **5.1**, `-STA`, WPF Dispatcher thật. Không dùng pwsh 7 |
| Quyền | Không nâng quyền. Ghi host, build Windows, .NET Framework, `$PSVersionTable`, token |
| Worker thật | Synthetic worker shim chạy qua `Start-DeployWork` thật. Không gọi `Defaults.Core.ps1`, không đụng máy in/spooler/SMB/registry. Trả `[pscustomobject]@{Snapshot;Message;Kind;Log}` theo kịch bản |
| Proxy work | Hashtable `@{Pipeline;Space;Async;Cancelled}` truyền cho **`Receive-DeployWork` production không sửa**. `Async.IsCompleted`: ScriptProperty trả theo chuỗi định trước. `Pipeline`: `EndInvoke`, `Dispose`, `HadErrors`, `Streams.Error`. `Space`: `Dispose`, `RunspaceStateInfo.State`. Mỗi phương thức đếm số lần gọi; phương thức có thể được cấu hình để ném. Tiêm bằng stub `Start-DeployWork` trong phạm vi harness |
| Proxy timer | Bọc `New-DeployTimer` trong phạm vi harness: một `DispatcherTimer` thật gọi tick với `$sender` proxy (`Tag`, `IsEnabled`, `Stop()` đếm số lần / ném theo cấu hình). **Giới hạn:** re-arm khi ngoại lệ thoát tick của proxy khác timer thật, nên chỉ dùng cho SC-05a/b |
| Production | Nạp `App/Defaults.UI.ps1` + `App/Wpf.Runtime.ps1` đúng blob của head; SHA-256 trước và sau run; không sửa trên đĩa. Fault injection chỉ trong bộ nhớ |
| Lặp | Mỗi test runtime **3 lần**, mỗi lần một process riêng |
| Quan sát | Event log JSONL: tick-begin/end, progress-call + site, receive-call, endinvoke indicator, pipeline/space dispose (worker thật: chỉ báo đã hiệu chuẩn ở G-03; proxy: bộ đếm), Stop calls, timer IsEnabled, closing/closed, dispatcher-unhandled, notice text/kind, các field state. Cửa sổ quan sát **6 giây** sau hoàn tất; canary timer |
| Gói evidence | stdout/stderr từng run, events, timeline, environment, summary, `SHA256SUMS.txt` phủ **mọi** tệp |
| Dọn dẹp của harness | Ở test có `CleanupState=Unresolved` (RC-02, RC-05, RC-06, SC-07a): harness tự giải phóng tài nguyên thật (nếu có) **sau** cửa sổ quan sát, ghi là hành động của harness, không tính vào verdict |

## 3. Bộ assertion

| ID | Assertion | RQ |
|---|---|---|
| A01 | `dispatcher-unhandled` = 0 cho cả run | RQ-01 |
| A02 | Số lần gọi `Receive-DeployWork` đúng như cột "Receive" của test (1; 0 ở SC-07a; đúng 1 ở SC-07b, không có lời gọi thứ hai sau ngoại lệ) | RQ-05 |
| A03 | Worker thật, Receive trả về bình thường: EndInvoke đã gọi, Pipeline disposed (quan sát) | RQ-06 |
| A04 | Worker thật, Receive trả về bình thường: Runspace `Closed` (quan sát). Proxy: bộ đếm `Pipeline.Dispose`/`Space.Dispose` đúng bảng của test | RQ-06 |
| A05 | `Tag.Job = $null` ngay trong tick đầu tiên thấy `Async.IsCompleted=True` | RQ-05, RQ-11 |
| A06 | Sau hoàn tất: `IsEnabled=False` và 0 tick-begin trong 6 s (test không tiêm lỗi Stop) | RQ-10 |
| A07 | `Close()` và SC_CLOSE sau hoàn tất: `Closing.Cancel=False`, có `Closed` | RQ-11 |
| A08 | `Close`, `Refresh`, `DefaultsSettings`, `Choices` đều `IsEnabled=True` sau hoàn tất (trừ control bị stub thiếu ở SC-03) | RQ-09 |
| A09 | `Status` text/kind = kết quả worker (hoặc Inspect/Pending như baseline); không bằng thông điệp lỗi tiêm | RQ-07, RQ-12 |
| A10 | `ProgressFault.Site` đúng site tiêm, `Count ≥ 1`, `First` = thông điệp tiêm; thông báo tiến độ `Attention` đúng 1 lần | RQ-03 |
| A11 | `CleanupBar.Value = 100`; `CleanupStatus` kind = `r.Kind`, text bắt đầu bằng `r.Message`; `Log.Text` bắt đầu bằng `'Nhật ký: ' + r.Log` | RQ-07 |
| A12 | `Tag.Progress = $null` sau hoàn tất | RQ-07, RQ-08 |
| A13 | Trước hoàn tất timer vẫn tick liên tục, kể cả sau lỗi tiêm | RQ-02, RQ-04, RQ-10 |
| A14 | `ProgressFault=$null`, `TickFaults` rỗng, `StopFaults` rỗng, `ReceiveOutcome=Succeeded`, `CleanupState=OwnerCompleted` (test không lỗi) | RQ-12, RQ-13 |
| A15 | Mỗi ngoại lệ tiêm vào catch/finally/reporter có mục tương ứng trong `TickFaults`; số mục ≤ 20 | RQ-13, RQ-14 |
| A16 | SHA-256 production trước = sau run | Phạm vi |
| A17 | `ReceiveOutcome` và `ReceiveCount` đúng cột của test. `NotStarted` chỉ khi `ReceiveCount=0` (SC-07a). Khi `ReceiveCount=1` và ngoại lệ thoát bước hoàn tất (SC-07b), `ReceiveOutcome` giữ đúng giá trị bước hoàn tất đã ghi trước ngoại lệ | RQ-14, RQ-15 |
| A18 | Không notice nào nói tài nguyên đã được dọn dẹp/giải phóng; không field nào mang nghĩa "cleanup đã xác nhận" | RQ-15, RQ-17 |
| A19 | `Orphan`: Held (= job đã detach) ở RC-02 và SC-07a; `$null` ở các test khác, kể cả SC-07b (`ReceiveCount=1`) | RQ-14, RQ-18 |
| A20 | Không có lời gọi `Receive-DeployWork` sau tick đã detach, kể cả từ outer catch; không có lời gọi `Dispose`/`EndInvoke` từ ngoài `Receive-DeployWork`. Ở SC-07b: bộ đếm `Pipeline.Dispose`/`Space.Dispose`/`EndInvoke` sau ngoại lệ bằng đúng giá trị ngay trước ngoại lệ | RQ-05, RQ-06, RQ-14 |
| A21 | `CleanupState` đúng cột của test; `OwnerCompleted` chỉ khi Receive trả về bình thường; `Unresolved` khi `ReceiveCount=0` sau detach; ở SC-07b outer catch không ghi đè giá trị bước hoàn tất đã ghi | RQ-14, RQ-17 |
| A22 | Chính sách Stop: `StopAttempts` và `StopState` đúng cột; số lần gọi `Stop()` từ tick ≤ 4; sau `Failed` không còn lời gọi `Stop()` nào từ tick, không fault mới, không đổi UI trong 6 s | RQ-10, RQ-16 |
| A23 | Lỗi Stop chỉ ghi ở `StopFaults`; `Status`/`CleanupStatus` text/kind không đổi do lỗi Stop; ghi chú D-8 ở `Log` đúng 1 lần khi `Failed` | RQ-16 |

## 4. Phân loại baseline

| Lớp | Nghĩa | Vai trò ở Gate G0-3 |
|---|---|---|
| **RED-B** | Baseline phải tái hiện **hành vi lỗi** ghi trong cột "Kỳ vọng baseline" | Không tái hiện đúng → **dừng** |
| **GUARD** | Baseline phải PASS các assertion hành vi ghi trong cột | Không PASS → **dừng** |
| **GUARD+RED-I** | Phần hành vi là GUARD (phải PASS); phần bản ghi mới (A17–A23) FAIL chỉ vì baseline chưa có field. **RED-I không được tính là tái hiện lỗi** | GUARD-part không PASS → dừng |
| **N/A** | Phụ thuộc cấu trúc chỉ có sau sửa | Không chạy trên baseline |

Mỗi RED-B ghi cơ sở: **runtime-confirmed** (đã quan sát ở G-03 run `20261202T085942Z`) hoặc **source-predicted** (chưa quan sát). G0-3 không nâng source-predicted thành runtime-confirmed. Kết quả G0-3 chỉ là bằng chứng mới của lần chạy đó, ghi riêng.

## 5. Danh sách runtime process test (32 test)

Cột "Receive" là số lần gọi `Receive-DeployWork` kỳ vọng **sau sửa**.

### 5.1 IN-FLIGHT (L150) — 6 test

| # | ID | Kịch bản / tiêm lỗi | Lớp baseline | Cơ sở | Kỳ vọng baseline | Receive | Kỳ vọng sau sửa |
|---|---|---|---|---|---|---|---|
| 1 | RV04-IF-01 | Control: Cleanup, worker `Success`, không tiêm | GUARD | runtime-confirmed (G-03 Control 3/3) | PASS A01–A09, A11–A13 | 1 | A01–A14, A20, A21 (`OwnerCompleted`), A17; text/kind trùng run baseline |
| 2 | RV04-IF-02 | ThrowPersistent ở mọi lời gọi IN-FLIGHT | RED-B | runtime-confirmed (G-03 ThrowPersistent 3/3) | FAIL A01, A02 (=0), A05–A08 | 1 | A01–A13, A17, A20, A21; A10 `Site=InFlight` |
| 3 | RV04-IF-03 | DotNetPersistent ở IN-FLIGHT | RED-B | runtime-confirmed (G-03 DotNetPersistent 3/3) | như IF-02 | 1 | như IF-02 |
| 4 | RV04-IF-04 | ThrowTransient (1 lần) ở IN-FLIGHT | RED-B | runtime-confirmed (G-03 ThrowTransient 3/3) | như IF-02 | 1 | như IF-02; A10 `Count=1`; các tick sau vẽ thành công |
| 5 | RV04-IF-05 | DataFault: `Percent` không phải số khi worker chạy, trả về hợp lệ trước khi worker xong | RED-B | runtime-confirmed (G-03 DataFault 3/3) | như IF-02 | 1 | như IF-02 |
| 6 | RV04-IF-06 | ThrowBare (không tick observer) | RED-B | runtime-confirmed (G-03 ThrowBare 3/3) | như IF-02 (đo qua trạng thái cuối) | 1 | A01–A12, A17, A21 |

### 5.2 FINAL (L157) — 6 test (đánh giá riêng, L157 UNVERIFIED)

| # | ID | Kịch bản / tiêm lỗi | Lớp baseline | Cơ sở | Kỳ vọng baseline | Receive | Kỳ vọng sau sửa |
|---|---|---|---|---|---|---|---|
| 7 | RV04-FN-01 | `throw` ở FINAL, worker `Success` | RED-B | source-predicted | A01–A08 PASS; **FAIL A09, A11** | 1 | A01–A12, A17, A20, A21; A10 `Site=Final`; kind giữ `Success` |
| 8 | RV04-FN-02 | Ngoại lệ .NET ở FINAL, worker `Success` | RED-B | source-predicted | như FN-01 | 1 | như FN-01 |
| 9 | RV04-FN-03 | `throw` ở FINAL, worker `Attention` | RED-B | source-predicted | FAIL A09, A11 | 1 | kind giữ `Attention` |
| 10 | RV04-FN-04 | `throw` ở FINAL, worker trả `Kind='Error'` | RED-B | source-predicted | FAIL A09, A11 (thông điệp bị thay) | 1 | giữ thông điệp của worker |
| 11 | RV04-FN-05 | `Percent` không hợp lệ chỉ sau khi worker xong | RED-B | source-predicted. Harness xác minh trước, trong process riêng, rằng hàm production ném với dữ liệu này; nếu không ném thì test không hợp lệ và báo Architect | FAIL A09, A11 | 1 | như FN-01 |
| 12 | RV04-FN-06 | ThrowPersistent ở cả IN-FLIGHT và FINAL | RED-B | source-predicted (suy từ IF-02 runtime-confirmed; bản thân test chưa chạy) | như IF-02 | 1 | `ProgressFault.Site=InFlight`, `Count` gồm lần Final; thông báo tiến độ 1 lần |

### 5.3 Receive / cleanup (spec §2.4) — 7 test

| # | ID | Ca spec | Fixture / tiêm | Lớp baseline | Cơ sở | Kỳ vọng baseline | Receive | Kỳ vọng sau sửa |
|---|---|---|---|---|---|---|---|---|
| 13 | RV04-RC-01 | RC-A | Worker thật, Cleanup, `Kind='Attention'` | GUARD | source-predicted (đường thành công có Control runtime-confirmed, nhưng kind `Attention` chưa chạy) | PASS A01–A09, A11–A13 | 1 | A01–A13, A17 (`Succeeded`), A20, A21 (`OwnerCompleted`) |
| 14 | RV04-RC-02 | RC-B (**proxy-only**) | Proxy: `IsCompleted` = `True` (tick), `False` (Receive, (a)) | GUARD+RED-I | source-predicted | GUARD: A01, A08, `Status`=Error, `Pipeline.Dispose`=0, `Space.Dispose`=0 | 1 | A01, A02, A05, A07, A08, A17 (`PreEndInvokeFailure`), A18, A19 (Held), A20, A21 (`Unresolved`); A04 proxy: 0/0 ghi là **không cleanup** |
| 15 | RV04-RC-03 | RC-C | Worker thật `throw` (terminating), action `Printer` (không Progress) | GUARD+RED-I | source-predicted (tầng Runspace có `Test-WpfRuntime`; tầng tick chưa quan sát) | GUARD: A01, A05–A08, `Status`=Error | 1 | A01, A02, A05–A08, A17 (`Failed`), A18, A20, A21 (`PartialObserved`) |
| 16 | RV04-RC-04 | RC-C | Proxy: `HadErrors=True`, `Streams.Error` 1 mục; Dispose bình thường; `RunspaceStateInfo.State=Closed` | GUARD+RED-I | source-predicted | GUARD: A01, A08, `Status`=Error | 1 | A01, A02, A05, A07, A08, A17 (`Failed`), A18, A20, A21 (`PartialObserved`); A04 proxy 1/1 |
| 17 | RV04-RC-05 | RC-D1 | Proxy: `EndInvoke` trả output; `Pipeline.Dispose` ném; `State=Opened` | GUARD+RED-I | source-predicted | GUARD: A01, A08, `Status`=Error với thông điệp Dispose, `Space.Dispose`=0 | 1 | A01, A02, A05, A07, A08, A17 (`Failed`), A18, A20, A21 (`Unresolved`); A04 proxy 1/0. **Residual O-3**, không đánh giá cleanup thành công |
| 18 | RV04-RC-06 | RC-D1 | Proxy: `EndInvoke` ném **và** `Pipeline.Dispose` ném; `State=Opened` | GUARD+RED-I | source-predicted | GUARD: như RC-05 (ngoại lệ gốc bị thay) | 1 | như RC-05; ghi nhận ngoại lệ gốc bị thay là hành vi `Wpf.Runtime.ps1` (O-3) |
| 19 | RV04-RC-07 | RC-D2 | Proxy: `Pipeline.Dispose` bình thường, `Space.Dispose` ném; `State` sau ném = `Opened` | GUARD+RED-I | source-predicted | GUARD: A01, A08, `Status`=Error với thông điệp Dispose | 1 | A01, A02, A05, A07, A08, A17 (`Failed`), A18, A20, A21 (`Unresolved`); A04 proxy 1/1 (lời gọi có, kết quả ném) |

### 5.4 Outer guard, Stop, reporter, thứ cấp — 10 test

| # | ID | Kịch bản / tiêm | Lớp baseline | Cơ sở | Kỳ vọng baseline | Receive | Kỳ vọng sau sửa |
|---|---|---|---|---|---|---|---|
| 20 | RV04-SC-01 | Cleanup có Progress, worker `throw` | GUARD+RED-I | source-predicted | GUARD: A01, A05–A08, A12, `Status`=Error | 1 | A01–A02, A05–A08, A12, A17 (`Failed`), A18, A21 |
| 21 | RV04-SC-02 | Worker `throw` **và** notice `CleanupStatus` ném (S-1, RC-F) | RED-B | source-predicted | FAIL A01 (ngoại lệ thoát catch) | 1 | A01–A02, A05–A08, A15, A17 |
| 22 | RV04-SC-03 | `FindName('DefaultsSettings')` trả `$null` ở tick hoàn tất (S-2) | RED-B | source-predicted | FAIL A01; `Close` không mở lại | 1 | A01; `Close`, `Refresh`, `Choices` mở; A07; A15 `Enable:DefaultsSettings` |
| 23 | RV04-SC-04 | IN-FLIGHT persistent **và** notice tiến độ ném (RC-F) | RED-B | source-predicted (hành vi baseline = IF-02 runtime-confirmed; bản thân test chưa chạy) | như IF-02 | 1 | A01–A09, A17; `ProgressFault` vẫn ghi; A15 `ProgressNotice` |
| 24 | RV04-SC-05a | Proxy timer: `Stop()` ném ở lần 1, thành công ở lần 2 (RC-E) | RED-B | source-predicted | FAIL A01, A02 (=0), A05 (S-5) | 1 | A01, A02, A05, A07, A08, A17, A20, A23; A22: `StopAttempts=2`, `StopState=Stopped`; không còn tick sau đó |
| 25 | RV04-SC-05b | Proxy timer: `Stop()` luôn ném (RC-E) | RED-B | source-predicted | như SC-05a | 1 | A01, A02, A05, **A07** (Close được khi Stop liên tục lỗi), A08, A17, A20, A23; A22: `StopAttempts=4`, `StopState=Failed`, 0 lời gọi `Stop()` từ tick sau đó trong 6 s; tick no-op không UI, không fault |
| 26 | RV04-SC-06 | `Async.IsCompleted` ném đúng 1 lần (proxy, trước detach, S-4) | RED-B | source-predicted | FAIL A01; timer chết như G-03 | 1 | A01; `Job` giữ nguyên sau tick lỗi; tick sau hoàn tất; A02, A06, A15 (Phase `Poll`) |
| 27 | RV04-SC-07a | Nhánh `ReceiveCount=0`: thay `Complete-DeployDefaultsTask` trong bộ nhớ bằng hàm ném ngay khi vào. Ngoại lệ tới outer catch ở pha `Complete`, sau detach, trước Receive (RC-NS, **proxy-only**) | N/A | — | Không chạy (hàm chưa tồn tại) | **0** | A01, A02 (=0), A07, A08, A15 (`TickFaults` 1 mục, Phase `Complete`), A17 (`NotStarted`, `ReceiveCount=0`), A18, A19 (Held), A20, A21 (`Unresolved`) |
| 28 | RV04-SC-07b | Nhánh `ReceiveCount=1`: bọc `Complete-DeployDefaultsTask` trong bộ nhớ: gọi hàm gốc (worker shim thành công, action `Printer`) rồi ném. Ngoại lệ tới outer catch ở pha `Complete`, sau Receive (RC-CE, **proxy-only**) | N/A | — | Không chạy (hàm chưa tồn tại) | 1 | A01, A02 (=1, không gọi lại), A07, A08, A09, A15 (`TickFaults` 1 mục, Phase `Complete`), A17 (`Succeeded` giữ nguyên, `ReceiveCount=1`), A18, A19 (`$null`), A20 (không Receive/Dispose/EndInvoke thêm), A21 (`OwnerCompleted` giữ nguyên) |
| 29 | RV04-SC-08 | Worker `throw` **và** notice `Status` ném (RC-F) | RED-B | source-predicted | FAIL A01 | 1 | A01–A02, A05–A08, A15 `Status`, A17; `CleanupStatus` vẫn được thử |

### 5.5 Hồi quy runtime — 3 test

| # | ID | Kịch bản | Lớp baseline | Cơ sở | Kỳ vọng baseline | Receive | Kỳ vọng sau sửa |
|---|---|---|---|---|---|---|---|
| 30 | RV04-RG-01 | Action `Inspect` (`Progress=$null`), worker shim | GUARD | source-predicted (tick chưa được chạy với Inspect trong G-03) | PASS A01–A09 | 1 | A01–A09, A14, A17, A21 |
| 31 | RV04-RG-02 | Action `Printer`, worker shim | GUARD | source-predicted | PASS A01–A09; log path hiện | 1 | như RG-01 |
| 32 | RV04-RG-03 | `Browser` rồi `Inspect`: logic `Pending` | GUARD | source-predicted | `Pending` và thông điệp xác nhận | 1 mỗi job | giống baseline |

### 5.6 Tổng hợp theo lớp baseline

| Lớp | Số | ID |
|---|---|---|
| RED-B runtime-confirmed | 5 | IF-02, IF-03, IF-04, IF-05, IF-06 |
| RED-B source-predicted | 13 | FN-01, FN-02, FN-03, FN-04, FN-05, FN-06, SC-02, SC-03, SC-04, SC-05a, SC-05b, SC-06, SC-08 |
| GUARD | 5 | IF-01, RC-01, RG-01, RG-02, RG-03 |
| GUARD+RED-I | 7 | RC-02, RC-03, RC-04, RC-05, RC-06, RC-07, SC-01 |
| N/A | 2 | SC-07a, SC-07b |
| **Tổng** | **32** | |

Số process:

- **Red** (baseline) = 32 − 2 (N/A) = **30 test × 3 = 90 process**.
- **Green** (sau sửa) = **32 test × 3 = 96 process**.

## 6. Static check (8)

| # | ID | Kiểm tra | Môi trường | Khi nào |
|---|---|---|---|---|
| 1 | RV04-ST-01 | AST: đúng 2 lời gọi `Update-DeployCleanupProgressView` trong tick và hàm trợ giúp; ghi `site-map.txt` (dòng 150/157 → dòng mới, blob SHA hai phiên bản) | PS 5.1 AST (Founder) hoặc PS 7 parser (Lead), ghi rõ phiên bản | Trước red run và trước green run |
| 2 | RV04-ST-02 | RQ-13: không catch rỗng, `SilentlyContinue`, `$null=` bỏ ngoại lệ trong code mới | `grep` + review | Sau P5 |
| 3 | RV04-ST-03 | Phạm vi diff: chỉ tệp được phép; không đổi `version.txt` (D-5) | `git diff --name-only` | Sau P5, P8 |
| 4 | RV04-ST-04 | `Defaults.UI.ps1` có đúng 1 lời gọi `Receive-DeployWork`, 0 lời gọi `.Dispose(`/`.EndInvoke(` | `grep` | Sau P5 |
| 5 | RV04-ST-05 | Chính sách Stop: một hằng giới hạn = 4; không có vòng lặp gọi `Stop()` | review + `grep` | Sau P5 |
| 6 | RV04-ST-06 | Assertion harness không bị nới so với bản Architect duyệt (AC-21) | diff harness | Trước mỗi lượt chạy |
| 7 | RV04-ST-07 | AST parse PS 5.1 của `Defaults.UI.ps1` đã sửa: 0 lỗi | PS 5.1 (Founder) | Sau P5 |
| 8 | RV04-ST-08 | Marker RC-NS/RC-CE (spec §2.4, §3.1): (a) gán `ReceiveCount` là câu lệnh ngay trước lời gọi `Receive-DeployWork` duy nhất; (b) `$detached=$true` đứng sau `$state.Job=$null`; (c) outer catch và catch của bước hoàn tất phân nhánh theo `$detached`/`ReceiveCount`, không theo `$phase`; (d) nhánh `ReceiveCount≥1` không gán `ReceiveOutcome`/`Orphan`, không gọi Receive/`Dispose`/`EndInvoke`. Phủ cả nhánh `ReceiveCount=0` trong catch của bước hoàn tất (không có runtime test riêng) | PS 5.1 AST (Founder) hoặc PS 7 parser (Lead) + review | Sau P5 |

## 7. CI / workflow check (7)

Bước của workflow `Windows WPF validation` trên đúng head implementation. CI không phủ tick runtime; D-4 OPEN.

| # | ID | Bước workflow |
|---|---|---|
| 1 | RV04-CI-01 | `PowerShell encoding validation` (UTF-8 BOM + LF) |
| 2 | RV04-CI-02 | `App/Test-WpfRuntime.ps1` |
| 3 | RV04-CI-03 | `App/Test-DefaultsWpf.ps1` (không sửa) |
| 4 | RV04-CI-04 | `App/Test-Defaults.ps1` |
| 5 | RV04-CI-05 | `App/Test-DesignRules.ps1` (không đổi XAML) |
| 6 | RV04-CI-06 | `App/Build-UpdateIndex.ps1 -Check` |
| 7 | RV04-CI-07 | `Build Windows applications` |

## 8. Ngoài phạm vi

| Mục | Nhãn |
|---|---|
| Đóng cửa sổ khi worker đang chạy (G-04) | UNVERIFIED, ngoài RV04 |
| Token nâng quyền, owner modal, thao tác người thật | UNVERIFIED |
| Nguồn ngoại lệ tự nhiên ở IN-FLIGHT/FINAL | UNVERIFIED |
| Timer khác của ứng dụng | Ngoài phạm vi ([RECURRENCE](RV04-RECURRENCE.md)) |
| O-1 (L155), O-3 (Dispose Pipeline), R-STOP (`Closed` Stop ném) | Candidate / residual, ngoài phạm vi |
| Tương đương `AsyncResult` giữa PowerShell mã nguồn mở và Windows PowerShell 5.1 | UNVERIFIED (spec §2.5) |
| Test tick trong CI | D-4 OPEN |
| Worker production / máy in thật (G-09) | Cấm chạy |

## 9. Tổng số kiểm tra

| Loại | Số |
|---|---|
| Runtime process test | 32 (red 30 × 3 = 90 process; green 32 × 3 = 96 process) |
| Static check | 8 |
| CI / workflow check | 7 |
| **Tổng kiểm tra có ID** | **47** |

Ghi chú: sáu test hồi quy số 04–09 của Rev 01 (tiền tố RG) được tách lại: số 04 → CI-02, 05 → CI-03, 06 → CI-05, 07 → CI-06, 08 → CI-01, 09 → ST-07. `CI-04` (`Test-Defaults.ps1`) và `CI-07` (build) là mục mới được liệt kê.

Rev 03: test số 27 của Rev 02 (RC-NS) được tách thành SC-07a (`ReceiveCount=0`) và SC-07b (`ReceiveCount=1`); SC-08 và RG-01…RG-03 đánh số lại 29–32. Thêm ST-08.
