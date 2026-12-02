# RV04 — Remediation specification cho G-03 (L150) và L157

**Trạng thái: DRAFT — Revision 02, chờ Architect review.**

- G-03 vẫn OPEN. L157 vẫn UNVERIFIED (chỉ phân tích source).
- Chưa sửa production code. Không có quyền triển khai. Gate 0 chưa mở.

| Mục | Giá trị |
|---|---|
| Workstream / batch | LAN-01 / RV04 (remediation G-03) |
| Directive | Rev 00: ARCHITECT DIRECTIVE — NEXT ACTION, Giai đoạn B. Rev 01: ARCHITECT REVIEW DIRECTIVE — PR #33 / RV04 REVISION 01. **Rev 02: ARCHITECT DIRECTIVE — RV04 REVISION 02 / PR #33 (R1–R6)** |
| Soạn | Claude Code (Lead Developer) |
| Baseline | main `1b50a026707c017a3aaadfe8709ba1008d1f9144`. `App/Defaults.UI.ps1` blob `32ecd7c50dc8e5f237f5c213bdfb55a84c47aa15`, SHA-256 `77f8de3917adc17c9176d9a98842428a6c6899462705213c1b82a2495194a113`. `App/Wpf.Runtime.ps1` SHA-256 `c1f6dcd7bf267acee4809d9c56e143d6f7a3e423beb8794c49d8594dfead8411`. Cả hai trùng baseline G-03 `6e4e0f4` |
| Nguồn ràng buộc | Handoff main, mục "Remediation design và Founder approval" (Step 5). [README G-03](../LAN-01-RV03-G03/README.md) §1, §10, §11. [Recurrence-Check G-03](../LAN-01-RV03-G03/Recurrence-Check.md) mục "Coverage theo call site" |
| Test / nghiệm thu / kế hoạch | [RV04-TEST-MATRIX](RV04-TEST-MATRIX.md) · [RV04-ACCEPTANCE](RV04-ACCEPTANCE.md) · [RV04-IMPLEMENTATION-PLAN](RV04-IMPLEMENTATION-PLAN.md) · [RV04-RECURRENCE](RV04-RECURRENCE.md) |

Mọi số dòng theo blob `32ecd7c` (`App/Defaults.UI.ps1`) và `Wpf.Runtime.ps1` tại main `1b50a02`. Implementation sẽ làm dịch số dòng; test định vị call site theo danh tính (§9).

Nhãn cơ sở dùng trong tài liệu này:

| Nhãn | Nghĩa |
|---|---|
| **runtime-confirmed** | Có event runtime đã quan sát (G-03 run `20261202T085942Z`) |
| **source-predicted** | Suy ra từ đọc source; chưa có event runtime |
| **proxy-only** | Chỉ tái hiện được bằng proxy trong harness; không xảy ra trên đường thực theo lập luận ở đây |

## 1. Hiện trạng

### 1.1 Tick handler của `New-DeployDefaultsWindow`

```text
146  $timer=New-DeployTimer 200 {
147      param($sender,$event)
148      $view=$sender.Tag;$state=$view.Tag;$job=$state.Job
149      if(-not $job){return}
150      if($state.Progress){Update-DeployCleanupProgressView $view}        <-- site IN-FLIGHT (G-03)
151      if(-not $job.Async.IsCompleted){return}
152      $sender.Stop();$state.Job=$null
153      try{
154          $r=@(Receive-DeployWork $job)[-1]                                <-- Receive (Wpf.Runtime.ps1:292–301)
155          Set-DeployDefaultsView $view $r.Snapshot                        <-- O-1 (ngoài phạm vi)
156          if($state.Progress){
157              Update-DeployCleanupProgressView $view                       <-- site FINAL (L157)
158              $view.FindName('CleanupBar').Value=100
159              Set-DeployNotice ($view.FindName('CleanupStatus')) $r.Message $r.Kind
160              $state.Progress=$null
161          }
162          if($r.Log){...}                                                  (163–175: Pending / Inspect / Status)
176      }catch{
177          Set-DeployNotice ($view.FindName('Status')) <exception> 'Error'
178          if($state.Progress){Set-DeployNotice (CleanupStatus) <exception> 'Error';$state.Progress=$null}
179      }
180      finally{$view.FindName('Choices').IsEnabled=$true;foreach($name in 'Refresh','DefaultsSettings','Close'){$view.FindName($name).IsEnabled=$true}}
181  }
```

- `Closing` (L194) hủy đóng khi `Tag.Job` khác `$null`. `Closed` (L195) gọi `$sender.Tag.Timer.Stop();$sender.Tag.Timer.Tag=$null`.
- `Start-DeployDefaultsTask` khóa `Choices`, `Refresh`, `DefaultsSettings`, `Close` (L90–91), gán `$state.Job` (L95) rồi mới `Timer.Start()` (L112).
- `Progress` chỉ được tạo cho action `Cleanup` (L84).

