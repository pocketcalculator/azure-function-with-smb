<!-- markdownlint-disable-file -->
# RPI Changes: Network Serialization Fix

## Metadata

* Task ID: network-serialization-fix
* Related plan: `.azure/deployment-plan.md`, sections 21.21–21.22
* Phase details: Dozer read-only deployment diagnosis
* Implementation date: 2026-08-07

## Execution Status

* Status: Complete
* Declared invocation scope: full diagnosed network serialization correction
* Completed scope markers: diagnosis accepted, Bicep dependency chain, regression tests, coupled evidence, local validation
* All remaining active-plan markers: none within declared correction scope
* Status basis: the minimal repository-only correction and complete local validation passed; Azure mutation and retry remain prohibited.

## Execution Summary

Serialized sibling subnet writes and made Function regional VNet integration
wait for the integration subnet and all four private endpoints.

## Completed Work

### Deterministic Network dependency graph

* Related phase or task: section 21.22 correction
* Files: `infra/main.bicep`
* What changed and why: added `integrationSubnet -> verifierSubnet -> privateEndpointSubnet` ordering and made Function creation wait for all four private endpoints while retaining the implicit integration-subnet dependency.
* Completion evidence: compiled graph contains the exact dependency chain with 35 baseline resources plus one conditional verifier role.
* Validation: Bicep lint/build and compiled schema checks passed.

### Regression coverage and evidence

* Related phase or task: section 21.22 correction
* Files: `tests/Redesign.Static.Tests.ps1`, `scripts/Test-WestPredeployment.ps1`, `tests/P0v4.Predeployment.Tests.ps1`, `docs/architecture-redesign.md`, `.azure/deployment-plan.md`, `upgrade-status.md`
* What changed and why: source and compiled tests now reject sibling subnet parallelism, broken subnet ordering, and missing Function private-endpoint waits; diagnosis and stable partial inventory were synchronized.
* Completion evidence: full runner passed with zero failures.
* Validation: 72 static, 146 predeployment, 50 contract, and 30 xUnit checks
  passed, 298 total.

## Implementation-Time Plan and Detail Updates

### Diagnosed failure accepted

* Affected plan area or markers: `.azure/deployment-plan.md` sections 21.21–21.22
* What changed: correlation and stable partial-state evidence are the factual basis for the minimal dependency correction.
* Why: sibling subnet child writes began within milliseconds and produced `AnotherOperationInProgress` for the integration subnet.
* Triggering evidence: correlation `15338a94-3421-43e3-ad79-a1c1aec4e33a`; integration failure `5FA5296CA353907E`; backend operations subsequently succeeded.
* User answer or decision: implement only deterministic serialization and coupled tests/docs; do not mutate Azure.
* Reconciliation performed: write boundary, dependency targets, partial inventory, and separate future validation/retry gates recorded.
* Planning and critique state: implementation in progress; no new design decision required.

## Validation Record

| Check | Scope | Status | Evidence or reason |
|---|---|---|---|
| Bicep lint/build | Main and subscription wrapper | Passed | No warnings or errors |
| Compiled graph/schema | Main resource dependencies and counts | Passed | integration → verifier → private endpoint; Function waits for integration and four private endpoints; 35+1 graph |
| IDE diagnostics | `infra/main.bicep` | Unavailable | IDE MCP service unavailable after two attempts |
| Full local suite | Bicep, compiled graph, static/predeployment/runtime | Passed | 72 static, 146 predeployment, 50 contract, 30 xUnit; 298 total; zero failures |

The protected partial Azure state remains unchanged: 22 indexed resources all
report `Succeeded` under `lock-azfuncsmb-protect` `CanNotDelete`. The integration
subnet, Function App/settings/publishing policies, and direct Function identity
role assignments remain absent. The first authorization was consumed by the
failed attempt; no retry is authorized.

## Pre-Review Reconciliation

* Plan markers and phase details: current.
* Completed-work evidence and handoff prose: current.
* Validation, blockers, remaining work, and follow-up items: current.
* Review readiness: ready for independent review of the repository correction.

## Blockers

* Azure validation/what-if and any retry require a separate reviewed partial-state cycle and explicit authorization.

## Remaining Work

* None within the declared correction scope.

## Follow-Up Items

* Canonical plan list: `.azure/deployment-plan.md`, section 21.22
* Fresh partial-state ARM validation/what-if and retry authorization remain outside this task.

## Return-to-Caller State

* Implementation execution status: Complete
* Declared scope and markers: full correction; all scope markers complete.
* Validation coverage: Bicep/schema and full suite passed; IDE service unavailable.
* Blockers: Azure validation/retry intentionally deferred.
* Current plan and detail updates: diagnosis and partial-state boundary recorded.
* Planning and critique state: current.
* Follow-up items: fresh partial-state validation and explicit retry authorization.
* Review readiness or no-handoff reason: ready for independent review; Azure validation/retry remain separate.
* Continuation owner: user or coordinator.
