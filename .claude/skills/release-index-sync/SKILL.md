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
