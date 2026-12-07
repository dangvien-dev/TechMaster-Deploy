# TechMaster Deploy — Navigation Prototype R4

**Standalone WPF prototype only.** This is an isolated mock UI artifact, not product code.

## Source and run

Source of truth: `_architect/prototype/navigation-r4/Run-Prototype.ps1`.

Encoding is UTF-8 with BOM and LF line endings. Run on Windows PowerShell 5.1:

```powershell
powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File .\Run-Prototype.ps1
```

No Administrator required. No modules, network access, Registry writes or system operations. Task buttons are mock-only.

## Included behavior

- Sidebar groups and horizontal task tabs.
- `More` dropdown for overflowed tabs and horizontal mouse-wheel scrolling.
- Per-group selected-tab memory for the current app session.
- Diagnostics group has eight mock tasks rendered in a Card Grid.
- Overview and Update groups have no tab strip.

## R4 issue — recorded for correction

R4 currently chooses two columns whenever the reported content width is at least 500 DIP. At 539 DIP it therefore chooses two columns. Founder screenshots show card clipping at both 539 DIP and 1,013 DIP.

The diagnostic line reports viewport width and assigned grid width; it does not verify the final arranged right edge of each card. A displayed width is not proof that all cards fit.

This issue belongs to the prototype implementation only. Product `App/MainWindow.xml` at baseline `7bc31b999bb8cc7df000487438cf1ce0315a4585` has no Card Grid / UniformGrid implementation. No product feature is approved.

## Manual validation after correction

- 539 DIP and 1,013 DIP viewport widths.
- Immediately below and above the computed two-column threshold.
- Live resize in both directions without restarting.
- Windows display scaling 100% and 150%.
- Confirm every card's arranged right edge is inside the content viewport.
- Confirm tab overflow, mouse-wheel scrolling, per-group tab memory and mock-only task actions remain unchanged.

## Evidence status

Founder screenshots are REPORTED runtime evidence. Source inspection confirms the 500-DIP breakpoint and diagnostics limitation. Windows runtime behavior after correction remains unverified until Founder supplies a new run on the exact source revision.
