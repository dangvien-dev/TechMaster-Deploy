# LAN-01 / RV01-B00-R4 — Dependency Coverage Report

Ngày 01/12/2026 (Asia/Saigon). Audit baseline `47e60088296aad8634c5867e7dbd0b516169dad6`, R3 reviewed head `c92bb8ded28e9227f1e10647d6081240dc375f89`, main `150e7c354e91ae31d90dff78aa4f2bbaf8f4c3a6`. R4 được định danh bằng commit chứa báo cáo này trên [PR #17](https://github.com/dangvien-dev/TechMaster-Deploy/pull/17). R3 được giữ nguyên tại thư mục riêng. Đối chiếu bổ sung view dùng chung dựa trên reviewed R4 head `7d96243f1d413b7591c427b3c8d76e3cd29e7747`.

## Tái tạo

Trong repo có object của baseline và inventory R2, với PowerShell **7.6.0** trên Linux:

```bash
set -e
r4=_architect/LAN-01-RV01-B00-R4
evidence=$(mktemp -d)
python3 "$r4/audit.py" --pwsh /path/to/pwsh-7.6.0 --output "$evidence"
for table in Scope Candidates NativeBindings SharedViewEdges; do
    cmp "$evidence/$table.tsv" "$r4/$table.tsv"
done
```

R4 kiểm catalog có phiên bản, kiểm blob tại baseline và chỉ đưa mục AST vào parser. Parser và scanner native kế thừa R3. R4 tái chạy generator R3 trong thư mục tạm cho ledger native và đối chiếu danh sách native. Parser quét định nghĩa, command, member call, dot-source, import, catch và mã worker literal. Generator fail nếu còn site AST `OUT_OF_SCOPE` chưa có review theo vị trí/đích hoặc review lịch sử không khớp. Logic ở module bootstrap/contract chỉ đọc tại entry, tài nguyên và điểm giao. Các module đó không được thực thi hay quét toàn bộ.

## Kết quả Cloud

| Kiểm tra | Kết quả |
|---|---|
| Danh mục | 81 mục. 78 blob khớp, gồm 37 AST, 37 boundary, 4 native. Ba đích runtime không có blob Git. |
| AST | 5.748 bản ghi: 3.260 command, 1.757 member, 454 definition, 164 catch, 82 dot-source, 22 invoke, 9 import. Có 206 bản ghi trong catch. |
| Category AST | 2.799 INTERNAL, 2.758 EXTERNAL, 83 WINDOWS_CMDLET, 53 OUT_OF_SCOPE, 33 NATIVE_API, 22 DYNAMIC. |
| Nhóm kiến trúc ở các site AST | 4.694 CORE_DEPENDENCY, 244 CONTRACT_DEPENDENCY, 114 BOOTSTRAP_DEPENDENCY, 78 OUT_OF_SCOPE và 618 mốc cấu trúc N/A. |
| Phân loại 74 site loại trừ ở R3 | 3 core, 17 bootstrap, 2 contract, 52 vẫn ngoài phạm vi. R4 cũng ghi riêng các site Apps trong Defaults. Hai cột có mục đích riêng: ví dụ symbol `Open-DeployDefaultAppSettings` là INTERNAL về lexical nhưng OUT_OF_SCOPE về nghiệp vụ. |
| Native | 44 call site, giữ blob và đường khai báo từ R3. Quan hệ với Windows là contract. |
| XAML và source manifest | Đọc XML và kiểm 13 tên control Printer/Cleanup xuất hiện. Đọc JSON baseline, kiểm metadata version `2.2.31.0`, 191 mục có size và Git SHA đúng định dạng và không trùng path khi bỏ phân biệt hoa thường. Các kiểm này chưa chạy loader WPF hay staging Windows. |

Đối chiếu phần view trước đồng bộ governance với reviewed R4 `7d96243`: `Scope.tsv` và `NativeBindings.tsv` khớp từng byte. Số lượng, thứ tự, vị trí và sáu category AST giữ nguyên trong `Candidates.tsv`. Chín site chuyển từ OUT_OF_SCOPE sang CORE_DEPENDENCY; các dòng receive và gọi view có thêm rationale. [Shared View Edges](SharedViewEdges.tsv) bổ sung ba cạnh có đối chiếu với dòng nguồn của baseline, gồm bàn giao snapshot, cập nhật property ngoài tập command AST và propagation tới catch/finally. Hai lần sinh bằng PowerShell 7.6.0 khớp từng byte cho cả bốn ledger.

Đối chiếu lần đồng bộ PR #18/#19 với `e170d1d`: scope khớp từng byte; toàn bộ cạnh, vị trí, category AST và blob được giữ. Mapping thêm cột `matrix_section`; chỉ đổi boundary của definition/catch thành N/A. Xem [recurrence LL-LAN-007](Recurrence-Check.md#ll-lan-007--đối-chiếu-sau-đồng-bộ-governance).

Bổ sung đường lỗi Cleanup trước Receive so với `4694900`: chỉ thay rationale của hai lời gọi tiến độ L150/L157 trong Candidates và thêm một cạnh nguồn ở SharedViewEdges. Scope và NativeBindings khớp từng byte với head trước; số lượng và phân loại AST giữ nguyên. Generator kiểm mốc trước try và điểm đăng ký Dispatcher theo blob baseline. Bốn ledger khớp từng byte qua hai lần chạy bằng PowerShell 7.6.0. Hành vi lỗi trên Windows vẫn UNVERIFIED.

SHA-256 của bộ ledger hiện tại:

```text
e86e9b782d6472e5c4330723379f96aa2efc3a77c2cdd0d40d5a2ab1a2f6bee9  Scope.tsv
563f3bfb5f8e08a4fc8d171b6ae2816d758a28fe25046048d3e129bbe15d6d94  Candidates.tsv
57063ac6c4ca100812da6479f5a4ca1485906efa2b6210843a5bd193d8f97086  NativeBindings.tsv
76b6b54047bdd8a05b7d5aaa0e3cc2f8763d34726f1aac39dc60818141357b74  SharedViewEdges.tsv
```

Coverage theo source nằm trong [Boundary Matrix](Dependency-Boundary-Matrix.md). Việc khớp định nghĩa chỉ chứng minh ứng viên lexical. Điểm chọn đích khi chạy gồm WPF event và FindName, scope worker/fixture, wrapper native, callback progress, payload nâng quyền và EXE/PowerShell. Lỗi thiết bị, quá trình ngắt I/O, race khi đóng window, trường hợp worker khởi chạy nhưng timer lỗi, máy thật và Project Sources gốc vẫn UNVERIFIED. R3 Windows CI là bằng chứng lịch sử cho đúng commit R3; CI R4 theo dõi ở [PR Checks](https://github.com/dangvien-dev/TechMaster-Deploy/pull/17/checks).