### 1.2 `Receive-DeployWork` — owner duy nhất của cleanup, không được sửa

```text
292  function Receive-DeployWork($work) {
293      if (-not $work.Async.IsCompleted) { throw 'Background operation has not completed.' }   <-- (a) ném TRƯỚC try
294      try {
295          $output = @($work.Pipeline.EndInvoke($work.Async))                                    <-- (b) worker terminating error
298          if ($work.Pipeline.HadErrors -and $work.Pipeline.Streams.Error.Count) { throw ... }   <-- (c)
299          return $output
300      } finally { $work.Pipeline.Dispose(); $work.Space.Dispose() }                           <-- (d) Pipeline.Dispose; (e) Space.Dispose
301  }
```

Quyền sở hữu cleanup: **chỉ** khối `finally` ở L300 dispose Pipeline (d) rồi Runspace (e). Tick và mọi hàm trợ giúp RV04 không dispose, không gọi lại Receive/EndInvoke. Không có owner thứ hai, nên không thể double-dispose. `Wpf.Runtime.ps1` không đổi trong RV04.

### 1.3 Cơ chế khiến timer "chết im lặng"

- Quan sát (runtime-confirmed, G-03 H5 REFUTED, 15/15 ca fault): sau khi một ngoại lệ thoát khỏi tick, timer không tick nữa dù `IsEnabled=True`; `Stop(); Start()` làm nó chạy lại.
- Cơ chế (source-predicted, suy từ mã tham chiếu .NET Framework `DispatcherTimer`): timer chỉ tự lên lịch lại sau khi delegate `Tick` trả về bình thường.

Hệ quả thiết kế:

- Không để bất kỳ ngoại lệ nào thoát khỏi tick.
- Tick trả về bình thường thì timer còn enabled sẽ tick tiếp. Spec dựa vào tính chất này cho các lỗi xảy ra trước detach (§3).

## 2. Phân tích các call site và đường lỗi

IN-FLIGHT và FINAL được phân tích, đặc tả, kiểm thử và nghiệm thu riêng. Kết quả của vị trí này không dùng để kết luận cho vị trí kia.

### 2.1 Site IN-FLIGHT — L150 — G-03 CONFIRMED / OPEN (runtime-confirmed)

| Thuộc tính | Giá trị |
|---|---|
| Thời điểm | Mỗi tick khi `Job` còn và `Progress` khác `$null`, **trước** kiểm tra `Async.IsCompleted` |
| Bảo vệ hiện có | Không có. Nằm ngoài `try` ở L153 |
| Khi ném | Ngoại lệ thoát tick: `Stop()` không chạy, `Job` còn giữ, Receive không được gọi, Pipeline/Runspace không dispose, timer chết với `IsEnabled=True`, `Closing` bị hủy, nút còn khóa, UI vẫn hiện "Đang chuẩn bị…" |
| Bằng chứng | 15/15 ca fault G-03 (ThrowPersistent, DotNetPersistent, ThrowTransient, DataFault, ThrowBare × 3) |
| Mức độ | **Cao**: khóa vòng đời, rò rỉ tài nguyên worker, người dùng không thấy kết quả của một thao tác có thay đổi hệ thống |
| Nguồn ngoại lệ tự nhiên | UNVERIFIED |

### 2.2 Site FINAL — L157 — UNVERIFIED (source-predicted, **không** runtime-confirmed)

| Thuộc tính | Giá trị |
|---|---|
| Thời điểm | Đúng một lần, sau khi Receive trả về **bình thường** và sau L155 |
| Trạng thái lúc ném | Timer đã `Stop()`, `Job=$null`, Receive=1, `finally` L300 đã chạy xong mà không ném. Vòng đời không bị khóa |
| Khi ném (dự đoán) | Nhảy sang `catch` L176. Bỏ qua `CleanupBar=100` (L158), thông báo kết quả ở `CleanupStatus` (L159), log path (L162), `Status` với `r.Message/r.Kind` (L175). `Status` và `CleanupStatus` hiện thông điệp của lỗi vẽ tiến độ với kind `Error`. `finally` L180 vẫn mở lại nút |
| Hậu quả | **Báo sai kết quả** của worker; mất log path |
| Mức độ | **Trung bình** |
| Bằng chứng runtime | 0/18 ca G-03 tiêm lỗi tại đây |

### 2.3 Rủi ro thứ cấp trong cùng tick (source-predicted)

