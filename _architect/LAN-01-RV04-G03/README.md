# LAN-01 / PR #22 final audit + RV04 design — bàn giao Architect

Lead Developer: Claude Code. Người nhận: Architect (ChatGPT). Thẩm quyền phê duyệt: Founder. Baseline main: `1b50a026707c017a3aaadfe8709ba1008d1f9144`. Version `2.2.31.0` (không đổi).

| Revision | Directive | Ngày |
|---|---|---|
| Rev 00 | ARCHITECT DIRECTIVE — NEXT ACTION, PR #22 / LAN-01 / RV03-G03 / RV04 (Giai đoạn A–C) | 02/12/2026 |
| **Rev 01** | ARCHITECT REVIEW DIRECTIVE — PR #33 / RV04 REVISION 01 (R1–R5) | 02/12/2026 |

Trạng thái hiện tại:

- **G-03 vẫn OPEN.** L157 vẫn UNVERIFIED (chỉ phân tích source).
- Không sửa production, `version.txt`, `update-source.json`, handoff canonical, PR #22.
- Không chạy harness G-03/RV04. Gate 0 chưa mở. NEXT ARCH-02 không đổi.
- Sau bàn giao này Lead dừng, chờ Architect review.

## Bàn giao

| # | Hạng mục | Tệp |
|---|---|---|
| 1 | Báo cáo audit PR #22 (Rev 00, không đổi ở Rev 01) | [PR22-FINAL-AUDIT.md](PR22-FINAL-AUDIT.md) |
| 2 | Danh sách blocker PR #22 | [PR22-FINAL-AUDIT.md §A6](PR22-FINAL-AUDIT.md#a6-blocker-còn-lại-của-pr-22) |
| 3 | Bộ đặc tả RV04 (Rev 01) | [Spec](RV04-REMEDIATION-SPEC.md) · [Test matrix](RV04-TEST-MATRIX.md) · [Acceptance](RV04-ACCEPTANCE.md) · [Implementation plan](RV04-IMPLEMENTATION-PLAN.md) · [Recurrence](RV04-RECURRENCE.md) |
| 4 | SHA-256 manifest | [SHA256SUMS.txt](SHA256SUMS.txt), xem mục "Manifest" |
| 5 | Commit SHA và CI | Mục "Commit và CI" |

## Rev 01 — thay đổi và lý do

| Tệp | Thay đổi | Lý do (mục directive) |
|---|---|---|
| `RV04-REMEDIATION-SPEC.md` | Thêm §1.2 (`Receive-DeployWork` là owner cleanup duy nhất, các điểm có thể ném). Thêm §2.4: bảng RC-A…RC-F (Receive thành công; ném trước EndInvoke; EndInvoke ném; Dispose ném; Stop ném; reporter/notice ném), mỗi ca ghi `Job`, số lần Receive, owner dispose, timer, control, kết quả hiển thị. Thêm S-5 (`Stop()` trước `Job=$null`). Viết lại §3: pha của tick, commit point `Detach`, hành vi outer catch trước/sau detach. RQ-05/RQ-10/RQ-14 làm rõ; thêm RQ-15 (`ReceiveOutcome`, không tuyên bố cleanup), RQ-16 (tick thừa thử `Stop()`). §6 cập nhật phác thảo. §9 cập nhật D-1…D-6 | R1, R2, R3 |
| `RV04-TEST-MATRIX.md` | Proxy work/timer fixture (gọi `Receive-DeployWork` production không sửa). A17–A20 (`ReceiveOutcome`, không tuyên bố cleanup, `Orphan`, không Receive/Dispose ngoài owner). §3 phân loại baseline RED-B / RED-I / GUARD / N/A kèm mức tin cậy. Thêm RC-01…RC-06, SC-05a/b, SC-07, SC-08. RG-05 không còn thêm test CI (D-4 OPEN). Tổng 30 kịch bản | R1, R2, R4 |
| `RV04-ACCEPTANCE.md` | G0-3 dựa trên RED-B/GUARD. AC-06 (Receive/cleanup), AC-07 (outer guard), AC-15 (không tuyên bố cleanup sai), AC-22 (baseline red). §3 thêm điều kiện FAIL. §5 bảng truy vết RQ → test → assertion → AC cho 16 RQ | R1, R2, R4 |
| `RV04-IMPLEMENTATION-PLAN.md` | P2 thêm proxy; P7 không làm test CI (D-4 OPEN); P8 không bump version khi chưa có Founder approval (D-5); rủi ro mới (double-dispose, tuyên bố cleanup sai, proxy timer, kỳ vọng red sai); số lượt chạy mới | R3, R4 |
| `RV04-RECURRENCE.md` | §2 kiểm nhất quán (R4); §3 thêm cột S-5 cho 6 timer; §4 O-1 (L155) giữ candidate/out-of-scope, thêm O-2, O-3; §5 nêu rõ không thêm LL-LAN-008 vào Lessons/Rules/Checklist | R4, R5 |
| `README.md` | Viết lại cho Rev 01 | Mục 3 của directive |
| `SHA256SUMS.txt` | Tính lại cho toàn bộ tệp trong thư mục | R5 |
| `PR22-FINAL-AUDIT.md` | **Không đổi** | Ngoài phạm vi Rev 01 |

