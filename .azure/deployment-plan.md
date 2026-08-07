# Azure Deployment Plan

> **Status:** Validated — Governance-Safe West US 2 Partial-Resume Overlay; Deployment Authorization Separately Required

Generated: 2026-08-05T19:06:30-04:00
Updated: 2026-08-07T21:07:47Z

This document is the source of truth for preparing, validating, deploying, proving, and cleaning up the disposable Azure proof of concept. **Only section 21 is executable current planning authority.** Sections 1 through 20 are non-executable history and supporting evidence, including the original Consumption design, East Dedicated B1 design, declined Canada assessment, and superseded West B1 contract. Where any earlier text conflicts with section 21, section 21 wins. Azure mutation, deployment, quota requests, policy changes, role assignments, commits, pushes, branch changes, and destructive actions remain separately gated.

---

## 1. Project Overview

**Goal:** Build a disposable proof of concept in which a .NET 8 isolated Azure Function on Windows Consumption accepts bounded UTF-8 text through an HTTP endpoint and writes it to an SMB-enabled Azure Files share through Azure Files FileREST over HTTPS. An independent trusted Windows client will later read the same file through SMB 3.x and prove byte identity with SHA-256 hashes.

**Path:** New Project

**Classification:** Greenfield, disposable proof of concept

**Primary protocol boundary:**

```text
HTTP client
  -> Windows Consumption Function App
  -> Azure Files FileREST endpoint over HTTPS 443
  -> Azure Files target share
  <- Windows SMB client over SMB 3.x and TCP 445
```

The Function App does not mount the share and does not use SMB transport. Only the independent Windows validation client uses SMB.

### Scope

Included:

* A parameterized Bicep resource graph.
* One .NET 8 isolated HTTP-triggered Function project.
* One Standard LRS StorageV2 account.
* One explicit 100 GiB Azure Files target share.
* Windows Consumption hosting.
* Credential-safe local, static, Azure, deployed, negative, FileREST, and SMB validation procedures.
* Cleanup of credentials, local artifacts, mappings, and disposable Azure resources.

Excluded from the baseline:

* Production private networking.
* Managed-identity FileREST and data-plane RBAC.
* Directory-backed SMB authentication.
* A custom Function App storage mount.
* Direct UNC access from Function code.
* Automated CI/CD deployment.
* Durable telemetry storage unless separately approved.

---

## 2. Requirements

| Attribute | Value |
|-----------|-------|
| Classification | POC |
| Scale | Small; bounded manual validation traffic |
| Budget | Cost-optimized and disposable |
| Availability | Single region; no production SLA objective |
| Compliance | No stated regulated-data requirement; test content only |
| Subscription | `msft-mcaps-paulsczurek` (`f941228c-d6df-4b2f-93e0-2221773d2ba1`) |
| Location | `eastus2` |
| Resource group | Unresolved; an existing disposable resource group is expected |
| Infrastructure recipe | Standalone Bicep |
| Runtime | .NET 8 isolated Azure Functions v4 |
| Hosting | Windows Consumption, `Y1` / `Dynamic` |
| Data service | Azure StorageV2 with Azure Files |
| Function-to-share transport | FileREST over HTTPS 443 |
| SMB transport | Independent trusted Windows client over TCP 445 |
| Authentication baseline | Function authorization key for HTTP; storage shared key for the disposable POC |

### HTTP Contract

| Item | Requirement |
|------|-------------|
| Function name | `WriteFile` |
| Endpoint | `POST /api/files` |
| Authorization | `AuthorizationLevel.Function` |
| Request | JSON object with required string fields `fileName` and `content` |
| File location | Target share root only |
| File name rules | Reject empty names, rooted paths, traversal, separators, and names changed by `Path.GetFileName` |
| Content encoding | UTF-8 |
| Content limit | 65,536 encoded bytes |
| Empty content | Valid; create a zero-length file |
| Duplicate behavior | Return 409 and preserve the existing bytes |
| Successful response | 201 with `fileName`, `byteCount`, `shareName`, and Functions invocation ID as `correlationId` |

### Error Contract

| Condition | Status | Code |
|-----------|--------|------|
| Malformed JSON, missing/non-string fields, or invalid file name | 400 | `invalid_request` |
| UTF-8 content exceeds 65,536 bytes | 413 | `content_too_large` |
| File already exists | 409 | `file_exists` |
| Controlled Azure Files failure | 502 | `storage_failure` |

Error bodies use:

```json
{
  "error": {
    "code": "string",
    "message": "string"
  },
  "correlationId": "string"
}
```

### Functional Success Criteria

* Bicep provisions the intended POC graph without returning credentials in outputs.
* `POST /api/files` creates the exact UTF-8 bytes in the target share.
* Invalid and oversized requests create no file.
* Duplicate requests do not overwrite an existing file.
* A zero-length request creates a zero-length file without a range upload.
* FileREST and SMB reads of the created object produce equal SHA-256 hashes.
* Responses, logs, tracked files, command output, and evidence contain no credentials or raw storage exception details.
* Documentation and implementation preserve the FileREST-versus-SMB boundary.

---

## 3. Workspace Analysis and Components

The repository began as a greenfield workspace. The planned `src/` implementation, `infra/main.bicep`, operator documentation, and repository-hygiene artifacts now exist.

| Component | Type | Technology | Planned Path | Current State |
|-----------|------|------------|--------------|---------------|
| HTTP file writer | Azure Function API | C#, .NET 8 isolated, Functions v4 | `src/` | Generated; restore, Release build, and publish passed |
| Azure infrastructure | IaC | Bicep | `infra/main.bicep` | Generated; Bicep build passed |
| Target data share | Storage | Azure Files, SMB enabled | Azure resource | Not provisioned |
| Host storage | Platform dependency | StorageV2 | Azure resource | Not provisioned |
| SMB proof client | External validator | Windows PowerShell and SMB 3.x | Trusted Windows host | Not selected |
| Operator guidance | Documentation | Markdown and PowerShell examples | `README.md` | Generated; review complete |
| Repository hygiene | Ignore rules | Git | `.gitignore` | Generated; review complete |
| Change and validation evidence | Test record | Markdown | `.copilot-tracking/changes/2026-08-05/windows-function-azure-files-poc-changes.md` | Static evidence recorded; environment-dependent checks deferred |

### Dependencies

| Dependency | Purpose | Gate |
|------------|---------|------|
| .NET 8 SDK | Restore, build, and publish | Static validation |
| Azure Functions Core Tools v4 | Local run and function publication | Environment validation |
| Azure CLI with Bicep support | Bicep compile and Azure validation | Static/Azure validation |
| Azurite | Local Functions host storage | Local runtime validation |
| Azure subscription and existing resource group | Azure validation and deployment | Unresolved context |
| Windows client with outbound TCP 445 | SMB proof | Network preflight |
| Globally unique app and storage names | Resource provisioning | Azure preflight |
| Resource creation and `listKeys` permissions | Deployment and runtime configuration | Azure preflight |
| Function-key retrieval permission | Deployed invocation | Deployed validation |

---

## 4. Recipe Selection

**Selected:** Standalone Bicep

**Rationale:**

* Bicep was deliberately approved at the project level.
* The POC needs direct ARM control without `azd` or Terraform.
* The target graph is compact and Azure-only.
* Deployment orchestration will remain explicit and gated through `azure-validate` and `azure-deploy`.

Artifact generation used the Azure Functions template selection and composition references and preserved the approved Windows Consumption, shared-key, and FileREST/SMB constraints. Reviews must pass before the plan advances to Azure validation. Any review finding that requires changing hosting, authentication, or protocol behavior returns the work to design review.

---

## 5. Architecture and Resource Map

**Stack:** Serverless

### Azure Resource Map

| Logical Resource | ARM Type | Quantity | Configuration |
|------------------|----------|----------|---------------|
| Storage account | `Microsoft.Storage/storageAccounts` | 1 | StorageV2, Standard_LRS, shared key enabled, public network enabled, TLS 1.2, blob public access disabled |
| File service | `Microsoft.Storage/storageAccounts/fileServices` | 1 | `default`, SMB 3.0/3.1.1 compatible |
| Target data share | `Microsoft.Storage/storageAccounts/fileServices/shares` | 1 | `poc-data` default, SMB enabled, TransactionOptimized, 100 GiB |
| Consumption plan | `Microsoft.Web/serverfarms` | 1 | Windows `Y1`, `Dynamic`, not Linux-reserved |
| Function App | `Microsoft.Web/sites` | 1 | Windows Function App, HTTPS only, TLS 1.2, FTPS disabled, .NET isolated |
| Functions content share | Platform-generated child resource | 1 expected | Not named or explicitly provisioned by Bicep |

### Resource Relationships

* The Function App uses the Consumption plan.
* One storage account supports Functions host storage, the platform-generated content share, and the explicit target data share.
* The Function App explicitly depends on the target share.
* Host and application storage settings remain logically separate even though their POC connection-string values are generated from the same account.
* No `siteConfig.azureStorageAccounts`, custom mount, or direct UNC path is used.

### Planned Function App Settings

| Setting | Source |
|---------|--------|
| `AzureWebJobsStorage` | Generated HTTPS storage connection string |
| `WEBSITE_CONTENTAZUREFILECONNECTIONSTRING` | Generated HTTPS storage connection string |
| `TargetFilesConnection` | Generated HTTPS storage connection string |
| `TargetFilesShareName` | Target-share parameter |
| `FUNCTIONS_EXTENSION_VERSION` | `~4` |
| `FUNCTIONS_WORKER_RUNTIME` | `dotnet-isolated` |
| `WEBSITE_RUN_FROM_PACKAGE` | `1` |
| `WEBSITE_USE_PLACEHOLDER_DOTNETISOLATED` | `1` |

`WEBSITE_CONTENTSHARE` is intentionally omitted so the platform generates a unique content share.

### Supporting-Service Decisions

| Service | Decision |
|---------|----------|
| Application Insights | Excluded from the minimal baseline; immediate log streaming is sufficient unless durable evidence is separately approved |
| Log Analytics | Excluded because Application Insights is excluded |
| Key Vault | Excluded from the shared-key POC baseline; no secret is persisted in tracked files or deployment outputs |
| Managed Identity | Not used for target-share access in the approved baseline; two-account managed-identity FileREST is the preferred production follow-up |

---

## 6. Provisioning and Azure Context Gate

### Confirmed Azure Context

| Context | Confirmed Value | Source |
|---------|-----------------|--------|
| Subscription | `msft-mcaps-paulsczurek` | User confirmation |
| Subscription ID | `f941228c-d6df-4b2f-93e0-2221773d2ba1` | User confirmation |
| Region | `eastus2` | User confirmation |
| Resource group | `rg-azfuncsmb-dev-eastus2` | User confirmation; existence and `eastus2` location verified |
| Function App name | `func-azfuncsmb-pcsz-260805` | User confirmation; globally available at validation time |
| Storage account name | `stazfuncsmbpcsz260805` | User confirmation; globally available at validation time |
| Deployment authorization | Not granted | No resources may be created |

### Quota API Method and Fallback

The Azure CLI quota extension and the prescribed `check-quota.ps1` script were used first, one provider at a time, for `Microsoft.Storage` and `Microsoft.Web`. Both limit and usage calls returned `MissingRegistrationForResourceProvider` because `Microsoft.Quota` is not registered in this subscription. The provider was not registered because this task did not authorize provider registration.

Fallbacks followed the quota guidance:

* `Microsoft.Storage`: Azure CLI Storage resource-provider usage returned an empirical regional limit and usage.
* `Microsoft.Web`: Azure CLI counted current matching resources, Azure CLI confirmed `eastus2` is listed as a Consumption location, and Microsoft Learn service limits supplied the documented limits. Microsoft.Web quota values could not be empirically confirmed through `az quota`.

### Completed Provisioning-Capacity Checklist

| Resource / Limit | Current Usage | Planned | Total After Deployment | Limit | Remaining After Deployment | Outcome | Source |
|------------------|---------------|---------|------------------------|-------|----------------------------|---------|--------|
| Standard-endpoint storage accounts in `eastus2` | 0 | 1 | 1 | 250 per region per subscription | 249 | Capacity available | `az storage account show-usage --location eastus2`; Microsoft Learn, "Scalability and performance targets for standard storage accounts" |
| Standard file shares in the planned StorageV2 account | 0 in the new account | 1 explicit target share; the Functions platform is also expected to create its content share | 2 expected | Unlimited scale target; Microsoft recommends 50 or fewer file shares per storage account | Within the recommended count by 48 shares | Capacity available for the planned shares | Microsoft Learn, "Azure Files scalability and performance targets" |
| Windows Consumption App Service plans in `eastus2` | 0 | 1 | 1 | 100 Consumption plans per region | 99 | Capacity available by documented limit | `az appservice plan list`; Microsoft Learn, "Azure Functions Scale and Hosting" service-limits table |
| Function apps in the new Consumption plan | 0 | 1 | 1 | 100 function apps per Consumption plan | 99 | Capacity available by documented limit | Microsoft Learn, "Azure Functions Scale and Hosting" service-limits table |
| Function apps in the subscription | 0 | 1 | 1 | 5,000 per subscription | 4,999 | Capacity available by documented limit | `az functionapp list`; Microsoft Learn, "Azure Functions Scale and Hosting" service-limits note |
| Windows Consumption regional listing | Not a numeric usage quota | 1 plan/app pair | `eastus2` selected | `eastus2` returned by the Consumption-locations API | Applicable | Region is listed for Consumption | `az functionapp list-consumption-locations` |

**Capacity status:** The planned resource counts fit the empirically available Storage quota and the published Microsoft.Web limits. No quota increase is required.

### Capacity Caveat

Microsoft.Web quota and regional stamp capacity were not empirically returned by the Azure Quota API because `Microsoft.Quota` is unregistered. The published limits and zero current matching-resource counts show numerical headroom, and `eastus2` is listed for Consumption, but only a later `azure-validate` resource-group validation and what-if can confirm policy, SKU/stamp availability, and resource-group compatibility at execution time.

### Remaining Azure Preflight

Before the plan can advance to `Ready for Validation`:

1. Confirm the existing disposable resource group.
2. Check Azure Policy for required tags, allowed regions, public endpoint restrictions, shared-key restrictions, resource-type restrictions, and naming rules.
3. Confirm .NET 8 runtime availability for the final Windows Consumption configuration.
4. Confirm globally unique Function App and storage account names.
5. Confirm deployment permission, storage `listKeys` permission, function-key retrieval permission, and storage-key retrieval permission.
6. Confirm the trusted Windows client can reach the storage file endpoint over TCP 445.
7. Complete all implementation, infrastructure, documentation, security, and readiness reviews.

---

## 7. Artifact Status

The plan was approved and the owner-assigned preparation artifacts were generated. Reviews remain in progress, so this plan must not advance to `Ready for Validation`.

| File | Owner | Purpose | Planned Content | Status |
|------|-------|---------|-----------------|--------|
| `.azure/deployment-plan.md` | Trinity | Workflow source of truth | Requirements, architecture, gates, security, validation, cleanup | Validated |
| `infra/main.bicep` | Trinity | Azure resource graph | Parameterized storage, file share, Windows Consumption plan, Function App, safe outputs | Generated; Bicep build passed |
| `src/AzureFunctionWithSmb.csproj` | Neo | Function project | .NET 8 isolated dependencies including Azure Files SDK | Generated; restore, Release build, and publish passed; review complete |
| `src/Program.cs` | Neo | Worker startup | Validate target settings and register singleton `ShareClient` | Generated; build and publish passed; review complete |
| `src/WriteFile.cs` | Neo | HTTP function | Contract validation, unique staging upload, server-side rename with replacement disabled, controlled responses and logging | Generated; build and publish passed; static review passed |
| `src/host.json` | Neo | Functions host configuration | Minimal Functions v4 host settings | Generated; build and publish passed; review complete |
| `src/local.settings.json.example` | Neo | Credential-free local template | Host and target-setting placeholders only | Generated; review complete |
| `.gitignore` | Tank | Repository hygiene | Ignore local secrets, build/publish output, Azurite data, and transient downloads | Generated; review complete |
| `README.md` | Tank | Operator guide | Protocol boundary, prerequisites, validation, deployment, proof, limitations, cleanup | Generated; review complete |
| `.copilot-tracking/changes/2026-08-05/windows-function-azure-files-poc-changes.md` | Fact Checker | Change and validation evidence | Executed static results, reviewer disposition, and deferred environment gates | Generated; authoritative static evidence current; environment results deferred |

### Bicep Requirements

* Parameters include `functionAppName`, `storageAccountName`, `location`, and `targetShareName`.
* Storage is StorageV2 with Standard_LRS, TLS 1.2, HTTPS-only transfer, disabled blob public access, enabled shared-key access, and enabled public networking.
* The file service and target share are explicit; the Functions content share is not.
* The target share uses SMB, TransactionOptimized, and a 100 GiB quota.
* The plan uses Windows `Y1` / `Dynamic`, not Linux Flex Consumption.
* The Function App uses `kind: 'functionapp'`, HTTPS only, minimum TLS 1.2, and disabled FTPS.
* The generated connection string uses `listKeys()` only inside resource configuration.
* Secret values are never Bicep outputs.
* Safe outputs are limited to Function App name and hostname, storage account name, and target share name.

### Runtime Requirements

* Startup validates only `TargetFilesConnection` and `TargetFilesShareName`.
* A single reusable `ShareClient` is registered.
* Each request creates a uniquely named staging file, uploads the complete content, and publishes it with `RenameAsync` and `ReplaceIfExists = false`.
* Only known destination-already-exists responses (`ResourceAlreadyExists` or `FileAlreadyExists` with status 409 or 412) map to 409/`file_exists`; other storage failures map to 502/`storage_failure`.
* Failed upload or rename cleanup acquires a lease and verifies the staging file's upload-ID metadata before deletion.
* A post-commit rename response loss remains ambiguous: the API can return 502 after Azure Files committed the final name. Deployed failure injection must characterize this residual case and cleanup behavior.
* Logs contain correlation ID, byte count, outcome/status, and safe operation metadata only.
* Logs do not contain raw content, caller-provided file names, credentials, or raw storage exceptions.

---

## 8. Security Decisions and Limitations

### Required Controls

* TLS 1.2 or later for Azure resource endpoints.
* HTTPS-only Function App traffic.
* FTPS disabled.
* Blob public access disabled.
* No tracked connection strings, storage keys, function keys, or local settings.
* No secret-valued deployment output.
* No query-string function key; deployed calls use `x-functions-key`.
* No PowerShell transcript or Azure CLI debug output while handling credentials.
* Keys exist only in in-process variables and are cleared during cleanup.
* Startup failures may identify a missing setting key but never its value.
* API errors return controlled messages and correlation IDs without raw platform details.
* Evidence contains resource names, UTC timestamps, statuses, correlation IDs, and hashes only.

