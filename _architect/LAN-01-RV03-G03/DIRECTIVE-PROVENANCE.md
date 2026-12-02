# LAN-01 / RV03-G03 — Nguồn gốc của chỉ thị

Nguyên văn: [DIRECTIVE-as-received.txt](DIRECTIVE-as-received.txt). Không sửa file này.

| Mục | Giá trị |
|---|---|
| Nguồn cung cấp | **Founder**, dán trực tiếp vào phiên của Executor (Claude Code) |
| Tác giả ghi trong văn bản | Architect (ChatGPT). Executor không kiểm chứng được quyền tác giả |
| Executor nhận | 2026-12-02T08:50:12.413Z (15:50 +07:00) |
| Dạng nhận | Một khối dán, không có chữ gõ thêm |
| Link gốc | Không có |
| Mã hóa | UTF-8 không BOM, LF, 7319 byte, không có xuống dòng cuối |
| SHA-256 | `b4a66f056f6e459a2ccb111cdc1bcd2d671ab122cd4d1c6ccfc8465bbdc82f83` |

## Cách lấy

Trích khối dán từ bản ghi phiên cục bộ của Executor (bản ghi không đưa lên repo): bỏ thẻ bao do công cụ thêm, không sửa gì khác. Đọc lại file khớp chuỗi đã trích.

## Mốc thời gian (UTC, ngày 02/12/2026)

| Giờ | Sự kiện | Nguồn |
|---|---|---|
| 08:50:12 | Executor nhận chỉ thị | Bản ghi phiên cục bộ |
| 08:56:14 | Ghi `TEST-PLAN.md` | Bản ghi phiên cục bộ |
| 08:59:42 | Lượt chạy chính thức | Tên thư mục `Evidence/run-20261202T085942Z` |
| 09:22:36 | Commit hồ sơ `fa19dac` | Git (16:22:36 +07:00) |

## Giới hạn của bằng chứng này

- File được thêm vào Git sau khi hồ sơ đã nộp và mở Draft PR. Lịch sử Git không chứng minh chỉ thị có trước khi test; thứ tự trên dựa một phần vào bản ghi cục bộ, không có chữ ký.
- Đây là văn bản sau khi dán, định dạng có thể khác bản gốc của Architect. Nếu hash lệch, đối chiếu theo nội dung.
- Ở mục 1, danh sách giả thuyết bắt đầu từ số 2, không có số 1. Giữ nguyên như đã nhận; H2–H7 trong hồ sơ đánh số theo đó.
- Mục 7 gọi hồ sơ là `LAN-01/RV03/G-03`; thư mục thực tế là `_architect/LAN-01-RV03-G03/`.
