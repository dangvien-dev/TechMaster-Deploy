# ADR-001: Hybrid Handoff v1

**Revision:** Draft 4 Revision B (consolidated consistency review)  
**Project:** TechMaster-Deploy  
**Decision status:** `PROPOSED`  
**Review state:** `INTERNAL_CONSISTENCY_REVIEW_COMPLETE`  
**Founder approval:** `PENDING`  
**Implementation:** `NOT_AUTHORIZED`

> Đây là đề xuất kiến trúc, không phải Founder approval, implementation authorization hay sửa đổi governance. Các ràng buộc `CLAUDE.md` dưới đây được lấy từ nội dung phiên làm việc, chưa được xác minh trực tiếp trên repository.

## 1. Context and problem

`_architect/TechMaster-Deploy-Handoff.md` phục vụ điều phối giữa các phiên. Ba vấn đề cần giải quyết: (1) trạng thái Issue/PR/commit/CI bị sao chép từ GitHub vào Markdown; (2) các PR đồng thời có thể ghi lùi quyết định hoặc NEXT; (3) snapshot cũ có thể bị dùng như trạng thái hiện tại.

### 1.1. Governance constraints (theo mô tả đã cung cấp)

- Root `CLAUDE.md` là rulebook duy nhất; handoff không phải rulebook thứ hai.
- Handoff tối đa một trang, tập trung current work, NEXT, quyết định còn hiệu lực và blockers.
- Handoff được cập nhật trong PR công việc liên quan; không tạo PR reconciliation riêng.
- Founder giữ quyền priority, scope, risk acceptance, acceptance và merge.
- Không suy diễn quyền triển khai từ việc phê duyệt ADR.

Các quy tắc cụ thể phải được đối chiếu lại với `CLAUDE.md` trên `main` trước khi triển khai.

## 2. Decision: Hybrid Handoff v1

**Markdown for Decisions, GitHub for State.** Ba lớp:

1. **Authoritative sources:** truy vấn trạng thái kỹ thuật từ GitHub và version từ `version.txt`.
2. **Intent-based handoff:** giữ current work, Founder-approved NEXT, quyết định còn hiệu lực, blockers, điều kiện chuyển bước cần thiết và liên kết nguồn; không chứa PR history, commit ledger hoặc CI history.
3. **Read-only consistency checker:** thu thập bằng chứng, đánh giá quy tắc xác định được, xuất findings; không sửa trạng thái hoặc quyết định.

### 2.1. Authority matrix

| Loại dữ liệu | Nguồn có thẩm quyền |
|---|---|
| Governance | Root `CLAUDE.md` |
| Founder intent / approvals | Quyết định Founder hợp lệ, có thể truy vết |
| NEXT | Founder-approved handoff, đối chiếu bằng chứng phê duyệt |
| Issue, PR, commit, CI | GitHub / Git repository |
| Scope, allowlist, approved baseline | Work item và phê duyệt liên quan |
| Release version | `version.txt` cùng release process được duyệt |

Đây là phân quyền **theo loại dữ liệu**, không phải thứ tự precedence tuyến tính. Không nguồn nào tự ghi đè nguồn khác ngoài thẩm quyền của nó.

## 3. Architecture invariants

- **INV-01 State authority:** trạng thái kỹ thuật phải được xác minh từ GitHub, không từ snapshot handoff.
- **INV-02 Founder intent:** NEXT và Founder Decisions chỉ đổi khi có phê duyệt hoặc ủy quyền rõ ràng, có phạm vi và bằng chứng.
- **INV-03 No silent reconciliation:** checker không tự sửa handoff, NEXT hay quyết định.
- **INV-04 No regression:** không chọn nội dung thắng dựa vào timestamp, thứ tự merge hoặc SHA mới hơn.
- **INV-05 Evidence-based:** thiếu bằng chứng bắt buộc thì không PASS.
- **INV-06 Governance preservation:** ADR không sửa `CLAUDE.md` và không tạo mandatory gate mới.
- **INV-07 Validation != authorization:** PASS không cho phép triển khai, đổi scope, chuyển Draft sang Ready hay merge.
- **INV-08 Semantic separation:** checker phát hiện tín hiệu xác định được; Architect diễn giải; Founder quyết định vấn đề thuộc thẩm quyền.
- **INV-09 Read-only:** checker không tạo commit, Issue, PR, thay đổi CI/repository hoặc tự điều chỉnh review resolution.

