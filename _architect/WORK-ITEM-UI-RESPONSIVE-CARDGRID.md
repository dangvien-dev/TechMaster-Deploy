# Work Item — Navigation Prototype R4 Card Grid correction

**Status:** PROPOSED — Founder approval required before prototype edits.
**Risk:** LOW — isolated mock UI; no product code or system operations.
**Baseline:** `main` = `7bc31b999bb8cc7df000487438cf1ce0315a4585` (PR #65 merged); version `2.2.33.0`.
**Purpose:** Correct and preserve standalone Navigation Prototype R4 only. This is not a product bug fix and does not add Card Grid to TechMaster Deploy.

## Finding — source verified

- Product `App/MainWindow.xml` at baseline `7bc31b9` contains no `UniformGrid`, `CardGrid` or Card Grid implementation.
- The two-column implementation is in `_architect/prototype/navigation-r4/Run-Prototype.ps1`, functions `Update-CardGridLayout` and `Show-Content`.
- R4 uses a hard-coded `$available -ge 500` breakpoint and assigns `$script:cardGrid.Width = $available`. The 539-DIP screenshot therefore selects two columns.
- Diagnostics report `ContentScroller.ViewportWidth` and assigned grid width; they do not measure the final arranged right edge of each card. Founder screenshots are REPORTED runtime evidence; source findings and absence of product Card Grid are SOURCE_VERIFIED.

## Scope lock — prototype only

**Allowlist:**
1. `_architect/prototype/navigation-r4/Run-Prototype.ps1` — standalone source text; UTF-8 BOM, LF.
2. `_architect/prototype/navigation-r4/README.md` — runbook and evidence status.

**AC01 — isolated source:** only these two files may change; no archive, product, test, release or other files change. The PowerShell source must remain UTF-8 with BOM and LF line endings.

**Explicitly excluded:** all product files including `App/MainWindow.xml`, `App/Wpf.Runtime.ps1`, product tests and `update-source.json`; `DESIGN.md`; business logic, Update Engine, Worker Runspace, security mechanisms, system settings and release metadata; any product Card Grid implementation.

`App/Wpf.Runtime.ps1` is not required: this prototype is self-contained and does not use the product runtime. A future product Card Grid requires a separate Founder-approved feature brief, baseline, allowlist and AC.

## Desired outcome

The 8-item Diagnostics group reflows between one and two columns using actual available content width and minimum usable card width, with no horizontal clipping. Diagnostics report measured arranged geometry, not merely requested width.

## Acceptance criteria

- **AC02 — narrow viewport:** at 539 DIP the grid selects one column; each card's arranged right edge remains within the content viewport (tolerance <= 1 DIP).
- **AC03 — wide viewport:** at 1,013 DIP the layout uses two columns only if both minimum-width cards plus margins/gap fit the measured viewport; otherwise it safely uses one column. No card or button is clipped.
- **AC04 — responsive reflow:** resizing across the computed threshold updates column count and arranged widths without changing group or restarting.
- **AC05 — honest diagnostics:** show measured viewport width, arranged grid width, column count and maximum arranged card right edge.
- **AC06 — no behavior regression:** sidebar navigation, tab/More behavior, horizontal wheel scrolling and per-group in-session tab memory remain unchanged; all actions remain mock-only.
- **AC07 — runtime evidence:** Founder runs on Windows at 100% and 150% DPI, including 539 DIP, 1,013 DIP and widths immediately below/above the calculated breakpoint. Evidence identifies exact source revision and includes screenshots/log output.

## Validation and stop conditions

- Static source review and focused manual/runtime test of the standalone WPF prototype.
- No update-index regeneration or product CI applies because no files under `App/` change.
- Stop if correction requires any path outside the two-file allowlist, shared runtime changes or product integration. Seek separate Founder approval.
- Do not describe this as a product defect or product feature.

**Lead handoff:** After Founder approval, correct width measurement, breakpoint and diagnostics only within the two-file allowlist. Report exact source SHA and Windows runtime evidence. No product integration is authorized.
