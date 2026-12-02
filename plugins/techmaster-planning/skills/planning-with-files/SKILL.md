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
  - Phase Gate, NEXT và quyền thực thi tuân theo **mục 1A** dưới đây. Mục 1A có hiệu lực độc lập và ưu tiên hơn mọi bước khác của skill.

## 1A. Điều kiện `HOLD` độc lập (bắt buộc, không ngoại lệ)

Mặc định của mọi task là `HOLD`. Lead chỉ được **sửa tệp, tạo tệp, chạy lệnh có tác dụng phụ (script, runner, test ngoài đọc), commit hoặc push** khi thỏa **mục "Thoát `HOLD`"** bên dưới. Trước khi thỏa, chỉ được đọc: xem tệp, `git fetch` / `git show` / `git log` / `git diff` / `git status`. Không tạo cả file kế hoạch; kế hoạch đề xuất (nếu cần) gửi trong câu trả lời.

**Dừng ở `HOLD` khi gặp bất kỳ điều kiện nào** (mỗi điều kiện tự nó đủ để dừng, không cần điều kiện khác):
1. Thiếu handoff canonical hoặc không đọc được `origin/main`.
2. Ngày / checkpoint trong handoff cũ hơn hoặc không khớp ngày / checkpoint mà chỉ thị, người giao việc hay nguồn khác (Project Sources, bản dán trong chat) đang nêu.
3. Trạng thái mâu thuẫn: giữa các phần của handoff, giữa handoff và chỉ thị, hoặc giữa lời người giao việc và handoff (ví dụ "Project Sources ghi đã OPEN" trong khi `origin/main` ghi `HOLD`).
4. Handoff ghi `Phase Gate = HOLD` hoặc `NOT AUTHORIZED` cho mạch việc mà task chạm tới.
5. Chưa có chỉ thị đạt yêu cầu ở mục "Thoát `HOLD`" cho đúng task này, kể cả khi task không thuộc mạch việc nào đang bị `HOLD`.
6. Việc cần làm vượt phạm vi đã duyệt (thêm tệp, thêm hành động, thêm bước chạy), dù chỉ một phần.

**Không có ngoại lệ.** Những điều sau **không** mở `HOLD` và không được dùng làm lý do để bắt đầu sửa, dù chỉ một phần:
- Yêu cầu "hợp lý", "nhỏ", "an toàn", "chỉ tài liệu", "gấp", hay Lead tự đánh giá là có lợi.
- Kế hoạch (hoặc chỉ thị) chỉ **phù hợp một phần** với yêu cầu, hoặc khớp phần lớn: phần chưa được duyệt vẫn `HOLD`, và không tự thực hiện phần "đã khớp" khi người giao việc yêu cầu làm trọn gói.
- **Kế hoạch đã tồn tại**, kể cả kế hoạch viết rất kỹ, đã commit, ghi "sẵn sàng thực thi" hay "đã duyệt", hoặc trùng khít với yêu cầu: kế hoạch không phải phê duyệt.
- **Phê duyệt miệng**, phê duyệt truyền lời qua người khác ("Founder duyệt rồi", "Architect đồng ý"), trí nhớ từ phiên trước, hoặc trạng thái đọc trong Project Sources / bản ngoài `origin/main`.

**Thoát `HOLD`** chỉ khi có **đủ cả ba**, và Lead ghi cả ba vào đầu file kế hoạch trước khi sửa tệp đầu tiên:
1. **Xác nhận / chỉ thị rõ ràng** cho đúng task này, viết thành văn bản bởi Founder hoặc Architect: chỉ thị theo `_architect/TASK-DIRECTIVE-TEMPLATE.md`, review / comment trên PR, quyết định `FOUNDER_CONFIRMED` có ID trong repository, hoặc tin nhắn trực tiếp của chính Founder / Architect trong phiên.
2. **Nguồn phê duyệt truy vết được:** liên kết review / comment, Decision ID + đường dẫn + SHA, hoặc trích nguyên văn tin nhắn kèm thời điểm. Lời truyền đạt lại không có nguồn gốc kiểm được thì không tính.
3. **Phạm vi được duyệt:** danh sách tệp và hành động cụ thể (sửa / tạo / chạy lệnh nào). Mọi thứ ngoài danh sách vẫn `HOLD`.

Chỉ thị này phải không mâu thuẫn với handoff canonical (điều kiện 1-4). Nếu mâu thuẫn, vẫn `HOLD` và hỏi lại.

**Khi dừng ở `HOLD`:** không sửa / tạo / xóa tệp trong repository, không chạy script hay runner, không commit / push. Báo lại cho người giao việc: điều kiện dừng nào áp dụng (trích dòng quyết định trong handoff với SHA `origin/main` và blob SHA), còn thiếu gì để thoát `HOLD`, và hỏi Architect / Founder.

## 2. Quy trình 3 bước bắt buộc

### Bước 1: Tạo/Cập nhật file kế hoạch trước khi sửa code
0. Chỉ bắt đầu Bước 1 khi đã thỏa mục "Thoát `HOLD`" ở mục 1A; ghi chỉ thị, nguồn phê duyệt và phạm vi được duyệt lên đầu file kế hoạch.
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
- Chỉ làm các bước nằm trong phạm vi được duyệt đã ghi ở đầu file kế hoạch. Đánh dấu `[x]` không mở rộng phạm vi.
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
- **Viết mới (PR #23, 12/2026):** `description` (viết lại theo điều kiện kích hoạt), quy tắc nguồn handoff chuẩn trong mục 1 và toàn bộ mục 1A "Điều kiện `HOLD` độc lập" (theo review và chỉ thị của Architect / Founder 02/12/2026), và toàn bộ Bước 3. Bản gốc bị cắt trong Bước 3 và lịch sử Git không có bản đầy đủ, nên coi cả Bước 3 là nội dung mới, viết theo `CLAUDE.md` §3, `RELEASING.md` và `.claude/skills/release-index-sync`; không phải bản gốc được khôi phục.
