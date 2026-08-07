---
title: Windows Function App and Azure Files Foundations Research
description: Evidence-based foundations for an HTTP-triggered Windows Function App that writes to an Azure Files SMB share
ms.date: 2026-08-05
ms.topic: concept
keywords:
  - Azure Functions
  - Azure Files
  - SMB
  - Bicep
  - Windows
---

## Executive finding

The smallest supportable Windows proof of concept is a .NET isolated HTTP
function that writes to an Azure Files SMB-capable share through the
`Azure.Storage.Files.Shares` client library. The SDK uses the Azure Files
FileREST data plane over HTTPS, not an SMB filesystem mount. The resulting
file is immediately visible to SMB clients because FileREST and SMB operate
on the same Azure file share.

This distinction is decisive:

* Azure Functions documentation dated 2026-01-20 says custom file-share
  mounting is available only for Linux function apps and isn't supported on
  the Consumption plan.
* Azure App Service documentation dated 2026-02-09 documents Azure Files
  mounts for Windows code web apps at `/mounts/<path-name>`, but it doesn't
  establish that the feature is supported for Windows Function Apps.
* The `Microsoft.Web/sites` schema exposes
  `siteConfig.azureStorageAccounts`, but schema availability isn't a support
  statement. A Windows Functions design shouldn't rely on this property
  without a successful product-specific validation or confirmation from
  Microsoft.
* A direct UNC path such as
  `\\account.file.core.windows.net\share` requires an SMB session, credentials,
  and outbound TCP 445. The Functions sandbox doesn't provide a documented,
  durable mechanism for an application to establish that session. Treat UNC
  access as an experiment, not the POC baseline.

If the requirement means that bytes must leave the Function App over the SMB
protocol, the recommended design doesn't meet that narrower requirement. A
Linux Function App with a supported custom mount, a Windows App Service web
app, or Windows compute such as a VM is a better host for that requirement.

## Research scope

* Inspect current workspace contents and applicable repository conventions and instructions
* Compare supported Azure Functions Windows hosting plans and Azure Files SMB access mechanisms
* Identify the simplest supported runtime, language, and sample implementation shape
* Establish exact Bicep resource and API patterns with deployment dependencies
* Document security and networking constraints and acceptable proof-of-concept simplifications
* Define concrete local and deployed tests with expected evidence
* Summarize Markdown, prompt, and repository instruction requirements for the primary research document

## Workspace evidence

The workspace root contained only `.git/` and `.copilot-tracking/` when
researched. A recursive search found no source, Bicep, test, README,
`AGENTS.md`, `.github/copilot-instructions.md`, or repository-local
`*.instructions.md` files. There were therefore no line-addressable source
files or repository conventions to preserve.

The only non-Git artifact was the requested research scaffold:
`.copilot-tracking/research/subagents/2026-08-05/windows-function-azure-files-foundations-research.md`.
It contained frontmatter and placeholder sections before this update.

Applicable external instructions were:

* `c:/Users/paulsczurek/.vscode-insiders/extensions/ise-hve-essentials.hve-core-3.2.2/.github/instructions/hve-core/markdown.instructions.md`
* `c:/Users/paulsczurek/.vscode-insiders/extensions/ise-hve-essentials.hve-core-3.2.2/.github/instructions/hve-core/writing-style.instructions.md`
* `c:/Users/paulsczurek/.vscode-insiders/extensions/ise-hve-essentials.hve-coding-standards-3.2.2/.github/instructions/shared/hve-core-location.instructions.md`

These files are outside the workspace, so workspace-relative line citations
don't apply. Their relevant requirements are summarized under Authoring
requirements.

## Hosting and SMB access findings

### Supported Windows hosting plans

Microsoft's hosting comparison, updated 2026-06-02, gives this current
operating-system matrix:

* Flex Consumption doesn't support Windows. It is recommended for new
  serverless apps generally, but it can't host this Windows POC.
