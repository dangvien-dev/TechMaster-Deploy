# NON-AUTHORITATIVE / PREVIEW — Projection

**Không phải ledger. Không phải bằng chứng thực thi generator.**

Các tệp trong thư mục này (`project.py`, `Projected-*.tsv`) được lập trước khi Founder cho phép chạy PowerShell 7.6.0, bằng Python áp luật R5 lên hàng AST của `R4/Candidates.tsv`. Chúng không parse lại source, không chứng minh AST R5, không dùng để PASS F-02, F-03, LL-LAN-006 hay LL-LAN-007, và không được sao vào thư mục ledger R5.

Ledger authoritative chỉ là năm tệp do `audit.py` sinh bằng PowerShell 7.6.0 trên execution commit, kèm bằng chứng trong [Execution-Evidence](../README.md). Logic F-02 trong `project.py` là phương pháp `git grep` cũ, đã bị thay bằng caller inventory AST.

`project.py` gọi API của `audit.py` tại commit `8aa284e`; nó không tương thích và không được chạy với generator hiện hành.
