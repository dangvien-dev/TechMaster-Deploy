# Work Item — Navigation Prototype R4 Card Grid correction

**Status:** PROPOSED — Founder approval required before prototype edits.
**Risk:** LOW — isolated mock UI; no product code or system operations.
**Baseline:** `main` = `7bc31b999bb8cc7df000487438cf1ce0315a4585` (PR #65 merged); version `2.2.33.0`.
**Purpose:** Correct and preserve the standalone Navigation Prototype R4 only. This is not a product bug fix and does not propose adding Card Grid to TechMaster Deploy.

## Finding — source verified

- `App/MainWindow.xml` at baseline `7bc31b9` contains no `UniformGrid`, `CardGrid` or Card Grid implementation. It uses existing `WrapPanel` content layouts. Therefore the reported two-column clipping is not present in the current product Main Window source.
- The two-column implementation exists in the standalone R4 prototype archive: `_architect/prototype/navigation-r4/Navigation-Prototype-R4.zip`, specifically `Run-Prototype.ps1` functions `Update-CardGridLayout` and `Show-Content`.
- R4 selects two columns with a hard-coded `$available -ge 500` breakpoint, then assigns `$script:cardGrid.Width = $available`. The 539-DIP screenshot therefore selects two columns. Founder screenshots show clipped cards at both 539 DIP and 1,013 DIP.
- The diagnostics line reports `ContentScroller.ViewportWidth` and the assigned grid width; it does not measure the final arranged right edge of each card. Thus it can display a plausible width while failing to prove that all cards fit. The screenshot is REPORTED runtime evidence; the code path and absence of product Card Grid are SOURCE_VERIFIED. Do not claim a fully proven WPF layout root cause beyond these facts.

## Scope lock — prototype only

**Allowlist:**
1. `_architect/prototype/navigation-r4/Navigation-Prototype-R4.zip` — standalone prototype source/artifact; Lead may replace it with the corrected R4 archive.
2. `_architect/prototype/navigation-r4/README.md` — prototype runbook and evidence status.

**Explicitly excluded:**
- All product files, including `App/MainWindow.xml`, `App/Wpf.Runtime.ps1`, `App/Test-Wpf.ps1`, `App/Test-DesignRules.ps1` and `update-source.json`.
- `DESIGN.md`, event handlers, navigation routing, business logic, Update Engine, Worker Runspace, security mechanisms, system settings and release metadata.
- Any implementation of a new two-column/Card Grid feature in the product.

`App/Wpf.Runtime.ps1` is not required: the prototype is self-contained and owns its mock WPF layout. No shared runtime styling or product window is involved. If a future product feature is desired, it must be a separate work item with new Founder-approved scope, baseline, AC and allowlist.

## Desired outcome

R4 remains a standalone navigation/overflow prototype. Its 8-item Diagnostics group must reflow between one and two columns using the actual available content width and a minimum usable card width, with no horizontal clipping. The diagnostic line must report measured arranged geometry rather than merely echoing the requested grid width.

## Acceptance criteria

- **AC01 — isolated artifact:** only the two allowlisted files change; no product or release files change.
- **AC02 — narrow viewport:** at 539 DIP the grid selects one column; each card's arranged right edge remains within the content viewport (tolerance <= 1 DIP).
- **AC03 — wide viewport:** at 1,013 DIP the layout uses two columns only if both minimum-width cards plus margins/gap fit the measured content viewport; otherwise it safely uses one column. No card or button is clipped.
- **AC04 — responsive reflow:** resizing across the computed threshold updates the column count and arranged widths without changing group or restarting the window.
- **AC05 — honest diagnostics:** show measured viewport width, arranged grid width, column count and the maximum arranged card right edge; do not report assigned width as proof of fit.
- **AC06 — no behavior regression:** sidebar navigation, tab/More behavior, horizontal wheel scrolling and per-group in-session tab memory remain unchanged; all action buttons remain mock-only.
- **AC07 — runtime evidence:** Founder runs on Windows at 100% and 150% DPI, including 539 DIP, 1,013 DIP and widths immediately below/above the calculated breakpoint. Evidence must identify the exact prototype revision and include screenshots/log output.

## Validation and stop conditions

- Static source review and a focused manual/runtime test of the standalone WPF prototype.
- No update-index regeneration or product CI is applicable because no files under `App/` change.
- Stop if the correction requires any path outside the two-file allowlist, shared runtime changes, or product integration. Ask Founder for a separate feature brief instead.
- Do not describe this item as a product defect or a product Card Grid feature.

**Lead handoff:** If Founder approves, correct the prototype's width measurement, breakpoint and diagnostics only within this isolated folder. Report exact artifact SHA and Windows runtime evidence. No product integration is authorized.
