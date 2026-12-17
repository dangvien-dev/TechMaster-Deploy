# ADR-RG-001: Controlled Release Distribution

- **Status:** Proposed — architecture direction approved for specification; implementation is not authorized by this ADR.
- **Date:** 17/12/2026
- **Owner:** Founder
- **Architect:** ChatGPT
- **Implementation owner:** Claude Code
- **Baseline reviewed:** `main` at `6fe08d976da00e269333f1fad53acbcea07c9005`
- **Current product version:** `2.2.33.0`

## 1. Context

The current updater resolves the public repository's `main` branch. `App/Update.Core.ps1` declares `$script:DeployBranch = 'main'`; the public update path and API fallback validate that branch. `RELEASING.md` describes pushing changes to `main` as the publication step. The `sync-index` workflow regenerates `update-source.json` on `main` after pushes.

Consequently, development integration and user-facing distribution currently share a mutable reference. A merge into `main` can become visible to installed clients without a separate release authorization action. This is the architectural risk addressed here.

The existing updater's integrity and recovery mechanisms are valuable and are not being redesigned by this ADR: Git blob validation, SHA-256 checks, backup, transaction and restore behavior remain invariants.

## 2. Decision direction

Separate development integration from release publication while retaining the current updater until a separately approved compatibility and integration plan is ready.

- `main` remains the development integration branch.
- A dedicated `release` branch is the controlled publication staging/source branch.
- Version tags (for example `v2.2.34.0`) identify published release commits and must be protected against unauthorized creation, movement and deletion.
- A release is publishable only after an authenticated Founder approval bound to the exact source commit and release inputs.
- Merging to `main`, a green CI run, a tag name, or editable JSON metadata alone is never release authorization.
- The production updater source is not changed in RG-01. Existing clients continue using their current source until the Compatibility Bridge has been implemented and verified.

This is a proposed architecture decision record for Founder review. It does not create branches/tags, configure repository protections, publish artifacts, authorize a release or authorize implementation of RG-02–RG-04.

### 2.1 Release authority

| Action | Who may do it | Conditions |
|---|---|---|
| Create a release candidate | Lead Developer or release automation | Selects an exact, tested `source_commit`; publishes nothing. |
| Approve | Founder only | Authenticated action bound to the inputs in section 4. |
| Publish | Dedicated release workflow only | Runs only after it has verified the approval. |
| Revoke | Founder decides; release workflow executes | Recorded in the release record. The existing tag is never moved or reused. |
| Roll back | Founder decides; release workflow executes | Needs its own approval. Publishes known-good content through the same provenance checks. |

The revocation record format and the rollback versioning rule are RG-02 design items. The rollback rule must be checked against how installed clients compare versions and commits.

## 3. Release identities and provenance

The release record must keep these identities distinct:

| Field | Meaning |
|---|---|
| `source_commit` | Exact commit whose source tree was reviewed, tested and approved by the Founder. |
| `release_commit` | Commit on the controlled release branch containing the published payload and its release metadata. |
| `release_version` | Product version represented by the release, validated against the approved release inputs. |
| `manifest_digest` | SHA-256 digest of the canonical release manifest bytes. |

Do not assume `source_commit == release_commit`. Provenance must instead prove that what was published is exactly what was approved.

