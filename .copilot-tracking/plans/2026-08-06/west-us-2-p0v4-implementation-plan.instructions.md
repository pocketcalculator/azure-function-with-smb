---
description: Implement and validate the approved West US 2 PremiumV4 P0v4 redesign
status: 'Partial-resume admission revision in progress; no retry authorized'
---
<!-- markdownlint-disable-file -->

# West US 2 PremiumV4 P0v4 Implementation Plan

> **Status:** Partial-resume admission revision in progress; no retry authorized
>
> **Authority:** `.azure/deployment-plan.md` section 21

## Locked Architecture

* Windows Dedicated PremiumV4 `P0v4`, one instance, Always On.
* Region `westus2`; RG `rg-azfuncsmb-dev-westus2`.
* Function `func-azfuncsmb-pcsz-wus2-260806`.
* Plan `func-azfuncsmb-pcsz-wus2-260806-plan`.
* Host storage `stafsmbhostwus2260806`.
* Target storage `stafsmbdatawus2260806/default/poc-data`.
* .NET 8 isolated and system-assigned Function identity.
* Separate private/keyless host and target storage.
* Existing locked VNet, three subnets, four private endpoints/DNS services,
  exact RBAC scopes, and Entra ZipDeploy.
* Public function-key Function ingress and public Entra SCM are an accepted
  user-selected POC trade-off. Storage remains private-only.
* Main application baseline remains 35 resources plus the conditional verifier
  assignment. The subscription wrapper creates the RG, applies one
  resource-group `CanNotDelete` lock, and then starts the nested application
  deployment.

The deleted West test deployment proved P0v4. It did not prove B1. No current
readiness artifact may use a successful-B1 claim.

## Trinity — Infrastructure, Protection, and Parameters

- [x] Change App Service SKU/tier to `P0v4`/`PremiumV4`.
- [x] Preserve Windows, one instance, Always On, system identity, and all locked names.
- [x] Preserve the 35-resource nested application graph.
- [x] Add one RG-scope `CanNotDelete` lock after RG creation and before the nested deployment.
- [x] Verify the lock protects partial-failure resources without blocking normal initial deployment or permitted updates.
- [x] Ensure cleanup requires explicit lock removal before protected deletion.
- [x] Keep `.azure/validation.parameters.json` limited to wrapper-safe West parameters.
- [x] Build/lint both Bicep scopes and record nested/wrapper counts.

## Switch — Fail-Closed Predeployment and Tests

- [x] Make incomplete deployment gates return a nonzero exit code.
- [x] Treat CLI, parsing, missing-match, unsupported-shape, and malformed-data failures as closed.
- [x] Parse Microsoft.Web top-level arrays and `{ value: [...] }` responses.
- [x] Parse usage names represented as strings or `{ value, localizedValue }`.
- [x] Remove every B1-success capacity fallback.
- [x] Require P0v4 evidence plus ARM validation, reviewed what-if, and explicit deployment authorization.
- [x] Test `0`, negative, missing, contradictory, and valid P0v4 quota/capacity cases.
- [x] Test P0v4 SKU/tier, lock ordering, safe parameters, persistent verifier role, and stale execution guidance.
- [x] Publish fresh P0v4 repository evidence.

ARM validation and reviewed what-if remain authoritative capacity/policy proof.
The prior P0v4 create/delete is supporting evidence only.

## Tank — Documentation and Status

- [x] Replace current B1 execution guidance with P0v4.
- [x] Describe public Function/SCM exposure as accepted, not network-restricted.
- [x] Preserve function authorization, Entra SCM, disabled basic auth, and private-only storage.
- [x] Document the `CanNotDelete` protection and authorized unlock-before-cleanup sequence.
- [x] State that parameterized SMB MI Admin RBAC persists until explicitly removed.
- [x] Document removal of the verifier assignment after proof.
- [x] Do not claim PIM, eligibility, automatic expiry, or time-bound role behavior.
- [x] Remove false successful-B1 claims from current readiness/evidence.

## Neo — Runtime Verification

- [x] Confirm the URI/managed-identity runtime remains SKU-neutral.
- [x] Confirm no runtime changes are required.

## Independent Reviews

- [x] Completed P0v4 Switch, Tank, and Neo work is synchronized with the
      repository evidence and integrated local-safe results.
- [x] Complete lock-order remediation for the prior Rai Yellow findings.
- [x] Complete independent regression coverage, superseded by the current
      serialization-fix totals: 72/72 static checks, 146/146 predeployment
      checks, 50/50 contract checks, and 30/30 xUnit tests, 298/298 total.

The prior Rai Yellow findings are remediated. Morpheus approved the Ready for
Validation transition and Rai returned Green with no blockers.

## Dozer — Independent Tri-State Quota Admission Revision

