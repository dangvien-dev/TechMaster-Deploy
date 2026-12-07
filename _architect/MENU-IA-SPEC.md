# Menu IA Specification — TechMaster Deploy

**Status:** Phase 1 proposal for Founder review; not implementation authorization.  
**Baseline:** main 4d052aec9b7a7a0f4c6a4cc9f5bcc15fa2fcc6a7 · version 2.2.33.0  
**Design authority:** DESIGN.md is frozen; no palette or typography change.

## 1. Objective

Reorganize the Main Window so a technician can locate tasks by work domain and understand the next action without memorizing the old page layout. Preserve every source-verified existing function. Do not introduce new business behavior as part of menu restructuring.

## 2. Information architecture

Selected direction: **C — grouped sidebar + task-oriented landing pages + quick-action dashboard + global search entry point.**

### Global shell
1. **Tổng quan** — machine identity/system summary, version/update state, pinned shortcuts and recent work only if their storage mechanisms are separately approved.
2. **Search** — global entry point for task names and aliases; proposed addition, not currently source-verified.
3. **Seven work groups** — canonical destinations below.
4. **Cập nhật** — canonical update page; global header action/badge may remain as shortcut.
5. **Hướng dẫn & Hỗ trợ** — quick guide, Có gì mới?, contact/feedback. Avoid creating duplicate full pages for existing support actions.

### Seven groups and mapping

| Target group | Existing source-verified pages/actions | IA recommendation |
|---|---|---|
| **1. Cài đặt** | Cài Windows; Phần mềm | One group landing page with two task sections: Windows setup and software/Office deployment |
| **2. Bản quyền & Biên bản** | Windows/Office activation, portals, setup/temporary keys, activation test, supplier identity/logo, report export, retail/company confirmation | Preserve current page initially; organize into Kích hoạt and Biên bản/Bàn giao |
| **3. Máy in & Thiết bị** | Add IP printer, shared printer connection, default printer/A4, disconnected printer cleanup; LAN cross-link | Keep printer-specific tasks here; do not absorb general Fix Driver |
| **4. Mạng & Chia sẻ** | Share accounts, folder sharing, shared-folder connection, LAN discovery, TechMaster LAN launch | Organize by Máy chia sẻ / Máy người dùng / Chạy TechMaster qua mạng |
| **5. Cấu hình Windows** | Date/number format, keyboard/EVKey, context menu, default browser/PDF | Preserve current actions; do not imply a full date/time-zone manager |
| **6. Chẩn đoán & Sửa lỗi** | Fix Driver, antivirus/application diagnosis and repair, latest result, UltraViewer Diagnostic | Đặt UltraViewer Diagnostic tại đây vì đây là chức năng kiểm tra/chẩn đoán; không đưa UltraViewer Reset sang nhóm này |
| **7. Clone & Triển khai** | Sysprep preflight/preparation, Reinstall, duplicate identity handling, UltraViewer Reset, Desktop/screenshot preflight | Organize by Trên máy gốc / Sau khi clone; giữ thao tác UltraViewer Reset tại nhóm này |

### Capabilities not verified in inspected source

Do not advertise these as existing tools:
- Standalone Quản lý key page/tool (key actions currently live inside Bản quyền).
- General Dọn thiết bị (verified cleanup is for disconnected printers).
- Standalone Date & Time/time-zone manager (verified action is date/number formatting).
- NAS-specific connector (verified action is shared-folder/SMB connection).
- Global search, favorites, recent-action persistence or workflow automation.

They may be considered separately, but need explicit feature definition, scope and approval.

## 3. Landing-page interaction contract

