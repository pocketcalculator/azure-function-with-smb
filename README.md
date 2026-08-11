---
title: Windows Function and Azure Files proof of concept
description: Deploy and validate a keyless Windows Function that writes to private Azure Files through FileREST
ms.date: 2026-08-10
ms.topic: tutorial
---

## Architecture

This proof of concept runs a .NET 8 isolated Function on a Windows Dedicated
PremiumV4 P0v4 App Service plan. The Function uses its system-assigned identity to
write to a new West US 2 `poc-data` share through Azure Files FileREST over
HTTPS.
Storage public networking and Shared Key authorization remain disabled.

The Function does not mount the share, open a UNC path, or send SMB traffic.
The planned independent Windows verifier reads the same file over SMB through
the File private endpoint after its manual account, RBAC, client, and network
gates pass. Prior P0v4 create/delete history is advisory, not a readiness gate.
Technical readiness requires canonical partial-overlay Azure Validate evidence
and exactly one known positive Microsoft.Web `Total Regional VMs` quota entry.
Zero, negative, sentinel, duplicate, missing, malformed, contradictory, or
query-error telemetry fails closed. Human deployment authorization is an
orchestrator concern and is intentionally not represented by a script switch
or local approval file. See
[Architecture redesign](docs/architecture-redesign.md) for the original
deployment history, assessed alternatives, security model, cost, rollback, and
complete data flow.

### Proof status

| Flow | Protocol | Status |
|------|----------|--------|
| Client → Function (HTTP trigger) | HTTPS 443 · `x-functions-key` | ✅ Complete — HTTP 201 returned |
| Function → Azure Files write (FileREST) | FileREST HTTPS 443 · managed identity bearer | ✅ Complete — file written to `poc-data` |
| Independent verifier SMB read | SMB TCP 445 · managed-identity OAuth | ❌ Deferred — SMB OAuth not enabled; verifier identity and role not provisioned |
| Independent verifier hash check | SHA-256 comparison | ❌ Deferred — depends on SMB read above |

The SMB read and hash steps were intentionally deferred by user decision and are not currently authorized.

### Architecture diagram

```mermaid
flowchart TB
    subgraph CLIENT["Client"]
        C["Public HTTPS<br/>POST /api/files · x-functions-key"]
    end

    subgraph COMPUTE["Compute · West US 2 · rg-azfuncsmb-dev-westus2"]
        F["func-azfuncsmb-pcsz-wus2-260806<br/>Windows .NET 8 Isolated · P0v4 PremiumV4 cap 1<br/>System-assigned managed identity<br/>Public HTTPS + SCM ingress (POC trade-off)"]
    end

    subgraph NETWORK["VNet 10.40.0.0/24 · NSG on all subnets"]
        INT["Integration subnet 10.40.0.0/26"]
        PE["Private endpoint subnet 10.40.0.64/27"]
        VS["SMB verifier subnet 10.40.0.96/27"]
    end

    subgraph DATA["Storage · Standard_LRS · Shared Key disabled · Public disabled · TLS 1.2"]
        HOST["Host stafsmbhostwus2260806<br/>Private Blob / Queue / Table endpoints<br/>Identity-based AzureWebJobsStorage"]
        TARGET["Target stafsmbdatawus2260806 / poc-data<br/>Private File endpoint<br/>RBAC: Storage File Data Privileged Contributor<br/>at share scope (FileREST bearer)"]
    end

    subgraph MON["Monitoring"]
        AI["App Insights + Log Analytics<br/>appi-azfuncsmb-dev-westus2"]
    end

    C -- "HTTPS 443 · Function key auth — ✅ HTTP 201 proven" --> F
    F --> INT
    INT -- "FileREST HTTPS 443 · managed identity bearer — ✅ write proven" --> TARGET
    INT -- "identity-based host storage" --> HOST
    PE -. "private endpoints + four private DNS zones" .-> HOST
    PE -. "private endpoints + four private DNS zones" .-> TARGET
    F -- "telemetry" --> AI
    VS -. "SMB TCP 445 — ❌ deferred: OAuth not enabled, verifier not provisioned" .-> TARGET
```

```text
Public HTTPS client
  -> Function endpoint with x-functions-key
     -> Windows Function on Dedicated PremiumV4 P0v4
        -> VNet integration
           -> Azure Files FileREST over HTTPS 443
              -> private File endpoint -> poc-data

Independent identity-authenticated Windows verifier
  -> AzFilesSmbMIClient -> private File endpoint
     -> SMB 3.x over TCP 445 -> poc-data

Authorized post-deployment SMB gate
  -> az storage account update --enable-smb-oauth true
  -> verify smbOAuthSettings.isSmbOAuthEnabled=true
  -> supply smbVerifierPrincipalId
  -> conditional share-scoped SMB MI Admin RBAC
```

## Current deployment status

The authorized partial-resume overlay deployment (`windows-files-p0v4-partial-resume-validation`)
succeeded at `2026-08-07T21:19:00.822483Z`. The Function App
`func-azfuncsmb-pcsz-wus2-260806` is Running with system-assigned identity and
all four required RBAC roles live. The resource-group `lock-azfuncsmb-protect`
`CanNotDelete` lock remains intact.

The package (SHA-256 `70B9BAEE2C4A3C03F27B36FB1931A5B322851762A7723A3644DE09A1118278FD`)
was published via Entra-authenticated ZipDeploy at `2026-08-07T21:31:41Z` with
SCM basic credentials disabled. `WriteFile` was discovered and a POST to
`https://func-azfuncsmb-pcsz-wus2-260806.azurewebsites.net/api/files` returned
HTTP 201 (correlationId `792e4035-d155-4107-99fd-55b9dd7d3073`, 71 bytes,
share `poc-data`). All six deployed negative cases (duplicate 409, malformed
JSON 400, traversal 400, rooted path 400, missing field 400, oversized 413)
passed. Telemetry contains only safe metadata; no credential or content
exposure was detected.

