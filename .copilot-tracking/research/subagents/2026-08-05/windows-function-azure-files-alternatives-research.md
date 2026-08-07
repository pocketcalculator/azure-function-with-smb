---
title: Windows Function App and Azure Files Alternatives Research
description: Phase 2 validation and alternatives analysis for a Windows Azure Function App writing to Azure Files
ms.date: 2026-08-05
ms.topic: concept
keywords:
  - Azure Functions
  - Azure Files
  - SMB
  - Bicep
  - alternatives analysis
---

## Research questions

* Determine whether Windows Function Apps support `siteConfig.azureStorageAccounts` custom Azure Files mounts on Consumption, Premium, or Dedicated plans.
* Validate current Bicep API versions, resource properties, Windows plan and app settings, content-share requirements, dependencies, and deployment behavior.
* Apply available Azure Bicep best practices to the assessment.
* Compare the one-account shared-key FileREST POC, two-account managed-identity FileREST, Linux Premium mounted SMB, Windows App Service mounted storage, and direct UNC access.
* Compare .NET 8 and .NET 10 for the lowest-friction POC as of 2026-08-05.
* Refine validation commands for function-key retrieval and FileREST-to-SMB interoperability evidence.
* Identify corrections required in the Phase 1 foundations research.

## Status

Complete.

## Findings

### Windows Function custom mounts

Azure Functions documentation is explicit: custom file-share mounting is
currently available only for Linux function apps, and storage mounts aren't
supported on Consumption. The statement is plan-independent for Windows.
Moving a Windows Function App from Consumption to Elastic Premium or Dedicated
adds capabilities such as outbound virtual network integration, but it does not
create a documented exception to the Linux-only mount rule.

The generic App Service mount article separately documents read/write Azure
Files mounts for Windows code web apps at `/mounts/<path-name>`. That article
does not override the Functions-specific limitation. The presence of
`siteConfig.azureStorageAccounts` in the `Microsoft.Web/sites` resource schema
also proves only that the shared App Service resource provider accepts the
property. It does not prove that a Windows Function worker receives a mounted
filesystem. Therefore, `siteConfig.azureStorageAccounts` must not appear in the
supported Windows Function POC.

The strongest supported mount alternative is a Linux Function App on Elastic
Premium or Dedicated. The strongest supported Windows mount alternative is a
Windows App Service code web app, which no longer satisfies the Function App
requirement.

### Hosting and content storage

The documented Windows Consumption plan shape uses `Y1`, `Dynamic`,
`computeMode: 'Dynamic'`, and no `reserved` property. A Windows Function App
uses `kind: 'functionapp'`; `reserved: true` and `kind: 'functionapp,linux'`
identify Linux. Windows Elastic Premium uses `kind: 'elastic'`, `EP1`, and no
`reserved`; Windows Dedicated uses an App Service SKU such as `S1` and no
`reserved`.

`WEBSITE_CONTENTAZUREFILECONNECTIONSTRING` and `WEBSITE_CONTENTSHARE` are
required for the normal Consumption and Elastic Premium content-share model,
but not Dedicated. Current Functions guidance recommends omitting an explicit
`WEBSITE_CONTENTSHARE` value for ordinary ARM or Bicep deployments so the
platform generates a unique share. An explicit name and an explicitly created
share are required when the storage account is network-secured. If the POC
keeps the public storage endpoint enabled, the Phase 1 sample's explicit
content share is deployable in principle but adds avoidable ordering and naming
risk and contradicts the current recommended deployment pattern.

Consumption and Elastic Premium content storage currently requires shared-key
access. A separate application-data account can disable shared-key access for
managed-identity FileREST, but the host/content account cannot do so while the
default Azure Files dependency remains.

### Bicep deployability assessment

The Phase 1 resource API versions remain current and schema-valid:
`Microsoft.Web@2024-04-01` for the plan and site, and
`Microsoft.Storage@2023-05-01` for the account, file service, and shares. The
share properties `accessTier: 'TransactionOptimized'`,
`enabledProtocols: 'SMB'`, and `shareQuota` are valid for the selected storage
API. A Windows Consumption plan should retain `Y1`, `Dynamic`,
`computeMode: 'Dynamic'`, and no `reserved` property.

The Phase 1 Function App declaration has one deployment-blocking schema error:
`httpsOnly` is a property of `Microsoft.Web/sites.properties`, not a sibling of
`properties`. Move it into the `properties` object. Keep `serverFarmId`,
`publicNetworkAccess`, and `siteConfig` in that same object.

