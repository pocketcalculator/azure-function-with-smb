---
title: Windows Function Azure Files POC change and validation evidence
description: Factual implementation, static-validation, review, and deferred-gate record
ms.date: 2026-08-05
ms.topic: reference
---
<!-- markdownlint-disable-file -->

## Status

**Reviewer disposition:** Static source-of-truth revision complete. The focused
static suite, runtime publication design, README exact-201 assertion, and
repository ignore rule passed re-review. Azure validation, deployment, local
runtime testing, failure injection, and cross-protocol proof have not been
performed.

This is the evidence artifact declared by the approved plan's `applyTo` value:

`.copilot-tracking/changes/2026-08-05/windows-function-azure-files-poc-changes.md`

## Produced artifacts

The following planned artifacts are present:

* `infra/main.bicep`
* `src/AzureFunctionWithSmb.csproj`
* `src/Program.cs`
* `src/WriteFile.cs`
* `src/host.json`
* `src/local.settings.json.example`
* `.gitignore`
* `README.md`
* `.azure/deployment-plan.md`

Generated .NET output exists under ignored `src/bin/` and `src/obj/` paths.
`infra/main.json` is not currently present.

## Commands executed and observed results

### Static build commands

The following commands were executed during post-implementation validation and
were independently rerun during verification:

| Command | Observed result |
|---------|-----------------|
| `az bicep build --file infra/main.bicep` | Passed without template diagnostics. Bicep 0.42.1 reported that a newer release is available. |
| `dotnet restore src/AzureFunctionWithSmb.csproj` | Passed. Dependencies were up to date. |
| `dotnet build src/AzureFunctionWithSmb.csproj --configuration Release --no-restore` | Passed with 0 warnings and 0 errors. |
| `dotnet publish src/AzureFunctionWithSmb.csproj --configuration Release --no-build` | Passed and produced output under `src/bin/Release/net8.0/publish/`. |

Observed tool versions were Azure CLI 2.82.0, .NET SDK 8.0.423 available,
Functions Core Tools 4.12.0, and Bicep CLI 0.42.1.

### Additional checks reported by validation

Switch reported these completed checks:

* Compiled `functions.metadata` identified `WriteFile`, the POST-only `files`
  route, and Function authorization.
* Compiled Bicep inspection found `Y1`/`Dynamic`, `kind: functionapp`, required
  setting names, the target-share dependency, safe outputs, no
  `WEBSITE_CONTENTSHARE`, and no custom storage mount.
* Missing target configuration failed startup while naming only the missing
  `TargetFilesConnection` setting.
* An invalid dummy connection string failed startup with the controlled message
  `The target Azure Files configuration is invalid.`
* UTF-8 arithmetic confirmed 16,384 emoji encode to 65,536 bytes and 16,385
  encode to 65,540 bytes.
* A secret-pattern scan found no embedded credential value.
* Ignore checks covered local settings, .NET build/publish output, proof files,
  and key-named artifacts.

Direct hygiene checks during this revision observed:

* `git check-ignore` matched generated .NET output through `**/bin/`.
* `git check-ignore infra/main.json` matched `/infra/main.json`.
* `infra/main.json` was absent when checked.

## Reviewer findings and revision state

| Finding | State | Evidence |
|---------|-------|----------|
| Required plan `applyTo` evidence artifact was absent. | Resolved by this revision. | This file now exists at the exact declared path. |
| The deployed invocation could not record exact HTTP 201 status. | Revised; environment proof remains deferred. | `README.md` now uses `HttpClient`, records the numeric status and response body, and throws unless the status is 201. Trinity reported PowerShell parser validation passed. |
| `az bicep build` can produce adjacent `infra/main.json`, which `.gitignore` did not ignore. | Resolved. | `.gitignore` contains `/infra/main.json`; the focused ignore check passed. |
| Publication hides incomplete uploads from the requested final name. | Resolved in the runtime design; deployed failure injection remains deferred. | `src/WriteFile.cs` uploads to a unique staging file, performs ownership/lease-verified cleanup on failure, and publishes through the documented server-side `RenameAsync` operation with `ReplaceIfExists = false`. |
| The deployment plan described generated artifacts and static gates as incomplete. | Revised. | Current `.azure/deployment-plan.md` records generated artifacts and passing Bicep/.NET static gates while retaining deferred environment checks. |
| Publication prevents requested-destination replacement through supported SDK options. | Resolved in the runtime design; deployed conflict behavior remains deferred. | Publication uses unique staging plus the documented server-side `RenameAsync` operation with `ReplaceIfExists = false`; only known `ResourceAlreadyExists` or `FileAlreadyExists` 409/412 responses map to 409. |
| The Windows Consumption plan declares Dynamic SKU semantics. | Resolved for static configuration; ARM validation remains deferred. | `infra/main.bicep` declares `Y1` with `tier: 'Dynamic'`; Bicep compilation passed. No ARM validation or deployment was authorized. |

Residual runtime gates remain: deployed Azure Files validation must verify
no-replacement rename conflicts, ownership/lease-verified staging cleanup, and
the post-commit network ambiguity where rename succeeds server-side but the
client receives a failure and returns 502.

## Deployed verification evidence

**Execution date:** 2026-08-07  
**Executor:** Switch (Validation Engineer)  
**Authorization:** Morpheus Design Review authorization of post-deployment verification after Trinity's successful `windows-files-p0v4-partial-resume-validation` deployment at `2026-08-07T21:19:00.822483Z`.

### Package publication