The File private endpoint allows Function-to-storage FileREST over HTTPS 443
through the VNet. Direct FileREST download from outside the VNet is blocked by
`publicNetworkAccess=Disabled`, which is the expected private design. The SMB
gate requires separate authorization per section 21.5 of the deployment plan.

## Prerequisites

Install:

* .NET 8 SDK
* Azure Functions Core Tools v4
* Azure CLI with Bicep support
* PowerShell 7
* A ZIP utility available through `Compress-Archive`
* Azurite for local Functions host storage

Prepare an Azure environment with:

* The approved subscription; the West resource group already exists from the
  consumed first attempt and is protected by `lock-azfuncsmb-protect`
* Permission to validate deployments and create the resources in
  `infra/partial-resume.bicep`
* Permission to create role assignments
* `Microsoft.Network`, `Microsoft.Compute`, and `Microsoft.Quota` registered
  (registration was completed under prior explicit authorization)
* Exactly one strict Microsoft.Web `Total Regional VMs` entry with integer
  `currentValue >= 0`, integer `limit > 0`, and `currentValue < limit`
* Non-overlapping `10.40.0.0/24` address space, including the locked
  integration, private-endpoint, and verifier subnets
* Policy compatibility for private endpoints, private DNS, public Function and
  SCM ingress, disabled storage Shared Key, and disabled storage public access
* A deployment identity that can use Microsoft Entra authentication with the
  public SCM endpoint
* A supported nondomain-joined Windows VM or client for SMB verification
* `AzFilesSmbMIClient` installed on the verifier
* Private DNS, File private endpoint reachability, and outbound TCP 445 from
  the verifier
* A dedicated verifier managed-identity principal ID

> [!IMPORTANT]
> The West deployment creates `stafsmbdatawus2260806`, file service `default`,
> and share `poc-data`. It has no dependency on the former East target.

## Configuration contract

The deployed Function uses these nonsecret storage settings:

```text
TargetFilesShareUri=https://stafsmbdatawus2260806.file.core.windows.net/poc-data
AzureWebJobsStorage__blobServiceUri=https://stafsmbhostwus2260806.blob.core.windows.net
AzureWebJobsStorage__queueServiceUri=https://stafsmbhostwus2260806.queue.core.windows.net
AzureWebJobsStorage__tableServiceUri=https://stafsmbhostwus2260806.table.core.windows.net
AzureWebJobsStorage__credential=managedidentity
APPLICATIONINSIGHTS_CONNECTION_STRING=<nonsecret-component-connection-string>
APPLICATIONINSIGHTS_AUTHENTICATION_STRING=Authorization=AAD
FUNCTIONS_EXTENSION_VERSION=~4
FUNCTIONS_WORKER_RUNTIME=dotnet-isolated
WEBSITE_RUN_FROM_PACKAGE=1
WEBSITE_USE_PLACEHOLDER_DOTNETISOLATED=1
```

The deployment can also set the Application Insights connection and
authentication settings defined in the locked implementation contract.
The application continues to emit standard `ILogger` telemetry through
Application Insights. No OpenTelemetry-specific application setting remains.

Do not add any of these obsolete settings or mechanisms:

* `AzureWebJobsStorage` connection strings
* `WEBSITE_CONTENTAZUREFILECONNECTIONSTRING`
* `WEBSITE_CONTENTSHARE`
* `TargetFilesConnection`
* `TargetFilesShareName`
* Storage keys, SAS values, `listKeys`, or `privatelink` hostnames

## Set operator variables

Use placeholders only in the current PowerShell process. Do not put tokens,
keys, connection strings, or function keys in tracked files or command-line
URLs.

```powershell
$subscriptionId = 'f941228c-d6df-4b2f-93e0-2221773d2ba1'
$resourceGroup = 'rg-azfuncsmb-dev-westus2'
$location = 'westus2'
$functionAppName = 'func-azfuncsmb-pcsz-wus2-260806'
$hostStorageAccountName = 'stafsmbhostwus2260806'
$targetStorageAccountName = 'stafsmbdatawus2260806'
$targetShareName = 'poc-data'

$repositoryRootText = (& git rev-parse --show-toplevel).Trim()
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($repositoryRootText)) {
  throw 'The repository root could not be resolved.'
}

$repositoryRoot = (Resolve-Path -LiteralPath $repositoryRootText).Path
$currentLocation = (Resolve-Path -LiteralPath $PWD.Path).Path
if (-not [IO.Path]::IsPathFullyQualified($repositoryRoot) -or
    -not [string]::Equals(
      $repositoryRoot,
      $currentLocation,
      [StringComparison]::OrdinalIgnoreCase) -or
    -not (Test-Path -LiteralPath (Join-Path $repositoryRoot 'infra\main.bicep'))) {
  throw 'Run this workflow from the validated repository root.'
}

$parameterFile = Join-Path $repositoryRoot '.azure\validation.parameters.json'
$validationBundleDirectory =
  Join-Path $repositoryRoot '.transient\azure-validate'
$packagePath =
  Join-Path $validationBundleDirectory 'function-package.zip'
$validationProofPath =
  Join-Path $repositoryRoot '.azure\validation-proof.json'
$validationBundleCreatedByWorkflow = $false
$validationProofCreatedByWorkflow = $false
$localSettingsCreatedByWorkflow = $false
$proofFileCreatedByWorkflow = $false
$proofRunDirectoryCreatedByWorkflow = $false
$proofRootCreatedByWorkflow = $false
$mappingCreatedByWorkflow = $false

az account set --subscription $subscriptionId
$contextSubscription = az account show --query id --output tsv
if ($contextSubscription -ne $subscriptionId) {
  throw 'Azure CLI subscription context does not match the requested subscription.'
}
```

