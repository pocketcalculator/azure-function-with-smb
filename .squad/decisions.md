# Squad Decisions

## Active Decisions

### 2026-08-05: Preserve the FileREST and SMB protocol boundary
**By:** Morpheus
**What:** The Windows Consumption Function App writes to Azure Files through `Azure.Storage.Files.Shares` using FileREST over HTTPS 443. Only the independent Windows validation client accesses the same share through SMB 3.x over TCP 445.
**Why:** This is the smallest supported architecture that preserves the Windows Function requirement. No implementation or documentation may claim that the Function App mounts the share or sends SMB traffic.

### 2026-08-05: Fix shared names and the HTTP contract
**By:** Morpheus
**What:** Use function name `WriteFile`, route `POST /api/files`, `AuthorizationLevel.Function`, and JSON request fields `fileName` and `content`, both required strings. `fileName` is a single share-root file name; `content` is UTF-8 text limited to 65,536 encoded bytes. The 201 body is `{ "fileName": string, "byteCount": number, "shareName": string, "correlationId": string }`, where `correlationId` is the Functions invocation ID.
**Why:** Runtime, validation, infrastructure, and documentation need one stable interface.

### 2026-08-05: Fix HTTP status and error response semantics
**By:** Morpheus
**What:** Return 400/`invalid_request` for malformed JSON, missing or non-string fields, rooted paths, traversal, separators, empty file names, or names changed by `Path.GetFileName`; 413/`content_too_large` above 65,536 UTF-8 bytes; 409/`file_exists` for duplicates; and 502/`storage_failure` for controlled Azure Files failures. Error bodies are `{ "error": { "code": string, "message": string }, "correlationId": string }`. Empty content is valid and creates a zero-length file.
**Why:** Exact, bounded responses allow independent tests and prevent raw platform errors from becoming an accidental API.

### 2026-08-05T18:55:27.332-04:00: Former conditional FileREST create design (consolidated)
**By:** Morpheus, Neo
**Status:** Superseded by the 2026-08-05T21:57:03.222-04:00 staging-and-rename decision below.
**What:** The former implementation attempted create-if-absent by adding `If-None-Match: *` to FileREST create-file requests. Nonempty files were created at the requested final name before range upload.
**Why:** This records the superseded design for history. The request-header mechanism was not supported by the Azure Files SDK/service contract and was removed after independent review.

### 2026-08-05T21:57:03.222-04:00: Publish completed staging uploads through server-side rename with replacement disabled
**By:** Scribe (reviewer-selected revision owner)
**What:** Each request creates a uniquely named staging file, uploads the complete content, and publishes it using the documented server-side `RenameAsync` operation with `ReplaceIfExists = false`. Only known destination-conflict responses with status 409 or 412 and error code `ResourceAlreadyExists` or `FileAlreadyExists` map to 409/`file_exists`; all other storage failures map to 502/`storage_failure`. Failed upload or rename cleanup acquires a lease and verifies upload-ID metadata before deleting the staging file.
**Why:** This uses supported Azure Files operations, does not expose partial content at the requested final name, disables replacement of an existing destination, and prevents cleanup from deleting an unrelated object. Microsoft documents server-side Rename File and replacement control but does not explicitly guarantee atomicity. A network failure after the service commits the rename but before the client receives the response remains ambiguous and can produce 502 even though the final file exists; deployed failure injection must verify conflict mapping, cleanup behavior, and this post-commit ambiguity.

### 2026-08-05: Fix the runtime-to-infrastructure settings contract
**By:** Morpheus
**What:** Bicep supplies `AzureWebJobsStorage`, `WEBSITE_CONTENTAZUREFILECONNECTIONSTRING`, and `TargetFilesConnection` from the generated HTTPS storage connection string; `TargetFilesShareName` from the target-share parameter; plus `FUNCTIONS_EXTENSION_VERSION=~4`, `FUNCTIONS_WORKER_RUNTIME=dotnet-isolated`, `WEBSITE_RUN_FROM_PACKAGE=1`, and `WEBSITE_USE_PLACEHOLDER_DOTNETISOLATED=1`. Runtime startup validates only `TargetFilesConnection` and `TargetFilesShareName` and registers one singleton `ShareClient`.
**Why:** Host storage and application data remain logically distinct even though this disposable POC uses one account.

