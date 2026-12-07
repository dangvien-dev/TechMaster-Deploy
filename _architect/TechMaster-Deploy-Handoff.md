# TechMaster Deploy — Current Handoff

**Updated:** 07/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** 4d052aec9b7a7a0f4c6a4cc9f5bcc15fa2fcc6a7; version 2.2.33.0. Governance PR #60 is merged.
- **Open PRs:** #59 B03 IP Printer Setup (HIGH, Draft); mock/CI evidence only. Windows 11 VM and real IP-printer validation remain outstanding with Founder. #61 Main Window menu audit và IA Phase 1 (documentation only): Founder duyệt merge ngày 07/12/2026; sau khi merge chỉ còn #59 mở.
- **Closed:** Issue #56 B01 timing-test stability follow-up is completed; it is not NEXT.
- **Founder-prioritized work:** Tái cấu trúc cửa sổ chính. PR #61 ghi nhận kiểm kê nguồn và định hướng IA Phase 1; chỉ thay đổi tài liệu, không sửa XAML hoặc hành vi sản phẩm.
- **Founder decision on PR #61:** Chấp nhận định hướng IA; UltraViewer Diagnostic thuộc Chẩn đoán & Sửa lỗi, UltraViewer Reset thuộc Clone & Triển khai. Founder đã phê duyệt Phase 2 — Prototype (Issue #62) ngày 07/12/2026.

## NEXT

- Architect review prototype Issue #62 (nhánh `claude/menu-ia-phase2-prototype-62`, commit `64a708a`, chưa mở PR); Founder quyết định nghiệm thu.
- Preserve B03's outstanding Windows VM/real-printer validation and existing PR scope; do not merge without separate Founder approval.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; handoff stays within one page and is updated in the relevant work PR. No direct commit to main; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
