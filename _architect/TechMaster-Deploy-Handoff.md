# Handoff phiên làm việc — TechMaster Deploy

Cập nhật 01/12/2026. Bản checkpoint quản trị trên repo; hồ sơ lịch sử đầy đủ và bằng chứng RV03 vẫn cần đối chiếu trong Project Sources.

## Quyết định hiện hành
FOUNDER_CONFIRMED: ba quyết định CONTEXT-BUDGET-01, AGENT-ALLOCATION-01, AGENT-RECOVERY-01 theo [AGENT-GOVERNANCE.md](AGENT-GOVERNANCE.md). Đọc cùng [SKILL.md](SKILL.md) khi bootstrap. Claude Code là Lead Developer và Primary Executor; ChatGPT Architect và Independent Reviewer; Antigravity STANDBY; Gemini CLI SUSPENDED. Không giao Gemini batch chính thức. Quyền hạn ARCH-SCOPE-01 giữ nguyên.

## ARCH-GOV-02 — Founder approved
NEXT quản trị: review PR tối ưu context, CI và Founder merge approval. Template đã thêm; quy tắc tĩnh tách khỏi checkpoint. Historical directive audit BLOCKED: chưa truy xuất được nội dung RV03-B01-DIRECTIVE.md và các chỉ thị cũ; không kết luận mức giảm token. Project Instructions chưa thay trực tiếp. Sau nghiệm thu quản trị, quay lại NEXT RV03-B01 ở trên; HOLD.

Bằng chứng tại checkpoint ARCH-GOV-02: PR #14 CI PASS. CI ARCH-GOV-02 tại checkpoint chưa xác minh.

## Bootstrap và quản lý bài học

