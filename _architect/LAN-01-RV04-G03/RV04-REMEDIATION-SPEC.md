# RV04 — Remediation specification cho G-03 (L150) và L157

**Trạng thái: DRAFT, chờ Architect review. G-03 vẫn OPEN. Chưa sửa production code.**

| Mục | Giá trị |
|---|---|
| Workstream / batch | LAN-01 / RV04 (remediation G-03) |
| Directive | ARCHITECT DIRECTIVE — NEXT ACTION, Giai đoạn B (Founder chuyển vào phiên, 02/12/2026) |
| Soạn | Claude Code (Lead Developer) |
| Baseline | main `1b50a026707c017a3aaadfe8709ba1008d1f9144`. `App/Defaults.UI.ps1` blob `32ecd7c50dc8e5f237f5c213bdfb55a84c47aa15`, SHA-256 `77f8de3917adc17c9176d9a98842428a6c6899462705213c1b82a2495194a113`. `App/Wpf.Runtime.ps1` SHA-256 `c1f6dcd7bf267acee4809d9c56e143d6f7a3e423beb8794c49d8594dfead8411`. Cả hai trùng baseline G-03 `6e4e0f4` (`git diff 6e4e0f4 HEAD -- App/` rỗng) |
| Nguồn ràng buộc | Handoff main, mục "Remediation design và Founder approval" (Step 5). [README G-03](../LAN-01-RV03-G03/README.md) §1, §10, §11. [Recurrence-Check G-03](../LAN-01-RV03-G03/Recurrence-Check.md) mục "Coverage theo call site" |
| Test / nghiệm thu / kế hoạch | [RV04-TEST-MATRIX](RV04-TEST-MATRIX.md) · [RV04-ACCEPTANCE](RV04-ACCEPTANCE.md) · [RV04-IMPLEMENTATION-PLAN](RV04-IMPLEMENTATION-PLAN.md) · [RV04-RECURRENCE](RV04-RECURRENCE.md) |

Mọi số dòng dưới đây theo blob `32ecd7c` (`App/Defaults.UI.ps1`). Implementation sẽ làm dịch số dòng; test phải định vị call site theo danh tính (§7), không theo số dòng.

## 1. Hiện trạng: tick handler của `New-DeployDefaultsWindow`

