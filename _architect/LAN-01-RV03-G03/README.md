# LAN-01 / RV03-G03 — Kiểm chứng runtime: lỗi ở timer Defaults và vòng đời worker

Ngày 02/12/2026. Executor: Claude Code (Lead Developer / Test Executor). Người nhận: Architect (review độc lập).
Baseline: `main` `6e4e0f4a8d6bf1ee3b6ba9de62a39c344f64f5a7`. Nhánh: `claude/lan-01-rv03-g03`.
Chỉ thị: [nguyên văn](DIRECTIVE-as-received.txt), [nguồn gốc](DIRECTIVE-PROVENANCE.md) (bổ sung sau khi mở Draft PR).

**G-03 không được đóng.** Chỉ thực hiện kiểm thử và lập bằng chứng. Không sửa production, version, `update-source.json`, handoff. Không mở B01, không đổi NEXT ARCH-02, giữ nguyên Phase Gate.

## 1. Kết luận

**Tái hiện được lỗi lifecycle, nhưng cơ chế khác giả thuyết ở một điểm.**

- Khi một ngoại lệ thoát khỏi lời gọi `Update-DeployCleanupProgressView` ở `Defaults.UI.ps1:150`, `Stop()` không chạy, `Tag.Job` còn nguyên, `Closing` bị hủy, `Receive-DeployWork` không được gọi và Pipeline/Runspace không được dispose. **CONFIRMED**.
- Giả thuyết "timer tiếp tục tick mỗi 200 ms và lặp ngoại lệ" bị **REFUTED**. Timer **ngừng hẳn trong im lặng** dù `IsEnabled` vẫn `True`. Mỗi ca chỉ có đúng 1 ngoại lệ và 1 hộp thoại lỗi.
- **Một lỗi thoáng qua là đủ** (`ThrowTransient`): lần gọi sau không bao giờ xảy ra nên không tự hồi phục.
- Sau hộp thoại lỗi, cửa sổ vẫn hiện "Đang chuẩn bị gỡ 2 mục…", thanh tiến độ 0, các nút `Đóng`, `Kiểm tra lại` và vùng lựa chọn bị khóa, dù worker đã chạy xong.

Điều này bác bỏ một phần mô tả G-03 trong [post-merge review](../LAN-01-RV01-B00-POST-MERGE-REVIEW.md) (dòng 83): không có tick sau để lặp lại L150 hay lặp MessageBox. Phần còn lại (Closing hủy đóng, không Receive/dispose) đúng trong phạm vi đã thử.

| Giả thuyết (số theo directive mục 1) | Kết quả | 15/15 ca fault |
|---|---|---|
| H2 Ngoại lệ thoát khỏi dòng 150 | CONFIRMED | Dispatcher nhận lỗi, script stack qua `Defaults.UI.ps1: line 150` |
| H3 `$sender.Stop()` không chạy | CONFIRMED | `IsEnabled=True` |
| H4 `$state.Job` không về `$null` | CONFIRMED | Job còn sau khi worker xong |
| H5 Timer tiếp tục tick và lặp lỗi | **REFUTED** | 0 tick, 0 lỗi thêm trong 6 giây; canary tick 30 lần |
| H6 Closing bị hủy | CONFIRMED | `Cancel=True` với cả nút X (SC_CLOSE) và `Window.Close()`; không có `Closed` |
| H7 Không Receive / dispose | CONFIRMED | Receive=0, EndInvoke chưa gọi, Pipeline chưa dispose, Runspace `Opened` |

### Kết quả từng test case

PASS = hành vi sản phẩm đúng kỳ vọng lifecycle; FAIL = xác nhận lỗi. Tiêu chí ghi trước khi chạy trong [TEST-PLAN](TEST-PLAN.md).

| TC | Kết quả | Căn cứ (mỗi kịch bản 3/3 lần) |
|---|---|---|
| G03-01 Exception propagation | **FAIL** | Lỗi thoát ra Dispatcher; tick không tới cuối, bỏ qua `Stop`/`Receive` |
| G03-02 Timer recurrence | **FAIL** | Không lặp lỗi, nhưng timer chết: không phục vụ job và cũng không được Stop |
| G03-03 Job state retention | **FAIL** | `Tag.Job` còn giữ, `Async.IsCompleted=True` |
| G03-04 Closing behavior | **FAIL** | Không đóng được sau khi worker đã xong |
| G03-05 Receive và dispose | **FAIL** | Receive=0; không EndInvoke, không dispose |
| G03-06 Control | **PASS** | 8 tick, Receive=1, Pipeline dispose, Runspace `Closed`, đóng bình thường, 0 lỗi |

