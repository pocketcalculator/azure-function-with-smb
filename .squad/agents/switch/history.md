# Project Context

- **Owner:** Paul Sczurek
- **Project:** Disposable Windows Consumption Function App that writes caller-provided text through FileREST to an SMB-capable Azure Files share and proves byte identity from an independent SMB client.
- **Stack:** .NET 8 isolated Azure Functions, C#, Azure.Storage.Files.Shares, Bicep, Windows Consumption, Azure Storage, Azure Files/SMB, PowerShell
- **Source plan:** `.copilot-tracking/plans/2026-08-05/windows-function-azure-files-poc-plan.instructions.md`
- **Created:** 2026-08-05T18:55:27.332-04:00

## Learnings

- Own negative cases, static checks, deployed validation, and the SMB/FileREST SHA-256 proof.

## 2026-08-05 Validation Preparation

No test project or script was created. The approved details intentionally use command-driven validation, and the owned implementation artifacts were not present when checked.

### Executed

| Gate | Result |
|------|--------|
| `Test-Path infra\main.bicep` | Missing; Bicep checks deferred |
| `Test-Path src\AzureFunctionWithSmb.csproj` | Missing; .NET checks deferred |
| `.NET 8 SDK` | Available: 8.0.423 |
| Azure CLI | Available: 2.82.0 |
| Bicep CLI | Available: 0.42.1 |
| Functions Core Tools v4 | Available: 4.12.0 |
| Azurite | Missing |
| Azure subscription context | Enabled: `msft-mcaps-paulsczurek` |
| Windows Consumption region listing | `eastus2` listed |

Commands run:

```powershell
Test-Path 'infra\main.bicep'
Test-Path 'src\AzureFunctionWithSmb.csproj'
dotnet --version
dotnet --list-sdks
az version
az bicep version
func --version
Get-Command azurite
az account show --query '{name:name,id:id,state:state}' -o json
az functionapp list-consumption-locations --query "[?name=='eastus2'].name" -o tsv
```

### Prepared Contract Matrix

| Case | Expected proof |
|------|----------------|
| Valid UTF-8 | 201; exact UTF-8 byte count; safe response fields; created bytes match |
| Empty content | 201; byte count 0; zero-length file; no range upload failure |
| Malformed/missing/non-string body | 400 `invalid_request`; correlation ID; no file |
| Invalid/rooted/traversal/separator/normalized name | 400 `invalid_request`; no file |
| Multibyte content over 65,536 UTF-8 bytes | 413 `content_too_large`; no file |
| Duplicate | 409 `file_exists`; original SHA-256 unchanged |
| Missing configuration | Startup fails naming only the missing setting key |
| Storage failure | 502 `storage_failure`; correlation ID; no raw backend detail |
| Correlation ID | Present on success and every controlled error; observable in safe logs |
| Leakage | No credentials, request content, caller file name in logs, or raw storage exception in responses/logs |

### Deferred Validation Sequence

1. Run `az bicep build --file infra/main.bicep`.
2. Run restore, Release build, and Release publish for `src\AzureFunctionWithSmb.csproj`.
3. Statically verify one explicit target share, Windows `Y1`, HTTPS/TLS controls, target-share dependency, required settings, no explicit content share/custom mount, and no secret outputs.
4. Install/provide Azurite, then use it only for `AzureWebJobsStorage`; Azure Files target storage must be deployed Azure Files.
5. Resolve the disposable resource group, policy/tag constraints, permissions, and globally unique names; then run deployment validation and what-if only after authorization.
6. Exercise the complete contract matrix locally and deployed with unique file names and `x-functions-key`.
7. Record deployed 201 status, UTC timestamp, resource names, correlation ID, and safe logs.
8. Download through FileREST, preflight `<account>.file.core.windows.net:445`, read the same file over independently mapped SMB, and require equal SHA-256 hashes.
9. Remove the PSDrive, cached `cmdkey` credential, downloads, and in-process key variables; verify cleanup. Resource-group deletion requires separate authorization.

Environment-dependent blockers: implementation artifacts absent, Azurite absent, resource group/candidate names unresolved, policy and permissions unverified, no storage endpoint for TCP 445 preflight, and deployment not authorized.

## 2026-08-05 Post-Implementation Validation

**Verdict: REJECT**

### Executed checks