### Explicit POC Concessions

* Storage public network access is enabled.
* Storage shared-key access is enabled.
* The Function App receives storage connection strings in app settings.
* One account serves host and target-share roles.
* Storage-key retrieval is used for the independent SMB proof.

These are disposable-POC limitations, not production recommendations. A production follow-up should evaluate a separate target storage account, managed-identity FileREST, least-privilege data-plane RBAC, private networking, and durable monitoring.

---

## 9. Validation Plan

Validation proceeds from cheapest and least environment-dependent checks to Azure and cross-protocol proof.

### Stage 0: Approval Gate

* User approves this plan.
* No implementation begins before approval.

### Stage 1: Artifact Review

* Confirm generated files match ownership boundaries and the approved file list.
* Confirm no credential or secret-bearing local file is tracked.
* Confirm implementation preserves the FileREST/SMB boundary.

### Stage 2: Local Static Validation

Run:

```powershell
az bicep build --file infra/main.bicep
dotnet restore src/AzureFunctionWithSmb.csproj
dotnet build src/AzureFunctionWithSmb.csproj --configuration Release --no-restore
dotnet publish src/AzureFunctionWithSmb.csproj --configuration Release --no-build
```

All four commands passed for the current artifacts. Generated build and publish output must remain untracked. These successful static checks do not replace pending reviews or environment-dependent validation.

### Stage 3: Azure Validation

After subscription, location, resource group, policy, permissions, names, and capacity are confirmed:

* Update this plan to `Ready for Validation`.
* Invoke `azure-validate`.
* Run resource-group deployment validation.
* Run Bicep what-if and confirm only the intended POC resources and settings appear.
* Verify outputs contain no secrets.

No deployment occurs in this stage.

### Stage 4: Local Runtime and Negative Behavior

Using Azurite for `AzureWebJobsStorage` and an untracked deployed Azure Files connection for target storage, verify:

* Valid content returns 201 and creates exact bytes.
* Empty content returns 201 and creates a zero-length file.
* Malformed JSON returns 400.
* Missing/non-string fields return 400.
* Rooted, traversal, separator-containing, empty, or normalized-different names return 400.
* Content above 65,536 UTF-8 bytes returns 413.
* Duplicate names return 409 and preserve the original bytes.
* Missing configuration fails startup without values.
* Controlled storage failures return 502 without raw storage details.

### Stage 5: Authorized Azure Deployment

Only after `azure-validate` succeeds and the user separately authorizes deployment:

* Invoke `azure-deploy`.
* Deploy infrastructure.
* Confirm one explicit target share, the platform content share, the Windows Consumption plan, and the Function App.
* Publish the Function package.

### Stage 6: Deployed HTTP and FileREST Proof

* Retrieve the `WriteFile` function-scoped key into an in-process variable.
* Invoke with the `x-functions-key` header.
* Verify 201, file name, byte count, share name, and correlation ID.
* Download the same object through FileREST tooling.
* Compute and retain only the safe FileREST SHA-256 hash.

### Stage 7: SMB Interoperability Proof

From the trusted Windows client:

* Confirm TCP 445 connectivity.
* Cache the disposable storage credential temporarily.
* Map only the target share.
* Read the same object over SMB.
* Compute its SHA-256 hash.
* Confirm the FileREST and SMB hashes are equal.

### Stage 8: Regression

After any correction, rerun the complete static suite and the narrowest affected runtime or deployed check. Classify unresolved failures as implementation defects, policy/capacity blockers, permission blockers, regional blockers, or TCP 445 network blockers.

### Validation Proof

This section must be populated by `azure-validate` before the status can become `Validated`.

| Check | Command Run | Result | Timestamp |
|-------|-------------|--------|-----------|
| Planning only | No validation command authorized | Not run | 2026-08-05T19:06:30-04:00 |
| Bicep syntax and compilation | `az bicep build --file infra/main.bicep` | Pass; no template diagnostics | 2026-08-05T21:29:47-04:00 |
| .NET dependency restore | `dotnet restore src/AzureFunctionWithSmb.csproj` | Pass | Recorded 2026-08-05 |
| .NET Release build | `dotnet build src/AzureFunctionWithSmb.csproj --configuration Release --no-restore` | Pass | Recorded 2026-08-05 |
| .NET Release publish | `dotnet publish src/AzureFunctionWithSmb.csproj --configuration Release --no-build` | Pass | Recorded 2026-08-05 |
| Artifact reviews | Implementation, infrastructure, documentation, security, and readiness reviews | Pass; Morpheus approved, Rai was Green, and Fact Checker verification completed | 2026-08-05 |
| Azure CLI context | `az account show --subscription <confirmed-subscription-id>` | Pass; confirmed subscription is enabled | 2026-08-05T22:04:45-04:00 |
| Bicep lint | `az bicep lint --file infra/main.bicep` | Pass; no diagnostics | 2026-08-05T22:04:45-04:00 |
| Azure Policy discovery | Applicable assignment discovery plus read-only initiative-definition inspection for the confirmed subscription | Pass for subscription and ancestor scope; three enforced Defender initiatives were found, and their 11 referenced definitions do not target Storage accounts, Function Apps, App Service plans, locations, tags, shared-key access, or public-network access. Resource-group-specific assignments and final ARM policy evaluation remain blocked until the target resource group is supplied. | 2026-08-05T22:04:45-04:00 |
| Deployment permission preflight | Current signed-in principal role assignments queried for the confirmed subscription | Pass at subscription scope; one `Owner` assignment found. Effective deny assignments and target-resource-group validation remain deferred to ARM validation. | 2026-08-05T22:04:45-04:00 |
| Region availability | Windows Consumption locations and Storage resource-provider locations queried for the confirmed subscription | Pass; `eastus2` is listed for both planned services | 2026-08-05T22:04:45-04:00 |
| Static role verification | Review `infra/main.bicep` against application access requirements | Pass; the approved shared-key POC declares no managed identity or RBAC role-assignment resources, so data-plane RBAC is not applicable. Connection strings remain resource configuration only and are not outputs. | 2026-08-05T22:04:45-04:00 |
| Resource group | Read-only `az group show` in the confirmed subscription | Pass; `rg-azfuncsmb-dev-eastus2` exists, is in `eastus2`, and is provisioned successfully | 2026-08-05T23:01:05-04:00 |
| Global name availability | Non-mutating Storage and Microsoft.Web name-availability checks | Pass; `stazfuncsmbpcsz260805` and `func-azfuncsmb-pcsz-260805` were both available at validation time | 2026-08-05T23:01:05-04:00 |
| Azure validation and what-if | Bicep recipe helper at resource-group scope with `.azure/validation.parameters.json` and the confirmed subscription | Pass; ARM validation succeeded. What-if completed with Create: 6, Modify: 0, Delete: 0. | 2026-08-05T23:01:05-04:00 |
| Build verification rerun | Restore, Release build, and Release publish of `src/AzureFunctionWithSmb.csproj` | Pass; build completed with 0 warnings and 0 errors, and publish succeeded | 2026-08-05T23:01:05-04:00 |
| Local runtime and negative cases | Azurite host plus deployed Azure Files target | Deferred; Azurite and Azure environment required | Not run |
| Deployed HTTP, FileREST, and SMB proof | Authorized deployment and independent Windows client | Deferred; deployment unauthorized and TCP 445 client gate open | Not run |

### Deployment Attempt Evidence

| Check | Result | Timestamp |
|-------|--------|-----------|
| Deployment authorization | Granted by Paul Sczurek for the confirmed subscription, resource group, region, and names | 2026-08-05 |
| Pre-deploy refresh | Pass; authentication, subscription, resource group, empty resource inventory, global names, Owner assignment, Functions Core Tools, Release build/publish readiness, ARM validation, and what-if were verified | 2026-08-05T23:27:31-04:00 |
| Infrastructure deployment | Failed at `Microsoft.Web/serverfarms/func-azfuncsmb-pcsz-260805-plan`; Azure reported App Service capacity quota `Total VMs` limit 0, usage 0, required 1, minimum new limit 1 | 2026-08-05T23:31:44-04:00 |
| Preserved resources | Storage account `stazfuncsmbpcsz260805`, file service `default`, and share `poc-data` succeeded and remain in the resource group. The Consumption plan and Function App were not created. | 2026-08-05T23:31:44-04:00 |
| Post-deploy policy verification | Management-group modify policies `StorageAccountDisableLocalAuth` and `StorageAccountPublicNetworkModify` changed the storage account to shared-key disabled and public-network disabled. This conflicts with the approved shared-key/public-network POC architecture and blocks runtime access. | 2026-08-05T23:31:44-04:00 |
| Function publication and endpoint verification | Not attempted because infrastructure deployment failed | 2026-08-05T23:31:44-04:00 |

---

## 10. Deployment Gating

The workflow is strictly:

```text
User approves plan
  -> Generate approved artifacts
  -> Pass local/static validation
  -> Confirm Azure context and policy/capacity
  -> Set status to Ready for Validation
  -> azure-validate
  -> Obtain separate deployment authorization
  -> azure-deploy
  -> Runtime and cross-protocol proof
  -> Confirm destructive cleanup
```

Deployment was authorized and attempted through `azure-deploy`, but Azure rejected the Windows Consumption plan because the applicable App Service capacity quota is zero. No publication may occur until the quota blocker is resolved and the infrastructure deployment succeeds.

---

## 11. Cleanup Plan

Cleanup occurs only after evidence is captured or a blocker is recorded.

1. Remove the mapped PSDrive.
2. Remove the cached `cmdkey` credential.
3. Delete local FileREST/SMB comparison downloads.
4. Clear in-process function-key and storage-key variables.
5. Verify no transcript, debug log, settings file, or shell history artifact contains credentials.
6. Request explicit user confirmation before deleting the disposable resource group.
7. Use the authorized deployment workflow to remove the disposable resources.
8. Record cleanup status without recording credentials.

Resource-group deletion is destructive and requires a separate explicit confirmation.

---

## 12. Assumptions, Constraints, and Open Context

### Approved Assumptions

* Windows is mandatory for this POC.
* Writing to an SMB-capable Azure Files share through FileREST satisfies the Function-side requirement.
* SMB transport is required only for the independent validation client.
* Windows Consumption is intentionally selected despite newer Linux-oriented hosting defaults.
* Bicep is intentionally selected without `azd` or Terraform.
* Shared key, public storage, and a single storage account are accepted disposable-POC concessions.
* The target share default name is `poc-data`.
* The 65,536-byte limit, empty-content acceptance, and duplicate 409 behavior are fixed.
* Immediate log streaming is sufficient for the baseline.

### Unresolved Azure Context

* Trusted Windows SMB test client and TCP 445 connectivity.
* App Service capacity quota for the Windows Consumption plan: current `Total VMs` limit 0; minimum required limit 1.
* Management-group storage policies disable local/shared-key authentication and public network access, conflicting with this POC's approved access model.
* Separate user authorization for later destructive cleanup.

The subscription, region, resource group, names, policy evaluation, and permissions passed validation. The deployment attempt revealed an execution-time App Service quota blocker that ARM validation and what-if did not surface.

---

## 13. Execution Checklist

### Phase 1: Planning

* [x] Create the plan before application, infrastructure, or configuration artifacts.
* [x] Analyze the workspace as a new greenfield project.
* [x] Record requirements and approved design constraints.
* [x] Scan existing components and dependencies.
* [x] Select standalone Bicep.
* [x] Define architecture, security, validation, deployment gates, and cleanup.
* [x] User approves this plan.

### Phase 2: Preparation After Approval

* [x] Load Azure Functions template selection and composition rules.
* [x] Reconcile canonical templates with the approved Windows Consumption POC.
* [x] Confirm Azure subscription and region.
* [x] Check planned `Microsoft.Storage` and `Microsoft.Web` capacity.
* [x] Confirm the existing disposable resource group.
* [x] Check Azure Policy, permissions, and globally unique names.
* [ ] Confirm the trusted Windows client TCP 445 prerequisite before SMB proof.
* [x] Generate only the approved files.
  * [x] Generate and compile Trinity-owned `infra/main.bicep`.
  * [x] Generate the remaining owner-assigned preparation artifacts.
* [x] Apply security controls and repository hygiene.
  * [x] Review Trinity-owned Bicep for secure transport, disabled blob public access and FTPS, explicit POC concessions, and secret-free outputs.
  * [x] Complete repository-hygiene work.
  * [x] Complete the implementation, infrastructure, documentation, security, and readiness reviews.
* [x] Run local/static validation.
  * [x] Run the Bicep syntax/build validation.
  * [x] Run the .NET restore, Release build, and publish validation.
* [x] Update status to `Ready for Validation`.

### Phase 3: Validation

* [x] Invoke `azure-validate`.
* [x] All validation checks pass.
  * [x] Run the Bicep core validation sequence: Azure CLI, authentication, Bicep build, resource-group deployment validation, and what-if.
  * [x] Run optional Bicep linting.
  * [x] Validate applicable Azure Policy assignments. Subscription and ancestor-scope discovery found no definitions targeting the planned resource types or checked configuration fields; resource-group-scope ARM validation passed.
* [x] Complete Azure validation and what-if.
* [x] Populate validation proof.
* [x] Update status to `Validated`.

### Phase 4: Deployment

* [x] Obtain explicit deployment authorization.
* [x] Invoke `azure-deploy`.
* [ ] Complete infrastructure deployment. Blocked by App Service `Total VMs` quota limit 0 and management-group storage policies that disable shared-key authentication and public network access.
* [ ] Publish and exercise the Function.
* [ ] Complete FileREST and SMB proof.
* [ ] Record safe evidence.
* [ ] Obtain explicit destructive cleanup confirmation.
* [ ] Clean up credentials, local artifacts, mappings, and disposable resources.

---

## 14. Approval Checkpoint

> **Current phase:** Deployment attempted; blocked by App Service capacity quota.

Paul Sczurek authorized deployment to the confirmed subscription, region, resource group, and names. Pre-deploy checks passed, but Azure rejected creation of the Windows Consumption plan because the applicable App Service `Total VMs` limit is 0 and the deployment requires 1. The storage account and target share were created successfully and preserved. Management-group modify policies then disabled shared-key authentication and public network access on the storage account, which conflicts with the approved POC architecture. Function publication, endpoint verification, key retrieval, runtime proof, SMB proof, and destructive cleanup were not performed.

---

## 15. Historical EP1 Private Architecture Redesign Assessment

> **Historical assessment:** Planning evidence was completed for EP1, but Paul Sczurek subsequently selected Windows Dedicated B1. This section is retained as assessment evidence and is not the selected execution architecture.

Assessment date: 2026-08-06

### 15.1 Confirmed Redesign Context

| Property | Assessment value |
|---|---|
| Mode | MODIFY — redesign an existing Azure POC after a partial deployment |
| Target hosting | Windows Azure Functions Elastic Premium `EP1` / `ElasticPremium` |
| Runtime | .NET 8 isolated, Functions v4 |
| Region | `eastus2` |
| Resource group | `rg-azfuncsmb-dev-eastus2` |
| Preserved data resource | `stazfuncsmbpcsz260805` / file service `default` / share `poc-data` |
| Existing Function App or plan | None |
| Required data transport | Function uses Azure Files FileREST over HTTPS; independent client uses SMB |
| Desired security | Managed identity, storage private endpoints, regional VNet integration, disabled public storage access, disabled shared-key authorization |
| Recipe | Standalone Bicep remains appropriate, but no implementation change is authorized in this phase |

### 15.2 Current Azure State

Non-mutating Azure CLI inspection confirmed:

* Subscription `msft-mcaps-paulsczurek` is enabled.
* No `Microsoft.Web` resources exist in the target resource group.
* No VNet, private endpoint, or private DNS zone exists in the target resource group.
* The preserved storage account is `StorageV2`, `Standard_LRS`, TLS 1.2, `allowSharedKeyAccess=false`, and `publicNetworkAccess=Disabled`.
* The account exposes blob, file, queue, and table service endpoints and has no private endpoint connections.
* The `poc-data` share remains SMB-enabled, TransactionOptimized, 100 GiB.
* Policy state reports the management-group `StorageAccount_DisableLocalAuth_Modify` and `StorageAccount_PublicNetwork_Modify` definitions as compliant modify effects. It also audits the missing private link connection.

### 15.3 EP1 Availability and Quota

Windows Elastic Premium is a supported Azure Functions hosting model in East US 2. Microsoft documents Windows Premium support and a regional maximum scale-out of 80 instances for East US 2. The subscription-specific regional quota is nevertheless zero.

The latest non-mutating Microsoft.Web regional usage API returned:

| Quota | Current usage | Limit | Required for EP1 | Result |
|---|---:|---:|---:|---|
| `EP1 VMs` | 0 | 0 | 1 | **Blocked** |
| `Total Regional VMs` | 0 | 0 | 1 | **Blocked** |

The prior failure is therefore not limited to Windows Consumption. It also blocks creation of an EP1 plan. A quota increase must provide at least one EP1 instance and at least one Total Regional VM in `eastus2`; request additional headroom if maximum burst will exceed one.

The Azure Quota API couldn't be used because `Microsoft.Quota` is not registered. No provider registration was performed. The read-only Microsoft.Web usages endpoint supplied the authoritative subscription-specific values.

### 15.4 Critical Content-Storage Constraint

Microsoft's current Functions documentation states:

* Premium apps use Azure Files for content sharing by default.
* `WEBSITE_CONTENTAZUREFILECONNECTIONSTRING` requires a storage connection string.
* Azure Files content storage for Elastic Premium doesn't currently support managed identity-based connections.
* With the default Azure Files content path, Elastic Premium requires shared-key access. A Key Vault reference can hide the connection string from app settings, but the storage account must still permit Shared Key authorization.
* A Premium app can instead be created without Azure Files by running from an external Blob package accessed with managed identity. Microsoft warns that dynamic scaling can be limited, log streaming must rely on Application Insights, and package updates require operational handling.

**Conclusion:** A default Windows EP1 content-share architecture is incompatible with the enforced `allowSharedKeyAccess=false` policy. It is not an end-to-end keyless design. It remains blocked unless an authorized policy exemption permits Shared Key and the design accepts a Key Vault-held content connection string.

### 15.5 Feasible Architecture Options

#### Option A — Standard EP1 Azure Files content share

* Windows EP1 with the normal Azure Files content share.
* Managed identity for `AzureWebJobsStorage` and application FileREST.
* Store only `WEBSITE_CONTENTAZUREFILECONNECTIONSTRING` in Key Vault.
* Use `vnetContentShareEnabled=true`, precreate the content share, and route content traffic through the VNet.

**Status:** Technically supported by Functions, but **not feasible under current policy** because Azure Files content still requires Shared Key. Requires a policy exemption and `allowSharedKeyAccess=true`.

#### Option B — EP1 without Azure Files content storage