* Consumption `Y1` supports Windows as a legacy option. It is the lowest-cost
  Windows plan and is adequate for FileREST.
* Elastic Premium `EP1` supports Windows. Use it for VNet integration, private
  endpoints, or longer workloads.
* Dedicated plans such as `S1` support Windows. Use one for predictable compute
  or broader App Service features.
* Container Apps doesn't support Windows Functions and uses Linux containers.

Windows deployments are code-only. Azure Functions doesn't support Windows
containers. Windows Consumption remains generally available and isn't part of
the Linux Consumption retirement, but Microsoft labels it legacy. The reason
to use it here is the explicit Windows dependency and POC cost, not a claim
that it is the preferred general-purpose plan.

### Access mechanism comparison

* The Azure Files SDK with a shared key uses FileREST over HTTPS 443. It is a
  supported client-SDK pattern and the minimal POC baseline.
* The Azure Files SDK with managed identity uses FileREST over HTTPS 443. It is
  supported with OAuth, backup intent, and data-plane RBAC and is the security
  follow-up.
* A Functions custom storage mount uses SMB 445. Functions documentation says
  mounts are Linux-only, so don't use it for the Windows baseline.
* An App Service Windows custom mount uses SMB 445. It is documented for
  Windows code web apps, not Function Apps, so treat it as a product-validation
  experiment.
* Direct UNC access with `System.IO` uses SMB 445. There is no documented
  Functions credential or session mechanism, so it is experimental only.
* Azure Functions has no Azure Files output binding. Use the SDK.

The default Azure Files content share used by Windows Consumption and Premium
Function Apps is platform storage for code and configuration. It isn't a
general custom data mount. `WEBSITE_CONTENTAZUREFILECONNECTIONSTRING` and
`WEBSITE_CONTENTSHARE` configure that platform dependency and shouldn't be
repurposed as the application's target share.

### Custom mount limitations

The App Service Windows code documentation supports read/write Azure Files,
up to five mount points, and only `/mounts/<path-name>` paths. It requires a
storage account key directly or through a Key Vault reference. Blob mounts,
FTP access to mounted storage, root mappings, and backup of mounted content
aren't supported. Port 445 must be open when VNet integration is involved.

The ARM shape is visible under `Microsoft.Web/sites` as:

```bicep
siteConfig: {
  azureStorageAccounts: {
    pocdata: {
      type: 'AzureFiles'
      accountName: dataStorage.name
      shareName: targetShareName
      accessKey: dataStorage.listKeys().keys[0].value
      mountPath: '/mounts/data'
      protocol: 'SMB'
    }
  }
}
```

Do not include this in the Windows Function App baseline. The cheapest
discriminating experiment is to deploy it to a disposable Dedicated Windows
Function App, inspect the resulting site configuration, and invoke a function
that checks `Directory.Exists("/mounts/data")`. A failure would confirm the
Functions-specific limitation; a success would establish runtime behavior for
that SKU and region but would still warrant Microsoft support confirmation.

## Runtime and implementation recommendation

### Runtime choice

Use C# with the .NET isolated worker model. Functions runtime 4.x supports
.NET 10, .NET 9, and .NET 8 in isolated mode as of the research date. The
in-process model reaches end of support on 2026-11-10, so it isn't appropriate
for new work.

.NET 10 is the current LTS-oriented choice on the research date. If installed
Core Tools v4 still describes `net10.0` as preview, use the newest Core Tools
release or target `net8.0` for the first build, then verify the hosted stack
before moving to .NET 10. The Azure Functions documentation itself lists
.NET 10 as supported on Functions 4.x.

The basic project shape is:

```text
src/
  AzureFunctionWithSmb.csproj
  Program.cs
  WriteFile.cs
  host.json
  local.settings.json        # local only; exclude from source control
infra/
  main.bicep
```

Required packages for the minimal implementation are:

```powershell
dotnet add package Microsoft.Azure.Functions.Worker
dotnet add package Microsoft.Azure.Functions.Worker.Sdk
dotnet add package Microsoft.Azure.Functions.Worker.Extensions.Http
dotnet add package Azure.Storage.Files.Shares
```

Add `Azure.Identity` only for the managed-identity variant.

### HTTP and write behavior

Use a `POST /api/files` function with `AuthorizationLevel.Function`. Accept a
small JSON body such as:

```json
{
  "fileName": "proof.txt",
  "content": "written by Azure Functions"
}
```

Validate that `fileName` is nonempty and equals `Path.GetFileName(fileName)`.
This prevents path traversal and keeps the POC at the share root. Convert the
content to UTF-8 bytes, then use a reusable `ShareClient` to obtain a
`ShareFileClient`. Create the file at its final size and upload the byte range:

```csharp
var fileClient = shareClient.GetRootDirectoryClient().GetFileClient(fileName);
await fileClient.CreateAsync(content.Length, cancellationToken: cancellationToken);

using var stream = new MemoryStream(content, writable: false);
await fileClient.UploadRangeAsync(
    new HttpRange(0, content.Length),
    stream,
    cancellationToken: cancellationToken);
```

Return HTTP 201 with the share name, file name, byte count, and Azure request
ID. Never return the storage key or connection string. Log the same nonsensitive
metadata. Return 400 for malformed requests, 409 if overwrite is intentionally
disabled, and a generic 502 or 500 with a correlation ID for storage failures.

Register a singleton `ShareClient` in `Program.cs` or cache one in a singleton
service. Azure SDK clients are thread-safe; reusing them avoids connection
churn on Consumption instances.

### Managed-identity FileREST variant

OAuth over FileREST supports managed identities and Azure Files data operations
with REST API 2022-11-02 or later. The SDK client must set
`ShareTokenIntent.Backup`, which supplies the required request intent. Assign
the Function App identity `Storage File Data Privileged Contributor`, role ID
`69566ab7-960f-475b-8e7c-b3118f30c6bd`, and use
`DefaultAzureCredential` with the file endpoint.

```csharp
var options = new ShareClientOptions
{
    ShareTokenIntent = ShareTokenIntent.Backup
};

var serviceClient = new ShareServiceClient(
    new Uri($"https://{accountName}.file.core.windows.net"),
    new DefaultAzureCredential(),
    options);
```

This role bypasses file and directory ACLs for the privileged FileREST use
case. It is different from `Storage File Data SMB Share Contributor`, role ID
`0c867c2a-1d8c-454a-a3db-ab2ea1bdc8bb`, which is an SMB share-level role.

For a fully keyless target share, use separate host and data storage accounts.
Windows Consumption still needs a key-backed Azure Files content share, while
the data account can disable shared-key access and grant the Function App
identity the privileged FileREST role.

## Bicep resource patterns

### Minimal shared-key POC

The following pattern is intentionally compact. It uses one StorageV2 account
for both Functions host storage and the target SMB-capable share. A production
design should separate host storage from application data.