Use the tracked canonical `.azure\validation.parameters.json`. It contains
only wrapper-safe values accepted by `infra/main.subscription.bicep`:
`location`, `resourceGroupName`, `tags`, and optional
`smbVerifierPrincipalId`. The wrapper passes these values to
`infra/main.bicep`, whose remaining locked West names use the defaults below.

```json
{
  "$schema": "https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#",
  "contentVersion": "1.0.0.0",
  "parameters": {
    "location": {
      "value": "westus2"
    },
    "resourceGroupName": {
      "value": "rg-azfuncsmb-dev-westus2"
    },
    "tags": {
      "value": {}
    }
  }
}
```

The current Bicep parameters are:

| Parameter                              | Default or required value                  |
|----------------------------------------|--------------------------------------------|
| `location`                             | `westus2`                                  |
| `tags`                                 | Empty object unless approved tags apply    |
| `functionAppName`                      | `func-azfuncsmb-pcsz-wus2-260806`          |
| `hostingPlanName`                      | `func-azfuncsmb-pcsz-wus2-260806-plan`     |
| `hostStorageAccountName`               | `stafsmbhostwus2260806`                    |
| `targetStorageAccountName`             | `stafsmbdatawus2260806`                    |
| `targetShareName`                      | `poc-data`                                 |
| `smbVerifierPrincipalId`               | Optional nullable 36-character object ID   |
| `virtualNetworkName`                   | `vnet-azfuncsmb-dev-westus2`               |
| `virtualNetworkAddressPrefix`          | `10.40.0.0/24`                             |
| `integrationSubnetName`                | `snet-functions-integration`               |
| `integrationSubnetAddressPrefix`       | `10.40.0.0/26`                             |
| `privateEndpointSubnetName`            | `snet-private-endpoints`                   |
| `privateEndpointSubnetAddressPrefix`   | `10.40.0.64/27`                            |
| `verifierSubnetName`                   | `snet-smb-verifier`                        |
| `verifierSubnetAddressPrefix`          | `10.40.0.96/27`                            |
| `logAnalyticsWorkspaceName`            | `log-azfuncsmb-dev-westus2`                |
| `applicationInsightsName`              | `appi-azfuncsmb-dev-westus2`               |

The subscription-scope wrapper supplies
`resourceGroupName=rg-azfuncsmb-dev-westus2`.
The hosting SKU is locked in IaC as `P0v4` with tier `PremiumV4`, capacity 1;
it is not an operator parameter.

Set `smbVerifierPrincipalId` only when a dedicated verifier principal is ready.
When supplied, Bicep conditionally creates a deterministic, share-scoped
`Storage File Data SMB MI Admin` assignment. The template emits no verifier
role when the parameter is omitted. SMB use still waits for the deployed target
account's separately authorized manual OAuth gate.

The West baseline creates 35 resources: plan/app/config and publishing
policies, VNet and three subnets, four private DNS zones and links, four private
endpoints and zone groups, two storage accounts plus target file service/share,
monitoring, and four Function role assignments. Supplying
`smbVerifierPrincipalId` adds the conditional thirty-sixth resource.

> [!NOTE]
> The 35-resource count includes ARM symbols, sub-resources, and RBAC
> assignments that the deployment tracks but that `az resource list` does not
> surface. A top-level `az resource list --resource-group rg-azfuncsmb-dev-westus2`
> will return fewer entries; that is expected and does not indicate missing
> resources.

The compiled subscription wrapper has three symbols: the target resource
group, protection deployment module, and application deployment module. After
the resource group is created, the protection module creates one inherited
resource-group `CanNotDelete` lock before the application module starts. This
protects resources retained by a partial application-deployment failure while
permitting normal create and update operations. The wrapper emits secret-free
lock name/ID, target storage ID, VNet ID, Function name, and Function principal
ID outputs.

The Function and SCM HTTPS endpoints are intentionally public for this POC.
This is accepted network exposure, not network restriction. Function
authorization and `x-functions-key` protect the Function endpoint. Microsoft
Entra deployment authentication protects SCM; FTP and SCM basic publishing
credentials are disabled. Storage data-plane endpoints remain private-only.

## Validate locally

Run the local-safe checks from the repository root:

```powershell
.\scripts\Invoke-RedesignValidation.ps1
```

The validation script runs the repository's Bicep, .NET, runtime contract, and
static redesign checks. The underlying build commands are:

```powershell
az bicep build --file infra/main.bicep
az bicep lint --file infra/main.bicep
az bicep build --file infra/main.subscription.bicep
az bicep lint --file infra/main.subscription.bicep
dotnet restore src/AzureFunctionWithSmb.csproj
dotnet build src/AzureFunctionWithSmb.csproj --configuration Release --no-restore
dotnet publish src/AzureFunctionWithSmb.csproj --configuration Release --no-build
```

The redesigned Bicep output must contain no connection strings, keys, SAS
values, `listKeys`, public storage access, or Functions Azure Files content
share settings.

## Run locally

Azurite can provide local `AzureWebJobsStorage`, but it does not emulate Azure
Files or private endpoints. Local FileREST testing requires:

* An Azure developer sign-in supported by the explicit local credential chain
* Equivalent data-plane RBAC on a nonproduction test share
* Network and DNS access to that share

Create ignored `src\local.settings.json` only if it does not already exist:

```powershell
$localSettingsPath = Join-Path $repositoryRoot 'src\local.settings.json'
$localSettingsExamplePath = Join-Path `
  $repositoryRoot `
  'src\local.settings.json.example'

if (Test-Path -LiteralPath $localSettingsPath) {
  throw 'src\local.settings.json already exists and is not owned by this workflow.'
}

Copy-Item `
  -LiteralPath $localSettingsExamplePath `
  -Destination $localSettingsPath `
  -ErrorAction Stop
$localSettingsCreatedByWorkflow = $true
```

Set the copied file to:

```json
{
  "IsEncrypted": false,
  "Values": {
    "AzureWebJobsStorage": "UseDevelopmentStorage=true",
    "AZURE_FUNCTIONS_ENVIRONMENT": "Development",
    "FUNCTIONS_WORKER_RUNTIME": "dotnet-isolated",
    "TargetFilesShareUri": "https://<test-storage-account>.file.core.windows.net/<test-share>"
  }
}
```

Start Azurite, sign in through the approved developer credential, and run:

```powershell
Push-Location src
try {
  func start
}
finally {
  Pop-Location
}
```

The cleanup workflow removes this file only when the current workflow created
it.

## HTTP contract

The `WriteFile` function accepts:

```http
POST /api/files
Content-Type: application/json
x-functions-key: <function-scoped-key>
```

```json
{
  "fileName": "proof.txt",
  "content": "text encoded as UTF-8"
}
```

Both fields are required strings. `fileName` must be one safe file name in the
share root. `content` may be empty and is limited to 65,536 UTF-8 encoded
bytes. A successful request returns HTTP 201:

```json
{
  "fileName": "proof.txt",
  "byteCount": 21,
  "shareName": "poc-data",
  "correlationId": "<functions-invocation-id>"
}
```

The controlled error contract remains:

| Condition                                                    | Status | Error code          |
|--------------------------------------------------------------|-------:|---------------------|
| Invalid JSON, fields, or file name                            |    400 | `invalid_request`   |
| Content above 65,536 UTF-8 bytes                              |    413 | `content_too_large` |
| Existing destination                                         |    409 | `file_exists`       |
| Credential, authorization, DNS, network, or storage failure   |    502 | `storage_failure`   |

## Plan the post-deployment SMB gate

Azure Files managed-identity SMB is generally available. The current Bicep
0.46.1 storage schema cannot express the target account's `smbOAuthSettings`,
so `infra/main.bicep` intentionally does not invent a property.

> [!CAUTION]
> Enabling SMB OAuth mutates the newly deployed West target account. Run this
> gate only after deployment succeeds and an authorized operator receives
> separate mutation approval.

Use the explicit subscription, West resource group, and deployed target
account:

```powershell
az account set --subscription $subscriptionId

az storage account update `
  --subscription $subscriptionId `
  --resource-group $resourceGroup `
  --name $targetStorageAccountName `
  --enable-smb-oauth true `
  --only-show-errors

$smbOAuthEnabled = az storage account show `
  --subscription $subscriptionId `
  --resource-group $resourceGroup `
  --name $targetStorageAccountName `
  --query 'smbOAuthSettings.isSmbOAuthEnabled' `
  --output tsv

