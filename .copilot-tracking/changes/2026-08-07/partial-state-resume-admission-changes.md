<!-- markdownlint-disable-file -->
# RPI Changes: Exact Partial-State Resume Admission

## Metadata

* Task ID: partial-state-resume-admission
* Related plan: `.copilot-tracking/plans/2026-08-06/west-us-2-p0v4-implementation-plan.instructions.md`
* Implementation date: 2026-08-07

## Execution Status

* Status: Implementation complete; independent review blocked by live drift
* Declared invocation scope: exact partial-resume Bicep, validation, preflight,
  tests, and directly coupled evidence
* Completed scope markers: Bicep normalization, exact dual-mode validator,
  full-payload evidence, tuple allowlist, bound preflight, regressions, local
  validation, Provider ARM validation, and live what-if capture
* Remaining active-plan markers: independent review, resolution or explicit
  disposition of live NSG drift, external gates, and new retry authorization
* Status basis: Paul supplied the exact remediation contract and Rai assigned
  Morpheus as revision owner under reviewer lockout.

## Execution Summary

Implement a fail-closed, exact partial-state resume admission path for the
diagnosed protected deployment. The revision must retain the pristine
37/0/0 path, reject generic Modify acceptance, persist full structured
what-if and inventory evidence, and never authorize a retry.

## Completed Work

### Normalize writable defaults and create-only share behavior

* Related phase or task: Morpheus exact partial-resume admission revision
* Files: `infra/main.bicep`
* What changed and why: explicitly retained VNet
  `privateEndpointVNetPolicies=Disabled`, set all four DNS-link
  `resolutionPolicy=Default`, and removed the create-only SMB protocol
  reassertion from the existing share update path
* Completion evidence: an in-memory Bicep compile contains the exact live
  secure defaults, omits `enabledProtocols`, retains
  integration-to-verifier-to-private-endpoint serialization, and keeps the
  Function dependency on the integration subnet plus all four private
  endpoints
* Validation: focused Bicep compilation passed

### Implement exact partial-resume validation and preflight

* Files: `scripts/WestPartialResumeContract.ps1`,
  `scripts/Invoke-WestAzureValidation.ps1`,
  `scripts/Test-WestPredeployment.ps1`
* What changed: added exact pristine and diagnosed partial modes, inventory
  schema 2, proof schema 5, full-payload what-if schema 2, and preflight
  attempt schema 3
* Allowlist: 83 exact tuples, pinned SHA-256
  `59068DA3D7C0A0F1BC06FABB6B5E2F4B54266EA6FC249733EE980161474C8749`
* Security: create payloads pin RBAC scopes, role IDs, and Function principal
  references; all Modify deltas pin resource ID, property path, change type,
  before value, and after value
* Readiness: partial-resume evidence always requires independent review;
  human authorization remains separate and no code sets deployment readiness
  for the current rejected evidence

### Add exact positive and adversarial coverage

* Files: `tests/P0v4.Predeployment.Tests.ps1`,
  `tests/Redesign.Static.Tests.ps1`
* Coverage: exact positive partial resume; resource ID, path, before, after,
  property type, extra/missing tuple, counts, Delete, public access, Shared
  Key, RBAC scope/role/principal, lock, inventory, stale/hash, digest binding,
  and mode confusion negatives

## Implementation-Time Plan and Detail Updates

### Reassigned revision scope and lockout

* Affected plan area or markers: Current Retry Gate and Morpheus exact
  partial-resume revision
* What changed: recorded Morpheus ownership, the exact implementation
  checklist, validation intent, and prohibition on self-review
* Why: Rai rejected the prior Bicep and validator revisions and selected a
  different owner
* Triggering evidence: user-provided strict reviewer-lockout assignment
* User answer or decision: implement the supplied minimal design; no Azure
  mutation, deployment, unlock, retry, or cleanup
* Reconciliation performed: plan status, completed serialization review, new
  implementation checklist, blockers, and authorization boundary
