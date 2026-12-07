# TechMaster Deploy — Current Handoff

**Updated:** 07/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** 4d052aec9b7a7a0f4c6a4cc9f5bcc15fa2fcc6a7; version 2.2.33.0. Governance PR #60 is merged.
- **Open PRs:** #59 B03 IP Printer Setup (HIGH, Draft; xem mục B03). #61 Main Window menu audit và IA Phase 1 (documentation only): Founder duyệt merge ngày 07/12/2026; sau khi merge chỉ còn #59 mở.
- **Closed:** Issue #56 B01 timing-test stability follow-up is completed; it is not NEXT.
- **Founder-prioritized work:** Tái cấu trúc cửa sổ chính. PR #61 ghi nhận kiểm kê nguồn và định hướng IA Phase 1; chỉ thay đổi tài liệu, không sửa XAML hoặc hành vi sản phẩm.
- **Founder decision on PR #61:** Chấp nhận định hướng IA; UltraViewer Diagnostic thuộc Chẩn đoán & Sửa lỗi, UltraViewer Reset thuộc Clone & Triển khai. Founder đã phê duyệt Phase 2 — Prototype (Issue #62) ngày 07/12/2026.

## B03 IP Printer Setup (Issue #57, PR #59, HIGH, Draft)

- **Scope (AC01-AC09):** tạo cổng Standard TCP/IP RAW + hàng đợi cho máy in có cổng LAN riêng bằng driver đã đăng ký trong Print Spooler (`Get-PrinterDriver`); không cài/stage driver (B05), không quét LAN, không SMB/RPC, không Registry/Firewall, không đổi Worker Runspace. Preflight trước mọi thay đổi, đọc lại Spooler, rollback chỉ cổng do lần chạy tạo và chỉ khi không queue nào dùng.
- **Review:** Round 1 (F01 Protocol/SNMP, F02 log isolation, F03 ẩn thư mục INF ở IP mode) đã sửa. Round 3 do Founder cho phép, chỉ B03-R2-F01: chuẩn hoá Protocol RAW/1 và LPR/2, từ chối giá trị khác (`5592e4a`). Không còn vòng review nào.
- **Evidence:** mock 305 + WPF 55 assertions; VM 10/10 trên `1824176`; máy in thật 192.168.1.201 6/6 hai lần, đã in test page; đọc Protocol thật = `RAW` (`MSFT_TcpIpPrinterPort`); reuse cổng RAW ngoài 5/5 trên `af117b9`. CI xanh run 47729936129 trên `af117b9`.
- **Quan sát (backlog đề xuất, ngoài scope):** `Remove-PrinterPort -Name` không kèm `-ComputerName` báo lỗi 1801 trên máy kỹ thuật; Founder quyết định có xử lý không.
- **Còn lại:** CI trên head mới sau merge main và transcript Windows khớp SHA đó.

## NEXT

- Architect review prototype Issue #62 (nhánh `claude/menu-ia-phase2-prototype-62`, commit `64a708a`, chưa mở PR); Founder quyết định nghiệm thu.
- B03: Architect xác nhận Round 3 sau CI + transcript Windows trên head mới; Founder quyết định nghiệm thu và merge riêng.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; handoff stays within one page and is updated in the relevant work PR. No direct commit to main; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
