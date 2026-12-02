# RV04 — Remediation specification cho G-03 (L150) và L157

**Trạng thái: DRAFT — Revision 01, chờ Architect review. G-03 vẫn OPEN. L157 vẫn UNVERIFIED (chỉ phân tích source). Chưa sửa production code. Không có quyền triển khai.**

| Mục | Giá trị |
|---|---|
| Workstream / batch | LAN-01 / RV04 (remediation G-03) |
| Directive | Rev 00: ARCHITECT DIRECTIVE — NEXT ACTION, Giai đoạn B. Rev 01: ARCHITECT REVIEW DIRECTIVE — PR #33 / RV04 REVISION 01 (R1–R5) |
| Soạn | Claude Code (Lead Developer) |
| Baseline | main `1b50a026707c017a3aaadfe8709ba1008d1f9144`. `App/Defaults.UI.ps1` blob `32ecd7c50dc8e5f237f5c213bdfb55a84c47aa15`, SHA-256 `77f8de3917adc17c9176d9a98842428a6c6899462705213c1b82a2495194a113`. `App/Wpf.Runtime.ps1` SHA-256 `c1f6dcd7bf267acee4809d9c56e143d6f7a3e423beb8794c49d8594dfead8411`. Cả hai trùng baseline G-03 `6e4e0f4` (`git diff 6e4e0f4 HEAD -- App/` rỗng) |
| Nguồn ràng buộc | Handoff main, mục "Remediation design và Founder approval" (Step 5). [README G-03](../LAN-01-RV03-G03/README.md) §1, §10, §11. [Recurrence-Check G-03](../LAN-01-RV03-G03/Recurrence-Check.md) mục "Coverage theo call site" |
| Test / nghiệm thu / kế hoạch | [RV04-TEST-MATRIX](RV04-TEST-MATRIX.md) · [RV04-ACCEPTANCE](RV04-ACCEPTANCE.md) · [RV04-IMPLEMENTATION-PLAN](RV04-IMPLEMENTATION-PLAN.md) · [RV04-RECURRENCE](RV04-RECURRENCE.md) |

Mọi số dòng dưới đây theo blob `32ecd7c` (`App/Defaults.UI.ps1`) và `Wpf.Runtime.ps1` tại main `1b50a02`. Implementation sẽ làm dịch số dòng; test phải định vị call site theo danh tính (§8), không theo số dòng.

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

Các điểm liên quan trong `Defaults.UI.ps1`:

- `Closing` (L194) hủy đóng cửa sổ khi `Tag.Job` khác `$null`.
- `Closed` (L195) gọi `Timer.Stop()`.
- `Start-DeployDefaultsTask` khóa `Choices`, `Refresh`, `DefaultsSettings`, `Close` (L90–91), gán `$state.Job` rồi mới `Timer.Start()` (L95, L112).
- `Progress` chỉ được tạo cho action `Cleanup` (L84).

### 1.2 `Receive-DeployWork` (owner duy nhất của cleanup) — không được sửa

```text
292  function Receive-DeployWork($work) {
293      if (-not $work.Async.IsCompleted) { throw 'Background operation has not completed.' }   <-- ném TRƯỚC try: không dispose
294      try {
295          $output = @($work.Pipeline.EndInvoke($work.Async))                                    <-- có thể ném (lỗi terminating của worker)
298          if ($work.Pipeline.HadErrors -and $work.Pipeline.Streams.Error.Count) { throw ... }   <-- có thể ném
299          return $output
300      } finally { $work.Pipeline.Dispose(); $work.Space.Dispose() }                           <-- Pipeline.Dispose ném => Space.Dispose không chạy
301  }
```

Quyền sở hữu cleanup: **chỉ** khối `finally` ở L300 dispose Pipeline/Runspace. Tick không dispose. RV04 **không** thêm owner thứ hai (tránh double-dispose). Rủi ro "Pipeline.Dispose ném làm Runspace không được dispose" đã ghi riêng ở handoff và vẫn ngoài phạm vi.

### 1.3 Cơ chế khiến timer "chết im lặng"

Quan sát đã có từ G-03 (H5 REFUTED, 15/15 ca fault): sau khi một ngoại lệ thoát khỏi tick, timer không tick nữa dù `IsEnabled=True`, và `Stop(); Start()` làm nó chạy lại. Lead suy luận cơ chế từ mã nguồn tham chiếu .NET Framework của `DispatcherTimer`: timer chỉ tự lên lịch lại sau khi delegate `Tick` trả về bình thường. Cơ chế này là **suy luận (UNVERIFIED)**, nhưng khớp mọi quan sát runtime đã có.