* `az bicep build --file infra\main.bicep` - passed; Bicep 0.42.1 warned only that 0.46.1 is available.
* `dotnet restore src\AzureFunctionWithSmb.csproj` - passed.
* `dotnet build src\AzureFunctionWithSmb.csproj --configuration Release --no-restore` - passed with 0 warnings and 0 errors.
* `dotnet publish src\AzureFunctionWithSmb.csproj --configuration Release --no-build` - passed.
* Compiled `functions.metadata` confirmed function `WriteFile`, POST-only route `files`, and Function authorization.
* Compiled Bicep confirmed `Y1/Dynamic`, `kind=functionapp`, required setting names, target-share dependency, safe outputs only, no `WEBSITE_CONTENTSHARE`, and no custom storage mount.
* Missing configuration startup test failed safely and named only `TargetFilesConnection`.
* Invalid dummy connection-string startup test failed safely with only `The target Azure Files configuration is invalid.`
* UTF-8 boundary arithmetic confirmed 16,384 emoji encode to 65,536 bytes and 16,385 encode to 65,540 bytes.
* Secret-pattern scan found no embedded credential value.
* Ignore checks confirmed local settings, build/publish output, proof files, and key-named artifacts are protected.

The Bicep compiler generated `infra\main.json`; it was not ignored, so it was removed after inspection.

### High-confidence findings

1. `README.md:306-317` uses `Invoke-RestMethod` without capturing the HTTP status, then instructs the operator to confirm HTTP 201. The command proves only a successful 2xx response and cannot provide the required exact deployed-status evidence.
2. `.gitignore:24-30` omits the adjacent `infra\main.json` produced by the required `az bicep build --file infra/main.bicep` command. `git check-ignore infra\main.json` returned false, so the generated validation artifact can be accidentally tracked.

### Deferred gates

* Local valid, empty, malformed, invalid-name, oversized, duplicate, and storage-failure invocations: Azurite is absent, `src\local.settings.json` is absent, and no real Azure Files target credential may be introduced.
* Azure deployment validation/what-if: disposable resource group, policy constraints, permissions, and candidate globally unique names remain unresolved.
* Deployed invocation/log proof: deployment and publication are unauthorized.
* FileREST download, TCP 445 preflight, independent SMB read, equal SHA-256 proof, and cleanup verification: no deployed storage endpoint or authorized credential exists.

📌 Team update (2026-08-05T18:55:27.332-04:00): The previously absent implementation artifacts are now present; Bicep build and .NET restore/build/publish passed, so validation can advance once Azurite and deployment authorization/resources are available — decided by Trinity, Neo

## 2026-08-05 Reviewer-Rejection Revision

Revised only `src/WriteFile.cs` as the replacement owner. Each atomically created file now receives a private upload identifier in Azure Files metadata. If the single range upload fails, cleanup acquires a file lease, verifies the identifier under that lease, and deletes using the lease condition. A pre-existing or concurrently replaced object is not deleted because cleanup proceeds only after successful conditional creation and only while the stored identifier matches.

Cleanup, ownership-change, and lease-release failures are recorded with safe correlation ID, byte count, and outcome fields only. The external response remains 502/`storage_failure`; no storage exception details are returned or logged.

Validation:

```powershell
dotnet restore src\AzureFunctionWithSmb.csproj
dotnet build src\AzureFunctionWithSmb.csproj --configuration Release --no-restore
dotnet publish src\AzureFunctionWithSmb.csproj --configuration Release --no-build
```

All commands passed; build completed with 0 warnings and 0 errors. No directly coupled automated test project exists, and Azure Files failure injection was not possible without an authorized target share.

Residual risks: the cleanup data-plane path remains environment-dependent until an Azure Files upload failure can be injected. If both cleanup and lease release fail, the incomplete object can remain with an infinite lease; this is safely logged and still returns the agreed generic 502. Successful files retain the nonsensitive internal upload identifier as metadata.

### Request-body bounding follow-up

Added a streaming pre-deserialization bound in `src/WriteFile.cs`. The function reads the body in 8 KiB chunks into a bounded buffer and stops at 397,312 bytes, independent of `Content-Length`. The bound is six times the 65,536-byte content limit plus 4 KiB for the JSON envelope and file name, so worst-case `\uXXXX` escaping of permitted content remains accepted. Crossing the bound returns the existing 413/`content_too_large` safe error before JSON deserialization.

Deserialization now uses `System.Text.Json` web defaults from the bounded stream. Malformed JSON handling and the post-deserialization `Encoding.UTF8.GetBytes` 65,536-byte content check remain unchanged.