```bicep
@description('Globally unique Function App name.')
param functionAppName string

@description('Globally unique lowercase storage account name.')
param storageAccountName string

param location string = resourceGroup().location
param targetShareName string = 'poc-data'

var contentShareName = toLower(take('${functionAppName}-content', 63))
var storageConnectionString = 'DefaultEndpointsProtocol=https;AccountName=${storage.name};EndpointSuffix=${environment().suffixes.storage};AccountKey=${storage.listKeys().keys[0].value}'

resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageAccountName
  location: location
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS'
  }
  properties: {
    allowBlobPublicAccess: false
    allowSharedKeyAccess: true
    defaultToOAuthAuthentication: false
    minimumTlsVersion: 'TLS1_2'
    publicNetworkAccess: 'Enabled'
    supportsHttpsTrafficOnly: true
  }
}

resource fileService 'Microsoft.Storage/storageAccounts/fileServices@2023-05-01' = {
  parent: storage
  name: 'default'
  properties: {
    protocolSettings: {
      smb: {
        versions: 'SMB3.0;SMB3.1.1'
        channelEncryption: 'AES-128-GCM;AES-256-GCM'
      }
    }
  }
}

resource targetShare 'Microsoft.Storage/storageAccounts/fileServices/shares@2023-05-01' = {
  parent: fileService
  name: targetShareName
  properties: {
    accessTier: 'TransactionOptimized'
    enabledProtocols: 'SMB'
    shareQuota: 100
  }
}

resource contentShare 'Microsoft.Storage/storageAccounts/fileServices/shares@2023-05-01' = {
  parent: fileService
  name: contentShareName
  properties: {
    accessTier: 'TransactionOptimized'
    enabledProtocols: 'SMB'
    shareQuota: 1
  }
}

resource plan 'Microsoft.Web/serverfarms@2024-04-01' = {
  name: '${functionAppName}-plan'
  location: location
  kind: 'functionapp'
  sku: {
    name: 'Y1'
    tier: 'Dynamic'
    size: 'Y1'
    family: 'Y'
    capacity: 0
  }
  properties: {
    computeMode: 'Dynamic'
  }
}

resource functionApp 'Microsoft.Web/sites@2024-04-01' = {
  name: functionAppName
  location: location
  kind: 'functionapp'
  httpsOnly: true
  properties: {
    publicNetworkAccess: 'Enabled'
    serverFarmId: plan.id
    siteConfig: {
      ftpsState: 'Disabled'
      minTlsVersion: '1.2'
      netFrameworkVersion: 'v10.0'
      use32BitWorkerProcess: false
      appSettings: [
        {
          name: 'AzureWebJobsStorage'
          value: storageConnectionString
        }
        {
          name: 'WEBSITE_CONTENTAZUREFILECONNECTIONSTRING'
          value: storageConnectionString
        }
        {
          name: 'WEBSITE_CONTENTSHARE'
          value: contentShareName
        }
        {
          name: 'FUNCTIONS_EXTENSION_VERSION'
          value: '~4'
        }
        {
          name: 'FUNCTIONS_WORKER_RUNTIME'
          value: 'dotnet-isolated'
        }
        {
          name: 'WEBSITE_USE_PLACEHOLDER_DOTNETISOLATED'
          value: '1'
        }
        {
          name: 'WEBSITE_RUN_FROM_PACKAGE'
          value: '1'
        }
        {
          name: 'TargetFilesConnection'
          value: storageConnectionString
        }
        {
          name: 'TargetFilesShareName'
          value: targetShareName
        }
      ]
    }
  }
  dependsOn: [
    contentShare
    targetShare
  ]
}

output functionAppName string = functionApp.name
output functionAppHostName string = functionApp.properties.defaultHostName
output storageAccountName string = storage.name
output targetShareName string = targetShare.name
```

The explicit symbolic references establish these dependencies:

1. The file service depends on the storage account.
2. Both shares depend on the file service.
3. The Function App depends on the plan through `plan.id` and the storage
   account through `listKeys()`.
4. The explicit `dependsOn` ensures both shares exist before Function App
   content-share validation starts.

`listKeys()` places the secret into the Function App configuration without
printing it as a deployment output. The deployment principal must have
`Microsoft.Storage/storageAccounts/listKeys/action`.

### Premium and Dedicated substitutions

For Windows Elastic Premium, replace the plan with:

```bicep
resource plan 'Microsoft.Web/serverfarms@2024-04-01' = {
  name: '${functionAppName}-plan'
  location: location
  kind: 'elastic'
  sku: {
    name: 'EP1'
    tier: 'ElasticPremium'
    family: 'EP'
  }
  properties: {
    maximumElasticWorkerCount: 20
  }
}
```

Premium still uses `WEBSITE_CONTENTAZUREFILECONNECTIONSTRING` and
`WEBSITE_CONTENTSHARE`. For Windows Dedicated, use an `S1` plan and set
`siteConfig.alwaysOn` to `true`. Dedicated doesn't require the two content
share settings, although `AzureWebJobsStorage` remains required.