- [x] Replace the rejected binary positive-quota gate with the approved
      `PositiveKnown`, `UnsupportedAdvisory`, and `Blocked` dispositions.
- [x] Preserve the canonical no-argument preflight and omit caller truth,
      authorization, signing, nonce, and retry controls.
- [x] Require strict sentinel-only supporting quota diagnosis, Compute
      capacity, West US 2 P0v4 availability, exact target bindings, fresh
      canonical hashes, and exactly 37 Create / 0 Modify / 0 Delete.
- [x] Add the comprehensive tri-state regression matrix and synchronize only
      directly coupled documentation and evidence contracts.
- [x] Pass the complete local validation/build suite.
- [x] Regenerate canonical proof through the official Azure Validate workflow
      without deployment or resource mutation, then record the live
      disposition and readiness.

Morpheus rejected the binary hard-blocking quota revision. Dozer independently
owns this revision. Apoc, Switch, Trinity, and Neo are locked out of this
artifact revision and do not participate.

## Consumed Initial Validation Gate

The original repository, validation, and review gates passed:

* [x] Morpheus Approved and Rai Green.
* [x] Canonical ARM validation and 37/0/0 what-if passed for the clean state.
* [x] Paul authorized one attempt with no retry.

The canonical proof and tri-state preflight established technical
`ReadyForDeployment=true` with `UnsupportedAdvisory` for the consumed first
attempt. That attempt failed with `AnotherOperationInProgress`. No retry is
authorized.

## Current Retry Gate

* [x] Complete independent review of the serialization correction.
* [ ] Complete fresh ARM validation and reviewed what-if against the protected
      22-resource partial state.
* [ ] Recheck time-sensitive external gates and regenerate canonical proof and
      technical preflight evidence.
* [ ] Obtain new explicit authorization before any second attempt.

## Morpheus — Exact Partial-Resume Admission Revision

Rai reassigned this rejected infrastructure/validator revision to Morpheus.
Trinity and Dozer are locked out of the revision and do not advise or
co-author it. Morpheus may implement but may not independently review the
result.

* [x] Normalize writable live defaults in Bicep: four DNS-link
      `resolutionPolicy` values and VNet `privateEndpointVNetPolicies`.
* [x] Remove the create-only `enabledProtocols` share reassertion while
      preserving the Standard StorageV2 SMB contract and post-deployment SMB
      verification.
* [x] Preserve subnet serialization, private storage, keyless access, exact
      RBAC, deterministic lock protection, and all existing security
      properties.
* [x] Extend official validation for exact pristine and diagnosed
      partial-resume modes without caller truth switches.
* [x] Persist a fresh full-payload what-if and exact live inventory snapshot
      bound to canonical template, parameter, and package hashes.
* [x] Enforce the reviewed partial-resume resource/property tuple allowlist;
      reject every unlisted change and every delete.
* [x] Bind technical preflight to the exact proof, inventory, hashes, mode,
      timestamps, and expiry while keeping `ReadyForDeployment=false` until
      independent review.
* [x] Add positive and adversarial regression coverage for mode, tuples,
      counts, security, RBAC, lock/inventory, freshness, and hash drift.
* [x] Run Bicep lint/build/schema, the complete local suite, Provider ARM
      validation, and full structured what-if without deployment or mutation.

The implementation is complete but the fresh live evidence is rejected rather
than review-ready. Two unexpected network security groups now exist; one is
attached to `snet-private-endpoints`. The resulting what-if is
9 Create / 11 Modify / 0 Delete / 7 Ignore / 17 NoChange instead of the pinned
9 / 10 / 0 / 5 / 18 contract. Canonical proof was not issued,
`ReadyForDeployment=false`, and no retry or Azure mutation is authorized.

## SMB Verifier and Cleanup Lifecycle

When `smbVerifierPrincipalId` is supplied, the SMB MI Admin assignment is
persistent. After proof, remove the parameter, review exact assignment deletion,
obtain unlock authorization if needed, remove the assignment under cleanup
authorization, verify absence, and retain/reapply required protection.

Azure cleanup requires exact inventory, ownership/data checks, explicit unlock
authorization, lock removal verification, and separate destructive
authorization. Defender-managed and unrelated resources remain out of scope.

## External Gates

* Proof freshness and execution-time P0v4 admission.
* Time-sensitive policy, permissions, locks, names, providers, and CIDRs.
* Independent review and fresh partial-state ARM validation/what-if for the
  serialization correction.
* New explicit authorization before any second attempt.
* Runtime identity/RBAC/DNS/private endpoint/package/startup propagation and
  private-path verification.
* Manual SMBOAuth authorization and read-back.
* Verifier identity, supported client, private path, TCP 445, SMB read, and
  equal SHA-256.
* Explicit unlock and destructive cleanup authorization.
