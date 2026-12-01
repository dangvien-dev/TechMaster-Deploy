# LAN-01 / RV01-B00-R4 — Dependency Boundary Matrix

Audit baseline `47e60088296aad8634c5867e7dbd0b516169dad6`. Reviewed R3 head `c92bb8ded28e9227f1e10647d6081240dc375f89`. Main `150e7c354e91ae31d90dff78aa4f2bbaf8f4c3a6`. Các tham chiếu file:dòng dưới đây theo audit baseline; [Scope Inventory](Scope-Inventory.tsv) ghim blob riêng. B00.7 và quyết định ranh giới R4 là căn cứ phân loại.

| Nhóm | Căn cứ |
|---|---|
| CORE_DEPENDENCY | Điểm vào, tài nguyên, worker và thao tác trực tiếp của LAN, Printer, Sharing và Fix Driver. |
| BOOTSTRAP_DEPENDENCY | Tệp, lời gọi hoặc điều kiện cần để nạp cửa sổ và bàn giao cho handler; bao gồm khởi động và dọn shell dùng chung. |
| CONTRACT_DEPENDENCY | Giao tiếp với dữ liệu, host, giao diện Windows hoặc dịch vụ/hàm hỗ trợ có ranh giới rõ. |
| OUT_OF_SCOPE | Nhánh nghiệp vụ lân cận. Danh mục ghi căn cứ theo từng điểm đã rà. |

## Printer Defaults