## 4. Validation model

### 4.1. Các chiều độc lập

| Field | Giá trị | Ý nghĩa |
|---|---|---|
| `check_result` | `PASS`, `FAIL`, `UNVERIFIED`, `STALE`, `NOT_APPLICABLE` | Kết quả của kiểm tra riêng |
| `policy_status` | `PASS`, `STALE`, `CONFLICT`, `UNVERIFIED` | Kết quả tổng hợp policy |
| `severity` | `INFO`, `WARNING`, `ERROR`, `BLOCKER` | Mức độ ảnh hưởng finding |
| `observed_result` | Giá trị gốc từ nguồn | Không được diễn dịch CI FAILURE thành SUCCESS |
| `review.resolution` | `PENDING`, `RESOLVED`, `NOT_APPLICABLE` | Trạng thái xử lý review, không phải policy status |

`CONFLICT` có thể chỉ một điều kiện bắt buộc bị vi phạm, không nhất thiết là GitHub tự mâu thuẫn. `PASS` chỉ là kết luận kỹ thuật trong **phạm vi policy được đánh giá**, không phải authorization.

### 4.2. Aggregation contract

Trước khi tổng hợp phải xác định **policy scope**, danh mục mandatory checks áp dụng và bằng chứng xác định applicability. Nếu không thể xác định đầy đủ danh mục hoặc có điều kiện bắt buộc chưa được đánh giá: `UNVERIFIED` (trừ khi đã có conflict được xác minh).

Áp dụng theo thứ tự ưu tiên:

1. Có mandatory `FAIL` hoặc conflict thuộc phạm vi policy được xác minh: `CONFLICT`.
2. Nếu không có (1), có mandatory `UNVERIFIED`, thiếu bằng chứng bắt buộc, hoặc pending semantic review ảnh hưởng mandatory condition: `UNVERIFIED`.
3. Nếu không có (1)–(2), có unresolved `STALE` ảnh hưởng policy: `STALE`.
4. Chỉ `PASS` nếu policy scope đầy đủ, mọi mandatory condition áp dụng được xác minh thỏa mãn, không còn pending review hoặc stale ảnh hưởng policy.

Không có mandatory checks **không tự động là PASS**: phải có bằng chứng policy thực sự không yêu cầu điều kiện nào và xác minh đầy đủ applicability; nếu không, `UNVERIFIED`. Findings không bắt buộc vẫn được giữ trong báo cáo, không tự nâng policy thành `CONFLICT`. Pending review không liên quan policy được báo riêng, không tự chặn policy PASS.

### 4.3. Fail-closed

Đối với hành động phụ thuộc điều kiện bắt buộc: `CONFLICT` dừng hành động bị ảnh hưởng; `UNVERIFIED` không cho phép dựa vào điều kiện chưa xác minh; `STALE` phải đánh giá lại. Đây là nguyên tắc xử lý của đề xuất, **không** tự bật required status checks hay thay đổi merge authority.

## 5. Validation rules

### VAL-01: Main and approved baseline

- Truy vấn `main HEAD` hiện tại; phân biệt với approved baseline và PR head/base.
- Chỉ chạy path intersection khi baseline hợp lệ và có quy tắc xác định được trong governance/work item.
- Nếu baseline bắt buộc nhưng không xác minh được: `UNVERIFIED`; không tự chọn baseline.
- `main HEAD` thay đổi không tự động tạo `CONFLICT` hoặc làm NEXT mất hiệu lực.

### VAL-02: Work item

Xác minh Issue tồn tại, trạng thái hiện tại và reference trong NEXT. Issue đóng có thể vẫn phù hợp với NEXT dạng review/post-completion; checker chỉ phát hiện dấu hiệu cần Architect diễn giải.

### VAL-03: Pull request

