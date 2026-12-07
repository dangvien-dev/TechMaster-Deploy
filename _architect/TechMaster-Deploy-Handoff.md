# TechMaster Deploy — Current Handoff

**Updated:** 07/12/2026  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** `26c814f` (merge PR #63, Phase 2 Prototype); version `2.2.33.0`. CI baseline run #375 PASS.
- **Open PRs:** chỉ #65, Phase 3 (Issue #64, MEDIUM, Draft). Allowlist 5 file theo Founder amendment A* trong Issue #64.
- **Phase 3:** đã triển khai IA phương án C trong `App/MainWindow.xml`, `App/QuickGuide.md`, `-Section` của `btnCloneHelp`.
- **Evidence tại `ee4f55b`:**
  - CI run #376 (`47745575911`): FAIL đúng một bước `Build-UpdateIndex.ps1 -Check` (index chưa tái sinh); các bước trước đó PASS, gồm `Test-Wpf`, `Test-Info`, `Test-InfoEntryPoints`, `Test-DesignRules`, `Test-LogoPreview`.
  - STATIC_SOURCE: 70 `Bind-Click` giữ nguyên; `x:Name` chỉ bỏ `tabWindows`, thêm `tabSupport`.
- **Chưa xong:** `update-source.json` (cloud không có PowerShell; Founder tái sinh trên Windows PowerShell 5.1); AC06 (100% / 150%, 820×460) và AC08 (Windows VM) chưa kiểm chứng.
- **Backlog:** tên menu cũ còn trong `PrinterConnect.Core.ps1`, `PrinterConnectWindow.xml`, `Overview.UI.ps1` (ngoài allowlist). Riêng B03: `Remove-PrinterPort -Name` thiếu `-ComputerName` trả lỗi 1801 trên một máy kỹ thuật.

## NEXT

1. Founder chạy block tái sinh `update-source.json`; xác nhận CI PASS trên head mới.
2. Kiểm tra AC06 / AC08 trên Windows VM.
3. Architect review (tối đa 2 vòng). Merge cần Founder phê duyệt riêng.

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. Maximum two open PRs; handoff stays within one page and is updated in the relevant work PR. No direct commit to main; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