Hệ quả thiết kế: **không được để bất kỳ ngoại lệ nào thoát khỏi tick.** Ngược lại, nếu tick trả về bình thường thì timer còn enabled sẽ tick tiếp. Spec dựa vào tính chất này cho các lỗi xảy ra trước detach (§3).

## 2. Phân tích độc lập các call site và các đường lỗi

Theo yêu cầu Architect: IN-FLIGHT và FINAL được phân tích, đặc tả, kiểm thử và nghiệm thu riêng. Kết quả của vị trí này không dùng để kết luận cho vị trí kia.

### 2.1 Site IN-FLIGHT — L150 (lỗi trước Stop/Receive) — G-03 CONFIRMED / OPEN

| Thuộc tính | Giá trị |
|---|---|
| Thời điểm | Mỗi tick khi `Job` còn và `Progress` khác `$null`, **trước** kiểm tra `Async.IsCompleted` |
| Bảo vệ hiện có | Không có. Nằm ngoài `try` ở L153 |
| Khi ném (runtime-confirmed G-03) | Ngoại lệ thoát tick. `Stop()` không chạy, `Job` còn giữ, `Receive-DeployWork` không được gọi, Pipeline/Runspace không dispose, timer chết với `IsEnabled=True`, `Closing` bị hủy, các nút còn khóa, UI vẫn hiện "Đang chuẩn bị…" |
| Bằng chứng | 15/15 ca fault G-03 (ThrowPersistent, DotNetPersistent, ThrowTransient, DataFault, ThrowBare × 3). Một lỗi thoáng qua là đủ để khóa |
| Mức độ | **Cao**: khóa vòng đời, rò rỉ tài nguyên worker, người dùng không thấy kết quả của một thao tác **có thay đổi hệ thống** (gỡ máy in) |
| Nguồn ngoại lệ tự nhiên | UNVERIFIED. Ứng viên: `Progress` sai kiểu (DataFault chứng minh hàm production tự ném), `FindName` trả `$null`, lỗi layout/text của WPF |

### 2.2 Site FINAL — L157 (lỗi sau Receive) — UNVERIFIED (chỉ phân tích source, **không** runtime-confirmed)

| Thuộc tính | Giá trị |
|---|---|
| Thời điểm | Đúng một lần, sau khi `Receive-DeployWork` đã trả về **thành công** và sau `Set-DeployDefaultsView` (L155) |
| Trạng thái lúc ném | Timer đã `Stop()`, `Job=$null`, Receive=1. Vì Receive trả về bình thường nên `finally` L300 đã chạy xong mà không ném. Vòng đời **không** bị khóa |
| Khi ném (dự đoán từ source) | Nhảy sang `catch` (L176). Bỏ qua: `CleanupBar=100` (L158); thông báo kết quả worker ở `CleanupStatus` (L159); đường dẫn nhật ký (L162); `Status` với `r.Message/r.Kind` (L175). Thay vào đó `Status` và `CleanupStatus` hiện **thông điệp của lỗi vẽ tiến độ** với kind `Error`. `finally` (L180) vẫn mở lại nút |
| Hậu quả | **Báo sai kết quả.** Worker gỡ máy in có thể đã `Success` nhưng UI báo `Error`; người dùng mất đường dẫn log |
| Mức độ | **Trung bình**: sai tính toàn vẹn của báo cáo kết quả. Không rò rỉ tài nguyên, không khóa vòng đời |
| Bằng chứng runtime | 0/18 ca G-03 tiêm lỗi tại đây. **UNVERIFIED** |

### 2.3 Rủi ro thứ cấp trong cùng tick

