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

- **LAN Share completion — PR #39: Founder accepted; merge authorized (04/12/2026).** HIGH-risk host-side Batch 1 only. Architect reviewed the four narrow P1 corrections at HEAD `7a31bb6ff9e9d2a68c92f030e41e473a4e70b2df`: NTFS explicit Deny/inherited/unrelated ACE preservation; complete firewall-filter verification; exact NTFS ACE and SMB principal ownership checks for mutate-then-throw rollback; Description / FolderEnumerationMode share drift guard.
- **Verification evidence:** CI run [#47185084892](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/47185084892) completed Success (Windows WPF validation; `App/Test-LanShare.ps1`, `App/Build-UpdateIndex.ps1 -Check`, Windows application build all succeeded). Founder explicitly confirms VM snapshot validation and internal-machine validation were run. Detailed before/after logs and snapshot identifiers were not attached to this handoff; record this as Founder confirmation, not independently inspected evidence.
- **Merge gate:** Founder accepted the work and explicitly instructed Architect to merge PR #39 on 04/12/2026. Merge only the reviewed HEAD above; do not merge if the head changes before merge.
- **After merge:** verify merge commit, main branch state and post-merge CI; then record the final merge SHA and release state here. No version bump or release is authorized by this acceptance.
- **Not started / not authorized:** Batch 2 (Client Connect), WPF integration and printer `0x000003eb` diagnosis/changes. No network/IP redesign. These require separate Founder approval.
- Host-side LAN folder sharing only; Client Connect excluded from this Batch 1 narrow remediation. Do not reopen stopped LAN-01 audit or broaden scope.

## Founder decisions and boundaries

- **FOUNDER-DECISION-PROCESS-RESET-01:** Founder owns priority, scope/risk approval, acceptance and merge; Claude Code is Lead Developer / Primary Executor; ChatGPT is Architect for MEDIUM/HIGH. No project-wide Phase Gate; risk-based path; maximum two review rounds.
- WIP maximum two open PRs; handoff maximum one page; update it in the relevant PR, not a separate reconciliation PR.
- No direct commit to `main`; no merge without explicit Founder approval. Preserve Windows security: no Everyone/Guest, no Public/Any firewall exposure, no disabling Defender/Firewall/UAC or weakening print security.
