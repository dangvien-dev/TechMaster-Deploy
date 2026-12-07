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

## R4 Card Grid correction

Previous behavior (revision `9c7958b`): two columns from a hard-coded 500-DIP breakpoint, a fixed grid `Width` copied from `ViewportWidth`, and diagnostics that echoed that assigned width. Founder screenshots reported clipping at 539 DIP and 1,013 DIP.

Current behavior:

- The grid has no fixed `Width`; it stretches to the viewport.
- Two columns only when `ContentScroller.ActualWidth - VerticalScrollBarWidth >= 2 * (320 + 12)` = 664 DIP (320 DIP minimum card, 12 DIP card margin). With the vertical scrollbar visible this equals the viewport width.
- Diagnostics are measured after layout: viewport, arranged grid width, scale, columns, maximum card right edge, `OK` / `TRÀN`.

Suspected cause of the clipping: `ViewportWidth` was read before the vertical scrollbar appeared, leaving a stale fixed width. This is source analysis, not yet confirmed at runtime.

This issue belongs to the prototype only. No product feature is approved.

## Manual validation after correction

- 539 DIP and 1,013 DIP viewport widths.
- Immediately below and above the computed two-column threshold.
- Live resize in both directions without restarting.
- Windows display scaling 100% and 150%.
- Confirm every card's arranged right edge is inside the content viewport.
- Confirm tab overflow, mouse-wheel scrolling, per-group tab memory and mock-only task actions remain unchanged.

## Evidence status

Founder screenshots are REPORTED runtime evidence. The correction is SOURCE_VERIFIED only. Windows runtime behavior remains unverified until Founder supplies a run on the exact source revision.
