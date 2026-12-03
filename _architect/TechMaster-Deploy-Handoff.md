# TechMaster Deploy — Current Handoff

**Updated:** 03/12/2026 

**Authority:** Root [`CLAUDE.md`](../CLAUDE.md) is the sole operating rulebook. This file records current state and NEXT only.

## Current state

- **main:** release **2.2.33.0**, merge commit `22beb0ef`.
- **G-03: DONE**, merged via PR #35; internal-machine test on KY-THUAT passed 4/4.
- **PR #37: MERGED.** WPF single-line input and button-row consistency completed; Founder real-machine validation passed 1,044 assertions / 58 screenshots; post-merge CI passed.
- **PR #36: MERGED.** LAN Share completion plan and WPF sizing plan.
- **PR #38: MERGED** — token-efficient Claude execution rules; merge commit `f7273a2a00b4f4e8a480588faf7d3d07681a0874`.
- **LAN-01 / ARCH-02 audits: STOPPED** by Founder decision. Historical records only; do not restart them.

## NEXT

- **LAN Share completion — PR #39 (DRAFT, implementation authorized)** ([link](https://github.com/dangvien-dev/TechMaster-Deploy/pull/39)): HIGH risk (NTFS/SMB ACL, firewall, Server service, optional network profiles). Spec: [`_architect/LAN-SHARE-COMPLETION-SPEC.md`](LAN-SHARE-COMPLETION-SPEC.md); Founder approved scope and HIGH risk on 03/12/2026.
- **Branch state:** already synchronized with `main` at `f7273a2a` (PR #38 merge) by a non-force merge; it is not behind main. Host-side Batch 1 (transaction journal, reverse rollback, drift guard) is in the branch; Architect review rounds are exhausted.
- **Current work:** Founder-approved narrow remediation of 4 Architect P1 blockers in `App/LanShare.Core.ps1` and `App/Test-LanShare.ps1` only: (A) preserve explicit Deny ACEs, (B) verify real firewall filters before reusing a rule, (C) mutate-then-throw failure injection for NTFS and `ShareCreate`, (D) share Description / FolderEnumerationMode drift guard. Architect then checks the 4 P1 criteria; Founder runs the VM snapshot and internal-machine validation with before/after logs. Unit tests or green CI alone do not accept this work.
- **Not started / not authorized:** Batch 2 (Client Connect), WPF integration, printer `0x000003eb` (needs real Founder logs; no guessed driver/security changes). PR stays Draft and unmerged until Founder approves. The PR description needs a sync to this state.
- Host-side LAN folder sharing only; Client Connect excluded from this Batch 1 narrow remediation. Do not reopen stopped LAN-01 audit or broaden into network redesign.

## Founder decisions and boundaries

- **FOUNDER-DECISION-PROCESS-RESET-01:** Founder owns priority, scope/risk approval, acceptance and merge; Claude Code is Lead Developer / Primary Executor; ChatGPT is Architect for MEDIUM/HIGH. No project-wide Phase Gate; risk-based path; maximum two review rounds.
- WIP maximum two open PRs; handoff maximum one page; update it in the relevant PR, not a separate reconciliation PR.
- No direct commit to `main`; no merge without explicit Founder approval. Preserve Windows security: no Everyone/Guest, no Public/Any firewall exposure, no disabling Defender/Firewall/UAC or weakening print security.
