# Project Context

- **Owner:** Paul Sczurek
- **Project:** Disposable Windows Consumption Function App that writes caller-provided text through FileREST to an SMB-capable Azure Files share and proves byte identity from an independent SMB client.
- **Stack:** .NET 8 isolated Azure Functions, C#, Azure.Storage.Files.Shares, Bicep, Windows Consumption, Azure Storage, Azure Files/SMB, PowerShell
- **Source plan:** `.copilot-tracking/plans/2026-08-05/windows-function-azure-files-poc-plan.instructions.md`
- **Created:** 2026-08-05T18:55:27.332-04:00

## Learnings

- Own deployment guidance, security limitations, operational checks, and cleanup.

## 2026-08-05

- Added `README.md` with credential-safe validation, deployment, FileREST/SMB proof, cleanup, security concessions, and troubleshooting flows.
- Extended `.gitignore` for local settings, generated output, deployment packages, proof downloads, Azurite data, and transient credentials.

📌 Team update (2026-08-05T18:55:27.332-04:00): The canonical decision record now includes the approved FileREST/SMB boundary, HTTP contract, settings, credential constraints, validation evidence, and cleanup requirements documented in the README — decided by Morpheus, Trinity
📌 Team update (2026-08-05T18:55:27.332-04:00): Bicep build and .NET restore/build/publish passed; deployed proof remains environment-dependent and Azurite is missing — decided by Trinity, Neo, Switch

- Revised the deployment plan after reviewer rejection to record completed artifacts and static checks while retaining review, Azure, runtime, and SMB gates.

## 2026-08-06 — Dedicated B1 redesign documentation

- Updated `README.md`, created `docs/architecture-redesign.md`, and recorded the documentation session for the approved private/keyless Dedicated B1 architecture.
- Local documentation checks passed.
- The corresponding infrastructure, managed-identity runtime, and local/static validation batches completed; Azure gates remain deferred.

## 2026-08-06 reviewer rejection revision

- Revised `scripts/Invoke-RedesignValidation.ps1` as the reviewer-selected owner after Switch lockout.
- Removed the unsafe `-KeepCompiledTemplate` path and moved compiled Bicep output into a GUID-scoped `tests/.artifacts/<session>/main.json` directory.
- Added unconditional `finally` cleanup for the session directory and removal of the artifact root when empty, while preserving the original validation failure and reporting cleanup failures.
- Validation passed: 50 runtime contract tests, 29 xUnit tests, and 49 static redesign checks. Removed the stale empty artifact directory; `tests/.artifacts` is absent and `git status --short -- tests/.artifacts` is empty.

## 2026-08-06 SMB verifier documentation synchronization

- Synchronized README and architecture guidance with Trinity's final optional `smbVerifierPrincipalId` and conditional share-scoped `Storage File Data SMB MI Admin` implementation.
- Documented the Bicep 0.46.1 schema limitation and separately authorized `az storage account update --enable-smb-oauth true` gate without inventing a storage property.
- Added nondomain-joined Windows, `AzFilesSmbMIClient`, private DNS, private endpoint, TCP 445, verifier principal, and RBAC propagation prerequisites.
- Recorded that B1 quota remains 0, SMB readiness is still gated, and standard `ILogger` and Application Insights telemetry remains without an OpenTelemetry-specific setting.
- Markdown, PowerShell, JSON, secret, and 43 static redesign checks passed without Azure mutation.

## 2026-08-06 ARM resource normalization revision

- Revised `tests/Redesign.Static.Tests.ps1` as the reviewer-selected owner after Switch lockout.
- Added structural normalization for both legacy ARM resource arrays and Bicep languageVersion 2.0 resource objects/dictionaries.
- Normalized stale-template inspection and compiled-template assertions through the same resource path.
- Excluded structurally marked `existing` storage resources from the created-storage security assertion without special-casing symbolic names.
- Preserved B1, system identity, Always On, VNet integration, private keyless storage, private DNS, role, and stale-template assertions.
- Complete validation passed: 50 contract tests, 30 xUnit tests, and 51 static checks. No validation artifact directory or generated deployable ARM JSON remained.