**Payload definition.** The payload is every path an installed client can consume: every path accepted by `Assert-DeployPath` in `App/Update.Core.ps1` (scripts, XML, C# sources, icons, manifests, documentation, `version.txt` and other metadata), plus any index or release metadata file a client reads. It is not limited to executable binaries. RG-02 must derive the list from the code at the approved SHA.

**Two-phase candidate flow.**

1. **Build the candidate.** From the exact `source_commit`, assemble an immutable candidate: the complete payload, including any generated metadata, and a canonical manifest (UTF-8, stable key and file ordering, one defined serialization) listing `source_commit`, `release_version`, release target, and each path with size, file mode and SHA-256. Compute `manifest_digest` over the exact manifest bytes. Nothing is published.
2. **Approve the candidate.** Founder approval is bound to `source_commit`, `release_version`, release target (branch and tag name), the complete payload identity and the candidate `manifest_digest`.
3. **Publish that candidate.** The workflow publishes exactly the approved bytes. It must not rebuild, regenerate, add, remove or substitute any payload file or manifest input.
4. **Verify the result.** Recompute the payload hashes and `manifest_digest` from `release_commit` and compare them with the approved candidate. Any missing, extra, renamed or differing path fails the release. Record `release_commit` in the release record, linked to the approval; it is not part of the approved manifest.
5. **Invalidate on change.** Any change to the source SHA, version, target, payload or manifest inputs voids the approval and requires a new candidate and approval.

Git blob IDs may be retained as supplementary provenance, but must not be confused with SHA-256 content digests. The manifest does not contain its own digest; the digest is kept in a detached record.

## 4. Authenticated Founder authorization

A field such as `approved_by: Founder` in a JSON file is not proof of authorization. The release workflow must consume an authenticated GitHub action and independently verify the actor and the exact approved inputs.

The implementation design must evaluate these mechanisms:

1. **GitHub Environment required reviewers**, only if verified as available and enforceable for this repository's plan, visibility and configuration. Approval must be recorded by GitHub and the workflow must show the candidate `manifest_digest` to the reviewer before approval and re-check it, with the source SHA and release inputs, after approval.
2. **Fallback if Environment protection is unavailable:** an authenticated Founder review/approval on a dedicated release-request PR or equivalent protected GitHub review action. The release-request PR must contain the candidate manifest, so the approved head SHA covers `source_commit`, version, target and every payload hash. The workflow must verify the approving identity, that exact head SHA, the candidate `manifest_digest` and that no new commit or input change occurred after approval. GitHub does not let a pull request author approve their own pull request, so a release-request PR must be opened by an identity other than the Founder's.

Under either mechanism, automation and AI agents must not hold the Founder's token, session or other credential. If an approval cannot be told apart from an automated action taken with the Founder's identity, it is not valid and nothing is published.

A workflow dispatch by itself, a Claude-authored comment, a self-authored JSON field, a label, or a green CI status is not sufficient. The allowlisted Founder identity and the repository's actual enforcement capabilities must be established before implementation. If the workflow cannot prove authorization or SHA binding, it must fail closed and publish nothing.

The invalidation rule in section 3, step 5 applies to both mechanisms.

## 5. Development and release workflow separation

### Development path

- Developers and normal CI integrate into `main`.
- The existing `sync-index` behavior may continue to maintain the development index on `main`.
- Development workflows must not have credentials or permissions capable of publishing to the production release source or creating/moving protected release tags.
- CI success on `main` proves only the checks it actually ran; it does not authorize distribution.

### Release path

- A separate, manually initiated release workflow consumes an explicitly selected source SHA.
- It builds and tests the immutable candidate, then stops for approval (section 3, steps 1–2).
- After verifying the approval, it publishes exactly that candidate to the controlled `release` branch and creates the protected version tag (section 3, steps 3–4).
- Only the release workflow receives the minimum write permissions needed for the release branch and tag operation. Prefer a narrowly scoped GitHub App or equivalent short-lived credential; do not reuse a broad development token.
- The release workflow must not accept arbitrary artifact or manifest content that bypasses source-SHA verification.
- Failure at any stage must leave the currently published release unchanged. Partial publication must be detectable and safely retried or rolled back without silently moving an existing tag.

Exact workflow triggers, permissions, concurrency, branch protection/rulesets, tag protection, artifact retention and rollback mechanics are RG-02 design/implementation work, not this documentation-only PR.

## 6. `sync-index` boundary

The existing `sync-index` workflow is a critical trust boundary. Its main-branch synchronization may update the development index, but it must never write to the production release branch, release manifest or protected version tags.

The release path must independently generate and validate the release manifest from the approved source SHA. It must not promote the mutable `main` index by copying it without re-verifying every published payload file against the approved source.

Observed at the baseline: `.github/workflows/windows-smoke.yml` grants `contents: write` at workflow level, so it applies to every job, including pull request runs (subject to the limits GitHub places on fork PR tokens). Its `sync-index` job commits `update-source.json` and pushes directly to `main`. Changing this is out of scope for RG-01.

RG-02 must inspect the actual workflow YAML and token permissions, including any inherited `GITHUB_TOKEN` permissions, reusable workflows and actions. Do not assume branch-name separation alone prevents a workflow from writing to the release source.

## 7. Compatibility Bridge — P0 prerequisite

Existing installed versions currently resolve `main`. They cannot be assumed to understand the new `release` branch or a release manifest.

Therefore:

- Do not change `$script:DeployBranch`, public update source selection, API fallback validation or production index semantics in RG-01, RG-02 or RG-03.
- Do not move, repurpose or stop maintaining the current `main` update path until an explicit compatibility transition has been designed and verified.
- The bridge (RG-03) must first deliver a release-aware capability through a path that existing installed versions can consume safely, without changing which source they select. That delivery is itself a distribution under section 7.1.
- During the bridge window, everything updater-visible on `main` is distributed to legacy clients. The policy in section 7.1 is mandatory.
- Define how legacy versions, bridge-capable versions, offline clients, failed migrations and rollback are handled. Do not assume telemetry or universal adoption unless an actual mechanism exists.
- Test against a real existing installed version and preserve its ability to update and recover. Mock-only proof is insufficient for the compatibility claim.

Compatibility Bridge is P0: production source switching is blocked until the bridge's acceptance criteria and real installed-version validation are complete and Founder-approved.

### 7.1 Migration-window policy (invariant)

**Legacy-visible paths** are every path in the payload definition of section 3, plus `update-source.json`. Excluding a file from the index is not enough: the updater's API fallback reads the repository tree of `main` directly.

While any installed legacy client can consume `main`, apply all of the following:

1. **Distribution-only changes.** A change to any legacy-visible path may reach `main` only as a distribution to users. It must be release-equivalent, tested and explicitly approved by the Founder for legacy distribution on the exact PR head SHA. The merged bytes of every changed legacy-visible path must equal the bytes on that approved head.
2. **Freeze all other payload.** Development-only or otherwise unapproved changes to legacy-visible paths must remain on feature branches. A PR that mixes such content with an approved distribution is not eligible to merge.
3. **Index must be part of the approved candidate.** Whenever a PR changes any legacy-visible payload path other than `update-source.json`, that same PR must include the corresponding generated `update-source.json`. The Lead Developer must regenerate it from the PR candidate and run `App/Build-UpdateIndex.ps1 -Check`; the check must pass before Founder approval. The index and payload are therefore covered together by one exact PR head SHA. A standalone or post-merge index update is not an independently approved distribution. A passing `-Check` alone does not guarantee a no-op: `-Check` compares index fields and ignores JSON formatting and entry order, while `sync-index` commits any byte difference. The committed index must therefore be byte-identical to the output of `App/Build-UpdateIndex.ps1` under Windows PowerShell 5.1 (not PowerShell 7 and not hand-patched), and the approved PR head must be up to date with `main` when it is merged. If `main` moves first, regenerate the index and obtain a new approval.
4. **Post-merge sync must be a no-op.** For an approved distribution, the post-merge `sync-index` operation is expected to find no index difference and must not create a bot commit. If index generation would change `update-source.json`, the operation must fail closed: do not commit or push the new index, do not treat the changed index as approved, and require reconciliation on a new candidate followed by fresh Founder approval bound to its exact PR head. No approval is inherited from the earlier PR.
5. **Changes outside the legacy-visible set** (for example `_architect/`, `.github/`, `.claude/`) follow normal rules, provided they do not alter updater behavior or the effective legacy-visible payload through another path.

**Interim enforcement limitation:** this ADR changes policy only; it does not modify the existing workflow. At the reviewed baseline, `sync-index` can create and push an index commit on `main`. Until RG-02 implements and validates fail-closed behavior, the Lead Developer must ensure before merge that the approved candidate already contains the correct generated index and that the post-merge sync is expected to be a no-op. If the existing job nevertheless creates a bot commit, treat that as a policy breach / unapproved distribution, stop further legacy-visible merges, and reconcile the resulting main state before any further distribution. Do not describe the current workflow as technically enforcing this invariant.

**Owner:** Founder approves each distribution and any exception. The Lead Developer lists every legacy-visible path touched, generates and validates the index in the same PR, and confirms the post-merge no-op expectation. The Architect checks the exact candidate and evidence.

**Effective:** when the Founder accepts and merges this ADR. **Enforcement:** procedural until RG-02; RG-02 must add a required check on a protected `main` that verifies the approval-bound candidate and index, and must change `sync-index` to fail closed rather than create an unapproved post-merge index commit.

**Exit:** the policy does not expire by date or by a version count. It ends only by a recorded Founder decision made after (a) the bridge is validated on a real installed version and RG-04 is accepted, and (b) a verified measure ensures legacy clients can no longer consume unapproved content from `main`. RG-03 must design that measure. Until then, legacy-visible paths on `main` stay under rules 1–5.

## 8. Staged delivery

| Stage | Scope | Gate |
|---|---|---|
| RG-01 | This ADR and release governance specification | Documentation review and Founder acceptance |
| RG-02 | Release Gate CI, workflow isolation, authenticated approval enforcement, protected refs and provenance checks | Separate approved brief; no updater source switch |
| RG-03 | Compatibility Bridge: additive, backward-compatible ability to understand and validate release metadata. The default source and source-selection behavior stay as they are (`main`) | Separate approved brief; existing-version migration and rollback tests |
| RG-04 | Production source-selection switch to the approved release source | Separate approved brief and Founder approval; only after RG-02 and RG-03 acceptance |

No stage is automatically authorized by approval or merge of this ADR. Each requires its own locked scope, baseline, file allowlist, risk classification, measurable acceptance criteria and validation plan under root `CLAUDE.md` §10.1.

### 8.1 RG-02 acceptance criteria: least privilege

The RG-02 brief must include, and its validation must prove, at least:

1. Every workflow defaults to read-only permissions at workflow level.
2. Write scopes are granted only on the specific jobs that need them, with only the scopes they need.
3. The effective `GITHUB_TOKEN` permissions of every job are audited, including reusable workflows and third-party actions.
4. The `release` branch and version tags are protected separately (branch protection or rulesets). A different branch name is not a security boundary.
5. A negative test shows that PR validation cannot publish, or create, move or delete protected release refs.

## 9. Invariants and non-goals

Preserve the current updater's:
- Git blob and SHA-256 integrity validation;
- backup and transactional update behavior;
- restore/rollback behavior and failure reporting;
- public-repository no-token read path, unless a separately approved design demonstrates a necessary change.

This ADR does not:
- implement or alter updater code;
- change the current production update source;
- configure GitHub protections or workflows;
- create release branches or tags;
- bump `version.txt`;
- publish a release;
- authorize a merge or any later stage.

## 10. Risks and open decisions

1. **GitHub enforcement capability:** Environment required reviewers and tag/branch ruleset capabilities must be verified for this public repository and its plan. If unavailable, select and test an authenticated fallback before RG-02.
2. **Founder identity binding:** define the canonical GitHub account identity and a protected allowlist/configuration method. Do not infer it from display names or PR authorship.
3. **Legacy client population:** no adoption/telemetry mechanism has been established in this ADR. Define a conservative migration completion criterion without assuming all clients have upgraded.
4. **Main branch during migration:** because legacy clients consume `main`, the temporary policy for updater-visible files is a release-safety requirement, not an optional process note.
5. **Payload scope:** define exactly which paths are executable/published and whether generated launchers or release packages are part of the manifest. Reuse the current updater allowlist only after reviewing its actual behavior.

### 10.1 Verification status (17/12/2026)

| Item | Status |
|---|---|
| Repository is public and owned by an organization | Verified through the GitHub REST API |
| `main` is not protected; no `release` branch exists | Verified through the GitHub REST API (evidence below) |
| Repository rulesets list is empty | Verified through the GitHub REST API (evidence below) |
| Required reviewers are offered for public repositories | Stated in GitHub Docs; not tested on this repository |
| Organization plan; Environments configuration | Unresolved |
| Identity used by automation and AI agents | Unresolved |

Until the unresolved items are settled, no release may rely on them.

Evidence, retrieved 2026-12-17T04:28:28Z by Claude Code. It is a point-in-time reading and must be re-checked before use.

| Endpoint (`repos/dangvien-dev/TechMaster-Deploy/…`) | Response (relevant fields) |
|---|---|
| `GET branches/main` | `"protected": false`, `"protection": {"enabled": false, "required_status_checks": {"enforcement_level": "off"}}`, `commit.sha` = `6fe08d976da00e269333f1fad53acbcea07c9005` |
| `GET rulesets` | `[]` |
| `GET branches/release` | HTTP 404, `"Branch not found"` |

## 11. Acceptance criteria for this ADR

- The development/release trust boundary and the meaning of merge versus release are explicit.
- Founder authorization is an authenticated GitHub action bound to the exact source SHA and all release inputs; JSON self-assertion is explicitly rejected.
- Development `sync-index` cannot publish to the production release source; RG-02 is tasked to inspect actual workflow permissions.
- `source_commit`, `release_commit`, `release_version` and `manifest_digest` are distinct and their provenance relationship is verifiable.
- Payload equivalence (every updater-consumed path) is verified file-by-file against one approved candidate manifest digest.
- Compatibility Bridge is P0 and blocks updater source switching; the legacy `main` behavior and migration-window risk are explicit.
- GitHub plan/enforcement assumptions are either verified or clearly left open with a fail-closed fallback requirement.
- No product code, updater, CI/CD, release metadata, branch protection, production branch or tag is changed by this ADR.

## 12. References inspected

- Root `CLAUDE.md` — operating authority and approval/scope rules.
- `_architect/TechMaster-Deploy-Handoff.md` — canonical NEXT and repository status.
- `.claude/skills/techmaster-deploy-architect/SKILL.md` — supporting Architect playbook.
- `.claude/skills/release-index-sync/SKILL.md` — index generation and `sync-index` behavior.
- `RELEASING.md` — current publication procedure.
- `App/Update.Core.ps1` — current updater repository/branch selection and integrity/transaction behavior.
- `App/Build-UpdateIndex.ps1` — current development index generation and validation.

**Implementation boundary:** This ADR is architecture documentation only. RG-02, RG-03 and RG-04 remain unapproved for implementation.