| ID | Vị trí | Rủi ro trên baseline (từ source) | RV04 |
|---|---|---|---|
| S-1 | `catch` L177–178 | `Set-DeployNotice`/`FindName` trong catch ném: ngoại lệ thoát tick (sau `Stop`, nên gây Dispatcher unhandled nhưng không khóa) | Best-effort từng lệnh (RQ-08) |
| S-2 | `finally` L180 | Một `FindName(...)` trả `$null`: các nút **sau** nó không được mở lại (`Close` đứng cuối) và ngoại lệ thoát tick | Mở lại từng control, `Close` trước (RQ-09) |
| S-3 | L155 `Set-DeployDefaultsView` | Ném thì rơi vào catch như L157, báo sai kết quả | **Ngoài RV04**, candidate O-1 (D-6) |
| S-4 | L148 truy cập state, L151 `Async.IsCompleted` | Ném ngoài try: timer chết như G-03 | Outer guard, trước detach (RQ-14) |
| S-5 | L152 `$sender.Stop()` | Ném **trước** `$state.Job=$null`: Job còn giữ, Receive=0, thoát tick, timer chết (mẫu G-03) | Detach trước, Stop trong try riêng (RQ-05, RQ-16) |

### 2.4 Các trường hợp Receive / cleanup (R1)

Bảng dưới mô tả hành vi **sau sửa** theo spec này. Cột "Baseline" ghi khác biệt so với hiện trạng (từ source). "Owner dispose" luôn là `finally` của `Receive-DeployWork` (L300); không có owner thứ hai.

| Ca | Mô tả | `Job` | Số lần Receive | Owner dispose / kết quả dispose | Timer | Control | Kết quả hiển thị | Baseline |
|---|---|---|---|---|---|---|---|---|
| **RC-A** | Receive thành công, cleanup hoàn tất | `$null` (detach trước Receive) | 1 | L300: Pipeline + Runspace dispose | Đã dừng | Mở lại cả 4 | `Status`/`CleanupStatus` = `r.Message`/`r.Kind`; log path; `CleanupBar=100` | Giống (khi không có lỗi tiến độ) |
| **RC-B** | Receive ném **trước** EndInvoke (L293: `Async.IsCompleted` = false) | `$null` | 1 (lời gọi ném ngay) | **Không** dispose: L293 nằm trước `try`. Tick **không** tự dispose, không gọi Receive lại. Ghi `ReceiveOutcome = PreEndInvokeFailure` và giữ tham chiếu ở `$state.Orphan` để chẩn đoán | Đã dừng | Mở lại cả 4 | `Status` = `Error` với thông điệp gốc. **Không** được nói đã dọn dẹp | Giống về hiển thị; baseline không ghi nhận rò rỉ |
| **RC-C** | EndInvoke ném (lỗi terminating của worker) hoặc nhánh `HadErrors` ném (L298) | `$null` | 1 | L300 chạy: Pipeline + Runspace dispose (nếu Dispose không ném). Ngoại lệ gốc truyền ra tick | Đã dừng | Mở lại cả 4 | `Status` = `Error` với thông điệp worker; `CleanupStatus` = `Error` nếu có `Progress`; `Progress=$null`; `ReceiveOutcome = Failed`. Tick **không** tự khẳng định đã dọn dẹp; bằng chứng dispose chỉ đến từ quan sát của harness (A03/A04) | Giống |
| **RC-D** | Dispose ném trong `finally` L300 | `$null` | 1 | `Pipeline.Dispose()` ném → `Space.Dispose()` **không chạy** (rủi ro đã ghi ở handoff, ngoài phạm vi). Ngoại lệ Dispose **thay** ngoại lệ gốc nếu EndInvoke cũng ném. Tick không dispose bù | Đã dừng | Mở lại cả 4 | `Status` = `Error` với thông điệp Dispose; `ReceiveOutcome = Failed`. Không khẳng định đã dọn dẹp. Runspace còn mở là **residual risk đã biết**, không phải tiêu chí pass/fail của RV04 | Giống về hiển thị |
| **RC-E** | `Stop()` ném | `$null` (detach **trước** Stop) | 1 | L300 như RC-A/C/D | **Có thể còn enabled.** Tick kế tiếp thấy `Job=$null` → thử `Stop()` lại (RQ-16). Nếu Stop ném vĩnh viễn: tick no-op mỗi 200 ms cho tới `Closed`, mỗi lần ghi fault (giới hạn 20 mục) | Mở lại cả 4 | Như RC-A/C theo kết quả Receive; thêm `TickFaults` mục `Stop` | Baseline: S-5, khóa vòng đời |
| **RC-F** | Reporter hoặc UI notification ném (`Set-DeployNotice` cho `Status`/`CleanupStatus`, thông báo tiến độ, ghi fault) | Không đổi so với ca nền | Không đổi (≤ 1) | Không đổi | Không đổi | Mở lại cả 4 (bước mở lại độc lập với notice) | Notice bị lỗi **có thể không cập nhật**; UI có thể còn hiện text cũ (ví dụ "Đang đọc / áp dụng…"). Bản ghi trong bộ nhớ (`TickFaults`, `ProgressFault`, `ReceiveOutcome`) vẫn có. Không ném ra Dispatcher | Baseline: S-1, thoát tick |

