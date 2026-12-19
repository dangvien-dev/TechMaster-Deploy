---
name: ps51-standard
description: Khóa chuẩn cú pháp Windows PowerShell 5.1 và quy tắc encoding cho mọi tệp .ps1, .cs, .xml, .md trong TechMaster-Deploy.
---

# Chuẩn Windows PowerShell 5.1 & Encoding

1. **Tương thích PowerShell 5.1:**
   - Cấm dùng cú pháp chỉ có ở PowerShell 7+: toán tử ba ngôi `?:`, toán tử nối lệnh `&&` / `||`, null-coalescing `??` / `??=`.
   - Không dùng tham số chỉ có ở PS 7+ (như `-Encoding utf8NoBOM` trên `Set-Content` / `Out-File`).
2. **Quy chuẩn Encoding & Xuống dòng:**
   - `.ps1`: **UTF-8 có BOM** + xuống dòng **LF (`\n`)**.
   - `.cs`: **ASCII** thuần.
   - `.xml`, `.md`: **UTF-8 không BOM** + xuống dòng **LF (`\n`)**.
3. **Xuất lệnh terminal an toàn:**
   - Mọi lệnh PowerShell đặt trong fenced code block; đường dẫn có khoảng trắng hoặc URL bọc trong dấu nháy kép `"..."`.
