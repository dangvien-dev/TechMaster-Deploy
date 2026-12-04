---
name: release-index-sync
description: Quy trình chạy App/Test-DesignRules.ps1, App/Build-UpdateIndex.ps1 -Check và cập nhật version.txt, CHANGELOG.md, PROGRESS.md đúng chuẩn CI của TechMaster-Deploy.
---

# Quy trình Kiểm thử Giao diện & Đồng bộ Chỉ mục

## 1. Kiểm tra quy tắc giao diện (Bắt buộc khi sửa XAML)
- Chạy `App/Test-DesignRules.ps1` để kiểm tra bo góc, chiều cao ô nhập một dòng (40) và căn thẳng hàng ô với nút theo `DESIGN.md`.
- Nếu script báo lỗi: **sửa XAML để đạt chuẩn, tuyệt đối không sửa nới lỏng `Test-DesignRules.ps1`**.

## 2. Đồng bộ `update-source.json` & Tránh xung đột Git
1. Sau khi chỉnh sửa file trong `App/`, chạy:
   ```powershell
   powershell -ExecutionPolicy Bypass -File App/Build-UpdateIndex.ps1
   ```
2. Kiểm tra khớp, đúng bước CI `App/Build-UpdateIndex.ps1 -Check`:
   ```powershell
   powershell -ExecutionPolicy Bypass -File App/Build-UpdateIndex.ps1 -Check
   ```
   - `-Check` đối chiếu `schema`, `product`, `repository`, `branch`, `version` và từng tệp (`path`, `mode`, `size`, `sha`); không so khoảng trắng JSON vì Windows PowerShell 5.1 và PowerShell 7 serialize khác nhau.
   - Báo `Danh sách cập nhật chưa khớp mã nguồn` thì chạy lại lệnh tạo ở bước 1 rồi `-Check` lại. **Không sửa tay `update-source.json`**, trừ ngoại lệ Linux/cloud ngay bên dưới.
   - **Ngoại lệ Linux/cloud (PowerShell 7):** `Build-UpdateIndex.ps1` chạy được và `-Check` PASS, nhưng ghi lại **toàn bộ** tệp khác bản do Windows PowerShell 5.1 sinh: khoảng trắng JSON khác và **thứ tự một số entry khác**. Đo trên bản sao sạch của `main` sau B2-01 (12/2026): cùng 191 đường dẫn, cùng `mode`/`size`/`sha` ở mọi entry, nhưng 1153 dòng đổi, làm diff PR phình to và khó review. Ưu tiên chạy lệnh tạo trên Windows PowerShell 5.1 (Founder chạy block, xem skill `founder-windows-verification`). Nếu không thể và chỉ **đổi nội dung tệp đã có sẵn trong index**: vá đúng `size` (`stat -c %s`) và `sha` (`git hash-object <tệp>`) của các entry đó, giữ nguyên thứ tự và định dạng 5.1 (`"key":  value`, hai dấu cách sau dấu hai chấm), rồi chạy `-Check` và để CI xác nhận. **Ghi rõ trong PR và handoff rằng index được vá tay, vì sao, và `-Check` đã PASS ở đâu.** Chưa có cách vá tay đã kiểm chứng cho tệp thêm, xóa hoặc đổi mode trong phạm vi index (thứ tự entry khác nhau giữa hai môi trường): dùng lệnh tạo trên Windows.