Khả năng xảy ra RC-B: tick chỉ gọi Receive sau khi chính nó thấy `$job.Async.IsCompleted = True` trên cùng `$job`, và `IAsyncResult.IsCompleted` không đổi từ true về false. Vì vậy RC-B **không thể xảy ra** với Async thật; chỉ tái hiện được bằng proxy trong harness (RC-02). Spec vẫn đặc tả RC-B để bảo đảm không tuyên bố cleanup sai.

Quy tắc chung rút từ bảng:

1. `Job` về `$null` **trước** mọi bước có thể ném sau commit point (§3), nên Receive không bao giờ chạy lần hai.
2. Tick không bao giờ gọi `Dispose` và không bao giờ gọi Receive từ outer catch.
3. Trạng thái "đã dọn dẹp" chỉ được kết luận từ quan sát của harness (Pipeline disposed, Runspace `Closed`), không từ việc Receive đã được gọi.

## 3. Outer guard và commit point (R2)

Tick được chia thành các pha theo thứ tự. Biến cục bộ `$phase` ghi pha hiện tại; mọi fault ghi kèm pha.

| Pha | Việc | Ngoại lệ ở pha này | Hệ quả |
|---|---|---|---|
| `Read` | Đọc `$sender.Tag`, `$state`, `$job` | Outer catch ghi `TickFaults` (Where=`Tick`, Phase=`Read`) | Tick trả về bình thường → timer còn enabled → **tick sau thử lại**. `Job` giữ nguyên |
| `Stale` | `Job=$null`: thử `Stop()` (RQ-16) rồi return | Bắt cục bộ, ghi `Stop` | Không Receive. Tick sau thử Stop lại |
| `InFlight` | Vẽ tiến độ (bọc riêng, RQ-02) | Bắt cục bộ, ghi `ProgressFault` Site=`InFlight` | Tiếp tục pha kế trong cùng tick |
| `Poll` | `$job.Async.IsCompleted` | Outer catch, Phase=`Poll` | **Trước detach**: timer tiếp tục polling, tick sau thử lại. `Job` giữ nguyên |
| — | chưa xong → return | — | Timer tiếp tục polling |
| **`Detach`** (commit point) | `$state.Job=$null` | (gán hashtable; thực tế không ném) | Từ đây **cấm** Receive lần hai |
| `Stop` | `$sender.Stop()` trong try riêng | Bắt cục bộ, ghi `Stop` | Tiếp tục Receive (RC-E) |
| `Complete` → Receive | `Receive-DeployWork $job` đúng một lần, trong try của bước hoàn tất | Catch của bước hoàn tất: RC-B/C/D | `ReceiveOutcome = Failed` hoặc `PreEndInvokeFailure` |
| `Complete` → Post | L155, FINAL (bọc riêng), notices, Pending/Inspect | FINAL bắt cục bộ (RQ-07); lỗi khác vào catch của bước hoàn tất | `ReceiveOutcome = Succeeded` đã ghi trước pha này và không đổi |
| `Complete` → Restore | Mở lại control (finally) | Mỗi control bắt riêng | Luôn chạy |

Outer catch:

- Ghi `TickFaults` với `Phase` = pha hiện tại.
- **Không bao giờ gọi Receive, không dispose.**
- Nếu pha là `Detach` hoặc `Stop` (đã detach nhưng chưa vào bước hoàn tất, Receive chưa được gọi): ghi `ReceiveOutcome = NotStarted`, đặt `$state.Orphan = $job`, gọi `Enable-DeployDefaultsControls`, hiện `Error` best-effort. Không khẳng định đã dọn dẹp. Trường hợp này chỉ xảy ra do lỗi lập trình; harness tái hiện bằng cách thay thế hàm trong bộ nhớ (SC-07).
- Nếu pha là `Complete`: bước hoàn tất đã tự xử lý lỗi và restore trong catch/finally. Outer catch chỉ ghi fault.
- Nếu pha trước `Detach`: không làm gì thêm. Tick trả về bình thường, timer tự lên lịch lại.

