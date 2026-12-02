---
name: planning-with-files
description: Dùng khi bắt đầu task đa bước (chạm từ 2 file trở lên), PR sửa lỗi hoặc thay đổi logic lõi / giao diện của TechMaster-Deploy, trước khi sửa bất kỳ mã nguồn nào.
---

# Quy trình Lập kế hoạch & Bám sát Tiến độ qua File (TechMaster-Deploy)

## 1. Nguyên tắc cốt lõi
- **Không code khi chưa có kế hoạch trên đĩa:** Với mọi task chạm từ 2 file trở lên hoặc sửa logic lõi/giao diện, bắt buộc ghi kế hoạch thực thi ra file trước khi chỉnh sửa mã nguồn.
- **Tôn trọng phân vai & Phase Gate:**
  - **Nguồn handoff chuẩn (canonical):** `_architect/TechMaster-Deploy-Handoff.md` trên `origin/main` của `dangvien-dev/TechMaster-Deploy`. Theo `_architect/AGENT-GOVERNANCE.md`: "Repository là nguồn quản trị chính thức. Project Sources phục vụ bootstrap và tra cứu lịch sử." Phase Gate (`HOLD`), baseline và NEXT chỉ đọc từ tệp này.
  - **Trước khi lập kế hoạch:** `git fetch origin main`, đọc bằng `git show origin/main:_architect/TechMaster-Deploy-Handoff.md` (không dùng bản trong nhánh làm việc hay trong trí nhớ). Ghi vào file kế hoạch: SHA `origin/main` (`git rev-parse origin/main`), blob SHA (`git rev-parse origin/main:_architect/TechMaster-Deploy-Handoff.md`) và ngày cập nhật / checkpoint ghi trong tệp.
  - **Project Sources không có quyền ghi đè repository** và không tự đồng bộ vào máy Claude. Bản Project Sources, bản dán trong chat hay bản trên máy khác chỉ để đối chiếu; khác với `origin/main` là dấu hiệu lệch nguồn, không phải lý do dùng bản đó.
  - **Dừng ở `HOLD` và hỏi Architect/Founder**, không sửa tệp nào (không dùng tệp cũ, không tự suy ra NEXT) khi: thiếu handoff hoặc không đọc được `origin/main`; ngày / checkpoint trong handoff cũ hơn hoặc không khớp ngày / checkpoint mà chỉ thị, người giao việc hay nguồn khác đang nêu; trạng thái mâu thuẫn (giữa các phần của handoff, hoặc giữa handoff và chỉ thị); hoặc task không thuộc một NEXT đang mở và cũng không có chỉ thị Architect riêng ghi rõ phạm vi. Phê duyệt miệng hay chưa ghi thành Founder Decision không mở gate.
  - Nếu có chỉ thị từ Architect (task directive theo `_architect/TASK-DIRECTIVE-TEMPLATE.md`, file PR spec), đọc và bám sát đúng phạm vi đó. Mục NEXT trong handoff chỉ có giá trị khi không rơi vào điều kiện dừng ở trên. Kế hoạch đã viết không mở gate và không cho phép sửa tệp ngoài phạm vi đã duyệt.
  - Tuyệt đối tôn trọng trạng thái `HOLD`; không tự mở rộng phạm vi sang module/tính năng ngoài kế hoạch.

## 2. Quy trình 3 bước bắt buộc

### Bước 1: Tạo/Cập nhật file kế hoạch trước khi sửa code
1. Kiểm tra hiện trạng repo (`git status`, `git branch --show-current`) và liệt kê chính xác các file mục tiêu (không tự đoán tên file/hàm).
2. Ghi kế hoạch vào file kế hoạch của task (ví dụ `_architect/PLAN-CURRENT.md` hoặc mục kế hoạch trong file directive hiện hành — lưu ý **không commit** file nháp trong `_architect/` lên `main` trừ khi được duyệt) với đủ 4 phần:
   - **Mục tiêu & Phạm vi (Scope):** Mô tả ngắn gọn kết quả cần đạt và danh sách file được phép sửa.
   - **Ràng buộc kỹ thuật (`DESIGN.md` & `CLAUDE.md`):**
     - Sửa UI WPF (`App\*.xml`, `FixClone\*.xml`, `Office\*.xml`): tuân thủ bo góc, ô nhập cao 40, căn hàng trong cùng Grid.
     - Sửa hệ thống: bảo mật trước nhất, rủi ro thấp nhất, có sao lưu/hoàn tác; cấm tắt Defender/Firewall/UAC/Windows Update hoặc bật Guest.
     - File `.ps1`: lưu **UTF-8 có BOM** và xuống dòng **LF** (`\n`).
   - **Checklist từng bước (Steps):** Chia nhỏ thành các bước kiểm chứng được (`- [ ] Bước 1...`).
   - **Lệnh kiểm chứng (Verification Commands):** Liệt kê sẵn các lệnh test cần chạy khi xong.