3. Phạm vi index, theo `Assert-DeployPath` trong `App/Update.Core.ps1` (allowlist này cũng được `Build-Release.ps1` và các hàm cập nhật trong `Update.Core.ps1` dùng). `Build-UpdateIndex.ps1` bỏ qua im lặng mọi tệp không qua được hàm này:
   - **Nguồn danh sách tệp:** `git ls-files --cached --others --exclude-standard`, tức gồm cả tệp **chưa track nhưng không bị `.gitignore`**. Tệp nháp chưa commit nằm trong phạm vi (ví dụ `App/thu.ps1`) sẽ lọt vào index: xóa hoặc commit nó trước khi tạo index.
   - **Cú pháp đường dẫn:** dùng `/`; không rỗng, không bắt đầu bằng `/`, không chứa `\` hoặc `:`. Mỗi phần tử không rỗng, không phải `.` hoặc `..`, không kết thúc bằng dấu chấm hay khoảng trắng, không chứa ký tự điều khiển hoặc `<>"|?*`, không trùng tên thiết bị Windows (`CON`, `PRN`, `AUX`, `NUL`, `COM1`-`COM9`, `LPT1`-`LPT9`, kể cả khi có đuôi). Riêng chế độ `-Manifest` chấp nhận thêm `update-package.json`.
   - **Có:** tệp nằm trực tiếp (không thư mục con) trong `App/`, `Office/`, `KichHoat/`, `FixClone/`, `BienBan/` với đuôi `ps1`, `cs`, `ico`, `svg`, `html`, `bat`, `xml`, `manifest`, `md`; cùng `README.md`, `PROGRESS.md`, `CHANGELOG.md`, `RELEASING.md`, `version.txt`. So khớp dùng `-match` / `-in` nên **không phân biệt hoa thường** (ví dụ `app/X.PS1` cũng khớp).
   - **Loại dù khớp mẫu trên:** `BienBan/Logo.*` và `App/desktop.ini`.
   - **Ngoại lệ `TechMaster Deploy.exe`:** có trong allowlist (launcher do `Build-Launcher.ps1` tạo ở gốc repo, `Build-Release.ps1` đưa vào gói ZIP) nhưng `Build-UpdateIndex.ps1` luôn bỏ qua và `.gitignore` loại nó, nên không bao giờ xuất hiện trong `update-source.json`.
   - **Không:** `.claude/`, `.github/`, `_architect/`, `plugins/`, `update-source.json` và mọi đường dẫn khác ngoài các mục trên. Chỉ đổi các tệp này thì không cần tạo lại index.
   - **Symbolic link / junction:** tệp trong phạm vi mà đường dẫn đi qua symbolic link hoặc junction làm `Build-UpdateIndex.ps1` dừng với lỗi (không bị bỏ qua).
4. Tránh xung đột Git:
   - Job `sync-index` (chỉ chạy khi `push` lên `main`) tự commit `chore: update update-source.json [skip ci]` khi index lệch, nên `update-source.json` trên `main` có thể đã đổi sau khi nhánh của bạn tách ra.
   - Tạo index là bước **cuối cùng** trước khi commit/push. Nếu còn sửa bất kỳ tệp nào trong phạm vi index sau đó (kể cả `version.txt`, `CHANGELOG.md`, `PROGRESS.md`), chạy lại cả hai lệnh.
   - Cần đồng bộ `main`: `git fetch origin main` rồi `git merge origin/main` vào nhánh. Không rebase hoặc force-push nhánh đã push.
   - Xung đột ở `update-source.json`: giải quyết các tệp khác trước, chọn một phía bất kỳ cho `update-source.json`, **tạo lại** bằng `Build-UpdateIndex.ps1`, chạy `-Check`, rồi `git add update-source.json` và commit merge. Không ghép tay JSON.
   - Commit `update-source.json` cùng thay đổi nguồn (xem `RELEASING.md`). CI chạy `-Check` trên PR; khi push lên `main`, bước đó được thay bằng `sync-index`.

## 3. Cập nhật `version.txt`, `CHANGELOG.md`, `PROGRESS.md` (khi ra bản mới)
- **Khuyến nghị dùng `App/Bump-Version.ps1`:** tự ghi cả ba tệp (UTF-8 BOM + LF) đúng định dạng CI, rồi tự gọi `Build-UpdateIndex.ps1` và `-Check`.
  ```powershell
  powershell -ExecutionPolicy Bypass -File App/Bump-Version.ps1 -Part patch -Note "Mô tả thay đổi"
  ```
  - `-Part`: `revision`, `patch` (mặc định, đặt revision về 0), `minor`, `major`. Phiên bản luôn có 4 thành phần `X.X.X.X`.
  - `-Note` thành một dòng ghi chú duy nhất. Cần nhiều dòng thì sửa tay sau đó, rồi chạy lại bước 1-2 của mục 2. Thêm `-SkipIndex` nếu còn sửa tiếp.
