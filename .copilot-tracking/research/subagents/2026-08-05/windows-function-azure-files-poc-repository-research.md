---
title: Windows Function App and Azure Files POC Repository Research
description: Repository-specific implementation research for planning a Windows Azure Function that writes to an SMB-capable Azure Files share
ms.date: 2026-08-05
ms.topic: concept
keywords:
  - Azure Functions
  - Azure Files
  - SMB
  - Bicep
  - proof of concept
---

## Research questions

* Determine the exact implementation scope requested by the primary research.
* Establish the current repository architecture and applicable conventions.
* Identify the files to create or modify, required dependencies, and validation commands.
* Resolve the Windows Azure Functions and Azure Files SMB support boundary for a proof of concept.
* Record viable alternatives, remaining decisions, and environment-specific gaps for the planner.

## Status

Complete. The repository and existing research provide enough evidence to create an implementation plan. Azure subscription, region, policy, and SMB client network checks remain deployment-time inputs rather than repository research gaps.

## Repository evidence

The workspace contains no application, infrastructure, test, README, or repository-local instruction files. The only non-Git files are research artifacts under `.copilot-tracking/research/`:

* `.copilot-tracking/research/2026-08-05/windows-function-azure-files-poc-research.md`
* `.copilot-tracking/research/subagents/2026-08-05/windows-function-azure-files-foundations-research.md`
* `.copilot-tracking/research/subagents/2026-08-05/windows-function-azure-files-alternatives-research.md`

No `.github/copilot-instructions.md`, `AGENTS.md`, source-specific instructions, dependency manifests, or build configuration are present. There are no existing implementation patterns to preserve and no files to migrate. The implementation can establish a compact greenfield layout.

Applicable authoring guidance comes from the external HVE Core Markdown and writing-style instructions. Those rules apply to future Markdown files: use YAML frontmatter, omit an H1 when frontmatter contains `title`, use ASCII punctuation, label fenced code blocks, use `*` list markers, and avoid em dashes and bold-prefix list items.

## Exact implementation scope

The requested deliverable is a disposable proof of concept with these components:

1. Provision a Windows Consumption Function App, its Consumption plan, one Standard LRS StorageV2 account, and one explicit Azure Files data share with Bicep.
2. Allow the Functions platform to generate its own content share. Do not create or name that share in Bicep while the storage public endpoint remains enabled.
3. Build a .NET 8 isolated-worker HTTP function at `POST /api/files` with function-level authorization.
4. Accept caller-provided `fileName` and `content`, validate and bound the request, and write UTF-8 bytes to the target share root.
5. Access the target share with `Azure.Storage.Files.Shares` and a shared-key connection string. This uses Azure Files FileREST over HTTPS 443.
6. Prove that the same file can be downloaded through FileREST tooling and read by a separate Windows SMB client over SMB 3.x on TCP 445.
7. Document infrastructure validation, local execution, deployed invocation, negative tests, SMB interoperability, credential cleanup, and resource cleanup.

The baseline excludes production private networking, directory-backed SMB authentication, managed-identity FileREST, custom Function App storage mounts, direct UNC access from function code, and automated deployment pipelines. These can appear as follow-up alternatives but should not be implemented in the POC.

The implementation must not claim that the Function App uses SMB. The Function writes to an SMB-capable Azure Files share through FileREST. Only the independent Windows client uses SMB.

## Current and target architecture

The current repository has no runtime architecture. The target data flow is:

```text
HTTP client
  -> Windows Consumption Function App
  -> Azure Files FileREST endpoint over HTTPS 443
  -> Azure Files target share
  -> Windows SMB client over TCP 445
```

The same storage account serves two distinct purposes:

* Functions host storage and a platform-generated content share required by Windows Consumption.
* The explicit `poc-data` application share used by the HTTP function and SMB interoperability test.

This one-account design and its account-level shared key are deliberate POC concessions. The Function App settings should keep host and target configuration logically separate even when their connection-string values are identical.

## Files to create

The primary research recommends this minimal layout:

```text
.gitignore
README.md
infra/
  main.bicep
src/
  AzureFunctionWithSmb.csproj
  Program.cs
  WriteFile.cs
  host.json
  local.settings.json.example
```

No existing implementation files need modification.

### Infrastructure file

`infra/main.bicep` should contain:

* Parameters for `functionAppName`, `storageAccountName`, `location`, and `targetShareName` with useful descriptions and naming constraints.
* `Microsoft.Storage/storageAccounts@2023-05-01` using `StorageV2`, `Standard_LRS`, TLS 1.2, HTTPS-only traffic, disabled blob public access, enabled shared-key access, and enabled public network access.
* `Microsoft.Storage/storageAccounts/fileServices@2023-05-01` named `default` with SMB 3.0 and 3.1.1 settings.
* `Microsoft.Storage/storageAccounts/fileServices/shares@2023-05-01` for the target share, with `enabledProtocols: 'SMB'`, `TransactionOptimized`, and a 100 GiB quota.
* `Microsoft.Web/serverfarms@2024-04-01` using the Windows Consumption `Y1` and `Dynamic` shape without `reserved: true`.
* `Microsoft.Web/sites@2024-04-01` using `kind: 'functionapp'` and placing `httpsOnly: true` inside the resource `properties` object.
* Function settings for `AzureWebJobsStorage`, `WEBSITE_CONTENTAZUREFILECONNECTIONSTRING`, `TargetFilesConnection`, `TargetFilesShareName`, Functions runtime 4, isolated worker, package deployment, and the isolated-worker placeholder optimization.
* Disabled FTPS and a minimum site TLS version of 1.2.
* A generated storage connection string using `listKeys()` without outputting the secret.
* Outputs limited to the Function App name and hostname, storage account name, and target share name.

Do not add `WEBSITE_CONTENTSHARE`, an explicit Functions content-share resource, or `siteConfig.azureStorageAccounts`. The first two add avoidable risk for a public-storage deployment. The last property is schema-valid but does not represent a supported Windows Function App mount.

Application Insights is useful but optional. Excluding it keeps the baseline resource graph and cost smaller. The README can use log streaming for immediate POC evidence. Add workspace-based Application Insights only if durable correlation-ID evidence is part of the accepted success criteria.

### Function project

`src/AzureFunctionWithSmb.csproj` should target `net8.0`, use the isolated worker model, and declare Azure Functions v4. It needs package references for:

* `Microsoft.Azure.Functions.Worker`
* `Microsoft.Azure.Functions.Worker.Sdk`
* `Microsoft.Azure.Functions.Worker.Extensions.Http`
* `Azure.Storage.Files.Shares`

Use package versions emitted by the current .NET 8 isolated Azure Functions template, then add a current stable `Azure.Storage.Files.Shares` version. The supporting research identifies `Azure.Storage.Files.Shares` 12.27.1 as current on 2026-08-05. Do not add `Azure.Identity` to the shared-key baseline.

`src/Program.cs` should read `TargetFilesConnection` and `TargetFilesShareName`, fail startup with a clear nonsensitive error when either setting is absent, and register one reusable `ShareClient`. Azure SDK clients are thread-safe, so per-invocation client construction is unnecessary.

`src/WriteFile.cs` should implement a function named `WriteFile` at route `files`:

* Deserialize a JSON object with string properties `fileName` and `content`.
* Reject malformed JSON, missing values, path separators, traversal, rooted paths, and names that differ from `Path.GetFileName(fileName)`.
* Enforce a small UTF-8 payload bound. A 64 KiB content limit is a reasonable POC default unless the user specifies another value.
* Create the Azure file at the final byte length and upload its range. If empty content is allowed, create a zero-length file and skip `UploadRangeAsync`.
* Write only to the target share root and do not create caller-selected directories.
* Return 201 with file name, UTF-8 byte count, target share name, and correlation ID.
* Return controlled 400 responses for invalid input and a generic 500 or 502 response with a correlation ID for storage failures.
* Log nonsensitive metadata only. Never log or return the connection string, account key, function key, or full storage exception details.

`src/host.json` should use the standard isolated-worker Functions v4 shape. `src/local.settings.json.example` should contain placeholders, not secrets. Local execution should use Azurite for `AzureWebJobsStorage` and a deployed Azure Files connection string for `TargetFilesConnection`, because Azurite does not emulate Azure Files.

### Repository documentation and ignores

`.gitignore` should exclude `local.settings.json`, .NET build output, local publish output, Azurite data, editor files where appropriate, and transient test downloads. It should not exclude `local.settings.json.example`.

`README.md` should explain the protocol boundary first, then document prerequisites, deployment, publishing, local execution, HTTP contract, negative tests, FileREST verification, SMB verification, cleanup, and the POC security limitations. It should state that Windows Consumption is selected because Windows is a requirement, despite being a legacy hosting option.

## Dependencies and prerequisites

Implementation dependencies:

* .NET 8 SDK
* Azure Functions Core Tools v4
* Azure CLI with Bicep support
* Azurite for local Functions host storage
* `Microsoft.Azure.Functions.Worker`
* `Microsoft.Azure.Functions.Worker.Sdk`
* `Microsoft.Azure.Functions.Worker.Extensions.Http`
* `Azure.Storage.Files.Shares` 12.27.1 or a later compatible stable release selected at implementation time

Environment prerequisites:

* An Azure subscription and resource group that permit Windows Consumption, public Storage endpoints, shared-key access, and storage key listing.
* A region where the selected Windows Consumption and .NET 8 stack are available.
* A trusted Windows SMB test client that can reach `<account>.file.core.windows.net` on TCP 445, or an Azure/VPN network path that permits it.
* Globally unique Function App and storage account names.

The deployment identity needs permission to create the resources and execute `Microsoft.Storage/storageAccounts/listKeys/action`. The test operator needs permission to retrieve a function-scoped key and a storage account key for the disposable interoperability test.

## Validation commands and expected checks

Run all repository commands from the workspace root unless a command changes directory explicitly.

### Static and build validation

```powershell
az bicep build --file infra/main.bicep
dotnet restore src/AzureFunctionWithSmb.csproj
dotnet build src/AzureFunctionWithSmb.csproj --configuration Release --no-restore
dotnet publish src/AzureFunctionWithSmb.csproj --configuration Release --no-build
```

These commands must compile the Bicep and function project without errors. If the implementation adds a test project, run `dotnet test` against it, but an automated test project is not required to prove the cross-protocol POC.

### Azure preflight and deployment

```powershell
az deployment group validate --resource-group <resource-group> --template-file infra/main.bicep --parameters functionAppName=<app-name> storageAccountName=<storage-name> targetShareName=poc-data --only-show-errors
az deployment group what-if --resource-group <resource-group> --template-file infra/main.bicep --parameters functionAppName=<app-name> storageAccountName=<storage-name> targetShareName=poc-data
az deployment group create --resource-group <resource-group> --template-file infra/main.bicep --parameters functionAppName=<app-name> storageAccountName=<storage-name> targetShareName=poc-data --only-show-errors
```

Expected infrastructure evidence is one StorageV2 account, one explicit target share, one `Y1` plan, and one Windows Function App. A second platform-generated share should appear after Function App provisioning and must not be mistaken for the target data share.

### Local validation

Start Azurite, create `src/local.settings.json` from the example with real local-only values, and run Core Tools from `src/`:

```powershell
func start
```

Invoke `POST http://localhost:7071/api/files` with a unique file name. Verify a 201 response and exact content in the deployed Azure Files target share. Also verify:

* `../escape.txt`, rooted paths, and names containing either directory separator return 400 and create no file.
* Malformed JSON and missing fields return 400.
* Content above the selected request limit returns 400 or 413 consistently.
* Missing or invalid target configuration produces a controlled error without leaking credentials.
* Empty content follows the documented policy.
* A duplicate file name follows the documented overwrite policy.

### Deployed function validation

Publish with Core Tools after infrastructure deployment:

```powershell
func azure functionapp publish <app-name>
```

Retrieve the `WriteFile` function-scoped key with `az functionapp function keys list`, hold it only in a PowerShell variable, and pass it in the `x-functions-key` header. Do not place it in the URL, enable Azure CLI debug logging, or capture a PowerShell transcript during key handling.

The deployed response must return 201 with the unique file name, byte count, share name, and correlation ID. Verify the same object through `az storage file download` and compare exact content before testing SMB.

### SMB interoperability validation

From a trusted Windows client:

```powershell
Test-NetConnection '<storage-account>.file.core.windows.net' -Port 445
```

Use the storage account key with `cmdkey.exe`, map the exact target share with `New-PSDrive`, and compare the SHA-256 hash of the SMB-visible file with the FileREST download. Successful evidence consists of:

* An HTTP 201 response from the deployed Function App.
* Exact content from an Azure CLI FileREST download.
* `TcpTestSucceeded: True` for the SMB client.
* The same file visible through the mapped SMB share.
* Equal SHA-256 hashes from the FileREST and SMB paths.

Remove the PSDrive, cached `cmdkey` credential, local download, in-process key variables, and disposable resource group after validation. Record names, timestamps, correlation IDs, and hashes, but never credentials.

## Recommended implementation sequence

1. Create the .NET 8 isolated project and confirm a clean restore and build before adding storage behavior.
2. Add configuration binding, singleton `ShareClient` registration, the HTTP contract, validation, and FileREST write behavior.
3. Add the Bicep resource graph and app settings without an explicit Functions content share or custom mount.
4. Add `.gitignore`, the local settings example, and README procedures.
5. Run Bicep compilation and .NET restore, build, and publish checks.
6. Run Azure validation and what-if against the selected subscription and region.
7. Deploy infrastructure, publish code, and execute local, deployed, negative, FileREST, and SMB tests.
8. Clean up credentials and disposable Azure resources.

This ordering provides cheap local failures before Azure deployment and keeps the protocol interoperability proof as the final environment-dependent gate.