### Bước 2: Thực thi & Đánh dấu tiến độ từng bước
- Làm lần lượt từng mục trong checklist.
- Ngay sau khi hoàn thành và kiểm tra một bước, cập nhật dấu `[x]` vào file kế hoạch kèm ghi chú ngắn nếu phát sinh thay đổi ngoài dự kiến (nếu lệch phạm vi ban đầu, dừng lại hỏi ý kiến trước khi sửa tiếp).

### Bước 3: Cổng kiểm chứng & Cập nhật hồ sơ dự án
Trước khi kết thúc phiên làm việc, bắt buộc chạy các lệnh kiểm chứng tương ứng với loại file đã sửa. Chỉ chạy build và test an toàn; không chạy lệnh chỉnh sửa hệ thống thật trên máy dev.

1. Nếu có sửa giao diện WPF (`.xml` / `.xaml`):
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\App\Test-DesignRules.ps1
   ```
   Test báo lỗi thì **sửa giao diện, tuyệt đối không nới `Test-DesignRules.ps1`**.
2. Nếu có sửa hoặc thêm file `.ps1` (kiểm UTF-8 BOM + LF):
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\App\Test-Encoding.ps1
   ```
3. Nếu thay đổi tạo ra một bản mới (đổi tệp chương trình): tăng `version.txt`, ghi `CHANGELOG.md` và `PROGRESS.md`, rồi kiểm:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\App\Test-ReleaseMetadata.ps1
   ```
4. Nếu có đổi tệp thuộc phạm vi index cập nhật (`App/`, `FixClone/`, `Office/`, `KichHoat/`, `BienBan/`, `README.md`, `PROGRESS.md`, `CHANGELOG.md`, `RELEASING.md`, `version.txt`): **hoàn tất mọi chỉnh sửa trước**, rồi chạy lần lượt:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\App\Build-UpdateIndex.ps1
   powershell -ExecutionPolicy Bypass -File .\App\Build-UpdateIndex.ps1 -Check
   ```
   Nếu còn sửa bất kỳ tệp nào trong phạm vi đó sau đó, chạy lại cả hai lệnh. Commit `update-source.json` cùng thay đổi.
5. Đóng kế hoạch: đánh `[x]` mọi bước đã xong và ghi kết quả từng lệnh kiểm chứng (PASS / FAIL / chưa chạy được kèm lý do) vào file kế hoạch.
   - Không tuyên bố PASS khi chưa chạy lệnh.
   - Nếu môi trường không có Windows PowerShell 5.1 (Linux, cloud), ghi rõ lệnh nào chưa chạy cục bộ và để CI `Windows WPF validation` (`windows-smoke.yml`) xác nhận trên PR.
6. Trước khi commit: chạy `git status` và không `git add` file kế hoạch nháp trong `_architect/` khi chưa được duyệt.

## Nguồn gốc nội dung
- **Từ bản gốc còn lại:** mục 1, Bước 1 và Bước 2. Đã sửa tham chiếu `_architect/CURRENT-DIRECTIVE.md` (không tồn tại) sang `_architect/TASK-DIRECTIVE-TEMPLATE.md` và `_architect/TechMaster-Deploy-Handoff.md`.
- **Viết mới (PR #23, 12/2026):** `description` (viết lại theo điều kiện kích hoạt), quy tắc nguồn handoff chuẩn và điều kiện dừng ở `HOLD` trong mục 1 (theo review của Architect), và toàn bộ Bước 3. Bản gốc bị cắt trong Bước 3 và lịch sử Git không có bản đầy đủ, nên coi cả Bước 3 là nội dung mới, viết theo `CLAUDE.md` §3, `RELEASING.md` và `.claude/skills/release-index-sync`; không phải bản gốc được khôi phục.