### Optional Application Insights

Application Insights isn't required for the Function App to run. It is useful
for durable test evidence. The current workspace-based resource pattern adds a
Log Analytics workspace and references its resource ID:

```bicep
resource logs 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: '${functionAppName}-logs'
  location: location
  properties: {
    retentionInDays: 30
    sku: {
      name: 'PerGB2018'
    }
  }
}

resource insights 'Microsoft.Insights/components@2020-02-02' = {
  name: '${functionAppName}-insights'
  location: location
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logs.id
  }
}
```

Add `APPLICATIONINSIGHTS_CONNECTION_STRING` with
`insights.properties.ConnectionString` to the app settings. This creates an
implicit dependency on Application Insights.

### Managed-identity FileREST Bicep delta

Enable a system identity on the Function App, pass only the account and share
names to code, and assign the privileged contributor role:

```bicep
var privilegedContributorRoleId = subscriptionResourceId(
  'Microsoft.Authorization/roleDefinitions',
  '69566ab7-960f-475b-8e7c-b3118f30c6bd'
)

resource functionApp 'Microsoft.Web/sites@2024-04-01' = {
  name: functionAppName
  location: location
  kind: 'functionapp'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    // Existing plan, runtime, host-storage, and app settings omitted.
  }
}

resource filesRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(dataStorage.id, functionApp.id, privilegedContributorRoleId)
  scope: dataStorage
  properties: {
    principalId: functionApp.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: privilegedContributorRoleId
  }
}
```

Use a second `dataStorage` account if its shared-key access is to be disabled.
RBAC propagation can take several minutes after deployment, so the first
invocation should retry transient 403 responses with bounded backoff.

## Security and networking constraints

### POC simplifications

The minimum demonstrator may use a public storage endpoint, shared key,
Standard LRS, and function-key HTTP authorization. These choices reduce Bicep
and networking complexity but are not the production target.

Apply these minimum controls even in the POC:

* Keep HTTPS-only and TLS 1.2 enabled.
* Disable blob public access and FTP/FTPS.
* Keep the HTTP trigger at `AuthorizationLevel.Function`, not anonymous.
* Never commit `local.settings.json` or output storage keys.
* Use a unique storage account for disposable test data where practical.
* Validate `fileName`, bound request size, and avoid caller-controlled paths.
* Return a correlation ID instead of storage exception internals.

### Port 445 and private networking

SMB uses outbound TCP 445. Many organizations and ISPs block it. SMB 3.x with
encryption can use the public Azure Files endpoint, but storage firewalls,
service endpoints, private endpoints, DNS, and route configuration still
govern reachability. `Test-NetConnection <account>.file.core.windows.net -Port
445` should produce `TcpTestSucceeded: True` for an SMB client.

FileREST uses HTTPS 443 and doesn't depend on TCP 445. This is a major reason
to prefer the SDK for a Windows Function App. A storage private endpoint still
requires a Function plan with outbound VNet integration. Windows Consumption
doesn't support outbound VNet integration, so use Premium or Dedicated for a
private data endpoint. Configure the `file` private endpoint, the
`privatelink.file.core.windows.net` private DNS zone, VNet integration, and
route settings together.

### Identity and keys

Three identity concepts must not be conflated:

* Traditional identity-based SMB uses AD DS, Microsoft Entra Domain Services,
  or Microsoft Entra Kerberos and Kerberos tickets. It has client-join and
  directory prerequisites that are excessive for this POC.
* OAuth over FileREST works with a Function App managed identity and the
  privileged reader or contributor roles. It doesn't create an SMB mount.
* Newer resource schemas expose managed-identity OAuth over SMB and the
  `Storage File Data SMB MI Admin` role. This doesn't establish that Windows
  Functions custom mounts support that mechanism. Treat it as follow-up
  research, not a baseline dependency.