* Omit `WEBSITE_CONTENTAZUREFILECONNECTIONSTRING` and `WEBSITE_CONTENTSHARE`.
* Store the deployment package in a private Blob container.
* Set `WEBSITE_RUN_FROM_PACKAGE` to the package Blob URL.
* Let a managed identity fetch the package; grant `Storage Blob Data Reader` or a broader already-required Blob role.
* Use identity-based `AzureWebJobsStorage`.
* Use managed identity OAuth for FileREST to `poc-data`.

**Status:** **Feasible in principle and policy-compatible**, subject to EP1 quota approval and deployed validation. Trade-offs are potentially limited Elastic Premium scaling, no shared writable content file system, no portal editing, Application Insights instead of file-system log streaming, private-network-aware package publication, and manual trigger synchronization after external-package updates.

#### Option C — Change hosting model

Flex Consumption supports keyless deployment storage directly but is Linux-only. It doesn't satisfy the confirmed Windows requirement. A Windows Dedicated App Service plan can avoid the dynamic-scale Azure Files dependency but changes the confirmed EP1 target.

**Status:** Not selected; retain only as fallback if EP1 quota or no-Azure-Files behavior is unacceptable.

### 15.6 Recommended Architecture

Recommend **Option B: Windows EP1 without Azure Files content storage**, with two storage roles separated:

1. **Existing data storage account**
   * Preserve `stazfuncsmbpcsz260805` and `poc-data`.
   * Keep `allowSharedKeyAccess=false` and `publicNetworkAccess=Disabled`.
   * Add only a `file` private endpoint.
   * Link `privatelink.file.core.windows.net`.
   * Grant the Function App system-assigned identity `Storage File Data Privileged Contributor` at the `poc-data` FileREST data-plane share scope.

2. **New host/deployment storage account**
   * General-purpose v2 Standard LRS in `eastus2`.
   * `allowSharedKeyAccess=false`, public network disabled, HTTPS only, TLS 1.2.
   * Private Blob container for the deployment package.
   * Private endpoints and DNS for Blob and Table; include Queue to preserve complete host-storage compatibility and future trigger flexibility.
   * Identity-based `AzureWebJobsStorage`.
   * No Azure Files content share.

Separating host and application data avoids host-ID/content coupling, limits role scope on the preserved account, and prevents Functions runtime artifacts from mixing with proof data. A one-account variation is technically possible because the existing account supports blob, queue, table, and file services, but it broadens permissions and failure impact and is not recommended.

### 15.7 VNet, Subnets, Private Endpoints, and DNS

Proposed network graph:

```text
Private caller / validation client
  -> Function App private endpoint (optional but recommended for fully private ingress)
     -> Windows Functions EP1
        -> regional VNet integration subnet
           -> host storage Blob/Queue/Table private endpoints
           -> preserved storage File private endpoint
```

Required subnet separation:

| Subnet | Purpose | Requirements |
|---|---|---|
| Integration subnet | Function outbound VNet integration | Same region; empty; delegated to `Microsoft.Web/serverFarms`; no private endpoints |
| Private endpoint subnet | Storage and optional Function App private endpoints | Not delegated to App Service; private endpoints may share this subnet subject to policy and IP capacity |

Sizing:

* App Service documents `/28` as the technical minimum and `/26` as the general recommendation.
* Premium guidance says the subnet needs enough addresses for every potential instance and recommends at least 100 available addresses.
* East US 2 supports up to 80 Windows Premium instances.
* A `/26` is suitable only if the plan maximum burst is intentionally capped well below regional maximum. A `/25` provides 123 usable addresses; a `/24` is safer if planning for high scale and temporary address doubling during upgrades.

Required private DNS zones:

| Endpoint | Private DNS zone |
|---|---|
| Existing target FileREST/SMB endpoint | `privatelink.file.core.windows.net` |
| Host/deployment Blob | `privatelink.blob.core.windows.net` |
| Host Queue, if provisioned | `privatelink.queue.core.windows.net` |
| Host Table | `privatelink.table.core.windows.net` |
| Function App inbound private endpoint, if selected | `privatelink.azurewebsites.net` |

Each zone must be linked to the VNet. Clients and the Function App continue using normal service FQDNs; DNS maps them to private endpoint IPs. Custom DNS requires forwarding/delegation to the linked private zones.

### 15.8 Identity-Based Host Storage

For system-assigned identity, configure:

* `AzureWebJobsStorage__blobServiceUri`
* `AzureWebJobsStorage__queueServiceUri`
* `AzureWebJobsStorage__tableServiceUri`
* `AzureWebJobsStorage__credential=managedidentity`

Current Microsoft guidance identifies:

| Purpose | Role | Scope |
|---|---|---|
| Functions host storage | `Storage Blob Data Owner` (`b7e6dc6d-f1e8-4753-8033-0f276bb0955b`) | Host storage account |
| Host diagnostic events | `Storage Table Data Contributor` (`0a9a7e1f-b9d0-4cc4-a60d-0319b160aaa3`) | Host storage account |
| External package read | `Storage Blob Data Reader`; covered if Blob Data Owner is already assigned | Deployment container or host account |
| Queue-based triggers/bindings, if later introduced | Corresponding Storage Queue data role | Host storage account |
| Entra-authenticated Application Insights | `Monitoring Metrics Publisher` (`3913510d-42f4-4e42-8a64-420c390055eb`) | Application Insights resource |

RBAC changes can take up to 10 minutes to propagate. Initial 403 responses must be treated as a deployment sequencing/propagation gate, not automatically as an application defect.

### 15.9 Managed Identity for Target FileREST

Azure Files OAuth over REST supports files and directories with REST API version 2022-11-02 or later. Requests must explicitly declare backup intent. The current `Azure.Storage.Files.Shares` client supports token credentials and `ShareTokenIntent.Backup`.

The Function App system-assigned identity requires:

| Role | ID | Recommended scope |
|---|---|---|
| `Storage File Data Privileged Contributor` | `69566ab7-960f-475b-8e7c-b3118f30c6bd` | `/storageAccounts/stazfuncsmbpcsz260805/fileServices/default/fileshares/poc-data` |

This role supplies file read, write, delete, permission modification, and the required read/write backup-semantics data actions. It is appropriate for the existing create, range upload, metadata, lease, rename, and cleanup behavior. No storage account key is required for FileREST.

The role is privileged: backup intent bypasses file and directory ACLs. Share-level scope is therefore required; do not assign it at subscription or resource-group scope.

### 15.10 Existing Storage Compatibility

The preserved account is compatible with the recommended target-data role:

* General-purpose v2 `StorageV2`.
* Standard LRS.
* Existing classic SMB share under `Microsoft.Storage`.
* FileREST endpoint available.
* Shared Key already disabled.
* Public network already disabled.
* No replacement is required for `poc-data`.

Required additions are the File private endpoint, DNS zone/link, and share-scoped RBAC assignment. The account shouldn't be repurposed as the recommended host account because that would broaden host permissions and couple runtime availability to proof data.

### 15.11 Policy Implications

* The enforced modify policies align with Option B and conflict with Option A.
* Any Bicep that declares `allowSharedKeyAccess=true` or `publicNetworkAccess=Enabled` should be expected to be remediated or rejected in effect.
* The current security baseline audits the storage account as noncompliant for missing private link; adding private endpoints addresses that posture.
* Policy and deny-assignment evaluation must be repeated for the new VNet, private endpoints, private DNS zones, new host storage, Key Vault if selected, EP1 plan, Function App, and role assignments before implementation approval.
* The deployment principal currently has subscription Owner and inherited User Access Administrator, but final effective authorization and deny assignments still require validation.

### 15.12 Draft Bicep Resource Graph

Assessment-only graph; implementation is not approved:

```text
existing storage account + existing file service/share
vnet
  -> delegated integration subnet
  -> private endpoint subnet
private DNS zones + VNet links
new host/deployment storage account
  -> blob service/container
  -> blob/queue/table private endpoints + DNS zone groups
existing storage
  -> file private endpoint + DNS zone group
EP1 Windows server farm
Function App shell with managed identity and VNet integration
role assignments for host/package/telemetry/FileREST
Function App configuration child resource
optional Function App private endpoint + privatelink.azurewebsites.net
Application Insights + Log Analytics
```

For a system-assigned-only design, create the Function App identity before role assignments, then apply host and package settings as a dependent child configuration resource. This can leave a transient unhealthy shell until RBAC propagates. A user-assigned identity can bootstrap host/package access before app creation while retaining the system-assigned identity exclusively for target FileREST; coordinator decision is required.

### 15.13 Safe Migration and Deployment Sequencing Constraints

There is no original Function App to stop or migrate. The safe path preserves the existing account/share and creates a new compute/network plane.

Required ordering principles, not final execution instructions:

1. Resolve EP1 and Total Regional VM quota before attempting compute creation.
2. Establish VNet, subnets, private DNS, and storage private endpoints before disabling or relying on public paths.
3. Create/upload the external package through an actor with private network access and Blob data permission.
4. Establish managed identity and RBAC before applying storage-dependent app configuration where possible.
5. Account for RBAC propagation before startup validation.
6. Keep the Function App unexposed until private DNS and the selected inbound model are working.
7. Validate DNS from the integration subnet, host storage access, package retrieval, FileREST OAuth, trigger synchronization, and private HTTP reachability before any SMB proof.
8. Do not delete or replace the preserved storage account/share.

### 15.14 Cost and Scale Settings

* EP1 provides 1 core, 3.5 GB memory, and 250 GB storage per instance.
* Every Premium plan has at least one active billed instance, even when idle.
* Start with one always-ready instance and the default one prewarmed buffer.
* Cap maximum burst for the POC after choosing subnet size; do not leave scale assumptions disconnected from available subnet IPs and approved quota.
* Additional recurring charges include private endpoints, Log Analytics/Application Insights ingestion, storage transactions/capacity, and optional Key Vault or private DNS resolver.
* Exact pricing must be calculated at implementation approval time using the Azure Pricing Calculator.

### 15.15 Required Coordinator/User Decisions

1. Approve **Option B** (EP1 without Azure Files) and accept limited-scaling/external-package operational trade-offs, or pursue a policy exemption for Option A.
2. Decide whether host/deployment storage is a new separate account (recommended) or the preserved account.
3. Decide system-assigned-only staged bootstrap versus user-assigned host/package identity plus system-assigned FileREST identity.
4. Decide whether the Function App itself requires an inbound private endpoint and disabled public access.
5. Select maximum burst and integration subnet size together.
6. Confirm the private deployment/test runner connectivity model: VNet-hosted runner, VPN, ExpressRoute, or a temporary private validation VM.
7. Approve quota request targets for EP1 and Total Regional VMs with suitable burst headroom.

### 15.16 Redesign Blockers

| Blocker | Severity | Resolution |
|---|---|---|
| EP1 regional quota 0 | Blocking | Obtain quota increase |
| Total Regional VMs quota 0 | Blocking | Obtain quota increase |
| Default Premium Azure Files content requires Shared Key | Blocking for Option A | Policy exemption or choose Option B |
| No VNet/private endpoints/private DNS | Blocking | Add approved network graph |
| No Function identity/RBAC | Blocking | Add managed identity and scoped assignments |
| No private deployment path | Blocking before publication | Select runner/VPN/other private connectivity |
| Option B scale behavior not yet deployed and measured | Validation gate | Prove acceptable scale/startup behavior after approval |

### 15.17 Authoritative Sources

Retrieved 2026-08-06:

* Azure Functions Premium plan: https://learn.microsoft.com/azure/azure-functions/functions-premium-plan
* Azure Functions scale and hosting: https://learn.microsoft.com/azure/azure-functions/functions-scale
* Storage considerations, including creating a Premium app without Azure Files: https://learn.microsoft.com/azure/azure-functions/storage-considerations
* Secured Functions storage networking: https://learn.microsoft.com/azure/azure-functions/configure-networking-how-to
* Functions managed identity connections and host-storage roles: https://learn.microsoft.com/azure/azure-functions/manage-connections
* Functions infrastructure as code, including the Premium shared-key limitation: https://learn.microsoft.com/azure/azure-functions/functions-infrastructure-as-code
* Run Functions from a deployment package using managed identity: https://learn.microsoft.com/azure/azure-functions/run-functions-from-deployment-package
* Functions networking options: https://learn.microsoft.com/azure/azure-functions/functions-networking-options
* Premium Functions VNet/private endpoint tutorial: https://learn.microsoft.com/azure/azure-functions/functions-create-vnet
* App Service VNet integration: https://learn.microsoft.com/azure/app-service/overview-vnet-integration
* App Service VNet integration prerequisites: https://learn.microsoft.com/azure/app-service/configure-vnet-integration-enable
* Azure Storage private endpoints and DNS zones: https://learn.microsoft.com/azure/storage/common/storage-private-endpoints
* Private endpoint DNS zone values: https://learn.microsoft.com/azure/private-link/private-endpoint-dns
* Azure Files OAuth over REST: https://learn.microsoft.com/azure/storage/files/authorize-oauth-rest
* Azure Storage OAuth REST authorization: https://learn.microsoft.com/rest/api/storageservices/authorize-with-azure-active-directory
* Storage built-in RBAC roles: https://learn.microsoft.com/azure/role-based-access-control/built-in-roles/storage

### 15.18 Assessment Checkpoint

The EP1 redesign was not approved and is superseded by the Dedicated B1 proposal in section 16. No infrastructure, runtime, README, deployment artifact, Azure resource, policy, role assignment, or preserved resource was changed by this assessment.

---

## 16. Windows Dedicated B1 Private Architecture Redesign Plan

> **Plan state:** Preparation Complete — Blocked Before Ready for Validation (B1 Quota 0)

Plan date: 2026-08-06

### 16.1 Confirmed Decisions and Scope

| Property | Selected value |
|---|---|
| Subscription | `msft-mcaps-paulsczurek` |
| Location | `eastus2` |
| Resource group | `rg-azfuncsmb-dev-eastus2` |
| Hosting model | Windows Azure Functions on a Dedicated App Service plan |
| SKU | Basic `B1` |
| Runtime | .NET 8 isolated, Functions v4 |
| Target storage | Preserve and reuse `stazfuncsmbpcsz260805` if execution-time compatibility checks pass |
| Target share | Preserve and reuse `poc-data` |
| Function-to-share transport | Azure Files FileREST over HTTPS 443 |
| SMB proof transport | Independent supported SMB client over TCP 445 |
| Storage authentication | Microsoft Entra ID and managed identity; Shared Key disabled |
| Storage networking | Public network disabled; private endpoints and private DNS |
| Function outbound networking | Regional VNet integration |
| Function inbound networking | Public HTTPS Function endpoint protected by function authorization; public SCM endpoint uses Microsoft Entra deployment authentication with basic publishing credentials disabled |
| Deployment/content model | Local run-from-package with ZipDeploy and Microsoft Entra deployment authentication |

This redesign preserves the existing HTTP contract, staging-upload and server-side rename behavior, controlled errors, safe logging rules, and FileREST-versus-SMB protocol boundary unless a later approved implementation plan explicitly changes them.

### 16.2 Why Dedicated B1 Replaces EP1

Windows Dedicated hosting supports Basic, Standard, Premium, and Isolated App Service SKUs. Unlike Windows Consumption and Elastic Premium, Dedicated hosting does not require the user-managed Azure Files content-share path used for dynamic scaling. It therefore avoids:

* `WEBSITE_CONTENTAZUREFILECONNECTIONSTRING`.
* `WEBSITE_CONTENTSHARE`.
* The Premium content-share dependency that currently requires Shared Key.
* EP1 and Elastic Premium VM quota categories.
* Premium always-ready and prewarmed instance billing.

Dedicated B1 still requires a general-purpose Functions host storage account, but `AzureWebJobsStorage` can use managed identity. The plan must enable `siteConfig.alwaysOn=true`; without Always On, the Functions runtime can become idle.

B1 does not inherit the EP1 quota result. Execution must separately verify:

* Windows B1 availability in `eastus2`.
* Subscription `Basic VMs` usage and limit.
* Subscription `Total Regional VMs` usage and limit.
* Any App Service plan-count or policy restrictions.

ARM validation and what-if do not prove execution-time capacity. No B1 deployment may begin until the read-only Microsoft.Web usage checks show at least one available Basic VM and one available Total Regional VM.

### 16.3 Historical Evidence Disposition

The original static evidence remains valid only for the unchanged application behavior it directly tested. The following results are historical and must not be treated as validation of the redesign:

* The Windows Consumption `Y1` Bicep build.
* The original ARM validation and what-if.
* The failed Consumption deployment.
* Shared-key connection-string settings.
* Public-storage networking assumptions.
* Any expected platform-generated Functions content share.
* EP1 quota and no-Azure-Files design conclusions, except as comparative architecture evidence.

The preserved deployment evidence remains authoritative for what occurred on 2026-08-05: storage and `poc-data` were created, the plan/app were not created, policy disabled Shared Key and public networking, and no runtime or SMB proof occurred.

All redesigned infrastructure, runtime, documentation, and validation artifacts require fresh review and validation.

### 16.4 Target Architecture

```text
Public HTTPS caller
  -> Function App public endpoint
     -> Windows .NET 8 isolated Function on Dedicated B1
        -> regional VNet integration subnet
           -> host storage private endpoints:
                blob, queue, table
           -> target storage file private endpoint
              -> FileREST OAuth write to poc-data

Independent Windows verifier on connected private network
  -> target storage file private endpoint
     -> SMB identity-based read of poc-data
        -> SHA-256 comparison with expected bytes
```

The Function App does not mount `poc-data`, open a UNC path, or send SMB traffic. Its application data path remains FileREST. Only the independent verifier uses SMB.

### 16.5 Host Storage and Target Data Separation

Use two logical storage roles:

1. **New host storage account**
   * General-purpose v2, Standard LRS, same region.
   * Dedicated to `AzureWebJobsStorage` and Functions host artifacts.
   * `allowSharedKeyAccess=false`.
   * `publicNetworkAccess=Disabled`.
   * Blob public access disabled, HTTPS only, TLS 1.2 or later.
   * Private endpoints for Blob, Queue, and Table.
   * No Azure Files content share and no File private endpoint unless a later feature requires one.

2. **Existing target data account**
   * Preserve `stazfuncsmbpcsz260805` and `poc-data`.
   * Keep `allowSharedKeyAccess=false`.
   * Keep `publicNetworkAccess=Disabled`.
   * Add a File private endpoint.
   * Use only for application data and SMB verification.

Separation limits the Function host identity from proof data, limits the privileged Azure Files role to one share, and prevents host-storage failures or lifecycle policies from affecting the target data.

### 16.6 Existing Target Storage Reuse Gate

Execution must confirm, without changing the account, that the preserved target account remains compatible:

* Kind is `StorageV2`.
* SKU and Azure Files share type support classic SMB and FileREST OAuth.
* File service `default` and share `poc-data` exist.
* `poc-data` remains SMB-enabled and is not NFS.
* `allowSharedKeyAccess=false` and `publicNetworkAccess=Disabled`.
* TLS and secure-transfer policy meet current requirements.
* No incompatible identity source, network rule, deny assignment, resource lock, immutability setting, or policy prevents the proposed File private endpoint, SMB identity model, or share-scoped RBAC.
* Existing data is preserved; the deployment must use `existing` resource references and must not recreate the account, file service, or share.

If any check fails, stop before mutation and return to architecture review. Replacement of the preserved account/share is not authorized by this plan.

### 16.7 VNet and Subnets

Create one same-region VNet with non-overlapping address space. The implementation owner must confirm the final CIDRs against existing and connected networks before authoring Bicep. The planning baseline is:

| Network | Baseline CIDR | Purpose |
|---|---|---|
| VNet | `/24`, for example `10.40.0.0/24` | POC private connectivity |
| Integration subnet | `/26`, for example `10.40.0.0/26` | Function outbound VNet integration |
| Private endpoint subnet | `/27`, for example `10.40.0.64/27` | Storage private endpoints |
| Verifier subnet | `/27`, for example `10.40.0.96/27` | Temporary Windows SMB verifier, if used |

Requirements:

* Integration subnet must be empty and delegated only to `Microsoft.Web/serverFarms`.
* Integration subnet must not contain private endpoints, VMs, or unrelated resources.
* Private endpoint subnet must not be delegated to App Service.
* Verifier subnet is separate so verifier NSG and lifecycle controls do not affect private endpoints.
* B1 starts with one instance; `/26` preserves room for scale-up, temporary IP doubling, and future SKU changes.
* NSGs and UDRs must allow required Azure platform traffic, DNS, HTTPS 443 to storage private endpoints, and SMB 445 only from the approved verifier path.
* Route All should be enabled so outbound behavior is explicit and inspectable. Any firewall or forced-tunnel path must allow Functions control-plane and telemetry dependencies.

### 16.8 Private Endpoints and DNS

Required storage private endpoints:

| Storage role | Subresource | Private DNS zone |
|---|---|---|
| Host storage | `blob` | `privatelink.blob.core.windows.net` |
| Host storage | `queue` | `privatelink.queue.core.windows.net` |
| Host storage | `table` | `privatelink.table.core.windows.net` |
| Target storage | `file` | `privatelink.file.core.windows.net` |

Each private endpoint must:

* Use the private-endpoint subnet.
* Have an approved private DNS zone group.
* Resolve through a zone linked to the VNet.
* Be approved and report a connected state before the Function storage configuration is applied.

Applications and clients continue using normal service names such as:

* `https://<host-account>.blob.core.windows.net`
* `https://<host-account>.queue.core.windows.net`
* `https://<host-account>.table.core.windows.net`
* `https://stazfuncsmbpcsz260805.file.core.windows.net/poc-data`

Do not place `privatelink` hostnames in application settings. DNS must map normal names to private IP addresses from inside the connected network. If the VNet uses custom DNS, forwarding or delegation for every private zone is a blocking prerequisite.

### 16.9 Function Identity and Host Storage RBAC

Enable a system-assigned managed identity on the Function App. Assign direct roles to its principal; do not use group membership for deployment-critical access.

Configure identity-based host storage:

* `AzureWebJobsStorage__blobServiceUri`
* `AzureWebJobsStorage__queueServiceUri`
* `AzureWebJobsStorage__tableServiceUri`
* `AzureWebJobsStorage__credential=managedidentity`

Required current roles:

| Role | Scope | Reason |
|---|---|---|
| `Storage Blob Data Owner` | Host storage account | Minimum documented role for the host-required `AzureWebJobsStorage` connection |
| `Storage Table Data Contributor` | Host storage account | Functions host diagnostic events, including startup failures |

Current application triggers are HTTP-only. No Queue data role is required by the present runtime contract. Provision the Queue endpoint and private DNS because the storage account must support Queue and future Functions extensions may require it. If implementation introduces a Blob trigger, Queue trigger, Durable Functions, or another queue-dependent extension, Trinity and Neo must add only the roles documented for that extension, such as `Storage Queue Data Contributor`, and Fact Checker must reverify the role set.

If Application Insights local authentication is disabled, assign `Monitoring Metrics Publisher` to the Function identity and configure `APPLICATIONINSIGHTS_AUTHENTICATION_STRING=Authorization=AAD`.

### 16.10 Target Azure Files RBAC

Assign the Function system identity:

| Role | Role ID | Scope |
|---|---|---|
| `Storage File Data Privileged Contributor` | `69566ab7-960f-475b-8e7c-b3118f30c6bd` | `/subscriptions/<subscription>/resourceGroups/rg-azfuncsmb-dev-eastus2/providers/Microsoft.Storage/storageAccounts/stazfuncsmbpcsz260805/fileServices/default/fileshares/poc-data` |

This role supplies file read, write, delete, and write-backup-semantics data actions required by staging create, range upload, rename, metadata verification, leases, and cleanup. It also includes permission-modification capability that the application does not use. Share scope is therefore mandatory. Do not assign it at resource-group or subscription scope.

The runtime identity does not need Owner, Contributor, Storage Account Contributor, or `listKeys`.

### 16.11 Runtime Migration Requirements

Neo owns the later runtime implementation. The approved implementation plan must:

* Add `Azure.Identity`.
* Replace `TargetFilesConnection` with `TargetFilesShareUri`.
* Set the URI to `https://stazfuncsmbpcsz260805.file.core.windows.net/poc-data`.
* Reject relative, non-HTTPS, query-bearing, SAS-bearing, wrong-service, or shareless values at startup without logging the value.
* Use `ManagedIdentityCredential(ManagedIdentityId.SystemAssigned)` in Azure.
* Use an explicitly bounded developer credential chain locally.
* Construct `ShareClient` with the share URI, `TokenCredential`, and:

  ```csharp
  new ShareClientOptions
  {
      ShareTokenIntent = ShareTokenIntent.Backup,
  }
  ```

* Preserve the singleton client, staging-and-rename publication model, conflict mapping, cleanup ownership checks, and public HTTP contract.
* Map `CredentialUnavailableException`, `AuthenticationFailedException`, storage 401/403, DNS/connectivity failures, and unexpected configuration failures to controlled `502/storage_failure` responses without exposing identity, endpoint, private IP, token, or SDK exception details.
* Preserve cancellation semantics; do not convert caller cancellation into a storage failure.

### 16.12 Deployment and Content Model Decision

Use **local run-from-package with ZipDeploy**:

* Set `WEBSITE_RUN_FROM_PACKAGE=1`.
* Build and zip the ready-to-run .NET isolated publish output with `host.json` at the archive root.
* Use ZipDeploy to place the immutable package in `c:\home\data\SitePackages`.
* Keep `wwwroot` read-only at runtime.
* Use Microsoft Entra authentication to the SCM ZipDeploy endpoint; disable SCM basic publishing authentication.
* Record package SHA-256 and deployment ID as evidence.

This is Microsoft's recommended Windows Dedicated run-from-package model. It is more supportable here than a remote Blob package because Dedicated B1 already avoids the Azure Files content dependency. It also avoids:

* A deployment Blob container and package-read role.
* A Blob URL in `WEBSITE_RUN_FROM_PACKAGE`.
* Manual trigger synchronization required after external-package URL updates.
* Package Blob private endpoint publication sequencing.
* A separate package-retention and pointer-update process.
* The documented Windows cold-start increase for remote package URLs.

The selected model is storage-keyless. ZipDeploy supports Microsoft Entra bearer authentication when SCM basic authentication is disabled.

Deployment-agent requirements:

* With the approved initial public Function/SCM exposure, the deployment agent can reach `https://<app>.scm.azurewebsites.net` over HTTPS and authenticate with a Microsoft Entra user or service principal authorized to deploy.
* Do not assume private Kudu/SCM connectivity.
* If later approval makes the Function App private or applies SCM access restrictions, the deployment agent must run from the VNet, a peered network, VPN/ExpressRoute-connected network, or an approved temporary deployment VM. That change requires a revised deployment connectivity plan before implementation.

A remote private Blob package fetched through managed identity remains a fallback only if SCM access policy prevents Entra-authenticated ZipDeploy. If selected later, add `Storage Blob Data Reader` at package-blob or container scope, a Blob private endpoint/DNS path reachable by the Function, an upload path reachable by the deployment agent, immutable versioned package names, and explicit trigger synchronization.

### 16.13 Inbound Function Exposure

The approved ingress model retains the public `https://<app>.azurewebsites.net` Function endpoint and public `https://<app>.scm.azurewebsites.net` deployment endpoint. Storage data-plane and Functions host-storage endpoints remain private-only.

Controls:

* HTTPS only and minimum TLS 1.2.
* Function-level authorization and `x-functions-key`.
* No key in query strings or logs.
* FTPS disabled.
* SCM basic publishing authentication disabled.
* App basic authentication disabled where compatible with the selected deployment method.
* Optional access restrictions may limit callers without adding a Function private endpoint.

Outbound VNet integration does not make inbound traffic private. A Function App private endpoint and `privatelink.azurewebsites.net` are explicitly out of this design. A later change to private Function or SCM ingress requires a revised networking and deployment-agent plan.

### 16.14 SMB Verifier Design

Recommend a temporary Windows VM in the verifier subnet, or an existing Windows client connected through VNet peering, VPN, or ExpressRoute.

The verifier must:

* Resolve `stazfuncsmbpcsz260805.file.core.windows.net` to the File private endpoint.
* Reach TCP 445 over the approved private path.
* Use a supported Azure Files identity-based SMB method; no storage account key, SAS, or `cmdkey` storage credential.
* Receive only the minimum SMB data role required for read verification.
* Mount or access only `poc-data`.
* Read the Function-created file and compute SHA-256.
* Remove the mapping and verifier-specific identity/RBAC after evidence is captured.

Preferred POC verifier:

* A temporary Azure Windows VM with managed identity-based SMB, if execution-time validation confirms the current Azure Files `SMBOAuth` prerequisites and client support.
* Enable the storage account SMB managed-identity property only after compatibility and policy checks.
* Assign the verifier identity the least privileged supported SMB role for read access. If the current feature requires the broader `Storage File Data SMB MI Admin` role, treat that as a time-bounded POC exception, scope it to the target storage account or smallest supported scope, and remove it during cleanup.

Fallback:

* Microsoft Entra Kerberos from a supported Windows client, using a supported joined or cloud-only identity configuration.

The Function identity and verifier identity must be different principals. FileREST backup-intent RBAC is not the SMB verifier authorization mechanism.

### 16.15 Deployment Ordering

After approval, execution proceeds in this order:

1. Reconfirm subscription, resource group, region, names, required providers, policy, deny assignments, locks, and role-assignment permissions.
2. Verify Windows B1 and Total Regional VM quota separately.
3. Verify target storage reuse compatibility and take a metadata-only inventory of existing resources.
4. Author and review redesigned Bicep and runtime changes; do not deploy yet.
5. Create VNet, integration subnet, private-endpoint subnet, optional verifier subnet, NSGs, private DNS zones, and VNet links.
6. Create the new host storage account with Shared Key and public networking disabled.
7. Create host Blob/Queue/Table private endpoints and the target File private endpoint with DNS zone groups.
8. Validate private endpoint approval and DNS from an authorized network probe.
9. Create the B1 plan and a minimal Function App shell with system identity, Always On, VNet integration, Route All, HTTPS-only settings, and no storage connection strings.
10. Create host-storage, target-share, and telemetry role assignments.
11. Wait and poll for identity replication and RBAC propagation using bounded, harmless data-plane probes.
12. Apply identity-based `AzureWebJobsStorage` and target-share URI settings.
13. ZipDeploy the immutable local package using Microsoft Entra authentication.
14. Restart and validate startup, host health, function discovery, telemetry, DNS, and storage access.
15. Execute HTTP behavior, FileREST OAuth operations, failure injection, and public/shared-key negative tests.
16. Provision or connect the approved SMB verifier and complete the hash proof.
17. Run regression and independent reviews.
18. Request separate approval before any destructive cleanup.

No step may rely on temporarily enabling Shared Key or public storage networking.

### 16.16 Validation and Acceptance Gates

#### Static and IaC

* Bicep compiles without material diagnostics.
* What-if contains only the approved new network, host storage, B1 plan/app, monitoring, private endpoint, DNS, and role-assignment resources plus approved modifications to the preserved target account.
* No connection string, `listKeys`, SAS, public-storage enablement, or Azure Files content-share settings appear.
* The preserved target account/share are referenced as existing resources.

#### Identity and network

* Function identity exists and direct role assignments have propagated.
* Host Blob/Queue/Table and target File normal FQDNs resolve to private IPs from the Function path.
* Nonconnected clients cannot access storage data endpoints.
* Shared Key requests fail on host and target storage.
* Managed-identity host startup and FileREST access succeed.

#### Deployment/content

* SCM basic authentication is disabled.
* Entra-authenticated ZipDeploy succeeds from the approved deployment agent.
* `WEBSITE_RUN_FROM_PACKAGE=1`.
* Deployed package hash matches the built artifact hash.
* `host.json` is at package root; functions are discovered.
* Always On is enabled.
* Restart and cold-start probes show acceptable startup behavior for B1.

#### Runtime behavior

* Valid, empty, malformed, missing-field, invalid-name, oversized, duplicate, missing-configuration, credential-failure, authorization-failure, DNS/network-failure, and storage-failure cases match the controlled contract.
* All FileREST operations carry bearer authorization, backup intent, and a supported service version.
* Rename conflict, lease, metadata, delete, and cleanup behavior are proven under OAuth.
* No credential, token, caller content, file name, private IP, or raw exception leaks.

#### Cross-protocol

* Function writes through FileREST over HTTPS.
* Independent verifier reads the same object over SMB through the File private endpoint.
* SHA-256 values are equal.
* No storage key or SAS is used.

### 16.17 Cost, Capacity, and Operations

Expected recurring cost categories:

* One continuously billed Windows B1 App Service plan.
* Host and target storage capacity and transactions.
* Four storage private endpoints.
* Private DNS zones.
* Log Analytics and Application Insights ingestion/retention.
* Temporary Windows verifier VM and network egress, if used.

B1 is manually scaled and does not provide Premium event-driven elastic scale. Start with one instance. Any autoscale, instance-count increase, or SKU change requires:

* A fresh quota check.
* Subnet capacity confirmation.
* Cost approval.
* Repeat startup and concurrency validation.

Operational requirements:

* Monitor Functions host startup, identity failures, storage 401/403, DNS failures, FileREST latency, and cleanup failures.
* Route diagnostic logs to Log Analytics rather than file-system log streaming.
* Monitor private endpoint connection and DNS health.
* Preserve package hashes and deployment records.
* Review privileged Azure Files role assignments periodically.

### 16.18 Rollback, Preservation, and Cleanup

There is no old Function App to restore. Rollback means:

1. Stop or remove the new Function App and B1 plan only after approval.
2. Remove new host storage, VNet, private endpoints, DNS links, monitoring, and temporary verifier resources only after dependency checks and explicit destructive approval.
3. Remove Function and verifier role assignments.
4. Preserve `stazfuncsmbpcsz260805`, file service `default`, `poc-data`, and all target data unless the user separately authorizes deletion.
5. Do not re-enable Shared Key or public storage networking as rollback.

Cleanup after successful proof requires separate approval and must remove:

* Temporary verifier VM, NIC, disks, and verifier RBAC.
* SMB mappings and cached tickets where applicable.
* Local proof downloads and deployment packages not required for evidence.
* Unneeded deployment principal access.
* Disposable infrastructure selected by the user.

Safe evidence retains resource names, UTC timestamps, correlation IDs, deployment/package hashes, HTTP statuses, private-DNS results with sensitive addresses redacted where appropriate, and FileREST/SMB SHA-256 values.

### 16.19 Ownership and Action Items

| Owner | Required work after approval |
|---|---|
| Morpheus | Maintain architecture boundaries, approve cross-component contracts, resolve scope changes, and run final design synthesis |
| Trinity | Author B1/VNet/private endpoint/DNS/host-storage/identity/RBAC/monitoring Bicep; perform quota and policy preflight; preserve existing storage through `existing` references; define deployment ordering |
| Neo | Migrate runtime to URI plus token credential and backup intent; add identity failure handling and tests; preserve API and staging/rename behavior; produce ready-to-run publish package |
| Switch | Build validation matrix and execute static, DNS, network, RBAC propagation, ZipDeploy, startup, HTTP, OAuth operation, negative, failure-injection, and SMB hash tests |
| Tank | Revise operator documentation only after architecture approval and implementation stabilization; document Entra ZipDeploy, private DNS, verifier operation, evidence, rollback, and cleanup |
| Fact Checker | Verify B1/Dedicated content-storage claims, exact roles and scopes, private DNS/resource graph, deployment authentication, and all user-facing evidence before Azure Validate and before acceptance |
| Rai | Review identity privilege, caller-data handling, logging/evidence redaction, temporary verifier access, and cleanup controls before deployment |
| Scribe | Reconcile decisions and session history after approval; preserve the original plan and deployment evidence as historical |

No owner may begin implementation or Azure mutation before redesign approval.

### 16.20 Approval Record

Approval received from Paul Sczurek on 2026-08-06.

Exact approval:

> "The user explicitly approved the revised design and requested implementation plus a Markdown document explaining the original architecture, why it failed, what changed, and why."

Exact ingress decision:

> "public HTTPS Function endpoint protected by function authorization, plus public SCM endpoint using Entra-authenticated deployment with basic publishing credentials disabled. Storage data/host services remain private-only."

The approved redesign includes:

* Windows Dedicated App Service plan, Basic B1.
* Separate new keyless host storage account.
* Reuse of `stazfuncsmbpcsz260805/poc-data`, subject to compatibility gates.
* System-assigned Function identity.
* Share-scoped `Storage File Data Privileged Contributor`.
* Identity-based `AzureWebJobsStorage`.
* VNet integration plus separate private-endpoint and verifier subnets.
* Blob, Queue, Table, and File private endpoints and private DNS.
* `WEBSITE_RUN_FROM_PACKAGE=1` with Entra-authenticated ZipDeploy.
* Public Function HTTPS ingress protected by function authorization.
* Public SCM HTTPS ingress using Microsoft Entra deployment authentication with basic publishing credentials disabled.
* Temporary identity-based SMB verifier with no storage keys.

The ingress decision is final for this implementation batch. Function and SCM endpoints remain public under the controls above; Blob, Queue, Table, and File storage services remain private-only through private endpoints and linked private DNS.

Repository implementation and documentation work is authorized only within the ownership and contracts in section 17. No destructive action, Azure mutation, policy change, role assignment, quota request, deployment, commit, push, or branch change is authorized.

---

## 17. Pre-Work Design Review Contract

