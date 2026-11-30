# Ghi chú cho trợ lý lập trình — TechMaster-Deploy

## 1. Quy tắc bất biến của dự án (Giữ nguyên)
- **Giao diện WPF:** Phải theo `DESIGN.md` (bo góc nút / ô nhập / CheckBox, ô nhập một dòng cao 40, ô và nút cùng hàng thẳng hàng). `App/Test-DesignRules.ps1` kiểm tra các quy tắc này trên mọi cửa sổ; khi test báo lỗi thì **sửa giao diện, không nới test**.
- **An toàn hệ thống:** Sửa lỗi / cấu hình máy theo **Nguyên tắc xử lý lỗi trên máy** trong `DESIGN.md`: bảo mật trước nhất, phương án rủi ro thấp nhất, phạm vi hẹp nhất, có sao lưu / hoàn tác. Không bao giờ tắt bản vá, bật Guest, tắt tường lửa / Defender / UAC hay cài driver không chữ ký để "cho chạy được".
- **Chuẩn file & Chỉ mục:** File `.ps1` lưu **UTF-8 có BOM** (Windows PowerShell 5.1), xuống dòng **LF**. Sau khi đổi tệp chương trình trong `App/`, chạy `App/Build-UpdateIndex.ps1` để cập nhật `update-source.json`; CI kiểm bằng `-Check`.
- **Phiên bản:** Tăng `version.txt`, ghi `CHANGELOG.md` và `PROGRESS.md` cho mỗi bản.

## 2. Kỷ luật quy trình & Tiết kiệm Quota
- **Phân vai:** Architect (ChatGPT) chốt spec/PR; Claude Code làm Lead Code chỉ thực thi đúng phạm vi PR được giao. Khi CI `windows-smoke.yml` đang đỏ, ưu tiên vá lỗi dứt điểm trước khi thêm tính năng mới.
- **Discovery trước khi sửa:** Liệt kê nhanh cấu trúc thư mục `App/` (bỏ qua `bin/`, `obj/`) nếu chưa rõ tên file; không tự đoán đường dẫn hoặc tên class.
- **Không chạy tác vụ phá hoại trên máy dev:** Chỉ chạy build, `App/Test-DesignRules.ps1` và unit/smoke test an toàn; không tự kích hoạt lệnh chỉnh sửa hệ thống thật trên máy local.

## 3. Cổng kiểm chứng bắt buộc trước khi kết thúc tác vụ
1. Chạy `App/Test-DesignRules.ps1` nếu có chạm vào file `.xaml`.
2. Chạy `App/Build-UpdateIndex.ps1` và kiểm tra `App/Build-UpdateIndex.ps1 -Check` nếu có thay đổi trong `App/`.
3. Đọc và tuân thủ skill chuyên biệt khi cần:
   - `.claude/skills/wpf-powershell-runner/SKILL.md` (khi sửa Runspace, PowerShell execution, Update transactions).
   - `.claude/skills/release-index-sync/SKILL.md` (khi đồng bộ `update-source.json`, `version.txt`, CI).