Xác minh PR tồn tại, Draft/Ready/Open/Merged/Closed, base branch, head SHA và changed files so với allowlist được duyệt. Không suy diễn merge authorization từ kết quả.

### VAL-04: CI trên exact SHA

| Quan sát | `check_result` | Policy implication |
|---|---|---|
| CI bắt buộc chưa chạy/đang chạy/không truy cập được | `UNVERIFIED` | `UNVERIFIED` nếu chưa có conflict ưu tiên cao hơn |
| CI bắt buộc thất bại trên đúng SHA | `FAIL` | `CONFLICT` |
| CI không bắt buộc thất bại trên đúng SHA | `FAIL` | `WARNING` finding; không tự tạo global `CONFLICT` |
| CI bắt buộc thành công trên đúng SHA | `PASS` | Chỉ check đó PASS, policy phải aggregate |
| CI kết quả thuộc SHA cũ | `STALE` hoặc `UNVERIFIED` theo bằng chứng | Không xác nhận head hiện tại |

Bảo toàn raw CI conclusion, workflow/check identity, observed SHA và evidence link. Không gán `policy_status: PASS` từ một CI hoặc finding đơn lẻ.

### VAL-05: NEXT

Xác minh reference và bằng chứng phê duyệt khi có thay đổi. Checker không quyết định NEXT đúng/sai chỉ vì Issue/PR đóng/merge; các trường hợp cần diễn giải chuyển Architect review.

### VAL-06: Handoff modifications

Phát hiện PR sửa handoff, thay NEXT/decision/blocker, thay đổi ngoài scope/allowlist và dấu hiệu concurrent edits. Checker không reconcile, không tạo PR riêng, không tự khôi phục snapshot.

## 6. Evidence contract

Mỗi finding phải lưu kết quả kiểm tra riêng và đủ metadata để audit. Ví dụ minh họa, **không phải dữ liệu GitHub thật**:

```yaml
finding:
  rule_id: VAL-04
  subject: PR
  reference: null
  mandatory: null
  check_result: UNVERIFIED
  severity: WARNING
  expected_condition: null
  observed_result: null
  expected_sha: null
  expected_sha_applicability: REQUIRED
  observed_sha: null
  observed_sha_applicability: REQUIRED
  source_type: null
  checked_at: null
  evidence_url: null
  reason: "CI result unavailable"
review:
  required: false
  owner: null
  reason: null
  resolution: NOT_APPLICABLE
policy:
  scope: null
  policy_status: UNVERIFIED
```

- `null` nghĩa **chưa biết/chưa xác minh**, không có nghĩa N/A. Trường không áp dụng phải có `*_applicability: NOT_APPLICABLE` và lý do dựa trên rule.
- Không dùng `NOT_APPLICABLE` để bỏ qua mandatory condition. Nếu applicability chưa rõ, `UNVERIFIED`.
- `checked_at` phải là thời điểm thực kiểm tra (nên dùng UTC ISO 8601); `evidence_url` phải là nguồn kiểm chứng thực nếu có.
- PASS yêu cầu reference, expected condition, observed result, source, thời điểm, evidence và SHA đúng khi áp dụng. `null` ở trường bắt buộc không được PASS.
- Freshness phụ thuộc identity/SHA và source state; timestamp đơn thuần không đủ. PR head thay đổi làm kết quả CI của head cũ không còn chứng minh head mới.
- Nếu GitHub API lỗi hoặc thiếu quyền, ghi nguyên nhân `UNVERIFIED`, không suy đoán.
- Report phải lưu **policy scope và tập mandatory rules đã đánh giá**, findings riêng, raw source results, review pending và kết quả aggregate. Không ghi token/secret vào report.

## 7. Semantic review and concurrency