Không có TC UNVERIFIED trong phạm vi đã thử. Các phần chưa thử ghi ở mục 11.

Năm kịch bản fault đều cho cùng kết quả: `ThrowPersistent`, `DotNetPersistent`, `ThrowTransient`, `DataFault` (hàm production tự ném, không bọc) và `ThrowBare` (không gắn tick observer).

## 2. Môi trường

Nguồn: [environment.json](Evidence/run-20261202T085942Z/environment.json).

| Mục | Giá trị |
|---|---|
| Windows | Windows 11 Pro 25H2, build 26200.9974. Model máy không phải máy ảo theo `Win32_ComputerSystem` (kiểm riêng, không ghi tên model) |
| PowerShell | 5.1.26100.9818 Desktop, CLR 4.0.30319.42000 |
| Process | AMD64, 64-bit, `-STA`, **không nâng quyền** (`elevated=false`), phiên tương tác |
| WPF | `WindowsBase` 4.8.9363.0; `ShowDialog` + Dispatcher message loop thật |
| `$ErrorActionPreference` trong tick | `Stop` (ghi nhận tại từng tick), giống shell |
| Thời điểm | 02/12/2026 15:59:45 (+07:00), 18 tiến trình, 18/18 hợp lệ |
| Trạng thái hệ thống | Spooler cùng PID, danh sách máy in cùng hash trước/sau ([system-state.json](Evidence/run-20261202T085942Z/system-state.json)) |

## 3. Baseline và SHA-256 file được kiểm

Mỗi file trên đĩa trùng blob tại baseline (`environment.json` ghi cả blob SHA).

| File | SHA-256 |
|---|---|
| `App/Defaults.UI.ps1` | `77f8de3917adc17c9176d9a98842428a6c6899462705213c1b82a2495194a113` |
| `App/Wpf.Runtime.ps1` | `c1f6dcd7bf267acee4809d9c56e143d6f7a3e423beb8794c49d8594dfead8411` |
| `App/Defaults.Core.ps1` | `84db58413dd902fa21b8ba705b67062ae0e1b4534af4f16bb9ba46c5b67e017f` |
| `App/Windows.Tools.ps1` | `8a0290736c1e54ec7f1ac27842088fc0cd6f195d27ebb23dd4dcd2585ff91b79` |
| `App/DefaultsWindow.xml` | `fdf968d98b014a36f2712baeeaf9008a27a55997f3e27b511a90af8633ce1daa` |
| `App/ConfirmWindow.xml` | `12136ccac3ba3ceb384f9c974b0089305656c769a8165f434503f70af9f2bb02` |
| `App/DesktopIdentity.cs` | `9d86eb764fb6db2c908f976c00191635579d65c43f99828c9eb5852d80acc1ab` |
| `App/TechMaster-Deploy.ps1` (chỉ trích handler Dispatcher) | `861ce19957134d943879d56d19fed09418e36663d6a5a4febd39278df0194fcb` |

## 4. Harness

| File | SHA-256 (đúng bản đã chạy) |
|---|---|
| [Harness-G03.ps1](Harness-G03.ps1) | `8ac89b82a6f6693a53bca4c654d6546c74731398647985199c9e155bcec1446a` |
| [Run-G03.ps1](Run-G03.ps1) | `78414f1ecbe087dde643fa2afc202a20740b9f87d57a8e9081df0d67b74b1898` |
| [Probe-EndInvokeIndicator.ps1](Probe-EndInvokeIndicator.ps1) | `06fd3919125f38c8c38b8de22a30639eebf0662b1d8e0e440d440cbab5d0b276` |
| [TEST-PLAN.md](TEST-PLAN.md) | `02c3b709087921f507b71a74e31a105b2493b73218c8fbdc89f7e8b93fd31674` |

Những gì được thay trong tiến trình test được liệt kê ở TEST-PLAN. Script worker production **không chạy lần nào** (`productionWorkerExecuted=false` ở mọi lần chặn); Pipeline/Runspace do hàm `Start-DeployWork` gốc tạo.

