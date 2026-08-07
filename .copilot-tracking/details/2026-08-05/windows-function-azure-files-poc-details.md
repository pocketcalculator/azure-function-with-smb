---
title: Windows Function Azure Files POC Implementation Details
description: Step-level implementation guidance for a Windows Function App writing to an SMB-capable Azure Files share
ms.date: 2026-08-05
ms.topic: reference
---
<!-- markdownlint-disable-file -->

## Context Reference

Sources: `.copilot-tracking/research/2026-08-05/windows-function-azure-files-poc-research.md` and `.copilot-tracking/research/subagents/2026-08-05/windows-function-azure-files-poc-repository-research.md`.

The selected design uses FileREST over HTTPS 443 from a Windows Consumption Function App. A separate Windows client reads the same Azure file over SMB 3.x on TCP 445. The implementation must preserve this protocol distinction.

## Implementation Phase 1: Function Runtime

<!-- parallelizable: true -->

### Step 1.1: Scaffold the isolated worker project

Create a minimal .NET 8 Azure Functions isolated-worker project. Use current compatible package versions from the installed .NET 8 isolated Functions template and add a current stable `Azure.Storage.Files.Shares` package.

Files:

* `src/AzureFunctionWithSmb.csproj` - Target `net8.0`, Azure Functions v4, and isolated worker packages
* `src/host.json` - Define the standard Functions v4 host configuration
* `src/local.settings.json.example` - Provide placeholders for local host and target-share settings without secrets

Success criteria:

* The project restores with the .NET 8 SDK
* The example settings distinguish `AzureWebJobsStorage` from `TargetFilesConnection`
* No credential appears in a tracked file

Context references:

* `.copilot-tracking/research/subagents/2026-08-05/windows-function-azure-files-poc-repository-research.md` (Lines 111-136) - Function project and local settings requirements

Dependencies:

* .NET 8 SDK
* Azure Functions Core Tools v4 for later runtime validation

### Step 1.2: Register target-share configuration

Build the isolated worker host, validate `TargetFilesConnection` and `TargetFilesShareName` during startup, and register one reusable `ShareClient`. Startup errors must identify the missing setting without exposing configuration values.

Files:

* `src/Program.cs` - Configure the worker and singleton Azure Files client

Success criteria:

* Missing target-share settings fail startup with a nonsensitive message
* The registered `ShareClient` targets the configured share
* Function invocations reuse the Azure SDK client

Context references:

* `.copilot-tracking/research/subagents/2026-08-05/windows-function-azure-files-poc-repository-research.md` (Lines 111-136) - Configuration and client lifetime guidance

Dependencies:

* Step 1.1 completion

### Step 1.3: Implement the HTTP file-write contract

Create `WriteFile` with function-level authorization at `POST /api/files`. Deserialize `fileName` and `content`, limit UTF-8 content to 64 KiB, and reject malformed input, rooted paths, traversal, directory separators, and names changed by `Path.GetFileName`. Write only to the share root.

Use create-if-not-exists behavior so duplicate names return 409 rather than overwrite. Permit empty content by creating a zero-length Azure file and skipping range upload. For nonempty content, create the final file length before calling `UploadRangeAsync`.

Return 201 with file name, UTF-8 byte count, share name, and correlation ID. Return controlled 400 or 413 input responses, 409 for duplicates, and a generic storage failure response with the correlation ID. Log only nonsensitive request metadata.

Files:

* `src/WriteFile.cs` - Define request handling, validation, FileREST upload, response mapping, and safe logging

Discrepancy references:

* `DR-01` - Uses researched defaults for request size, duplicate handling, and empty files

Success criteria:

* Valid UTF-8 text creates one file in the configured share root
* Empty content creates a zero-length file
* Invalid paths and oversized content create no file
* Duplicate names preserve existing content and return 409
* Responses and logs never expose connection strings, account keys, function keys, or raw storage exceptions

Context references:

* `.copilot-tracking/research/2026-08-05/windows-function-azure-files-poc-research.md` (Lines 282-288) - Function implementation handoff
* `.copilot-tracking/research/subagents/2026-08-05/windows-function-azure-files-poc-repository-research.md` (Lines 111-136) - API behavior and error handling

Dependencies:

* Step 1.2 completion

### Step 1.4: Validate runtime changes

Run focused restore, build, and publish checks for the function project.

Validation commands:

* `dotnet restore src/AzureFunctionWithSmb.csproj` - Restore project dependencies
* `dotnet build src/AzureFunctionWithSmb.csproj --configuration Release --no-restore` - Compile the function
* `dotnet publish src/AzureFunctionWithSmb.csproj --configuration Release --no-build` - Verify deployable output

## Implementation Phase 2: Azure Infrastructure

<!-- parallelizable: true -->

### Step 2.1: Provision the POC resource graph