Focused restore, Release build, and publish passed with 0 warnings and 0 errors. A reflection-based boundary check against the compiled helper confirmed 397,312 bytes are accepted and 397,313 bytes are rejected. Full HTTP behavior remains environment-dependent because no local Functions/Azurite target is configured.

### Supported duplicate-publication follow-up

Removed the custom Azure SDK pipeline policy that injected undocumented `If-None-Match` headers into Create File. `Program.cs` now registers a standard singleton `ShareClient`.

`WriteFile.cs` now creates and uploads a uniquely named staging file in the share root, then publishes it with the supported `RenameAsync` operation and `ReplaceIfExists = false`. The destination is never overwritten, and the final name does not expose a partially uploaded file. Only 409/412 failures whose Azure Files error code is explicitly `ResourceAlreadyExists` or `FileAlreadyExists` map to 409/`file_exists`; every other create, upload, rename, or conflict failure remains the generic 502/`storage_failure`.

The existing leased, upload-ID-verified cleanup applies to failed uploads, duplicate publication, and other rename failures. This keeps cleanup from deleting an unrelated file and safely records cleanup failures without backend exception details.

Focused restore, Release build, and publish passed with 0 warnings and 0 errors. Supported rename and conflict behavior still requires deployed Azure Files validation.

Residual risks: a network failure after the service commits a rename but before the client receives the response is inherently ambiguous and can return 502 even though the final file exists. Cleanup failure can leave a uniquely named staging file, and simultaneous lease-release failure can leave it leased. These cases are safely logged and never overwrite the requested destination.

📌 Team update (2026-08-05T23:03:58.524-04:00): The partial Azure deployment preserved the storage account and `poc-data` share, but no Function plan/app exists; publish, endpoint, FileREST, SMB, and hash-proof validation remain unattempted. Resume only after quota and policy blockers are resolved — decided by Paul Sczurek.

## 2026-08-06 Dedicated B1 Redesign Initial Validation

Created independent validation artifacts:

* `tests/AzureFunctionWithSmb.ContractTests/` — dependency-free executable
  reflection tests for URI rejection, production/developer credential selection,
  backup intent, filename rules, conflict classification, and controlled
  identity/storage failures.
* `tests/Redesign.Static.Tests.ps1` — execution-time cross-contract and compiled
  ARM assertions for runtime settings, forbidden secrets/mechanisms, B1/Always
  On, system identity, private/keyless storage, VNet/subnets, private
  endpoints/DNS, exact Azure Files role scope, deterministic role assignments,
  and basic-publishing disablement.
* `scripts/Invoke-RedesignValidation.ps1` — safe Bicep lint/build, .NET
  restore/build/publish, package-root/hash, runtime tests, and static checks.
* `tests/redesign-validation-matrix.json` — deferred DNS, RBAC, routing,
  shared-key/public denial, OAuth operations, ZipDeploy/startup, HTTP, SMB hash,
  and cleanup gates.

Executed result:

* Bicep lint/build passed.
* .NET restore/build/publish passed with zero warnings and errors.
* Runtime contract tests passed: 50/50.
* Newly landed production-owner xUnit tests passed: 29/29.
* Static/compiled cross-contract assertions passed: 49/49.
* Publish root contained `host.json`; assembly SHA-256 was
  `35E8D6BC2601B3ACFB8FC60F54B2BFE15EF34828CBFBFEE327E7FA1506459143`.
* Generated validation template was removed after inspection.

Initial repository validation passes. Reviewer approval remains reserved until
production owners finish and the authorized Azure/runtime matrix is executed.
No Azure mutation was performed.

## 2026-08-06 Final Independent Redesign Validation

**Verdict: REJECT**

Fresh execution passed Bicep lint/build, .NET restore/build/publish with zero
warnings/errors, 50/50 executable contract tests, 29/29 xUnit tests, and 49/49
static/compiled cross-contract checks. The required 39-check baseline is fully
covered by the 49-check superset. Managed-identity URI validation, Azure-versus-
developer credential selection, backup intent, controlled failures, B1/Always
On, system identity, VNet/subnet separation, private endpoints/DNS, keyless
private storage, exact share-scoped RBAC, secret-free outputs/settings, docs
alignment, and package-root/hash checks passed.

One readiness defect remains: `scripts/Invoke-RedesignValidation.ps1` writes the
compiled template to `tests/.artifacts/main.json` and supports retaining it with
`-KeepCompiledTemplate`, while `.gitignore` does not ignore `tests/.artifacts/`.
Running that supported mode produced `?? tests/.artifacts/`; `git check-ignore`
returned false. The artifact was removed after inspection.

