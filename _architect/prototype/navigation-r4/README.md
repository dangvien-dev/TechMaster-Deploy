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

Confirmed cause: the `SizeChanged` handler read `ViewportWidth` one resize step late, so the fixed grid `Width` kept the previous viewport (for example grid 878 DIP in a 539-DIP viewport). Clipping did not reproduce on group navigation alone.

This issue belongs to the prototype only. No product feature is approved.

## Manual validation after correction

- 539 DIP and 1,013 DIP viewport widths.
- Immediately below and above the computed two-column threshold.
- Live resize in both directions without restarting.
- Windows display scaling 100% and 150%.
- Confirm every card's arranged right edge is inside the content viewport.
- Confirm tab overflow, mouse-wheel scrolling, per-group tab memory and mock-only task actions remain unchanged.

## Evidence status

Founder-run on a real machine, Windows PowerShell 5.1.26100.4768, script source from `19dbca75b6e0fde4aa9fb9e3b75d145a2baca6d7`. This revision changes only this README.

EXECUTION_VERIFIED (REAL_MACHINE), logs in `_verification-output/PR66-cardgrid/`:

| Run | DPI | `9c7958b` | `19dbca7` |
|---|---|---|---|
| `run-20261207-213243.log` | 150% | 4 FAIL | 0 FAIL |
| `run-20261207-213609.log` | 100% | 4 FAIL | 0 FAIL |

Covered: viewport 539, 662, 666 and 1,013 DIP, live resize both ways, card right edges, group navigation and per-group tab memory.

Founder screenshots of the real window at 100%: 538 DIP / 1 column and 772 DIP / 2 columns, no clipping.

Limits:

- The 539 to 1,013 DIP cases resize the window content, not the window; at 1,013 DIP the content is wider than the window, so they prove geometry, not on-screen appearance. The harness screenshots are distorted and are not evidence.
- No real-window screenshot at 150% DPI or at 1,013 DIP.

Founder manual checks on the same script at 100% DPI (555-DIP viewport):

- `More` appears when tabs overflow; choosing the overflowed item selects that tab, scrolls it into view and updates the content. Screenshot, REPORTED.
- A mock task button shows the "not connected" dialog only. Screenshot, REPORTED.
- Horizontal mouse-wheel scrolling on the tab strip works. Founder report, REPORTED.

Backlog (existing R4 behavior, not changed here): the `More` dropdown has no visible label.