### 2026-08-05: Establish non-overlapping file ownership
**By:** Morpheus
**Status:** Completed. The originally planned validation-file assignment is superseded by the evidence-path decision below.
**What:** Neo exclusively owned `src/AzureFunctionWithSmb.csproj`, `src/Program.cs`, `src/WriteFile.cs`, `src/host.json`, and `src/local.settings.json.example`. Trinity exclusively owned `infra/main.bicep`. Switch was originally assigned a separate validation artifact. Tank exclusively owned `.gitignore` and `README.md`. Cross-owner changes required coordinator reassignment rather than concurrent edits.
**Why:** The implementation batch ran in parallel without merge conflicts or ambiguous accountability.

### 2026-08-05T21:57:03.222-04:00: Use the changes record as authoritative validation evidence
**By:** Scribe (reviewer-selected revision owner)
**What:** The authoritative executed-versus-deferred evidence artifact is `.copilot-tracking/changes/2026-08-05/windows-function-azure-files-poc-changes.md`. No separate `.copilot-tracking/validation/...` artifact is required for this batch.
**Why:** The approved plan's `applyTo` path identifies the changes record, which already contains the static command results, reviewer state, and deferred environment gates.

### 2026-08-05: Constrain credentials, outputs, logging, and errors
**By:** Morpheus
**What:** No tracked secret, secret deployment output, query-string function key, transcript during credential handling, CLI debug output, raw request content, connection string, account key, function key, or raw storage exception is permitted. Keys remain only in in-process PowerShell variables; deployed calls use `x-functions-key`. Logs contain correlation ID, byte count, outcome/status, and safe operation metadata, but not content or caller-provided file names. Startup errors name missing setting keys but never values.
**Why:** Shared key and public networking are explicit disposable-POC concessions, not permission to expose credentials or caller data.

### 2026-08-05: Gate validation on tools and environment
**By:** Morpheus
**What:** Static gates are `az bicep build --file infra/main.bicep`, `dotnet restore src/AzureFunctionWithSmb.csproj`, `dotnet build src/AzureFunctionWithSmb.csproj --configuration Release --no-restore`, and `dotnet publish src/AzureFunctionWithSmb.csproj --configuration Release --no-build`. Azure work additionally requires authenticated subscription context, an existing resource group, permitted Windows Consumption/public Storage/shared-key/listKeys policies, regional availability, globally unique names, Core Tools v4, Azurite for host storage, and required key permissions. SMB proof requires a trusted Windows client with successful TCP 445 connectivity.
**Why:** Missing dependencies or policy/network failures are environment blockers, not implementation defects.

### 2026-08-05: Define proof evidence and cleanup
**By:** Morpheus
**What:** Validation covers valid, empty, malformed, missing-field, traversal/rooted/separator, oversized, duplicate, missing-configuration, and storage-failure cases; then deployed 201 invocation, FileREST download, SMB read, and equal SHA-256 hashes. Evidence records resource names, UTC timestamps, correlation ID, statuses, and hashes only. Cleanup removes the PSDrive, `cmdkey` credential, downloaded artifacts, in-process key variables, and disposable resource group.
**Why:** The proof must demonstrate byte identity across protocol clients while leaving neither credentials nor disposable resources behind.

### 2026-08-05: Reconcile generic Functions templates with the approved Windows POC
**By:** Trinity
**What:** The generic Azure Functions composition guidance defaults to Linux Flex Consumption and managed identity. This POC instead retains the already approved Windows Consumption `Y1` plan and shared-key FileREST settings because Windows is mandatory and the public/shared-key design is an explicit disposable-POC concession. The Bicep graph preserves secure transport, bounded outputs, and no custom SMB mount.
**Why:** Silently adopting the generic template defaults would violate the approved operating-system, hosting, authentication, and protocol requirements. Production follow-up should return to managed identity and private networking.

## Governance

- All meaningful changes require team consensus
- Document architectural decisions here
- Keep history focused on work, decisions focused on direction