Create a parameterized Bicep deployment for one Standard LRS StorageV2 account, its default file service, one 100 GiB `TransactionOptimized` SMB target share, a Windows Consumption `Y1` plan, and a .NET 8 isolated Function App. Use the researched API versions.

Configure TLS 1.2 minimums, HTTPS-only traffic, disabled blob public access, disabled FTPS, enabled shared-key access, and enabled public network access. Set host and target-share application settings from a generated connection string using `listKeys()`. Do not emit secrets as outputs.

Allow the Functions platform to generate its content share. Do not add `WEBSITE_CONTENTSHARE`, an explicit content-share resource, or `siteConfig.azureStorageAccounts`. Add `dependsOn: [targetShare]` to the Function App so target storage is ready before app provisioning. Output only the Function App name and hostname, storage account name, and target share name.

Files:

* `infra/main.bicep` - Define the complete disposable POC resource graph and safe outputs

Discrepancy references:

* `DD-01` - Uses one shared-key-enabled account and public endpoint as a POC concession

Success criteria:

* Bicep compiles without errors
* The resource graph contains one explicit application data share and no explicit Functions content share
* The Function App explicitly depends on `targetShare`
* The plan is Windows Consumption and the app uses .NET 8 isolated worker settings
* Secret values are limited to app settings and absent from deployment outputs

Context references:

* `.copilot-tracking/research/2026-08-05/windows-function-azure-files-poc-research.md` (Lines 142-177) - Resource types and Bicep configuration
* `.copilot-tracking/research/subagents/2026-08-05/windows-function-azure-files-poc-repository-research.md` (Lines 92-110) - Infrastructure requirements and exclusions

Dependencies:

* Azure CLI with Bicep support
* Globally unique Function App and storage account names at deployment time

### Step 2.2: Validate infrastructure syntax

Run the Bicep compiler before any Azure deployment.

Validation commands:

* `az bicep build --file infra/main.bicep` - Compile and validate Bicep syntax

## Implementation Phase 3: Operator Documentation

<!-- parallelizable: false -->

### Step 3.1: Add repository hygiene rules

Exclude local secrets, .NET build and publish output, Azurite data, editor state, and transient interoperability downloads while retaining the settings example.

Files:

* `.gitignore` - Prevent credentials and generated artifacts from entering version control

Success criteria:

* `src/local.settings.json` is ignored
* `src/local.settings.json.example` remains trackable
* Publish output and SMB/FileREST test downloads are ignored

Dependencies:

* Phase 1 file layout established

### Step 3.2: Document deployment and interoperability proof

Explain the FileREST-to-SMB protocol boundary before setup instructions. Document prerequisites, Bicep validation and deployment, function publication, local execution with Azurite host storage, HTTP request and response examples, negative cases, FileREST download, SMB connectivity and mapping, SHA-256 comparison, credential cleanup, and resource-group cleanup.

Handle function and storage keys only in in-process PowerShell variables. Use the `x-functions-key` header, avoid query-string keys and debug logging, and warn against transcripts during credential operations. State that Windows Consumption is selected to preserve the Windows requirement and that the public endpoint plus shared key are disposable POC choices.

Files:

* `README.md` - Provide complete operator and validation instructions

Discrepancy references:

* `DR-02` - Makes subscription, policy, region, and TCP 445 checks deployment prerequisites
* `DR-03` - Uses immediate log streaming rather than Application Insights

Success criteria:

* An operator can deploy, publish, invoke, verify through both protocols, and clean up from the documented commands
* Documentation never claims the Function App uses SMB
* Commands avoid printing or persisting credentials
* Security limitations and production alternatives are explicit

Context references:

* `.copilot-tracking/research/2026-08-05/windows-function-azure-files-poc-research.md` (Lines 289-299) - Test and cleanup handoff
* `.copilot-tracking/research/subagents/2026-08-05/windows-function-azure-files-poc-repository-research.md` (Lines 165-236) - Deployment and SMB validation evidence

Dependencies:

* Phases 1 and 2 interface and output names finalized

## Implementation Phase 4: Local and Static Validation

<!-- parallelizable: false -->

### Step 4.1: Run full static validation

Execute all local checks after runtime, infrastructure, and documentation are complete.

Validation commands:

* `az bicep build --file infra/main.bicep`
* `dotnet restore src/AzureFunctionWithSmb.csproj`
* `dotnet build src/AzureFunctionWithSmb.csproj --configuration Release --no-restore`
* `dotnet publish src/AzureFunctionWithSmb.csproj --configuration Release --no-build`

Success criteria:

* Every command exits successfully
* Generated build output remains untracked

Dependencies:

* Phases 1 through 3 complete

## Implementation Phase 5: Azure and Cross-Protocol Validation

<!-- parallelizable: false -->

### Step 5.1: Run Azure preflight and deploy infrastructure