| Entry → callee | Ranh giới | Input, kết quả và lỗi |
|---|---|---|
| Shell → Defaults UI → XAML | CORE · B03/B06/B07 | `App/TechMaster-Deploy.ps1:17,119–123` nạp UI, dẫn các nút `btnDefaults` và `btnPrinterCleanup` tới `Show-DeployDefaults` với mode tương ứng. `App/Defaults.UI.ps1:123–145,199` chọn card, tải `App/DefaultsWindow.xml`, trả cửa sổ và mở modal. Lỗi nạp XAML đi qua loader và handler WPF. |
| Event → task → runspace | CORE · B07 | `Defaults.UI.ps1:67–117,183–195`: ContentRendered/Refresh = Inspect; ApplyPrinter = Printer; RemoveOffline = Cleanup. Job đang hoạt động chặn khởi chạy song song. Printer yêu cầu chọn queue. Cleanup lấy key đã tích và tùy chọn Spooler; từ chối xác nhận dừng trước khi tạo job. Worker nhận core path, mode/action, tên queue, cờ A4/default, danh sách key và progress đồng bộ. |
| Worker → core + log | CORE · B06/B07 | `Defaults.UI.ps1:95–111` nạp `Defaults.Core.ps1`, nạp tiếp `Windows.Tools.ps1:1–9`. Inspect đọc snapshot. Printer/Cleanup lấy đường dẫn log dưới LOCALAPPDATA, dispatch và trả snapshot/message/kind/log. Catch ghi `failed`; lỗi khi dot-source, tạo đường dẫn log hoặc lấy snapshot nằm ngoài catch action và có thể làm pipeline lỗi. |
| Printer → A4 và mặc định | CORE · B03/B06 | `Defaults.Core.ps1:108–150`: kiểm Admin và tên queue duy nhất. A4 đọc/ghi/đọc lại, ghi before/after/failed. Nhánh mặc định thay cấu hình tự quản lý ở HKCU của tài khoản đang chạy, gọi wrapper native, đọc lại cả queue và mode. Catch chỉ thử phục hồi cấu hình HKCU đã ghi. Không có hoàn tác khổ A4 hoặc gọi lại native để phục hồi queue cũ. |
| Cleanup → queue/device/Spooler | CORE · B06/B07 | `Defaults.Core.ps1:378–510`: kiểm Admin, quét lại, bỏ qua key không còn phù hợp, giữ thiết bị đang dùng/chia sẻ, hủy lệnh in chờ rồi gỡ queue theo đối tượng chính xác trước khi dọn device đủ điều kiện. Restart Spooler chỉ khi còn pending và cờ xác nhận bật. Đọc lại, tổng hợp done/partial/skipped/failed/pending, ghi sự kiện theo từng bước. Driver được giữ; không có rollback cho queue/job/device đã xóa. |
| Poll → receive → dispose | CORE · B07 | `Defaults.UI.ps1:146–180,192–195`: timer 200 ms, chỉ receive khi hoàn tất, dừng timer và xóa job, cập nhật log/progress; catch hiển thị lỗi, finally bật lại điều khiển. `Wpf.Runtime.ps1:271–300` dọn pipeline/runspace ở catch BeginInvoke và finally Receive. Closing hủy **yêu cầu đóng cửa sổ** khi job còn chạy. Chỉ có hủy xác nhận trước khi chạy; không có nút hủy worker đang chạy trong Defaults. Closed dừng timer và gỡ tham chiếu cửa sổ. Lỗi sau khi job đã tạo nhưng trước khi timer chạy và I/O treo vẫn là giới hạn cần kiểm runtime. |
| Receive → snapshot → control Browser/Pdf | CORE · B07 | Trong cùng `try` của timer, `Defaults.UI.ps1:153–155` lấy kết quả cuối từ `Receive-DeployWork` và gọi `Set-DeployDefaultsView $view $r.Snapshot`. Snapshot được tạo từ `Get-DeployDefaultsSnapshot` tại L110. L13–26 luôn chạy khi render tới đoạn này, kể cả Printer/Cleanup khi card Apps/Pdf bị collapse ở L123–132. View đọc `Snapshot.Apps`, `Associations` và `AppError`, cập nhật ItemsSource, SelectedItem, nút và nhãn. Lỗi phát sinh ở bước render đi tới catch chung của timer ở L176–179, rồi finally ở L180 bật lại điều khiển. Phần chọn ứng dụng mặc định vẫn thuộc Apps; cạnh dùng chung chỉ mô tả dữ liệu, cập nhật control và đường lỗi. [Ledger](SharedViewEdges.tsv) |
| Mode Apps | OUT_OF_SCOPE | Main L123 chuyển `Apps`. Mode dùng chung cửa sổ, snapshot và dispatcher; ghi điểm giao `Open-DeployDefaultAppSettings`. Logic chọn browser/PDF và xác minh mặc định dừng tại ranh giới này. |

## Bootstrap

| Điểm nạp | Điều kiện và điểm giao | Failure propagation |
|---|---|---|
| Shell L2–47 | `TechMaster-Deploy.ps1` đặt Stop, dot-source trực tiếp theo thứ tự L13–35; danh mục ghi tất cả module trực tiếp. `Info.UI` nạp Update.Core, LicenseConfirmation.UI nạp `BienBan/LicenseConfirmation.Core.ps1`, AV.Repair.UI có guard nạp core. Sau MainWindow, shell đọc icon và version rồi đăng ký handler. | Thiếu file, lỗi XAML hoặc đọc tài nguyên có thể chặn khởi động. Top-level trap ném lại khi ValidateOnly; luồng thường hiển thị MessageBox và thoát 1. |
| Loader dùng chung | `Wpf.Runtime.ps1:218–233` nạp assembly WPF, biên dịch DesktopIdentity khi chưa có type, khởi tạo rồi đọc XML bằng XmlReader, thiết lập điều khiển, mở `App/TechMaster.ico`. `FixClone/Load-Ui.ps1:1–4` chọn đường dẫn runtime theo file hiện diện. `FixClone/DriverFix.ps1:3–12` nạp loader/engine/report, kiểm Admin và bàn giao tới cửa sổ DriverFix sau nhánh UAC. | Lỗi assembly, identity, XML hoặc icon nổi lên caller. Reader/stream được dispose trong finally khi đã mở. Fix Driver xử lý lỗi UAC tại entry riêng. |
| Shell L58,427–448 | Deploy.Actions nạp ở L58. BasicApps nạp ở L427, kéo CustomApps.Core để lấy catalog; L439 dựng lựa chọn. L447–448 nạp module update notification/updater và khởi tạo timer. | Lỗi nạp có thể đi vào trap chung. Catalog có đường hiển thị lỗi riêng; dừng truy vết tại khởi tạo catalog và timer. |
| Shell L449–473 | Closing chặn đóng khi các job của shell còn chạy. ContentRendered bàn giao tới logo, Overview worker và thông báo update. ValidateOnly trả window trước bước wait/display. `Startup.UI.ps1:12–27` đợi updater cùng đường dẫn và chủ sở hữu khi phát hiện được. Finally dừng timer/probe và dispose updater process. | Pre-show wait bắt lỗi đọc tiến trình/owner. Shell cài Dispatcher error handler ở luồng thường. Ghi các hook khởi động và dọn khi thoát; logic update dừng ở handoff. |