> **Ceremony result:** Agreement reached; no blocking architecture ambiguity remains.

Design Review date: 2026-08-06

Participants and implementation owners:

* Morpheus — facilitator and contract owner.
* Trinity — infrastructure owner.
* Neo — runtime owner.
* Tank — README, `docs/architecture-redesign.md`, and documentation-tracking owner.
* Switch — tests and validation owner; no production artifact ownership.
* Fact Checker and Rai — required independent review gates.

The Design Review locks the following contracts. Changes require a Morpheus decision update before another owner consumes them.

### 17.1 Resource and Naming Contract

| Resource | Locked contract |
|---|---|
| Subscription | `f941228c-d6df-4b2f-93e0-2221773d2ba1` / `msft-mcaps-paulsczurek` |
| Resource group | `rg-azfuncsmb-dev-eastus2` |
| Location | `eastus2` |
| Function App | `func-azfuncsmb-pcsz-260805`, subject only to a fresh name-availability check |
| Dedicated plan | `func-azfuncsmb-pcsz-260805-plan`, Windows Basic `B1` |
| Host storage candidate | `stazfuncsmbhost260806`, subject only to global name availability |
| Target storage | Existing `stazfuncsmbpcsz260805`; never recreate |
| Target file service/share | Existing `default/poc-data`; never recreate |
| VNet | `vnet-azfuncsmb-dev-eastus2` |
| Integration subnet | `snet-functions-integration`, baseline `10.40.0.0/26` |
| Private endpoint subnet | `snet-private-endpoints`, baseline `10.40.0.64/27` |
| Verifier subnet | `snet-smb-verifier`, baseline `10.40.0.96/27` |

CIDRs are locked as the implementation baseline but remain subject to a non-destructive overlap check against existing and connected networks. An overlap is a pre-deployment gate, not permission to silently choose different ranges.

### 17.2 Application Settings Contract

Trinity supplies exactly these storage and runtime settings; Neo consumes them:

| Setting | Value contract |
|---|---|
| `TargetFilesShareUri` | `https://stazfuncsmbpcsz260805.file.core.windows.net/poc-data` |
| `AzureWebJobsStorage__blobServiceUri` | `https://<host-storage-name>.blob.core.windows.net` |
| `AzureWebJobsStorage__queueServiceUri` | `https://<host-storage-name>.queue.core.windows.net` |
| `AzureWebJobsStorage__tableServiceUri` | `https://<host-storage-name>.table.core.windows.net` |
| `AzureWebJobsStorage__credential` | `managedidentity` |
| `FUNCTIONS_EXTENSION_VERSION` | `~4` |
| `FUNCTIONS_WORKER_RUNTIME` | `dotnet-isolated` |
| `WEBSITE_RUN_FROM_PACKAGE` | `1` |
| `WEBSITE_USE_PLACEHOLDER_DOTNETISOLATED` | `1`, retained unless B1 validation produces authoritative incompatibility |
| `APPLICATIONINSIGHTS_CONNECTION_STRING` | Nonsecret connection string from the provisioned component |
| `APPLICATIONINSIGHTS_AUTHENTICATION_STRING` | `Authorization=AAD` when local authentication is disabled |

Forbidden settings and mechanisms:

* `AzureWebJobsStorage` connection string.
* `WEBSITE_CONTENTAZUREFILECONNECTIONSTRING`.
* `WEBSITE_CONTENTSHARE`.
* `TargetFilesConnection`.
* `TargetFilesShareName`.
* Storage account keys, SAS values, `listKeys`, or a `privatelink` hostname in runtime settings.

### 17.3 Identity and RBAC Contract

Use only the Function App system-assigned managed identity for host storage, target FileREST, and Entra-authenticated telemetry.

Locked role assignments:

| Role | Scope |
|---|---|
| `Storage Blob Data Owner` | `/subscriptions/f941228c-d6df-4b2f-93e0-2221773d2ba1/resourceGroups/rg-azfuncsmb-dev-eastus2/providers/Microsoft.Storage/storageAccounts/<host-storage-name>` |
| `Storage Table Data Contributor` | Same host storage account scope |
| `Monitoring Metrics Publisher` | Application Insights resource, when Entra-only telemetry is enabled |
| `Storage File Data Privileged Contributor` (`69566ab7-960f-475b-8e7c-b3118f30c6bd`) | `/subscriptions/f941228c-d6df-4b2f-93e0-2221773d2ba1/resourceGroups/rg-azfuncsmb-dev-eastus2/providers/Microsoft.Storage/storageAccounts/stazfuncsmbpcsz260805/fileServices/default/fileshares/poc-data` |

No Queue data role is part of the current HTTP-only contract. A new queue-dependent trigger or binding requires a separate decision and Fact Checker verification.

Role assignments must set `principalType: 'ServicePrincipal'`. Implementation must not grant the Function identity Owner, Contributor, Storage Account Contributor, `listKeys`, or resource-group/subscription-wide Azure Files data access.

### 17.4 Runtime Contract

Neo must:

* Add `Azure.Identity`.
* Validate the absolute HTTPS `TargetFilesShareUri` without logging it.
* Use `ManagedIdentityCredential(ManagedIdentityId.SystemAssigned)` in Azure.
* Use an explicit developer credential chain locally.
* Construct one singleton `ShareClient` from the URI and credential with `ShareTokenIntent.Backup`.
* Preserve `WriteFile`, `POST /api/files`, `AuthorizationLevel.Function`, request/response fields, byte limit, status codes, staging upload, no-replacement rename, lease/metadata cleanup, safe logging, and post-commit rename ambiguity.
* Convert credential, authorization, DNS, connectivity, and unexpected storage configuration failures to controlled `502/storage_failure` responses.
* Preserve `OperationCanceledException` semantics.

Neo does not own Bicep, README, architecture documentation, Azure execution, or evidence.

### 17.5 Network and DNS Contract

The integration subnet is empty, delegated only to `Microsoft.Web/serverFarms`, and contains no private endpoints or VMs. The private endpoint subnet is not delegated. Route All is enabled.

Locked private endpoint and DNS pairs:

| Storage endpoint | DNS zone |
|---|---|
| Host `blob` | `privatelink.blob.core.windows.net` |
| Host `queue` | `privatelink.queue.core.windows.net` |
| Host `table` | `privatelink.table.core.windows.net` |
| Target `file` | `privatelink.file.core.windows.net` |

All zones link to `vnet-azfuncsmb-dev-eastus2`. Clients use normal service FQDNs. Storage accounts keep `allowSharedKeyAccess=false` and `publicNetworkAccess=Disabled`.

### 17.6 Deployment, Package, and Ingress Contract

* Windows Dedicated B1 with `siteConfig.alwaysOn=true`.
* Local ready-to-run Zip package with `host.json` at archive root.
* `WEBSITE_RUN_FROM_PACKAGE=1`.
* Public SCM endpoint and ZipDeploy using a Microsoft Entra bearer token.
* SCM basic publishing credentials disabled.
* Public Function HTTPS endpoint with function authorization and `x-functions-key`.
* Function keys never appear in query strings, logs, or tracked artifacts.
* Storage data and host endpoints remain private-only.
* No Function private endpoint and no private Kudu assumption.
* Package SHA-256 and deployment ID become validation evidence.

A remote Blob package is not part of the batch. It requires a new decision if Entra-authenticated ZipDeploy proves unavailable.

### 17.7 Infrastructure Contract

Trinity may replace the contents of `infra/main.bicep` only after preserving the old deployment evidence as historical. The redesigned graph must:

* Reference target storage, file service, and share as existing resources.
* Create the B1 plan, Function App, host storage, VNet/subnets, private endpoints, private DNS zones/links, monitoring, and exact role assignments.
* Apply Function settings after system identity creation and RBAC dependencies.
* Disable storage Shared Key and public networking from creation.
* Keep Function and SCM public under the approved controls.
* Emit no secret-valued output.
* Include deterministic dependencies without temporarily enabling prohibited access.

### 17.8 Documentation Contract

Tank owns:

* Updating `README.md` to the implemented Dedicated B1, managed-identity, private-storage workflow.
* Creating `docs/architecture-redesign.md`.
* Creating or updating documentation tracking required by the repository documentation workflow.

`docs/architecture-redesign.md` must explain:

1. The original Windows Consumption, one-account, public-network, Shared Key architecture.
2. The partial deployment and quota failure.
3. The management-group policy changes that disabled Shared Key and storage public networking.
4. Why EP1 was assessed but not selected.
5. Why Dedicated B1 removes the user-managed Azure Files content-share dependency.
6. Host storage versus target data storage.
7. Managed-identity FileREST versus identity-based SMB verification.
8. Private endpoints/DNS and public Function/SCM ingress.
9. Cost, quota, security, deployment, rollback, and validation consequences.
10. Historical evidence versus redesigned evidence.

Tank must not claim deployment, runtime, SMB proof, or cleanup succeeded before Switch records evidence.

### 17.9 Validation Contract

Switch owns tests and evidence only. Switch must not modify `src`, `infra`, `README.md`, or `docs/architecture-redesign.md`.

Required validation lanes:

* Bicep compile, lint, ARM validation, and what-if.
* .NET restore, build, publish, package-root, and package-hash checks.
* App-setting and forbidden-secret static checks.
* URI validation and mock transport checks for bearer auth, backup intent, and service version.
* RBAC role ID, scope, principal type, and propagation checks.
* Private DNS and endpoint connectivity checks.
* Public/shared-key negative tests.
* Entra-authenticated ZipDeploy and SCM basic-auth-disabled checks.
* Startup, Always On, function discovery, restart, and cold-start gates.
* HTTP contract, OAuth operation sequence, rename conflicts, cleanup, identity/network failure injection, and safe logging.
* Independent identity-based SMB read and equal SHA-256 proof.

The existing 2026-08-05 changes record remains historical. The authoritative
redesign evidence is
`.copilot-tracking/changes/2026-08-06/windows-function-azure-files-dedicated-b1-redesign-changes.md`.
It records the resolved stale-template revision and keeps independent validator
re-review plus Azure/deployed gates pending.

### 17.10 Non-Destructive Azure Gates

Before any future deployment authorization, Trinity and Switch must record:

1. Explicit subscription context and existing resource-group state.
2. Windows B1 availability in `eastus2`.
3. Microsoft.Web `Basic VMs` usage/limit with at least one available instance.
4. Microsoft.Web `Total Regional VMs` usage/limit with at least one available instance.
5. Function App and host storage global name availability.
6. VNet CIDR non-overlap with existing, peered, VPN, and ExpressRoute networks.
7. Provider registration state for required resource types; no registration without authorization.
8. Applicable policy assignments and effective deny/modify effects for Storage, Web, Network, Private DNS, Insights, role assignments, public Function ingress, and SCM basic-auth settings.
9. Deny assignments, locks, and effective deployment-principal permissions.
10. Target storage/share compatibility and preservation checks.
11. Existing private endpoint, DNS, identity-source, and SMB OAuth state.
12. Deployment-agent ability to reach public SCM with Microsoft Entra authentication.

Validation, what-if, and read-only probes do not authorize resource creation. A separate user authorization is required before Azure mutation.

### 17.11 Action Assignments

| Owner | Actions | Count |
|---|---|---:|
| Trinity | Redesign Bicep; run non-destructive quota/policy preflight; lock resource dependencies; preserve existing storage; hand off exact settings/IDs to owners | 5 |
| Neo | Migrate authentication/configuration; preserve behavior contract; add controlled identity/network failures; produce publish package | 4 |
| Tank | Update README; create architecture redesign document; maintain documentation tracking; preserve evidence qualifiers | 4 |
| Switch | Build tests; run static validation; run Azure non-destructive validation; run deployed/runtime proof after authorization; create new evidence artifact | 5 |
| Fact Checker | Verify architecture claims; verify exact roles/scopes; verify evidence before acceptance | 3 |
| Rai | Review privilege/data handling; review logs/evidence; review verifier cleanup | 3 |

Total assigned actions: **24**.

### 17.12 Ceremony Agreement

The owners have non-overlapping production file scopes:

* Trinity: `infra/main.bicep`.
* Neo: `src/**`.
* Tank: `README.md`, `docs/architecture-redesign.md`, and documentation tracking.
* Switch: tests and new validation evidence only.

Shared contracts are locked by this section and the decisions inbox entry. Implementation may proceed in parallel. Any owner discovering a contradiction must stop the affected work, notify Morpheus, and avoid changing another owner's files.

No blocking architecture ambiguity remains. Azure deployment and mutation remain unauthorized.

### 17.13 Trinity Infrastructure Implementation Checkpoint

> **Status:** Preparation Complete — Blocked Before Ready for Validation (B1 Quota 0)

Updated: 2026-08-06T10:35:36-04:00

- [x] Replaced the historical Windows Consumption/shared-key template with the approved Windows Dedicated Basic B1 graph.
- [x] Referenced `stazfuncsmbpcsz260805/default/poc-data` only as existing resources.
- [x] Added the dedicated VNet, locked baseline CIDRs, delegated integration subnet, private-endpoint subnet, and reserved verifier subnet.
- [x] Added a keyless/private host storage account and Blob, Queue, and Table private endpoints.
- [x] Added the target File private endpoint and all four private DNS zones, VNet links, and zone groups.
- [x] Added a Windows .NET 8 isolated Function App with system identity, Always On, Route All, public Function/SCM ingress, HTTPS/TLS hardening, FTPS disabled, and FTP/SCM basic publishing credentials disabled.
- [x] Added identity-based `AzureWebJobsStorage`, the target share URI, local `WEBSITE_RUN_FROM_PACKAGE=1`, and Entra-authenticated Application Insights settings without content-share or secret-bearing settings.
- [x] Added deterministic direct role assignments for host Blob ownership, host Table diagnostics, Entra telemetry, and the exact Azure Files data-plane `fileshares/poc-data` scope.
- [x] Ordered app settings after identity creation, private endpoint/DNS resources, publishing-policy resources, and role assignments.
- [x] Kept outputs limited to resource names, public hostnames, VNet name, and the managed-identity principal ID.
- [x] `az bicep build --file infra/main.bicep --stdout` completed with no template diagnostics.
- [x] Compiled ARM JSON parsed successfully and passed required-resource and forbidden-token checks.
- [x] Fact Checker and Rai reviewed the repository preparation state, resource
      graph, roles/scopes, telemetry authentication, publishing controls,
      evidence hygiene, and verifier cleanup boundaries.
- [x] Redesign evidence records the completed local/static implementation and stale-artifact revision.
- [x] Independent validator re-review passed after ARM resource normalization.
- [ ] Non-destructive Azure gates in section 17.10 are recorded.
- [ ] ARM validation and what-if are run only after the current explicit hold is lifted.
- [ ] Separate authorization is obtained before deployment or any Azure mutation.

### 17.14 SMB Verifier Readiness Correction

> **Status:** Preparation Complete — Blocked Before Ready for Validation (B1 Quota 0)

Updated: 2026-08-06T11:04:23-04:00

Authoritative Microsoft documentation dated 2026-07-23 and the Azure Files 2026 Q2 release record confirm that managed-identity SMB authentication is generally available for Windows and Linux Azure VMs. It requires the storage-account `SMBOAuth` setting, a nondomain-joined supported client, the Azure Files managed-identity authentication client, private DNS/network reachability, and the `Storage File Data SMB MI Admin` role.

Current read-only evidence for `stazfuncsmbpcsz260805`:

* `kind=StorageV2`, `sku=Standard_LRS`.
* `allowSharedKeyAccess=false`.
* `publicNetworkAccess=Disabled`.
* `smbOAuthSettings=null`; managed-identity SMB is not enabled.
* No `azureFilesIdentityBasedAuthentication` directory source is configured or required for SMBOAuth.

The current `Microsoft.Storage/storageAccounts@2026-04-01` Bicep type schema does not expose `smbOAuthSettings`. The Storage REST model and Azure CLI do expose `smbOAuthSettings.isSmbOAuthEnabled` / `--enable-smb-oauth`. The template therefore does not invent an unsupported account or file-service property.

Infrastructure changes:

* Added nullable `smbVerifierPrincipalId`, constrained to the 36-character Microsoft Entra object-ID length.
* When supplied, assigns `Storage File Data SMB MI Admin` (`a235d3ee-5935-4cfb-8cc5-a3303ad5995e`) directly to that service principal at `fileServices/default/fileshares/poc-data`.
* The role-assignment GUID is deterministic from the target share, verifier principal, and role ID.
* No verifier role is emitted when the parameter is omitted.

Deployment gates:

1. Select a dedicated verifier VM identity that differs from the Function identity and record its object/principal ID.
2. Obtain separate mutation authorization and enable the supported account setting:

   `az storage account update --resource-group rg-azfuncsmb-dev-eastus2 --name stazfuncsmbpcsz260805 --enable-smb-oauth true`

3. Verify `smbOAuthSettings.isSmbOAuthEnabled=true` through a read-only Storage RP query before assigning or testing verifier access.
4. Supply `smbVerifierPrincipalId` and confirm the emitted role scope is the single `poc-data` share.
5. Use a nondomain-joined Windows Server 2019-or-later VM (or supported Windows client) with PowerShell 5.1+ or 7+, install/import `AzFilesSmbMIClient`, refresh credentials for the normal File endpoint, and access `\\stazfuncsmbpcsz260805.file.core.windows.net\poc-data`.
6. Confirm private DNS resolution and TCP 445 from the verifier subnet before the hash proof.
7. Remove verifier RBAC and credentials during authorized cleanup.

`Storage File Data SMB MI Admin` currently is the only built-in `SMB MI` role. It grants admin-level file data actions, so share scope, a dedicated verifier identity, and time-bounded assignment are mandatory. Traditional SMB Share Reader/Contributor roles are not substitutes for the documented SMBOAuth managed-identity role.

### 17.15 Repository Preparation Completion Record

> **Status:** Preparation Complete — Blocked Before Ready for Validation (B1 Quota 0)

Updated: 2026-08-06T11:38:14-04:00

Repository implementation, rejection remediation, local-safe validation, and
preparation review gates are complete:

* Bicep build passed with 0 warnings and 0 errors.
* .NET restore, Release build, and Release publish passed with 0 warnings and
  0 errors.
* Runtime contract validation passed 50/50.
* Focused xUnit validation passed 30/30.
* Static, compiled-template, stale-artifact, and contract-alignment validation
  passed 51/51.
* Generated validation artifacts were removed.

Rai's final preparation verdict is Green. The reviewed scope covered
credentials and data handling, logging and evidence redaction, identity and
role boundaries, public Function/SCM controls, the manual SMB OAuth gate,
verifier access, and cleanup ownership. Evidence reference: the current Rai
review state confirmed in the final reviewer disposition. Rai's history retains
the earlier Yellow advisory, and `.squad/rai/audit-trail.md` contains no
separate final audit entry; this plan does not invent one.