if ($smbOAuthEnabled -ne 'true') {
  throw 'The West target account does not report SMB OAuth as enabled.'
}
```

This command uses Microsoft Entra authorization through Azure Resource Manager
and exposes no storage credential. Record only the account name, UTC timestamp,
command status, and verified Boolean property.

After this property reports `true`, confirm the dedicated verifier's
36-character principal ID was supplied as `smbVerifierPrincipalId`, or apply
the conditional Bicep role under separate authorization. Wait for the
share-scoped `Storage File Data SMB MI Admin` assignment to propagate before
configuring the verifier client.

## Distinguish readiness gates

These states are not interchangeable:

* **Repository ready:** local Bicep, build, tests, documentation, evidence, and
  independent reviews pass. This authorizes no Azure operation.
* **Partial overlay technically validated:** canonical artifacts, exact locked
  scope, exact live inventory, governance NSG identities/attachments, no
  active deployment or Network write, positive Microsoft.Web quota, stable
  pre/post inventory hashes, Provider validation, and the full what-if
  allowlist all pass.
* **Ready for deployment:** technical validation has passed, an independent
  review accepted the fresh proof, and Paul separately authorized a new
  attempt. The local script never asserts human authorization and always emits
  `ReadyForDeployment=false`.

Prior P0v4 create/delete history is advisory only. `0/0`, `-1/0`, all other
sentinels, duplicate identities, malformed data, exhausted quota, and query
failure are blocked.

## Validate the Azure deployment

> [!CAUTION]
> **This predeployment workflow has been consumed.** The partial-resume
> validation was run and the deployment succeeded. Do not rerun
> `Invoke-WestPartialResumeValidation.ps1` or any Azure Validate workflow
> against `rg-azfuncsmb-dev-westus2` without fresh technical validation,
> independently reviewed proof, and explicit authorization. The lock
> `lock-azfuncsmb-protect` remains live and the resource group is protected.

> [!CAUTION]
> The original subscription template would update the parent VNet and remove
> governance state. It is not a partial-resume deployment artifact. No retry is
> authorized.

Run the official Azure Validate workflow from the repository root. At its
`RunValidation` action, invoke the only partial-resume validation contract:

```powershell
pwsh -NoProfile -File .\scripts\Invoke-WestPartialResumeValidation.ps1
```

The helper accepts no arguments. It requires the official workflow status to
be exactly `AddValidationSteps`. It compiles
`infra/partial-resume.bicep`, publishes and packages the current application,
captures inventory before and after validation, runs resource-group Provider
validation and full-payload what-if, and atomically binds:

* `.transient\azure-validate-partial\partial-resume.json`
* `.azure\partial-resume.parameters.json`
* `.transient\azure-validate-partial\function-package.zip`
* both inventory snapshots
* `.azure\partial-resume-whatif.json`

The exact allowed result is nine Create, 25 unchanged Ignore, zero Modify,
zero Delete, and zero other changes. The ignored resources must be the exact
25-resource inventory; no parent VNet, existing subnet, NSG, storage, private
endpoint, DNS, plan, monitoring, or lock resource may be changed.

## Deploy and publish

> [!IMPORTANT]
> The partial-resume overlay deployment (`windows-files-p0v4-partial-resume-validation`)
> succeeded at `2026-08-07T21:19:00.822483Z`. The Function App is **Running**.
> HTTP trigger and FileREST proof are complete. The SMB read/hash proof remains
> deferred. **No further deployment or retry is authorized** without fresh
> technical validation, independently reviewed proof, and explicit authorization
> from Paul Sczurek.

The package (SHA-256 `70B9BAEE2C4A3C03F27B36FB1931A5B322851762A7723A3644DE09A1118278FD`)
was published via Entra-authenticated ZipDeploy with SCM basic credentials
disabled. The repository must not use `infra/main.subscription.bicep` to
resume this partial state without following the full partial-resume validation
contract again.

The following invoke, SMB, proof, role-removal, and cleanup sections are
operational reference. They are non-executable again without re-authorization.

> [!NOTE]
> This is a disposable, data-free, single-operator POC. Canonical evidence and
> hashes detect accidental drift and make the gate auditable, but a writer who
> controls the workspace can change both code and local evidence. That risk is
> explicitly accepted for this functional experiment; these controls are not
> a production authorization or tamper-resistance design.

Record only the package SHA-256, deployment ID or location, UTC timestamp, and
safe resource names. Do not record the bearer token. Confirm that SCM basic
publishing credentials are disabled and that the Function discovers
`WriteFile` after restart.

## Invoke the deployed Function

> [!NOTE]
> Opening `https://func-azfuncsmb-pcsz-wus2-260806.azurewebsites.net/api/files`
> in a browser sends an unauthenticated GET and returns the expected HTTP 404.
> That is correct behavior, not a failure. Valid invocation requires an
> authenticated `POST` with the `x-functions-key` header, as shown below.

Retrieve the function-scoped key into memory and send it in a header:

```powershell
$functionKey = $null
$headers = $null

try {
  $functionKey = az functionapp function keys list `
    --resource-group $resourceGroup `
    --name $functionAppName `
    --function-name WriteFile `
    --query default `
    --output tsv

  if ([string]::IsNullOrWhiteSpace($functionKey)) {
    throw 'The WriteFile function key was not returned.'
  }

  $deployedFileName =
    "deployed-$([DateTimeOffset]::UtcNow.ToUnixTimeSeconds()).txt"
  $expectedContent = 'written through identity-authenticated FileREST'
  $body = @{
    fileName = $deployedFileName
    content = $expectedContent
  } | ConvertTo-Json

  $headers = @{ 'x-functions-key' = $functionKey }
  $response = Invoke-RestMethod `
    -Method Post `
    -Uri "https://$functionAppName.azurewebsites.net/api/files" `
    -Headers $headers `
    -ContentType 'application/json' `
    -Body $body `
    -StatusCodeVariable statusCode

  if ($statusCode -ne 201) {
    throw "Expected HTTP 201, received HTTP $statusCode."
  }
}
finally {
  $headers = $null
  $functionKey = $null
  Remove-Variable functionKey, headers -ErrorAction Stop
}
```

Do not place the function key in the query string, logs, transcripts, or
evidence.

## Verify through independent SMB

Managed-identity SMB is GA, but the verifier is not ready until the manual
account gate, conditional RBAC assignment, RBAC propagation, and client setup
all pass.

The verifier must:

* Use a different, dedicated principal from the Function
* Run on a supported nondomain-joined Windows VM or client
* Supply that principal through `smbVerifierPrincipalId`
* Receive the conditionally created share-scoped
  `Storage File Data SMB MI Admin` role
* Install and initialize `AzFilesSmbMIClient` through its supported workflow
* Resolve the normal File service name through private DNS
* Reach the File private endpoint and outbound TCP 445

`Storage File Data SMB MI Admin` is broader than read-only, but it is the
current built-in role for this managed-identity SMB flow. Use a dedicated
identity and share scope. When parameterized, the assignment persists while
deployed; it is not PIM, eligible, time-bound, or automatically removed. Do not
use a storage key, SAS, connection string, or `cmdkey` storage credential.

Run the connectivity preflight from the approved Windows verifier:

```powershell
if (-not (Get-Module -ListAvailable -Name AzFilesSmbMIClient)) {
  throw 'AzFilesSmbMIClient is not installed on the verifier.'
}

Import-Module AzFilesSmbMIClient -ErrorAction Stop

$storageHost = "$targetStorageAccountName.file.core.windows.net"
$resolvedAddresses = [System.Net.Dns]::GetHostAddresses($storageHost)
$tcp445 = Test-NetConnection $storageHost -Port 445