Shared key grants broad access to the storage account. The minimal Bicep puts
it in encrypted Function App settings, but anyone who can read app settings or
list storage keys can recover it. The next security iteration should use a
separate data account with FileREST OAuth and managed identity.

## Test strategy and expected evidence

### Infrastructure validation

Run from the repository root after `infra/main.bicep` exists:

```powershell
az bicep build --file infra/main.bicep
az deployment group what-if --resource-group <resource-group> --template-file infra/main.bicep --parameters functionAppName=<app-name> storageAccountName=<storage-name>
az deployment group create --resource-group <resource-group> --template-file infra/main.bicep --parameters functionAppName=<app-name> storageAccountName=<storage-name>
```

Expected evidence:

* Bicep compilation succeeds without warnings that affect deployment.
* What-if shows one StorageV2 account, two file shares, one `Y1` plan, and one
  Windows Function App.
* Deployment returns `provisioningState: Succeeded` and the expected outputs.
* `az storage share-rm show` confirms the target share exists and is SMB.

### Local behavior test

Local Functions still needs host storage. Use Azurite for
`AzureWebJobsStorage=UseDevelopmentStorage=true`, but point
`TargetFilesConnection` to the deployed Azure storage account because Azurite
doesn't emulate Azure Files.

```powershell
func start
```

In a second terminal:

```powershell
$body = @{
  fileName = 'local-proof.txt'
  content = 'written by the local Functions host'
} | ConvertTo-Json

Invoke-RestMethod `
  -Method Post `
  -Uri 'http://localhost:7071/api/files' `
  -ContentType 'application/json' `
  -Body $body
```

Expected evidence:

* The function returns 201 and reports the exact file name and UTF-8 byte
  count.
* The Core Tools log contains one successful invocation and nonsensitive
  target metadata.
* Azure Storage Explorer, the portal, or Azure CLI shows
  `local-proof.txt` in the target share with matching content.
* A request with `../escape.txt` returns 400 and creates no file.
* Removing or corrupting `TargetFilesConnection` produces a controlled error
  with a correlation ID and no secret in the response or logs.

### Deployed end-to-end test

Publish the project after Bicep succeeds:

```powershell
func azure functionapp publish <app-name>
func azure functionapp list-functions <app-name> --show-keys
```

Call the returned endpoint with a unique file name:

```powershell
$fileName = "deployed-$([DateTimeOffset]::UtcNow.ToUnixTimeSeconds()).txt"
$body = @{
  fileName = $fileName
  content = 'written by the deployed Windows Function App'
} | ConvertTo-Json

$result = Invoke-RestMethod `
  -Method Post `
  -Uri 'https://<app-host>/api/files?code=<function-key>' `
  -ContentType 'application/json' `
  -Body $body
```

Expected evidence should include all of the following:

1. The HTTP response is 201 and contains the unique file name, byte count,
   target share, and correlation ID.
2. The same file is visible through the Azure portal or Storage Explorer.
3. Downloading or viewing the file yields the exact request content.
4. Application Insights or log streaming records a successful invocation
   with the same correlation ID.
5. A second call using the same name demonstrates the chosen overwrite or
   conflict policy.

For identity-based FileREST verification, use Azure CLI with
`--auth-mode login --backup-intent` after granting the tester the privileged
contributor or reader role. Allow time for RBAC propagation.

### Protocol-specific SMB evidence

The preceding tests prove that the Windows Function wrote to an Azure file
share that supports SMB. They do not prove that the Function App used SMB. To
prove interoperability, separately mount the share from a Windows client and
read the file:

```powershell
Test-NetConnection '<storage-account>.file.core.windows.net' -Port 445
Get-Content '\\<storage-account>.file.core.windows.net\<share-name>\<file-name>'
```

For shared-key SMB, establish credentials with the portal-provided connect
script or `cmdkey`/`net use` under the same Windows user context. Expected
evidence is `TcpTestSucceeded: True` and exact content. This proves that the
FileREST-created object is available over SMB, not that the Function used SMB.