- **CC-01 Scoped changes:** PR chỉ sửa phần handoff thuộc work item và allowlist được duyệt.
- **CC-02 NEXT ownership:** hoàn thành Issue/PR không tự cho phép Developer đổi NEXT.
- **CC-03 Latest main:** đối chiếu main mới nhất, approved decisions và scope trước khi chấp nhận thay đổi.
- **CC-04 Deterministic signals:** checker nhận diện hai PR cùng sửa NEXT, thay decision reference, blocker liên quan, hoặc vượt allowlist; đây là **review triggers**, không tự kết luận semantic conflict.
- **CC-05 Authority matrix:** áp dụng §2.1 theo từng loại dữ liệu.
- **CC-06 Post-merge:** bootstrap sau merge phải kiểm tra lại; báo cáo trước merge không chứng minh trạng thái sau merge.

Review contract:

```yaml
review:
  required: true
  owner: Architect
  reason: "Potential semantic conflict"
  resolution: PENDING
```

Architect đánh giá tác động và đề xuất; trường hợp liên quan NEXT, scope, ngoại lệ hoặc quyết định Founder phải chuyển Founder. Checker không tự đặt `RESOLVED`. Pending review ảnh hưởng mandatory policy khiến policy `UNVERIFIED` nếu chưa có `CONFLICT` đã xác minh.

## 8. Operational workflow

1. Đọc `CLAUDE.md` trên `main`, Architect Skill và handoff.
2. Xác định NEXT, approved decisions, work item/scope/baseline.
3. Truy vấn GitHub và `version.txt` khi áp dụng.
4. Chạy checker, xuất evidence-based findings và aggregate policy status.
5. Architect review `STALE`, pending semantic review và conflicts.
6. Founder quyết định các vấn đề thuộc quyền Founder.
7. Chỉ thực hiện hành động có authorization độc lập với kết quả checker.

## 9. Implementation boundaries

- **Architect:** phân tích, soạn ADR/spec, test matrix, review và đề xuất; không tự đổi NEXT, governance, scope, Draft/Ready hay merge.
- **Lead Developer:** chỉ triển khai khi có work item, Founder-approved scope, baseline, allowlist, acceptance criteria và execution authorization.
- **Founder:** quyết định priority, NEXT, scope, risk acceptance, acceptance, governance changes, implementation và merge.

## 10. Consequences and risks

**Benefits:** giảm snapshot trùng lặp, phát hiện stale/regression, tăng auditability, bảo toàn Founder authority.

**Trade-offs:** phụ thuộc GitHub availability/quyền truy cập, cần duy trì checker, semantic review vẫn cần người.

| Rủi ro | Xử lý |
|---|---|
| API unavailable / missing permission | `UNVERIFIED` |
| Mandatory CI fail | `CONFLICT` cho policy áp dụng |
| Non-mandatory CI fail | `FAIL` finding + `WARNING`, không tự làm policy conflict |
| Baseline bắt buộc thiếu | `UNVERIFIED` |
| Pending semantic review ảnh hưởng mandatory policy | `UNVERIFIED` trừ khi đã có conflict |
| Concurrent edits | Deterministic triggers + Architect review |
| False positive | Evidence review, không tự sửa nguồn |

## 11. Alternatives considered

- **Manual snapshots:** không chọn vì duplicated/stale state.
- **Fully automated handoff:** không chọn v1 vì có nguy cơ thay đổi Founder intent.
- **GitHub-only handoff:** không chọn vì cần thay đổi governance và quy trình duy trì ngữ cảnh.
- **Selected:** Hybrid Handoff v1.

## 12. Rollout and rollback boundaries

1. **Architecture approval:** Founder duyệt hoặc yêu cầu sửa ADR; không cấp quyền triển khai.
2. **Checker specification:** Architect hoàn thiện input/output, rules, test matrix, allowlist đề xuất, risk và failure handling.
3. **Read-only implementation:** chỉ khi có phê duyệt scope riêng; report-only, không mutation.
4. **Validation:** test CI exact SHA, mandatory/non-mandatory, API failure, baseline, unknown/N/A, aggregate, pending review, concurrent edits, no mutation.
5. **Enforcement:** required status checks chỉ sau phê duyệt riêng và đánh giá false positives/fail-closed.
6. **Governance migration:** chỉ sau phê duyệt riêng mới sửa `CLAUDE.md`, Architect Skill hoặc handoff.