if (-not $tcp445.TcpTestSucceeded) {
  throw 'TCP 445 is unavailable on the approved private path.'
}
```

Use the supported `AzFilesSmbMIClient` flow to refresh the verifier's
managed-identity SMB credentials for the normal File endpoint. The exact client
initialization must succeed before the following mapping step. Connect with
that approved identity and access only `poc-data`:

```powershell
$driveName = 'P'
$remotePath = "\\$storageHost\$targetShareName"
$proofRoot = Join-Path $repositoryRoot '.proof'
$proofRunDirectory = Join-Path $proofRoot $deploymentName
$smbCopyPath = Join-Path $proofRunDirectory 'smb-proof.txt'

$existingMapping = @(
  Get-SmbMapping -ErrorAction Stop |
    Where-Object LocalPath -EQ "$driveName`:"
)
if ($existingMapping.Count -gt 0) {
  throw "Drive $driveName`: already has an SMB mapping. Select another drive."
}

if (-not (Test-Path -LiteralPath $proofRoot)) {
  New-Item -ItemType Directory -Path $proofRoot -ErrorAction Stop | Out-Null
  $proofRootCreatedByWorkflow = $true
}

if (Test-Path -LiteralPath $proofRunDirectory) {
  throw 'The proof run directory already exists and is not workflow-owned.'
}

New-Item `
  -ItemType Directory `
  -Path $proofRunDirectory `
  -ErrorAction Stop |
  Out-Null
$proofRunDirectoryCreatedByWorkflow = $true

try {
  New-SmbMapping `
    -LocalPath "$driveName`:" `
    -RemotePath $remotePath `
    -Persistent $false `
    -ErrorAction Stop
  $mappingCreatedByWorkflow = $true

  if (Test-Path -LiteralPath $smbCopyPath) {
    throw 'The proof file already exists and is not workflow-owned.'
  }

  Copy-Item `
    -LiteralPath "$driveName`:\$deployedFileName" `
    -Destination $smbCopyPath `
    -ErrorAction Stop
  $proofFileCreatedByWorkflow = $true

  $expectedHash = [Convert]::ToHexString(
    [Security.Cryptography.SHA256]::HashData(
      [Text.Encoding]::UTF8.GetBytes($expectedContent)))
  $smbHash = (Get-FileHash -Algorithm SHA256 -Path $smbCopyPath).Hash

  if ($expectedHash -ne $smbHash) {
    throw 'Expected and SMB SHA-256 hashes do not match.'
  }
}
finally {
  if ($mappingCreatedByWorkflow) {
    Remove-SmbMapping `
      -LocalPath "$driveName`:" `
      -Force `
      -UpdateProfile `
      -ErrorAction Stop
    $mappingCreatedByWorkflow = $false
  }
}
```

The mapping command assumes `AzFilesSmbMIClient` has already established the
approved identity context. Do not claim the SMB path ready or validated until
the account property, role assignment and propagation, module initialization,
private DNS, private endpoint, TCP 445, mapping, read, and hash checks all pass.

## Validation expectations

Acceptance requires fresh redesign evidence for:

* Bicep compile, lint, ARM validation, and what-if
* Exactly 35 baseline created resources and the optional conditional
  thirty-sixth verifier role
* Wrapper creation of the RG, then the `lock-azfuncsmb-protect`
  `CanNotDelete` lock, then the nested application deployment; the lock
  protects partial-failure resources while permitting create and update
* West US 2 names, region-local host and target storage, and no executable East
  resource reference or delete
* .NET restore, build, publish, package-root, and package-hash checks
* Exact settings, roles, scopes, principal type, and forbidden-secret checks
* Bicep omission of unsupported `smbOAuthSettings`
* Authorized manual `--enable-smb-oauth true` and read-back of
  `smbOAuthSettings.isSmbOAuthEnabled=true`
* Optional 36-character `smbVerifierPrincipalId` behavior
* Deterministic share-scoped `Storage File Data SMB MI Admin` assignment and
  propagation, persistence while parameterized, and exact removal after proof
* Private endpoint approval, normal-name private DNS, and network connectivity
* Managed-identity host startup and FileREST bearer authorization with backup
  intent
* Entra-authenticated ZipDeploy with SCM basic authentication disabled
* Public Function and SCM exposure recorded as an accepted POC trade-off, not
  network restriction
* Always On, restart, cold start, function discovery, and telemetry
* The full HTTP contract and controlled identity, authorization, DNS, network,
  and storage failures
* Shared Key and public-storage negative tests
* Provider state for Network, Compute, and Quota
* Execution-time P0v4 admission despite contradictory quota telemetry
* Canonical wrapper-safe `.azure/validation.parameters.json`
* Fail-closed predeployment parsing, evidence, validation, what-if, and
  authorization gates
* Supported nondomain-joined verifier with `AzFilesSmbMIClient`
* Independent identity-authenticated SMB read and equal SHA-256 proof

Historical Consumption validation does not satisfy these gates.

## Remove the verifier role after proof

When `smbVerifierPrincipalId` is supplied, the share-scoped
`Storage File Data SMB MI Admin` assignment persists for the deployment
lifetime. After the equal-hash proof, remove the parameter from the approved
parameters and review what-if to confirm that only this assignment is deleted.
Then, under explicit role-cleanup authorization, remove the exact assignment:

```powershell
$verifierPrincipalId = '<verifier-principal-object-id>'
$smbMiAdminRoleId = 'a235d3ee-5935-4cfb-8cc5-a3303ad5995e'
$shareScope = "/subscriptions/$subscriptionId/resourceGroups/$resourceGroup/providers/Microsoft.Storage/storageAccounts/$targetStorageAccountName/fileServices/default/fileshares/$targetShareName"

