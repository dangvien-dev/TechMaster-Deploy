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

Do not assume `source_commit == release_commit`. A release workflow may generate metadata or create a release commit after source approval. In that case, provenance must prove content equivalence for every executable/published file:

1. Enumerate the complete updater-visible executable payload from the approved `source_commit`.
2. Compute and record a cryptographic content digest (SHA-256) for each path, plus path, size and file mode.
3. Compare the actual bytes and metadata of every published payload file at `release_commit` against the approved source payload. Any missing, extra, renamed or differing executable file fails the release.
4. Generate a deterministic manifest with a documented canonical serialization (UTF-8, stable key ordering, stable file ordering, no insignificant whitespace ambiguity).
5. Compute `manifest_digest` over the exact canonical manifest bytes. Verify it again after publication.
6. Preserve a machine-verifiable link from the authenticated approval to `source_commit`, `release_version`, the intended release operation and the resulting `release_commit` / `manifest_digest`.

Git blob IDs may be retained as supplementary provenance, but must not be confused with SHA-256 content digests. A manifest's self-digest must be defined over a canonical representation that excludes the digest field itself or uses a separate detached digest record.

## 4. Authenticated Founder authorization

A field such as `approved_by: Founder` in a JSON file is not proof of authorization. The release workflow must consume an authenticated GitHub action and independently verify the actor and the exact approved inputs.

The implementation design must evaluate these mechanisms:

1. **GitHub Environment required reviewers**, only if verified as available and enforceable for this repository's plan, visibility and configuration. Approval must be recorded by GitHub and the workflow must re-check the exact source SHA and release inputs after approval.
2. **Fallback if Environment protection is unavailable:** an authenticated Founder review/approval on a dedicated release-request PR or equivalent protected GitHub review action. The workflow must verify the approved review identity, the exact head/source SHA and that no new commit or input change occurred after approval. GitHub does not let a pull request author approve their own pull request, so a release-request PR must be opened by an identity other than the Founder's.

Under either mechanism, automation and AI agents must not hold the Founder's token, session or other credential. If an approval cannot be told apart from an automated action taken with the Founder's identity, it is not valid and nothing is published.

A workflow dispatch by itself, a Claude-authored comment, a self-authored JSON field, a label, or a green CI status is not sufficient. The allowlisted Founder identity and the repository's actual enforcement capabilities must be established before implementation. If the workflow cannot prove authorization or SHA binding, it must fail closed and publish nothing.

Any change to the approved source SHA, release version, payload, manifest inputs or release target invalidates the prior approval and requires a new authenticated approval.

## 5. Development and release workflow separation

### Development path

- Developers and normal CI integrate into `main`.
- The existing `sync-index` behavior may continue to maintain the development index on `main`.
- Development workflows must not have credentials or permissions capable of publishing to the production release source or creating/moving protected release tags.
- CI success on `main` proves only the checks it actually ran; it does not authorize distribution.

### Release path

- A separate, manually initiated release workflow consumes an explicitly selected source SHA.
- It verifies the authenticated Founder approval, exact source SHA, tests, version, payload allowlist, provenance and manifest digest.
- It prepares/publishes the payload on the controlled `release` branch and creates the protected version tag only after all required checks pass.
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
- The bridge must first deliver a release-aware updater through a path that existing installed versions can consume safely.
- During the bridge window, updater-visible content committed to `main` remains visible to legacy clients. The migration plan must therefore define a temporary policy for those paths (for example, freeze non-release changes to updater-visible files or require release-equivalent controls for every such change) until legacy clients can no longer consume unapproved development content.
- Define how legacy versions, bridge-capable versions, offline clients, failed migrations and rollback are handled. Do not assume telemetry or universal adoption unless an actual mechanism exists.
- Test against a real existing installed version and preserve its ability to update and recover. Mock-only proof is insufficient for the compatibility claim.

Compatibility Bridge is P0: production source switching is blocked until the bridge's acceptance criteria and real installed-version validation are complete and Founder-approved.

## 8. Staged delivery

| Stage | Scope | Gate |
|---|---|---|
| RG-01 | This ADR and release governance specification | Documentation review and Founder acceptance |
| RG-02 | Release Gate CI, workflow isolation, authenticated approval enforcement, protected refs and provenance checks | Separate approved brief; no updater source switch |
| RG-03 | Compatibility Bridge for already-installed clients | Separate approved brief; existing-version migration and rollback tests |
| RG-04 | Updater integration with the approved release source | Separate approved brief; only after RG-02 and RG-03 acceptance |

No stage is automatically authorized by approval or merge of this ADR. Each requires its own locked scope, baseline, file allowlist, risk classification, measurable acceptance criteria and validation plan under root `CLAUDE.md` §10.1.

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
| `main` is not protected; no `release` branch exists | Verified through the GitHub REST API |
| Repository rulesets list is empty | Verified through the GitHub REST API |
| Required reviewers are offered for public repositories | Stated in GitHub Docs; not tested on this repository |
| Organization plan; Environments configuration | Unresolved |
| Identity used by automation and AI agents | Unresolved |

Until the unresolved items are settled, no release may rely on them.

## 11. Acceptance criteria for this ADR

- The development/release trust boundary and the meaning of merge versus release are explicit.
- Founder authorization is an authenticated GitHub action bound to the exact source SHA and all release inputs; JSON self-assertion is explicitly rejected.
- Development `sync-index` cannot publish to the production release source; RG-02 is tasked to inspect actual workflow permissions.
- `source_commit`, `release_commit`, `release_version` and `manifest_digest` are distinct and their provenance relationship is verifiable.
- Executable payload equivalence is verified file-by-file when source and release commits differ.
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