For a public-storage POC, remove the `contentShareName` variable, explicit
content-share resource, `WEBSITE_CONTENTSHARE` app setting, and its explicit
dependency. Retain `WEBSITE_CONTENTAZUREFILECONNECTIONSTRING`; the platform can
generate a unique content-share name and create that share. The resulting
one-account topology has one application-managed share, `poc-data`, plus the
platform-managed Functions content share. An explicit content share becomes
necessary again if storage networking is secured.

The target share should remain an explicit resource and a dependency of the
Function App. The storage connection string can continue to use `listKeys()`
for this disposable POC, provided it is never emitted as an output. This design
requires the deployment principal to have the storage account `listKeys`
action, and it places an account-level key in Function App settings.

`siteConfig.azureStorageAccounts` is legal in the shared App Service schema,
but adding it would make the template claim an unsupported Windows Functions
mount. Schema validation, ARM validation, or even a successful resource PUT
would not establish that the Functions product supports the runtime behavior.

### Runtime choice

.NET 10 isolated is GA on Azure Functions 4.x and is supported on Windows
Consumption. It has the longer runtime support runway. A .NET 10 project must
use at least `Microsoft.Azure.Functions.Worker` 2.50.0 and
`Microsoft.Azure.Functions.Worker.Sdk` 2.0.5.

Use .NET 8 isolated for the lowest-friction POC. The Functions tooling,
templates, walkthroughs, and sample code have had a longer stabilization period
on .NET 8, which reduces setup variables in a storage interoperability test.
Use .NET 10 instead when proving the intended production runtime is itself a
POC requirement. Neither runtime changes Azure Files protocol or mount support.

## Alternatives ranking

The ranking weights requirement fit first, then documented supportability,
proof strength, simplicity, and disposable-POC cost.

1. One-account shared-key FileREST on Windows Consumption best fits the stated
   requirement. It preserves Windows Functions, uses documented Azure Files
   HTTPS APIs on port 443, has the lowest resource count and idle cost, and can
   prove that the same bytes are readable later through SMB. Its weakness is
   broad shared-key exposure and coupling host storage to application data, so
   it is appropriate only for a short-lived POC.
2. Two-account managed-identity FileREST on Windows Consumption is the best
   production-oriented variant. It keeps a shared-key-enabled account for the
   Functions host/content dependency and uses a second account with shared-key
   access disabled for application data. It offers better isolation and
   least-privilege authorization, but adds an account, role assignment,
   identity configuration, and role-propagation delay. That extra machinery
   weakens a minimal interoperability POC without producing stronger SMB proof.
3. Linux Function App on Elastic Premium or Dedicated with a mounted SMB share
   is the supported Functions mount design. It proves mounted-filesystem I/O,
   but fails the Windows requirement and incurs a continuously allocated plan.
   It is the correct alternative only if a mounted path matters more than the
   operating system and cost.
4. Windows App Service code web app with an Azure Files mount is documented and
   supports read/write access at `/mounts/<path-name>`. It proves a Windows
   mounted-share workload, but it is not an Azure Function App and changes the
   execution, scaling, and trigger model. Use it only if Windows plus a mounted
   path are the controlling requirements.
5. Direct UNC access from a Windows Function App ranks last. No Functions
   documentation supports this approach, it depends on SMB port 445 and worker
   credential behavior, and it bypasses the platform's supported mount
   lifecycle. A successful experiment would demonstrate one environment at one
   time, not a supportable architecture.

The recommended Phase 2 design remains option 1 with FileREST as the Function
write path and an independent Windows SMB client as the interoperability check.
That test proves protocol interoperability without claiming that the Function
App mounted or used SMB.

## Corrections required in Phase 1

Apply these corrections before using Phase 1 as an implementation source:

1. Move `httpsOnly: true` under the Function App `properties` object.
2. Change the lowest-friction runtime recommendation from .NET 10 isolated to
   .NET 8 isolated. Keep .NET 10 as a supported GA alternative with the minimum
   Worker package versions stated in this report.
3. For public storage, remove the explicit content-share resource,
   `contentShareName`, `WEBSITE_CONTENTSHARE`, and the `contentShare`
   dependency. Retain the content connection string and allow Azure to generate
   the unique share name.
