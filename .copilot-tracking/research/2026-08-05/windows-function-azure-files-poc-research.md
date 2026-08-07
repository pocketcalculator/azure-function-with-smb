<!-- markdownlint-disable-file -->
# Task Research: Windows Function App writing to Azure Files

Research for a minimal proof of concept in which an HTTP-triggered Azure Windows Function App writes data to an Azure Files share that is available to SMB clients.

## Task Implementation Requests

* Create Bicep templates for the Windows Function App and Azure Files share.
* Make the share accessible to function code with the fewest supported moving parts.
* Define a minimal HTTP-triggered implementation that writes caller-provided data.
* Provide infrastructure, local, deployed, and SMB-interoperability test steps.
* Distinguish writing to an SMB-capable share from using SMB as the Function App wire protocol.

## Scope and Success Criteria

* Scope: A disposable Azure proof of concept using a Windows Function App, Azure Files, Bicep, and a small .NET isolated function. Production private networking and directory-backed SMB authentication are evaluated but excluded from the baseline.
* Assumptions: The Azure subscription permits a public Storage endpoint, shared-key access, and Windows Consumption resources for a short-lived proof of concept. Windows is treated as a requirement unless the user confirms otherwise.
* Success Criteria:
  * Bicep can provision all infrastructure required for deployment.
  * An HTTP invocation creates a file with exact expected content in Azure Files.
  * The created file can be read through an SMB client.
  * The design does not claim that the Function App uses SMB when it uses Azure Files FileREST over HTTPS.
  * One implementation approach is selected with evidence and alternatives retained.

## Outline

1. Resolve the Windows Functions and SMB support boundary.
2. Select the minimum hosting, storage, runtime, and authentication configuration.
3. Specify the Bicep resource graph and application settings.
4. Define the implementation contract and file-write flow.
5. Define infrastructure, local, deployed, negative, and SMB-interoperability tests.
6. Evaluate true SMB alternatives and identify the decision that requires user confirmation.

## Potential Next Research

* Validate whether `siteConfig.azureStorageAccounts` works at runtime on a disposable Windows Dedicated Function App.
  * Reasoning: The ARM schema exposes this property, but Azure Functions documentation states that custom file-share mounting is Linux-only.
  * Reference: `.copilot-tracking/research/subagents/2026-08-05/windows-function-azure-files-foundations-research.md`
* Confirm whether the requirement mandates SMB traffic from the Function App rather than an Azure Files share that SMB clients can consume.
  * Reasoning: This changes the recommended host and architecture.
  * Reference: User clarification
* Validate Windows Consumption availability, policies, and naming in the target subscription and region.
  * Reasoning: Regional capacity and organizational policy cannot be established from repository research.
  * Reference: Azure deployment preflight

## Research Executed

### File Analysis

* Workspace root
  * The repository had no application, infrastructure, test, README, or repository-local instruction files when researched.
  * The only non-Git content was generated under `.copilot-tracking/research/`.
* `.copilot-tracking/research/subagents/2026-08-05/windows-function-azure-files-foundations-research.md`
  * Contains the complete platform, Bicep, runtime, security, test, and source investigation used by this consolidated document.

### Code Search Results

* Azure Function, Bicep, and repository convention searches
  * No pre-existing implementation patterns or files were available to preserve.

### External Research