FOUNDER_CONFIRMED: [FOUNDER-DECISION-LAN-LESSONS-01](AGENT-GOVERNANCE.md#founder-decision-lan-lessons-01). Đọc [bài học](LESSONS_LEARNED.md), [quy tắc](PROCESS_RULES.md) và [checklist](PREVENTION_CHECKLIST.md) từ repository. Dùng Project Sources để bootstrap và truy xuất hồ sơ lịch sử. Ba bản lịch sử mang cùng tên trong Project Sources vẫn cần đối chiếu. Lưu recurrence check theo đúng head và dẫn bằng chứng trong handoff.

FOUNDER_CONFIRMED: [FOUNDER-DECISION-LAN-LESSONS-02](AGENT-GOVERNANCE.md#founder-decision-lan-lessons-02). Áp dụng LL-LAN-006 / PR-LAN-006 / PC-LAN-006 khi kiểm kê dependency; nguồn review R2 của PR #17, B00-R01 còn OPEN. Không thay đổi audit baseline hay NEXT của ARCH-02; checkpoint LAN mới nhất xem PR #17.

FOUNDER_CONFIRMED: [FOUNDER-DECISION-LAN-LESSONS-03](AGENT-GOVERNANCE.md#founder-decision-lan-lessons-03). Áp dụng LL-LAN-007 / PR-LAN-007 / PC-LAN-007 trước khi giao và nghiệm thu inventory dependency. LAN-01 R3 tái tạo ledger theo báo cáo độc lập (REPORTED trong phiên cập nhật governance); B00-R01 vẫn OPEN, NEXT R4 hoàn thiện Dependency Boundary Matrix theo quyết định Architect. Xác minh head mới nhất PR #17; không mở B01 và không đổi baseline/NEXT ARCH-02. Phase Gate HOLD.

## LAN-01 / RV01-B00 — NEXT

Architect kiểm diff, CI đúng head R1 và bằng chứng từng finding B00-R01–R04, rồi ghi quyết định nghiệm thu riêng. Xem [checkpoint R1 ghim theo head](https://github.com/dangvien-dev/TechMaster-Deploy/blob/35d050988826380a5777ae359567c0fcad04b02d/_architect/TechMaster-Deploy-Handoff.md#b00-r1--hồ-sơ-xử-lý-finding) và xác minh head mới nhất của [Draft PR #17](https://github.com/dangvien-dev/TechMaster-Deploy/pull/17) khi tiếp tục. Phase Gate HOLD. B01–B08 chưa mở. ARCH-02 tiếp tục theo baseline và NEXT riêng bên dưới.

## Trạng thái
- Stabilization; Phase Gate HOLD; ARCH-02 RV03-B01 chưa nghiệm thu. NEXT: đối chiếu checkpoint mới nhất, hồ sơ ba lần FAIL và đình chỉ, bằng chứng B01 TC-06B; xác định phần còn thiếu để giao Claude. Không mở B02.
- Baseline audit: 057b1ff264302adad25b31d7224727870318d85e. Main xác minh trước ARCH-GOV-02: 47e60088296aad8634c5867e7dbd0b516169dad6 (PR #14 merged; head 979711ef335315d09abd9f90a3992dad34e79b0a; PR CI 46497380632 SUCCESS; post-merge CI UNVERIFIED). Main trước PR #14: e6ec2a6f404e8ce321635f589d39b40704782dcc. So sánh GitHub cho thấy chỉ thêm GEMINI.md; không thay đổi production. Không tự đổi baseline audit.
- Version 2.2.31.0. PR #12 merged tại baseline audit; head c88cd14e2fe93746f05776ff719b3de508902c39; CI PR 46349407151 success. CI main hiện tại UNVERIFIED.
- RV01: RV01-01 Stale Manifest / Snapshot Consistency HIGH; RV01-02 Manifest Completeness HIGH; RV01-03 Generator Integrity MEDIUM; đều OPEN theo hồ sơ kế thừa.
- RV02: hồ sơ ghi 12 ca, 5 đạt, 6 lệch kỳ vọng, 1 lệch mô phỏng. TC-03 stale-blob reuse; TC-06 chỉ đường tải 404; TC-06B biến thể local. TC-12 fixture, chuỗi Actions lỗi UNVERIFIED. SHA-256 3/3 chưa kiểm chứng độc lập.
- RV03-B00-R1 ACCEPTED documents only, 1/8 batch; khai báo thực thi Gemini REPORTED. Founder báo ba FAIL và đình chỉ; hồ sơ chi tiết chưa đối chiếu. Không tự nghiệm thu B01.
- ARCH-08 DEFERRED, ngoài phạm vi.

## Hồ sơ lịch sử — truy xuất theo nhu cầu, không nạp mặc định
ARCH-02-RV01.md, ARCH-02-RV02.md, ARCH-02-RV02-Test-Evidence-Matrix.md, ARCH-02-RV02-Finding-Resolution-Matrix.md, ARCH-02-RV02-ADDENDUM.md, RV03-CHECKPOINT.md, RV03-TEST-MATRIX.md, RV03-B01-DIRECTIVE.md và báo cáo B01 mới nhất. Không giả định các tài liệu này đã có trên repo. Giữ FOUNDER-DECISION-CONTINUOUS-IMPROVEMENT-01.

## Backlog kế thừa
ARCH-01 MERGED (PR #12); ARCH-02 OPEN; ARCH-03 OPEN Worker Runspace Lifecycle; ARCH-05/06/07 RESOLVED version/encoding/Git exit code; ARCH-08 DEFERRED concurrent push race; ARCH-09/10 RESOLVED index PR/CHANGELOG; ARCH-11 DEFERRED rollback Bump-Version; ARCH-12 MERGED (PR #11); ARCH-13 RESOLVED metadata; ARCH-14 OPEN fixture hồi quy Bump-Version; ARCH-15 DEFERRED negative metadata tests.

## Ràng buộc và bằng chứng
Windows PowerShell 5.1, WPF/STA, UTF-8 BOM + LF; DESIGN.md, RELEASING.md, metadata và index gates. Không sửa lõi, commit main hoặc merge thiếu phê duyệt. Phân biệt SOURCE_VERIFIED, EXECUTION_VERIFIED, INHERITED, REPORTED, UNVERIFIED và FOUNDER_CONFIRMED. CI xanh không nâng Phase Gate.
PR #11 head 1d3c0fa537a6249922c9415928bcaa9b5e6c1587; merge f266002e641fe930aac647e1812778ac206f4295; CI 46347616826. PR #12 CI main lịch sử 46352225664; sync job 141628706279 theo hồ sơ kế thừa.
Thư mục _architect nằm ngoài whitelist updater theo source Assert-DeployPath và Build-UpdateIndex.ps1; chưa chạy gate trên nhánh tài liệu.