## Alternatives evaluated

### Windows App Service web app

This is the strongest alternative when a Windows filesystem mount is mandatory.
Microsoft explicitly documents Azure Files mounts for Windows code web apps,
including read/write access and `/mounts/<path-name>`. A minimal ASP.NET Core
HTTP endpoint could write through `System.IO` to the mounted path. The tradeoff
is that it isn't an Azure Function App.

### Linux Function App with custom mount

This is the supported Functions mount path. Use Premium or Dedicated because
custom mounts aren't supported on Consumption. It changes the operating-system
requirement but preserves the Functions programming model and provides real
filesystem semantics backed by Azure Files.

### Direct UNC from Windows Functions

This most literally exercises SMB, but it couples function code to Windows
credential-session behavior, TCP 445, storage keys or directory integration,
and sandbox behavior. Mapped drives are user-scoped, and services running under
a different identity don't see them. The Microsoft troubleshooting guidance
prefers a full UNC path over a mapped drive for services, but doesn't make UNC
credential establishment a supported Functions pattern. Reject for the
baseline.

### Azure Blob Storage

Blob Storage is the natural serverless object-store alternative and has mature
Functions bindings and managed-identity support. Reject only because the user
specifically needs an SMB-compatible share. It remains preferable if consumers
don't actually require SMB or filesystem semantics.

### PowerShell Function

PowerShell can produce a smaller-looking handler, but direct SMB still has the
same session and port constraints. Using Az.Storage or SDK assemblies also adds
managed-dependency and startup concerns. C# isolated provides a clearer,
strongly typed SDK path and easier client reuse.

## Authoring requirements

The primary research document must follow these applicable rules:

* Begin with YAML frontmatter as the first content.
* Include at least `title` and `description`; use an ISO `ms.date`.
* Omit an H1 when frontmatter contains `title`; begin content at H2.
* Increase heading levels one level at a time and surround headings with blank
  lines.
* Use `*` consistently for unordered lists and punctuate complete-sentence
  bullets.
* Give every fenced code block a language and surround it with blank lines.
* Use linked or angle-bracket URLs rather than bare URLs.
* Use plain ASCII punctuation, avoid em dashes, and end with one newline.
* Avoid bold-prefix list items, filler, unsupported claims, and self-referential
  prose.
* Use plain-text workspace-relative paths inside `.copilot-tracking/` rather
  than Markdown links because these artifacts are consumed by agents.

No prompt artifact is being authored, so the prompt-builder instruction doesn't
apply. If later work creates `.prompt.md`, `.agent.md`, `.instructions.md`, or
`SKILL.md` files, the prompt-builder instructions must be loaded and followed.

## Gaps and clarifying questions

The following points require product testing or user intent rather than more
document review:

* Does "writes data to an SMB share" require SMB as the wire protocol from the
  Function App, or is writing to an Azure Files share through FileREST valid?
* Is Windows mandatory because of a real dependency, or only an initial design
  preference? Linux Premium is the documented Functions custom-mount route.
* Which Azure region and subscription will host the POC? Windows Consumption,
  .NET stack availability, naming, and quota should be validated there.
* Does organizational policy permit shared keys and public storage endpoints
  for a disposable POC?
* Does the newest managed-identity-over-SMB capability support an App Service
  or Functions mount in the target region and SKU? The storage schema and RBAC
  role exist, but Function-host integration evidence wasn't found.

Recommended follow-up research and validation:

* Build a disposable spike that applies `siteConfig.azureStorageAccounts` to a
  Windows Dedicated Function App and records deployment and runtime results.
* Confirm Windows Function support for managed-identity OAuth over SMB with
  Microsoft support or current App Service release notes before designing
  around `Storage File Data SMB MI Admin`.
* Validate the final Bicep with the target subscription's Azure Policy and
  regional SKU availability.
* Compare the shared-key and managed-identity FileREST variants after measuring
  RBAC propagation and cold-start behavior.