$assignmentIds = @(
  az role assignment list `
    --subscription $subscriptionId `
    --assignee-object-id $verifierPrincipalId `
    --scope $shareScope `
    --query "[?ends_with(roleDefinitionId, '/$smbMiAdminRoleId') && scope=='$shareScope'].id" `
    --output tsv `
    --only-show-errors
)
if ($LASTEXITCODE -ne 0 -or $assignmentIds.Count -ne 1) {
  throw 'Expected exactly one verifier SMB MI Admin assignment at the share scope.'
}

$roleConfirmation = Read-Host `
  "Type REMOVE-SMB-VERIFIER-ROLE to remove the exact assignment"
if ($roleConfirmation -cne 'REMOVE-SMB-VERIFIER-ROLE') {
  throw 'Verifier role removal was not confirmed.'
}

az role assignment delete `
  --subscription $subscriptionId `
  --ids $assignmentIds[0] `
  --only-show-errors
if ($LASTEXITCODE -ne 0) {
  throw 'Verifier role assignment deletion failed.'
}

$remainingAssignmentIds = @(
  az role assignment list `
    --subscription $subscriptionId `
    --assignee-object-id $verifierPrincipalId `
    --scope $shareScope `
    --query "[?ends_with(roleDefinitionId, '/$smbMiAdminRoleId') && scope=='$shareScope'].id" `
    --output tsv `
    --only-show-errors
)
if ($LASTEXITCODE -ne 0 -or $remainingAssignmentIds.Count -ne 0) {
  throw 'The exact verifier role assignment still exists.'
}
```

If the project lock protects role-assignment deletion, follow the authorized
exact-lock removal workflow below, remove and verify the role assignment, and
then retain or reapply the required protection before any further work.

## Cleanup and rollback

Remove only artifacts that this PowerShell workflow created. The resolved paths
must remain under the validated repository root:

```powershell
$repositoryPrefix =
  $repositoryRoot.TrimEnd(
    [IO.Path]::DirectorySeparatorChar,
    [IO.Path]::AltDirectorySeparatorChar) +
  [IO.Path]::DirectorySeparatorChar

$ownedPaths = @(
  $validationBundleDirectory,
  $validationProofPath,
  $localSettingsPath,
  $smbCopyPath,
  $proofRunDirectory,
  $proofRoot
) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }

foreach ($ownedPath in $ownedPaths) {
  $absolutePath = [IO.Path]::GetFullPath($ownedPath)
  if (-not $absolutePath.StartsWith(
      $repositoryPrefix,
      [StringComparison]::OrdinalIgnoreCase)) {
    throw "Cleanup path is outside the repository root: $absolutePath"
  }
}

try {
  if ($mappingCreatedByWorkflow) {
    Remove-SmbMapping `
      -LocalPath "$driveName`:" `
      -Force `
      -UpdateProfile `
      -ErrorAction Stop
    $mappingCreatedByWorkflow = $false
  }

  if ($proofFileCreatedByWorkflow) {
    Remove-Item -LiteralPath $smbCopyPath -Force -ErrorAction Stop
    $proofFileCreatedByWorkflow = $false
  }

  if ($validationProofCreatedByWorkflow) {
    Remove-Item -LiteralPath $validationProofPath -Force -ErrorAction Stop
    $validationProofCreatedByWorkflow = $false
  }

  if ($localSettingsCreatedByWorkflow) {
    Remove-Item -LiteralPath $localSettingsPath -Force -ErrorAction Stop
    $localSettingsCreatedByWorkflow = $false
  }

  if ($proofRunDirectoryCreatedByWorkflow) {
    if (Get-ChildItem -LiteralPath $proofRunDirectory -Force) {
      throw 'The proof run directory contains files not owned by this workflow.'
    }
    Remove-Item -LiteralPath $proofRunDirectory -Force -ErrorAction Stop
    $proofRunDirectoryCreatedByWorkflow = $false
  }

  if ($proofRootCreatedByWorkflow) {
    if (Get-ChildItem -LiteralPath $proofRoot -Force) {
      throw 'The proof root contains files not owned by this workflow.'
    }
    Remove-Item -LiteralPath $proofRoot -Force -ErrorAction Stop
    $proofRootCreatedByWorkflow = $false
  }

  if ($validationBundleCreatedByWorkflow) {
    Remove-Item `
      -LiteralPath $validationBundleDirectory `
      -Recurse `
      -Force `
      -ErrorAction Stop
    $validationBundleCreatedByWorkflow = $false
  }
}
finally {
  $functionKey = $null
  $deploymentToken = $null
  $headers = $null

  foreach ($variableName in 'functionKey', 'deploymentToken', 'headers') {
    if (Test-Path -LiteralPath "Variable:$variableName") {
      Remove-Variable -Name $variableName -ErrorAction Stop
    }
  }
}
```

The subscription deployment creates resource group
`rg-azfuncsmb-dev-westus2` and exact lock
`lock-azfuncsmb-protect`. After inventory, dependency, ownership, and target
data review, obtain separate unlock authorization. Remove only that lock and
verify its absence:

```powershell
$projectResourceGroup = 'rg-azfuncsmb-dev-westus2'
$projectLockName = 'lock-azfuncsmb-protect'

if ($resourceGroup -cne $projectResourceGroup) {
  throw 'Cleanup is limited to the workflow-created West resource group.'
}