* Microsoft Learn: Azure Functions scale and hosting
  * Flex Consumption and Container Apps do not support Windows Functions. Windows Consumption, Elastic Premium, and Dedicated plans do.
  * Source: [Azure Functions Scale and Hosting](https://learn.microsoft.com/en-us/azure/azure-functions/functions-scale)
* Microsoft Learn: Azure Functions storage considerations
  * Custom file-share mounting is documented for Linux Function Apps and is not supported on Consumption.
  * Source: [Storage considerations for Azure Functions](https://learn.microsoft.com/en-us/azure/azure-functions/storage-considerations)
* Microsoft Learn: App Service Azure Storage mounts
  * Windows code web apps support Azure Files mounts, but this documentation does not establish support for Windows Function Apps.
  * Source: [Mount Azure Storage as a Local Share](https://learn.microsoft.com/en-us/azure/app-service/configure-connect-to-azure-storage)
* Microsoft Learn: Azure Files OAuth over REST
  * Azure Files data can be accessed over HTTPS with managed identity and backup intent, separate from SMB authentication and mounting.
  * Source: [Enable access to Azure file shares using OAuth over REST](https://learn.microsoft.com/en-us/azure/storage/files/authorize-oauth-rest)
* Microsoft Learn: Azure Storage Files SDK for .NET
  * `Azure.Storage.Files.Shares` provides supported Azure Files data-plane access over FileREST.
  * Source: [Azure Storage File Shares client library for .NET](https://learn.microsoft.com/en-us/dotnet/api/overview/azure/storage.files.shares-readme)

### Project Conventions

* Standards referenced: HVE Core Markdown and writing-style instructions, plus Task Research mode requirements.
* Instructions followed: This research artifact uses plain-text workspace paths, keeps implementation files untouched, records authoritative sources, evaluates alternatives, and selects one approach.

## Key Discoveries

### Project Structure

The repository is effectively empty, so implementation can use a compact structure without migration concerns:

```text
infra/
  main.bicep
src/
  AzureFunctionWithSmb.csproj
  Program.cs
  WriteFile.cs
  host.json
  local.settings.json.example
.gitignore
README.md
```

### Implementation Patterns

* Use a Windows Consumption `Y1` plan for the lowest-cost Windows proof of concept.
* Use one Standard LRS StorageV2 account for host storage, the platform-generated Functions content share, and the explicit target data share in the baseline.
* Use C#, .NET 8, and the isolated worker model with `Azure.Storage.Files.Shares` for the lowest-friction proof of concept.
* Connect to the target Azure Files share using a storage connection string and FileREST over HTTPS 443.
* Keep the HTTP trigger at function-level authorization.
* Validate the file name with `Path.GetFileName` and write only to the share root.
* Reuse a singleton `ShareClient` and never return or log storage credentials.
* Treat shared key, a public endpoint, and a single storage account as disposable POC choices, not production defaults.

### Complete Examples

The core file write should create the final-size Azure file and upload its UTF-8 bytes:

```csharp
var bytes = Encoding.UTF8.GetBytes(request.Content);
var fileClient = shareClient.GetRootDirectoryClient().GetFileClient(request.FileName);
await fileClient.CreateAsync(bytes.Length, cancellationToken: cancellationToken);

using var stream = new MemoryStream(bytes, writable: false);
await fileClient.UploadRangeAsync(
    new HttpRange(0, bytes.Length),
    stream,
    cancellationToken: cancellationToken);
```

The application configuration should separate host settings from target-share settings even when both use the same POC storage account:

```text
AzureWebJobsStorage=<storage-connection-string>
WEBSITE_CONTENTAZUREFILECONNECTIONSTRING=<storage-connection-string>
TargetFilesConnection=<storage-connection-string>
TargetFilesShareName=poc-data
FUNCTIONS_EXTENSION_VERSION=~4
FUNCTIONS_WORKER_RUNTIME=dotnet-isolated
WEBSITE_RUN_FROM_PACKAGE=1
```

### API and Schema Documentation

The Bicep implementation needs these resource types:

* `Microsoft.Storage/storageAccounts@2023-05-01`
* `Microsoft.Storage/storageAccounts/fileServices@2023-05-01`
* `Microsoft.Storage/storageAccounts/fileServices/shares@2023-05-01`
* `Microsoft.Web/serverfarms@2024-04-01`
* `Microsoft.Web/sites@2024-04-01`

Relevant schemas and guidance:

* [Storage accounts Bicep reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.storage/storageaccounts)
* [File services Bicep reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.storage/storageaccounts/fileservices)
* [File shares Bicep reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.storage/storageaccounts/fileservices/shares)
* [Server farms Bicep reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.web/serverfarms)
* [Sites Bicep reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.web/sites)

### Configuration Examples

The baseline StorageV2 account must allow shared-key access and expose its public HTTPS endpoint. Bicep explicitly creates the SMB-enabled target share. For public storage, omit `WEBSITE_CONTENTSHARE` and let the Functions platform generate its own unique content share. The Function App receives the generated connection string through app settings using `listKeys()`; the secret must never be emitted as a Bicep output. Place `httpsOnly: true` inside the Function App `properties` object.

```bicep
var storageConnectionString = 'DefaultEndpointsProtocol=https;AccountName=${storage.name};EndpointSuffix=${environment().suffixes.storage};AccountKey=${storage.listKeys().keys[0].value}'

resource targetShare 'Microsoft.Storage/storageAccounts/fileServices/shares@2023-05-01' = {
  parent: fileService
  name: 'poc-data'
  properties: {
    accessTier: 'TransactionOptimized'
    enabledProtocols: 'SMB'
    shareQuota: 100
  }
}
```

## Technical Scenarios

### Recommended Windows proof of concept

The Function App writes to the Azure Files share through the Azure Files SDK over FileREST and HTTPS. The share remains an SMB share and the resulting file is immediately available to SMB clients.

**Requirements:**

* Preserve the Windows Function App requirement.
* Use supported platform and SDK behavior.
* Keep cost and infrastructure complexity low.
* Prove both HTTP-to-file behavior and SMB interoperability.

**Preferred Approach:**

* Deploy a Windows Consumption `Y1` Function App and one Standard LRS StorageV2 account.
* Let the platform generate the Functions content share and explicitly provision the target data share in that account.
* Use a .NET isolated HTTP trigger and `Azure.Storage.Files.Shares` with a shared-key connection string.
* Publish code separately after infrastructure deployment.
* Verify the file through Azure Files and then read the same object from an SMB-mounted Windows client.

```text
HTTP client
  -> Windows Function App
  -> Azure Files FileREST endpoint over HTTPS 443
  -> Azure Files share
  -> Windows SMB client over TCP 445
```

```mermaid
flowchart LR
    Client[HTTP test client] -->|POST /api/files| Function[Windows Function App]
    Function -->|FileREST over HTTPS 443| Share[Azure Files SMB share]
    SmbClient[Windows SMB client] -->|SMB 3.x over TCP 445| Share
```

**Implementation Details:**

1. Deploy the storage account, file service, target share, Consumption plan, and Function App with Bicep. The platform creates its content share.
2. Build and publish the .NET isolated function.
3. Invoke the deployed function with a unique file name and content.
4. Verify the response, Azure Files object, exact downloaded content, and invocation logs.
5. Mount or access the share from a Windows client and read the same file over SMB.
6. Run negative tests for traversal, malformed input, and invalid storage configuration.

```powershell
$fileName = "deployed-$([DateTimeOffset]::UtcNow.ToUnixTimeSeconds()).txt"
$body = @{
  fileName = $fileName
  content = 'written by the deployed Windows Function App'
} | ConvertTo-Json

Invoke-RestMethod `
  -Method Post `
  -Uri 'https://<app-host>/api/files?code=<function-key>' `
  -ContentType 'application/json' `
  -Body $body
```

#### Considered Alternatives

* A Windows Function App custom Azure Storage mount was rejected for the baseline because Functions documentation describes custom mounts as Linux-only. The ARM schema property does not establish product support.
* Direct UNC access from Windows Functions was rejected because durable credential-session establishment and SMB access are not documented as a supported Functions pattern.
* A Linux Premium or Dedicated Function App with a custom Azure Files mount is the preferred alternative when the Function App itself must use SMB and filesystem semantics. It violates the current Windows requirement and costs more than Consumption.
* A Windows App Service web app with an Azure Files mount is the preferred Windows alternative when SMB filesystem access is mandatory. It is not an Azure Function App.
* Azure Blob Storage was rejected because the target must remain accessible as an SMB share.
* Managed identity with FileREST is the recommended security follow-up. It needs a second data storage account, data-plane RBAC, backup intent, and allowance for RBAC propagation, which obscures the basic proof of concept.

### True SMB from the compute host

If the requirement is specifically that the Function App must send SMB traffic over TCP 445, the recommended Windows Consumption design does not satisfy it.

**Requirements:**

* Use SMB as the wire protocol from compute to Azure Files.
* Provide a supported mount and credential mechanism.
* Ensure outbound TCP 445 and storage networking permit access.

**Preferred Approach:**

* Change the host to a Linux Function App on Premium or Dedicated and configure a supported custom Azure Files mount.
* If Windows is non-negotiable, use a Windows App Service web app or Windows VM instead of Azure Functions.

#### Considered Alternatives

* Testing `siteConfig.azureStorageAccounts` on Windows Dedicated Functions remains a useful spike, but a successful deployment would still require Microsoft support confirmation before becoming the recommendation.
* Direct UNC plus storage-key credentials is too dependent on sandbox and service-session behavior for the primary proof of concept.

## Selected Approach

Use a Windows Consumption Function App with a .NET isolated HTTP trigger and `Azure.Storage.Files.Shares` over HTTPS to write to an SMB-enabled Azure Files share. This is the smallest supported architecture that preserves Windows, Azure Functions, HTTP invocation, Azure Files, and SMB client interoperability.

This recommendation depends on one interpretation: "writes to an SMB share" means writing data into an Azure Files share that supports SMB, not that the Function App itself must use SMB on the wire. If SMB transport from the Function App is mandatory, switch to Linux Premium Functions with a custom mount or change the Windows host to App Service or a VM.

## Implementation Handoff

### Bicep work

* Create `infra/main.bicep` with validated names and outputs for the app hostname, Function App name, storage account name, and target share name.
* Provision one StorageV2 account, default file service, 100 GiB target share, `Y1` plan, and Windows Function App. Let the platform generate its unique content share.
* Use HTTPS-only, TLS 1.2, disabled FTPS, disabled blob public access, and Function runtime 4 settings.
* Inject connection strings into app settings with `listKeys()` and never output them.
* Make the Function App depend on the explicit target share and storage connection string. Do not add an explicit content share while the storage endpoint remains public.

### Function work

* Create a .NET 8 isolated project and `POST /api/files` function with `AuthorizationLevel.Function`.
* Accept `fileName` and `content`, enforce a small request bound, reject path components, and write UTF-8 bytes to the target share root.
* Return HTTP 201 with the file name, byte count, share name, and correlation ID.
* Return controlled 400 and storage-error responses without secret details.

### Test work

* Run `az bicep build` and resource-group `what-if` before deployment.
* Deploy Bicep and confirm both SMB shares and the Windows Function App succeed.
* Run locally with Azurite for host storage and the deployed Azure Files connection for target data.
* Retrieve a function-scoped key with `az functionapp function keys list`, then invoke the deployed function with a unique file name and the key in the `x-functions-key` header.
* Verify exact content through Azure Files APIs or Storage Explorer.
* Download the file with `az storage file download`, then verify the same file through an SMB client after `Test-NetConnection` confirms TCP 445. Compare SHA-256 hashes from both paths.
* Verify traversal is rejected and configuration failure does not leak credentials.
* Remove the mapped drive, cached `cmdkey` credential, local download, and disposable resource group after testing.

## Alternatives Evaluation

The alternatives were ranked by requirement fit, documented support, proof strength, simplicity, and disposable cost:

1. One-account shared-key FileREST on Windows Consumption is selected for this proof of concept.
2. Two-account managed-identity FileREST on Windows Consumption is the production-oriented follow-up.
3. Linux Premium or Dedicated Functions with a mounted Azure Files share is selected only when mounted SMB filesystem I/O controls the design.
4. Windows App Service with an Azure Files mount is selected only when Windows and a mounted path matter more than the Function App requirement.
5. Direct UNC access from Windows Functions is rejected because it lacks a documented Functions credential and mount lifecycle.

## Deployment-Time Checks

Static research cannot resolve two environment-specific checks:

* Confirm Windows Consumption and .NET 8 availability in the selected subscription and region before deployment.
* Confirm the Windows SMB test client can reach `<account>.file.core.windows.net` on TCP 445. Use an Azure VM or permitted VPN/private path if the local network blocks SMB.

## Evidence Log

All external sources were accessed on 2026-08-05. Detailed document dates, API versions, role IDs, code patterns, and source notes are retained in `.copilot-tracking/research/subagents/2026-08-05/windows-function-azure-files-foundations-research.md`.

* [Azure Functions Scale and Hosting](https://learn.microsoft.com/en-us/azure/azure-functions/functions-scale)
* [Storage considerations for Azure Functions](https://learn.microsoft.com/en-us/azure/azure-functions/storage-considerations)
* [Mount Azure Storage as a Local Share](https://learn.microsoft.com/en-us/azure/app-service/configure-connect-to-azure-storage)
* [Networking Considerations for Azure Files](https://learn.microsoft.com/en-us/azure/storage/files/storage-files-networking-overview)
* [Enable access to Azure file shares using OAuth over REST](https://learn.microsoft.com/en-us/azure/storage/files/authorize-oauth-rest)
* [Azure Storage File Shares client library for .NET](https://learn.microsoft.com/en-us/dotnet/api/overview/azure/storage.files.shares-readme)
* [Guide for C# Azure Functions isolated worker](https://learn.microsoft.com/en-us/azure/azure-functions/dotnet-isolated-process-guide)
* [Automate function app resource deployment to Azure](https://learn.microsoft.com/en-us/azure/azure-functions/functions-infrastructure-as-code)
