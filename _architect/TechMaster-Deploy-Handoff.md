# TechMaster Deploy — Current Handoff

**Updated:** 03/12/2026  
**Authority:** Current operating rules are in repository-root [`CLAUDE.md`](../CLAUDE.md). This file records only current work, NEXT and Founder decisions. Commit, PR head and CI history live in Git/GitHub, not here.

## Current state

- Product version on `main`: **2.2.32.0**.
- **G-03: DONE**, merged via PR #35; internal-machine test on KY-THUAT passed 4/4.
- **PR #36: MERGED** — plan for LAN Share completion and WPF input sizing. Merge commit: `2d601f0f76a0f87ac75105a6c6f5adc16ee7f73e`.
- **LAN-01 and ARCH-02 audits: STOPPED** by Founder decision; their records are historical only.

## NEXT

- **UI Input Consistency — Draft PR #37** ([link](https://github.com/dangvien-dev/TechMaster-Deploy/pull/37), branch `fix/ui-input-consistency`). The initial change closes the test gap for missing/duplicate `RoundedClip` wrappers and includes single-line TextBoxes with explicit Height in runtime normalization. Still required before review-ready: inspect/fix all affected XAML wrappers, preserve multiline controls, regenerate and check `update-source.json`, and pass Windows WPF CI at 100%/150% plus visual confirmation on the relevant windows.
- **LAN Share completion** remains queued as a separate MEDIUM/HIGH work item after UI; diagnose printer-share `0x000003eb` from real evidence. No security weakening.

## Founder decisions in force

- **FOUNDER-DECISION-PROCESS-RESET-01 (03/12/2026):** no project-wide Phase Gate; each work item uses LOW/MEDIUM/HIGH risk path; acceptance criteria are frozen before implementation; maximum two review rounds; after round two Founder chooses accept, narrow or cancel.
- Roles: Founder owns scope/risk/merge; Claude Code = Lead Developer + Primary Executor; ChatGPT = Software Architect for MEDIUM/HIGH. Architect does not implement core business logic, Update Engine, Worker Runspace or security mechanisms.
- Evidence is proportionate: relevant CI plus VM/real-machine results and exported logs. No mandatory audit ledgers unless requested or justified by concrete risk.
- WIP maximum two open PRs. Handoff maximum one page. Update handoff within the relevant PR; no separate reconciliation PR.
- Preserve historical records, but do not treat them as current operating authority.

## Boundaries

No direct commit to `main`; no merge without explicit Founder approval. Follow `DESIGN.md`; do not weaken tests. No product version bump for this presentation/test-only work unless scope expands into a release.