| ID | Vị trí | Rủi ro trên baseline | RV04 |
|---|---|---|---|
| S-1 | `catch` L177–178 | Notice trong catch ném → ngoại lệ thoát tick (sau `Stop`): Dispatcher unhandled, không khóa | Best-effort từng lệnh (RQ-08) |
| S-2 | `finally` L180 | Một `FindName` trả `$null` → các nút sau nó không được mở lại (`Close` cuối danh sách); ngoại lệ thoát tick | Mở lại từng control, `Close` trước (RQ-09) |
| S-3 | L155 | Ném → báo sai kết quả như L157 | **Ngoài RV04**, candidate O-1 (D-6) |
| S-4 | L148, L151 | Ném ngoài try → timer chết như G-03 | Outer guard trước detach (RQ-14) |
| S-5 | L152 `$sender.Stop()` | Ném **trước** `$state.Job=$null` → Job giữ, Receive=0, thoát tick, timer chết | Detach trước Stop; Stop có chính sách riêng (RQ-05, RQ-16) |

### 2.4 Các trường hợp Receive / cleanup

Bảng dưới là hành vi **sau sửa** theo spec. Hai trạng thái riêng biệt, không trộn:

- `ReceiveOutcome ∈ {Succeeded, Failed, PreEndInvokeFailure, NotStarted}`: kết quả lời gọi Receive (RQ-15).
- `CleanupState ∈ {OwnerCompleted, PartialObserved, Unresolved, Unknown}`: những gì **tick biết được** về cleanup (RQ-17). Không giá trị nào nghĩa là "cleanup đã được xác nhận". Xác nhận chỉ đến từ event quan sát của harness.

| `CleanupState` | Điều kiện gán | Ý nghĩa |
|---|---|---|
| `OwnerCompleted` | Receive trả về bình thường | `finally` L300 đã chạy hết mà không ném, tức cả (d) và (e) đều trả về. Đây là **suy luận** từ luồng điều khiển, không phải quan sát |
| `PartialObserved` | Receive ném từ trong `try`/`finally` **và** probe chỉ-đọc `$job.Space.RunspaceStateInfo.State` trả `Closed` | Runspace quan sát thấy đã đóng. Pipeline **không** quan sát được từ tick |
| `Unresolved` | (1) Receive ném trước `try` (a), hoặc (2) Receive chưa được gọi (`NotStarted`), hoặc (3) probe trả trạng thái khác `Closed` | Tài nguyên có thể chưa được giải phóng. **Residual**, không đánh giá cleanup thành công |
| `Unknown` | Probe ném hoặc không đọc được | Không có thông tin. Không đánh giá cleanup thành công |

Probe là thao tác **chỉ đọc** một property, trong try riêng; không gọi phương thức nào trên Pipeline/Runspace.

| Ca | Mô tả | Cơ sở | `Job` | Receive | Owner dispose / kết quả | `ReceiveOutcome` / `CleanupState` | Timer | Control | Hiển thị | Baseline |
|---|---|---|---|---|---|---|---|---|---|---|
| **RC-A** | Receive thành công | source-predicted; đường thành công runtime-confirmed (G-03 Control 3/3) | `$null` | 1 | L300 chạy hết | `Succeeded` / `OwnerCompleted` | Dừng | 4/4 mở | `r.Message`/`r.Kind`, log path, `CleanupBar=100` | Giống |
| **RC-B** | Receive ném ở (a), trước `try` | **proxy-only** (§2.5) | `$null` | 1 (ném ngay) | **Không** dispose: `finally` không được vào | `PreEndInvokeFailure` / `Unresolved`; `Orphan` = Held (§2.6) | Dừng | 4/4 mở | `Status`=`Error` + ghi chú D-7; không nói đã dọn dẹp | Hiển thị giống; baseline không ghi nhận |
| **RC-C** | EndInvoke ném (b) hoặc `HadErrors` (c); Dispose thành công | source-predicted (tầng Runspace có `Test-WpfRuntime`; tầng tick chưa quan sát) | `$null` | 1 | (d), (e) đều chạy | `Failed` / `PartialObserved` (nếu probe `Closed`) | Dừng | 4/4 mở | `Status`=`Error` với thông điệp worker; `CleanupStatus`=`Error` nếu có `Progress` | Giống |
| **RC-D1** | (d) `Pipeline.Dispose` ném | source-predicted | `$null` | 1 | (e) **không chạy** | `Failed` / `Unresolved` (probe ≠ `Closed`). **Residual O-3** | Dừng | 4/4 mở | `Status`=`Error` với thông điệp Dispose (thay ngoại lệ gốc nếu (b) cũng ném) + ghi chú D-7 | Hiển thị giống |
| **RC-D2** | (d) thành công, (e) `Space.Dispose` ném | source-predicted | `$null` | 1 | (d) chạy; (e) ném | `Failed` / `PartialObserved` nếu probe `Closed`, ngược lại `Unresolved` | Dừng | 4/4 mở | `Status`=`Error` với thông điệp Dispose; ghi chú D-7 nếu `Unresolved` | Hiển thị giống |
| **RC-NS** | Ngoại lệ sau detach, trước khi gọi Receive | proxy-only (chỉ do lỗi lập trình; SC-07 thay hàm trong bộ nhớ) | `$null` | **0** | Không dispose | `NotStarted` / `Unresolved`; `Orphan` = Held | Theo RQ-16 | 4/4 mở | `Status`=`Error` best-effort + ghi chú D-7 | N/A |
| **RC-E** | `Stop()` ném | source-predicted | `$null` (detach trước Stop) | 1 | Như RC-A/C/D theo kết quả Receive | Không đổi; Stop ghi riêng ở `StopState` (§3.2) | Theo chính sách §3.2 | 4/4 mở | Không đổi `Status`/`CleanupStatus`; hiển thị theo D-8 | Baseline: S-5, khóa vòng đời |
| **RC-F** | Reporter / notice ném | source-predicted | Không đổi | Không đổi (≤ 1) | Không đổi | Không đổi | Không đổi | 4/4 mở | Notice lỗi có thể không cập nhật; bản ghi trong bộ nhớ vẫn có | Baseline: S-1 |