## 2026-08-06 preparation readiness record revision

- Independently revised the deployment plan, current redesign plan, change evidence, and upgrade status after final implementation validation and review completion.
- Set the exact current status to `Preparation Complete — Blocked Before Ready for Validation (B1 Quota 0)` without claiming Ready for Validation or Validated.
- Recorded Bicep and .NET restore/build/publish with 0 warnings/errors, 50/50 contract tests, 30/30 xUnit tests, and 51/51 static checks.
- Recorded Rai final Green preparation verdict from current review state without inventing a final audit artifact.
- Recorded Fact Checker final verification: no material repository contradiction, B1 quota 0 confirmed, and Azure runtime/SCM/FileREST/SMB/hash/cleanup proofs unverified.
- Preserved quota, capacity, policy, permission, CIDR, naming, SMB OAuth/verifier, ARM validation/what-if, deployment authorization, runtime, hash, evidence, and cleanup gates.

## 2026-08-06 West US 2 documentation synchronization

- Migrated executable README and architecture guidance to the locked West US 2 resource group, Function, host storage, and newly created target storage.
- Documented `infra/main.subscription.bicep`, its four-parameter contract, the 35-resource baseline, optional verifier role, and subscription-scope validation/deployment flow.
- Recorded registered Network/Compute/Quota providers, contradictory quota telemetry, and the successful temporary B1 create/delete as practical but nonfinal admission evidence.
- Removed East target execution dependencies while retaining East/Canada facts only as historical inventory and architecture context.
- Clarified that the user deleted the temporary West app/plan, the East-named test RG is observed empty, and Defender-managed or unrelated resources remain outside cleanup.
- Preserved the keyless/private design, post-deployment SMB OAuth gate, verifier prerequisites, FileREST/SMB boundary, runtime proof gates, and destructive-cleanup safeguards.
- Local validation passed: both Bicep scopes linted/compiled, 50/50 contract tests, 30/30 xUnit tests, 56/56 static checks, Markdown/PowerShell/JSON/link/secret/cross-contract checks, and no generated template or test artifacts remained. Repository CI is pending.

📌 Team update (2026-08-06T17:48:28.165-04:00): West US 2 infrastructure, subscription wrapper, runtime compatibility, and validation completed alongside the synchronized documentation. Batch results were 56 static, 50 contract, and 30 xUnit checks passed; Azure/deployed proof remains deferred — approved by Morpheus.

## 2026-08-06 PremiumV4 P0v4 documentation and safety update

- Replaced current B1 execution guidance with Windows Dedicated PremiumV4 P0v4 and corrected the deleted West test evidence.
- Documented accepted public Function/SCM exposure, Function authorization, Entra SCM, disabled basic publishing credentials, and private-only storage.
- Documented the wrapper-created `lock-azfuncsmb-protect` `CanNotDelete` lock and exact authorized unlock/verification workflow before separately confirmed resource-group deletion.
- Clarified that parameterized SMB MI Admin is persistent, not PIM or time-bound, and added exact share-scoped assignment removal and absence verification after proof.
- Switched operator commands to canonical `.azure/validation.parameters.json`.
- Added fail-closed predeployment semantics and separated repository, ARM-validation, and deployment readiness.
- Complete local validation passed: 50 contract, 30 xUnit, 67 static, and 19 predeployment tests; .NET build had 0 warnings/errors. Azure ARM validation, what-if, deployment, runtime, SMB, and cleanup remain pending.
- Synchronized Trinity's stable wrapper details: three compiled symbols, one inherited RG lock after the application deployment, unchanged safe parameters, and secret-free lock/storage/VNet/Function outputs.
- Synchronized Switch's stable fail-closed contract and current supporting result: ARM-validation predicate true, deployment readiness false, exit 1; contradictory/nonpositive quota and incomplete external gates remain closed.

📌 Team update (2026-08-06T22:50:25.316-04:00): P0v4 infrastructure, fail-closed validation, and runtime verification completed alongside synchronized documentation. Integrated results: 67 static, 19 predeployment, 50 contract, and 30 xUnit passed; Azure/deployment and cleanup gates remain deferred — approved by Morpheus.