$expectedLockId = "/subscriptions/$subscriptionId/resourceGroups/$projectResourceGroup/providers/Microsoft.Authorization/locks/$projectLockName"
$projectLock = az lock show `
  --subscription $subscriptionId `
  --resource-group $projectResourceGroup `
  --name $projectLockName `
  --output json `
  --only-show-errors |
  ConvertFrom-Json

if ($LASTEXITCODE -ne 0 -or
    $projectLock.id -cne $expectedLockId -or
    $projectLock.level -cne 'CanNotDelete') {
  throw 'The exact workflow-created CanNotDelete lock was not verified.'
}

$unlockConfirmation = Read-Host `
  "Type UNLOCK-WEST-POC-RG to remove $projectLockName"
if ($unlockConfirmation -cne 'UNLOCK-WEST-POC-RG') {
  throw 'Project lock removal was not confirmed.'
}

az lock delete `
  --subscription $subscriptionId `
  --ids $expectedLockId `
  --only-show-errors
if ($LASTEXITCODE -ne 0) {
  throw 'Project lock deletion failed.'
}

$remainingLockIds = @(
  az lock list `
    --subscription $subscriptionId `
    --resource-group $projectResourceGroup `
    --query "[?name=='$projectLockName'].id" `
    --output tsv `
    --only-show-errors
)
if ($LASTEXITCODE -ne 0 -or $remainingLockIds.Count -ne 0) {
  throw 'The exact project lock still exists.'
}
```

Lock removal does not authorize resource deletion. Reconfirm inventory,
dependencies, ownership, data retention, and destructive authorization. Then
require explicit user confirmation before deleting the exact
workflow-created resource group:

```powershell
$deleteConfirmation = Read-Host `
  "Type DELETE-WEST-POC-RG to delete $projectResourceGroup and its data"
if ($deleteConfirmation -cne 'DELETE-WEST-POC-RG') {
  throw 'Azure resource deletion was not confirmed.'
}

az group delete `
  --subscription $subscriptionId `
  --name $projectResourceGroup `
  --yes `
  --only-show-errors
if ($LASTEXITCODE -ne 0) {
  throw 'West POC resource-group deletion failed.'
}
```

> [!CAUTION]
> Azure cleanup is destructive and requires separate approval. The new West
> target account contains proof data, so deleting the West resource group also
> deletes `stafsmbdatawus2260806/default/poc-data`.

Rollback removes only explicitly approved West resources after inventory,
dependency, data-retention, and ownership checks. Rollback must not re-enable
Shared Key or public storage networking.

The user already deleted the temporary West test app and plan. No cleanup
remains for those test resources. The East-named test resource group
`rg-azfuncsmb-dev-eastus2` is observed empty, but that does not prove every
historical project or protection resource is absent subscription-wide. Never
delete Defender-managed Event Grid topics, `StorageAntimalwareSubscription`,
or unrelated resources.

## Troubleshooting

### P0v4 creation fails

Prior P0v4 create/delete history is not a readiness gate. Recheck live
PremiumV4 P0v4 availability, applicable Microsoft.Web usage, regional
capacity, plan-count limits, and policy. Exactly one positive known quota entry
or the complete supported-advisory diagnosis and fresh official validation
evidence remain mandatory. Request a quota change only with separate
authorization.

### Subscription validation wrapper fails

Validate that `infra/main.subscription.bicep` receives only its four declared
parameters. Do not create `rg-azfuncsmb-dev-westus2` or fall back to
group-scope validation without explicit authorization.

### Predeployment exits nonzero

This is the required fail-closed result unless every deployment gate passes.
Inspect the JSON fields for canonical artifact hashes, official proof status
and timestamp, provider state, live P0v4 location availability, the exact
known Total Regional VMs entry, `QuotaDisposition`, Microsoft.Web
adjustability diagnosis, Compute capacity, recorded ARM validation, and
structured what-if counts. Only exact `0/0` and `-1/0` can use the advisory
path; there is no caller switch that can assert any gate. Rerun the official
workflow after resolving the reported blocker and do not override the exit
code.

### Cleanup is blocked by a lock

Verify that the blocker is exactly the workflow-created resource-group lock
`lock-azfuncsmb-protect`. Do not remove unrelated or inherited locks. Obtain
explicit unlock authorization, run the exact scoped unlock sequence, verify
absence, and then obtain separate destructive authorization and explicit user
confirmation before deletion.

### Function startup fails

Check Always On, VNet integration, Route All, private DNS, private endpoint
state, identity replication, host-storage roles, and the identity-based
`AzureWebJobsStorage__*` settings. Do not replace them with a connection string.
The runtime uses standard `ILogger` and Application Insights; do not restore an
OpenTelemetry-specific setting.

### File writes return 502

Use the correlation ID and safe telemetry to distinguish credential,
authorization, DNS, connectivity, target configuration, or storage failures.
Do not log the URI, token, private IP, caller content, file name, or raw SDK
exception.

### ZipDeploy fails

Confirm the deployment identity can reach public SCM, the token is valid for
the approved deployment flow, SCM basic authentication is disabled, and the ZIP
contains `host.json` at its root.

### SMB verification fails

Confirm `smbOAuthSettings.isSmbOAuthEnabled` reports `true`. Bicep cannot set
this property with the current 0.46.1 schema. Then confirm the supplied
36-character `smbVerifierPrincipalId`, deterministic share-scoped
`Storage File Data SMB MI Admin` assignment, RBAC propagation, supported
nondomain-joined Windows client, `AzFilesSmbMIClient` initialization, private
DNS, File private endpoint reachability, and TCP 445. FileREST RBAC with backup
intent does not authenticate SMB.
