# TechMaster Deploy — Current Handoff

**Updated:** 17/12/2026 (Office Rescue lines: 19/12/2026).  
**Authority:** Root [CLAUDE.md](../CLAUDE.md) is the sole operating rulebook. This file is a concise status/NEXT snapshot; newer GitHub PR, commit and CI state takes precedence.

## Current state

- **Repository snapshot at PR #90 base:** `main` = `ccb6c0f7a8d474a4f7b9a828b3ad939322e7d403`; `version.txt` = `2.2.33.0`. PR #90 carries this handoff reconciliation; resolve any newer main/PR state directly from GitHub.
- **Governance / verification:** PR #83 and PR #87 (FOUNDER-TEST-01) are merged. Issue #86 remains OPEN; do not infer issue closure from PR #87 merge.
- **B05:** Issue #72 and B05-R2-01 Issue #74 are closed; PR #73 (`f2ec210`) and PR #76 (`c339844`) merged. Accepted B05 limitations remain in their original records.
- **B04 — Shared Printer (Issue #77, HIGH):** PR #78 merged (`ff4b03d`). AC05/AC06 field evidence remains DEFERRED (server spooler RPC unreachable; owner Founder).
- **B04-F1 (Issue #88, HIGH):** PR #89 is **MERGED** at `c78a6021eaa7a9a705b0495768bd71ccef0a6ea9` (squash merge, 16/12/2026). Founder explicitly accepted the named residual limits and authorized merge. Issue #88 remains OPEN.
  - **Founder-run field evidence** at `7f49979`, REAL_MACHINE ([PR evidence](https://github.com/dangvien-dev/TechMaster-Deploy/pull/89#issuecomment-7775590941)): F0, F1, F2, F4, F5-ABSENT-AUTH-CLEANUP and F7 runner package = PASS. F3 runner result = INCONCLUSIVE; isolated C3 rerun after share-permission fix = PASS by transcript, without runner manifest. F5 full Apply on Absent = DEFERRED. F6 Unknown = NOT RUN (mock/CI only). Do not aggregate these into a single field PASS.
  - **Environment boundary:** client and server roles were on the same machine (`DANGVIEN`); this is not separate remote-server validation. Check-then-connect TOCTOU race remains.
  - **CI:** PR-head Windows WPF run `49834439703` succeeded on PR head `af0002a9587870a3404b54169195d820a2da15dc`. Post-merge Windows WPF run `49836051709` succeeded on merge SHA `c78a6021eaa7a9a705b0495768bd71ccef0a6ea9` ([run](https://github.com/dangvien-dev/TechMaster-Deploy/actions/runs/49836051709)). This CI result does not upgrade deferred/unrun SMB field scenarios.
- **B04 residual backlog:** F2 (`0x709` text after RPC query failure; Issue #81); O1 (print/share credentials for one server replace each other); mock-only 2401/2404, `0x11b`, `0x3eb`; `0x00000bcb` root cause unverified.
- **Office Rescue Phase 1 (Issue #82, MEDIUM):** PR #85 is OPEN / Draft and waits for Founder decisions; read its exact head and CI from the PR (the evidence below is at `77b6dfd`; later commits are documentation only). Both Architect review rounds are used (no R3). R1 (2×P1 + 2×P2) fixed. R2 P2 (TOCTOU between the ancestor reparse check and the later path open) is **not closed**: a re-check right after the read drops the result (UNKNOWN, no hash, nothing parsed) when the path became a link or cannot be re-checked — detection only, **not race-free**.
  - **Founder accepted (17/12/2026):** the named TOCTOU residual for Phase 1, and the Founder laptop as substitute for the Windows VM (`REAL_MACHINE`, not `WINDOWS_VM`).
  - **Evidence at `77b6dfd`:** CI run `49943334549` success (Windows PowerShell 5.1; Office Rescue 278, Test-Wpf 422, Test-DesignRules 1423, Test-DeployActions 8). Founder-run OR1-VM lần 4 on 19/12/2026: PASS exit 0, same counts, real diagnosis `CLEAN`, source unchanged, first real Office-installed read ([PR evidence](https://github.com/dangvien-dev/TechMaster-Deploy/pull/85#issuecomment-7857101917)).
  - **Not accepted / not exercised:** OneDrive / cloud-reparse `NOT RUN`; manual UI step at this head not reported; real macro-enabled or legacy `.doc` / `.xls`, a real Defender detection and running Word / Excel not exercised on a real machine; low observation: an add-in without a `LoadBehavior` value prints blank. Merge is not authorized. No version bump.
  - **Follow-up (not scoped, no issue):** handle-based no-follow open needs native interop and a Founder-approved brief, allowlist and Issue #82 §7.3 change; it is not part of PR #85.
- **Issue #94 (Update UI, HIGH tạm thời):** triển khai trong Draft PR (nhánh `feature/issue-94-inline-update-ui`, baseline `main` `1dfb449`). Founder chọn phương án A: Header gọn + trang Cập nhật hiển thị inline Check/History/RollbackInfo (qua `Invoke-DeployUpdateTask`, chỉ đọc). Tải/Chuẩn bị/Apply/Rollback vẫn ở tiến trình `Update-App.ps1` (frozen) vì Apply phải đóng app và Update-App không nhận payload đã chuẩn bị: AC1/AC4 chỉ đạt một phần. Chưa có CI/VM; chưa Software Verified.
- **Other open issue:** Issue #86 remains OPEN although PR #87 is merged. Preserve its issue state until explicitly resolved.
- **Architect Playbook:** B04-F1 lessons are added in PR #90 alongside this handoff reconciliation. Lessons are prospective and proportionate; they do not create a universal evidence gate or retroactively alter B04-F1 acceptance.

## NEXT

1. Office Rescue Phase 1 (PR #85): Founder decides whether to accept or schedule the `NOT RUN` / not-exercised items and the `LoadBehavior` observation, then separately authorizes Ready for review and merge. Do not infer acceptance or merge approval from this handoff.
2. Keep Issue #88 and Issue #86 open until their remaining tracking/closure requirements are explicitly resolved; do not infer closure from merged PRs.
3. For B04-F1, preserve the accepted residual obligations as recorded above; do not claim remote-server validation, F5 full Apply, F6 Unknown or TOCTOU elimination.
4. PR #90 is the focused documentation change carrying the B04-F1 Architect lessons and this handoff reconciliation. Its merge state and resulting main SHA must be verified directly from GitHub.

5. Issue #94 (scope A hiện tại, PR #96): Architect review vòng 2 (R1 cleanup khi đóng cửa sổ đã sửa); Founder VM/DPI. Ý tưởng NGOÀI scope, chỉ khi Founder duyệt allowlist riêng: mở rộng `App/Update-App.ps1` để Tải/Chuẩn bị inline (nhận payload chuẩn bị sẵn, tự xác minh lại trước Apply).

## Boundaries

Founder owns priority, scope/risk, acceptance and merge. Claude Code is Lead Developer / Primary Executor. ChatGPT is Architect for approved architecture, reviews and documentation. No fixed repository-wide PR cap; coordinate WIP by dependencies, scope overlap, ownership, CI and review capacity. Update this handoff in the relevant work PR, not a standalone reconciliation PR. No direct commit to `main`; no merge without explicit Founder approval. Preserve DESIGN.md and Windows security invariants.