## Deployment Decisions

### 2026-08-05T23:03:58.524-04:00: Preserve partial deployment while resolving quota and policy
**By:** Paul Sczurek
**What:** Preserve storage account `stazfuncsmbpcsz260805`, its file service, and the `poc-data` share in `rg-azfuncsmb-dev-eastus2` while resolving App Service quota and Azure Policy blockers. Do not clean up the partial deployment yet.
**Why:** Deployment `windows-files-poc-20260805-230358` failed safely before the Windows Consumption plan and Function App were created. App Service `Total VMs` quota is 0 (minimum required 1), while policy disables shared-key authorization and public networking required by the approved baseline. No policy/RBAC changes or cleanup are authorized by this decision.

## Dedicated B1 Redesign Decisions

### 2026-08-06: Approve Dedicated B1 redesign and lock implementation contracts
**By:** Morpheus
**What:** Paul Sczurek approved the Windows Dedicated B1 redesign with public Function and SCM ingress. The design uses a system-assigned Function identity, identity-based `AzureWebJobsStorage`, share-scoped Storage File Data Privileged Contributor for existing `stazfuncsmbpcsz260805/default/poc-data`, private Blob/Queue/Table/File endpoints and DNS, `WEBSITE_RUN_FROM_PACKAGE=1`, and Entra-authenticated ZipDeploy with basic publishing credentials disabled. Trinity owns `infra/main.bicep`; Neo owns `src/**`; Tank owns `README.md`, `docs/architecture-redesign.md`, and documentation tracking; Switch owns tests and new validation evidence. This supersedes the prior Windows Consumption, shared-key, and public-storage baseline while preserving its historical record.
**Why:** The prior design failed on App Service quota and conflicted with policies disabling Storage Shared Key and public networking. Dedicated B1 preserves Windows, .NET 8 isolated Functions, FileREST writes, independent SMB proof, private-only storage, and keyless authentication. Section 17 of `.azure/deployment-plan.md` is the exact cross-owner contract. Azure mutation, deployment, quota requests, policy changes, role assignments, destructive actions, commits, pushes, and branch changes remain separately gated.

### 2026-08-06: Order Dedicated B1 infrastructure around identity and private dependencies
**By:** Trinity
**What:** Create the Windows Dedicated B1 Function shell with system identity, Always On, regional VNet integration, Route All, HTTPS/TLS controls, and public Function/SCM ingress; apply app settings only after direct identity role assignments, storage private endpoints, private DNS zone groups, and disabled basic-publishing policies exist. Use local `WEBSITE_RUN_FROM_PACKAGE=1` with Entra-authenticated ZipDeploy. Treat the preserved target account, file service, and share as `existing`, and assign the Azure Files role at the documented `fileServices/default/fileshares/poc-data` scope.
**Why:** This ordering exposes the principal ID for deterministic RBAC and prevents final settings from preceding identity/private-network dependencies. Local ZipDeploy avoids package-storage secrets and unnecessary remote package infrastructure. Bicep and compiled-template static checks passed; ARM validation, what-if, deployment, and Azure mutation remain deferred.

### 2026-08-06: Use deterministic managed identity for Azure-hosted FileREST
**By:** Neo
**What:** Treat local development as `AZURE_FUNCTIONS_ENVIRONMENT=Development` only when `WEBSITE_SITE_NAME` is absent. Every Azure-hosted process and every non-Development environment uses system-assigned `ManagedIdentityCredential` without production fallback to developer, environment, workload, or interactive credentials. Local Development uses an explicit secret-free Visual Studio/Azure CLI/Azure PowerShell/Azure Developer CLI chain. The singleton Azure Files client uses the validated service share URI, `ShareTokenIntent.Backup`, and REST service version `2025-05-05`.
**Why:** Credential selection is deterministic and keyless in Azure while preserving an explicit developer-only local path. The runtime retains staging upload, replacement-disabled server-side rename, cleanup, and controlled failure semantics.

## Resolved Reviewer Gates

