<!-- markdownlint-disable-file -->
# RPI Changes: Unsupported-Sentinel Admission Revision

## Metadata

* Task ID: unsupported-sentinel-admission-revision
* Related plan: `.azure/deployment-plan.md`, section 21.15
* Phase details: user-supplied Morpheus rejection findings
* Implementation date: 2026-08-07

## Execution Status

* Status: Complete
* Declared invocation scope: full reviewer-remediation task
* Completed scope markers: trust-mechanism discovery, safe exception removal, strict telemetry parsing, tests/docs synchronization, full validation
* All remaining active-plan markers: none within declared remediation scope
* Status basis: no verifiable trust root exists; the unsafe exception was removed and the complete suite passed.

## Execution Summary

The earlier local-evidence revision is superseded. Rai requires independently
verifiable authorization and pinned digests. The current repository is empty
on GitHub, has no commit or default branch, grants the active account only
`READ`, and has no configured GPG or SSH signing key. The unsafe exception path was removed rather than replaced with a fabricated
trust model.

## Completed Work

### Canonical single-use admission identity

* Related phase or task: section 21.15 remediation
* Files: `scripts/Test-WestPredeployment.ps1`
* What changed and why: removed caller-selected record and inventory paths; deterministic attempt IDs now bind normalized subscription scope, deployment name, and canonical artifact hashes to repository-owned reservation, inventory, and result paths.
* Completion evidence: alternate-path and replay/collision tests pass.
* Validation: passed.

### Exact authorization, artifacts, quota, and result evidence

* Related phase or task: section 21.15 remediation
* Files: `scripts/Test-WestPredeployment.ps1`, `tests/P0v4.Predeployment.Tests.ps1`
* What changed and why: added fresh exact-scope authorization, exact canonical manifest validation, duplicate usage rejection, 37-resource plan binding, exact complete/partial inventory validation, deterministic lock checks, and atomic immutable results.
* Completion evidence: 84 targeted predeployment tests pass.
* Validation: passed.

### Coupled operator contract synchronized

* Related phase or task: section 21.15 remediation
* Files: `README.md`, `docs/architecture-redesign.md`, `.azure/deployment-plan.md`
* What changed and why: replaced rejected path-selected examples with canonical attempt, authorization, manifest, inventory, and result contracts.
* Completion evidence: static cross-artifact checks pass.
* Validation: passed.

### Trust mechanism unavailable

* Related phase or task: Rai Red expansion
* Files: repository/environment inspection
* What changed and why: selected safe removal because neither signed Git nor a commit-pinned GitHub approval artifact can be verified end to end.
* Completion evidence: local Git has no `HEAD`; GitHub reports `isEmpty=true`, no default branch, commit API 404, owner `pocketcalculator`, active viewer permission `READ`; GPG and SSH signing agents are unavailable.
* Validation: empirical read-only checks passed; no Azure command was run.

### Unsafe exception removed

* Related phase or task: Rai Red fallback
* Files: `scripts/Test-WestPredeployment.ps1`, `tests/P0v4.Predeployment.Tests.ps1`, `README.md`, `docs/architecture-redesign.md`, `.azure/deployment-plan.md`
* What changed and why: removed all exception switches, unsigned authorization, artifact self-attestation, reservation, inventory, and result logic; retained exact-one-entry usage parsing and ordinary positive-capacity admission.
* Completion evidence: source/docs searches find no executable exception path; 38 targeted tests and the full suite pass.
* Validation: passed.

## Implementation-Time Plan and Detail Updates

### Reviewer rejection remediation activated

* Affected plan area or markers: `.azure/deployment-plan.md` section 21.15
* What changed: the rejected implementation is explicitly non-authoritative; the user-provided bypass list is the active implementation contract.
* Why: caller-selected record paths, weak authorization binding, permissive manifests, first-match usage parsing, and unvalidated result inventory violate the approved single-use safety boundary.
* Triggering evidence: Morpheus rejection and exact remediation requirements supplied 2026-08-07.
* User answer or decision: implement all listed defects independently; Switch is locked out.
* Reconciliation performed: implementation scope, write boundary, validation intent, and review lockout recorded.
* Planning and critique state: Rai Red supersedes the local-evidence design; safe removal is mandatory under the user's fallback rule.

## Validation Record

| Check | Scope | Status | Evidence or reason |
|---|---|---|---|
| PowerShell parser and IDE diagnostics | Script and targeted tests | Passed | No parser or IDE diagnostics |
| Targeted predeployment matrix | All required bypass and edge cases | Passed | 84 passed, 0 failed |
| Full repository runner | Bicep, build/publish, static, predeployment, contracts, xUnit | Passed | 68 static, 38 predeployment, 50 contract, 30 xUnit; zero failures |
| Artifact cleanup | Generated and test scratch files | Passed | No test artifacts, sentinel packages, or generated infra JSON remain |

## Pre-Review Reconciliation

* Plan markers and phase details: current.
* Completed-work evidence and handoff prose: current.
* Validation, blockers, remaining work, and follow-up items: current.
* Review readiness: ready for independent reassessment of the safe-removal result.

## Blockers

* None.

## Remaining Work

* None within the declared remediation scope.

## Follow-Up Items

* Canonical plan list: `.azure/deployment-plan.md`, section 21.15
* None.

## Return-to-Caller State

* Implementation execution status: Complete
* Declared scope and markers: full reviewer-remediation task; all scope markers complete.
* Validation coverage: parser/IDE clean; 68 static, 38 predeployment, 50 contract, and 30 xUnit checks passed.
* Blockers: none.
* Current plan and detail updates: section 21.15 withdraws the exception because no independent trust root is available.
* Planning and critique state: Rai Red fallback is implemented.
* Follow-up items: none.
* Review readiness or no-handoff reason: ready for independent reassessment.
* Continuation owner: user or coordinator.
