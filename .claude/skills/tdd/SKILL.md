---
name: tdd
description: Quy trình Test-Driven Development (Red-Green-Refactor) cho các module logic và script trong TechMaster-Deploy. Dùng khi sửa bug hoặc viết hàm xử lý C#/PowerShell có đầu vào–đầu ra rõ ràng.
---

# Quy trình TDD (Red → Green → Refactor)

## 1. Khi nào dùng TDD
- Sửa bug logic hoặc bug lặp lại (viết test tái hiện lỗi trước).
- Viết hàm/module xử lý độc lập trong `App/*.Core.ps1` hoặc `*.cs` có đầu vào–đầu ra rõ ràng.
- Tái cấu trúc (refactor) logic cũ mà cần giữ nguyên hành vi.

## 2. Khi nào KHÔNG áp dụng máy móc
- Chỉnh giao diện WPF/XAML (`*Window.xml`): ưu tiên tuân thủ `DESIGN.md` và chạy `App/Test-DesignRules.ps1` (không nới test).
- Các đợt **Audit / Evidence Gate** chỉ đọc: tuyệt đối không sửa code sản phẩm hay sửa assertion test hiện hữu.

## 3. Ba bước bắt buộc
1. **Red:** Viết hoặc bổ sung test tái hiện đúng lỗi/yêu cầu. Chạy bộ test tương ứng (`App/Test-*.ps1`) để xác nhận test **FAIL đúng nguyên nhân** trước khi sửa code.
2. **Green:** Chỉ sửa phần mã tối thiểu để test pass. Không nới lỏng assertion, không bỏ test, không sửa lan sang file ngoài allowlist.
3. **Refactor:** Dọn code cho gọn (giữ nguyên chuẩn PowerShell 5.1, UTF-8 có BOM + LF cho `.ps1`, ASCII cho `.cs`), rồi chạy lại bộ test liên quan và xác nhận 100% PASS.