```text
146  $timer=New-DeployTimer 200 {
147      param($sender,$event)
148      $view=$sender.Tag;$state=$view.Tag;$job=$state.Job
149      if(-not $job){return}
150      if($state.Progress){Update-DeployCleanupProgressView $view}        <-- site IN-FLIGHT (G-03)
151      if(-not $job.Async.IsCompleted){return}
152      $sender.Stop();$state.Job=$null
153      try{
154          $r=@(Receive-DeployWork $job)[-1]                                <-- Receive + Dispose (finally ở Wpf.Runtime.ps1:300)
155          Set-DeployDefaultsView $view $r.Snapshot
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

Các điểm liên quan:

- `Closing` (L194) hủy đóng cửa sổ khi `Tag.Job` khác `$null`.
- `Closed` (L195) gọi `Timer.Stop()`.
- `Start-DeployDefaultsTask` khóa `Choices`, `Refresh`, `DefaultsSettings`, `Close` (L90–91) và chỉ `Start()` timer sau khi tạo worker (L112).
- `Progress` chỉ được tạo cho action `Cleanup` (L84).

### 1.1 Cơ chế khiến timer "chết im lặng"

Quan sát đã có từ G-03 (H5 REFUTED, 15/15 ca fault): sau khi một ngoại lệ thoát khỏi tick, timer không tick nữa dù `IsEnabled=True`, và `Stop(); Start()` làm nó chạy lại. Lead suy luận cơ chế từ mã nguồn tham chiếu .NET Framework của `DispatcherTimer`: timer chỉ tự lên lịch lại sau khi delegate `Tick` trả về bình thường. Ngoại lệ thoát ra thì bước lên lịch lại bị bỏ qua, trong khi `_isEnabled` vẫn `true`. Cơ chế này là **suy luận (UNVERIFIED)**, nhưng khớp mọi quan sát runtime đã có.

Hệ quả thiết kế: **không được để bất kỳ ngoại lệ nào thoát khỏi tick.** Ngoại lệ thoát ra không chỉ hiện hộp thoại lỗi mà còn làm mất cơ chế polling của chính job đó.

## 2. Phân tích độc lập hai call site

Theo yêu cầu Architect: hai vị trí được phân tích, đặc tả và kiểm thử riêng. Kết quả của vị trí này không dùng để kết luận cho vị trí kia.

### 2.1 Site IN-FLIGHT — L150 (lỗi trước Stop/Receive) — G-03 CONFIRMED / OPEN

| Thuộc tính | Giá trị |
|---|---|
| Thời điểm | Mỗi tick khi `Job` còn và `Progress` khác `$null`, **trước** kiểm tra `Async.IsCompleted` |
| Bảo vệ hiện có | Không có. Nằm ngoài `try` ở L153 |
| Khi ném | Ngoại lệ thoát tick: `Stop()` không chạy, `Job` còn giữ, `Receive-DeployWork` không được gọi, Pipeline/Runspace không dispose, timer chết với `IsEnabled=True`, `Closing` bị hủy, các nút còn khóa, UI vẫn hiện "Đang chuẩn bị…" |
| Bằng chứng | 15/15 ca fault G-03 (ThrowPersistent, DotNetPersistent, ThrowTransient, DataFault, ThrowBare × 3). Một lỗi thoáng qua là đủ để khóa |
| Mức độ | **Cao**: khóa vòng đời. Cửa sổ không đóng được, tài nguyên worker rò rỉ, người dùng không thấy kết quả của một thao tác **có thay đổi hệ thống** (gỡ máy in) |
| Nguồn ngoại lệ tự nhiên | UNVERIFIED. Ứng viên: dữ liệu `Progress` sai kiểu (DataFault chứng minh hàm production tự ném), `FindName` trả `$null`, lỗi layout/text của WPF |

### 2.2 Site FINAL — L157 (lỗi sau Receive) — UNVERIFIED (chỉ phân tích source)

| Thuộc tính | Giá trị |
|---|---|
| Thời điểm | Đúng một lần, sau khi `Receive-DeployWork` đã trả về (EndInvoke xong, Pipeline/Runspace đã dispose trong `finally` của Receive) và sau `Set-DeployDefaultsView` (L155) |
| Trạng thái lúc ném | Timer đã `Stop()`, `Job=$null`. Tài nguyên đã giải phóng. Vòng đời **không** bị khóa |
| Khi ném | Nhảy sang `catch` (L176). Bỏ qua: `CleanupBar=100` (L158); thông báo kết quả worker ở `CleanupStatus` (L159); đường dẫn nhật ký (L162); thông báo `Status` với `r.Message/r.Kind` (L175). Thay vào đó `Status` và `CleanupStatus` hiện **thông điệp của lỗi vẽ tiến độ** với kind `Error`. `finally` (L180) vẫn mở lại nút |
| Hậu quả | **Báo sai kết quả.** Worker gỡ máy in có thể đã `Success` nhưng UI báo `Error`, kèm thông điệp không liên quan tới thao tác. Người dùng mất đường dẫn log. Snapshot đã vẽ ở L155 nên danh sách đã làm mới, nhưng kết luận hiển thị sai |
| Mức độ | **Trung bình**: tính toàn vẹn của báo cáo kết quả sau một thao tác có thay đổi hệ thống. Không rò rỉ tài nguyên, không khóa vòng đời |
| Bằng chứng runtime | 0/18 ca G-03 tiêm lỗi tại đây. **UNVERIFIED** |

### 2.3 Rủi ro thứ cấp trong cùng tick (không phải G-03, nhưng ảnh hưởng tiêu chí "không khóa")

| ID | Vị trí | Rủi ro | Liên quan |
|---|---|---|---|
| S-1 | `catch` L177–178 | `Set-DeployNotice`/`FindName` trong catch ném: ngoại lệ thoát tick (đã `Stop`, nên chỉ gây hộp thoại Dispatcher) | Phải best-effort |
| S-2 | `finally` L180 | Một `FindName(...)` trả `$null` làm `.IsEnabled` ném: các nút **sau** nó không được mở lại (`Close` đứng cuối danh sách) và ngoại lệ thoát tick. Cửa sổ còn đóng được bằng nút X vì `Job=$null`, nhưng nút `Đóng` bị khóa | Phải mở lại từng nút độc lập, `Close` trước |
| S-3 | L155 `Set-DeployDefaultsView` | Ném thì rơi vào catch như L157 và báo sai kết quả | **Ngoài phạm vi RV04** (không phải call site tiến độ). Ghi lại là quan sát O-1 cho Architect |
| S-4 | L148 `$sender.Tag.Tag` | Truy cập state ném (rất khó xảy ra) | Được outer guard phủ |

## 3. Yêu cầu (normative)

Từ "PHẢI" là bắt buộc. Mỗi yêu cầu được truy vết tới test trong [RV04-TEST-MATRIX](RV04-TEST-MATRIX.md).

| ID | Yêu cầu | Site |
|---|---|---|
| **RQ-01** | Không ngoại lệ nào được thoát khỏi tick handler của `New-DeployDefaultsWindow`, kể cả từ catch/finally và từ chính bộ ghi lỗi. `Dispatcher.UnhandledException` không được nhận lỗi từ tick này | Tất cả |
| **RQ-02** | Lỗi vẽ tiến độ ở site IN-FLIGHT PHẢI được bắt cục bộ quanh đúng lời gọi `Update-DeployCleanupProgressView`. Tick PHẢI tiếp tục tới kiểm tra `Async.IsCompleted` **trong cùng tick** | IN-FLIGHT |
| **RQ-03** | Lỗi vẽ tiến độ PHẢI được ghi nhận, không nuốt im lặng. (a) Ghi vào state: `ProgressFault = @{Site; Count; First; Last}` với `First` là thông điệp gốc (`GetBaseException().Message`) của lần đầu. (b) Hiển thị cho người dùng **một lần** cho mỗi job, dạng `Attention` trong `CleanupStatus`; các lần sau chỉ tăng `Count`. (c) Bản thân thao tác ghi nhận là best-effort: nếu hiển thị thất bại thì vẫn giữ bản ghi trong state, không ném | Cả hai |
| **RQ-04** | Sau một lỗi IN-FLIGHT, các tick sau PHẢI tiếp tục thử vẽ tiến độ (để lỗi thoáng qua tự hồi phục). Chỉ chặn lặp **thông báo**, không chặn lặp **vẽ** (xem quyết định D-1) | IN-FLIGHT |
| **RQ-05** | Hoàn tất đúng một lần. Khi `Async.IsCompleted`: (1) lấy `$job` cục bộ; (2) đặt `$state.Job=$null` **trước**; (3) `Stop()` timer trong `try` riêng; (4) gọi `Receive-DeployWork $job` đúng một lần. Các tick sau thấy `Job=$null` và return ngay. Receive tối đa 1 lần cho mỗi job | Hoàn tất |
| **RQ-06** | Giữ nguyên quyền sở hữu cleanup. Pipeline/Runspace chỉ được dispose bởi `finally` của `Receive-DeployWork` (`Wpf.Runtime.ps1:300`). Tick không tự dispose, không gọi lại EndInvoke, không bỏ `Job` trước khi giao cho Receive | Hoàn tất |
| **RQ-07** | Lỗi vẽ tiến độ ở site FINAL PHẢI được bắt cục bộ và **không** được: thay `r.Message`/`r.Kind`; bỏ qua `CleanupBar=100`; bỏ qua thông báo kết quả ở `CleanupStatus` và `Status`; bỏ qua đường dẫn log; bỏ qua xử lý `Pending`/`Inspect`. Lỗi được ghi theo RQ-03 với `Site='Final'` và nối thành ghi chú phụ, không làm đổi kind | FINAL |
| **RQ-08** | Lỗi của `Receive-DeployWork` (worker lỗi, EndInvoke ném, `HadErrors`) giữ hành vi hiện tại: `Status`=`Error` với thông điệp gốc; `CleanupStatus`=`Error` nếu có `Progress`; `Progress=$null`. Mỗi lệnh UI trong nhánh này là best-effort riêng (S-1) | Hoàn tất |
| **RQ-09** | Khôi phục UI được bảo đảm. Sau khi hoàn tất (thành công hay lỗi), `Close`, `Refresh`, `DefaultsSettings`, `Choices` PHẢI được mở lại **từng control độc lập**, `Close` trước tiên. Một control lỗi/thiếu không chặn các control khác (S-2) | Hoàn tất |
| **RQ-10** | Timer không chạy vô hạn. Sau hoàn tất: `IsEnabled=False` và không còn tick nào trong cửa sổ quan sát. Trước hoàn tất: timer tiếp tục tick (không bị chết do ngoại lệ) | Tất cả |
| **RQ-11** | Cửa sổ không bị khóa vô thời hạn. Khi worker đã xong, sau tối đa **một tick** kể từ `Async.IsCompleted=True`, `Job` về `$null` nên `Closing` không bị hủy, và nút `Đóng` hoạt động. Đóng cửa sổ khi worker **đang chạy** giữ hành vi hiện tại (bị hủy), thuộc G-04, ngoài phạm vi | Tất cả |
| **RQ-12** | Không đổi nghiệp vụ. Thông điệp, kind, Snapshot, Pending, Inspect, log path ở đường không lỗi phải **giống hệt** baseline. Control G-03 vẫn PASS | Tất cả |
| **RQ-13** | Không che lỗi. Không dùng `-ErrorAction SilentlyContinue`, `catch {}` rỗng hay `$null=` để bỏ ngoại lệ. Mọi catch mới PHẢI ghi nhận theo RQ-03, hoặc ghi `TickFault` (RQ-14) | Tất cả |
| **RQ-14** | Outer guard. Ngoại lệ ngoài dự kiến trong tick (S-4, `Stop()`, catch/finally) PHẢI được ghi vào `$state.TickFaults` (danh sách trong bộ nhớ, giới hạn 20 mục) và hiện best-effort ở `Status` dạng `Error` một lần. Nếu ngoại lệ xảy ra **trước** bước (2) của RQ-05 thì timer tự lên lịch lại (vì tick trả về bình thường) và tick sau thử lại. Nếu xảy ra **sau** bước (2) thì `Job=$null` nên không có vòng lặp lỗi | Tất cả |

## 4. Ràng buộc phạm vi

| Được phép (khi có chỉ thị triển khai) | Không được phép |
|---|---|
| `App/Defaults.UI.ps1`: tick scriptblock trong `New-DeployDefaultsWindow` (L146–181). Thêm tối đa 2–3 hàm trợ giúp **private** trong cùng tệp (ví dụ `Register-DeployDefaultsProgressFault`, `Enable-DeployDefaultsControls`, `Complete-DeployDefaultsTask`) | `App/Wpf.Runtime.ps1` (`New-DeployTimer`, `Start-DeployWork`, `Receive-DeployWork`, `Set-DeployNotice`) |
| `Start-DeployDefaultsTask`: chỉ để khởi tạo `ProgressFault=$null` và `TickFaults` khi bắt đầu job | `App/Defaults.Core.ps1`, worker script literal (L95–111), Update Engine, Worker Runspace implementation, bảo mật, logic nghiệp vụ |
| Test: harness RV04 mới dưới `_architect/LAN-01-RV04-G03/`; bổ sung `App/Test-DefaultsWpf.ps1` nếu Architect chọn D-4 | `Update-DeployCleanupProgressView` (L56–66), L87, `Closing`/`Closed`, XAML |
| | Timer khác (`LanAccounts`, `LanConnect`, `LanShare`, `NetworkRun`, `PrinterConnect`, `TechMaster-Deploy.ps1`, …); G-04; G-09; L155 (O-1); rủi ro Dispose Pipeline ném làm Runspace không được dispose (đã ghi riêng ở handoff) |

Chuẩn tệp: UTF-8 có BOM, LF. Sau khi đổi `App/`: chạy `Build-UpdateIndex.ps1`, kiểm `-Check`. Version: xem D-5.

## 5. Thiết kế tham chiếu (non-normative)

Phác thảo dưới đây giúp Architect review hình dạng giải pháp. Đây **không** phải code đã triển khai. Tên hàm và chi tiết có thể đổi miễn đáp ứng §3.

```powershell
# Never throws: records first/last/count, shows once per job, keeps the record even if the UI write fails.
function Register-DeployDefaultsProgressFault($View,[ValidateSet('InFlight','Final')][string]$Site,$ErrorRecord) {
    try{
        $state=$View.Tag;$message=$ErrorRecord.Exception.GetBaseException().Message
        if(-not $state.ProgressFault){$state.ProgressFault=@{Site=$Site;Count=0;First=$message;Last=$message}}
        $fault=$state.ProgressFault;$fault.Count++;$fault.Last=$message
        if($fault.Count -eq 1){
            try{Set-DeployNotice ($View.FindName('CleanupStatus')) ('Không cập nhật được tiến độ: '+$message) 'Attention'}
            catch{Add-DeployDefaultsTickFault $View 'ProgressNotice' $_}
        }
    }catch{Add-DeployDefaultsTickFault $View 'ProgressFault' $_}
}
# Re-enables each control on its own, Close first, so one missing control cannot leave the window locked.
function Enable-DeployDefaultsControls($View) {
    foreach($name in 'Close','Refresh','DefaultsSettings','Choices'){
        try{$View.FindName($name).IsEnabled=$true}catch{Add-DeployDefaultsTickFault $View ('Enable:'+$name) $_}
    }
}