## Contracts

| Điểm giao | Input → output | Lỗi và giới hạn |
|---|---|---|
| Chọn manifest | `NetworkRun.Core.ps1:22–23`, `Network.Sync.ps1:11,81–110`: ưu tiên `update-package.json` nếu có, sau đó `update-source.json`. Đọc bytes và trả index đã chuẩn hóa hoặc danh sách sai lệch, stage trả version, count, action và digest. | Thiếu manifest làm đường stage thất bại. Manifest được chọn mà sai sẽ báo lỗi; không thử manifest thứ hai sau lỗi parse. |
| Xác thực manifest/payload | `Network.Sync.ps1:13–56`: UTF-8 JSON, product và version, files có mục, format theo thuộc tính SHA-256 của mục đầu. Source dùng size + Git blob SHA; package dùng SHA-256, có thể bỏ qua preserve. Đường dẫn theo allowlist, phát hiện trùng không phân biệt hoa thường. | JSON/mục sai ném lỗi; đường dẫn và digest so tại source/staging/target. L145–183 xác thực digest index lần nữa, recheck file, khóa đích, ghi manifest đã dùng và xóa bản còn lại. Kiểm tính nhất quán theo manifest; provenance nhà phát hành và logic Update Engine ở ngoài batch. Không suy diễn đây là transaction hoàn tác toàn bộ. |
| Launcher | `App/Chay-Tu-Mang.bat` → `Network.Launch.ps1:3–15` → `Network.Sync.ps1:185–209,212–235`. Bản đã cài dùng EXE khi có và cho phép chọn. Nhánh sau cài truyền `-Script` nếu EXE chưa được đối chiếu. Fallback Windows PowerShell với STA đến `App/TechMaster-Deploy.ps1`. `App/Launcher.cs` cũng gọi Windows PowerShell hệ thống với STA. | UAC bị từ chối và mã thoát installer khác 0 được báo; tiến trình cha chờ installer, việc mở shell tiếp là handoff. Launcher C# báo lỗi tạo process hoặc thiếu script qua MessageBox. Staging có finally dọn best-effort. |
| Help → version | `FixClone/DriverFix.ps1:177–180` → `Info.UI.ps1:3,31–48` → `Update.Core.ps1:56–63`. Root phiên bản và `version.txt` → đối tượng version → nhãn Help. Dùng `InfoWindow.xml` và `QuickGuide.md` ở Fix Driver. | Guard đường dẫn chạy trước đọc; thiếu file trả 0.0.0.0 nếu qua guard; version sai định dạng ném lỗi về Help caller. Review dừng tại helper version, không theo updater. |

[Rà từng điểm loại trừ R3](R3-Boundary-Review.tsv) · [Các ranh giới loại trừ R4](Boundary-Exclusions.tsv).
