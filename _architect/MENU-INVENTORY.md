# Menu Inventory — TechMaster Deploy

**Purpose:** source-backed inventory for Main Window navigation restructuring (UX Audit / Phase 1).  
**Baseline:** main 4d052aec9b7a7a0f4c6a4cc9f5bcc15fa2fcc6a7 · version 2.2.33.0  
**Inspected source:** App/MainWindow.xml (e56879a6d44dfb0462e119f7687e78d399cf8461); App/TechMaster-Deploy.ps1 (d7cc22535b0db6a0e9c6fa8bbe03b551ea70dab2); App/Overview.UI.ps1 (129eeceb438474a5a70d11fe75baf263057efa4c); App/Test-DesignRules.ps1 (8a3cb45637663f5bac62e38a2ebbbee5d2ca5d2b); DESIGN.md (e89ad6026461142d873ecf4d26a86336a60b4bae).

## 1. Audit boundary and evidence

- Static-source inventory of Main Window XAML and primary PowerShell wiring. It verifies navigation pages, visible headings/descriptions, named buttons and central click-binding mechanism.
- A button name/label is source-verified; runtime success, exact side effects, external tool availability and rendered layout are not established here.
- The proposed seven groups are target IA, not evidence that every proposed capability exists.
- No XAML, product logic, styles, colors, release metadata or tests were changed.

## 2. Existing shell and navigation

| Element | Source-verified state |
|---|---|
| Main window | WPF; initial size 1160×800 DIP; minimum 820×460 DIP |
| Header | Product/version title, machine summary, Cập nhật, Làm mới |
| Sidebar | 195 DIP; dark background; WPF ListBox |
| Navigation | Selectable ListBoxItem Tag maps to TabItem x:Name through Sync-DeployPage |
| Content | TabControl with custom template displaying selected page |
| Footer | Hướng dẫn nhanh; Liên hệ / góp ý |
| Page count | 10: Tổng quan plus 9 functional pages |

### Current sidebar grouping

| Current group | Entries |
|---|---|
| Ungrouped | Tổng quan |
| CÀI ĐẶT | Cài Windows; Phần mềm; Bản quyền & biên bản |
| CẤU HÌNH | Tuỳ chỉnh Windows; Máy in; Mạng LAN & chia sẻ |
| TRIỂN KHAI | Clone hàng loạt |
| HỖ TRỢ | Chẩn đoán & sửa lỗi; Cập nhật |
| Footer | Hướng dẫn nhanh; Liên hệ / góp ý |

## 3. Existing page inventory

Action IDs below are exact XAML x:Name values. Descriptions summarize visible UI copy and do not assert runtime behavior.

### Tổng quan — tabOverview
- Machine information: computer name, manufacturer/model, Windows, CPU, RAM, system drive, IP, Windows activation and Office.
- Quick actions: refresh/read again, copy machine information, share TechMaster over LAN, copy internet launch command, check updates, Có gì mới?, quick guide.
- IDs: btnOverviewRefresh, btnOverviewCopy, btnOverviewNetworkRun, btnOverviewCopyCommand, goUpdate, btnOverviewChanges, btnOverviewGuide.
- Global header: btnRefresh, headerUpdate.

### Cài Windows — tabWindows
- Windows 11/10 Microsoft download pages and USB creation.
- Run Windows Setup from selected ISO.
- Open official Paint Store page.
- Windows.old cleanup / Disk Cleanup guidance.
- IDs: btnIso11, btnUsb11, btnIso10, btnUsb10, btnWindowsIso, btnPaintStore, btnWindowsOld.

### Phần mềm — tabSoftware
- Office: download to local store, install from store, install directly, open store, remove Office, view log.
- Basic applications: select/install apps, manage app list, view log, WinGet help.
- IDs: bDl, bKho, bNet, bOpenKho, bRemoveOffice, bOfficeLog, btnBasicAppInstall, btnManageApps, btnBasicAppLog, btnBasicAppHelp.

### Bản quyền & biên bản — tabLicense
- Windows/Office activation and portals; generic Windows setup key; temporary Office key cleanup; activation test mode.
- Handover report: supplier identity, logo, export, reset identity/logo, open report folder.
- Confirmation for retail customer and company.
- IDs: btnActivateWindows, btnPortalWindows, btnWindowsSetupKey, btnActivateOffice, btnPortalOffice, bCleanup, btnActivationTest, btnLogo, btnRemoveLogo, btnSaveIdentity, btnExport, btnResetIdentity, btnOpenBB, btnConfirmRetail, btnConfirmCompany.

### Tuỳ chỉnh Windows — tabCustomize
- Date/number format; US keyboard for EVKey; Windows 10-style context menu and Windows 11 restore; default browser/PDF reader.
- IDs: btnFormat, btnKeyboard, btnMenuClassic, btnMenuDefault, btnDefaultApps.

### Máy in — tabPrinter
- Add network printer by IP; connect shared printer; set default printer/A4; remove disconnected printer devices; link to LAN page.
- IDs: btnPrinterIp, btnPrinterShare, btnDefaults, btnPrinterCleanup, goLanFromPrinter.

