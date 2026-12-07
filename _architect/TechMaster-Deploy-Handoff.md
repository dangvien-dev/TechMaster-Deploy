# TechMaster Deploy — Current Handoff

**Updated:** 07/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** `d5a8260` (merge của PR #59 B03); version `2.2.33.0`. PR #60 và #61 đã merge.
- **Open PRs:** chỉ #63 Phase 2 Prototype (Issue #62, LOW, Draft).
- **B03 (đã merge):** AC01–AC09; Founder nghiệm thu. Evidence trên `b70afcc`: CI run `47734128435` PASS; Founder-run KY-THUAT và máy in thật `192.168.1.201` PASS (`_verification-output/B03-real-printer/real-printer-20261207-100427.txt`).
- **Backlog riêng (không chặn B03):** trên một máy kỹ thuật, `Remove-PrinterPort -Name` thiếu `-ComputerName` trả lỗi 1801; B03 safe-stop và giữ port.
- **Phase 2:** Architect review 2/2 (comment 7470195772) chưa đạt; Founder chỉ thị khắc phục hẹp F01/F02 (comment 7470586519), không mở R3. Allowlist 2 file. Prototype cuối tại `d923ed0`.
- **Evidence F01/F02 tại `62651e2` (cùng prototype):**
  - EXECUTION_VERIFIED (REAL_MACHINE, Founder-run, KY-THUAT, PS 5.1.26100.9818): 150% (`20261207-102202`) và 100% (`20261207-102308`) exit 0; XAML load OK; 57 ảnh mỗi lượt gồm 820×460; 46 lượt kiểm dấu chưa nối; `Test-DesignRules.ps1` 2432 assertion PASS trên bản sao tạm.
  - CI trên exact head: xem PR #63. CI không kiểm tra `_architect/prototype/`.
  - Giới hạn: `RadioButton` không thuộc F01 nên chưa có dấu riêng; viền đứt ô tìm kiếm trên nền tối khó thấy hơn (có nhãn "chưa nối").

## NEXT

- Founder đính kèm 2 `.zip` vào PR #63 và quyết định nghiệm thu / thu hẹp / dừng; merge cần phê duyệt riêng.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; handoff stays within one page and is updated in the relevant work PR. No direct commit to main; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
