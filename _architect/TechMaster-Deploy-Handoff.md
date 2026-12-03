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

- PR #39 branch is currently 1 commit behind main after PR #38 merge; Claude must synchronize with current main before product implementation and verify the resulting exact head.
- **LAN Share completion — PR #39 (implementation authorized)** ([link](https://github.com/dangvien-dev/TechMaster-Deploy/pull/39)): HIGH risk because it mutates NTFS/SMB ACL, firewall, Server service and optionally network profiles. Architect specification is in [`_architect/LAN-SHARE-COMPLETION-SPEC.md`](LAN-SHARE-COMPLETION-SPEC.md). Founder confirmed scope and HIGH risk on 03/12/2026; Claude Code is authorized to implement in this PR branch; Architect reviews against frozen acceptance criteria (maximum two rounds); VM snapshot and Founder real-machine validation required. Diagnose printer-share `0x000003eb` only from real logs; no guessed driver/security changes.
- Keep scope to LAN folder sharing and client share connection. Do not reopen stopped LAN-01 audit or broaden into network redesign.

## Founder decisions and boundaries

- **FOUNDER-DECISION-PROCESS-RESET-01:** Founder owns priority, scope/risk approval, acceptance and merge; Claude Code is Lead Developer / Primary Executor; ChatGPT is Architect for MEDIUM/HIGH. No project-wide Phase Gate; risk-based path; maximum two review rounds.
- WIP maximum two open PRs; handoff maximum one page; update it in the relevant PR, not a separate reconciliation PR.
- No direct commit to `main`; no merge without explicit Founder approval. Preserve Windows security: no Everyone/Guest, no Public/Any firewall exposure, no disabling Defender/Firewall/UAC or weakening print security.