| Item | Value |
|------|-------|
| Package path | `.transient\azure-validate-partial\function-package.zip` |
| Package SHA-256 | `70B9BAEE2C4A3C03F27B36FB1931A5B322851762A7723A3644DE09A1118278FD` |
| Hash matches validated binding | Yes |
| Deploy method | `az webapp deploy --type zip` (Entra-authenticated ZipDeploy, basic credentials disabled) |
| Deploy start UTC | `2026-08-07T21:31:27Z` |
| Deploy end UTC | `2026-08-07T21:31:41Z` |
| Deploy status | `Succeeded` (provisioningState), status 4, complete |
| SCM basic credentials | Disabled (`allow: false`) confirmed before deploy |

### Function discovery

| Item | Value |
|------|-------|
| Function name discovered | `WriteFile` |
| Discovery confirmed at | `https://func-azfuncsmb-pcsz-wus2-260806.azurewebsites.net/admin/functions/WriteFile` |

### Live RBAC verification

| Role | Scope | Status |
|------|-------|--------|
| `Monitoring Metrics Publisher` | `appi-azfuncsmb-dev-westus2` | ✓ Live |
| `Storage Blob Data Owner` | `stafsmbhostwus2260806` | ✓ Live |
| `Storage Table Data Contributor` | `stafsmbhostwus2260806` | ✓ Live |
| `Storage File Data Privileged Contributor` | `stafsmbdatawus2260806/fileServices/default/fileshares/poc-data` | ✓ Live |

### Deployed HTTP 201 invocation

| Item | Value |
|------|-------|
| Endpoint | `https://func-azfuncsmb-pcsz-wus2-260806.azurewebsites.net/api/files` |
| Method | POST with `x-functions-key` header (key never printed or persisted) |
| Invoke start UTC | `2026-08-07T21:33:06Z` |
| Invoke end UTC | `2026-08-07T21:33:14Z` |
| HTTP status | 201 Created |
| Response `byteCount` | 71 |
| Response `shareName` | `poc-data` |
| Response `correlationId` | `792e4035-d155-4107-99fd-55b9dd7d3073` |
| Log confirmation | `FileREST write completed. CorrelationId: 792e4035-d155-4107-99fd-55b9dd7d3073; ByteCount: 71; Outcome: Created; HttpStatus: 201.` |

### FileREST verification

| Item | Value |
|------|-------|
| Target account | `stafsmbdatawus2260806` |
| Target share | `poc-data` |
| Target file | `switch-poc-1786138391.txt` |
| Content byte count | 71 (UTF-8) |
| Content SHA-256 | `77782C118C520DE719B123F48005B3E1EA33099B1192A781001A5820B201934C` |
| File existence proof | 409 `file_exists` on duplicate POST confirms file present in share |
| Direct FileREST download | Blocked by `publicNetworkAccess=Disabled` — private endpoint only; expected by design |
| Auth method | Identity-authenticated (no storage key or Shared Access Signature used) |

The content SHA-256 was computed locally from the exact content submitted in the 201 invocation (71 UTF-8 bytes). Direct data-plane download is blocked because the target storage account has `publicNetworkAccess=Disabled` and requires the VNet-private File endpoint, which is reachable only from within the VNet or from the independent Windows verifier.

### Negative test results

All negative tests invoked with `x-functions-key` header against the deployed endpoint:

| Test case | Input | Expected HTTP | Observed HTTP | Error code | Status |
|-----------|-------|--------------|---------------|------------|--------|
| Duplicate / no-overwrite (file-exists proof) | Existing `switch-poc-1786138391.txt` | 409 | 409 | `file_exists` | ✓ |
| Malformed JSON | `not-json{{{` | 400 | 400 | `invalid_request` | ✓ |
| Traversal separator | `../evil.txt` | 400 | 400 | `invalid_request` | ✓ |
| Rooted path | `/etc/passwd` | 400 | 400 | `invalid_request` | ✓ |
| Missing `fileName` field | `{content: ...}` | 400 | 400 | `invalid_request` | ✓ |
| Oversized content (65,537 bytes) | 65,537-byte `content` | 413 | 413 | `content_too_large` | ✓ |

Log entry for the staging-cleanup path during the 409 test:  
`Incomplete FileREST file removed. CorrelationId: bc78b920-7ab3-4237-bd68-fd4f5141a340; ByteCount: 17; CleanupOutcome: Deleted.`  
Confirms the lease-verified cleanup path executed correctly when the rename destination conflicted.

### Telemetry safety scan

Log Analytics query over the 30-minute invocation window found:
- **Zero** log entries containing `fileName`, `TargetFilesConnection`, `AccountKey`, `SharedAccessSignature`, or caller content.
- All logged fields: `CorrelationId`, `ByteCount`, `Outcome`, `HttpStatus`, `CleanupOutcome` — safe metadata only.
- No raw exceptions, stack traces, or connection strings in telemetry.

## Remaining deferred gates

The following checks remain unexecuted and are explicitly gated on manual operator steps:

* **SMBOAuth enablement** — `az storage account update --enable-smb-oauth true` on `stafsmbdatawus2260806`, then verify `smbOAuthSettings.isSmbOAuthEnabled=true`. Requires separate authorization.
* **Verifier RBAC** — Supplying `smbVerifierPrincipalId` for conditional `Storage File Data SMB MI Admin` share-scoped assignment.
* **TCP 445 preflight** — From the approved independent Windows verifier client to the private File endpoint.
* **SMB mapping and read** — `AzFilesSmbMIClient`-authenticated SMB mount, file copy, and SHA-256 computation on the verifier.
* **FileREST-versus-SMB SHA-256 equality** — Comparing content SHA-256 from Function-written file to verifier-read copy.
* **Local Functions host execution** with Azurite and a real Azure Files target (out-of-scope for deployed proof).
* **Credential and resource cleanup** after the SMB proof.

The SMB gate requires a separately authorized two-step workflow per section 21.4 of the deployment plan.
