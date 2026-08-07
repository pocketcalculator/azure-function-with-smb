# Azure Upgrade Status

> **Status:** Deployment Failed — Network Serialization Fix Implemented; No Retry Authorized

Updated: 2026-08-07T11:33:25-04:00

## Current Authority

1. `.azure/deployment-plan.md`, section 21.
2. `.copilot-tracking/plans/2026-08-06/west-us-2-p0v4-implementation-plan.instructions.md`.
3. This status summary.

Sections 1–20 of the deployment plan and earlier Consumption, B1, East, and
Canada plans are non-executable history. The deleted West test deployment
proved PremiumV4 `P0v4`, not B1. No successful-B1 claim is current evidence.

## Locked Contract

| Property | Value |
|---|---|
| Region | `westus2` |
| Resource group | `rg-azfuncsmb-dev-westus2` |
| Hosting | Windows Dedicated PremiumV4 `P0v4`, one instance, Always On |
| Function | `func-azfuncsmb-pcsz-wus2-260806` |
| Plan | `func-azfuncsmb-pcsz-wus2-260806-plan` |
| Host storage | `stafsmbhostwus2260806` |
| Target storage/share | `stafsmbdatawus2260806/default/poc-data` |
| Main graph | 35 baseline resources plus conditional verifier role |
| Wrapper | RG creation, deterministic RG `CanNotDelete` lock, then nested application deployment |

Retained contracts:

* .NET 8 isolated and system-assigned Function identity.
* Separate newly created keyless/private host and target storage.
* VNet integration, three dedicated subnets, four private endpoints/DNS
  services, and exact identity scopes.
* Public function-key-protected Function HTTPS.
* Public Entra-authenticated SCM with FTP/SCM basic credentials disabled.
* Public Function/SCM exposure is an accepted user-selected POC trade-off; it
  is not network-restricted ingress.
* Storage data-plane services remain private-only.
* `WEBSITE_RUN_FROM_PACKAGE=1` and Entra ZipDeploy.

## Phase Progress

| Phase | Status |
|---|---|
| Assess | Complete — P0v4 evidence correction and user selection recorded |
| Plan/Design Review | Complete — section 21 contracts and ownership locked |
| Implement | Complete locally — diagnosed subnet/Function dependency serialization passes |
| Independent review | Pending review of the network serialization correction |
| Azure Validate | Prior proof consumed by failed attempt; fresh partial-state validation/what-if deferred |
| Deploy | One authorized attempt failed; no retry is authorized |

## Required Repository Actions

### Trinity

Complete:

* Infrastructure SKU/tier is `P0v4`/`PremiumV4`, capacity one.
* A deterministic `lock-azfuncsmb-protect` RG-scope `CanNotDelete` lock is
  applied after resource-group creation and before the nested application
  deployment. It protects partial-failure resources while permitting normal
  create and update operations.
* The application graph remains 35 baseline resources plus one conditional
  verifier assignment.
* `.azure/validation.parameters.json` contains only West wrapper parameters:
  `location`, `resourceGroupName`, and `tags`.
* Main, wrapper, and lock-module Bicep lint/build passed. Compiled schema,
  count, storage-security, output-safety, SKU, lock-ordering, and parameter
  checks passed. IDE diagnostics returned no findings for `infra/main.bicep`.
* The diagnosed correction serializes `integrationSubnet -> verifierSubnet ->
  privateEndpointSubnet`; Function creation waits for the integration subnet
  and all four private endpoints.
* Post-correction validation passed with 72 static, 146 predeployment,
  50 contract, and 30 xUnit checks, 298 total. Bicep lint/build was clean. The IDE
  diagnostics service was unavailable during this correction run.

### Switch

Complete:

* Predeployment accepts no caller arguments and exits nonzero whenever any
  independently verified deployment gate is incomplete.
* Exactly one positive known Microsoft.Web usage entry is required; all unsafe
  telemetry states fail closed.
* Prior P0v4 create/delete history is removed as a gate.
* Official validation binds canonical compiled template, parameters, package,
  exact target contract, current hashes, and 37/0/0 what-if.