## Quyết định

| ID | Nội dung | Trạng thái |
|---|---|---|
| D-1 | Tiếp tục thử vẽ tiến độ sau lỗi IN-FLIGHT, chỉ giới hạn thông báo | Tiếp nhận (định hướng review) |
| D-2 | Ghi chú lỗi FINAL là ghi chú phụ; bảo toàn Message/Kind/log path | Tiếp nhận |
| D-3 | Không ghi logger dùng chung | Tiếp nhận |
| D-4 | Test tick trong CI: chờ review khả năng chạy WPF Dispatcher thực tế trên CI | **OPEN** |
| D-5 | Không bump version khi chưa có Founder approval | Tiếp nhận |
| D-6 | L155 ngoài RV04, ghi O-1 riêng | Tiếp nhận |
| Gate 0 (G0-1/G0-2) | Duyệt spec / chỉ thị triển khai | **OPEN**, chưa mở |
| PR #22 B-1…B-5 | Cho phép cập nhật nhánh PR #22 | **OPEN** (không thuộc Rev 01) |

Các quyết định "tiếp nhận" là định hướng review, **không** phải quyền triển khai production.

## Test và kiểm tra

| Hạng mục | Đã chạy? | Kết quả / lý do |
|---|---|---|
| Harness G-03 / RV04 (runtime) | **Không** | Directive cấm; harness RV04 chưa tồn tại |
| Test production (`Test-WpfRuntime`, `Test-DefaultsWpf`, `Test-DesignRules`, `Build-UpdateIndex -Check`) | **Không chạy riêng** | Không đổi `App/` hay XAML; CI của PR tự chạy workflow trên head |
| Kiểm chéo ID giữa Spec ↔ Test ↔ Acceptance ↔ Plan | **Có** (Lead, Linux, bash/grep) | Mọi test ID dùng trong 4 tài liệu đều được định nghĩa (36 test), mọi `A01–A20` và `AC-xx` được định nghĩa, 16/16 RQ có dòng truy vết. Lệnh ở mục bên dưới |
| Kiểm nhất quán nội dung (L157 không runtime-confirmed, G-03 không closed, CI không thay runtime) | **Có** (đọc lại + `grep`) | PASS, xem [RECURRENCE §2](RV04-RECURRENCE.md#2-kiểm-tính-nhất-quán-spec--test--acceptance--plan-r4) |

Lệnh kiểm chéo (chạy trong `_architect/LAN-01-RV04-G03/`, Linux bash, GNU grep):

```bash
T=RV04-TEST-MATRIX.md; defs=$(grep -oE '^\| RV04-[A-Z]{2}-[0-9]{2}[ab]?' $T | sed 's/| RV04-//' | sort -u); for f in RV04-ACCEPTANCE.md RV04-IMPLEMENTATION-PLAN.md RV04-REMEDIATION-SPEC.md RV04-RECURRENCE.md; do for id in $(grep -oE '\b(IF|FN|RC|SC|RG)-[0-9]{2}[ab]?\b' $f | sort -u); do echo "$defs" | grep -qx "$id" || echo "$f: undefined test $id"; done; done; for a in $(grep -ohE '\bA[0-9]{2}\b' RV04-*.md | sort -u); do grep -qE "^\| $a \|" $T || echo "undefined assertion $a"; done; for r in $(seq -w 1 16); do grep -qE "^\| RQ-$r \|" RV04-ACCEPTANCE.md || echo "RQ-$r missing trace"; done; for a in $(grep -ohE '\bAC-[0-9]{2}\b' RV04-*.md README.md | sort -u); do grep -qE "^\| $a \|" RV04-ACCEPTANCE.md || echo "undefined $a"; done
```

Kết quả: không dòng nào được in ra (0 lỗi).

## Manifest

- `SHA256SUMS.txt` phủ **mọi** tệp trong thư mục trừ chính nó (7 tệp). Giá trị hash nằm trong tệp đó, không chép vào README để tránh tham chiếu vòng.
- Tạo bằng `sha256sum $(ls | grep -v '^SHA256SUMS.txt$' | sort) > SHA256SUMS.txt`.
- Kiểm bằng `sha256sum -c SHA256SUMS.txt` và so danh sách tệp thực tế với danh sách trong manifest. Môi trường: session cloud Linux, GNU coreutils `sha256sum`, trên commit chứa Rev 01.
- Kết quả: 7/7 OK, không thiếu, không thừa.
- SHA-256 của chính `SHA256SUMS.txt` được ghi trong mô tả PR #33, vì ghi vào tệp trong thư mục sẽ làm đổi manifest.

## Commit và CI

| Head | Nội dung | CI `Windows WPF validation` |
|---|---|---|
| `3adc5f8baf28e953283ee997d3a5c9ffffabc77b` | Rev 00 | Run [46941251951](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/46941251951): `wpf` success, `sync-index` skipped |
| Commit Rev 01 | Rev 01 (tệp này) | Ghi trong mô tả PR #33 sau khi push. Commit chứa tệp này không thể tự ghi SHA của chính nó |

CI của PR này chỉ kiểm thay đổi tài liệu và workflow chung. **Không** phải bằng chứng runtime cho G-03 hay RV04.
