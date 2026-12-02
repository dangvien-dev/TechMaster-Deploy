# ARCH-02 / RV03-B01 — Provenance Inventory

**Decision:** FOUNDER-DECISION-ARCH-02-PROVENANCE-01 (FOUNDER_CONFIRMED, 2026-12-03)  
**Documentation baseline:** main `96f38598a80b72789c562afcf7dec14515d26aad`  
**Product audit baseline:** `057b1ff264302adad25b31d7224727870318d85e` / `2.2.31.0`  
**Gate:** HOLD. Documentation/provenance only.

## Decision and method

Founder confirmed that the verbatim approved R3 directive cannot be recovered and approved a controlled alternative provenance process. This inventory does not recreate or authenticate the missing directive. SHA-256 values were computed from files mounted in this session. A matching hash proves byte identity only, not historical approval or runtime truth.

## Standalone evidence inspected

| Artifact | Size | SHA-256 | Classification / limitation |
|---|---:|---|---|
| `ARCHITECT-DIRECTIVE-RV03-B01-R3-01.md` | 1,275 B | `45549a28df9b8eb7cf07c486b28abdf90a37545b7427b0ba6221f0a8120cef59` | SOURCE_VERIFIED provenance/disk-status note; explicitly says verbatim R3 text NOT PRESENT ON DISK; not the directive. |
| `ARCHITECT-DIRECTIVE-RV03-B01-R4-01.md` | 7,028 B | `c6b8d8b6932f268c198f9e06d8c2b3af2fa32487dc086cd47675e08db81a187e` | SOURCE_VERIFIED surviving R4 directive; Runner modification authorized, execution NOT authorized, Phase Gate HOLD. |
| `RV03-B01-DIRECTIVE.md` | 1,879 B | `f087616272c423ea72ccfbc799706d4c1ddcdee984f9d172a0619c441a5b0c48` | SOURCE_VERIFIED general B01 / TC-06B-only directive; historical approval chain not independently established by file alone. |
| `RV03-CHECKPOINT.md` | 2,799 B | `9ae6cabff31a7086fd59aaa16f9d6e0527a98b73375b0725e56cfeb3bc722081` | SOURCE_VERIFIED historical checkpoint. |
| `RV03-TEST-MATRIX.md` | 2,005 B | `31a610dc33215532294e2835f8dcbb0dfe3aca284bfd28787509c1a4fc7eddac` | SOURCE_VERIFIED legacy matrix; not a substitute for R4's complete 12-test matrix. |
| `SKILL.md` | 3,705 B | `e4a3359bdcda6ad7102606e8687b1ebe6158a12ffd22aad77efa5cbfc58d05e2` | Uploaded project skill copy. |
| `SKILL(4).md` | 5,224 B | `357840aa6e5ec608d4d405afd05ea08c1d2c56d7d3a80590e76ba565e4fd441b` | Alternate uploaded skill copy; not silently treated as canonical. |
| `ARCH-02-RV01(1).md` | 10,224 B | `478e8f7b94931d0f47dbce1ed17fd2c07133fc3305dd049fedbb1b89d5e4e798` | Available audit report. |
| `ARCH-02-RV02.md` | 4,493 B | `a093910128c2b98aabcd0b5cd4d6b6d2e5b6da257bfc8e7ff5842f6ee62e6993` | Available audit report. |
| `ARCH-02-RV02-Test-Evidence-Matrix(1).md` | 19,540 B | `a95b9d268398a45b9d06ef2b054c9649998e3c71274962d68815f4c32412dd5b` | Available evidence matrix. |
| `ARCH-02-RV02-Finding-Resolution-Matrix(1).md` | 3,366 B | `8a6542e8edd9ff673a61bacc62515ad94395c9fb83b05ff30a698b8cb2206cfb` | Available resolution matrix. |
| Project handoff copy | 34,147 B | `30a9ce3c7d8972bbe9902a7b3791c2ed9cb46b9011b89eb2c720d3f44956ac35` | Uploaded bootstrap copy, not current canonical GitHub handoff. |
| Session addendum | 13,234 B | `5e76e676a5cbc67e5d87b35c40a352f7860cb818e21fc49df4ff5cc21aeec357` | Available addendum; claims retain stated provenance. |

## Archives inspected

