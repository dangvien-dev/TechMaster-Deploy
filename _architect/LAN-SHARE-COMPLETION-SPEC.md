# LAN Share Completion — Approved-Scope Proposal

**Risk:** HIGH — host-side NTFS/SMB ACL, firewall and service mutations.  
**Owner:** Founder (scope/risk/acceptance/merge); Claude Code (implementation); ChatGPT (architecture/review).  
**Status:** Founder approved scope and HIGH risk on 03/12/2026. Claude Code is authorized to implement this frozen scope in this PR branch.

## Objective

Make the existing LAN sharing workflow predictable and recoverable when a multi-step setup fails. Preserve the current secure model: named local accounts, password authentication, least privilege, SMB + NTFS permission agreement, and LAN-only firewall exposure.

## Scope

1. Host-side folder sharing in `App/LanShare.Core.ps1`: preflight, create/update share, NTFS ACL, Server service, firewall rules and optional explicitly selected Private network profiles.
2. Client-side share connection in `App/LanConnect.Core.ps1`: UNC validation, test-before-save Credential Manager flow, desktop shortcut and optional drive mapping. Only fix defects directly required by acceptance tests; do not redesign credential storage.
3. WPF presentation and tests for the above workflows, preserving `DESIGN.md` and 40-DIP input rules.
4. Diagnose printer-share `0x000003eb` only from Founder-provided real logs. Do not infer a root cause or bundle speculative printer-driver changes into the share transaction.

Out of scope: changing business logic outside LAN sharing; Update Engine/Worker Runspace; broad network/IP redesign; changing server-side print security; automatic conversion of Public networks to Private; credential export or password logging; weakening Windows security.

## Required behavior

- Perform all validation and capture a before-state snapshot before the first mutation.
- Record only secrets-free structured evidence: request, preflight, before-state identifiers, each mutation, verification and rollback outcome. Never log passwords, SecureString contents or reusable credential material.
- Apply only the selected user's requested share/NTFS grants. Do not grant Everyone, Guest or anonymous access.
- Keep SMB share ACL and NTFS effective access consistent for each managed account. Preserve unrelated explicit/inherited ACEs and unrelated share principals.
- Firewall rules remain inbound, restricted to LocalSubnet and Private/Domain profiles, for only the required SMB ports. Never broaden to Public or Any.
- Changing a Public network profile is opt-in per selected interface, with clear confirmation; never do it implicitly.
- Do not start or enable LanmanServer, alter firewall or network profile until preflight succeeds and the user has explicitly requested the relevant action.
- Re-read actual Windows state after each completed mutation and at the end. Report partial success distinctly from full success.

## Failure and rollback contract

- Treat the operation as a transaction with a recorded mutation journal. If any required step or postcondition fails, stop forward progress and roll back **only changes made by this invocation**, in reverse order.
- Restore the exact prior DACL for the target folder (including inheritance/protection and explicit ACE state), prior share ACL/configuration, firewall rule state, service start type/running state, and any network profile changed by this invocation.
- Never remove a pre-existing share, firewall rule or account; never overwrite unrelated concurrent changes. Before rollback, compare current state with the state written by this invocation. If drift is detected, do not overwrite it: report a manual-recovery condition and preserve the log.
- If rollback itself fails, return a distinct `RollbackIncomplete`/Attention result with the failed resource and recovery instructions; do not report success.
- If the share already exists for the same folder, update only the explicitly managed principals and preserve all other principals and share settings. A name collision with another folder remains a hard preflight failure.
- Idempotent repeat with identical inputs must not accumulate duplicate ACLs/rules or change unrelated state.

## Frozen acceptance criteria

1. Existing unit/mock tests continue to pass; add failure-injection coverage for failure after each mutation boundary.
2. Real Windows VM test (snapshot available): new share success; update existing share; wrong folder/name collision; invalid/protected folder; insufficient elevation; missing local account; NTFS deny/read/change; firewall already present/disabled; Server service initially stopped/disabled; selected Public profile opt-in and decline path.
3. Inject failures after NTFS, SMB, service, firewall and profile steps. Verify reverse rollback restores the captured before-state exactly when no external drift exists.
4. Inject external drift before rollback. Verify the code refuses to overwrite drift and reports the exact manual-recovery item.
5. Verify no Everyone/Guest/anonymous grant, no Public/Any firewall scope, no password in logs, and no unrelated share/ACL/rule/service/profile change.
6. Client connection: correct/wrong password, 1219 conflict, server/share unavailable, existing credential replacement only after successful test, current-user guard, shortcut/drive mapping failure, no password in logs.
7. WPF smoke at 100%/150%; all single-line inputs remain exactly one RoundedClip frame and 40 DIP; button rows remain aligned.
8. Founder real-machine validation is required before acceptance. CI alone is not sufficient for HIGH-risk system mutations.

## Evidence gate and execution sequence

1. **COMPLETED — Founder confirmed this scope and HIGH risk on 03/12/2026.**
2. Claude Code implements in this PR branch, adds focused tests and reports changed files, test results and limitations.
3. Architect reviews against the frozen criteria (maximum two rounds).
4. Claude/Founder run the specified VM and internal-machine validation with exported logs.
5. Founder decides accept/narrow/cancel and separately approves any merge.

This approval authorizes implementation only within the scope above. It does not authorize scope expansion, release/version bump, acceptance or merge.