Each group destination should be task-oriented, not a flat wall of buttons. Each task card should contain:
- **Tên tác vụ:** verb-first, familiar Vietnamese, unambiguous.
- **Mô tả:** one short sentence explaining outcome and relevant precondition.
- **Trạng thái/điều kiện:** only when meaningful; distinguish ready, working, warning, error and informational state.
- **Primary action:** one clear action; secondary/help actions visually subordinate.
- **Result area:** use existing status/Notice conventions; show result and next step without inventing success.
- **Safety:** preserve existing confirmation, preflight, rollback and Windows-security behavior; menu changes must not bypass them.

Use progressive disclosure for infrequent/advanced operations. Do not hide safety-critical preconditions or make destructive actions appear as ordinary quick actions.

## 4. Dashboard contract

Home should prioritize:
1. Current machine identity and system summary.
2. Product version and update state.
3. A small set of high-frequency shortcuts, only if a persistence mechanism is separately approved.
4. Recent tasks only if a reliable, privacy-conscious history mechanism is separately approved.

Avoid duplicating every function already present in the sidebar. TechMaster LAN launch may remain as a contextual shortcut, but the canonical workflow belongs under Mạng & Chia sẻ.

## 5. Search, favorites and recent actions — proposal only

These were requested in the broader UX proposal but are not present in inspected Main Window source.
- Search should index canonical task names and aliases such as IP, A4, Driver, Clone and Share; results navigate to canonical task.
- Favorites should be capped at 5–8 items; do not implement until storage, per-user scope, reset/migration and failure behavior are specified.
- Recent actions should record meaningful user-initiated task starts/completions; define retention, privacy, failure and clear-history behavior before implementation.
- Do not add decorative/inert controls in the prototype. A nonfunctional placeholder must be explicitly labeled as such.

## 6. Navigation and layout principles

- Keep the current dark-sidebar visual language and DESIGN.md tokens; no new palette.
- Sidebar labels concise and stable. Group headings are not selectable; group landing entries are.
- Breadcrumb, if included, must show current group/task and provide a working route to parent.
- Avoid duplicate routes unless a shortcut intentionally points to one canonical destination.
- Selected page must be reflected consistently in sidebar and page heading.
- Preserve ListBoxItem.Tag → TabItem x:Name navigation mapping or replace with equivalent tested behavior.

## 7. Accessibility and responsive behavior

- Preserve keyboard navigation, visible focus, readable contrast and clear selected/hover states.
- Validate at 100% and 150% display scaling.
- Validate existing minimum window size (820×460 DIP), plus reduced-window scenario if shell permits.
- Long labels/descriptions wrap without clipping; sidebar remains navigable when content exceeds available height.
- Do not change design-rule tests to accommodate layout regressions.

## 8. Phase boundaries

| Phase | Authorized output | Out of scope |
|---|---|---|
| **1 — UX Audit** | Source inventory and this IA proposal | XAML, code-behind, colors, new behavior |
| **2 — Prototype** | Prototype layout/XAML for Founder review using existing features only | Production wiring, persistence/search engine, logic changes |
| **3 — Implementation** | Approved navigation and page reorganization | Unapproved feature additions or protected logic |
| **4 — Verification** | Design Rules, CI, DPI/minimum-size and Windows runtime validation | Claiming real-machine validation from static/CI evidence |

## 9. Phase 1 acceptance

- [x] Existing Main Window navigation pages inventoried from source.
- [x] Visible task entry points and button IDs captured.
- [x] Seven target groups mapped to verified functions.
- [x] Missing/unverified capabilities identified rather than invented.
- [x] Existing navigation wiring contract documented.
- [x] DESIGN.md visual/layout rules frozen.
- [x] Founder xác nhận định hướng IA và quyết định đặt UltraViewer Diagnostic trong nhóm Chẩn đoán & Sửa lỗi.
- [ ] Founder phê duyệt riêng Phase 2 — Prototype.

## 10. Recommendation

Proceed to Phase 2 only after Founder reviews this IA. Prototype only verified existing features and unchanged DESIGN.md style. Keep search/favorites/recent actions separately scoped unless Founder explicitly authorizes them.
