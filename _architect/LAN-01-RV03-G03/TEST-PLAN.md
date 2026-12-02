# LAN-01 / RV03-G03 — Test Plan

Lập ngày 02/12/2026, **trước lần chạy harness đầu tiên**. Tiêu chí ở đây không được sửa theo kết quả; mọi thay đổi sau khi chạy phải ghi ở mục "Sai lệch so với plan" trong [README](README.md).

- Directive: ARCHITECT DIRECTIVE LAN-01 / RV03-G03. Executor: Claude Code (Lead Developer / Test Executor).
- Baseline: `main` `6e4e0f4a8d6bf1ee3b6ba9de62a39c344f64f5a7`. Nhánh: `claude/lan-01-rv03-g03`.
- Phạm vi: `App/Defaults.UI.ps1` (`New-DeployDefaultsWindow`, tick, `Update-DeployCleanupProgressView`, Closing/Closed) và `App/Wpf.Runtime.ps1` (`Start-DeployWork`, `Receive-DeployWork`, dispose). Không G-04, G-09, không Printer/SMB thật.
- Không sửa production, version, `update-source.json`, handoff.

## Môi trường

Windows thật, Windows PowerShell 5.1, STA, WPF `ShowDialog` + Dispatcher message loop thật, mỗi ca một tiến trình riêng. Chi tiết máy ghi tự động vào `Evidence/run-*/environment.json`.

## Phương pháp

Harness dot-source nguyên trạng `Wpf.Runtime.ps1`, `Defaults.Core.ps1`, `Defaults.UI.ps1`; tạo cửa sổ thật bằng `New-DeployDefaultsWindow $null 'Cleanup'` và đi qua đúng `ContentRendered` → Inspect → bấm `RemoveOffline` → `Start-DeployDefaultsTask` → timer.

Chỉ thay trong bộ nhớ của tiến trình test:

| Thay thế | Lý do |
|---|---|
| `Start-DeployWork`: bỏ script worker production, gọi hàm gốc với script giả lập | Không đụng máy in/spooler. Pipeline và Runspace vẫn là thật. |
| `Confirm-Box` trả `$true` | Không có người bấm. |
| `Update-DeployCleanupProgressView`: bọc hàm gốc, chỉ ném lỗi khi caller là `Defaults.UI.ps1:150` | Fault injection đúng điểm. |
| Observer: thêm tick handler trước/sau handler production, đếm `Receive-DeployWork`, theo dõi Closing/Closed | Chỉ đọc. |
| Dialog lỗi: đặt ngoài màn hình, tự đóng sau 1 giây | Tránh treo harness. |

`Dispatcher.UnhandledException` dùng **nguyên văn** handler của shell, trích bằng AST từ `App/TechMaster-Deploy.ps1` lúc chạy. `$ErrorActionPreference='Stop'` giống shell dòng 3.

An toàn: dữ liệu tổng hợp tiền tố `RV03-SYNTHETIC`; bỏ chọn khởi động lại Spooler; kiểm shim đang có hiệu lực trước khi bấm nút; so trạng thái Spooler và danh sách máy in (chỉ lưu số lượng và hash) trước/sau.

## Ca chạy (mỗi ca lặp 3 lần)

| Scenario | Nội dung |
|---|---|
| `Control` | Không fault (TC-G03-06). |
| `ThrowPersistent` | `throw` ở mọi lời gọi từ dòng 150. |
| `DotNetPersistent` | Ngoại lệ từ phương thức .NET (statement-terminating) ở mọi lời gọi từ dòng 150. |
| `ThrowTransient` | `throw` đúng một lần. |
| `DataFault` | Không bọc hàm; đặt `Progress.Percent` thành chuỗi không phải số để hàm production tự ném (đối chứng bổ sung). |
| `ThrowBare` | Như `ThrowPersistent` nhưng không gắn tick observer (loại trừ ảnh hưởng của observer). |

Sau khi ghi lỗi đầu tiên, bơm message loop thêm 6 giây (30 chu kỳ 200 ms) với một timer canary độc lập để chứng minh loop còn chạy. Sau khi chấm xong, các ca fault chạy **probe nhân quả** (hành động của harness, không tính vào kết quả sản phẩm): tắt fault, gọi `Start()`, rồi `Stop()` + `Start()`. Timeout cứng 60 giây mỗi tiến trình.

## Giả thuyết (đánh số theo directive mục 1)

| ID | Giả thuyết | CONFIRMED khi | REFUTED khi |
|---|---|---|---|
| H2 | Ngoại lệ thoát khỏi lời gọi ở dòng 150 | Dispatcher nhận lỗi, script stack có `Defaults.UI.ps1: line 150` | Lỗi bị giữ trong tick |
| H3 | `$sender.Stop()` không chạy | Tick không tới cuối, `IsEnabled` còn True | Timer đã Stop |
| H4 | `$state.Job` không về `$null` | Job còn sau lỗi và sau khi worker xong | Job = null |
| H5 | Timer tiếp tục tick 200 ms và lặp lỗi | Có tick/lỗi tiếp theo | Không có tick tiếp theo trong 6 giây dù canary vẫn chạy |
| H6 | Closing bị hủy vì Job còn | `Cancel=True`, không có Closed, cửa sổ còn hiện | Cửa sổ đóng được |
| H7 | Receive không được gọi, không dispose | Receive=0, EndInvoke chưa diễn ra, Pipeline chưa dispose, Runspace còn Opened sau khi worker xong | Có Receive/dispose |

## Tiêu chí từng TC (hành vi lifecycle mong đợi của sản phẩm)

PASS = hành vi đáp ứng kỳ vọng. FAIL = xác nhận lỗi lifecycle. UNVERIFIED = thiếu bằng chứng hoặc các lần lặp không nhất quán. Kết quả giả thuyết ghi riêng ở bảng trên.

| TC | PASS khi |
|---|---|
| G03-01 | Lỗi vẽ tiến độ không làm bỏ qua đường hoàn tất job. |
| G03-02 | Sau lỗi, timer tiếp tục phục vụ job (không lặp lỗi vô hạn) hoặc được dừng cùng với việc hoàn tất job. |
| G03-03 | Job được giải phóng khỏi `Window.Tag` sau khi worker xong. |
| G03-04 | Cửa sổ đóng được sau khi worker xong. |
| G03-05 | Receive đúng một lần cho job Cleanup; Pipeline và Runspace được dispose. |
| G03-06 | Control: có tick, job xong, timer dừng, Job=null, Receive=1, Pipeline disposed, Runspace Closed, Closing không hủy, có Closed, không có lỗi Dispatcher. |

Kết quả harness chạy xong không đóng G-03.