**Rollback principle:** nếu checker không đáng tin, ngừng dùng kết quả làm căn cứ điều kiện kỹ thuật; giữ nguyên Founder Decisions/NEXT và governance, quay về đối chiếu thủ công từ nguồn gốc. Không tự động rollback repository hoặc thay đổi branch protection.

## 13. Acceptance criteria

### Architecture

- [ ] Authority matrix theo loại dữ liệu; `CLAUDE.md` vẫn là rulebook duy nhất.
- [ ] PASS không cấp authorization.
- [ ] `check_result`, `policy_status`, `severity`, raw result độc lập.
- [ ] Mandatory CI fail -> policy CONFLICT; non-mandatory fail không tự tạo CONFLICT.
- [ ] Aggregate policy scope/mandatory set đầy đủ trước PASS.
- [ ] Unknown khác NOT_APPLICABLE; N/A phải có căn cứ.
- [ ] Evidence có expected/observed, SHA, source, checked_at, link khi có.
- [ ] Semantic review tách checker/Architect/Founder.
- [ ] Baseline/path intersection chỉ khi đủ điều kiện.
- [ ] Handoff một trang, không reconciliation PR.
- [ ] Rollout/enforcement/governance có approval riêng.

### Future implementation tests (chưa được ủy quyền)

- [ ] Exact SHA matching; head drift; mandatory CI fail/pending; non-mandatory fail.
- [ ] Missing evidence/API permission; unknown vs N/A; empty mandatory set.
- [ ] Mixed aggregate: FAIL + UNVERIFIED + STALE; pending semantic review.
- [ ] Concurrent NEXT edits, scope/allowlist violation, no repository mutation.

## 14. Decision request and status

**Proposed decision:** Adopt Hybrid Handoff v1 as target architecture for TechMaster-Deploy, cho phép Architect tiếp tục chuẩn bị checker specification và implementation proposal **ở mức tài liệu** nếu Founder chấp thuận.

**Explicit exclusions:** không sửa repository, `CLAUDE.md`, Architect Skill, handoff, NEXT, Issue/PR, PR #95, version/release metadata; không triển khai checker, bật required checks, chuyển Draft sang Ready hoặc merge.

```yaml
adr_id: ADR-001
title: Hybrid Handoff v1
revision: Draft 4 Revision B
review_state: INTERNAL_CONSISTENCY_REVIEW_COMPLETE
decision_status: PROPOSED
founder_approval: PENDING
implementation_authorized: false
repository_changes: false
governance_changes: false
handoff_changes: false
next_changes: false
checker_implementation: false
enforcement_changes: false
issue_creation: false
pr_creation: false
merge_authorized: false
next_gate: Founder Architecture Review
```

## 15. Internal consistency review record

**Phạm vi:** rà soát logic của văn bản Revision B dựa trên nội dung phiên làm việc, không kiểm toán GitHub hay xác minh trực tiếp `CLAUDE.md`.

| Finding | Điều chỉnh đã tích hợp |
|---|---|
| D4-01: non-mandatory CI PASS nhập nhằng | Check result tách policy status; policy chỉ PASS sau aggregate |
| D4-02: null/N/A nhập nhằng | Applicability và lý do N/A riêng |
| D4-03: semantic review chưa có handoff | Review contract, owner, pending và escalation |
| D4-04: thiếu aggregate | Quy tắc ưu tiên, pending review, empty mandatory set |
| B-01: PASS khi policy scope chưa đầy đủ | Scope/mandatory set phải xác định trước PASS |
| B-02: freshness dựa timestamp | Exact SHA + source state |

**Review verdict:** `INTERNAL_CONSISTENCY_REVIEW_COMPLETE_WITH_EXTERNAL_VERIFICATION_PENDING`. Không phát hiện mâu thuẫn logic còn tồn tại trong các quy tắc cốt lõi sau khi chuẩn hóa; vẫn cần đối chiếu governance/repository và Founder review trước khi chấp thuận kiến trúc.

**Proposed next gate:** Founder `APPROVE / REQUEST_CHANGES / REJECT`. Phê duyệt ADR không tự cấp quyền triển khai.