Fact Checker's final preparation verification found no material contradiction
in the repository implementation or current readiness records. The verifier
confirmed that Azure runtime, SCM deployment, FileREST, SMB, hash, and cleanup
proofs remain unverified, and confirmed the current B1 quota is 0. Evidence
reference: the final Fact Checker verification state returned to the
coordinator; `.squad/fact-checker/audit-trail.md` contains no separate final
entry.

The repository is not Ready for Validation and is not Validated. These
external gates remain:

1. Resolve West B1 admission through the West-compatible template,
   ARM validation/what-if, and a separately authorized deployment attempt;
   request quota only if Azure actually rejects B1 admission.
2. Recheck policy, permissions, deny assignments, locks, CIDR overlap,
   providers, and global names.
3. Obtain separate authorization and enable target-account SMB OAuth, verify
   the property, supply the verifier principal, and wait for RBAC propagation.
4. Prepare the supported nondomain-joined verifier with
   `AzFilesSmbMIClient`, private DNS, private endpoint reachability, and TCP
   445.
5. Run ARM validation and what-if under the approved read-only gate.
6. Obtain separate deployment authorization.
7. Prove deployment, Entra-authenticated SCM ZipDeploy, runtime behavior,
   FileREST, SMB, equal SHA-256, evidence hygiene, and authorized cleanup.

---

## 18. Canada Central Region Migration Assessment

> **Status:** Historical assessment — progression declined in favor of West US 2.

This section is retained as evidence only. Section 19 supersedes its target,
next decision, and delete-before-deploy ordering.

Assessment date: 2026-08-06

The complete read-only assessment and targeted cleanup plan is:

`.copilot-tracking/plans/2026-08-06/canada-central-region-migration-assessment.md`

### 18.1 Current Verdict

Canada Central lists every required regional service/resource family, including Windows App Service Basic B1, Functions, StorageV2/Azure Files, private endpoints, VNet, Log Analytics, and Application Insights. Global/private child resources are supported through their parent or global scope.

The subscription is not currently deployable in Canada Central:

| Gate | State |
|---|---|
| `B1 VMs` | FAIL — usage 0, limit 0 |
| `Total Regional VMs` | FAIL — usage 0, limit 0 |
| `Microsoft.Network` | FAIL — NotRegistered |
| `Microsoft.Quota` | NotRegistered; quota-first CLI queries unavailable |
| Storage accounts | PASS — usage 0, limit 250 |
| Proposed Function/host/target global names | PASS at assessment time |

No East US 2 resource may be deleted while these gates fail.

### 18.2 Required Canada Architecture Change

The current resource-group Bicep cannot be used unchanged because it references `stazfuncsmbpcsz260805/default/poc-data` as existing in East US 2. The Canada implementation must create a new same-region keyless/private target account `stazfuncsmbdataca260806`, file service, and `poc-data` share, while retaining an explicit existing-target mode only for a same-region approved account.

This raises the Canada baseline from 32 to 35 created resources, plus the optional verifier role. The Function target URI, File private endpoint, private DNS, FileREST role, and verifier role must all resolve to the Canada target account. SMBOAuth remains a separately authorized account gate until supported directly by the Bicep schema.

### 18.3 East US 2 Preservation and Cleanup Boundary

Deployment `windows-files-poc-20260805-230358` created only:

* `.../storageAccounts/stazfuncsmbpcsz260805`
* `.../storageAccounts/stazfuncsmbpcsz260805/fileServices/default`
* `.../storageAccounts/stazfuncsmbpcsz260805/fileServices/default/shares/poc-data`

The failed App Service plan does not exist. The resource group must not be deleted. The Defender-created Event Grid system topic and `StorageAntimalwareSubscription` are not project-owned and must not be explicitly targeted.

Share contents could not be counted through the current keyless/private path because the account has public networking disabled and no File private endpoint. Data disposition is therefore a deletion blocker.

Deleting the storage account would cascade the file service/share and can permanently destroy all share data. Seven-day share soft delete does not protect against storage-account deletion; account recovery is best effort, not guaranteed.

### 18.4 Locked Sequence

1. Canada capacity, provider, policy, name, and CIDR gates pass.
2. Bicep, documentation, and tests are updated for the independent Canada target.
3. Azure Validate and what-if pass against Canada with no East references or deletes.
4. The user explicitly confirms the exact East cleanup manifest and irreversible warning.
5. Only the project-created East storage account is deleted by exact ID; the resource group and protection topic remain untargeted.
6. Azure Deploy runs in Canada under separate authorization.
7. Full private-network, identity, deployment, FileREST, SMB, equal-hash, and cleanup verification completes.

### 18.5 Historical Decision

Canada Central progression was declined. Keep its assessment as historical comparison evidence and use section 19 for the current West US 2 decision and safe deployment-before-delete sequence.

---

## 19. West US 2 Region Migration Assessment

> **NON-EXECUTABLE HISTORICAL ASSESSMENT — SKU EVIDENCE CORRECTED BY SECTION 21.**
>
> The deleted West test deployment proved Windows PremiumV4 `P0v4`, not B1.
> Any statement in this section describing a successful B1 deployment is
> false historical interpretation and must not be used for validation.

Assessment date: 2026-08-06

The authoritative read-only assessment is:

`.copilot-tracking/plans/2026-08-06/west-us-2-region-migration-assessment.md`

### 19.1 Current Verdict

West US 2 supports every regional/global resource family in the 35-resource Windows Dedicated B1 graph. Windows .NET 8 isolated, Basic B1, VNet integration, StorageV2/Azure Files, private endpoints/DNS, Log Analytics, Application Insights, and role assignments are available.

West US 2 remains preferable to Canada Central. Read-only reconciliation found no active West App Service plan or app, but confirmed that `azfuncsmb` and plan `ASP-rgazfuncsmbdeveastus2-96c9` were briefly created in West US 2 and then deleted. The surviving deleted-site record identifies West US 2, despite the East-named resource group.

| Gate | West US 2 | Canada Central comparison |
|---|---|---|
| Basic tier usage/limit | CONDITIONAL PASS — `0/-1`; no finite Basic cap exposed | FAIL — `0/0` |
| Total Regional VMs | UNRESOLVED — quota API limit `0`, usage sentinel `-1`; Web fallback `0/0`; a West plan nevertheless deployed | FAIL — `0/0` |
| Microsoft.Network | PASS — Registered; VNet `0/1000`, PE `0/65536` | Registration is subscription-wide |
| Microsoft.Compute | PASS — Registered | Registration is subscription-wide |
| Microsoft.Quota | PASS — Registered; quota CLI visibility restored | Registration is subscription-wide |
| Storage accounts | PASS — `1/250`; two required | PASS — `0/250` |
| Global names | PASS at assessment time | Historical names passed |

The `-1` Basic limit is a service sentinel and is not proof of unlimited physical capacity. User clarification establishes that the deliberately deleted deployment used the intended SKU and was removed to release capacity. Active West plans and apps are now both zero.

There is no active plan to reuse, and reuse is explicitly out of scope. The target remains a separate project-owned B1 plan. The unchanged `0/0` and `-1` quota signals conflict with the successful B1 deployment and must not be treated as a definitive rejection.

### 19.2 Approved West Names

| Resource | Name |
|---|---|
| Resource group | `rg-azfuncsmb-dev-westus2` |
| Function App | `func-azfuncsmb-pcsz-wus2-260806` |
| App Service plan | `func-azfuncsmb-pcsz-wus2-260806-plan` |
| Host storage | `stafsmbhostwus2260806` |
| Target storage | `stafsmbdatawus2260806` |
| VNet | `vnet-azfuncsmb-dev-westus2` |
| Log Analytics | `log-azfuncsmb-dev-westus2` |
| Application Insights | `appi-azfuncsmb-dev-westus2` |

The resource group does not exist. The Function and both storage names were globally available at assessment time. All names satisfy applicable constraints and require a fresh pre-validation check.

### 19.3 Required West Architecture Change

The current Bicep cannot be used unchanged because it references the East target account/share as `existing`. A later authorized implementation must create the West target account, file service, and `poc-data`, bringing the West baseline to 35 created resources plus the optional verifier role.

The Function target URI, File private endpoint and DNS, FileREST share role, and optional verifier role must all resolve to the West target. Add a same-region validation preventing West compute from referencing East storage. Preserve separate host/target accounts, keyless/private storage, public Function/SCM ingress, and the FileREST/SMB protocol boundary.

SMBOAuth remains a separately authorized post-deployment account prerequisite until the Bicep schema exposes it. The supported verifier still requires a dedicated identity, exact share-scoped SMB MI role, `AzFilesSmbMIClient`, private DNS/reachability, and TCP 445.

### 19.4 Provider, Network, and Policy Gates

Under explicit authorization, `Microsoft.Network`, `Microsoft.Compute`, and `Microsoft.Quota` were registered with explicit subscription scope and each verified `Registered`. No other provider was registered. Provider registration is subscription-wide, not regional.

Quota visibility now confirms West US 2 VNet usage `0/1000` and private endpoint usage `0/65536`; the design requires one and four. The proposed `10.40.0.0/24` does not overlap any Network resource currently visible in the subscription; external connectivity still requires review.

Effective storage policies remain compatible with Shared Key disabled, public networking disabled, anonymous blob access disabled, private endpoints, HTTPS, and TLS hardening. Public Function/SCM effective policy compatibility remains unconfirmed until a West-compatible template undergoes ARM validation and what-if.

### 19.5 Empty Test RG and Implementation Readiness

Recent App Service activity unambiguously identifies `rg-azfuncsmb-dev-eastus2` as the test resource group, despite its East-named label and the app's West US 2 geo region. No separate West-named test RG exists.

Resource Graph and direct CLI both return zero resources in the identified RG. The West test plan/app are absent, and the prior storage account and Defender Event Grid topic return `ResourceNotFound`. The RG itself remains. These deletions were user-directed and were not performed by this assessment.

The former East cleanup manifest is historical. The implementation can no longer use existing target resources; the West template must create the new West-local target account, file service, and share.

Current readiness:

1. Provider, Network, Storage, service-availability, and global-name gates pass.
2. Prior successful B1 creation/deletion is accepted as capacity evidence; unchanged `0/0` and `-1` APIs are inconclusive rather than blocking.
3. Evidence is sufficient for an authorized West Bicep/docs/tests update.
4. Azure Validate remains blocked until the West template is implemented, locally built/tested, and the plan status is explicitly changed to Ready for Validation.

### 19.6 Next Decision

The old West test plan and app were deleted by the user and must not be reused. Paul Sczurek confirmed West US 2 and authorized the West-specific repository implementation using a separate project-owned B1 plan and new West-local target storage/share. Section 20 is the binding implementation contract. After implementation, local validation, and independent reviews, set Ready for Validation and invoke Azure Validate before requesting deployment authorization.

---

## 20. West US 2 Redesign Implementation Contract

> **SUPERSEDED NON-EXECUTABLE B1 CONTRACT — USE SECTION 21.**

Kickoff date: 2026-08-06

Authoritative implementation checklist:

`.copilot-tracking/plans/2026-08-06/west-us-2-redesign-implementation-plan.instructions.md`

### 20.1 Design Review Outcome

The pre-work Design Review passed. No blocking repository architecture ambiguity remains.

Locked decisions:

1. Target region is `westus2`.
2. Target resource group is `rg-azfuncsmb-dev-westus2`.
3. The plan remains Windows Dedicated App Service Basic B1 with Always On.
4. The West deployment creates a new keyless/private target storage account, file service, and `poc-data` share. It does not reference or reuse the former East target.
5. The baseline contains 35 created resources. The optional SMB verifier role is a conditional thirty-sixth resource.
6. The Function remains .NET 8 isolated and uses its system-assigned identity for host storage, FileREST, and Entra-authenticated Application Insights.
7. Host Blob/Queue/Table and target File endpoints remain private-only through private endpoints and linked private DNS.
8. Function HTTPS remains public with function authorization. SCM remains public with Microsoft Entra deployment authentication and basic publishing credentials disabled.
9. `WEBSITE_RUN_FROM_PACKAGE=1` and Entra-authenticated ZipDeploy remain the deployment model.
10. The optional verifier RBAC is modeled in Bicep; storage-account SMBOAuth enablement and supported client setup remain separate mutation/deployment gates.
11. The user already deleted the temporary West test app and plan. No coordinator cleanup action remains for them.
12. An empty East-named test RG does not by itself prove subscription-wide absence of every historical storage or protection resource. Inventory must be reconciled before any final absence or cleanup claim.

### 20.2 Locked West Resource Contract

| Resource | Locked value |
|---|---|
| Subscription | `f941228c-d6df-4b2f-93e0-2221773d2ba1` / `msft-mcaps-paulsczurek` |
| Region | `westus2` |
| Resource group | `rg-azfuncsmb-dev-westus2` |
| Function App | `func-azfuncsmb-pcsz-wus2-260806` |
| App Service plan | `func-azfuncsmb-pcsz-wus2-260806-plan` |
| Host storage | `stafsmbhostwus2260806` |
| Target storage | `stafsmbdatawus2260806` |
| Target file service/share | `default/poc-data` |
| VNet | `vnet-azfuncsmb-dev-westus2` |
| Integration subnet | `snet-functions-integration`, `10.40.0.0/26` |
| Private endpoint subnet | `snet-private-endpoints`, `10.40.0.64/27` |
| Verifier subnet | `snet-smb-verifier`, `10.40.0.96/27` |
| Log Analytics | `log-azfuncsmb-dev-westus2` |
| Application Insights | `appi-azfuncsmb-dev-westus2` |

Global names were available at assessment time and must be rechecked immediately before Azure Validate and deployment.

### 20.3 Created Resource Graph

The West baseline creates 35 resources:

| Group | Count |
|---|---:|
| Web: plan, app, app settings, FTP policy, SCM policy | 5 |
| VNet and three subnets | 4 |
| Four private DNS zones and four links | 8 |
| Four private endpoints and four zone groups | 8 |
| Host storage, target storage, target file service, target share | 4 |
| Log Analytics and Application Insights | 2 |
| Required Function RBAC assignments | 4 |
| **Total** | **35** |

When `smbVerifierPrincipalId` is supplied, Bicep creates one additional deterministic share-scoped `Storage File Data SMB MI Admin` assignment.

### 20.4 Storage and Runtime Contract

Both West storage accounts must be created with:

* `allowSharedKeyAccess=false`.
* `publicNetworkAccess=Disabled`.
* Anonymous Blob access disabled.
* HTTPS-only and TLS 1.2 or later.
* OAuth-default preference.

Host storage remains dedicated to identity-based `AzureWebJobsStorage`:

* `AzureWebJobsStorage__blobServiceUri=https://stafsmbhostwus2260806.blob.core.windows.net`
* `AzureWebJobsStorage__queueServiceUri=https://stafsmbhostwus2260806.queue.core.windows.net`
* `AzureWebJobsStorage__tableServiceUri=https://stafsmbhostwus2260806.table.core.windows.net`
* `AzureWebJobsStorage__credential=managedidentity`

The target contract becomes:

* `TargetFilesShareUri=https://stafsmbdatawus2260806.file.core.windows.net/poc-data`
* Target storage, file service, and share are created resources.
* Target share uses SMB and remains the common FileREST/SMB object boundary.
* Function code does not mount SMB or use a UNC path.

The runtime implementation is otherwise unchanged. Neo performs cross-contract verification only and edits runtime solely if the locked setting contract exposes a genuine mismatch.

### 20.5 Identity and Exact Scopes

The Function system-assigned identity receives:

| Role | Scope |
|---|---|
| `Storage Blob Data Owner` | `/subscriptions/f941228c-d6df-4b2f-93e0-2221773d2ba1/resourceGroups/rg-azfuncsmb-dev-westus2/providers/Microsoft.Storage/storageAccounts/stafsmbhostwus2260806` |
| `Storage Table Data Contributor` | Same host storage account |
| `Monitoring Metrics Publisher` | `appi-azfuncsmb-dev-westus2` |
| `Storage File Data Privileged Contributor` (`69566ab7-960f-475b-8e7c-b3118f30c6bd`) | `/subscriptions/f941228c-d6df-4b2f-93e0-2221773d2ba1/resourceGroups/rg-azfuncsmb-dev-westus2/providers/Microsoft.Storage/storageAccounts/stafsmbdatawus2260806/fileServices/default/fileshares/poc-data` |

When supplied, the verifier principal receives `Storage File Data SMB MI Admin` (`a235d3ee-5935-4cfb-8cc5-a3303ad5995e`) at the same exact `poc-data` share scope. No account, resource-group, or subscription-wide File role is authorized.

### 20.6 Network and Ingress Contract

Retain:

* VNet address space `10.40.0.0/24`, subject to final external/connected-network overlap checks.
* Integration subnet delegated only to `Microsoft.Web/serverFarms`.
* Separate nondelegated private-endpoint subnet.
* Separate verifier subnet.
* Route All.
* Host Blob, Queue, and Table private endpoints.
* Target File private endpoint.
* Linked zones `privatelink.blob.core.windows.net`, `privatelink.queue.core.windows.net`, `privatelink.table.core.windows.net`, and `privatelink.file.core.windows.net`.
* Normal service FQDNs in settings and client configuration.
* Public Function HTTPS with function authorization.
* Public SCM HTTPS with Entra-authenticated deployment, disabled FTP/SCM basic credentials, HTTPS only, and TLS 1.2 or later.

### 20.7 Ownership and Actions

| Owner | Authorized repository scope | Actions |
|---|---|---|
| Trinity | `infra/main.bicep`, West planning details | Create the 35-resource West graph; replace East existing-target references; lock West names/scopes/dependencies; provide validation parameter/wrapper strategy; build and hand off |
| Tank | `README.md`, `docs/architecture-redesign.md`, documentation tracking | Update operator and architecture guidance to West names, created target storage, 35-resource graph, inventory caveat, readiness sequence, and cleanup boundaries |
| Switch | `tests/**`, `scripts/**`, new redesign evidence | Update static/runtime cross-contract gates; assert no East dependencies; assert 35/36 resource behavior; run complete local suite; record exact evidence |
| Neo | Read-only runtime verification unless reassigned | Verify the URI-only runtime remains region-neutral and no East name is embedded |
| Fact Checker | Read-only final verification | Verify names, counts, scopes, region-local data path, and evidence claims |
| Rai | Read-only safety review | Verify identity scope, caller-data handling, public ingress, verifier privilege, inventory language, and cleanup safety |

Production file ownership remains non-overlapping.

### 20.8 Readiness Sequence

