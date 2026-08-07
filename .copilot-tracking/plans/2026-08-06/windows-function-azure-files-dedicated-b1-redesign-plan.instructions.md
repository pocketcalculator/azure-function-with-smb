---
description: Implement and validate the approved Windows Dedicated B1 Function and private keyless Azure Files redesign
applyTo: '.copilot-tracking/changes/2026-08-06/windows-function-azure-files-dedicated-b1-redesign-changes.md'
status: 'Preparation Complete — Blocked Before Ready for Validation (B1 Quota 0)'
---
<!-- markdownlint-disable-file -->

# Windows Function and Azure Files Dedicated B1 Redesign Plan

> **Authority:** Current implementation and validation plan
>
> **Status:** Preparation Complete — Blocked Before Ready for Validation (B1 Quota 0)
>
> This plan supersedes
> `.copilot-tracking/plans/2026-08-05/windows-function-azure-files-poc-plan.instructions.md`.
> It does not authorize Azure mutation, deployment, quota requests, policy
> changes, role assignments, destructive cleanup, commits, pushes, or branch
> changes.

## Authority and Conflict Resolution

Use this hierarchy when planning artifacts differ:

1. `.azure/deployment-plan.md`, sections 16 and 17 — authoritative Azure
   architecture, approved ingress, locked cross-owner contracts, deployment
   ordering, preservation rules, and external gates.
2. `.squad/decisions.md`, section **Dedicated B1 Redesign Decisions** — binding
   approved decisions and owner-specific implementation decisions.
3. This plan — authoritative current checklist and readiness handoff.
4. `upgrade-status.md` — concise workflow status and gate summary.
5. Research and evidence — factual support and observed results, not execution
   authority.
6. The 2026-08-05 plan, details, log, and changes record — preserved historical
   Consumption evidence only.

No historical Consumption, EP1, Shared Key, public-storage, key-listing, or
content-share instruction overrides the Dedicated B1 contracts.

## Approved Design

Paul Sczurek approved:

* Windows .NET 8 isolated Azure Functions on a Dedicated App Service Basic B1
  plan with Always On.
* A system-assigned Function identity.
* A separate keyless Functions host storage account with private Blob, Queue,
  and Table endpoints.
* Reuse of existing
  `stazfuncsmbpcsz260805/default/poc-data`, subject to non-destructive
  compatibility checks.
* Managed-identity FileREST through the normal target share URI and File
  private endpoint.
* Share-scoped `Storage File Data Privileged Contributor` for the Function.
* A dedicated VNet with separate integration, private-endpoint, and verifier
  subnets.
* Linked private DNS zones for Blob, Queue, Table, and File.
* Local `WEBSITE_RUN_FROM_PACKAGE=1` packaging and Microsoft
  Entra-authenticated ZipDeploy.
* Public Function HTTPS protected by function authorization.
* Public SCM HTTPS with basic publishing credentials disabled.
* Private-only host and target storage services.
* Independent identity-authenticated SMB verification with SHA-256 comparison.

Exact names, CIDRs, settings, role IDs and scopes, dependencies, and ownership
are locked in `.azure/deployment-plan.md` section 17.

## Current Implementation Checklist

### Phase 1: Architecture and Approval

- [x] Assess Windows Consumption failure and policy conflict.
- [x] Assess standard EP1 and keyless EP1 alternatives.
- [x] Select Windows Dedicated Basic B1.
- [x] Approve public Function and public SCM ingress controls.
- [x] Complete pre-work Design Review.
- [x] Lock settings, identities, role scopes, network topology, deployment
      strategy, resource preservation, and owner boundaries.
- [x] Mark the original 2026-08-05 plan as superseded historical content.

### Phase 2: Runtime

- [x] Replace target connection-string settings with `TargetFilesShareUri`.
- [x] Add `Azure.Identity`.
- [x] Use system-assigned `ManagedIdentityCredential` for Azure-hosted
      execution.
- [x] Use a bounded explicit developer credential chain only for local
      Development outside Azure.
- [x] Create the singleton token-authenticated `ShareClient` with
      `ShareTokenIntent.Backup`.
- [x] Preserve the HTTP contract, staging upload, replacement-disabled rename,
      lease/metadata cleanup, cancellation, and safe logging behavior.
- [x] Add focused URI, credential, client-option, conflict, and controlled
      failure tests.
- [x] Complete independent functional and security review of the current
      runtime and tests.

### Phase 3: Infrastructure

- [x] Replace the source Bicep graph with Windows Dedicated B1 and Always On.
- [x] Model the Function system-assigned identity.
- [x] Model separate private, Shared Key-disabled host storage.
- [x] Reference the existing target account, file service, and share without
      recreating them.