## Sources

All Microsoft Learn pages were accessed on 2026-08-05. Dates below are the
document dates or latest update dates returned by Microsoft Learn.

* [Azure Functions Scale and Hosting](https://learn.microsoft.com/en-us/azure/azure-functions/functions-scale), updated 2026-06-02
* [Storage considerations for Azure Functions](https://learn.microsoft.com/en-us/azure/azure-functions/storage-considerations), dated 2026-01-20 and updated 2026-07-21
* [App settings reference for Azure Functions](https://learn.microsoft.com/en-us/azure/azure-functions/functions-app-settings), dated 2025-12-22 and updated 2026-07-21
* [Automate function app resource deployment to Azure](https://learn.microsoft.com/en-us/azure/azure-functions/functions-infrastructure-as-code), dated 2026-05-15 and updated 2026-07-21
* [Mount Azure Storage as a Local Share](https://learn.microsoft.com/en-us/azure/app-service/configure-connect-to-azure-storage), dated 2026-02-09
* [Networking Considerations for Azure Files](https://learn.microsoft.com/en-us/azure/storage/files/storage-files-networking-overview), dated 2026-04-16 and updated 2026-07-15
* [Troubleshoot Azure Files SMB connectivity](https://learn.microsoft.com/en-us/troubleshoot/azure/azure-storage/files/connectivity/files-troubleshoot-smb-connectivity), dated 2026-05-29
* [Overview of Azure Files identity-based authentication](https://learn.microsoft.com/en-us/azure/storage/files/storage-files-active-directory-overview), dated 2026-04-06 and updated 2026-07-22
* [Enable access to Azure file shares using OAuth over REST](https://learn.microsoft.com/en-us/azure/storage/files/authorize-oauth-rest), dated 2026-02-27 and updated 2026-07-20
* [Azure Storage File Shares client library for .NET](https://learn.microsoft.com/en-us/dotnet/api/overview/azure/storage.files.shares-readme), package documentation dated 2026-06-24 for `Azure.Storage.Files.Shares` 12.27.1
* [Guide for C# Azure Functions isolated worker](https://learn.microsoft.com/en-us/azure/azure-functions/dotnet-isolated-process-guide), dated 2026-02-24 and updated 2026-07-03
* [Azure Functions HTTP trigger](https://learn.microsoft.com/en-us/azure/azure-functions/functions-bindings-http-webhook-trigger), updated 2026-07-23
* [Develop Azure Functions locally by using Core Tools](https://learn.microsoft.com/en-us/azure/azure-functions/functions-run-local), dated 2026-05-29 and updated 2026-07-23
* [Azure Functions local runtime and tools reference](https://learn.microsoft.com/en-us/azure/azure-functions/functions-core-tools-reference), dated 2026-05-29 and updated 2026-06-16
* [Azure built-in roles for Storage](https://learn.microsoft.com/en-us/azure/role-based-access-control/built-in-roles/storage), dated 2026-07-01
* [Microsoft.Storage/storageAccounts Bicep reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.storage/storageaccounts), updated 2026-08-05
* [Microsoft.Storage fileServices Bicep reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.storage/storageaccounts/fileservices), updated 2026-07-20
* [Microsoft.Storage file shares Bicep reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.storage/storageaccounts/fileservices/shares), updated 2026-07-20
* [Microsoft.Web/serverfarms Bicep reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.web/serverfarms)
* [Microsoft.Web/sites Bicep reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.web/sites)
* [Microsoft.Authorization/roleAssignments Bicep reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.authorization/roleassignments), updated 2026-07-20
* [Microsoft.Insights/components Bicep reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.insights/components), updated 2026-08-05
* [Microsoft.OperationalInsights/workspaces Bicep reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.operationalinsights/workspaces), updated 2026-07-20
* [Deploy Bicep files with Azure CLI](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/deploy-cli), dated 2026-05-27 and updated 2026-06-02