1. Trinity, Tank, and Switch implement their assigned repository changes; Neo verifies runtime neutrality.
2. Run Bicep lint/build, .NET restore/build/publish, contract tests, xUnit tests, static/compiled checks, documentation checks, and stale-artifact cleanup.
3. Run independent integration, Fact Checker, and Rai reviews.
4. Record current West evidence and set status to **Ready for Validation** only if all repository gates pass.
5. Invoke Azure Validate for the new West graph:
   * Prefer a subscription-scope validation/what-if wrapper that includes creation of `rg-azfuncsmb-dev-westus2` and the nested resource-group deployment without actually creating the RG.
   * Do not create the RG merely to satisfy tooling.
   * If Azure Validate requires a pre-existing RG, stop and obtain explicit user authorization to create the empty West RG before validation.
6. Review ARM validation and what-if for exactly the 35 baseline resources plus the optional verifier role only when parameterized.
7. Obtain explicit deployment authorization.
8. Create the West RG during the deploy phase unless its earlier creation was separately authorized for validation.
9. Deploy, wait for identity/RBAC/DNS propagation, Entra ZipDeploy, run runtime/FileREST/negative tests, then complete the independent SMB hash proof after the manual SMBOAuth/client gates.

Ready for Validation does not authorize Azure mutation or deployment.

### 20.9 Capacity, Inventory, and Cleanup Gates

The successful West US 2 B1 create/delete is stronger practical admission evidence than the contradictory `0/0`, `0/-1`, and `-1` quota telemetry. Treat telemetry as inconclusive, not as a current repository blocker. Fresh ARM validation/what-if and an explicitly authorized deployment remain the project-owned admission proof.

Before Ready for Validation:

* Recheck global names.
* Recheck providers remain registered.
* Recheck visible subscription network inventory and external/connected-network CIDRs.
* Reconcile the historical East inventory subscription-wide by resource ID/name and Resource Graph.
* Record only what is observed: the East-named test RG is empty and the temporary app/plan are deleted.
* Do not claim every East project resource is gone solely because the RG is empty.

No coordinator cleanup remains for the user-deleted temporary West app/plan. Never delete or target Defender-managed Event Grid topics, `StorageAntimalwareSubscription`, or unrelated resources elsewhere. Any future cleanup requires explicit resource IDs, ownership proof, dependency review, and separate destructive authorization.

### 20.10 Current Blockers

No blocking design ambiguity remains. Azure Validate is blocked only until the West repository implementation, local tests, evidence, and reviews complete.

External/deployment gates remain:

* Time-sensitive global-name availability.
* Effective policy, deny assignment, lock, and deployment/role permissions.
* External/connected-network CIDR overlap.
* Azure Validate behavior and B1 execution-time admission.
* RG creation authorization if validation tooling requires a pre-existing RG.
* Manual target-account SMBOAuth authorization/read-back.
* Dedicated verifier identity, conditional role propagation, supported client, private DNS, and TCP 445.
* Explicit deployment and destructive-cleanup authorization.

---

## 21. West US 2 PremiumV4 P0v4 Implementation Contract

> **Status:** Deployment Failed — Serialization Fix Pending Review and Partial-State Validation
>
> **This section is the only executable current planning authority.**

Kickoff: 2026-08-06T22:32:10-04:00

Authoritative checklist:

`.copilot-tracking/plans/2026-08-06/west-us-2-p0v4-implementation-plan.instructions.md`

### 21.1 User Decision and Evidence Correction

Paul Sczurek selected Windows Dedicated PremiumV4 `P0v4` for West US 2. The
deleted West test deployment proved `P0v4`; it did not prove B1. B1 capacity
claims in prior West planning/status artifacts are superseded and must not be
used as readiness evidence.

The following remain locked:

* Subscription `f941228c-d6df-4b2f-93e0-2221773d2ba1`.
* Region `westus2`.
* Resource group `rg-azfuncsmb-dev-westus2`.
* Function `func-azfuncsmb-pcsz-wus2-260806`.
* Plan `func-azfuncsmb-pcsz-wus2-260806-plan`.
* Host storage `stafsmbhostwus2260806`.
* Target storage `stafsmbdatawus2260806`.
* Target file service/share `default/poc-data`.
* VNet `vnet-azfuncsmb-dev-westus2` and the section 20 subnet names/CIDRs.
* Log Analytics `log-azfuncsmb-dev-westus2`.
* Application Insights `appi-azfuncsmb-dev-westus2`.

### 21.2 Hosting, Identity, Storage, and Network Contract

The plan is Windows Dedicated PremiumV4 `P0v4`, one instance, with Always On,
.NET 8 isolated Functions v4, and a system-assigned Function identity.

Retain:

* Separate newly created host and target storage accounts.
* `allowSharedKeyAccess=false`, `publicNetworkAccess=Disabled`, OAuth-default,
  HTTPS-only, TLS 1.2+, anonymous Blob access disabled, and deny-by-default
  storage ACLs.
* Identity-based host Blob/Queue/Table URIs and the existing exact Function
  identity roles.
* `TargetFilesShareUri=https://stafsmbdatawus2260806.file.core.windows.net/poc-data`.
* Share-scoped `Storage File Data Privileged Contributor` for the Function.
* Four private endpoint/DNS services: host Blob, Queue, Table, and target File.
* Dedicated delegated Function integration subnet, separate private-endpoint
  subnet, and reserved verifier subnet.
* `WEBSITE_RUN_FROM_PACKAGE=1` with Entra-authenticated ZipDeploy.

Runtime source is expected to remain unchanged because it is URI- and
identity-driven.

### 21.3 Accepted Public Ingress Trade-off

The user explicitly accepts public Function and public SCM exposure for this
POC:

* Function HTTPS is public and protected by Function authorization and
  `x-functions-key`.
* SCM HTTPS is public and uses Microsoft Entra deployment authentication.
* FTP and SCM basic publishing credentials are disabled.
* HTTPS/TLS controls remain enabled.
* Storage Blob/Queue/Table/File data-plane endpoints remain private-only.

Do not describe Function or SCM ingress as network-restricted, private, or
private-endpoint protected.

### 21.4 Resource and Protection Contract

The resource-group deployment retains the 35-resource application baseline
plus the conditional verifier assignment when parameterized. Trinity must add
a supported `CanNotDelete` protection layer without blocking normal initial
deployment:

* Preferred model: one resource-group-scope `CanNotDelete` management lock in
  the subscription wrapper, deployed immediately after the target resource
  group exists and before the nested application deployment.
* The wrapper what-if should therefore show the new RG, nested deployment,
  and one protection lock in addition to the nested 35-resource baseline.
* The lock protects the newly created target storage and network resources
  through inheritance. Protecting additional project resources is acceptable.
* If ARM validation proves this ordering unsupported, stop and return to
  Design Review; do not silently omit protection.

Cleanup requires a separately authorized two-step workflow:

1. Inventory resources, dependencies, ownership, and target data; obtain
   explicit authorization to unlock.
2. Delete the exact project lock, verify its removal, then obtain/confirm
   destructive cleanup authorization before deleting any protected resource.

Never target Defender-managed Event Grid topics,
`StorageAntimalwareSubscription`, or unrelated resources.

### 21.5 SMB Verifier Role Lifecycle

When `smbVerifierPrincipalId` is non-null, the share-scoped
`Storage File Data SMB MI Admin` assignment is persistent for as long as that
parameter remains present. It is not PIM, eligible, time-bound, or
automatically removed.

After the equal-hash proof:

1. Remove `smbVerifierPrincipalId` from the approved parameters.
2. Review what-if to confirm deletion of only the verifier assignment.
3. If protected by the project lock, obtain explicit unlock authorization.
4. Remove the exact verifier assignment under cleanup authorization.
5. Verify absence and reapply/retain required protection as appropriate.

Manual SMBOAuth enablement and supported verifier-client setup remain
separately authorized external gates.

### 21.6 Fail-Closed Partial-Resume Contract

`scripts/Invoke-WestPartialResumeValidation.ps1` accepts no arguments and is
the only current partial-resume validation invocation. It requires:

* the exact subscription, resource group, region, names, P0v4/PremiumV4 SKU,
  and capacity one;
* exactly one known Microsoft.Web `Total Regional VMs` entry with integer
  nonnegative use, positive limit, and positive available capacity;
* the exact 25-resource live inventory, lock, storage security, existing
  private endpoints/DNS/monitoring/plan, and pinned governance NSG identities;
* the private-endpoint NSG attached and the verifier NSG unattached;
* no active ARM deployment or Network write;
* stable pre/post inventory state and ETags;
* canonical overlay template, parameters, and package hashes;
* Provider validation and exact 9 Create / 25 unchanged Ignore / 0 Modify /
  0 Delete full-payload what-if.

Zero, negative, sentinel, duplicate, missing, malformed, exhausted,
contradictory, or query-error quota states fail closed. Prior P0v4 history is
advisory only. The validator always requires independent review and always
emits `ReadyForDeployment=false`.

### 21.7 Current Parameter and Historical Guidance Rules

`.azure/partial-resume.parameters.json` contains only the locked `westus2`
location accepted by `infra/partial-resume.bicep`. Names, scope, role IDs,
capacity, and resource bindings are repository-owned constants. The original
`.azure/validation.parameters.json` and subscription wrapper are clean-state
history and are not partial-resume artifacts.

Sections 1 through 20 and the 2026-08-05/earlier B1 plans are historical only.
Current README, architecture documentation, scripts, tests, parameters, and
operator commands must contain no executable East, Canada, B1, Consumption,
shared-key, public-storage, or key-listing path.

### 21.8 Current Revision Ownership

Apoc independently owns the governance-safe overlay, validator, tests, and
directly coupled documentation for this revision. The rejected revision owners
were locked out from advising or co-authoring. Existing artifacts were used as
read-only evidence only. Independent review remains required before any future
deployment authorization.

### 21.9 Readiness Sequence

The original readiness sequence completed and its one-attempt authorization was
consumed. Current retry readiness requires:

1. Obtain governance disposition for the verifier NSG attachment without this
   repository adopting or detaching governance resources.
2. Obtain known positive Microsoft.Web capacity.
3. Re-run the canonical partial overlay validator against a quiet, stable
   25-resource inventory.
4. Independently review the exact fresh hashes and full tuple allowlist.
5. Recheck policy, deny assignments, permissions, locks, names, and CIDRs.
6. Obtain new explicit authorization before any second deployment attempt.

No retry, lock change, role change, SMBOAuth enablement, unlock, or cleanup is
currently authorized.

### 21.10 Current Blockers

Repository blockers:

* Governance attached the verifier NSG despite the required unattached
  baseline.
* Microsoft.Web `Total Regional VMs` remains exactly `0/0`.
* Independent review of a fresh conforming overlay proof.

External/deployment gates:

* Time-sensitive names, provider state, policy, deny assignments, permissions,
  locks, capacity, and CIDRs.
* New explicit authorization before any second deployment attempt.
* Identity/RBAC/DNS/private endpoint/package/startup propagation.
* Manual SMBOAuth authorization/read-back.
* Dedicated verifier identity/client/private route/TCP 445 and equal hash.
* Explicit unlock and destructive-cleanup authorization.

### 21.11 Historical Trinity P0v4 Implementation Evidence

Trinity completed the authorized infrastructure, protection, and parameter
work without Azure mutation:

1. `infra/main.bicep` now deploys Windows PremiumV4 `P0v4`, capacity one,
   while preserving Always On, system identity, VNet integration, private
   keyless storage, monitoring, public Function/SCM, exact RBAC, and the
   optional persistent verifier assignment.
2. The compiled application graph remains 35 baseline resources plus one
   conditional verifier role.
3. `infra/main.subscription.bicep` creates the dedicated West resource group,
   invokes `resource-group-lock.bicep`, and only then deploys the application
   graph. The module applies the predictable RG-scope
   `lock-azfuncsmb-protect` `CanNotDelete` lock. The application deployment
   explicitly depends on successful lock creation, eliminating an unlocked
   partial-application state. `CanNotDelete` permits resource creation and
   normal updates but requires authorized explicit removal before protected
   deletion.
4. `.azure/validation.parameters.json` contains only `location=westus2`,
   `resourceGroupName=rg-azfuncsmb-dev-westus2`, and empty `tags`. It contains
   no identity, secret, East/Canada, B1, shared-key, or public-storage value.
5. Main, wrapper, and lock-module Bicep lint/build passed. In-memory compiled
   checks passed for `P0v4`/`PremiumV4`, capacity one, 35+1 graph count,
   wrapper ordering, deterministic lock name/level, keyless/private storage,
   secret-free outputs, and safe parameter keys. IDE diagnostics returned no
   findings for all three Bicep files.
6. The current post-correction integrated runner passed with zero failures:
   72 static checks, 146 predeployment checks, 50 contract checks, and 30 xUnit
   tests, 298 total.
7. The consumed first-attempt no-argument technical preflight passed with
   `QuotaDisposition=UnsupportedAdvisory`,
   `ReadyForArmValidation=true`, `ReadyForDeployment=true`, and exit code 0.
   This historical pre-attempt result is not retry authorization.
8. After the Rai Yellow lock-order remediation, wrapper/main/lock-module
   lint/build, compiled dependency/schema checks, and IDE diagnostics passed.
   The latest serialization-fix runner supersedes the earlier totals and passed
   72 static checks, 146 predeployment checks, 50 contract checks, and 30 xUnit
   tests, 298 total.

This completes the recorded Trinity, Switch, Tank, and Neo section 21 ownership.
Switch's fail-closed validation and evidence, Tank's P0v4 documentation/status
work, and Neo's runtime-neutrality verification are complete. Lock-order
remediation and independent regression coverage for the original graph are
complete. The first authorized attempt consumed the schema-version-3 proof and
failed once with `AnotherOperationInProgress`. No retry is authorized. The
serialization correction is locally validated but not yet ARM validated or
reviewed through what-if against the partial state.

### 21.12 Current Repository Transition

Completed repository evidence includes:

* Bicep lint/build, .NET restore/Release build/publish, 50 contract tests,
  30 xUnit tests, 72 static checks, and 146 predeployment tests, 298 total.
* Deterministic subnet ordering and Function/private-endpoint dependencies are
  locally validated.
* Completed Switch validation/evidence, Tank documentation/status, and Neo
  runtime-neutrality work.

Authorization and execution state:

* Paul explicitly authorized one deployment attempt outside the technical
  preflight; it was consumed.
* No retry is authorized.
* The attempt failed once with `AnotherOperationInProgress`; diagnosis
  correlation `15338a94-3421-43e3-ad79-a1c1aec4e33a`.
* Twenty-two indexed resources exist, all `Succeeded` and protected by
  `lock-azfuncsmb-protect` `CanNotDelete`.
* The integration subnet, Function App/settings/publishing policies, and direct
  Function identity role assignments are absent.
* No runtime, SMBOAuth, SMB, verifier-role removal, unlock, or cleanup success
  is claimed.

Before any second attempt, independently review the correction, run fresh ARM
validation and reviewed what-if against the partial state, rerun technical
preflight, and obtain new explicit retry authorization.

### 21.13 Prior Official Validation Proof

> **Historical after section 21.16.** This proof predates canonical artifact
> hashes and the simplified current evidence schema. It cannot satisfy the
> current predeployment gate.

| Check | Safe command summary | Result | Timestamp |
|-------|----------------------|--------|-----------|
| Workflow execution | Official `workflow.ps1` loop from no `CompletedStep` through `UpdateStatus` | Pass; workflow state advanced only after each successful action and reported complete | 2026-08-06T23:19:38-04:00 |
| Authentication/context | Explicit `az account show` for the locked subscription | Pass; subscription enabled and authenticated as an interactive user | 2026-08-06T23:19:38-04:00 |
| Providers/region | Read-only provider registration and App Service SKU-location queries | Pass; all required providers registered and `P0v4` listed in `westus2` | 2026-08-06T23:19:38-04:00 |
| Names/inventory | Non-mutating Function/Storage name checks plus subscription inventory | Pass; three global names available, target RG absent as expected, no locked-name resource present | 2026-08-06T23:19:38-04:00 |
| Permissions/locks/deny | Current-principal role lookup, deny-assignment lookup, and subscription lock inventory | Pass; Owner at subscription scope, no subscription-scope deny assignment or lock | 2026-08-06T23:19:38-04:00 |
| Network CIDR | Read-only subscription VNet inventory against `10.40.0.0/24` | Pass; zero existing VNets and zero overlaps | 2026-08-06T23:19:38-04:00 |
| Policy | Applicable assignment discovery plus subscription-scope ARM policy evaluation | Pass; three enforced subscription/ancestor Defender assignments discovered and ARM validation returned no policy error | 2026-08-06T23:19:38-04:00 |
| Bicep core validation | Official Bicep recipe helper with subscription scope, `westus2`, `infra/main.subscription.bicep`, and `.azure/validation.parameters.json` | Pass; CLI, authentication, Bicep compilation, and subscription ARM validation succeeded | 2026-08-06T23:19:38-04:00 |
| What-if | Structured ResourceIdOnly subscription what-if | Pass; 37 creates, 0 modifies, 0 deletes: RG + deterministic lock + 35-resource nested graph | 2026-08-06T23:19:38-04:00 |
| Local build/tests | `scripts/Invoke-RedesignValidation.ps1` after generated-artifact cleanup | Pass; Bicep lint/build, restore/build/publish, 68 static, 38 predeployment, 50 contract, and 30 xUnit checks | 2026-08-06T23:19:38-04:00 |
| Static role verification | Review managed identity, role definitions, principals, operations, and scopes against the HTTP-only runtime | Pass; locked host Blob/Table, monitoring, and share-scoped File roles are present; optional verifier role remains conditional | 2026-08-06T23:19:38-04:00 |
| Fail-closed deployment gate | `Test-WestPredeployment.ps1` with ARM/what-if evidence but without deployment authorization | Expected nonzero; `ReadyForArmValidation=true`, `ReadyForDeployment=false`, contradictory/non-positive quota telemetry retained | 2026-08-06T23:19:38-04:00 |
| Azure mutation | Resource-group and locked-resource inventory after validation | Pass; target RG remains absent and no target resource was created | 2026-08-06T23:19:38-04:00 |

### 21.14 Official Azure Deploy Preflight Attempt

| Check | Result | Timestamp |
|-------|--------|-----------|
| User authorization | Paul explicitly authorized deployment; recorded as orchestrator context and intentionally outside the technical preflight | 2026-08-07T08:04:39.108-04:00 |
| Plan and validation proof | Pass; plan remains `Validated` and `.azure/validate-status.json` remains `UpdateStatus` | 2026-08-07T08:05:02.834-04:00 |
| Authentication/context | Pass; confirmed subscription is enabled and authenticated as an interactive user | 2026-08-07T08:05:02.834-04:00 |
| Target RG | Pass; `rg-azfuncsmb-dev-westus2` remains absent as required before the subscription wrapper creates it | 2026-08-07T08:05:02.834-04:00 |
| Deployment permissions | Pass; deploying principal has Owner at subscription scope; no subscription-scope deny assignment or lock found | 2026-08-07T08:05:02.834-04:00 |
| Mandatory fail-closed gate | Fail; `ReadyForArmValidation=true`, `ReadyForDeployment=false`, exit code 1 despite deployment authorization | 2026-08-07T08:05:02.834-04:00 |
| Exact quota blocker | Microsoft.Web `Total Regional VMs`: current 0, limit 0, available 0; `QuotaTelemetryPositive=false`, `QuotaTelemetryContradictory=true` | 2026-08-07T08:05:02.834-04:00 |
| Infrastructure deployment | Not started; no deployment name or subscription deployment was created | 2026-08-07T08:05:02.834-04:00 |
| Created resources/endpoints/live RBAC/post-deploy | None; not applicable because the mandatory pre-deploy gate failed | 2026-08-07T08:05:02.834-04:00 |