Strict reviewer lockout applies. Switch must not revise the rejected validation
artifact. Requested replacement revision owner: Tank.

Azure-dependent gates remain deferred: ARM validation/what-if, quota/policy/
permission/CIDR/target compatibility, RBAC propagation, private DNS and route,
Shared Key/public denial, Entra ZipDeploy/startup/restart/cold start, OAuth
operation and failure injection, public Function authorization, independent
identity-authenticated SMB, SHA-256 equality, and approved cleanup.

📌 Team update (2026-08-06T09:03:40.734-04:00): The approved Dedicated B1 implementation batch completed across infrastructure, managed-identity runtime, and documentation. Validation passed 50 runtime, 49 static, and 29 xUnit checks; ARM/Azure/deployed proof gates remain deferred — approved by Morpheus.

## 2026-08-06 Reviewer-Rejection Stale Template Revision

As reviewer-selected replacement owner, deleted only the generated stale
`infra/main.json`. It was the compiled historical Consumption template and is
not a production source artifact.

Added a durable gate to `tests/Redesign.Static.Tests.ps1`:

* Clean state with no deployable JSON under `infra/` passes.
* Any deployable JSON is parsed and checked for `Y1`, `Dynamic`, `listKeys`,
  legacy target/content-share settings, account-key connection strings, Storage
  Shared Key enabled, and Storage public networking enabled.
* When a current compiled template is supplied, any retained deployable JSON
  must canonically match it.

Added `scripts/Test-TargetStorageSecurity.ps1`, a read-only predeployment gate
with mandatory subscription, resource-group, and storage-account parameters.
It emits only compliance booleans for Shared Key disabled, public networking
disabled, HTTPS-only enabled, TLS 1.2-or-later, and aggregate compliance.

Executed:

* Target `stazfuncsmbpcsz260805` gate: all five booleans true.
* Bicep lint/build: passed.
* .NET restore/build/publish: passed with zero warnings/errors after rerunning
  sequentially; an initial parallel invocation encountered a transient shared
  WorkerExtensions file lock.
* Runtime contract tests: 50/50 passed.
* xUnit tests: 29/29 passed.
* Static/compiled checks including the clean-infra gate: 50/50 passed.

No Azure mutation occurred. The temporary compiled validation output was
removed, and `git status --short -- infra/main.json` was empty.

## 2026-08-06 West US 2 Created-Target Validation

Updated Switch-owned validation for section 20:

* Locked `westus2` names and current documentation agreement.
* Created host and target StorageV2 accounts plus target file service and
  `poc-data`, with private/keyless/TLS/no-anonymous/OAuth-default properties.
* Target File private endpoint and exact share-scoped RBAC bound to the created
  West target.
* Exactly 35 baseline resources plus one conditional SMB verifier role.
* No East US 2 or Canada Central resource dependency.
* Read-only Microsoft.Network, Microsoft.Compute, and Microsoft.Quota
  registration checks.
* Capacity evidence that records the prior successful West B1 create/delete but
  keeps `ReadyForDeployment=false` until ARM validation, reviewed what-if, and
  explicit deployment authorization.
* Post-deployment target-security gate locked to
  `rg-azfuncsmb-dev-westus2/stafsmbdatawus2260806`.

Executed after Trinity and Tank artifacts landed:

* Bicep lint/build passed.
* .NET restore/build/publish passed with zero warnings/errors.
* Runtime contract tests passed 50/50.
* xUnit tests passed 30/30.
* Static/compiled West contracts passed 56/56.
* Network, Compute, and Quota providers reported registered.
* Quota telemetry remained unavailable/inconclusive; prior create/delete
  evidence was recorded; ARM validation, what-if, and deployment authorization
  remained false, so `ReadyForDeployment=false`.
* No stale `infra/main.json`, temporary validation directory, or historical
  East/Canada dependency remained.

Evidence: `.copilot-tracking/validation/2026-08-06-west-us-2-redesign-validation.md`.

## 2026-08-06 Fail-Closed P0v4 Validation

Migrated Switch-owned validation from the superseded B1 assumption to the
locked West US 2 PremiumV4 `P0v4` contract.

Changes:

* Static and compiled checks now require `P0v4`/`PremiumV4` and reject
  executable B1/Basic, Y1/Dynamic, Consumption, East, and Canada paths.
* The nested graph remains exactly 35 baseline resources plus the conditional
  persistent verifier assignment.