4. Retain only the explicit target share in the intended application-data
   topology. Do not describe the platform-generated Functions content share as
   application data or as the SMB interoperability target.
5. State that `siteConfig.azureStorageAccounts` is schema-valid but unsupported
   for Windows Function Apps. Do not include it in the Windows POC on any plan.
6. Reframe Premium and Dedicated substitutions: changing the Windows plan does
   not enable a supported Functions custom mount. Linux Premium or Dedicated is
   the supported Function App mount alternative.
7. Distinguish the two protocols in every test result. The Function writes
   through FileREST over HTTPS 443; a separate Windows client reads the same
   Azure Files object over SMB 3.x on TCP 445.
8. Label the shared storage account and key as disposable-POC concessions.
   Recommend separate host and data accounts, managed identity for FileREST,
   and least-privilege RBAC for a production design.

## Test commands

The following PowerShell sequence keeps retrieved keys in process variables,
passes the function key in a header rather than the URL, and avoids writing
secrets to deployment outputs. Replace all angle-bracket placeholders.

### Validate and deploy Bicep

```powershell
$resourceGroup = '<resource-group>'
$location = '<azure-region>'
$templateFile = '<path-to-main.bicep>'
$functionAppName = '<globally-unique-function-app-name>'
$storageAccountName = '<globallyuniquestorageaccount>'
$targetShareName = 'poc-data'

az bicep build --file $templateFile
az deployment group validate `
  --resource-group $resourceGroup `
  --template-file $templateFile `
  --parameters functionAppName=$functionAppName `
               storageAccountName=$storageAccountName `
               targetShareName=$targetShareName `
  --only-show-errors
az deployment group what-if `
  --resource-group $resourceGroup `
  --template-file $templateFile `
  --parameters functionAppName=$functionAppName `
               storageAccountName=$storageAccountName `
               targetShareName=$targetShareName
az deployment group create `
  --resource-group $resourceGroup `
  --template-file $templateFile `
  --parameters functionAppName=$functionAppName `
               storageAccountName=$storageAccountName `
               targetShareName=$targetShareName `
  --only-show-errors
```

### Invoke the Function without exposing its key in the URL

This example assumes a function named `WriteFile`, route `write-file`, and a
request contract containing `fileName` and `content`.

```powershell
$functionName = 'WriteFile'
$functionRoute = 'write-file'
$testFileName = "interop-$([guid]::NewGuid().ToString('N')).txt"
$expectedContent = "FileREST-to-SMB proof $([DateTime]::UtcNow.ToString('O'))"
$functionKey = az functionapp function keys list `
  --resource-group $resourceGroup `
  --name $functionAppName `
  --function-name $functionName `
  --query default `
  --output tsv `
  --only-show-errors

$body = @{
  fileName = $testFileName
  content = $expectedContent
} | ConvertTo-Json

$response = Invoke-RestMethod `
  -Method Post `
  -Uri "https://$functionAppName.azurewebsites.net/api/$functionRoute" `
  -Headers @{ 'x-functions-key' = $functionKey } `
  -ContentType 'application/json' `
  -Body $body
$response
```

Do not enable Azure CLI debug logging or PowerShell transcript capture while
retrieving or using the key. A host-level default key can be retrieved with
`az functionapp keys list`, but a function-scoped key is narrower for this test.

### Verify the file through FileREST tooling

Azure CLI file commands use the Azure Files data plane. Download the object to
a temporary path and compare its text before attempting SMB.

```powershell
$storageKey = az storage account keys list `
  --resource-group $resourceGroup `
  --account-name $storageAccountName `
  --query '[0].value' `
  --output tsv `
  --only-show-errors
$restDownload = Join-Path $env:TEMP "rest-$testFileName"

az storage file download `
  --account-name $storageAccountName `
  --account-key $storageKey `
  --share-name $targetShareName `
  --path $testFileName `
  --dest $restDownload `
  --only-show-errors

$restContent = Get-Content -LiteralPath $restDownload -Raw
if ($restContent -cne $expectedContent) {
  throw 'FileREST verification content mismatch.'
}
```

### Prove SMB interoperability from Windows

Run this block only from a trusted Windows test client. It checks TCP 445,
caches the account-key credential for the storage endpoint, maps the same share,
and compares the SMB-visible bytes with the FileREST download.

```powershell
$fileEndpoint = "$storageAccountName.file.core.windows.net"
$smbTest = Test-NetConnection -ComputerName $fileEndpoint -Port 445
if (-not $smbTest.TcpTestSucceeded) {
  throw 'TCP 445 is blocked. Use a permitted network or VPN for the SMB proof.'
}