* Human authorization is handled by the orchestrator, not a script switch or
  local authorization file.

### Tank

Complete:

* README, architecture documentation, and status narrative use P0v4.
* Public Function/SCM ingress is documented as accepted and not
  network-restricted.
* Lock protection and authorized unlock-before-cleanup are documented.
* The parameterized SMB MI Admin assignment is documented as persistent and
  explicitly removable after proof, without PIM or time-bound claims.

### Neo

Complete:

* The URI and managed-identity runtime remains SKU-neutral.
* No runtime source change is required for P0v4.

Lock-order remediation and independent regression coverage are complete.
Morpheus approved the Ready for Validation transition and Rai returned Green
with no blockers.

## Capacity and Provider Evidence

Microsoft.Network, Microsoft.Compute, and Microsoft.Quota were registered under
prior authorization. Their current state must be rechecked before validation.

Prior P0v4 create/delete history is not a readiness gate. The current technical
disposition is `UnsupportedAdvisory`, not a positive quota claim. The exact
sentinel and supporting Microsoft.Web, Microsoft.Compute, SKU/location,
canonical-hash, target-binding, ARM validation, and 37/0/0 what-if gates passed
under the accepted disposable, data-free POC model.

## Protection and Cleanup

The preferred protection is one RG-scope `CanNotDelete` lock deployed after
resource-group creation and before the nested application graph. It protects
partial-failure, target, and network resources through inheritance while
permitting normal creation and update operations.

Cleanup requires exact inventory and data/ownership checks, explicit unlock
authorization, exact lock deletion and verification, then separate destructive
authorization. Defender-managed Event Grid topics,
`StorageAntimalwareSubscription`, and unrelated resources are never targets.

When `smbVerifierPrincipalId` is supplied, the share-scoped SMB MI Admin role
persists. After proof, remove the parameter, review exact assignment deletion,
obtain unlock authorization if applicable, remove the assignment under cleanup
authorization, and verify absence.

## Readiness Sequence

1. Complete independent review of the serialization correction.
2. Reconcile the locked 22-resource partial state without mutation.
3. Run a fresh partial-state ARM validation and reviewed what-if.
4. Recheck time-sensitive policy, permissions, locks, capacity, and names.
5. Obtain new explicit deployment authorization before any retry.

The resource group now exists and is protected by
`lock-azfuncsmb-protect`. Fresh validation must evaluate the current partial
state; do not use the consumed predeployment proof as retry authorization.

## Current Blockers

* Independent review of the revised final-recheck and canonical-artifact gate.
* New explicit orchestrator authorization for one deployment attempt.
* SMBOAuth, runtime, SMB proof, unlock, and cleanup gates.

No automatic retry, deployment, SMBOAuth change, unlock, cleanup, provider
change, quota request, commit, push, or branch change is authorized.

Latest full local validation: Bicep lint/build and .NET restore/build/publish
passed with 0 warnings and 0 errors; 50/50 runtime contract, 30/30 xUnit,
76/76 static/compiled, 139/139 predeployment, and 109/109 governance overlay
tests passed, 404/404 total.

Accepted POC risk: local canonical evidence is tamperable by a workspace
writer. This is acceptable for the operator-controlled, disposable, data-free
experiment and is not a production authorization design.

Current Azure evidence is the stable locked partial state: 22 indexed
resources all report `Succeeded` and are protected by
`lock-azfuncsmb-protect` `CanNotDelete`. The P0v4 plan, storage/share, VNet
private-endpoint and verifier subnets, four private endpoints/NICs, DNS
zones/links, Log Analytics, and Application Insights exist. The integration
subnet, Function App, settings, publishing policies, and direct Function
identity role assignments are absent. Correlation
`15338a94-3421-43e3-ad79-a1c1aec4e33a` and failure
`5FA5296CA353907E` identify sibling subnet concurrency. Fresh Provider
validation and full what-if passed at exactly 9 Create / 0 Modify / 0 Delete /
25 Ignore / 0 NoChange. The final post-query snapshot and canonical full
what-if are hash-bound to the short-lived pre-attempt result. No Azure
mutation was performed during this correction.