- [x] Model the VNet, delegated integration subnet, private-endpoint subnet,
      and verifier subnet.
- [x] Model host Blob, Queue, and Table plus target File private endpoints,
      private DNS zones, links, and zone groups.
- [x] Model exact host, target-share, and telemetry roles with
      `principalType: ServicePrincipal`.
- [x] Model identity-based host settings, target share URI,
      Entra-authenticated telemetry, run-from-package, public Function/SCM
      ingress, and disabled FTP/SCM basic publishing credentials.
- [x] Compile current `infra/main.bicep` without template diagnostics.
- [x] Remove or replace every stale executable compiled template representing
      Consumption, Shared Key, public storage, or `listKeys`.
- [x] Add a validation gate that detects stale executable infrastructure
      artifacts, not only current Bicep source.
- [x] Obtain independent integration re-review after the stale-template
      rejection is resolved by the assigned revision owner.

The stale historical `infra/main.json` was removed. A durable static gate now
rejects stale deployable templates and compares any retained compiled template
with the current Bicep output. Independent re-review passed after the validator
normalized both languageVersion 2.0 object resources and legacy resource
arrays.

### Phase 4: Documentation and Operations

- [x] Update `README.md` for the Dedicated B1 workflow.
- [x] Create `docs/architecture-redesign.md`.
- [x] Document the original architecture, failure, policy conflict,
      alternatives, redesign, cost, validation, rollback, and cleanup.
- [x] Document Entra ZipDeploy, function-key header handling, private DNS,
      identity-based SMB verification, and evidence hygiene.
- [x] Preserve historical evidence qualifiers.
- [x] Complete final Fact Checker and Rai preparation review after integration
      reapproval.

### Phase 5: Local-Safe Validation

- [x] Add the redesign validation matrix.
- [x] Add runtime contract and xUnit tests.
- [x] Add Bicep/runtime/documentation static contract checks.
- [x] Add the local validation runner.
- [x] Rerun the complete current Bicep, .NET, test, package-root, package-hash,
      forbidden-token, and stale-artifact suite after revision.
- [x] Create the new redesign changes/evidence artifact declared by this
      plan's `applyTo`.
- [x] Record tool versions, commands, results, reviewer dispositions, and
      deferred gates without copying historical Consumption results.

Final local-safe evidence records Bicep and .NET restore/build/publish with zero
warnings and errors, 50/50 runtime contract tests, 30/30 xUnit tests, and 51/51
static, compiled-template, and stale-artifact checks.

Rai's final preparation verdict is Green for credential and data handling,
logging/evidence redaction, identity and role boundaries, public Function/SCM
controls, the SMB OAuth/verifier flow, and cleanup ownership. The evidence
reference is the current Rai final review state confirmed by the coordinator.
Rai's history retains the earlier Yellow advisory, while
`.squad/rai/audit-trail.md` has no separate final entry and is not represented
as one.

Fact Checker's final preparation verification found no material repository
contradiction. It explicitly leaves Azure runtime, SCM, FileREST, SMB, hash,
and cleanup proofs unverified and confirms B1 quota 0. The evidence reference
is the final Fact Checker verification state returned to the coordinator;
`.squad/fact-checker/audit-trail.md` has no separate final entry.

### Phase 6: Read-Only Azure Preparation Gates

These checks are required before **Ready for Validation**:

- [ ] Confirm subscription
      `f941228c-d6df-4b2f-93e0-2221773d2ba1`, resource group, and region.
- [ ] Confirm Windows B1 availability and at least one available `Basic VMs`
      quota unit.
- [ ] Confirm at least one available `Total Regional VMs` quota unit.
- [ ] Confirm Function App and host storage name availability.
- [ ] Confirm required providers are registered; do not register without
      authorization.
- [ ] Confirm applicable policy assignments, effective deny/modify behavior,
      deny assignments, and locks.
- [ ] Confirm the deployment principal can validate the graph and create the
      exact resources and role assignments after authorization.
- [ ] Confirm `10.40.0.0/24` and its three locked subnets do not overlap
      existing or connected networks.
- [ ] Confirm preserved target account/share compatibility, data preservation,
      Shared Key-disabled state, public-network-disabled state, and private
      endpoint/RBAC feasibility.
- [ ] Confirm public SCM reachability and Microsoft Entra deployment
      authorization with basic publishing credentials disabled.