Chạy lại:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File _architect\LAN-01-RV03-G03\Run-G03.ps1
```

## 5. Raw log

[Evidence/run-20261202T085942Z/](Evidence/run-20261202T085942Z/): mỗi ca có `*.events.jsonl`, `*.stdout.txt`, `*.stderr.txt` (stdout/stderr đều rỗng); kèm `runs.json`, `summary.json`, `timeline.tsv`, `endinvoke-calibration.txt`, `SHA256SUMS.txt` (60/60 khớp; SHA-256 của chính file này: `80b4de650816224554207b80520a21ddf8a564efc565f85aff6dd6d25cd8ebaa`). `Evidence/.gitattributes` giữ nguyên byte khi commit. Hai log chạy thử trước đợt chính thức ở [Evidence/smoke-before-official/](Evidence/smoke-before-official/) (không dùng để chấm).

## 6. Timeline Dispatcher Timer

Đầy đủ: [timeline.tsv](Evidence/run-20261202T085942Z/timeline.tsv). Trích `ThrowPersistent-r1` (ms từ lúc tiến trình khởi động):

| ms | Sự kiện |
|---|---|
| 5167 | Trước fault: Job có, `IsEnabled=True`, `_operation` đang chờ |
| 5336 | `tick-begin` n=2, worker chưa xong |
| 5343 | `Update-DeployCleanupProgressView` gọi từ dòng 150, fault |
| 5384 | `Dispatcher.UnhandledException` (không có `tick-end` n=2) |
| 5549–6629 | Hộp thoại lỗi của shell, harness đóng |
| 6646 | `IsEnabled=True`, **`_operation=null`** |
| 12688 | Sau 6 giây: không tick, không lỗi thêm; worker `Completed` |
| 12704, 13329 | `Closing` `Cancel=True` (nút X, rồi `Window.Close()`) |
| 14954 | Probe: `Start()` — không có tick |
| 15153–15209 | Probe: `Stop()`+`Start()` — tick chạy, Receive, dispose |
| 16457–16479 | `Closing` `Cancel=False`, `Closed` |

## 7. Ngoại lệ và stack

| Kịch bản | Ngoại lệ tại Dispatcher |
|---|---|
| ThrowPersistent / Transient / Bare | `RuntimeException: RV03-G03-INJECTED-THROW #1` |
| DotNetPersistent | `MethodInvocationException: Exception calling "Fail" … "RV03-G03-INJECTED-DOTNET #1"` |
| DataFault | `RuntimeException: Cannot convert value "RV03-G03-INJECTED-DATA" to type "System.Double"` |

Script stack của `DataFault-r1` (hàm production nguyên trạng):

```text
at Update-DeployCleanupProgressView, …\App\Defaults.UI.ps1: line 59
at <ScriptBlock>, …\App\Defaults.UI.ps1: line 150
at Invoke-Pump, …\Harness-G03.ps1: line 211
```

.NET stack đi qua `DispatcherTimer.FireTick` → `ExceptionWrapper.InternalRealCall` → `ExceptionWrapper.TryCatchWhen`. Stack đầy đủ nằm trong sự kiện `dispatcher-unhandled`.

## 8. Job, Receive, Pipeline/Runspace, Closing

| Thời điểm (job Cleanup) | `Tag.Job` | Async xong | Pipeline | Đã dispose | EndInvoke | Runspace |
|---|---|---|---|---|---|---|
| Trước fault | có | không | Running | không | không | Opened / Busy |
| Ngay tại ngoại lệ | có | không | Running | không | không | Opened / Busy |
| Sau cửa sổ quan sát 6 giây (15/15) | có | **có** | Completed | **không** | **không** | **Opened**, còn trong `Get-Runspace` |
| Control sau khi xong (3/3) | null | có | Completed | có | có | Closed, không còn trong `Get-Runspace` |

- **Số lần Receive cho job Cleanup:** Control 1; mọi ca fault 0. (Job `Inspect` mở đầu được Receive 1 lần ở mọi ca.)
- **Closing/Closed:** ca fault: `Cancel=True` hai lần, không `Closed`, cửa sổ còn hiện. Control: `Cancel=False`, có `Closed`.
- Kết luận "không dispose" dựa trên cờ `isDisposed`, trạng thái Runspace và `Get-Runspace`, không suy từ việc `Tag.Job` còn tồn tại. Cờ EndInvoke được hiệu chuẩn trong `endinvoke-calibration.txt`.
- Rò rỉ lâu dài sau khi tiến trình tiếp tục chạy (GC/finalizer) **chưa đo**. Bằng chứng chỉ khẳng định tài nguyên không được ứng dụng giải phóng trong thời gian quan sát.

## 9. Nguyên nhân