Run resource-group deployment validation and what-if with selected names and location. Review policy and resource changes before creating infrastructure, then deploy the Bicep template.

Validation commands:

* `az deployment group validate --resource-group <resource-group> --template-file infra/main.bicep --parameters functionAppName=<app-name> storageAccountName=<storage-name> targetShareName=poc-data --only-show-errors`
* `az deployment group what-if --resource-group <resource-group> --template-file infra/main.bicep --parameters functionAppName=<app-name> storageAccountName=<storage-name> targetShareName=poc-data`
* `az deployment group create --resource-group <resource-group> --template-file infra/main.bicep --parameters functionAppName=<app-name> storageAccountName=<storage-name> targetShareName=poc-data --only-show-errors`

Success criteria:

* Validation and what-if show only the intended POC resources
* Deployment creates the target share, Windows Function App, and platform content share
* Deployment outputs contain no secrets

Dependencies:

* Azure subscription, resource group, and region that permit the planned resource types and settings
* Deployment identity with resource creation and storage key listing permissions

### Step 5.2: Exercise local HTTP behavior

Run Azurite for Functions host storage, configure an untracked `src/local.settings.json` with the deployed target-share connection string, and start Core Tools from `src/`. Exercise valid, empty, malformed, traversal, oversized, duplicate, and configuration-failure requests.

Success criteria:

* Valid and empty writes match the documented response and storage behavior
* Invalid and duplicate requests match the selected status codes and do not alter existing content
* Configuration and storage failures do not leak credentials

Dependencies:

* Step 5.1 completion because Azurite does not emulate Azure Files
* Azure Functions Core Tools v4 and Azurite

### Step 5.3: Publish and invoke the deployed function

Publish with Core Tools, retrieve the `WriteFile` function-scoped key into an in-process variable, and call the deployed endpoint with a unique file name through the `x-functions-key` header. Verify the response and stream logs for the returned correlation ID.

Success criteria:

* Publication succeeds
* Invocation returns 201 with expected file name, byte count, share name, and correlation ID
* Logs show the correlation ID without credentials or raw storage failures

Dependencies:

* Step 5.1 completion
* Permission to retrieve function-scoped keys

### Step 5.4: Prove FileREST and SMB interoperability

Download the created file with Azure CLI, then verify TCP 445 from a trusted Windows client. Cache the temporary storage credential with `cmdkey.exe`, map only the target share, read the same file over SMB, and compare SHA-256 hashes between the FileREST download and SMB-visible file.

Success criteria:

* `Test-NetConnection` reports `TcpTestSucceeded: True`
* The same file is visible through the mapped SMB share
* FileREST and SMB SHA-256 hashes are equal
* Recorded evidence contains resource names, timestamps, correlation ID, and hashes but no credentials

Dependencies:

* A trusted Windows client with a permitted TCP 445 path
* Permission to obtain the disposable storage account key

### Step 5.5: Rerun validation after fixes

After any implementation correction made during local or deployed testing, rerun the complete static suite and the affected behavior check. Repeat until all checks pass or a blocker requires architecture research.

Validation commands:

* `az bicep build --file infra/main.bicep`
* `dotnet restore src/AzureFunctionWithSmb.csproj`
* `dotnet build src/AzureFunctionWithSmb.csproj --configuration Release --no-restore`
* `dotnet publish src/AzureFunctionWithSmb.csproj --configuration Release --no-build`

Success criteria:

* The complete static suite passes against the final implementation state
* Every corrected behavior is retested at the narrowest applicable local or deployed scope
* Unresolved failures are classified as environment blockers or follow-on architecture work

Dependencies:

* Steps 5.2 through 5.4 completed or a reproducible failure recorded

### Step 5.6: Clean up and report blockers

Remove the mapped drive, cached `cmdkey` credential, downloaded file, and in-process key variables. Delete the disposable resource group after evidence is captured. Fix isolated validation defects directly; document issues that require architecture changes or additional research.

Success criteria:

* No cached test credential or local test artifact remains
* Disposable Azure resources are removed when testing concludes
* Any environment or architecture blocker has a reproducible observation and recommended next step

Dependencies:

* Step 5.5 completion or a recorded blocker

## Dependencies

* .NET 8 SDK
* Azure Functions Core Tools v4
* Azure CLI with Bicep support
* Azurite
* Azure subscription and resource group
* Windows SMB client with TCP 445 connectivity
* Permission to create resources and list storage account keys
* Permission to retrieve the `WriteFile` function-scoped key

## Success Criteria

* The deployed Windows Function writes exact UTF-8 content to the target Azure Files share through FileREST
* A separate Windows client reads the same bytes through SMB and produces the same SHA-256 hash
* Validation, errors, logs, outputs, and tracked files expose no credentials
* Documentation accurately states the protocol boundary and POC security concessions