## Implementation decisions

The research supports these defaults for a minimal POC:

* Use .NET 8 isolated rather than .NET 10 to reduce tooling variables.
* Use route `POST /api/files` and function name `WriteFile`.
* Use `AuthorizationLevel.Function` and a function-scoped key.
* Use one shared-key-enabled storage account and one explicit target share named `poc-data`.
* Use FileREST over HTTPS from the Function App and SMB only from the independent test client.
* Write to the share root and reject caller-controlled paths.
* Use a 64 KiB UTF-8 content limit for the text-only POC.
* Reject duplicate names with 409 instead of overwriting, which makes repeated test behavior explicit and prevents accidental data replacement.
* Permit empty content by creating a zero-length file and skipping range upload.
* Exclude Application Insights unless durable telemetry evidence is required.

The planner should call out the request-size, duplicate-name, empty-content, and Application Insights choices as acceptance assumptions. They can change without altering the architecture.

## Alternatives

### Two-account managed-identity FileREST

Use a shared-key host account for Windows Consumption and a separate data account with shared-key access disabled. Enable a Function App system identity, use `DefaultAzureCredential`, set `ShareTokenIntent.Backup`, and grant `Storage File Data Privileged Contributor`. This is the preferred production follow-up, but it adds a storage account, role assignment, identity configuration, and RBAC propagation delay without strengthening the SMB interoperability proof.

### Linux Premium or Dedicated Functions with an Azure Files mount

Use this when the Function App itself must perform mounted-filesystem I/O over SMB. It is the documented Functions mount route, but it violates the Windows requirement and incurs a continuously allocated plan.

### Windows App Service with an Azure Files mount

Use this when Windows and a mounted path are more important than the Azure Functions trigger and scale model. Windows App Service code apps have documented Azure Files mounts, but this alternative is not a Function App.

### Direct UNC access from Windows Functions

Reject this approach for the baseline. It depends on outbound TCP 445, storage or directory credentials, Windows service-session behavior, and an undocumented Functions credential lifecycle. A successful experiment would not establish a supported architecture.

### Azure Blob Storage

Use Blob Storage when SMB consumers are not a real requirement. It is a more natural serverless object store and has mature Functions bindings, but it cannot satisfy Azure Files SMB interoperability.

## Remaining gaps and clarifying questions

Repository research leaves no blocking implementation gap. The following questions affect acceptance or deployment details:

* Does the requirement accept FileREST from the Function App with SMB interoperability from a separate client, or must the Function App itself emit SMB traffic? The selected Windows Function design depends on the first interpretation.
* Is Windows mandatory because of a concrete runtime dependency? If not, Linux Premium with a supported mount is the correct alternative for true mounted SMB semantics.
* Which Azure subscription, resource group, and region will host the POC?
* Do Azure Policy and organizational controls permit Windows Consumption, public Storage endpoints, shared-key access, and storage key listing for a disposable resource group?
* Can the intended Windows test client reach Azure Files on TCP 445? If not, which Azure VM or VPN-connected client will perform the SMB check?
* Should duplicate names return 409 or overwrite existing files?
* Should empty content be accepted, and is 64 KiB an acceptable request-content limit?
* Is immediate log streaming sufficient, or must Application Insights retain correlation-ID evidence?

Only the first five questions can change platform selection or deployment feasibility. The remaining behavior choices have recommended defaults and need not block planning.

## Sources

Primary workspace evidence:

* `.copilot-tracking/research/2026-08-05/windows-function-azure-files-poc-research.md`
* `.copilot-tracking/research/subagents/2026-08-05/windows-function-azure-files-foundations-research.md`
* `.copilot-tracking/research/subagents/2026-08-05/windows-function-azure-files-alternatives-research.md`

Authoritative external references retained by the primary research:

* [Azure Functions scale and hosting](https://learn.microsoft.com/en-us/azure/azure-functions/functions-scale)
* [Storage considerations for Azure Functions](https://learn.microsoft.com/en-us/azure/azure-functions/storage-considerations)
* [Automate Function App resource deployment](https://learn.microsoft.com/en-us/azure/azure-functions/functions-infrastructure-as-code)
* [Azure Files client library for .NET](https://learn.microsoft.com/en-us/dotnet/api/overview/azure/storage.files.shares-readme)
* [C# Azure Functions isolated worker guide](https://learn.microsoft.com/en-us/azure/azure-functions/dotnet-isolated-process-guide)
* [Azure Files networking considerations](https://learn.microsoft.com/en-us/azure/storage/files/storage-files-networking-overview)
* [Mount an SMB Azure file share on Windows](https://learn.microsoft.com/en-us/azure/storage/files/storage-how-to-use-files-windows)
