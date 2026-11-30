---
name: wpf-powershell-runner
description: Chuẩn hóa thực thi PowerShell 5.1, quản lý Runspace, Update transactions và tuân thủ an toàn hệ thống theo DESIGN.md trong TechMaster-Deploy.
---

# Quy chuẩn PowerShell, Runspace & Update Transactions

## 1. Tuân thủ an toàn hệ thống (DESIGN.md)
- Mọi script/lệnh sửa cấu hình Windows phải đi theo thứ tự: bảo mật trước nhất → rủi ro thấp nhất → phạm vi hẹp nhất → có sao lưu/hoàn tác trước khi ghi đè.
- Cấm tuyệt đối các lệnh tắt Windows Update/bản vá, bật tài khoản Guest, tắt Firewall/Defender/UAC hoặc ép cài driver không chữ ký.

## 2. Chuẩn mã hóa & Tương thích Windows PowerShell 5.1
- Mọi file `.ps1` tạo mới hoặc chỉnh sửa bắt buộc lưu định dạng **UTF-8 có BOM** và xuống dòng **LF** để tránh lỗi ký tự tiếng Việt trên PowerShell 5.1.
- Luôn truyền `-NonInteractive`, đặt `$ConfirmPreference = 'None'` và `$ProgressPreference = 'SilentlyContinue'` khi gọi từ C# để không bao giờ treo tiến trình nền.

## 3. Quản lý Runspace & Update Transactions (Trọng tâm fix CI)
- Mọi tác vụ chạy PowerShell từ WPF phải chạy bất đồng bộ (`async/await`), có `CancellationToken`, timeout rõ ràng và giải phóng (`Dispose()`) `Runspace` / pipeline trong khối `finally` ngay cả khi lỗi hoặc hủy.
- Tách biệt logic thực thi PowerShell và giao dịch cập nhật (Update transactions) thành các service độc lập khỏi code-behind XAML để dễ kiểm thử và tái sử dụng cho `TechMaster Pro`.