Quy tắc:

1. `Job` về `$null` trước mọi bước có thể ném sau commit point (§3), nên Receive không bao giờ chạy lần hai.
2. Tick không gọi `Dispose`, không gọi Receive từ outer catch, không retry Receive.
3. Không giá trị `CleanupState` nào được hiển thị hay ghi nhận là "cleanup đã xác nhận".

### 2.5 RC-B là proxy-only: lập luận

Tick chỉ gọi Receive khi chính nó vừa đọc `$job.Async.IsCompleted = True` (pha `Poll`). Receive ném ở (a) chỉ khi lần đọc thứ hai trả `False`. Lần đọc thứ hai đó trả `False` chỉ có thể do một trong hai điều:

| # | Điều kiện | Có xảy ra trên đường thực? | Cơ sở |
|---|---|---|---|
| 1 | `$job.Async` bị gán sang đối tượng khác giữa hai lần đọc | Không. `grep` trong `App/` (trừ `Test-*`): khóa `Async` chỉ được gán một lần, ở `Wpf.Runtime.ps1:281` khi tạo hashtable. Hai lần đọc nằm trên cùng UI thread, không có `await`/message pump giữa chúng, trên cùng `$job` cục bộ | source-predicted (static, tại `1b50a02`) |
| 2 | Cùng đối tượng `IAsyncResult` đổi `IsCompleted` từ `True` về `False` | Không, theo source PowerShell mã nguồn mở. `BeginInvoke()` trả `PowerShellAsyncResult` (`internal sealed class PowerShellAsyncResult : AsyncResult`). Trong `AsyncResult.cs`, khai báo là `public bool IsCompleted { get; private set; }`. Setter `private` nên chỉ mã trong `AsyncResult` gán được. Tệp chỉ có hai lệnh gán, cả hai là `IsCompleted = true` (trong `SetAsCompleted` và `Release`). Không có lệnh gán `false` | source-predicted từ repo `PowerShell/PowerShell` (nhánh `master`, đọc 02/12/2026). **Windows PowerShell 5.1 là bản đóng; tương đương với 5.1 là UNVERIFIED** |

Kết luận: RC-B **không thể xảy ra** trên đường thực theo lập luận trên. Nhãn proxy-only. RV04 vẫn đặc tả RC-B như **defensive case**: nếu nó xảy ra, hệ thống không tuyên bố cleanup, không retry và không dispose.

### 2.6 Vòng đời `Orphan`

| Mục | Định nghĩa |
|---|---|
| Ý nghĩa | `$state.Orphan` giữ tham chiếu tới work hashtable đã detach khỏi `Job` nhưng owner cleanup (`finally` L300) **không được vào**: RC-B (`PreEndInvokeFailure`) hoặc RC-NS (`NotStarted`). Mục đích duy nhất là chẩn đoán; tham chiếu này không phải handle để cleanup |
| Owner của trạng thái | Window state (`$window.Tag`) của cửa sổ Defaults. Chỉ hai nơi được ghi: catch của bước hoàn tất (RC-B) và outer catch (RC-NS). Harness và chẩn đoán chỉ đọc |
| Owner của tài nguyên | Vẫn là `Receive-DeployWork`. Không ai khác được dispose. Vì Receive không được gọi lại nên tài nguyên ở trạng thái `Unresolved` |
| Trạng thái | `None` → `Held` → `Released` |
| `None → Held` | Chỉ khi `ReceiveOutcome ∈ {PreEndInvokeFailure, NotStarted}`. Gán đúng một lần cho mỗi job |
| `Held → Released` | (1) `Start-DeployDefaultsTask` của job kế tiếp khởi tạo lại state: tham chiếu bị bỏ, **không** dispose. (2) Cửa sổ đóng: tham chiếu theo window state ra khỏi phạm vi (không cần code mới ở `Closed`) |
| Cấm | `Held → Disposed` bởi tick; retry Receive; gọi `EndInvoke`; đổi `CleanupState` sang giá trị khác `Unresolved` |
| Ảnh hưởng tới UI | `Orphan` không chặn `Closing` (chỉ `Job` chặn) và không chặn job mới |