- **Chuẩn CI** (`App/Test-ReleaseMetadata.ps1`, bước "Release metadata validation"), áp dụng khi sửa tay:
  - `version.txt`: đúng `X.X.X.X`.
  - `CHANGELOG.md`: dòng 1 là tiêu đề `# ...`; mỗi bản là `## X.X.X.X — dd/MM/yyyy` (dấu `—`, `–` hoặc `-`). CI chỉ bắt buộc phần sau dấu gạch không rỗng (không kiểm định dạng ngày) và chấp nhận số phiên bản 2-4 thành phần ở các bản cũ; `Bump-Version.ps1` luôn ghi `dd/MM/yyyy` và 4 thành phần. Bản mới nhất nằm đầu, **khớp `version.txt`**, có ít nhất một dòng ghi chú `- ...`. Không trùng phiên bản, không có phiên bản mới hơn `version.txt`, không lọt thẻ `<CodeBlock>`.
  - Mọi dòng `## ` trong `CHANGELOG.md` phải là heading phát hành hợp lệ; không dùng `##` cho mục khác.
  - `PROGRESS.md`: dòng 1 đúng `# Tiến độ TechMaster Deploy`; mục mới nhất là `## Phiên bản X.X.X.X (yyyy-MM-dd)` và khớp `version.txt`.
  - Giữ UTF-8 BOM + LF như `Bump-Version.ps1` ghi; không đổi encoding. CI đọc ba tệp này bằng UTF-8 nghiêm ngặt (sai UTF-8 là FAIL) nhưng **không** kiểm BOM / LF cho `.md` và `.txt`; `App/Test-Encoding.ps1` chỉ kiểm `.ps1`.
- Kiểm tra:
  ```powershell
  powershell -ExecutionPolicy Bypass -File App/Test-ReleaseMetadata.ps1
  ```
  Báo FAIL thì **sửa dữ liệu metadata, không sửa test**.

## 4. Thứ tự kiểm chứng trước khi kết thúc
1. Sửa giao diện WPF: `App/Test-DesignRules.ps1` (mục 1).
2. Sửa hoặc thêm `.ps1`: `App/Test-Encoding.ps1` (UTF-8 BOM + LF).
3. Ra bản mới: cập nhật metadata rồi `App/Test-ReleaseMetadata.ps1` (mục 3).
4. Có đổi tệp trong phạm vi index: `Build-UpdateIndex.ps1` rồi `-Check`, **luôn là bước cuối** (mục 2).
- Không tuyên bố PASS khi chưa chạy lệnh. Nếu môi trường không có Windows PowerShell 5.1 (Linux, cloud), ghi rõ lệnh nào chưa chạy cục bộ và để CI `Windows WPF validation` (`windows-smoke.yml`) xác nhận trên PR.

## Nguồn gốc nội dung
- **Bản gốc còn lại (giữ nguyên):** frontmatter, mục 1 và mục 2 bước 1 tới hết dòng lệnh `Build-UpdateIndex.ps1` (15 dòng đầu của tệp). Bản gốc bị cắt tại đó; lịch sử Git không có bản đầy đủ.
- **Nội dung viết mới (PR #23, 12/2026):** phần còn lại của mục 2 và toàn bộ mục 3-4. Viết từ mã nguồn hiện tại (`App/Update.Core.ps1`, `App/Build-UpdateIndex.ps1`, `App/Bump-Version.ps1`, `App/Test-ReleaseMetadata.ps1`, `.github/workflows/windows-smoke.yml`, `.gitignore`), **không phải** bản gốc được khôi phục. Khi mã nguồn đổi, đối chiếu lại với các tệp trên.
- **Bổ sung ngoại lệ Linux/cloud (12/2026, sau work item B2-01):** đo trực tiếp bằng cách chạy `Build-UpdateIndex.ps1` bằng PowerShell 7 trên bản sao sạch của `main` và so từng entry với bản đã commit; phần còn lại của tệp không đổi.