### 21.15 Rejected Binary Quota Gate

The former positive-only hard block is historical and non-authoritative.
Morpheus rejected that implementation. Apoc, Switch, Trinity, and Neo are
locked out of this artifact revision; Dozer independently owns the replacement.

### 21.16 Consumed Clean-State Admission (Historical)

> **Superseded for partial resume:** This section records the technical gate
> consumed by the first attempt. Its full subscription template, tri-state
> quota admission, validation helper, proof, and preflight result must not be
> reused to resume the protected resource group.

The first attempt used a clean-state 37-Create proof and a POC-specific
sentinel admission. That authorization was consumed by the failed attempt.
Current partial-resume admission requires known positive Microsoft.Web quota
and the dedicated overlay contract in sections 21.24 and 21.25. The current
script never represents human authorization and never emits deployment
readiness.

### 21.17 Security Revision Validation

> **Historical:** This validation predates the tri-state revision. Current
> results are in sections 21.24 and 21.25.

Executed 2026-08-07 after the independent revision:

| Check | Result |
|---|---|
| Bicep lint/build | Passed for main and subscription templates |
| .NET restore/build/publish | Passed; 0 warnings, 0 errors |
| Runtime contract tests | 50/50 passed |
| xUnit tests | 30/30 passed |
| Static and compiled contracts | 68/68 passed |
| Disposable-POC predeployment tests | 79/79 passed |
| Live read-only preflight | Expected exit 1; account/providers/P0v4 location verified, quota exactly 0/0, canonical proof bundle absent |
| Generated artifacts | Validation runner removed `tests/.artifacts`; no deployable `infra/*.json` remained |

The live result was `ReadyForArmValidation=false` and
`ReadyForDeployment=false`. No Azure deployment or mutation was run.

### 21.18 Historical Tri-State Official Azure Validation Proof

Executed 2026-08-07 through the official Azure Validate `workflow.ps1` and the
repository's no-argument `scripts/Invoke-WestAzureValidation.ps1` helper.

> **Superseded:** The proof below is retained as first-attempt validation
> history only. It is not current partial-resume evidence and its helper must
> not be used against the protected resource group.

| Evidence | Result |
|---|---|
| Schema/workflow | Version 2; `azure-validate` |
| Validation window | `2026-08-07T14:04:41.104Z` through `2026-08-07T15:04:41.104Z` |
| Scope | Locked subscription deployment `windows-files-p0v4-validation` in `westus2`, targeting `rg-azfuncsmb-dev-westus2` |
| Template SHA-256 | `246BE20F57A3AD615165A59BF9274C1C778215058A6AD90F3AD7613F32C26F78` |
| Parameters SHA-256 | `58D4D38EDD2CF7F5170772A6B7CC494B3423552DB2F7E639E0BD99DD9E579DEC` |
| Package SHA-256 | `59603C7B3A1E4B71AC542962900380346954FA65037DED2C46FBC347B97D8077` |
| Target | Exact locked names; Windows `P0v4`/`PremiumV4`, capacity 1 |
| ARM validation | Provider-level subscription validation passed |
| Structured what-if | 37 Create / 0 Modify / 0 Delete |
| Build verification | Release build passed with 0 warnings and 0 errors |
| Static role verification | 51/51 focused static checks passed |
| Azure mutation | None; validation and what-if only |

The proof remains technical evidence only. It does not authorize deployment.
Human authorization and one-attempt/no-retry enforcement remain orchestrator
responsibilities.

### 21.19 Consumed Pre-Attempt Validation Proof

The schema-version-3 proof and exact 37 Create / 0 Modify / 0 Delete what-if
were valid for the consumed first attempt. They are historical pre-attempt
evidence and do not validate the serialization correction against the current
partial state.

| Evidence | Result |
|---|---|
| Canonical source | `.azure/validation-proof.json` |
| Schema/workflow | Version 3; `azure-validate` |
| Disposition | Consumed by the first authorized attempt |
| Reviewed what-if | 37 Create / 0 Modify / 0 Delete before the first attempt |
| Historical local validation | 72 static + 146 predeployment + 50 contract + 30 xUnit = 298 checks passed |
| Current replacement | Governance-safe overlay evidence is in sections 21.24 and 21.25 |

Fresh proof and partial-state validation are required before any authorized
retry.

### 21.20 Consumed Technical Preflight

`.azure/preflight-result.json` records the technical result used by the
consumed first attempt.

| Field | Result |
|---|---|
| Canonical source | `.azure/preflight-result.json` |
| Consumed disposition | `UnsupportedAdvisory` |
| Consumed Ready for ARM validation | `true` |
| Consumed Ready for deployment | `true` |
| Current retry readiness | Not established |
| Human authorization/retry controls | Outside the technical preflight; orchestrator-owned |
| Authorization | Paul's one-attempt/no-retry authorization was consumed |
| Attempt result | Failed once with `AnotherOperationInProgress` |
| Retry authorization | None |

The consumed `ReadyForDeployment=true` result does not authorize a retry.

### 21.21 Single Authorized Deployment Attempt

Paul authorized exactly one deployment attempt with no retry. The canonical
no-argument preflight ran exactly once immediately before execution and passed:
schema-version-3 validation proof was fresh and hash-bound; the schema-version-1
attempt artifact matched the proof contract; disposition was
`UnsupportedAdvisory`; `ReadyForDeployment=true`; and target inventory was
zero.

| Evidence | Result |
|---|---|
| Deployment name/scope | `windows-files-p0v4-validation`; subscription scope; `westus2` |
| Attempt count | One create command executed; no retry, fallback, or second create |
| Terminal status | `Failed` |
| Subscription error | `DeploymentFailed` |
| Nested error target | `Microsoft.Network/virtualNetworks/subnets` resource `vnet-azfuncsmb-dev-westus2/snet-functions-integration` |
| Nested error code | `AnotherOperationInProgress` (`Conflict`) |
| Network operation follow-up | Referenced Network operation later reported `Succeeded`, but the integration subnet is absent and the ARM deployment remains terminally failed |
| Resource group | `rg-azfuncsmb-dev-westus2` exists in `westus2`, provisioning succeeded |
| Protection | `lock-azfuncsmb-protect` exists at RG scope with `CanNotDelete` |
| Indexed ARM inventory | 22 resources, all `Succeeded` and protected by `lock-azfuncsmb-protect`: P0v4 plan; two storage accounts; VNet; Log Analytics; Application Insights; four private endpoints; four generated endpoint NICs; four private DNS zones; four VNet links |
| Child-resource inventory | Target file service/share, four private endpoint DNS zone groups, and subnets `snet-private-endpoints` and `snet-smb-verifier` succeeded |
| Missing planned resources | `snet-functions-integration`, Function App, app settings, FTP/SCM publishing policies, and all Function identity role assignments |
| Storage posture | Both accounts are OAuth-default, Shared Key disabled, public network disabled, TLS 1.2; `poc-data` exists at 100 GiB |
| Private network | Four private endpoints succeeded with Approved connections; four private DNS zones and links exist |
| Live RBAC | Zero project role assignments because the Function identity was not created |
| Publish/runtime/SMBOAuth/SMB proof | Not attempted after infrastructure failure |
| Endpoint | Not provisioned; `https://func-azfuncsmb-pcsz-wus2-260806.azurewebsites.net` is unavailable |
| Cleanup | Not authorized or performed; partial resources and lock preserved |

This consumes the authorized one-attempt/no-retry allowance. Any correction or
second deployment requires new explicit authorization and a fresh canonical
validation/preflight cycle.

### 21.22 Diagnosed Network Serialization Correction

Dozer correlated deployment `AnotherOperationInProgress` to deterministic
sibling subnet child-resource concurrency. Correlation
`15338a94-3421-43e3-ad79-a1c1aec4e33a` and integration failure
`5FA5296CA353907E` show sibling writes starting within milliseconds; referenced
backend Network operations subsequently succeeded.

The stable locked partial state remains unchanged: 22 top-level resources
succeeded, including P0v4, storage, VNet, monitoring, four private endpoints,
private DNS zones/links, and endpoint NICs. The private-endpoint and verifier
subnets exist. The integration subnet, Function App, settings, publishing
policies, and Function identity RBAC remain absent.

The approved repository correction serializes subnet writes as integration,
then verifier, then private-endpoint subnet, and makes Function creation wait
for the integration subnet and all four private endpoints. This task
authorizes no Azure mutation, retry, ARM validation/what-if, unlock, or cleanup.
Implementation and local validation are complete. Bicep lint/build and
compiled schema/dependency checks passed; the full suite passed 72 static,
146 predeployment, 50 contract, and 30 xUnit checks. The IDE diagnostics
service was unavailable during this correction run. No redeployment
authorization is claimed.

### 21.23 Exact Partial-Resume Admission and Fresh Drift Rejection

> **Superseded rejection history:** This parent-VNet approach must not be used
> for partial resume. Sections 21.24 and 21.25 define the current overlay and
> admission contract.

Morpheus independently revised the rejected Bicep and validator artifacts.
The Bicep graph now explicitly sets four DNS-link
`resolutionPolicy: 'Default'` values, VNet
`privateEndpointVNetPolicies: 'Disabled'`, and private-endpoint-subnet
`privateEndpointNetworkPolicies: 'Disabled'`. It omits create-only
`enabledProtocols` from the existing share update while retaining independent
post-deployment SMB verification, subnet serialization, private/keyless
storage, deterministic RBAC, and lock protection.

Official validation now supports only pristine
37 Create / 0 Modify / 0 Delete / 0 Ignore / 0 NoChange and the diagnosed
partial-resume 9 / 10 / 0 / 5 / 18 mode. Partial resume pins 83 exact tuples
with SHA-256
`59068DA3D7C0A0F1BC06FABB6B5E2F4B54266EA6FC249733EE980161474C8749`.
Each tuple binds resource ID, resource change type, property path, property
change type, before value, and after value. Full-payload what-if, exact live
inventory, canonical artifact hashes, timestamps, expiry, and one-attempt
preflight bindings are mandatory.

The complete local suite passed 286/286 checks. Provider ARM validation passed
without mutation. The fresh full-payload what-if was captured at
`2026-08-07T17:50:24.181Z` and rejected:

| Change type | Expected | Actual |
|---|---:|---:|
| Create | 9 | 9 |
| Modify | 10 | 11 |
| Delete | 0 | 0 |
| Ignore | 5 | 7 |
| NoChange | 18 | 17 |

The fresh inventory contains two unexpected NSGs. The private-endpoint NSG is
attached to `snet-private-endpoints`, and the what-if proposes deleting that
attachment; both NSGs also appear as unlisted Ignore changes. The actual tuple
SHA-256 is
`68004F48965F44CBC397DC5C0CB3B339F1E69E5C34D05967F8213CFB4D42002D`.
No canonical validation proof was issued. The technical preflight records
`ReadyForArmValidation=false` and `ReadyForDeployment=false`.

No Azure resource was created, modified, deleted, detached, unlocked, retried,
or cleaned up during this revision. Human authorization remains
orchestrator-owned, and no second attempt is authorized.

### 21.24 Governance-Safe Partial-Resume Overlay

The rejected parent-VNet partial validator is superseded for resume purposes by
the resource-group-scoped `infra/partial-resume.bicep` overlay. The original
subscription template remains historical/full-create infrastructure and must
not be used against the protected partial state.

The overlay declares the existing VNet, private and verifier subnets, both
governance NSGs, storage, share, plan, monitoring, private endpoints, DNS
resources, Smart Detection, and lock as `existing`. Its compiled template emits
exactly nine deployable resources:

1. `snet-functions-integration` as a standalone child subnet;
2. the Function App with system identity and existing P0v4 plan;
3. FTP publishing policy disabled;
4. SCM publishing policy disabled;
5. exact keyless app settings;
6. host Blob Data Owner;
7. host Table Data Contributor;
8. Monitoring Metrics Publisher at Application Insights;
9. Storage File Data Privileged Contributor at
   `stafsmbdatawus2260806/default/poc-data`.

It emits no parent `Microsoft.Network/virtualNetworks` resource, no PUT for
either existing subnet, and no governance NSG resource. Microsoft documents
`Microsoft.Network/virtualNetworks/subnets/{subnetName}` as the operation that
creates or updates the specified subnet, and Bicep guidance recommends managing
subnets as child resources for independent lifecycle safety:

* <https://learn.microsoft.com/rest/api/virtualnetwork/subnets/create-or-update>
* <https://learn.microsoft.com/azure/azure-resource-manager/bicep/scenarios-virtual-networks>

The empirical Provider what-if confirms this compiled shape against the live
resource group:

| Evidence | Final result |
|---|---|
| Captured | `2026-08-07T21:07:47.545Z` |
| Expires | `2026-08-07T22:07:47.545Z` |
| Scope/deployment | Resource group `rg-azfuncsmb-dev-westus2`; `windows-files-p0v4-partial-resume-validation` |
| ARM validation | Provider validation passed without mutation |
| What-if | 9 Create / 0 Modify / 0 Delete / 25 unchanged Ignore / 0 NoChange |
| Compiled template SHA-256 | `86C1EAB3F2061FB30F8D3A468BF0E3823FC2157835B75CA480B0DD58724E133E` |
| Parameters SHA-256 | `B3EBDBE8741B1EFB2EE9C79140436A99D91CD93A03EBEC493421994FB6279515` |
| Package SHA-256 | `70B9BAEE2C4A3C03F27B36FB1931A5B322851762A7723A3644DE09A1118278FD` |
| Full normalized tuple SHA-256 | `CB3B7F369C47E91E7729B463A59A90CC804407EECFF6FFF9603E9D42B1B92922` |
| What-if evidence SHA-256 | `D4150F625CEE148A5232B5F2B9FE868E5C71D091593C1B555C1CCBC8DA52BD7D` |
| Before inventory file SHA-256 | `B9F50F0F418C63C4EE361510C20FB976D55E390110142D60115CA2EB7F39122B` |
| After inventory file SHA-256 | `633CB5BF61E4C53DE21792E57158F6D770DE15322DBDD83854A021B41B5D4847` |
| Protected state stable | `true`; `protectedStateSha256` unchanged at both snapshots: `C767BA242CCCD43B69CEB98A96E56AD534BC20950F9F404AFA5F6188A83476A2` |
| Active operations | No active ARM deployment or Network write |
| Pre-attempt evidence | Consumed by previous cycle; must re-run `scripts\Test-WestPredeployment.ps1` immediately before deploy |
| Quota disposition | `UnsupportedAdvisory` — classification unchanged |
| Readiness | Technical `ReadyForDeployment=true`; human authorization remains separately required and absent |

The 25 Ignore entries are the exact existing top-level inventory and have
identical before/after payloads with no deltas. No response-only `NoEffect`
exception was needed.

### 21.25 Governance Drift and Remaining Admission Blockers

The child-subnet overlay is empirically safe for preserving existing subnets
and NSG attachments: compiled ARM and live what-if contain no operation against
the parent VNet, either existing subnet, or either governance NSG. That does not
make the deployment admissible.

The canonical pre/post snapshots found:

* VNet and subnet ETag
  `W/"59f06b39-f2c3-4b28-a04c-eb18da19802f"`;
* private NSG ETag
  `W/"3bc5e1f5-7582-4885-acba-fae5fdacc205"`;
* verifier NSG ETag
  `W/"6f43c209-aa4e-40ec-88c4-ba1857c6a9e9"`;
* private-endpoint NSG attached to `snet-private-endpoints`;
* verifier NSG attached to `snet-smb-verifier`;
* latest successful VNet writer object ID
  `7355f99c-0211-455d-aa02-4a559687ae60`, identified for this POC as
  `MCAPSGov-AutomationApp`;
* exactly one Microsoft.Web `Total Regional VMs` entry at `0/0`, classified
  strictly as `UnsupportedAdvisory` only after no-adjustable-Web-quota and
  positive Compute-capacity checks.

Both governance NSGs must remain attached to their exact subnets with no custom
rules and the exact six Azure default rules. No repository code may detach,
adopt, update, or delete either NSG. The final post-query snapshot rechecks both
attachments/rules, private/keyless/default-deny storage, lock and resource
health, and active deployments/Network writes before producing the short-lived
result.

Technical admission passed for the captured window. It authorizes no
deployment: the one-attempt authorization remains orchestrator-owned and must
be separately obtained after independent review. Expiry requires fresh
non-mutating proof generation, not a silent deployment retry.

The workspace evidence is locally tamperable by a workspace writer. That is an
accepted risk for this disposable, data-free, single-operator POC; it is not a
production authorization or tamper-resistance mechanism. Human authorization
remains an orchestrator concern and is not represented by a switch or local
approval artifact.

---

## Appendix A. Non-Executable West B1 Completion Record

> **HISTORY ONLY — DO NOT IMPLEMENT, VALIDATE, OR DEPLOY.**
>
> This record predates the P0v4 decision in section 21. References to B1,
> prior counts, validation results, or readiness do not satisfy current gates.

Trinity completed the authorized West infrastructure implementation:

1. `infra/main.bicep` is locked to the approved `westus2` defaults and contains
   no executable East/Canada resource dependency.
2. The West deployment creates both storage accounts and creates
   `stafsmbdatawus2260806/default/poc-data` rather than referencing historical
   resources.
3. Both accounts are keyless/private from creation: Shared Key disabled,
   public networking disabled, anonymous Blob access disabled, HTTPS-only,
   TLS 1.2, OAuth-default preference, and deny-by-default network ACLs.
4. The target File private endpoint/DNS, FileREST URI, Function share role, and
   optional verifier role resolve to the created West target.
5. The compiled resource-group graph contains exactly 35 baseline resources
   plus one conditional verifier role.
6. `infra/main.subscription.bicep` creates
   `rg-azfuncsmb-dev-westus2` and scopes the nested resource-group deployment
   for future subscription ARM validation/what-if without creating the RG now.
7. Main and wrapper Bicep lint/build pass. In-memory compiled schema, storage
   security, exact count/scope, stale-region, and forbidden-secret checks pass.

After Switch's update completed, the complete static runner passed 56/56 with
no failures and removed its temporary compiled artifact. The overall plan
remains **West US 2 Redesign Implementation In Progress**, not Ready for
Validation, pending the remaining owner work and independent reviews.