1. Dòng 150 nằm ngoài `try/finally` của tick, trước `Stop()` (dòng 152).
2. Trong tick, `$ErrorActionPreference` là `Stop`. Dưới cấu hình này cả `throw` lẫn lỗi phương thức/ép kiểu đều thoát khỏi tick (cấu hình khác chưa thử).
3. `DispatcherTimer.FireTick` trên runtime này gọi `Tick` rồi mới `Restart()`, **không có exception handling clause nào** (IL ghi trong `environment.json`). Ngoại lệ làm bỏ qua `Restart()`: timer vẫn `IsEnabled=True` nhưng không còn lịch (`_operation=null`).
4. Handler `Dispatcher.UnhandledException` của shell đặt `Handled=True` nên ứng dụng chạy tiếp với timer đã chết.
5. Khi job đã khởi động, chỉ dòng 152 xóa `Tag.Job`, nên `Closing` (dòng 194) hủy mọi yêu cầu đóng.

Probe nhân quả (hành động của harness, không phải sản phẩm): `Start()` không tác dụng vì `IsEnabled` còn `True`; `Stop()` + `Start()` làm tick chạy lại và toàn bộ lifecycle hoàn tất. Đã đúng ở 15/15 ca.

## 10. Đề xuất sửa (chưa thực hiện, chờ Architect đặc tả và phê duyệt)

| Phương án | Nội dung | Đánh giá |
|---|---|---|
| **A (đề xuất)** | Trong tick của `New-DeployDefaultsWindow`, bọc riêng việc vẽ tiến độ ở dòng 150 **và** 157 bằng `try/catch`, ghi lỗi một lần ra giao diện/nhật ký, không nuốt im lặng | Phạm vi hẹp nhất; lỗi hiển thị không chạm vòng đời. Dòng 157 cần bọc vì nếu ném sẽ nhảy sang `catch` dòng 176 và bỏ qua thông báo kết quả cùng đường dẫn log (phân tích source, chưa test) |
| B | Chuyển dòng 150 xuống sau phần hoàn tất | Không đủ: tick khi job còn chạy vẫn cần cập nhật và vẫn có thể ném |
| C | Chặn lỗi chung trong `New-DeployTimer` | Đổi hành vi mọi timer của ứng dụng; cần audit riêng |

Tiêu chí nghiệm thu đề xuất cho bản sửa: TC-01…05 PASS ở cả 5 kịch bản fault, Control vẫn PASS. Harness hiện ghim số dòng 150 của baseline, phải cập nhật anchor sau khi sửa.

**Cập nhật sau review của Architect:** L150 và L157 được đánh giá riêng; đường lỗi L157 chưa được test. Xem [Coverage theo call site](Recurrence-Check.md#coverage-theo-call-site-l150-và-l157).

Quan sát cho Architect: hành vi ở mục 9.3 áp dụng cho mọi `DispatcherTimer`. Các timer khác **chưa được kiểm** (ngoài phạm vi directive).

## 11. Giới hạn / UNVERIFIED

- **Chưa xác định được nguồn ngoại lệ tự nhiên nào ở dòng 150.** Kết quả chứng minh hậu quả khi lỗi xảy ra, không chứng minh khả năng xảy ra.
- Test chạy **không nâng quyền**, trong khi `Launcher.manifest` yêu cầu `requireAdministrator`. Hành vi dưới token nâng quyền chưa kiểm.
- Cửa sổ tạo với `Owner=$null`, đặt ngoài màn hình, không có thao tác chuột thật. Với cửa sổ chính làm owner (modal), việc người dùng chỉ còn cách kết thúc tiến trình là **suy luận**.
- Worker giả lập vẫn chạy xong dù timer chết. Suy ra worker gỡ máy in thật cũng chạy tiếp mà người dùng không thấy kết quả; **chưa kiểm** (cấm chạy thao tác thật).
- Một máy, một bản Windows / .NET Framework. CI không chạy harness này.
- Ngoài phạm vi: G-04 (I/O treo), G-09, Printer/SMB thật, action không phải Cleanup (`Progress` chỉ được tạo cho Cleanup).

## 12. Sai lệch so với plan

Cả hai thay đổi diễn ra sau hai lần chạy thử và **trước** đợt chính thức; tiêu chí không đổi.

1. Chỉ báo EndInvoke ban đầu (`<EndInvokeAsyncResult>k__BackingField`) sai: vẫn `null` sau EndInvoke. Ca Control chạy thử phát hiện. Thay bằng `commandInvokedSynchronously` sau khi hiệu chuẩn.
2. Thêm phép hiệu chuẩn đó vào runner để lưu cùng bộ bằng chứng.

## 13. Recurrence

[Recurrence-Check.md](Recurrence-Check.md) cho LL-LAN-004 / PR-LAN-004 / PC-LAN-004.