| Archive | Size | SHA-256 | Integrity / meaning |
|---|---:|---|---|
| `TechMaster-Deploy-Audit.zip` | 5,437,706 B | `ecb0290a306f1cb4e05520b26e65619dd5cdb90ffc7129033958088a29b9fc0a` | Outer ZIP CRC PASS. Contains the nested original R3 RunnerReview archive at `TechMaster-Deploy-Audit/_architect/RV03-B01-R3-RunnerReview.zip`; see nested hash below. |
| `RV03-B01-R3-RunnerReview.zip` (nested member) | 23,728 B | `61fd0d1db1c1d15f6028eaaf3033b9ba6f9d6eca918b2ed0e3bfd653608d7f13` | ZIP CRC PASS; 11 entries. R3 runner-development package only; checkpoint explicitly says NOT EXECUTED / awaiting Architect Runner Review. Not the original directive or review conclusion. |
| `RV03-B01-R4-Remediation(5).zip` | 72,824 B | `7cc62e125f9696d273c63c8b785b16b37989eeea92684ae87d9f48f3c85c6771` | ZIP CRC PASS; 21 entries; all 20 payload hashes match embedded manifest. Latest Remediation(5), not original R3 directive. |
| `RV03-B01-R4-RunnerReview(1).zip` | 53,992 B | `bf67dcd8b0713e5dcf36fa0802d3367bf4632c9e30a0a23da5b5db188e698fe3` | ZIP CRC PASS; 17 entries. |
| `RV03-B01-R4-RunnerReview(2).zip` | 53,992 B | Same SHA as (1) | Byte-identical duplicate; not independent corroboration. |
| `TechMaster-Deploy-Handoff-RV03.zip` | 16,653 B | `b928f05947fd29724565f17c8dcbc2cca430e1d4d9bd48dc7ceb72e055d7bb29` | ZIP CRC PASS; 8 entries; general B01 directive, checkpoint, legacy matrix, skill, handoff. |
| `TechMaster-Deploy-Handoff-RV03(1).zip` | 16,653 B | Same SHA as unnumbered copy | Byte-identical duplicate. |

### Key Remediation(5) members

| Entry | SHA-256 |
|---|---|
| R3 provenance note | `45549a28df9b8eb7cf07c486b28abdf90a37545b7427b0ba6221f0a8120cef59` |
| R4 directive | `c6b8d8b6932f268c198f9e06d8c2b3af2fa32487dc086cd47675e08db81a187e` |
| R4 remediation directive | `99e0b7320f560e4e28857fdb1d63398650bc2f93bb1cf7f391bb4e28b7b1dd5b` |
| Fixture-Builder.ps1 | `f47ec0afe80a2b44eeeac2daa3fd8bf1bc45aae0fc5e4576cb5f825bdd24d330` |
| Run-TC06B-Supervisor.ps1 | `e6e99ec1b8796b785a8b0577306b75f97289f7e83c96e56248518af02a842fef` |
| TC-06B-Runner.ps1 | `b0a220e83e6a07a4028e153c11d2058a0bc20cb1b48d71a04eed700f82d1ace6` |
| Static-Verification-Report.md | `26667dba1b8d78b684be6b2a5a278f609be2c03e359b184c3e3bb263dddf2a25` |
| R4-Finding-Resolution-Matrix.md | `6ec626ad8bc9f6fb0c12faea1d5d73ca7e30f413b258f5237bf21ca8306f91d4` |
| TEST-MATRIX.md | `695c373bcfa0fdabdc48b950e2ef47bf505a747dadd7febf8caba1ff9fd3ce17` |

## Missing historical sources

- The available R3-named Markdown file is only a provenance/disk-status note.
- The original R3 RunnerReview archive bytes **were found** inside the supplied `TechMaster-Deploy-Audit.zip`, at `TechMaster-Deploy-Audit/_architect/RV03-B01-R3-RunnerReview.zip`. The nested archive is byte-verified (23,728 B; SHA-256 `61fd0d1db1c1d15f6028eaaf3033b9ba6f9d6eca918b2ed0e3bfd653608d7f13`; ZIP CRC PASS; 11 entries). It contains the R3 runner-development package, checkpoint, fixture builder/inputs, mock dependencies, runner design, baseline verification, lessons, prevention checklist, manifest, and test matrix. Its checkpoint says the package was **NOT EXECUTED** and awaited Architect Runner Review. This archive is not the verbatim approved R3 directive and does not contain the original Architect review conclusion.
- The expected unnumbered `RV03-B01-R4-RunnerReview.zip` is absent as that exact filename; the two numbered copies are byte-identical.
- Founder now formally declares the original R3 directive unrecoverable. It remains missing and unreconstructed.

## Canonical repository governance read

GitHub connector verification:
- Repository `dangvien-dev/TechMaster-Deploy`, public, default branch `main`, not archived.
- Latest commit: `96f38598a80b72789c562afcf7dec14515d26aad` (PR #30 merge, 2026-12-02 16:54:05Z).
- Canonical handoff blob: `b4f31410b534229bf6c6c3f0636e32c557eec434`.
- Canonical SKILL blob: `49acf623c01ba3389cafce85ba9b8184f16c3cfb`.
- AGENT-GOVERNANCE blob: `3dd66aa611a2883f7690cd38a8bf3dafe031830b`.
- PROCESS_RULES blob: `4a74cc53975fcb630ffd70d65ecc6229f052b010`.
- PREVENTION_CHECKLIST blob: `9ad86c6cabddaa469cd4a19ed5920f0bab72bc87`.
- LESSONS_LEARNED blob: `be1b83324831d3e8b1ee2600ed142f9be6465189`.
- AUDIT-EXECUTOR-GOVERNANCE blob: `241d3922b8af2782c0cf0683f7f847f433442ec9`.

The canonical handoff retains version 2.2.31.0, Phase Gate HOLD, R4 REJECT, R5 NOT AUTHORIZED, TC-06B UNVERIFIED and B02–B06 HOLD.

## Conclusion

The provenance gap is resolved only as a controlled process: Founder declares R3 unrecoverable and authorizes prospective substitute records. This is not recovery, reconstruction, or retrospective authentication. No technical gate is lifted; no Runner, Fixture Builder, Supervisor, HSV or product test was executed.