### 2026-08-06: Supersede generated-artifact hygiene rejection after independent revision
**By:** Scribe (reviewer-selected revision owner)
**Status:** Resolved revision; independent validator re-review pending.
**What:** Preserve Switch's rejection as audit history, but remove it from the active inbox. Tank's locked-out-author replacement revision removed the `-KeepCompiledTemplate` mode, uses GUID-scoped compiled output with unconditional cleanup, removed stale `infra/main.json`, and added a durable stale-template gate.
**Why:** The original rejection was valid when issued but no longer describes the current workspace. It must not remain an active decision after the selected revision owner resolved the cited artifact-hygiene defects. This resolution does not claim final validator approval or Ready for Validation.

## West US 2 Implementation Decisions

### 2026-08-06: Confirm West US 2 and authorize redesign implementation
**By:** Morpheus
**What:** Target `westus2` and `rg-azfuncsmb-dev-westus2`. Lock Function `func-azfuncsmb-pcsz-wus2-260806`, host storage `stafsmbhostwus2260806`, and target storage `stafsmbdatawus2260806`. Create a West-local keyless/private target account, file service, and `poc-data`; do not reference the former East target. The baseline is 35 created resources plus an optional conditional verifier role. Preserve Windows Dedicated B1, managed identity, private storage endpoints/DNS, public function-key HTTPS, public Entra SCM, run-from-package, and the manual SMBOAuth/client gate. Trinity owns infrastructure, Tank documentation, Switch tests/scripts/evidence, and Neo runtime cross-contract verification.
**Why:** A real West US 2 B1 app/plan create-delete succeeded, providing stronger admission evidence than contradictory quota telemetry. The temporary app/plan are gone and the East-named test resource group is empty. Repository implementation precedes Ready for Validation, ARM validation/what-if, and separate deployment authorization. Historical East inventory must be reconciled subscription-wide before claiming complete absence; Defender-managed or unrelated resources must not be deleted.

### 2026-08-06: Implement West-local 35-resource infrastructure graph
**By:** Trinity
**What:** `infra/main.bicep` creates the locked West US 2 Windows B1 graph with separate keyless/private host and target storage, target file service and `poc-data`, exact private networking/DNS, and share-scoped roles. The subscription-scope wrapper creates the locked West resource group and nests the resource-group deployment for future validation without creating Azure resources during repository preparation.
**Why:** The approved West contract requires an independent 35-resource baseline without East/Canada dependencies. Keeping the resource-group graph separate from the subscription wrapper preserves exact resource counts and supports subscription-scope validation/what-if. Both Bicep files lint/build, compiled security/count checks, and the 56-check static runner passed; Azure validation and deployment remain separately gated.

## West US 2 P0v4 Decisions

### 2026-08-06: Replace West B1 with PremiumV4 P0v4
**By:** Morpheus
**What:** Use Windows Dedicated PremiumV4 `P0v4` in `westus2`; the deleted test deployment proved P0v4 rather than B1. Preserve the locked West resource group/names, system identity, private/keyless storage, VNet/private endpoints/DNS, exact RBAC, public function-key Function ingress, public Entra SCM, and disabled basic publishing credentials. Public Function/SCM exposure is an accepted POC trade-off and is not network-restricted. Add fail-closed predeployment validation, safe West wrapper parameters, and a supported post-deployment resource-group `CanNotDelete` lock. The parameterized SMB MI Admin assignment is persistent and must be explicitly removed after proof.
**Why:** P0v4 has direct practical West deployment evidence while B1 does not. Fail-closed gates, accurate evidence, deletion protection, and explicit privilege cleanup are required before ARM validation or deployment. Trinity owns SKU/protection/wrapper/parameters; Switch validation/tests/evidence; Tank docs/status/lifecycle; Neo runtime cross-contract verification; Fact Checker and Rai final re-review. Azure mutation and cleanup remain separately authorized.

### 2026-08-06: Apply deterministic resource-group deletion protection after deployment
**By:** Trinity
**What:** Fix the Windows App Service plan at `P0v4`/`PremiumV4`, capacity one, without changing the 35-resource application baseline or conditional verifier assignment. After the complete nested application deployment, apply one deterministic resource-group-scope `CanNotDelete` lock named `lock-azfuncsmb-protect` through a resource-group-scoped Bicep module.
**Why:** The inherited lock protects the dedicated project resource group's target storage and critical networking without blocking initial creation or normal updates. Authorized cleanup must remove this exact lock and verify absence before any separately authorized protected deletion; no resource-specific lock is needed because the West resource group is dedicated to project resources.

