# RV04 — Test matrix

**Trạng thái: DRAFT — Revision 01, chờ Architect review. Chưa chạy test nào. Không chạy harness G-03/RV04 trong giai đoạn này.** CI xanh của PR tài liệu không phải bằng chứng runtime.

Spec: [RV04-REMEDIATION-SPEC](RV04-REMEDIATION-SPEC.md). Nghiệm thu: [RV04-ACCEPTANCE](RV04-ACCEPTANCE.md).

## 1. Môi trường và fixture bắt buộc

| Mục | Yêu cầu |
|---|---|
| Host | Windows 10/11 thật, Windows PowerShell **5.1**, `-STA`, WPF Dispatcher thật (message loop chạy). Không dùng pwsh 7 cho harness runtime |
| Quyền | Không nâng quyền (như G-03). Ghi rõ host, build Windows, .NET Framework, `$PSVersionTable`, quyền token |
| Worker thật (IF/FN/SC/RG) | **Synthetic worker shim** chạy qua `Start-DeployWork` thật như G-03. Không gọi `Defaults.Core.ps1`, không đụng máy in/spooler/SMB/registry. Worker ghi `Progress.Lines`/`Percent` rồi trả `[pscustomobject]@{Snapshot;Message;Kind;Log}` với `Kind` theo kịch bản |
| Proxy work (RC-02…RC-05) | Hashtable `@{Pipeline;Space;Async;Cancelled}` do harness tạo, truyền cho **`Receive-DeployWork` production không sửa**. `Async`: PSObject có `IsCompleted` dạng ScriptProperty, trả theo chuỗi đã định (RC-02: `True` cho tick, `False` cho lần đọc kế tiếp). `Pipeline`: ScriptMethod `EndInvoke` (trả output / ném), `Dispose` (đếm / ném), `HadErrors`, `Streams.Error`. `Space`: ScriptMethod `Dispose` (đếm). Proxy được tiêm bằng stub `Start-DeployWork` trong phạm vi harness |
| Proxy timer (SC-05a/b) | Bọc `New-DeployTimer` trong phạm vi harness: một `DispatcherTimer` thật gọi tick với `$sender` proxy (`Tag`, `IsEnabled`, `Stop()` đếm số lần / ném theo kịch bản). **Giới hạn:** cơ chế re-arm khi ngoại lệ thoát tick của proxy khác timer thật, nên SC-05 đo qua bộ đếm `Stop` và tick, không đo `IsEnabled` của timer thật |
| Production | Nạp `App/Defaults.UI.ps1` và `App/Wpf.Runtime.ps1` **đúng blob của head được kiểm**; ghi SHA-256 trước và sau run; không sửa trên đĩa. Fault injection chỉ trong bộ nhớ: wrapper hàm, dữ liệu `Progress`, stub `FindName`, proxy ở trên |
| Định vị site | AST theo [spec §8](RV04-REMEDIATION-SPEC.md#8-định-vị-call-site-cho-test); fail-closed nếu số lời gọi khác 2; ghi ánh xạ dòng |
| Lặp | Mỗi kịch bản **3 lần**, mỗi lần một process riêng |
| Quan sát | Event log JSONL (tick-begin/end, progress-call kèm site, receive-call, endinvoke indicator, pipeline/space dispose, timer IsEnabled hoặc proxy Stop count, closing/closed, dispatcher-unhandled, notice text/kind, snapshot state fields); cửa sổ quan sát **6 giây** sau hoàn tất; canary timer độc lập |
| Gói evidence | stdout/stderr từng run, events, timeline, environment, summary, `SHA256SUMS.txt` phủ **mọi** tệp (bài học caveat Step 5) |
| Dọn dẹp của harness | Ở RC-02/RC-04, harness tự dispose tài nguyên thật **sau** cửa sổ quan sát và ghi là hành động của harness, không tính vào verdict |

## 2. Bộ assertion

| ID | Assertion | RQ |
|---|---|---|
| A01 | `dispatcher-unhandled` = 0 cho cả run | RQ-01 |
| A02 | `Receive-DeployWork` được gọi đúng **1** lần (đếm bằng wrapper quan sát) | RQ-05 |
| A03 | Với worker thật: EndInvoke đã gọi (chỉ báo `commandInvokedSynchronously`), Pipeline disposed. Với proxy: số lần `Pipeline.Dispose` = 1 | RQ-06 |
| A04 | Với worker thật: Runspace `Closed`. Với proxy: số lần `Space.Dispose` đúng như bảng RC của spec (1, hoặc 0 ở RC-B/RC-D, được ghi là residual) | RQ-06 |
| A05 | `Tag.Job = $null` ngay trong tick đầu tiên quan sát thấy `Async.IsCompleted=True` | RQ-05, RQ-11 |
| A06 | Sau hoàn tất `Timer.IsEnabled = False` và 0 tick-begin trong 6 s | RQ-10 |
| A07 | `Close()` và SC_CLOSE sau hoàn tất: `Closing.Cancel=False`, có `Closed` | RQ-11 |
| A08 | `Close`, `Refresh`, `DefaultsSettings`, `Choices` đều `IsEnabled=True` sau hoàn tất | RQ-09 |
| A09 | `Status` text/kind = `r.Message`/`r.Kind` của worker (hoặc giá trị Inspect/Pending như baseline); **không** bằng thông điệp lỗi tiêm | RQ-07, RQ-12 |
| A10 | `ProgressFault.Site` đúng site tiêm, `Count ≥ 1`, `First` = thông điệp tiêm; thông báo `Attention` về tiến độ xuất hiện **đúng 1 lần** | RQ-03 |
| A11 | `CleanupBar.Value = 100`; `CleanupStatus` kind = `r.Kind`, text bắt đầu bằng `r.Message`; `Log.Text = 'Nhật ký: ' + r.Log` | RQ-07 |
| A12 | `Tag.Progress = $null` sau hoàn tất | RQ-07, RQ-08 |
| A13 | Trước hoàn tất timer vẫn tick liên tục (tick-begin tăng trong lúc worker chạy, kể cả sau lỗi tiêm) | RQ-02, RQ-04, RQ-10 |
| A14 | `ProgressFault = $null`, `TickFaults` rỗng, `ReceiveOutcome = Succeeded` (ca không lỗi) | RQ-12, RQ-13 |
| A15 | Mỗi ngoại lệ tiêm vào catch/finally/reporter/Stop có mục tương ứng trong `TickFaults` (`Where`, `Phase`); số mục ≤ 20 | RQ-13, RQ-14 |
| A16 | SHA-256 production trước = sau run | Phạm vi |
| A17 | `ReceiveOutcome` và `ReceiveCount` đúng giá trị trong bảng RC của spec §2.4 | RQ-15 |
| A18 | Không notice nào (`Status`, `CleanupStatus`) chứa nội dung khẳng định đã dọn dẹp/giải phóng ở RC-B/C/D/NotStarted; không field nào trong state mang nghĩa "đã dispose" | RQ-15 |
| A19 | `Orphan` = job đã detach ở RC-B và `NotStarted`; `$null` ở các ca khác | RQ-14, RQ-15 |
| A20 | Không có lần gọi `Receive-DeployWork` nào sau tick có `Detach`; không lần gọi `Dispose` nào từ ngoài `Receive-DeployWork` (đếm bằng proxy / wrapper) | RQ-05, RQ-06 |

## 3. Phân loại kỳ vọng trên baseline (yêu cầu R4)

Mỗi test có cột "Baseline" với một trong bốn loại:

| Loại | Nghĩa | Dùng cho Gate G0-3 |
|---|---|---|
| **RED-B** (behavioral) | Baseline phải tái hiện **hành vi lỗi** (ví dụ dispatcher-unhandled, Job giữ, Status sai). Nếu không tái hiện → dừng, phân tích sai, báo Architect | Bắt buộc tái hiện |
| **RED-I** (instrumentation) | Baseline chỉ FAIL vì thiếu bản ghi mới (`ProgressFault`, `TickFaults`, `ReceiveOutcome`, `Orphan`); hành vi nhìn thấy có thể giống sau sửa. **Không** được tính là tái hiện lỗi | Ghi nhận, không chứng minh lỗi |
| **GUARD** | Baseline phải PASS phần hành vi; test là hàng rào hồi quy | Bắt buộc PASS |
| **N/A** | Kịch bản phụ thuộc cấu trúc chỉ có sau sửa (ví dụ thay thế `Complete-DeployDefaultsTask`) | Không chạy trên baseline |

Mức tin cậy của RED-B:
- IF-02…IF-06: đã quan sát runtime ở G-03 (15/15).
- FN-*, SC-02, SC-03, SC-05, SC-06: **dự đoán từ source**, chưa quan sát. G0-3 là lần đầu kiểm chứng.

## 4. Site IN-FLIGHT (L150 baseline) — G-03

| Test ID | Kịch bản | Tiêm lỗi | Baseline | Kỳ vọng sau sửa |
|---|---|---|---|---|
| RV04-IF-01 | Control (Cleanup, worker `Success`) | Không | **GUARD**: A01–A09, A11–A13 PASS (A14/A17 RED-I) | PASS A01–A14, A17, A20; text/kind trùng run baseline |
| RV04-IF-02 | ThrowPersistent | `throw` ở mọi lời gọi IN-FLIGHT | **RED-B** (G-03 đã quan sát): FAIL A01, A02, A05–A08 | PASS A01–A13, A17, A20; A10 `Site=InFlight`, `Count` = số tick có Progress |
| RV04-IF-03 | DotNetPersistent | Ngoại lệ .NET (statement-terminating) ở mọi lời gọi IN-FLIGHT | **RED-B** như IF-02 | như IF-02 |
| RV04-IF-04 | ThrowTransient | `throw` đúng 1 lần ở lời gọi IN-FLIGHT đầu | **RED-B** như IF-02 | PASS; A10 `Count=1`; các tick sau vẽ tiến độ thành công (D-1) |
| RV04-IF-05 | DataFault | `Progress.Percent` = chuỗi không phải số khi worker chạy; trả về hợp lệ **trước** khi worker kết thúc | **RED-B** như IF-02 | PASS; lỗi do production tự ném; A10 `Site=InFlight` |
| RV04-IF-06 | ThrowBare | Như IF-02, không gắn tick observer | **RED-B** như IF-02 | PASS A01–A12, A17 (đo qua trạng thái cuối) |

## 5. Site FINAL (L157 baseline) — đánh giá riêng

Kết quả mục 4 **không** dùng để kết luận mục này và ngược lại. L157 hiện **UNVERIFIED**; mọi kỳ vọng baseline dưới đây là dự đoán từ source.

| Test ID | Kịch bản | Tiêm lỗi | Baseline (dự đoán) | Kỳ vọng sau sửa |
|---|---|---|---|---|
| RV04-FN-01 | FinalThrow, worker `Success` | `throw` ở lời gọi FINAL | **RED-B**: A01–A08 PASS; FAIL A09, A11 (`Status`=Error với thông điệp tiêm, `CleanupBar`≠100, mất log path) | PASS A01–A12, A17, A20; A10 `Site=Final`; ghi chú phụ trong `CleanupStatus`; kind giữ `Success` |
| RV04-FN-02 | FinalDotNet, worker `Success` | Ngoại lệ .NET ở FINAL | **RED-B** như FN-01 | như FN-01 |
| RV04-FN-03 | FinalThrow, worker `Attention` | `throw` ở FINAL | **RED-B** FAIL A09/A11 | PASS; kind giữ `Attention` |
| RV04-FN-04 | FinalThrow, worker `Error` (worker tự bắt lỗi, trả `Kind='Error'`) | `throw` ở FINAL | **RED-B** FAIL A09/A11 (thông điệp bị thay) | PASS; giữ thông điệp **của worker** |
| RV04-FN-05 | FinalDataFault | `Percent` không hợp lệ **chỉ sau** worker kết thúc, trước tick hoàn tất | **RED-B** FAIL A09/A11 (nếu hàm production ném với dữ liệu này; harness xác minh trước bằng gọi trực tiếp trong process riêng, ghi kết quả) | PASS; lỗi do production tự ném |
| RV04-FN-06 | InFlight + Final cùng job | ThrowPersistent ở cả hai site | **RED-B** như IF-02 (không tới FINAL) | PASS; `ProgressFault` giữ `Site` lần đầu = `InFlight`, `Count` gồm cả lần Final; thông báo tiến độ chỉ 1 lần |

## 6. Receive và cleanup (spec §2.4, yêu cầu R1)

| Test ID | Ca spec | Fixture / tiêm | Baseline | Kỳ vọng sau sửa |
|---|---|---|---|---|
| RV04-RC-01 | RC-A | Worker thật, `Success` | **GUARD** (A01–A09, A11; A17 RED-I) | A01–A09, A11, A14, A17 (`Succeeded`, `ReceiveCount=1`), A20 |
| RV04-RC-02 | RC-B | Proxy: `Async.IsCompleted` = `True` (tick) rồi `False` (Receive) | Hành vi: Status=Error, nút mở lại, `Pipeline.Dispose`=0, `Space.Dispose`=0 (**GUARD** cho A01/A08). RED-I cho A17/A19 | A01, A02, A05, A06, A08, A17 (`PreEndInvokeFailure`), A18, A19 (`Orphan` set), A20; A03/A04: Dispose = 0 được ghi là **không cleanup**, không phải pass |
| RV04-RC-03 | RC-C | Worker thật `throw` (terminating) → EndInvoke ném | **GUARD** (A01–A08, A12; Status=Error) | A01–A08, A12, A17 (`Failed`), A18, A20 |
| RV04-RC-04 | RC-C | Proxy: `HadErrors=True` với `Streams.Error` 1 mục | **GUARD** như RC-03 | như RC-03; A03/A04 proxy Dispose = 1/1 |
| RV04-RC-05 | RC-D | Proxy: `EndInvoke` trả output, `Pipeline.Dispose` ném | Hành vi: Status=Error với thông điệp Dispose; `Space.Dispose`=0 (**GUARD** cho A01/A08). RED-I cho A17 | A01, A02, A05, A06, A08, A17 (`Failed`), A18, A20; ghi residual `Space.Dispose=0` (rủi ro đã biết, ngoài phạm vi) |
| RV04-RC-06 | RC-D | Proxy: `EndInvoke` ném **và** `Pipeline.Dispose` ném | Hành vi: Status hiện thông điệp Dispose (ngoại lệ gốc bị thay) | như RC-05; ghi nhận ngoại lệ gốc bị mất là hành vi của `Wpf.Runtime.ps1`, ngoài phạm vi |

## 7. Outer guard, Stop, reporter và lỗi thứ cấp (S-1…S-5, RC-E, RC-F, yêu cầu R2)

| Test ID | Kịch bản | Tiêm lỗi | Baseline | Kỳ vọng sau sửa |
|---|---|---|---|---|
| RV04-SC-01 | Worker ném + `Progress` | Worker `throw` | **GUARD** | A01–A08, A12, A17 (`Failed`), A18 |
| RV04-SC-02 | Catch path UI lỗi (S-1, RC-F) | Worker ném **và** `Set-DeployNotice` cho `CleanupStatus` ném | **RED-B** (dự đoán): FAIL A01 (ngoại lệ thoát catch) | A01–A08, A15 (`CleanupStatus`), A17 |
| RV04-SC-03 | Control thiếu trong finally (S-2) | `FindName('DefaultsSettings')` trả `$null` ở tick hoàn tất | **RED-B** (dự đoán): FAIL A01, A08 (`Close` không mở lại vì đứng sau) | A01; `Close`, `Refresh`, `Choices` mở lại; A07; A15 có `Enable:DefaultsSettings` |
| RV04-SC-04 | Reporter tiến độ lỗi (RC-F) | IN-FLIGHT persistent **và** notice tiến độ ném | **RED-B** như IF-02 | A01–A09, A17; `ProgressFault` vẫn được ghi; A15 có `ProgressNotice` |
| RV04-SC-05a | Stop ném một lần (RC-E) | Proxy timer: `Stop()` ném ở lần gọi đầu | **RED-B** (dự đoán): FAIL A01, A02 (=0), A05 (Stop ném trước `Job=$null`) | A01, A02 = 1, A05, A08, A15 (`Stop`), A17, A20; proxy nhận `Stop()` thành công ở tick thừa kế tiếp (RQ-16), sau đó 0 tick |
| RV04-SC-05b | Stop ném vĩnh viễn (RC-E) | Proxy timer: `Stop()` luôn ném | **RED-B** như SC-05a | A01, A02 = 1, A05, A08, A17, A20; tick thừa là no-op; `TickFaults` ≤ 20, `TickFaultOverflow` tăng; sau `Close()` timer dừng (Closed L195). A06 được thay bằng: không Receive và không notice mới nào ở tick thừa (đây là kỳ vọng riêng cho RC-E theo RQ-10, không phải nới A06) |
| RV04-SC-06 | Exception trước detach (S-4) | `Async.IsCompleted` ném đúng 1 lần (proxy) | **RED-B** (dự đoán): FAIL A01 và timer chết như G-03 | A01; `Job` giữ nguyên sau tick lỗi; tick sau hoàn tất bình thường; A02 = 1, A06, A15 (Phase `Poll`) |
| RV04-SC-07 | Exception sau detach, trước Receive | Thay `Complete-DeployDefaultsTask` trong bộ nhớ bằng hàm ném ngay | **N/A** (hàm chưa tồn tại) | A01; A02 = **0**; A17 (`NotStarted`), A18, A19 (`Orphan` set), A08, A07; không Receive ở các tick sau (A20) |
| RV04-SC-08 | Status notice lỗi trong Receive-failure path (RC-F) | Worker ném **và** `Set-DeployNotice` cho `Status` ném | **RED-B** (dự đoán): FAIL A01 | A01–A08, A15 (`Status`), A17 (`Failed`); `CleanupStatus` vẫn được thử |

## 8. Hồi quy

| Test ID | Phạm vi | Baseline | Kỳ vọng sau sửa |
|---|---|---|---|
| RV04-RG-01 | Action `Inspect` (`Progress=$null`), worker shim | GUARD | A01–A09, A14, A17; không có lời gọi tiến độ |
| RV04-RG-02 | Action `Printer`, worker shim | GUARD | như RG-01; log path hiện |
| RV04-RG-03 | `Browser`/`Pdf` rồi `Inspect`: logic `Pending` | GUARD | `Pending` và thông điệp xác nhận giống baseline |
| RV04-RG-04 | `App/Test-WpfRuntime.ps1` | GUARD | PASS |
| RV04-RG-05 | `App/Test-DefaultsWpf.ps1` (không sửa; D-4 OPEN) | GUARD | PASS |
| RV04-RG-06 | `App/Test-DesignRules.ps1` | GUARD | PASS (không đổi XAML) |
| RV04-RG-07 | `App/Build-UpdateIndex.ps1 -Check` | GUARD | PASS sau khi tạo lại index |
| RV04-RG-08 | Encoding `Defaults.UI.ps1` UTF-8 BOM + LF | GUARD | PASS |
| RV04-RG-09 | AST parse PS 5.1 của tệp đã sửa | GUARD | 0 lỗi |

## 9. Ngoài phạm vi (ghi rõ, không suy diễn)

| Mục | Nhãn |
|---|---|
| Đóng cửa sổ khi worker **đang chạy** (G-04) | UNVERIFIED, ngoài RV04 |
| Token nâng quyền, owner modal, thao tác người thật | UNVERIFIED |
| Nguồn ngoại lệ tự nhiên ở IN-FLIGHT/FINAL | UNVERIFIED |
| Timer khác của ứng dụng | Ngoài phạm vi; xem [RV04-RECURRENCE](RV04-RECURRENCE.md) |
| L155 `Set-DeployDefaultsView` (O-1) | Candidate / out-of-scope |
| `Space.Dispose` không chạy khi `Pipeline.Dispose` ném | Residual đã biết (Wpf.Runtime.ps1), ngoài phạm vi |
| Test tick trong CI | D-4 OPEN |
| Worker production / máy in thật (G-09) | Cấm chạy |

## 10. Tổng số

IF 6 + FN 6 + RC 6 + SC 9 + RG 3 runtime = **30 kịch bản × 3 = 90 process** cho lượt green. Lượt red chạy 29 kịch bản (bỏ SC-07 N/A) = 87 process. RG-04…RG-09 chạy bằng test/CI có sẵn.

Truy vết RQ → test → acceptance: [RV04-ACCEPTANCE §5](RV04-ACCEPTANCE.md#5-truy-vết-rq--test--acceptance).