cmdkey.exe /add:$fileEndpoint `
  /user:"localhost\$storageAccountName" `
  /pass:$storageKey | Out-Null
New-PSDrive `
  -Name Z `
  -PSProvider FileSystem `
  -Root "\\$fileEndpoint\$targetShareName" `
  -Scope Global | Out-Null

$smbPath = "Z:\$testFileName"
if (-not (Test-Path -LiteralPath $smbPath)) {
  throw 'The FileREST-created file is not visible through SMB.'
}
if ((Get-FileHash -LiteralPath $restDownload).Hash -ne
    (Get-FileHash -LiteralPath $smbPath).Hash) {
  throw 'FileREST and SMB content hashes differ.'
}
```

The successful evidence set is the HTTP success response, the Azure CLI
download with exact text equality, `TcpTestSucceeded: True`, the SMB-visible
file, and equal SHA-256 hashes. Record names, timestamps, and hashes, but never
record either key.

### Remove local credentials and POC resources

```powershell
Remove-PSDrive -Name Z -Force -ErrorAction SilentlyContinue
cmdkey.exe /delete:$fileEndpoint | Out-Null
Remove-Item -LiteralPath $restDownload -Force -ErrorAction SilentlyContinue
$functionKey = $null
$storageKey = $null
$body = $null
Remove-Variable functionKey, storageKey, body -ErrorAction SilentlyContinue

# Run only after confirming the resource group contains no retained resources.
az group delete --name $resourceGroup --yes --no-wait
```

## Unresolved gaps and clarifying questions

Documentation resolves the architecture and supportability questions. Two
deployment-time checks remain because static research cannot establish values
specific to the target subscription and network:

* Confirm that Windows Consumption and the selected .NET runtime are available
  in the chosen region and subscription immediately before deployment.
* Confirm that the Windows SMB test client can reach the storage file endpoint
  on TCP 445. If it cannot, use an Azure VM, point-to-site VPN, site-to-site VPN,
  or ExpressRoute path that permits SMB.

No experiment is needed to decide whether Windows Functions custom mounts are
supported. A disposable Windows Dedicated experiment could observe current
behavior, but it cannot supersede the Functions documentation or convert an
undocumented behavior into a supported architecture.

## Sources

* [Storage considerations for Azure Functions](https://learn.microsoft.com/en-us/azure/azure-functions/storage-considerations#mount-file-shares)
* [App settings reference for Azure Functions: WEBSITE_CONTENTSHARE](https://learn.microsoft.com/en-us/azure/azure-functions/functions-app-settings#website_contentshare)
* [App settings reference for Azure Functions: WEBSITE_CONTENTAZUREFILECONNECTIONSTRING](https://learn.microsoft.com/en-us/azure/azure-functions/functions-app-settings#website_contentazurefileconnectionstring)
* [Automate resource deployment for a function app](https://learn.microsoft.com/en-us/azure/azure-functions/functions-infrastructure-as-code)
* [Azure Functions runtime versions overview](https://learn.microsoft.com/en-us/azure/azure-functions/functions-versions)
* [Guide for running C# Azure Functions in an isolated worker process](https://learn.microsoft.com/en-us/azure/azure-functions/dotnet-isolated-process-guide)
* [Microsoft.Web sites 2024-04-01 template reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.web/2024-04-01/sites)
* [Microsoft.Web serverfarms 2024-04-01 template reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.web/2024-04-01/serverfarms)
* [Microsoft.Storage storageAccounts 2023-05-01 template reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.storage/2023-05-01/storageaccounts)
* [Microsoft.Storage file shares 2023-05-01 template reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.storage/2023-05-01/storageaccounts/fileservices/shares)
* [Mount Azure Storage as a local share in App Service](https://learn.microsoft.com/en-us/azure/app-service/configure-connect-to-azure-storage)
* [Mount an SMB Azure file share on Windows](https://learn.microsoft.com/en-us/azure/storage/files/storage-how-to-use-files-windows)
* [Azure CLI function-scoped key reference](https://learn.microsoft.com/en-us/cli/azure/functionapp/function/keys)
* [Authorize access to Azure Files data](https://learn.microsoft.com/en-us/azure/storage/files/authorize-data-operations-portal)