## Recovery Design Review Decisions (2026-08-07)

### 2026-08-07: Keep predeployment security proportional to the disposable POC
**By:** Apoc
**What:** Use a no-argument technical gate with canonical current-artifact hashes, exact subscription/RG/names/SKU/capacity, official 37-create/0-modify/0-delete evidence, strict quota parsing, and safe package checks. Human authorization stays with the orchestrator.
**Why:** Paul confirmed this is a disposable, data-free, single-operator functional experiment. Local evidence is tamperable by a workspace writer, and that risk is accepted; production signing, approval, nonce, replay, and trust infrastructure would obstruct the experiment without protecting data.

### 2026-08-07: Governance-safe partial-resume admission
**By:** Morpheus
**What:** Resume only through the resource-group-scoped `infra/partial-resume.bicep` overlay. Existing core and governance resources are reference-only; the allowed deployable delta is nine Creates, zero Modify, and zero Delete. Human authorization remains orchestrator-owned. Existing verifier NSG is unattached per baseline contract; governance NSG attachment violates the contract baseline and must be remedied. Microsoft.Web `Total Regional VMs` remains quota-blocked and requires remediation before deployment.
**Why:** The prior parent-VNet template would remove a governance NSG attachment. Standalone subnet child PUT plus exact full-payload what-if proves no parent VNet, existing subnet, or governance NSG operation. Fresh evidence, governance disposition, quota remediation, and new explicit authorization are required before proceeding.

### 2026-08-07: Use strict tri-state quota admission with time-bounded proof
**By:** Dozer
**What:** The no-argument technical preflight emits `PositiveKnown`, `UnsupportedAdvisory`, or `Blocked`. Only exact raw `0/0` and `-1/0` can use the advisory path, which also requires a no-adjustable Microsoft.Web diagnosis, at least one available Compute regional vCPU, West US 2 P0v4 availability, exact target bindings, and schema-version-2 canonical proof with an exact 60-minute validity window and 37/0/0 what-if.
**Why:** Microsoft.Web sentinel telemetry is unsupported rather than known exhaustion, but it must never bypass independent platform, target, freshness, hash, or create-only safeguards. Human authorization and one-attempt/no-retry enforcement remain orchestrator responsibilities.

### 2026-08-07: Pin exact partial-resume admission and reject live drift
**By:** Morpheus
**What:** Support only pristine 37/0/0/0/0 and the diagnosed partial-resume 9/10/0/5/18 modes. Partial resume requires the pinned 83-tuple allowlist hash `59068DA3D7C0A0F1BC06FABB6B5E2F4B54266EA6FC249733EE980161474C8749`, exact inventory, full-payload what-if, canonical artifact hashes, and pending independent review. The current 9/11/0/7/17 live result is rejected because two unexpected NSGs exist and one is attached to the private-endpoint subnet.
**Why:** Counts alone cannot safely authorize a partial deployment. Exact resource, property, before/after, RBAC, security, lock, inventory, and freshness binding prevents a retry from accepting provider or live-state drift.

### 2026-08-07T13-07-31: Treat deployment as disposable data-free POC
**By:** paul-sczurek
**What:** Treat deployment as disposable data-free POC. Prioritize functional proof of managed-identity Function-to-Azure-Files FileREST with independent SMB verification. Do not build production-grade signing, authorization, or evidence infrastructure. Retain essential safety boundaries: no secrets/shared keys, no unrelated/destructive changes, explicit deployment scope, create-only validated plan, and cleanup controls.
**Why:** User clarified: "This is just a proof of concept to determine whether a function can leverage SMB storage. There will be no data to compromise. This is not a full blown production environment so security is secondary." The disposable/data-free designation applies to resource lifecycle, credential scope, and infrastructure safety tier — not to code quality, configuration precision, or deployment boundaries.