* The subscription wrapper is checked structurally for one RG and two ordered
  deployments: the application graph and the post-deployment
  `lock-azfuncsmb-protect` `CanNotDelete` module.
* Safe parameter keys, accepted public Function/SCM ingress, private/keyless
  storage, persistent verifier cleanup, and unlock-before-delete guidance are
  enforced.
* `Test-WestPredeployment.ps1` now parses top-level and wrapped Microsoft.Web
  usage payloads, string/object/localized names, `currentValue`, `limit`, and
  negative sentinels.
* The predeployment command exits nonzero unless every deployment gate passes.
  Prior P0v4 evidence can establish ARM-validation readiness but cannot replace
  positive quota, ARM validation, reviewed what-if, or explicit authorization.

Executed:

* Main/subscription Bicep lint/build passed.
* .NET restore/build/publish passed with zero warnings/errors.
* Runtime contracts passed 50/50.
* xUnit passed 30/30.
* Static/compiled P0v4 contracts passed 67/67.
* Parser/readiness tests passed 19/19.
* Live preflight: `ReadyForArmValidation=true`,
  `ReadyForDeployment=false`, expected exit code 1.
* Artifact cleanup passed after concurrent validation completed.

### RAI Yellow lock-order remediation

Updated the structural subscription-wrapper assertion after Trinity moved
protection ahead of the application deployment. Validation now requires:

* Protection depends on `targetResourceGroup`.
* Protection does not depend on `westDeployment`.
* `westDeployment` depends on `resourceGroupProtection`.
* The nested lock remains `CanNotDelete`.

Independent rerun passed 67/67 static/compiled checks, 19/19 predeployment
parser/readiness checks, 50/50 runtime contracts, and 30/30 xUnit tests.
Bicep lint/build and .NET build/publish completed with zero warnings/errors;
temporary generated artifacts were cleaned. Live preflight remained correctly
fail-closed: `ReadyForArmValidation=true`, `ReadyForDeployment=false`, exit 1,
because quota telemetry is contradictory and ARM validation, reviewed what-if,
and deployment authorization remain incomplete.

### Unsupported-sentinel admission gate

Implemented Morpheus's approved single-use exception for only raw Microsoft.Web
`currentValue=-1`, `limit=0`. It verifies the locked P0v4/West contract,
artifact hashes, exact 37/0/0 what-if, ARM validation, prior P0v4 creation,
ordinary and separate exception authorizations, and Azure Quotas CLI
no-adjustable-quota evidence. It never marks quota positive or
`ReadyForDeployment=true`; atomic reservation prevents retry and result
recording requires post-attempt inventory. Final suite passed 68/68 static,
44/44 predeployment, 50/50 contract, and 30/30 xUnit checks. Live normalized
`0/0` remained fail-closed with exit 1 and no admission.

### PartialResumeOverlay canonical final-recheck revision

Revised the rejected overlay gate so canonical final inventory and full
what-if paths are exact repository paths whose persisted bytes are reopened,
hashed, reported, and consumed by the deployment gate. Canonical resolution
rejects traversal, alternate casing, and reparse/symlink paths. After all live
what-if, provider/SKU, Microsoft.Web, Web quota-diagnosis, and Compute quota
queries, the gate now captures a final inventory and rechecks both NSG
attachments/default rules, private/keyless/default-deny storage, lock/resource
health, protected-state stability, and active deployment/Network operations.
The final snapshot hash/timestamps are bound to schema-2 pre-attempt evidence
and the canonical preflight result.

Final local suite passed 404/404: 76 static, 139 predeployment, 109 governance,
50 runtime contract, and 30 xUnit checks. Fresh non-mutating Provider
validation and full what-if passed at 9 Create / 0 Modify / 0 Delete /
25 Ignore / 0 NoChange. The short technical result used
`UnsupportedAdvisory`; no deployment authorization or Azure mutation occurred.

📌 Team update (2026-08-06T17:48:28.165-04:00): The West US 2 implementation batch completed with the 35-resource graph, subscription wrapper, runtime compatibility, and synchronized documentation. Repository validation passed 56 static, 50 contract, and 30 xUnit checks; Azure/deployed gates remain deferred — approved by Morpheus.

📌 Team update (2026-08-06T22:50:25.316-04:00): The P0v4 infrastructure, deletion-protection lock, runtime verification, and documentation completed with 67 static, 19 predeployment/parser, 50 contract, and 30 xUnit checks passing. ARM readiness is true but deployment readiness remains false — approved by Morpheus.
