# Project Context

- **Owner:** Paul Sczurek
- **Project:** Disposable Windows Consumption Function App that writes caller-provided text through FileREST to an SMB-capable Azure Files share and proves byte identity from an independent SMB client.
- **Stack:** .NET 8 isolated Azure Functions, C#, Azure.Storage.Files.Shares, Bicep, Windows Consumption, Azure Storage, Azure Files/SMB, PowerShell
- **Source plan:** `.copilot-tracking/plans/2026-08-05/windows-function-azure-files-poc-plan.instructions.md`
- **Created:** 2026-08-05T18:55:27.332-04:00

## Learnings

- Own Bicep, Functions hosting, Storage, Azure Files, and infrastructure validation.

## 2026-08-05

- Generated `infra/main.bicep` for the approved Windows Consumption and Azure Files POC.
- Preserved the FileREST-over-HTTPS boundary, exact app-setting contract, explicit target-share dependency, and secret-free outputs.
- `az bicep build --file infra/main.bicep` passed without template diagnostics; Azure validation and deployment remain blocked.
- Revised the rejected deployed-invocation proof in `README.md` independently of the locked-out original author. The command now captures and reports the HTTP status and body, fails unless the status is 201, keeps the function key in memory and headers only, and passed PowerShell parser validation.
- Investigated `computeMode: 'Dynamic'` for `Microsoft.Web/serverfarms@2024-04-01`. The official API schema's `AppServicePlanProperties` does not include `computeMode`; the official Windows Consumption sample includes it only with the older `2022-03-01` API. Left `infra/main.bicep` unchanged and reconfirmed a clean Bicep build.
- Began the mandatory `azure-validate` workflow and completed `LoadPlan` and `AddValidationSteps`. Azure CLI authentication, explicit subscription context, Bicep build/lint, subscription policy discovery, current-principal role discovery, and `eastus2` Windows Consumption/Storage availability checks passed. The three applicable subscription/ancestor Defender initiatives contain 11 definitions, none targeting the planned Storage/Web resource types or the checked location, tags, shared-key, or public-network fields.
- Validation is blocked at workflow step `RunValidation`: the resource-group-scope recipe requires an existing disposable resource-group name plus explicit globally unique Function App and storage account names. No values were guessed; ARM validation and what-if were not run, `.azure/validate-status.json` remains at `AddValidationSteps`, and the plan remains `Ready for Validation`.
- The authoritative changes evidence artifact is owned by Fact Checker, so validation evidence was recorded in Trinity history and the Trinity-owned deployment plan for Scribe/Fact Checker follow-up.
- Resumed `azure-validate` with the user-confirmed resource group and globally unique names. Read-only checks confirmed `rg-azfuncsmb-dev-eastus2` exists in `eastus2`, and both `func-azfuncsmb-pcsz-260805` and `stazfuncsmbpcsz260805` were globally available.
- The official Bicep recipe helper passed Azure CLI/authentication, Bicep compilation, resource-group ARM validation, and what-if against the explicit subscription and `.azure/validation.parameters.json`. What-if reported Create: 6, Modify: 0, Delete: 0.
- Restore, Release build, and Release publish passed again with 0 warnings and 0 errors. Static role verification confirmed the shared-key design uses no managed identity or role-assignment resources, consistent with the approved POC.
- Completed the official workflow through `RecordProof`, `ResolveErrors`, and `UpdateStatus`. `.azure/validate-status.json` now records `UpdateStatus`, `.azure/deployment-plan.md` is `Validated`, and no deployment, publication, key retrieval, RBAC/policy change, or resource mutation was performed.
- Paul Sczurek authorized deployment. Pre-deploy refresh passed: explicit subscription/authentication, existing `eastus2` resource group, empty starting inventory, global name availability, Owner role, Functions Core Tools 4.12.0, Release build/publish readiness, ARM validation, and what-if (6 create, 0 modify, 0 delete).
- Deployment `windows-files-poc-20260805-230358` failed when creating the Windows Consumption plan. Azure reported App Service capacity quota `Total VMs` limit 0, usage 0, required 1, minimum new limit 1.
- Preserved the partial deployment without cleanup: storage account `stazfuncsmbpcsz260805`, file service `default`, and share `poc-data` succeeded. The plan and Function App were not created, so publication, endpoint/key checks, runtime validation, and SMB proof were not attempted.
- Post-failure verification found management-group modify policies `StorageAccountDisableLocalAuth` and `StorageAccountPublicNetworkModify` changed the storage account to shared-key disabled and public-network disabled. This conflicts with the approved shared-key/public-network POC and requires coordinator-led architecture revision or an authorized policy exception; no policy or resource configuration was changed.
- Ran the official Azure Validate workflow for the West US 2 P0v4 subscription wrapper. Authentication, providers, names, P0v4 region listing, permissions, deny/lock checks, CIDR inventory, subscription ARM validation, and structured what-if passed. What-if reviewed 37 creates: the RG, deterministic `CanNotDelete` lock, and 35-resource application graph; no modifies or deletes.
- The final integrated local rerun passed 68 static, 19 P0v4 predeployment, 50 contract, and 30 xUnit checks after removing the adjacent generated subscription ARM JSON created by the recipe helper.
- Static role verification passed against the current HTTP-only runtime and section 21 contract. The Function identity has the locked host-Blob, host-Table, monitoring, and target-share roles at least-privilege scopes; no Queue-dependent trigger or extension is present, so the future-ready Queue endpoint does not require a Queue data role.
- Completed the official workflow through `RecordProof`, `ResolveErrors`, and `UpdateStatus`. `.azure/validate-status.json` records `UpdateStatus`, both the plan-level and section 21 statuses are `Validated`, no target RG/resource was created, and deployment remains unauthorized with `ReadyForDeployment=false`.
- Paul Sczurek explicitly authorized deployment on 2026-08-07. The official Azure Deploy preflight confirmed the validated plan, authentication, absent target RG, Owner permission, and no subscription-scope deny assignment or lock.
- The mandatory fail-closed gate stopped deployment: Microsoft.Web `Total Regional VMs` current usage 0, limit 0, available 0; `QuotaTelemetryPositive=false`, `QuotaTelemetryContradictory=true`, `ReadyForDeployment=false`, exit code 1. No subscription deployment, RG, resource, endpoint, role assignment, lock, SMBOAuth change, or publication was created.
- After the tri-state revision, the canonical no-argument preflight ran exactly once and passed with schema-version-3 proof, `UnsupportedAdvisory`, 37/0/0, current hashes, zero inventory, and `ReadyForDeployment=true`. Paul authorized exactly one attempt with no retry.
- Subscription deployment `windows-files-p0v4-validation` was executed once and failed terminally. The nested failure was `AnotherOperationInProgress` (`Conflict`) on `vnet-azfuncsmb-dev-westus2/snet-functions-integration`; the referenced Network operation later reported `Succeeded`, but the integration subnet is absent.
- Preserved the partial locked deployment: the RG and deterministic `CanNotDelete` lock exist; 22 top-level resources include the P0v4 plan, two private/keyless storage accounts, VNet, monitoring, four private endpoints/NICs, four private DNS zones, and four links. The target share and two other subnets exist. The Function App, app settings, publishing policies, and role assignments do not exist, so publication, endpoint verification, SMBOAuth, runtime, and SMB proof were not attempted.