## 3. Outer guard, commit point và Stop

### 3.1 Các pha của tick

Biến cục bộ `$phase` ghi pha hiện tại; mọi fault ghi kèm pha.

| Pha | Việc | Ngoại lệ ở pha này | Hệ quả |
|---|---|---|---|
| `Read` | Đọc `$sender.Tag`, `$state`, `$job` | Outer catch, ghi `TickFaults` | Tick trả về bình thường → timer tick tiếp → thử lại. `Job` giữ nguyên |
| `Stale` | `Job=$null`: áp dụng chính sách Stop §3.2 rồi return | Bắt cục bộ, ghi `StopFaults` | Không Receive |
| `InFlight` | Vẽ tiến độ (bọc riêng, RQ-02) | Bắt cục bộ, `ProgressFault` Site=`InFlight` | Tiếp tục cùng tick |
| `Poll` | `$job.Async.IsCompleted` | Outer catch | **Trước detach**: timer tick tiếp, thử lại. `Job` giữ nguyên |
| — | Chưa xong → return | — | Timer tick tiếp |
| **`Detach`** (commit point) | `$state.Job=$null` | (gán hashtable) | Từ đây **cấm** Receive lần hai |
| `Stop` | Lần thử Stop thứ nhất (§3.2) | Bắt cục bộ, `StopFaults` | Tiếp tục bước hoàn tất |
| `Complete` | Receive đúng một lần → post → restore (`finally`) | Catch của bước hoàn tất (RC-B/C/D) | Ghi `ReceiveOutcome`, `CleanupState` |

Outer catch:

- Ghi `TickFaults` (Phase = pha hiện tại).
- **Không bao giờ gọi Receive, không dispose, không gọi Stop.**
- Pha `Detach` hoặc `Stop` (đã detach, chưa vào `Complete`): RC-NS. Ghi `ReceiveOutcome=NotStarted`, `CleanupState=Unresolved`, `Orphan` = Held; gọi `Enable-DeployDefaultsControls`; hiện `Error` best-effort.
- Pha `Complete`: bước hoàn tất đã tự xử lý; outer catch chỉ ghi.
- Pha trước `Detach`: không làm gì thêm.

### 3.2 Chính sách Stop có giới hạn (RC-E)

| Thuộc tính | Giá trị |
|---|---|
| Trạng thái | `StopState ∈ {Running, Stopped, Retrying, Failed}`; `StopAttempts` (số nguyên); `StopFaults` (danh sách riêng, **không** trộn với `TickFaults`, `ReceiveOutcome` hay kết quả worker) |
| Lần thử 1 | Ở pha `Stop`, ngay sau detach. Thành công → `Stopped`. Ném → `Retrying`, ghi `StopFaults` |
| Retry | Ở mỗi tick thừa (`Job=$null`) khi `StopState=Retrying`: thử lại. Tối đa **3 lần retry** (tổng **4 lần thử**, khoảng 600 ms với interval 200 ms) |
| Terminal | Sau lần thử thứ 4 thất bại: `StopState=Failed`. Từ đó tick thừa **return ngay**: không gọi `Stop`, không ghi fault, không đổi UI. Không có retry vô hạn |
| Tick thừa khi `Stopped` | Không xảy ra (timer đã dừng). Nếu vẫn xảy ra (ví dụ `Stop()` trả về mà timer vẫn chạy), coi như một lần thử mới theo cùng giới hạn |
| Chi phí terminal | Timer vẫn kích tick mỗi 200 ms; mỗi tick chỉ đọc state rồi return (O(1), không UI, không log) cho tới khi cửa sổ đóng |
| Hiển thị (D-8) | Không đổi `Status`/`CleanupStatus` (giữ kết quả worker/Receive). Khi vào `Failed`: nối **một** dòng ghi chú kỹ thuật vào `Log` (TextBlock), ví dụ "Ghi chú kỹ thuật: không dừng được bộ hẹn giờ sau 4 lần thử; đóng cửa sổ này." Nội dung cụ thể chờ Architect (D-8 OPEN) |

Close vẫn hoạt động khi Stop liên tục thất bại:

1. `Closing` (L194) chỉ hủy khi `Tag.Job` khác `$null`. Detach (`Job=$null`) xảy ra **trước** lần thử Stop đầu tiên, nên khi Stop ném thì `Job` đã là `$null`.
2. Nút `Đóng` được mở lại trong `finally` của bước hoàn tất. Bước này chạy sau lần thử Stop thứ nhất, không phụ thuộc kết quả Stop. Retry Stop sau đó chạy ở tick thừa, không chạm control.
3. Nút X / `Alt+F4` (SC_CLOSE) cũng đi qua `Closing`, nên áp dụng (1).
4. Sau khi đóng, `Closed` (L195, không sửa) gọi `Timer.Stop()`. Nếu lời gọi đó ném thì `Timer.Tag=$null` không chạy và ngoại lệ đi tới Dispatcher handler của cửa sổ chính. Timer khi đó vẫn kích tick no-op: tick đọc state, thấy `StopState=Failed` và return. Đây là **residual R-STOP**, nằm ngoài phạm vi vì `Closed` không được sửa trong RV04.

Phân biệt lỗi:

| Lỗi | Ghi ở | Ảnh hưởng `Status`/`CleanupStatus` |
|---|---|---|
| Worker (`r.Kind=Error`) | `r.Message`/`r.Kind` | Hiển thị như baseline |
| Receive (RC-B/C/D/NS) | `ReceiveOutcome`, `CleanupState`, `TickFaults` (chỉ RC-NS) | `Error` với thông điệp gốc |
| Stop (RC-E) | `StopState`, `StopAttempts`, `StopFaults` | **Không** đổi; chỉ ghi chú ở `Log` khi `Failed` |
| Tiến độ | `ProgressFault` | `Attention` một lần ở `CleanupStatus`; FINAL là ghi chú phụ |

## 4. Yêu cầu (normative)

