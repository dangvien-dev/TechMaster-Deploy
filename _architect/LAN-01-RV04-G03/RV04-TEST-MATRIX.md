# RV04 — Test matrix

**Trạng thái: DRAFT, chờ Architect review. Chưa chạy test nào. Không chạy harness G-03/RV04 trong giai đoạn này.**

Spec: [RV04-REMEDIATION-SPEC](RV04-REMEDIATION-SPEC.md). Nghiệm thu: [RV04-ACCEPTANCE](RV04-ACCEPTANCE.md).

## 1. Môi trường và fixture bắt buộc

| Mục | Yêu cầu |
|---|---|
| Host | Windows 10/11 thật, Windows PowerShell **5.1**, `-STA`, WPF Dispatcher thật (message loop chạy). Không dùng pwsh 7 cho harness runtime |
| Quyền | Không nâng quyền (như G-03). Ghi rõ host, build Windows, .NET Framework, PowerShell `$PSVersionTable`, quyền token |
| Worker | **Synthetic worker shim** như G-03; không gọi `Defaults.Core.ps1`, không đụng máy in/spooler/SMB/registry. Worker ghi `Progress.Lines`/`Percent`, rồi trả `[pscustomobject]@{Snapshot;Message;Kind;Log}` với `Kind` theo kịch bản |
| Production | Nạp `App/Defaults.UI.ps1` + `App/Wpf.Runtime.ps1` **đúng blob của head được kiểm** (ghi SHA-256 trước/sau run; production không được sửa trên đĩa). Fault injection chỉ trong bộ nhớ (wrapper hàm, dữ liệu `Progress`, stub `FindName`) |
| Định vị site | AST theo [spec §7](RV04-REMEDIATION-SPEC.md#7-định-vị-call-site-cho-test): `IN-FLIGHT` = lời gọi thứ 1, `FINAL` = lời gọi thứ 2 trong tick; fail-closed nếu số lời gọi ≠ 2. Ghi ánh xạ dòng |
| Lặp | Mỗi kịch bản **3 lần**, mỗi lần một process riêng (như G-03) |
| Quan sát | Event log JSONL (tick-begin/end, progress-call kèm site, receive, endinvoke indicator, dispose, timer IsEnabled, closing/closed, dispatcher-unhandled, notice text/kind), cửa sổ quan sát **6 giây** sau hoàn tất, canary timer độc lập |
| Gói evidence | stdout/stderr từng run, events, timeline, environment, summary, `SHA256SUMS.txt` phủ **mọi** tệp (bài học caveat Step 5: thiếu stdout/stderr và manifest) |

## 2. Bộ assertion (dùng chung)

| ID | Assertion | Spec |
|---|---|---|
| A01 | `dispatcher-unhandled` = 0 cho cả run | RQ-01 |
| A02 | `Receive-DeployWork` được gọi đúng **1** lần | RQ-05 |
| A03 | EndInvoke đã gọi (chỉ báo `commandInvokedSynchronously` đã hiệu chuẩn ở G-03), Pipeline disposed | RQ-06 |
| A04 | Runspace `RunspaceStateInfo.State = Closed` | RQ-06 |
| A05 | `Tag.Job = $null` trong vòng ≤ 1 tick sau `Async.IsCompleted=True` | RQ-05, RQ-11 |
| A06 | Sau hoàn tất `Timer.IsEnabled = False` và 0 tick-begin trong 6 s quan sát | RQ-10 |
| A07 | `Close()` và SC_CLOSE sau hoàn tất: `Closing.Cancel=False`, có sự kiện `Closed` | RQ-11 |
| A08 | `Close`, `Refresh`, `DefaultsSettings`, `Choices` đều `IsEnabled=True` sau hoàn tất | RQ-09 |
| A09 | `Status` text/kind = `r.Message`/`r.Kind` của worker (hoặc giá trị Inspect/Pending đã tính như baseline); **không** bằng thông điệp lỗi tiêm | RQ-07, RQ-12 |
| A10 | `ProgressFault.Site` đúng site tiêm, `Count ≥ 1`, `First` = thông điệp tiêm; thông báo `Attention` về tiến độ xuất hiện **đúng 1 lần** | RQ-03 |
| A11 | `CleanupBar.Value = 100`; `CleanupStatus` kind = `r.Kind` và text bắt đầu bằng `r.Message`; `Log.Text = 'Nhật ký: ' + r.Log` | RQ-07 |
| A12 | `Tag.Progress = $null` sau hoàn tất | RQ-07, RQ-08 |
| A13 | Trước hoàn tất timer vẫn tick liên tục (tick-begin tăng trong lúc worker chạy, kể cả sau lỗi tiêm) | RQ-02, RQ-10 |
| A14 | `ProgressFault = $null` và `TickFaults` rỗng (dùng cho ca không lỗi) | RQ-12, RQ-13 |
| A15 | Mỗi ngoại lệ tiêm vào catch/finally/reporter có mục tương ứng trong `TickFaults` (không nuốt im lặng) | RQ-13, RQ-14 |
| A16 | Production SHA-256 trước = sau run | Phạm vi |

## 3. Site IN-FLIGHT (L150 baseline) — G-03

Kế thừa đủ 6 kịch bản G-03 để so sánh trước/sau, cùng tên, cùng cách tiêm, nhưng anchor theo AST.

| Test ID | Kịch bản | Tiêm lỗi | Kỳ vọng **trên baseline** (red) | Kỳ vọng **sau sửa** (green) |
|---|---|---|---|---|
| RV04-IF-01 | Control | Không | PASS (A01–A09, A11–A14) | PASS, hành vi giống hệt baseline (A09/A11 so trực tiếp với run baseline) |
| RV04-IF-02 | ThrowPersistent | `throw` ở mọi lời gọi IN-FLIGHT | FAIL A01, A02, A05–A08 (tái hiện G-03) | PASS A01–A13; A10 `Site=InFlight`, `Count` = số tick có Progress |
| RV04-IF-03 | DotNetPersistent | Ngoại lệ .NET (statement-terminating) ở mọi lời gọi IN-FLIGHT | FAIL như IF-02 | PASS như IF-02 |
| RV04-IF-04 | ThrowTransient | `throw` đúng 1 lần ở lời gọi IN-FLIGHT đầu | FAIL như IF-02 | PASS; A10 `Count=1`; các tick sau vẽ tiến độ thành công (D-1) |
| RV04-IF-05 | DataFault | `Progress.Percent` = chuỗi không phải số trong khi worker chạy; trả về hợp lệ **trước** khi worker kết thúc | FAIL như IF-02 | PASS; lỗi do hàm production tự ném; A10 `Site=InFlight` |
| RV04-IF-06 | ThrowBare | Như IF-02, không gắn tick observer | FAIL như IF-02 | PASS A01–A12 (đo qua trạng thái cuối) |

## 4. Site FINAL (L157 baseline) — đánh giá riêng

Kết quả mục 3 **không** dùng để kết luận mục này và ngược lại.

| Test ID | Kịch bản | Tiêm lỗi | Kỳ vọng trên baseline (dự đoán từ source, chưa test) | Kỳ vọng sau sửa |
|---|---|---|---|---|
| RV04-FN-01 | FinalThrow, worker `Success` | `throw` ở lời gọi FINAL | A01–A08 PASS; **FAIL A09, A11**: `Status`=Error với thông điệp tiêm, `CleanupBar`≠100, mất log path | PASS A01–A12; A10 `Site=Final`, ghi chú phụ trong `CleanupStatus`, kind vẫn `Success` |
| RV04-FN-02 | FinalDotNet, worker `Success` | Ngoại lệ .NET ở FINAL | như FN-01 | như FN-01 |
| RV04-FN-03 | FinalThrow, worker `Attention` | `throw` ở FINAL | FAIL A09/A11 | PASS; kind giữ `Attention` |
| RV04-FN-04 | FinalThrow, worker `Error` (worker tự bắt lỗi, trả `Kind='Error'`) | `throw` ở FINAL | FAIL A09/A11 (thông điệp bị thay) | PASS; thông điệp **của worker** được giữ |
| RV04-FN-05 | FinalDataFault | `Percent` không hợp lệ **chỉ sau** worker kết thúc, trước tick hoàn tất | FAIL A09/A11 | PASS; lỗi do production tự ném |
| RV04-FN-06 | InFlight + Final cùng job | ThrowPersistent ở cả hai site | FAIL như IF-02 (không tới FINAL) | PASS; `ProgressFault` giữ `Site` lần đầu = `InFlight`, `Count` gồm cả lần Final; thông báo tiến độ chỉ 1 lần |

## 5. Lỗi thứ cấp trong đường cleanup (S-1, S-2, outer guard)

| Test ID | Kịch bản | Tiêm lỗi | Kỳ vọng sau sửa |
|---|---|---|---|
| RV04-SC-01 | Worker ném (terminating) + `Progress` | Không tiêm UI; worker `throw` | A01–A08, A12; `Status`=Error với thông điệp worker (RQ-08); Receive vẫn dispose |
| RV04-SC-02 | Catch path UI lỗi | Worker ném **và** `Set-DeployNotice` cho `CleanupStatus` ném | A01–A08; A15 có mục cho CleanupStatus; `Status` vẫn hiện lỗi worker |
| RV04-SC-03 | Một control thiếu trong finally | Stub `FindName('DefaultsSettings')` trả `$null` trong tick hoàn tất | A01; `Close`, `Refresh`, `Choices` `IsEnabled=True`; A07; A15 có `Enable:DefaultsSettings` |
| RV04-SC-04 | Reporter lỗi | Lỗi IN-FLIGHT persistent **và** `Set-DeployNotice` cho thông báo tiến độ ném | A01–A09; `ProgressFault` vẫn được ghi; A15 có `ProgressNotice` |
| RV04-SC-05 | `Stop()` ném | Thay `$sender` bằng proxy có `Stop()` ném (chỉ trong harness) | A01, A02 (đúng 1 lần), A05, A08; tick sau không Receive lại; A15 có `Stop` |
| RV04-SC-06 | Exception trước detach | Ném ở truy cập `Async.IsCompleted` đúng 1 lần (proxy) | A01; tick sau hoàn tất bình thường (timer không chết), A02 = 1 |

## 6. Hồi quy (action khác Cleanup và test hiện có)

| Test ID | Phạm vi | Kỳ vọng |
|---|---|---|
| RV04-RG-01 | Action `Inspect` (`Progress=$null`), worker shim | A01–A09, A14; không có lời gọi tiến độ |
| RV04-RG-02 | Action `Printer`, worker shim | như RG-01; log path hiện |
| RV04-RG-03 | `Browser`/`Pdf` rồi `Inspect`: logic `Pending` | `Pending` cập nhật và thông điệp xác nhận giống baseline |
| RV04-RG-04 | `App/Test-WpfRuntime.ps1` | PASS (không đổi Wpf.Runtime) |
| RV04-RG-05 | `App/Test-DefaultsWpf.ps1` | PASS; nếu D-4 = có, thêm ca tick tối thiểu (IF-02, FN-01, Control) chạy trên CI |
| RV04-RG-06 | `App/Test-DesignRules.ps1` | PASS (không đổi XAML) |
| RV04-RG-07 | `App/Build-UpdateIndex.ps1 -Check` | PASS sau khi tạo lại index |
| RV04-RG-08 | Encoding | `Defaults.UI.ps1` UTF-8 BOM + LF (bước encoding của CI) |
| RV04-RG-09 | AST parse PS 5.1 | `[Parser]::ParseFile` 0 lỗi cho tệp đã sửa |

## 7. Ngoài phạm vi (ghi rõ, không suy diễn)

| Mục | Nhãn |
|---|---|
| Đóng cửa sổ khi worker **đang chạy** (G-04: hủy khi I/O treo) | UNVERIFIED, ngoài RV04 |
| Token nâng quyền, owner modal, thao tác người thật | UNVERIFIED |
| Nguồn ngoại lệ tự nhiên ở IN-FLIGHT/FINAL | UNVERIFIED |
| Timer khác của ứng dụng | Ngoài phạm vi; xem [RV04-RECURRENCE](RV04-RECURRENCE.md) |
| L155 `Set-DeployDefaultsView` (O-1) | Ngoài phạm vi |
| Worker production / máy in thật (G-09) | Cấm chạy |

## 8. Ma trận truy vết yêu cầu → test

| RQ | Test |
|---|---|
| RQ-01 | Mọi test (A01) |
| RQ-02 | IF-02…IF-06 (A13) |
| RQ-03 | IF-02…IF-06, FN-01…FN-06, SC-04 (A10) |
| RQ-04 | IF-04 |
| RQ-05 | Mọi test (A02, A05), SC-05, SC-06 |
| RQ-06 | Mọi test (A03, A04) |
| RQ-07 | FN-01…FN-06 (A09, A11) |
| RQ-08 | SC-01, SC-02 |
| RQ-09 | SC-03 và mọi test (A08) |
| RQ-10 | Mọi test (A06, A13), SC-06 |
| RQ-11 | Mọi test (A05, A07) |
| RQ-12 | IF-01, RG-01…RG-03 (A09, A14) |
| RQ-13 | SC-02…SC-05 (A15), review tĩnh |
| RQ-14 | SC-05, SC-06 |