📌 Team update (2026-08-05T18:55:27.332-04:00): The generic Linux Flex/managed-identity template defaults were explicitly rejected for this disposable Windows `Y1` shared-key POC; production follow-up should restore managed identity and private networking — decided by Trinity
📌 Team update (2026-08-05T18:55:27.332-04:00): The .NET 8 isolated runtime restore, Release build, and publish gates passed against the agreed infrastructure settings contract — decided by Neo

📌 Team update (2026-08-05T23:03:58.524-04:00): Deployment `windows-files-poc-20260805-230358` failed safely at Windows Consumption plan creation. Storage account `stazfuncsmbpcsz260805`, its file service, and `poc-data` share remain; plan/app creation and publication did not occur. Paul chose to preserve these resources while resolving `Total VMs` quota 0 and policies disabling shared-key authorization/public networking. No policy/RBAC change or cleanup is authorized.

## 2026-08-06

- Replaced `infra/main.bicep` with the approved Windows Dedicated Basic B1 design while preserving the existing target account, file service, and share through `existing` references.
- Added the dedicated VNet and locked baseline subnets, regional VNet integration with Route All, separate keyless host storage, four storage private endpoints, four private DNS zones/links/zone groups, Log Analytics, Entra-only Application Insights, and a Windows .NET 8 isolated Function App with Always On.
- Disabled FTP and SCM basic publishing credentials, retained approved public Function/SCM ingress, removed all content-share/connection-string/listKeys mechanisms, and selected local `WEBSITE_RUN_FROM_PACKAGE=1` for Entra-authenticated ZipDeploy.
- Added deterministic managed-identity role assignments for Storage Blob Data Owner, Storage Table Data Contributor, Monitoring Metrics Publisher, and Storage File Data Privileged Contributor at the exact target `fileshares/poc-data` data-plane scope.
- Ordered the app-settings child resource after identity-dependent RBAC, private endpoints, DNS zone groups, and publishing-policy resources.
- `az bicep build --file infra/main.bicep --stdout` passed without template diagnostics. Compiled ARM JSON parsing, required-resource checks, exact fileshares-role resource verification, and forbidden-token checks also passed.
- Did not run ARM validation, what-if, deployment, role creation, quota requests, policy changes, commits, pushes, or branch changes. The deployment plan remains implementation in progress and is not Ready for Validation.
- Investigated the missing SMB verifier design against current Microsoft guidance. Managed-identity SMB is GA and requires the target account `SMBOAuth` setting plus `Storage File Data SMB MI Admin`; the preserved target currently reports `smbOAuthSettings=null`.
- Confirmed the current Bicep `Microsoft.Storage/storageAccounts@2026-04-01` schema does not expose `smbOAuthSettings`, although Storage REST and Azure CLI expose `isSmbOAuthEnabled` / `--enable-smb-oauth`. Did not invent an unsupported property or mutate the account.
- Added optional validated `smbVerifierPrincipalId` input and deterministic conditional `Storage File Data SMB MI Admin` assignment at the exact `poc-data` data-plane share scope. Recorded manual SMBOAuth enablement, supported nondomain-joined Windows client, `AzFilesSmbMIClient`, private DNS/TCP 445, and cleanup as gates.
- Under explicit subscription-scoped authorization, verified `Microsoft.Network`, `Microsoft.Compute`, and `Microsoft.Quota` were `NotRegistered`, registered exactly those three with Azure CLI `--wait`, and verified each reached `Registered`.
- Re-ran West US 2 quota discovery. Quota API visibility now reports Total Regional VMs limit `0` with usage sentinel `-1`; Microsoft.Web fallback confirms actual `0/0`. Storage is `1/250`, VNets `0/1000`, and private endpoints `0/65536`.
- No quota increase, resource creation/deletion, policy/RBAC change, deployment, or East cleanup was performed. West US 2 remains blocked solely by Total Regional VM quota before implementation/validation can proceed.
- Implemented the locked West US 2 Bicep graph with approved names, newly created keyless/private host and target storage, target file service/share, existing private networking/identity contracts, and no East/Canada dependency.
- Added a subscription-scope wrapper that creates `rg-azfuncsmb-dev-westus2` and nests the 35-resource group deployment for future validation without creating the RG during repository preparation.
- Bicep lint/build and compiled schema/security/count checks passed: 35 baseline resources plus one conditional verifier role. After Switch's update completed, the full static runner passed 56/56.
- Implemented the locked West US 2 PremiumV4 contract by changing the Windows
  hosting plan to `P0v4`/`PremiumV4`, capacity one, without changing the
  35-resource baseline application graph or optional verifier assignment.
