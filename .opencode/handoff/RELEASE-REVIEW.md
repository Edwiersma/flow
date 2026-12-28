# Architectural Release Review

## Document Control

- Review status: NOT_REVIEWED
- Project:
- Architect:
- Review date:

## 1. Review References

- Approved design revision:
- Design reference:
- Implementation handoff:
- Git branch:
- Reviewed commit:
- Parent commit:
- Diff reference:

## 2. Review Evidence

- Actual source diff inspected: NO
- Test commands inspected: NO
- Test results inspected: NO
- Relevant configuration inspected: NO
- Outstanding issues inspected: NO

## 3. Architectural Review Checklist

- [ ] Implementation matches approved design
- [ ] All required functionality is implemented
- [ ] No unauthorized scope changes
- [ ] Actual code diff inspected
- [ ] Tests and results inspected
- [ ] Error handling reviewed
- [ ] Security implications reviewed
- [ ] No unresolved critical issues
- [ ] Known limitations documented

## 4. Findings

| ID | Severity | File or Location | Finding | Required Action |
|---|---|---|---|---|

## 5. Requirement Verification

| Requirement ID | Result | Evidence | Finding Reference |
|---|---|---|---|

## 6. Test Assessment

| Test | Reported Result | Independently Verified | Evidence |
|---|---|---|---|

## 7. Decision

- Decision: PENDING
- Rationale:
- Conditions:
- Required revisions:

## 8. Architect Authorization

- Architect:
- Approved commit:
- Approval date:
- Review revision:
- Authorization statement:

## 9. Release Restrictions

- Approval applies only to the exact reviewed commit.
- Any source, configuration, or dependency changes after approval invalidate approval.
- A changed commit requires another architectural review.
- Rejection requires a documented revision cycle.
- Approval does not itself authorize pushing; the push guard must separately verify authorization and obtain user confirmation.

## Decision Rules

- NOT_REVIEWED: Review has not started.
- IN_REVIEW: Evidence is being inspected.
- CHANGES_REQUIRED: Findings prevent approval.
- READY_FOR_APPROVAL: Review passed with no blocking findings. Recorded by /flow-review.
- APPROVED: Architect has approved the exact reviewed commit. Recorded only by /flow-approve.
- REJECTED: Implementation is not acceptable for release.

A review must never be marked APPROVED without supporting review evidence and an exact commit hash, or NO_GIT when the project has no Git repository.
