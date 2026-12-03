# TechMaster Deploy — Current Handoff

**Updated:** 03/12/2026  
**Authority:** Current operating rules are in repository-root [`CLAUDE.md`](../CLAUDE.md). This file records only current work, NEXT and Founder decisions. Commit, PR head and CI history live in Git/GitHub, not here.

## Current state

- Product version on `main`: **2.2.32.0**.
- **G-03: DONE**, merged via PR #35; internal-machine test on KY-THUAT passed 4/4.
- **PR #36: MERGED** — plan for LAN Share completion and WPF input sizing. Merge commit: `2d601f0f76a0f87ac75105a6c6f5adc16ee7f73e`.
- **LAN-01 and ARCH-02 audits: STOPPED** by Founder decision; their records are historical only.

## NEXT

- **UI Input Consistency — Draft PR #37** ([link](https://github.com/dangvien-dev/TechMaster-Deploy/pull/37)). Lead completed: the CI failure came from the direct-child assertion not accounting for `Initialize-DeployRoundedBorder`, which re-parents the input as `RoundedClip > Grid > RoundedContent > input` at runtime; the rule now accepts exactly that structure and still rejects any other nesting (loop variable `$input` also renamed); per-input rule moved to `Get-DeployInputFrameProblem` with negative self-checks (unwrapped, nested, double-wrapped, wrong height, multiline out of scope); static XAML inventory found all 51 single-line inputs in 13 windows already correctly wrapped, so no XAML change; `update-source.json` synced. Founder real-machine run (DANGVIEN, PS 5.1) passed the input rules but screenshots showed button rows of unequal height; root cause was the last button inheriting the default bottom margin 8. Added rule (5): buttons on one horizontal StackPanel/WrapPanel line share height and top (proved red in CI, then fixed `Margin="0"` on 5 buttons in MainWindow, PrinterConnectWindow, Master-Preflight, Windows-SetupKey); CI green. Founder re-run on DANGVIEN at `73695c6` (03/12/2026 23:01): Test-DesignRules PASS 1044 assertions, 58 screenshots, Founder confirmed button rows now correct. Remaining: Founder merge approval, Founder decides whether to ship the `Wpf.Runtime.ps1` change as a release (version bump).
- **LAN Share completion** remains queued as a separate MEDIUM/HIGH work item after UI; diagnose printer-share `0x000003eb` from real evidence. No security weakening.

## Founder decisions in force

- **FOUNDER-DECISION-PROCESS-RESET-01 (03/12/2026):** no project-wide Phase Gate; each work item uses LOW/MEDIUM/HIGH risk path; acceptance criteria are frozen before implementation; maximum two review rounds; after round two Founder chooses accept, narrow or cancel.
- Roles: Founder owns scope/risk/merge; Claude Code = Lead Developer + Primary Executor; ChatGPT = Software Architect for MEDIUM/HIGH. Architect does not implement core business logic, Update Engine, Worker Runspace or security mechanisms.
- Evidence is proportionate: relevant CI plus VM/real-machine results and exported logs. No mandatory audit ledgers unless requested or justified by concrete risk.
- WIP maximum two open PRs. Handoff maximum one page. Update handoff within the relevant PR; no separate reconciliation PR.
- Preserve historical records, but do not treat them as current operating authority.

## Boundaries

No direct commit to `main`; no merge without explicit Founder approval. Follow `DESIGN.md`; do not weaken tests. No product version bump for this presentation/test-only work unless scope expands into a release.