Truy vết RQ → test → assertion → AC: [RV04-ACCEPTANCE §5](RV04-ACCEPTANCE.md#5-truy-vết-rq--test--assertion--acceptance).

| ID | Yêu cầu | Pha |
|---|---|---|
| **RQ-01** | Không ngoại lệ nào thoát khỏi tick handler, kể cả từ catch/finally, bộ ghi lỗi và chính sách Stop. `Dispatcher.UnhandledException` không nhận lỗi từ tick này | Tất cả |
| **RQ-02** | Lỗi vẽ tiến độ ở IN-FLIGHT PHẢI được bắt cục bộ quanh đúng lời gọi; tick PHẢI tới pha `Poll` trong cùng tick | InFlight |
| **RQ-03** | Lỗi vẽ tiến độ PHẢI được ghi nhận: `ProgressFault = @{Site; Count; First; Last}`; hiển thị `Attention` **một lần** mỗi job ở `CleanupStatus`; ghi nhận best-effort, không ném | InFlight, FINAL |
| **RQ-04** | Sau lỗi IN-FLIGHT, các tick sau PHẢI tiếp tục thử vẽ; chỉ giới hạn thông báo (D-1) | InFlight |
| **RQ-05** | Hoàn tất theo thứ tự `Detach` → `Stop` (lần 1) → `Receive`. Receive ≤ 1 lần mỗi job; không Receive sau tick đã detach | Detach/Complete |
| **RQ-06** | Chỉ `finally` của `Receive-DeployWork` dispose. Tick, outer catch, hàm trợ giúp không dispose, không gọi EndInvoke, không retry Receive | Complete |
| **RQ-07** | Lỗi ở FINAL PHẢI được bắt cục bộ; không thay `r.Message`/`r.Kind`, không bỏ qua `CleanupBar=100`, thông báo kết quả, log path, `Pending`/`Inspect`; ghi chú phụ (D-2) | FINAL |
| **RQ-08** | Receive lỗi: `Status`=`Error` với thông điệp gốc; `CleanupStatus`=`Error` nếu có `Progress`; `Progress=$null`; mỗi lệnh UI best-effort | Complete |
| **RQ-09** | Sau hoàn tất (mọi `ReceiveOutcome`), 4 control PHẢI được mở lại từng cái độc lập, `Close` trước | Restore |
| **RQ-10** | Timer không chạy vô hạn **có tác dụng**. Sau hoàn tất: `IsEnabled=False`, hoặc nếu Stop thất bại thì theo §3.2 (tối đa 4 lần thử, sau đó tick no-op không UI, không fault, không Stop). Trước hoàn tất timer tiếp tục tick | Tất cả |
| **RQ-11** | Không khóa vô thời hạn: trong tick đầu tiên thấy `IsCompleted=True`, `Job` về `$null`. `Closing` không bị hủy và nút `Đóng` hoạt động, kể cả khi Stop thất bại (§3.2). Đóng khi worker **đang chạy** giữ hành vi hiện tại (G-04) | Tất cả |
| **RQ-12** | Không đổi nghiệp vụ ở đường không lỗi | Tất cả |
| **RQ-13** | Không che lỗi: không catch rỗng, không `SilentlyContinue`, không `$null=` để bỏ ngoại lệ. Mọi catch mới ghi vào `ProgressFault`, `TickFaults` hoặc `StopFaults` | Tất cả |
| **RQ-14** | Outer guard theo §3.1. `TickFaults` giới hạn 20 mục, phần dư tăng `TickFaultOverflow`; hiện `Error` best-effort một lần mỗi job | Tất cả |
| **RQ-15** | Ghi `ReceiveOutcome` và `ReceiveCount`. Không thông báo nào nói tài nguyên đã được dọn dẹp/giải phóng | Complete |
| **RQ-16** | Chính sách Stop §3.2: tối đa 4 lần thử, terminal `Failed`, `StopFaults` tách riêng, không đổi `Status`/`CleanupStatus`, ghi chú `Log` một lần (D-8) | Stop/Stale |
| **RQ-17** | `CleanupState` theo bảng §2.4, chỉ từ luồng điều khiển của Receive và probe chỉ-đọc. `Unresolved` cho RC-B, RC-NS và mọi trường hợp probe khác `Closed`; `Unknown` khi probe lỗi. Không bao giờ ghi "đã xác nhận cleanup". Khi `Unresolved` hiển thị ghi chú D-7 | Complete |
| **RQ-18** | Vòng đời `Orphan` theo §2.6: chỉ `None → Held → Released`; không dispose, không retry; không chặn `Closing` | Complete |

## 5. Ràng buộc phạm vi

| Được phép (chỉ khi có chỉ thị triển khai riêng) | Không được phép |
|---|---|
| `App/Defaults.UI.ps1`: tick trong `New-DeployDefaultsWindow` (L146–181); tối đa 5 hàm trợ giúp private (`Register-DeployDefaultsProgressFault`, `Add-DeployDefaultsTickFault`, `Enable-DeployDefaultsControls`, `Complete-DeployDefaultsTask`, `Invoke-DeployDefaultsTimerStop`) | `App/Wpf.Runtime.ps1` |
| `Start-DeployDefaultsTask`: chỉ khởi tạo các field state của job (`ProgressFault`, `TickFaults`, `TickFaultOverflow`, `ReceiveOutcome`, `ReceiveCount`, `CleanupState`, `Orphan`, `StopState`, `StopAttempts`, `StopFaults`) | `App/Defaults.Core.ps1`, worker literal (L95–111), Update Engine, Worker Runspace, bảo mật, logic nghiệp vụ |
| Harness RV04 mới dưới `_architect/LAN-01-RV04-G03/` | `Update-DeployCleanupProgressView`, L87, `Closing`/`Closed`, XAML, `version.txt` (D-5), logger dùng chung (D-3), harness G-03 gốc |
| Test CI: **chưa** (D-4 OPEN) | Timer khác; G-04; G-09; O-1; O-3; R-STOP |

## 6. Thiết kế tham chiếu (non-normative)

**Không** phải code đã triển khai.

```powershell
$timer=New-DeployTimer 200 {
    param($sender,$event)
    $view=$null;$phase='Read';$job=$null
    try{
        $view=$sender.Tag;$state=$view.Tag;$job=$state.Job
        if(-not $job){$phase='Stale';Invoke-DeployDefaultsTimerStop $sender $state;return}   # bounded, §3.2
        $phase='InFlight'
        if($state.Progress){try{Update-DeployCleanupProgressView $view}catch{Register-DeployDefaultsProgressFault $view 'InFlight' $_}}
        $phase='Poll'
        if(-not $job.Async.IsCompleted){return}
        $phase='Detach';$state.Job=$null                        # commit point
        $phase='Stop';Invoke-DeployDefaultsTimerStop $sender $state   # attempt 1; never throws
        $phase='Complete';Complete-DeployDefaultsTask $view $job # Receive once; FINAL isolated; restore in finally
    }catch{
        Add-DeployDefaultsTickFault $view 'Tick' $phase $_      # never throws / Receives / disposes / Stops
        if($phase -in 'Detach','Stop' -and $view){
            $s=$view.Tag;$s.ReceiveOutcome='NotStarted';$s.CleanupState='Unresolved';if(-not $s.Orphan){$s.Orphan=$job}
            Enable-DeployDefaultsControls $view
        }
    }
}
```

```text
Invoke-DeployDefaultsTimerStop($timer,$state):     (never throws)
    if StopState -eq 'Failed': return                                (terminal no-op)
    if StopAttempts -ge 4: StopState='Failed'; return
    StopAttempts++
    try { $timer.Stop(); StopState='Stopped' }
    catch { StopFaults += ...; StopState = (StopAttempts -ge 4 ? 'Failed' : 'Retrying');
            if StopState -eq 'Failed': nối ghi chú D-8 vào Log (best-effort, một lần) }

Complete-DeployDefaultsTask($view,$job):
    try {
        preEnd = -not $job.Async.IsCompleted                   (true chỉ ở proxy RC-B)
        ReceiveCount++ ; $r = @(Receive-DeployWork $job)[-1]
        ReceiveOutcome='Succeeded'; CleanupState='OwnerCompleted'
        L155 (không đổi) ; FINAL bọc riêng ; CleanupBar=100 ; CleanupStatus = r.Message (+ghi chú phụ) / r.Kind ; Progress=$null
        log path ; Pending/Inspect ; Status = r.Message / r.Kind
    } catch {
        if ReceiveOutcome -ne 'Succeeded':
            if preEnd: ReceiveOutcome='PreEndInvokeFailure'; CleanupState='Unresolved'; Orphan=$job
            else:      ReceiveOutcome='Failed'; CleanupState = probe($job.Space.RunspaceStateInfo.State)
                       # 'Closed' -> PartialObserved ; khác -> Unresolved ; probe ném -> Unknown
        Status = Error <message> [+ ghi chú D-7 nếu Unresolved] (best-effort) ; CleanupStatus nếu Progress (best-effort) ; Progress=$null
    } finally { Enable-DeployDefaultsControls $view }
```

Nhận diện `PreEndInvokeFailure` dựa vào việc đọc lại `IsCompleted` ngay trước Receive, không dựa vào chuỗi thông báo. Không sửa `Wpf.Runtime.ps1`.

Lỗi xảy ra ở pha post (sau `ReceiveOutcome='Succeeded'`, ví dụ L155) vào catch nhưng **không** đổi `ReceiveOutcome`/`CleanupState`; vẫn hiển thị `Error` như baseline (O-1 ngoài phạm vi).

## 7. Ghi lỗi best-effort

1. Có bản ghi trong bộ nhớ (`ProgressFault`, `TickFaults`, `StopFaults`, `ReceiveOutcome`, `CleanupState`, `Orphan`).
2. Có cố gắng hiển thị.
3. Nếu (2) thất bại thì không ném tiếp và không chặn bước cleanup/restore kế tiếp.

Không ghi logger dùng chung (D-3).

## 8. Residual và candidate (không xử lý trong RV04)

| ID | Nội dung | Cơ sở |
|---|---|---|
| O-1 | L155 ném → báo sai kết quả | source-predicted; candidate (D-6) |
| O-3 | `Pipeline.Dispose` ném → `Space.Dispose` không chạy; ngoại lệ gốc bị thay (`Wpf.Runtime.ps1:300`) | source-predicted; đã ghi ở handoff. RV04 chỉ đánh dấu `Unresolved` |
| R-STOP | `Closed` gọi `Timer.Stop()` ném → `Timer.Tag` không được xóa; timer tick no-op cho tới khi process kết thúc | source-predicted; `Closed` ngoài phạm vi |

## 9. Định vị call site cho test

- `IN-FLIGHT` = lời gọi `Update-DeployCleanupProgressView` thứ nhất trong tick của `New-DeployDefaultsWindow`, tính cả hàm trợ giúp mà tick gọi.
- `FINAL` = lời gọi thứ hai.
- Baseline: dòng 150 và 157. Fail-closed nếu tổng số lời gọi khác 2.
- Evidence ghi ánh xạ dòng kèm blob SHA hai phiên bản.

## 10. Quyết định

Các lựa chọn là **định hướng review**, không phải quyền triển khai.

| ID | Quyết định | Trạng thái |
|---|---|---|
| D-1 | Tiếp tục thử vẽ tiến độ sau lỗi IN-FLIGHT, chỉ giới hạn thông báo | Tiếp nhận (Rev 01) |
| D-2 | Ghi chú lỗi FINAL là ghi chú phụ; bảo toàn Message/Kind/log path | Tiếp nhận |
| D-3 | Không ghi logger dùng chung | Tiếp nhận |
| D-4 | Test tick trong CI: chờ review khả năng WPF Dispatcher thực tế trên CI | **OPEN** |
| D-5 | Không bump version khi chưa có Founder approval | Tiếp nhận |
| D-6 | L155 ngoài RV04, ghi O-1 riêng | Tiếp nhận |
| D-7 | Ghi chú hiển thị khi `CleanupState=Unresolved`. Đề xuất: nối vào `Status` câu "Tài nguyên tác vụ nền chưa được xác nhận giải phóng." Không dùng từ "đã dọn dẹp" | **OPEN** (đề xuất Rev 02) |
| D-8 | Hiển thị khi `StopState=Failed`. Đề xuất: một dòng ghi chú kỹ thuật ở `Log`, không đổi `Status`/`CleanupStatus` | **OPEN** (đề xuất Rev 02) |
| D-9 | Giới hạn Stop: 4 lần thử (1 + 3 retry). Đề xuất của Lead để Architect duyệt | **OPEN** (đề xuất Rev 02) |