- Added `infra/resource-group-lock.bicep` and ordered it after the nested
  application deployment from `infra/main.subscription.bicep`. It applies the
  deterministic RG-scope `lock-azfuncsmb-protect` `CanNotDelete` lock, which
  protects the dedicated project RG through inheritance and requires explicit
  authorized removal before cleanup.
- Revalidated safe West-only wrapper parameters, secret-free outputs,
  private/keyless storage properties, SKU, counts, and lock ordering. Main,
  wrapper, and lock-module Bicep lint/build passed; IDE diagnostics for the
  three templates were clean. The current integrated runner passed 67 static,
  19 P0v4 predeployment, 50 contract, and 30 xUnit checks with zero failures.
  Switch independently reproduced all results and confirmed the live preflight
  fails closed with `ReadyForArmValidation=true`,
  `ReadyForDeployment=false`, and exit code 1 while quota evidence is
  contradictory/non-positive and ARM/deployment gates are incomplete.
  No ARM validation, what-if, deployment, Azure mutation, commit, push, or
  branch change was performed.
- Remediated Rai's Yellow partial-failure finding by reordering the
  subscription wrapper to `targetResourceGroup -> resourceGroupProtection ->
  westDeployment`. The deterministic RG `CanNotDelete` lock is now established
  before any application resource creation, while still permitting create and
  update operations; protected deletion continues to require explicit
  authorized unlock. Wrapper/main/lock-module lint, build, compiled schema,
  and IDE diagnostics passed. The complete runner passed 67 static, 19 P0v4
  predeployment, 50 contract, and 30 xUnit checks with zero failures and no
  Azure mutation.

📌 Team update (2026-08-06T09:03:40.734-04:00): Managed-identity runtime tests (29 focused), expanded validation (50 runtime/49 static/29 xUnit), and redesign documentation completed alongside the 32-resource B1 infrastructure. All local/static gates passed; Azure gates remain deferred — approved by Morpheus.

📌 Team update (2026-08-06T17:48:28.165-04:00): West US 2 runtime compatibility, documentation, and validation completed around the 35-resource graph and subscription wrapper. Batch results: 56 static, 50 contract, and 30 xUnit checks passed; Azure gates remain deferred — approved by Morpheus.

📌 Team update (2026-08-06T22:50:25.316-04:00): P0v4 documentation, runtime verification, and fail-closed validation completed around the PremiumV4 plan, wrapper parameters, and post-deployment RG lock. Integrated results: 67 static, 19 predeployment, 50 contract, and 30 xUnit passed; deployment remains fail-closed — approved by Morpheus.
