---
title: Windows Function Azure Files Dedicated B1 redesign change evidence
description: Factual implementation, revision, review, and deferred-gate record
ms.date: 2026-08-06
ms.topic: reference
---
<!-- markdownlint-disable-file -->

## Status

**Status:** Preparation Complete — Blocked Before Ready for Validation (B1 Quota 0)

**Reviewer disposition:** Repository implementation, rejection remediation,
local-safe validation, and preparation reviews are complete. This artifact does
not claim Ready for Validation or Validated status.

## Changed artifacts

The redesign implementation and support batch changed these owned areas:

* `infra/main.bicep` — Windows Dedicated Basic B1, system identity, VNet
  integration, private/keyless host storage, target File private endpoint,
  private DNS, telemetry, publishing controls, and deterministic RBAC.
* `src/AzureFunctionWithSmb.csproj`, `src/AssemblyInfo.cs`, `src/Program.cs`,
  `src/TargetFilesClientFactory.cs`, `src/WriteFile.cs`, and
  `src/local.settings.json.example` — managed-identity FileREST configuration,
  deterministic credential selection, controlled failures, and preserved
  staging/rename behavior.
* `README.md`, `docs/architecture-redesign.md`, and
  `.copilot-tracking/documentation/2026-08-06-session.md` — redesign,
  deployment, validation, SMB verifier, security, rollback, and cleanup
  guidance.
* `tests/AzureFunctionWithSmb.ContractTests/`,
  `tests/AzureFunctionWithSmb.Tests/`, `tests/Redesign.Static.Tests.ps1`, and
  `tests/redesign-validation-matrix.json` — runtime, xUnit, static/compiled,
  stale-artifact, and deferred Azure/deployed coverage.
* `scripts/Invoke-RedesignValidation.ps1` and
  `scripts/Test-TargetStorageSecurity.ps1` — local validation orchestration and
  read-only target-storage security checks.
* The authoritative redesign plan, `upgrade-status.md`, and
  `.azure/deployment-plan.md` — current readiness and evidence references.

## Executed commands and observed results

The following results were recorded by the implementation and revision owners:

| Command or lane | Observed result |
|---|---|
| `az bicep build --file infra/main.bicep --stdout` | Passed with 0 warnings and 0 errors. |
| .NET restore, Release build, and Release publish | Passed with 0 warnings and 0 errors after a transient parallel WorkerExtensions file lock was avoided by sequential execution. |
| Runtime contract executable | 50/50 passed. |
| Focused xUnit suite | 30/30 passed. |
| Static/compiled redesign and stale-artifact suite | 51/51 passed after ARM resource normalization. |
| `scripts/Test-TargetStorageSecurity.ps1` against `stazfuncsmbpcsz260805` | Read-only checks reported Shared Key disabled, public networking disabled, HTTPS-only enabled, TLS 1.2-or-later, and aggregate compliance true. |
| Documentation/PowerShell/JSON/secret checks | Passed and remain covered by the current 51/51 static suite. |

The complete validation runner and independent revision re-review passed. No
temporary validation artifact or stale deployable ARM JSON remained.

## Final preparation reviews

Rai's final verdict is Green. The review covered credential and data handling,
logging and evidence redaction, identity and role boundaries, public
Function/SCM controls, the manual SMB OAuth gate, verifier access, and cleanup
ownership. Evidence reference: the current Rai final review state confirmed in
the reviewer disposition. Rai history retains the earlier Yellow advisory, and
`.squad/rai/audit-trail.md` contains no separate final audit entry; none is
fabricated here.

Fact Checker's final verification found no material repository contradiction.
It confirmed B1 quota 0 and retained Azure runtime, SCM deployment, FileREST,
SMB, equal-hash, and cleanup proof as unverified external/deployed gates.
Evidence reference: the final Fact Checker verification state returned to the
coordinator. `.squad/fact-checker/audit-trail.md` contains no separate final
entry.

## Review findings and resolutions

| Finding | Resolution | Current state |
|---|---|---|
| Historical `infra/main.json` represented the superseded Y1, Shared Key, public-storage graph. | The stale file was removed. `tests/Redesign.Static.Tests.ps1` now rejects stale deployable templates and checks any retained template against current compiled Bicep. | Resolved and re-reviewed. |
| The validation runner's `-KeepCompiledTemplate` mode could retain an unignored generated template. | Tank removed that mode, moved compilation into a GUID-scoped `tests/.artifacts/<session>/main.json`, and added unconditional cleanup of session/root directories. | Resolved and re-reviewed. |
| Bicep languageVersion 2.0 emits compiled resources as an object rather than the legacy array. | The validator now structurally normalizes both representations and excludes resources marked `existing` from created-resource security checks. | Resolved; 51/51 static checks passed. |
| The redesign evidence artifact did not exist. | This file now exists at the plan's declared `applyTo` path. | Resolved. |

The resolved rejection remains preserved in Squad history/state; it is not an
active readiness decision.

## Preserved target resources

The redesign preserves and references, rather than recreates:

* Resource group `rg-azfuncsmb-dev-eastus2`.
* Storage account `stazfuncsmbpcsz260805`.
* File service `default`.
* Share `poc-data` and its existing data.

No Azure resource was mutated while producing this evidence revision.

## External blockers and prerequisites

* App Service Basic/Regional VM quota must provide capacity for the B1 plan;
  the latest recorded B1 quota remains 0.
* The preserved target account has Shared Key disabled and public networking
  disabled, matching the redesign.
* Managed-identity SMB verification requires separately authorized SMBOAuth
  enablement; the latest read-only state records `smbOAuthSettings=null`.
* Policy, deny assignments, locks, deployment/role permissions, global names,
  CIDR overlap, SCM Entra reachability, and provider state require current
  read-only Azure validation.

## Deferred deployed-only gates

The following have not been claimed as passed:

* ARM validation and what-if for the current Dedicated B1 graph.
* Azure deployment, role creation/propagation, private endpoints, DNS, VNet
  routing, and identity-based host startup.
* Entra-authenticated ZipDeploy, package deployment, restart/cold-start,
  function discovery, Always On, and telemetry.
* Public Function authorization behavior and the complete HTTP contract.
* OAuth FileREST operations, replacement-disabled rename conflicts, cleanup,
  identity/network/storage failure injection, and post-commit ambiguity.
* Shared Key/public-storage denial from deployed paths.
* Independent identity-authenticated SMB read and FileREST/SMB SHA-256
  equality.
* Approved verifier-role and resource cleanup.

No deployment, Azure mutation, commit, push, or branch change was performed by
this revision.
