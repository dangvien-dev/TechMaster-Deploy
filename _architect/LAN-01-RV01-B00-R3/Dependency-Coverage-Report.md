# LAN-01 / RV01-B00-R3 — Dependency Coverage Report

Ngày 01/12/2026 (Asia/Saigon). Bằng chứng thực thi thuộc bộ phân tích, PowerShell 7.6.0 Linux. Bằng chứng luồng ứng dụng là đối chiếu tĩnh tại audit baseline `47e60088296aad8634c5867e7dbd0b516169dad6`. Reviewed head `a450ac5c5a6aa8138452cd1bf643e09124c5ebcd`, main `1193852711759a665cfcf1e3c6d4aee411e90e01`, version `2.2.31.0`. [PR #17](https://github.com/dangvien-dev/TechMaster-Deploy/pull/17) · [Review R2](https://github.com/dangvien-dev/TechMaster-Deploy/pull/17#pullrequestreview-6130028993)

## Phương pháp và tái kiểm chứng

1. Đọc danh mục path–blob từ Inventory R2 và đối chiếu 52 mục với cây Git baseline, sau đó truyền byte của 36 tệp `.ps1` cho `System.Management.Automation.Language.Parser.ParseFile` qua thư mục tạm. Parser duyệt cả AST con. Scan ghi definition, command, member call, dot-source, import và catch. Production và fixture chỉ được đọc như dữ liệu.
2. Dùng `Parser.ParseInput` cho đối số mã dạng chuỗi literal của `Start-DeployWork` và `Start-UiWork`, kể cả here-string, rồi ánh xạ dòng về file gốc. Cột trong worker inline là tọa độ của mã nhúng. Luồng L62 truyền `$code` vào runtime được đối chiếu riêng. Lỗi parse hoặc tên lệnh/import/invocation ngoài danh mục làm generator báo lỗi.
3. Giữ từng site, kể cả nhiều lời gọi trên một dòng. So callee và tham chiếu dòng nguồn trên cùng dòng inventory R2. Cột `r2_reference_lines` ghi 318 tham chiếu trùng theo quy tắc này. Dòng trống nghĩa là chưa có tham chiếu trùng theo cú pháp đó. R2 có bảng theo nhóm và mô tả văn xuôi nên con số này chỉ phục vụ truy vết, chưa đủ để kết luận số cạnh bị bỏ sót. Kiểm thủ công hai cạnh R2 báo thiếu và các cạnh cùng kiểu, rồi lưu toàn bộ ledger làm phần mở rộng inventory.
4. Đối chiếu bốn tệp C# với khai báo DLL và vị trí gọi theo tên, rà thủ công loader, tài nguyên, mã dựng động và các ranh giới dưới đây. Định nghĩa và catch được lưu để đối chiếu cấu trúc, dù bản thân chúng chưa tạo cạnh gọi. Nhãn batch dùng phạm vi kỹ thuật của B00.7, có thể gồm nhiều batch ở các file dùng chung.

Từ thư mục gốc của repo có hai Git object ghim ở trên, chạy bằng Python 3 và PowerShell 7.6.0.

```bash
evidence=$(mktemp -d)
audit=_architect/LAN-01-RV01-B00-R3
python3 "$audit/audit.py" --pwsh /workspace/.techmaster-tools/powershell-7.6.0/pwsh --output "$evidence"
for table in Scope Candidates NativeBindings; do
  cmp "$evidence/$table.tsv" "$audit/$table.tsv" || exit 1
done
```

Có thể dùng `--pwsh pwsh` nếu PowerShell 7.6.0 đã có trong PATH. [Generator](audit.py) · [AST extractor](Extract-Ast.ps1)

## Kết quả

| Kiểm tra | Kết quả |
|---|---|
| Phạm vi | 52/52 blob khớp, gồm 36 PowerShell, 4 C#, 8 XML, 1 workflow YAML, 1 BAT, 1 JSON và 1 Markdown |
| Kết quả AST | 5.562 bản ghi. 3.189 command, 1.655 member call, 445 definition, 161 catch, 81 dot-source, 22 ampersand invocation và 9 import/Add-Type |
| Phân loại AST | 2.718 INTERNAL, 83 WINDOWS_CMDLET, 33 NATIVE_API, 22 DYNAMIC, 2.632 EXTERNAL, 74 OUT_OF_SCOPE |
| Nhánh lỗi | 190 bản ghi bên trong catch. Bao gồm catch trong các worker literal |
| Native | 44 call site C# đối chiếu với khai báo P/Invoke. Wrapper managed và DLL được nối qua hai bảng evidence |
| Chưa có phân loại | 0 trong tập ứng viên đã trích xuất. Các mục DYNAMIC và OUT_OF_SCOPE giữ giới hạn được ghi bên dưới |

`INTERNAL` chỉ ra đích lexical trong blob thuộc phạm vi. Với tên trùng, ưu tiên định nghĩa cùng file hoặc liệt kê ứng viên production và lưu ý ràng buộc scope. `WINDOWS_CMDLET` gồm cmdlet của Windows/module hệ thống. `NATIVE_API` ghi wrapper hoặc DLL. `DYNAMIC` ghi call site cần chọn đích khi chạy. `EXTERNAL` gồm engine/provider PowerShell, thư viện managed và executable/host. `OUT_OF_SCOPE` đánh dấu ranh giới với workflow/module lân cận theo B00.7. Batch trên từng site là nhóm chịu trách nhiệm theo file; bảng Inventory nêu nhóm hẹp hơn cho các cạnh chặn.

## Đối chiếu thủ công các ranh giới

| Site | Kết quả hoặc lý do dừng |
|---|---|
| Worker UI và Fix Driver | Sáu worker chính nạp core/engine/report từ đối số ghép bằng `Join-Path`. Đã gắn callee file và blob trong ledger. `App/TechMaster-Deploy.ps1:59–76` chuyển chuỗi và callback hoàn tất. `$job.Complete` lấy scriptblock đã lưu, và từng đối số literal đã parse riêng. Các worker Overview, AV, UltraViewer, báo cáo và Windows Setup dừng ở module lân cận ngoài B00. Script báo cáo ở L345 nhận `BienBan/Bien-Ban-Ban-Quyen.ps1` từ đối số L346. |
| WPF callback và tên control | `Bind-Click`, `Add_Click`, `Add_Tick` và các event handler khác đăng ký scriptblock, các lời gọi bên trong được giữ với context. `FindName` và XAML loader phụ thuộc XML và template tại runtime. Đối chiếu các window LAN/Printer/DriverFix, Main và Confirm với `Import-DeployWindow`. `InfoWindow.xml` và `DiagnosticsWindow.xml` thuộc giao diện lân cận. WPF binding, resource lookup và thứ tự event chỉ xác minh bằng runtime. |
| Network.Sync L112, L133–143, L193–205, L224–225 | `$Progress` là callback tùy caller. `$run` và `$quote` là scriptblock cục bộ. `Get-Command $name` lấy body của chín hàm trong `$script:DeployNetworkElevated` ở L10. Payload ghép thêm lời gọi `Install-DeployNetworkCopy` và `Start-DeployNetworkApp`, được đưa cho PowerShell ở tiến trình nâng quyền. Đã rà tập helper và đường bàn giao ở source. Cây lệnh sau nội suy và lựa chọn EXE/PowerShell theo máy chưa chạy. |
| Native process và mở đích theo dữ liệu | `Invoke-DeployPnputil` gán `pnputil.exe`; `Invoke-DriverFixNative` giới hạn tool ở `pnputil`, `expand`, `powercfg` và chọn System32/Sysnative. Các site `Start-Process` đi đến Windows shell/UAC, file báo cáo, URI hoặc app cài đặt. Đích cuối của file association và tiến trình sau nâng quyền thuộc host runtime. P/Invoke bindings đối chiếu được ở C#, còn hành vi Win32/CIM và overload thực tế thuộc Windows. |
| Fixture và dữ liệu | `Throws` gọi scriptblock được truyền từ fixture. Worker test có mã literal, mock thay thế scope và chờ/hủy mô phỏng; các tên trùng trong production và test không chứng minh thứ tự binding. `DriverFix.SingPC.json` là dữ liệu profile và `DriverFix.md` là tài liệu. Không mở rộng từ profile sang file tải hay đường dẫn trên máy thật. |
| Workflow và batch launcher | Workflow gọi test Windows, WPF/STA và index check. Bằng chứng CI R2 dưới đây áp dụng cho head đã review. `Chay-Tu-Mang.bat` bàn giao sang Windows PowerShell để mở `Network.Launch.ps1`. Chưa kiểm hành vi của batch file hay Windows CI trên hồ sơ R3 cục bộ. |

AST mô tả cú pháp tại blob đã pin. Callback, runspace, event, lookup theo dữ liệu và host dispatch giới hạn kết luận về call graph runtime. So khớp tên hàm là bằng chứng về ứng viên lexical. Hủy I/O thực, race khi đóng cửa sổ, và hành vi trên máy in Toshiba vẫn UNVERIFIED.

[CI Windows WPF #46632457888](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/46632457888) là PASS cho head R2. R3 xác minh khả năng tái tạo bộ evidence tại máy cloud. Hồ sơ R3 chưa được chạy qua Windows CI.