### Mạng LAN & chia sẻ — tabLan
- Create LAN-only share accounts; share folders; connect shared folders and save credentials for current user; LAN discovery; share TechMaster over LAN; copy internet launch command.
- IDs: btnLanAccounts, btnLanShare, btnLanConnect, btnLanDiscovery, btnNetworkRun, btnLanCopyCommand.

### Clone hàng loạt — tabClone
- Preflight và Sysprep; mở Reinstall; xử lý trùng danh tính máy sau khi clone; đặt lại UltraViewer ID; kiểm tra Desktop và lối tắt chụp ảnh màn hình.
- UltraViewer Reset tiếp tục thuộc nhóm Clone & Triển khai; UltraViewer Diagnostic được Founder quyết định chuyển sang nhóm Chẩn đoán & Sửa lỗi.
- IDs tại baseline nguồn: btnSysprepCheck, btnSysprep, btnReinstall, btnCloneHelp, btnCloneFix, btnUltraReset, btnUltraDiagnostic, btnDesktopPreflight.

### Chẩn đoán & sửa lỗi — tabDiagnostics
- Fix Driver launcher và hướng dẫn; chẩn đoán ứng dụng/antivirus; các thao tác sửa lỗi; kết quả chẩn đoán gần nhất.
- Theo IA đích đã được Founder xác nhận, UltraViewer Diagnostic (ID: btnUltraDiagnostic, hiện còn nằm trong tabClone ở baseline nguồn) sẽ được chuyển vào nhóm Chẩn đoán & Sửa lỗi ở giai đoạn giao diện được phê duyệt.
- IDs tại baseline nguồn: btnDriverFix, btnDriverGuide, btnAvDiagnostic, btnAvRepair, btnAvLastResult.

### Cập nhật — tabUpdate
- Check/install update; install from local file; update history; rollback to previous version; change log.
- IDs: checkUpdate, localUpdate, historyUpdate, rollbackUpdate, changeLogUpdate.

### Global shell actions
- btnQuickGuide: Hướng dẫn nhanh.
- btnContact: Liên hệ / góp ý.
- btnRefresh: refresh machine information.
- headerUpdate: global Cập nhật entry.
- Shared status/notice area and update badge are present.

## 4. Cross-page and placement findings

| Finding | Evidence | IA implication |
|---|---|---|
| Printer page links to LAN page | goLanFromPrinter | Keep a contextual cross-link |
| TechMaster LAN launch appears on Home and LAN | btnOverviewNetworkRun, btnNetworkRun | One canonical workflow under Mạng & Chia sẻ; Home may retain shortcut |
| Update appears in header, Home and Update page | headerUpdate, goUpdate, checkUpdate | One canonical Update page; header action can remain global |
| Fix Driver is general-purpose | btnDriverFix under Diagnostics | Keep under Chẩn đoán & Sửa lỗi, not printer-only |
| UltraViewer Diagnostic hiện nằm trong tabClone ở baseline nguồn | btnUltraDiagnostic | Giữ nguyên sự thật của kiểm kê nguồn; theo quyết định Founder tại PR #61, vị trí IA đích là Chẩn đoán & Sửa lỗi. UltraViewer Reset vẫn ở Clone & Triển khai |
| Date/number formatting exists | btnFormat | No evidence of a full Date & Time/time-zone manager |
| Shared-folder/SMB connection exists | btnLanConnect | No evidence of a NAS-specific connector |
| Printer cleanup exists | btnPrinterCleanup | Do not label as general device cleanup |
| Key actions are inside License page | IDs above | No standalone key manager verified |

## 5. Source-level wiring

- App/TechMaster-Deploy.ps1 loads MainWindow XAML, resolves named controls and binds actions.
- Navigation contract: ListBoxItem.Tag → TabItem x:Name. Preserve this or provide equivalent tested behavior.
- Some quick-link buttons are wired by scanning XAML controls whose names begin with go[A-Z].
- Inventory covers Main Window page entry points, not every dynamic control inside child windows.

## 6. Frozen visual design baseline

All future UI work must follow current DESIGN.md. This inventory does not authorize visual redesign.

- Window background #F3F6FB; white cards, border #DFE7F1, radius 12.
- Primary text #10223F; secondary text #526880.
- Primary button #214674 with white text; secondary #E7EEF8 with #183655.
- Focus #38BDF8; Segoe UI 14; Consolas for commands/code.
- Buttons/input frames radius 8; single-line input frame 40 DIP.
- Preserve CheckBox, ScrollBar, alignment, Notice and window layout rules.
- Do not weaken App/Test-DesignRules.ps1; future XAML changes retain 100% and 150% DPI checks.

## 7. Phase 1 conclusion

The current app has nine functional pages plus Home. This is primarily information-architecture/navigation reorganization, not a greenfield feature build. The new IA must preserve existing entry points, distinguish existing from proposed capabilities and avoid silent scope expansion.
