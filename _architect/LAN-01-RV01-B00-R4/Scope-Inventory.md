# LAN-01 / RV01-B00-R4 — Scope Inventory

Audit baseline `47e60088296aad8634c5867e7dbd0b516169dad6`. [Danh mục quản lý phiên bản](Scope-Inventory.tsv) ghi file, Git blob, phương pháp, nhóm kiến trúc và lý do. `Scope.tsv` là bản xuất của generator. Danh mục kế thừa 52 đường dẫn R3 và bổ sung 26 blob cùng ba đích phát hành/host. Tổng cộng 81 mục, gồm 78 blob Git.

- `AST`: 37 script, thêm `App/Defaults.UI.ps1`. Parser giữ ứng viên Apps trong file dùng chung để phân loại theo site.
- `NATIVE`: bốn blob C# từ inventory R3, dùng cùng scanner.
- `BOUNDARY`: 37 blob đọc tại điểm giao, gồm XML, các runtime resource, tài liệu/dữ liệu, workflow, hai fixture Defaults, module bootstrap và các đầu vào hợp đồng. Các module lân cận dừng ở import/entry.
- `RUNTIME`: ba đích không có blob Git tại baseline. Package manifest/launcher EXE được sinh khi phát hành; Windows PowerShell là host.
- [Boundary Exclusions](Boundary-Exclusions.tsv) ghi căn cứ đối với Apps, các feature lân cận, payload và ARCH-02. [R3 Boundary Review](R3-Boundary-Review.tsv) ghi quyết định cho từng site R3.

Các nhóm kiến trúc bổ sung cho sáu category AST. Các entry trong catalog có blob được kiểm trên Git trước khi phân tích. Kiểm completeness dựa vào bằng chứng đường gọi, khởi tạo và hợp đồng trong [Boundary Matrix](Dependency-Boundary-Matrix.md). Số lượng inventory chỉ dùng để báo cáo.
