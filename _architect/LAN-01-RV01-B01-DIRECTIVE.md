# LAN-01 / RV01-B01 — Quét và nhận diện LAN

Ngày 01/12/2026 (Asia/Saigon). **B01 OPEN — FOUNDER_CONFIRMED. Phase Gate HOLD.** B00 ACCEPTED ở phạm vi kiểm kê nguồn. B02–B08 chờ phê duyệt riêng.

## Chỉ thị cho Claude Code

**Chế độ AUDIT_ONLY.** Audit baseline `47e60088296aad8634c5867e7dbd0b516169dad6`, phiên bản 2.2.31.0. Dùng worktree cách ly trên đúng SHA và ghi trạng thái Git trước và sau. Đọc quy chế hiện hành trên main `239d74051e342380b0896662a0eed4e098b35edf`. Dùng [B00 §7](LAN-01-RV01-B00.md#b007--phạm-vi-đã-duyệt-của-b01b08) và [Boundary Matrix R4](LAN-01-RV01-B00-R4/Dependency-Boundary-Matrix.md) để truy vết.

**Phạm vi đọc.** LanShare.Core phần profile/IP, PrinterConnect.Core phần probe, các điểm vào WPF của hai đường này và test tương ứng trong inventory B00. Ghi dependency trực tiếp có ảnh hưởng tới kết luận. Báo Architect nếu phải mở rộng phạm vi. Chỉ ghi báo cáo và bằng chứng kiểm toán trong thư mục làm việc riêng. SMB/xác thực, cài máy in, driver và thay đổi cấu hình thuộc batch khác.

1. Lập đường gọi từ WPF tới nơi chọn NIC/profile, lấy địa chỉ/prefix, tạo tập đích, thực hiện probe và hiển thị kết quả. Ghi file/dòng/blob hoặc commit SHA cho từng cạnh và vị trí xử lý lỗi.
2. Xác định hành vi khi một hoặc nhiều NIC hoạt động, prefix thiếu hoặc khác /24, đích phản hồi hoặc không phản hồi ICMP, và probe hết hạn. Báo rõ ICMP có thể phân biệt được những trường hợp nào và đường fallback thực sự tồn tại trong mã.
3. Đối chiếu timeout từng probe và giới hạn toàn thao tác nếu có. Xác minh công việc chạy trên UI hay worker, khi nào UI cập nhật, và hành vi với nhiều đích phản hồi chậm. Chỉ chạy test sẵn có hoặc fixture cô lập trên Windows PowerShell 5.1/WPF STA khi có môi trường. Phép thử mạng chỉ dùng fixture hoặc mạng lab được phép.
4. Nộp ma trận kỳ vọng/quan sát gồm NIC/profile, subnet, ICMP, timeout và khả năng phản hồi của UI. Với phép đã chạy, ghi lệnh, môi trường, SHA và log. Ghi `NOT_EXECUTED` nếu chưa chạy và `UNVERIFIED` cho hành vi runtime thiếu bằng chứng.

**Nghiệm thu.** Mỗi kết luận truy vết được tới SHA, mã nguồn hoặc log phù hợp. Mỗi finding ghi tác động, điều kiện, bằng chứng, owner và tiêu chí nghiệm thu. Báo PASS/FAIL/BLOCKED cùng giới hạn kiểm chứng. Đối chiếu LL-LAN-006/007 với dependency động và cạnh dùng chung. Dừng khi hoàn tất, lệch baseline hoặc gặp blocker. Architect review độc lập trước khi nghiệm thu B01.

## Checkpoint

GitHub xác nhận [PR #17](https://github.com/dangvien-dev/TechMaster-Deploy/pull/17) đã squash merge tại `239d74051e342380b0896662a0eed4e098b35edf`. [CI PR](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/46667684686) và [CI push main](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/46668684260) đều success trên SHA tương ứng. Đồng bộ Project Sources còn pending. B01 đã mở theo phê duyệt Founder và đang chờ bằng chứng. ARCH-02 giữ baseline và NEXT riêng.