* Planning and critique state: approved implementation input; later
  independent review required

## Validation Record

| Check | Scope | Status | Evidence or reason |
|---|---|---|---|
| Bicep lint/build/schema | Main, subscription, and lock templates | Passed | All linted, built, and parsed against their ARM schemas |
| Full local suite | Static, predeployment, contract, xUnit | Passed | 76 + 130 + 50 + 30 = 286 checks; 0 failed |
| Provider ARM validation | Current exact subscription template | Passed | Provider-level, non-mutating |
| Full structured what-if | Protected partial state | Rejected safely | Captured 9 Create / 11 Modify / 0 Delete / 7 Ignore / 17 NoChange; target is 9 / 10 / 0 / 5 / 18 |
| Technical preflight | Current canonical files | Blocked | `ReadyForArmValidation=false`; `ReadyForDeployment=false`; no valid proof issued |

## Fresh Evidence

| Artifact | SHA-256 |
|---|---|
| Subscription template | `89B5DEE074F62BB8E9383BA53823E6DE314B0D94EDACF764EE399398CCD42E27` |
| Parameters | `58D4D38EDD2CF7F5170772A6B7CC494B3423552DB2F7E639E0BD99DD9E579DEC` |
| Function package | `565B6B463423A48B90D1C4BB82DB40230964C49BE8F003977D640DD360E823A2` |
| Live inventory | `690E6390EBD0652235FEA3B4123CA8C35455F83A6C133603E57073F031E7407C` |
| Full what-if | `E7E8A1DE55BC3CBCAE0CF43B2EBDC8A85864E6BB22B12AF772372C3BC8A80BF1` |
| Actual what-if tuple set | `68004F48965F44CBC397DC5C0CB3B339F1E69E5C34D05967F8213CFB4D42002D` |
| Blocked preflight result | `19C5BD13E091D63E3B72A1682EBC327D6AA3DA38949F310F8D7232B3F18D4910` |

The fresh inventory observed two unexpected NSGs. The
`vnet-azfuncsmb-dev-westus2-snet-private-endpoints-nsg-westus2` NSG is
attached to `snet-private-endpoints`; the verifier-named NSG is unattached.
They add two Ignore changes and the attachment adds a subnet Modify that
would remove a security property. The validator rejects all three deltas.
Post-validation read-only inventory returned the identical state SHA-256
`5661D36FB70D3E3F7446CD73EAA9693C79609117F4611733A4EC1F21C5B3CA87`,
25 top-level resources, zero role assignments, and the unchanged
`CanNotDelete` lock.

## Pre-Review Reconciliation

* Plan markers and phase details: implementation scope initialized
* Completed-work evidence and handoff prose: pending implementation
* Validation, blockers, remaining work, and follow-up items: current
* Review readiness: implementation is ready for independent review, but the
  live evidence is intentionally rejected and cannot authorize a retry

## Blockers

* Live inventory differs from the diagnosed state through two unexpected NSGs
  and one NSG attachment. No cleanup, detach, policy change, or retry is
  authorized.

## Remaining Work

* Independent reviewer must assess this revision.
* The orchestrator/user must separately disposition the NSG drift before any
  new validation cycle or retry authorization.

## Follow-Up Items

* Independent review must be performed by another eligible reviewer.
* Fresh external gates and explicit retry authorization remain outside this
  implementation scope.

## Return-to-Caller State

* Implementation execution status: Complete
* Declared scope and markers: exact partial-resume admission revision
* Validation coverage: 286 local checks passed; Provider ARM validation
  passed; full live what-if captured and rejected
* Blockers: unexpected NSGs, no valid proof, no retry authorization, and
  independent review required
* Current plan and detail updates: ownership and exact scope recorded
* Planning and critique state: implementation approved
* Follow-up items: independent review, external gates, explicit authorization
* Review readiness or no-handoff reason: ready for independent code review;
  not ready for deployment review
* Continuation owner: Morpheus for implementation, then a different reviewer