$timer=New-DeployTimer 200 {
    param($sender,$event)
    $view=$null
    try{
        $view=$sender.Tag;$state=$view.Tag;$job=$state.Job
        if(-not $job){return}
        if($state.Progress){                                   # site IN-FLIGHT (was L150)
            try{Update-DeployCleanupProgressView $view}catch{Register-DeployDefaultsProgressFault $view 'InFlight' $_}
        }
        if(-not $job.Async.IsCompleted){return}
        $state.Job=$null                                       # detach first: later ticks are no-ops (RQ-05)
        try{$sender.Stop()}catch{Add-DeployDefaultsTickFault $view 'Stop' $_}
        Complete-DeployDefaultsTask $view $job                 # Receive exactly once; L157 isolated; UI restored
    }catch{
        Add-DeployDefaultsTickFault $view 'Tick' $_            # outer guard (RQ-01, RQ-14); never throws
    }
}
```

`Complete-DeployDefaultsTask` giữ nguyên thân L153–180 với ba thay đổi. (1) L157 được bọc: `try{Update-DeployCleanupProgressView $view}catch{Register-DeployDefaultsProgressFault $view 'Final' $_}`. (2) `CleanupBar=100` và `Set-DeployNotice CleanupStatus` chạy sau đó với `r.Message`/`r.Kind` gốc, kèm ghi chú phụ nếu có `ProgressFault`. (3) Mỗi lệnh UI trong `catch` là best-effort riêng; `finally` gọi `Enable-DeployDefaultsControls`.

`Add-DeployDefaultsTickFault` thêm `@{Where;Message;Time}` vào `$state.TickFaults` (tối đa 20 mục). Lần đầu, nó thử hiện `Status` kiểu `Error` trong `try` riêng; nếu `$View` là `$null` thì chỉ return. Hàm này không bao giờ ném.

## 6. Ghi lỗi best-effort: định nghĩa

"Best-effort" trong spec này nghĩa là:

1. Có bản ghi trong bộ nhớ (`ProgressFault`/`TickFaults`) để test và chẩn đoán đọc lại được.
2. Có cố gắng hiển thị cho người dùng.
3. Nếu (2) thất bại, không ném tiếp và không chặn bước cleanup kế tiếp.

Ghi vào tệp nhật ký Windows Tools từ UI thread là quyết định D-3. Mặc định **không** ghi, để không chạm logger dùng chung.

## 7. Định vị call site cho test

Harness G-03 ghim "caller là dòng 150". Sau khi sửa, số dòng đổi. RV04 PHẢI định vị bằng AST:

- `IN-FLIGHT` = `CommandAst` thứ nhất gọi `Update-DeployCleanupProgressView` trong scriptblock truyền cho `New-DeployTimer` bên trong `New-DeployDefaultsWindow`.
- `FINAL` = `CommandAst` thứ hai.

Evidence phải ghi ánh xạ dòng baseline (150 và 157) sang dòng mới, kèm blob SHA của cả hai phiên bản. Test PHẢI fail-closed nếu số `CommandAst` trong tick khác 2.

## 8. Quyết định cần Architect

| ID | Câu hỏi | Đề xuất của Lead |
|---|---|---|
| D-1 | Sau lỗi IN-FLIGHT: tiếp tục thử vẽ mỗi tick (chỉ chặn lặp thông báo), hay ngừng vẽ cho tới hết job (latch)? | **Tiếp tục thử** (RQ-04): `ThrowTransient` tự hồi phục; chi phí `ThrowPersistent` là một ngoại lệ bị bắt mỗi 200 ms, chấp nhận được |
| D-2 | Ghi chú phụ cho lỗi FINAL hiển thị ở đâu? | Nối vào `CleanupStatus` sau `r.Message`, giữ `r.Kind`. Không đổi `Status` |
| D-3 | Có ghi lỗi tiến độ vào tệp log Windows Tools từ UI thread không? | **Không** trong RV04 (chạm logger dùng chung). Chỉ ghi vào state và UI |
| D-4 | Có thêm test tick vào CI (`Test-DefaultsWpf.ps1` hoặc tệp mới, chạy trên runner Windows với Dispatcher thật) không? | **Có**, một bộ tối thiểu: IN-FLIGHT ThrowPersistent, FINAL ThrowPersistent, Control. Harness đầy đủ vẫn chạy trên máy Windows thật |
| D-5 | Implementation PR có tăng `version.txt`, ghi `CHANGELOG.md`/`PROGRESS.md` không? | Có, theo CLAUDE.md "mỗi bản". Cần Founder cho phép riêng vì directive hiện tại cấm đổi version |
| D-6 | L155 (`Set-DeployDefaultsView`, O-1) có cùng loại hậu quả báo sai như L157. Có đưa vào RV04 không? | **Không**: ghi thành finding ứng viên riêng, không tự mở rộng phạm vi |