- [ ] Confirm a supported least-privilege identity-based SMB verifier method.
- [ ] Obtain separate authorization for
      `az storage account update --enable-smb-oauth true`, verify
      `smbOAuthSettings.isSmbOAuthEnabled=true`, supply the verifier principal,
      and allow RBAC propagation.
- [ ] Prepare the supported nondomain-joined verifier with
      `AzFilesSmbMIClient`, private DNS, private endpoint reachability, and TCP
      445.
- [ ] Run ARM validation and what-if only after the current hold permits those
      read-only Azure operations.

Read-only checks do not authorize resource creation or configuration changes.

### Phase 7: Deployment and Deployed Validation

These gates remain pending separate Azure-mutation authorization:

- [ ] Deploy only the reviewed Dedicated B1 graph.
- [ ] Prove the existing target account/share were preserved.
- [ ] Prove host and target storage Shared Key remain disabled and public
      networking remains disabled.
- [ ] Prove all four private endpoint connections and normal-name private DNS.
- [ ] Prove system identity replication and direct RBAC propagation.
- [ ] Prove the Functions host starts with identity-based host storage.
- [ ] Publish the immutable package through Entra-authenticated ZipDeploy and
      record package SHA-256 and deployment ID.
- [ ] Prove SCM and FTP basic publishing credentials remain disabled.
- [ ] Prove public Function authorization rejects missing/invalid keys and
      accepts `x-functions-key`.
- [ ] Run the complete HTTP contract and controlled failure matrix.
- [ ] Prove FileREST OAuth, backup intent, staging/rename, conflict, and
      cleanup behavior.
- [ ] Prove public storage access and Shared Key requests fail.
- [ ] Prove restart, cold-start, Always On, function discovery, and telemetry.
- [ ] Read the Function-created bytes with a different identity over SMB and
      prove equal SHA-256.
- [ ] Complete post-deployment security, Fact Checker, Rai, and final
      acceptance reviews.
- [ ] Request separate approval before destructive cleanup.

## Ready for Validation Entry Criteria

Preparation may advance to **Ready for Validation** only when:

1. The stale executable template rejection is resolved by the assigned new
   revision owner. **Resolved:** stale JSON removed and a durable stale-template
   gate added.
2. Integration re-review returns APPROVE. **Resolved.**
3. Current static Bicep, .NET, tests, packaging, forbidden-token, and
   stale-artifact checks pass. **Resolved:** Bicep and .NET passed with zero
   warnings/errors; contract 50/50, xUnit 30/30, and static 51/51 passed.
4. The redesign evidence artifact exists and distinguishes executed checks
   from external and deployed gates. **Resolved by the declared changes
   artifact.**
5. Security, Fact Checker, and Rai preparation reviews have no blocking
   findings. **Resolved:** Rai Green; Fact Checker found no material repository
   contradiction.
6. Every read-only Azure gate is either passed or recorded as an explicit
   blocker with no Azure mutation. **Blocked:** B1 quota is verified at 0.

Ready for Validation does not itself authorize deployment.

## Remaining Load-Bearing Risks

* B1 quota is verified at 0 and blocks advancement before Ready for Validation.
* Policy or deny assignments may block the resource graph, public Function/SCM
  ingress, private DNS, role assignments, or basic-auth policy resources.
* Locked CIDRs may overlap connected networks.
* Global names may no longer be available.
* System identity replication and RBAC propagation may delay startup.
* Azure Files lease and metadata behavior under OAuth requires deployed proof.
* Rename may commit server-side before a network failure reaches the client.
* Entra-authenticated ZipDeploy must be verified with the actual deployment
  identity.
* Managed-identity SMB support and least-privilege verifier scope remain
  environment-dependent.

## Preservation and Rollback

Never recreate, replace, or delete:

* `stazfuncsmbpcsz260805`
* File service `default`
* Share `poc-data`
* Existing target data
* Historical plans, research, decisions, and deployment evidence

Rollback must not enable Shared Key or public storage networking. Destructive
cleanup requires separate approval.

## Evidence Contract

The authoritative redesign evidence destination is:

`.copilot-tracking/changes/2026-08-06/windows-function-azure-files-dedicated-b1-redesign-changes.md`

It must record:

* Exact commands and observed results.
* Static, read-only Azure, deployed, and cleanup lanes separately.
* Package and content SHA-256 values.
* Safe resource names, UTC timestamps, correlation IDs, statuses, and
  deployment identifiers.
* Deferred, blocked, skipped, unavailable, and pending-CI gates accurately.
* No tokens, keys, connection strings, SAS values, caller data, caller file
  names, private IP addresses, or raw SDK exceptions.

The 2026-08-05 changes record remains authoritative only for the historical
Consumption attempt.