## 4. Yêu cầu (normative)

Từ "PHẢI" là bắt buộc. Truy vết RQ → test → acceptance ở [RV04-ACCEPTANCE §5](RV04-ACCEPTANCE.md#5-truy-vết-rq--test--acceptance).

| ID | Yêu cầu | Site / pha |
|---|---|---|
| **RQ-01** | Không ngoại lệ nào được thoát khỏi tick handler của `New-DeployDefaultsWindow`, kể cả từ catch/finally và từ chính bộ ghi lỗi. `Dispatcher.UnhandledException` không nhận lỗi từ tick này | Tất cả |
| **RQ-02** | Lỗi vẽ tiến độ ở site IN-FLIGHT PHẢI được bắt cục bộ quanh đúng lời gọi `Update-DeployCleanupProgressView`; tick PHẢI tiếp tục tới pha `Poll` **trong cùng tick** | IN-FLIGHT |
| **RQ-03** | Lỗi vẽ tiến độ PHẢI được ghi nhận, không nuốt im lặng. (a) `ProgressFault = @{Site; Count; First; Last}`, `First` là `GetBaseException().Message` lần đầu. (b) Hiển thị **một lần** cho mỗi job, kind `Attention`, trong `CleanupStatus`; các lần sau chỉ tăng `Count`. (c) Ghi nhận là best-effort: hiển thị thất bại thì vẫn giữ bản ghi, không ném | IN-FLIGHT, FINAL |
| **RQ-04** | Sau lỗi IN-FLIGHT, các tick sau PHẢI tiếp tục thử vẽ tiến độ; chỉ giới hạn **thông báo** (D-1) | IN-FLIGHT |
| **RQ-05** | Hoàn tất đúng một lần theo thứ tự `Detach` → `Stop` → `Receive` (§3). Receive ≤ 1 lần cho mỗi job; tick sau detach không bao giờ Receive | Hoàn tất |
| **RQ-06** | Quyền sở hữu cleanup giữ nguyên: chỉ `finally` của `Receive-DeployWork` dispose. Tick và outer catch không dispose, không gọi lại EndInvoke, không thêm owner thứ hai | Hoàn tất |
| **RQ-07** | Lỗi ở site FINAL PHẢI được bắt cục bộ và **không** được thay `r.Message`/`r.Kind`, bỏ qua `CleanupBar=100`, bỏ qua thông báo kết quả ở `CleanupStatus`/`Status`, bỏ qua log path hay bỏ qua `Pending`/`Inspect`. Ghi theo RQ-03 với `Site='Final'` và nối ghi chú phụ (D-2) | FINAL |
| **RQ-08** | Receive lỗi (RC-B/C/D): `Status`=`Error` với thông điệp gốc; `CleanupStatus`=`Error` nếu có `Progress`; `Progress=$null`. Mỗi lệnh UI trong nhánh này là best-effort riêng (S-1, RC-F) | Receive |
| **RQ-09** | Sau hoàn tất (thành công, lỗi hoặc `NotStarted`), `Close`, `Refresh`, `DefaultsSettings`, `Choices` PHẢI được mở lại **từng control độc lập**, `Close` trước. Một control lỗi/thiếu không chặn control khác | Restore |
| **RQ-10** | Timer không chạy vô hạn. Sau hoàn tất `IsEnabled=False` và không còn tick nào. Ngoại lệ duy nhất: RC-E với Stop ném vĩnh viễn, khi đó tick no-op có bản ghi và dừng khi `Closed`. Trước hoàn tất timer tiếp tục tick, không bị chết do ngoại lệ | Tất cả |
| **RQ-11** | Không khóa vô thời hạn. Trong chính tick đầu tiên thấy `Async.IsCompleted=True`, `Job` về `$null`, nên `Closing` không bị hủy và nút `Đóng` hoạt động. Đóng cửa sổ khi worker **đang chạy** giữ hành vi hiện tại (G-04, ngoài phạm vi) | Tất cả |
| **RQ-12** | Không đổi nghiệp vụ: message, kind, Snapshot, Pending, Inspect, log path ở đường không lỗi **giống hệt** baseline | Tất cả |
| **RQ-13** | Không che lỗi: không `-ErrorAction SilentlyContinue`, `catch {}` rỗng hay `$null=` để bỏ ngoại lệ. Mọi catch mới PHẢI ghi `ProgressFault` hoặc `TickFaults` | Tất cả |
| **RQ-14** | Outer guard theo §3. Ghi `TickFaults` (`Where`, `Phase`, `Message`, `Time`; tối đa 20 mục, mục 21+ chỉ tăng bộ đếm `TickFaultOverflow`); hiện `Error` best-effort **một lần** mỗi job. Trước detach: không động tới `Job`, tick sau thử lại. Sau detach: không Receive, không dispose; nếu Receive chưa bắt đầu thì làm theo nhánh `NotStarted` | Tất cả |
| **RQ-15** | Ghi kết quả Receive: `ReceiveOutcome ∈ {Succeeded, Failed, PreEndInvokeFailure, NotStarted}` và `ReceiveCount`. Không trường nào và không thông báo nào được khẳng định Pipeline/Runspace đã dispose. Thông điệp UI ở RC-B/C/D không được chứa nội dung "đã dọn dẹp" | Receive |
| **RQ-16** | Tick chạy khi `Job=$null` (tick thừa) PHẢI thử `Stop()` trong try riêng rồi return; lỗi ghi `TickFaults` Where=`Stop`. Không có race với `Start-DeployDefaultsTask` vì cả hai chạy trên UI thread và Job được gán trước `Timer.Start()` (L95 < L112) | Stale |

## 5. Ràng buộc phạm vi

| Được phép (chỉ khi có chỉ thị triển khai riêng) | Không được phép |
|---|---|
| `App/Defaults.UI.ps1`: tick scriptblock trong `New-DeployDefaultsWindow` (L146–181); tối đa 4 hàm trợ giúp private trong cùng tệp (`Register-DeployDefaultsProgressFault`, `Add-DeployDefaultsTickFault`, `Enable-DeployDefaultsControls`, `Complete-DeployDefaultsTask`) | `App/Wpf.Runtime.ps1` (`New-DeployTimer`, `Start-DeployWork`, `Receive-DeployWork`, `Set-DeployNotice`) |
| `Start-DeployDefaultsTask`: chỉ khởi tạo `ProgressFault`, `TickFaults`, `TickFaultOverflow`, `ReceiveOutcome`, `ReceiveCount`, `Orphan` khi bắt đầu job | `App/Defaults.Core.ps1`, worker literal (L95–111), Update Engine, Worker Runspace, bảo mật, logic nghiệp vụ |
| Harness RV04 mới dưới `_architect/LAN-01-RV04-G03/` | `Update-DeployCleanupProgressView` (L56–66), L87, `Closing`/`Closed`, XAML, `version.txt` (D-5), logger dùng chung (D-3) |
| Test CI: **chưa** được phép (D-4 OPEN) | Timer khác; G-04; G-09; L155 (O-1); rủi ro Dispose Pipeline |

Chuẩn tệp: UTF-8 có BOM, LF. Sau khi đổi `App/`: chạy `Build-UpdateIndex.ps1`, kiểm `-Check`.

## 6. Thiết kế tham chiếu (non-normative)

Phác thảo để Architect review hình dạng giải pháp. **Không** phải code đã triển khai.

```powershell
$timer=New-DeployTimer 200 {
    param($sender,$event)
    $view=$null;$phase='Read';$job=$null
    try{
        $view=$sender.Tag;$state=$view.Tag;$job=$state.Job
        if(-not $job){$phase='Stale';try{$sender.Stop()}catch{Add-DeployDefaultsTickFault $view 'Stop' $phase $_};return}
        $phase='InFlight'
        if($state.Progress){try{Update-DeployCleanupProgressView $view}catch{Register-DeployDefaultsProgressFault $view 'InFlight' $_}}
        $phase='Poll'
        if(-not $job.Async.IsCompleted){return}
        $phase='Detach';$state.Job=$null                        # commit point: no second Receive after this line
        $phase='Stop';try{$sender.Stop()}catch{Add-DeployDefaultsTickFault $view 'Stop' $phase $_}
        $phase='Complete';Complete-DeployDefaultsTask $view $job # Receive exactly once; FINAL isolated; restore in finally
    }catch{
        Add-DeployDefaultsTickFault $view 'Tick' $phase $_      # never throws, never Receives, never disposes
        if($phase -in 'Detach','Stop' -and $view){             # detached but Receive not started
            $view.Tag.ReceiveOutcome='NotStarted';$view.Tag.Orphan=$job
            Enable-DeployDefaultsControls $view
        }
    }
}
```

`Complete-DeployDefaultsTask`:

```text
try {
    preEnd = -not $job.Async.IsCompleted                         (đọc lại; true chỉ khi proxy RC-02)
    ReceiveCount++ ; $r = @(Receive-DeployWork $job)[-1] ; ReceiveOutcome='Succeeded'
    Set-DeployDefaultsView ...                                   (L155, không đổi)
    if Progress { try{FINAL}catch{Register 'Final'} ; CleanupBar=100 (best-effort) ; CleanupStatus = r.Message (+ ghi chú phụ) / r.Kind ; Progress=$null }
    log path ; Pending/Inspect ; Status = r.Message / r.Kind     (không đổi)
} catch {
    if ReceiveOutcome -ne 'Succeeded': ReceiveOutcome = (preEnd ? 'PreEndInvokeFailure' : 'Failed') ; if preEnd: Orphan=$job
    Status = Error <message> (best-effort) ; if Progress: CleanupStatus = Error (best-effort) ; Progress=$null
} finally { Enable-DeployDefaultsControls $view }
```

Nhận diện `PreEndInvokeFailure` không dựa vào nội dung chuỗi thông báo. Bước hoàn tất đọc lại `Async.IsCompleted` trước khi gọi Receive; nếu false thì Receive sẽ ném ở L293, lệnh duy nhất của Receive nằm trước `try`. Cách này không sửa `Wpf.Runtime.ps1`.

`Register-DeployDefaultsProgressFault`, `Add-DeployDefaultsTickFault` và `Enable-DeployDefaultsControls` không bao giờ ném. `Enable-DeployDefaultsControls` duyệt `'Close','Refresh','DefaultsSettings','Choices'`, mỗi control trong try riêng; lỗi ghi `TickFaults` Where=`Enable:<name>`.

## 7. Ghi lỗi best-effort: định nghĩa

1. Có bản ghi trong bộ nhớ (`ProgressFault`, `TickFaults`, `ReceiveOutcome`) để test và chẩn đoán đọc lại được.
2. Có cố gắng hiển thị cho người dùng.
3. Nếu (2) thất bại, không ném tiếp và không chặn bước cleanup/restore kế tiếp.

Không ghi vào logger dùng chung (D-3).

## 8. Định vị call site cho test

- `IN-FLIGHT` = lời gọi `Update-DeployCleanupProgressView` thứ nhất (`CommandAst`) trong scriptblock truyền cho `New-DeployTimer` của `New-DeployDefaultsWindow`, tính cả các hàm trợ giúp mà tick gọi.
- `FINAL` = lời gọi thứ hai (sau sửa: nằm trong `Complete-DeployDefaultsTask`).
- Trên baseline hai lời gọi là dòng 150 và 157. Test fail-closed nếu tổng số lời gọi khác 2.
- Evidence ghi ánh xạ dòng baseline sang dòng mới kèm blob SHA của cả hai phiên bản.

## 9. Quyết định (cập nhật theo Architect review Rev 01)

Các lựa chọn dưới đây là **định hướng review**, không phải quyền triển khai production.

| ID | Câu hỏi | Quyết định | Trạng thái |
|---|---|---|---|
| D-1 | Sau lỗi IN-FLIGHT: tiếp tục vẽ hay latch? | Tiếp tục thử vẽ tiến độ, chỉ giới hạn thông báo (RQ-04, RQ-03b) | **Tiếp nhận** (Architect Rev 01) |
| D-2 | Ghi chú lỗi FINAL ở đâu? | Ghi chú phụ; bảo toàn `Message`/`Kind`/log path (RQ-07) | **Tiếp nhận** |
| D-3 | Ghi lỗi vào logger dùng chung? | Không ghi logger dùng chung (§7) | **Tiếp nhận** |
| D-4 | Thêm test tick vào CI? | Chờ review khả năng chạy WPF Dispatcher thực tế trên runner CI. Không lập kế hoạch test CI cho tới khi có quyết định | **OPEN** |
| D-5 | Bump version trong implementation PR? | Không bump khi chưa có Founder approval | **Tiếp nhận**; bump chỉ sau phê duyệt riêng |
| D-6 | L155 có vào RV04? | Không; ghi O-1 riêng, trạng thái candidate / out-of-scope | **Tiếp nhận** |
