---
title: Azure Function and Azure Files architecture redesign
description: Architecture history and approved keyless Dedicated P0v4 design for private Azure Files access
ms.date: 2026-08-06
ms.topic: concept
---

## Purpose

The proof of concept must preserve three requirements:

* Run a .NET 8 isolated Azure Function on Windows
* Write caller-provided UTF-8 text to an Azure Files share
* Prove that an independent Windows client can read the same bytes over SMB

The current repository target is an independent West US 2 deployment without
Storage Shared Key or public storage endpoints. Quota telemetry is
contradictory, but a successful West US 2 Windows P0v4 create/delete provides
practical capacity evidence. Azure Validate, deployment admission, runtime
validation, SMB proof, and cleanup remain unproven.

## Original architecture and goal

The original design optimized for the smallest disposable proof:

* Windows Consumption `Y1` Function App
* One StorageV2 account for Functions host storage, platform content storage,
  and application data
* One explicit SMB-enabled share named `poc-data`
* Public Storage networking
* Shared Key connection strings in Function settings
* `Azure.Storage.Files.Shares` for application writes
* A separate Windows client using SMB and a temporary storage key

The Function wrote through Azure Files FileREST over HTTPS 443. The independent
client read the same object through SMB 3.x over TCP 445. The design never
treated the Function as an SMB client.

```text
Public HTTPS caller
  -> Windows Consumption Function
     -> FileREST with Shared Key over public HTTPS
        -> one Storage account and poc-data

Independent Windows client
  -> SMB with Storage Shared Key over public TCP 445
     -> the same poc-data file
```

## What the original East deployment created

The 2026-08-05 deployment passed ARM validation and what-if, then failed during
resource creation.

Azure originally created:

* Storage account `stazfuncsmbpcsz260805`
* File service `default`
* Share `poc-data`

Azure did not create:

* Windows Consumption plan
  `func-azfuncsmb-pcsz-260805-plan`
* Function App `func-azfuncsmb-pcsz-260805`

Function publication, endpoint verification, FileREST runtime proof, SMB proof,
and destructive cleanup did not run.

## Exact blockers

### App Service quota

Creation of the Windows Consumption plan failed because the applicable App
Service `Total VMs` quota had:

* Limit: 0
* Usage: 0
* Required: 1
* Minimum new limit: 1

This execution-time capacity failure was not exposed by ARM validation or
what-if.

### Storage policy enforcement

Management-group modify policies changed the newly created storage account to:

* `allowSharedKeyAccess=false`
* `publicNetworkAccess=Disabled`

Those controls directly contradicted the original Shared Key and public-network
architecture. The original account and share were therefore unusable by the
planned Function settings even if compute quota became available.

## Options assessed

### Standard EP1

The normal Windows Elastic Premium `EP1` design uses an Azure Files content
share. Current Functions guidance requires a Shared Key connection string for
that Premium content path. A Key Vault reference can hide the value, but it
does not remove the Shared Key requirement.

This option was rejected because it conflicts with enforced
`allowSharedKeyAccess=false` policy. It was also blocked by subscription quota:
both `EP1 VMs` and `Total Regional VMs` had a limit of 0.

### EP1 without Azure Files content storage

The assessed keyless EP1 variant removed the user-managed Azure Files content
share and used a private Blob package fetched with managed identity. It was
policy-compatible in principle, but retained the EP1 quota blocker and added
operational trade-offs:

* Potentially limited dynamic scaling
* External package publication and retention
* Manual trigger synchronization after package updates
* No shared writable content file system
* No portal editing
* Application Insights dependency instead of file-system log streaming

The team retained this assessment as historical evidence but did not select it.

### Windows Dedicated hosting

Windows Dedicated hosting was selected because it:

* Preserves Windows and .NET 8 isolated Functions
* Supports regional VNet integration
* Avoids the Consumption and Premium user-managed Azure Files content-share
  dependency
* Supports identity-based `AzureWebJobsStorage`
* Uses local run-from-package and Entra-authenticated ZipDeploy
* Avoids EP1 quota categories and Premium prewarmed-instance billing
* Supports an independent West-local target account and share

The initial B1 execution proposal was superseded when the actual temporary
West test deployment was confirmed as PremiumV4 P0v4. P0v4 is continuously
billed and does not provide event-driven elastic scale.

## Region migration history

East US 2 remains historical deployment evidence. A Canada Central alternative
was assessed and declined. West US 2 is the current execution target.

Quota APIs return contradictory `0/0`, `0/-1`, and `-1` signals. The user
successfully created and deleted a temporary Windows P0v4 app and plan in West US
2, which is stronger practical admission evidence than those telemetry values.
This does not replace ARM validation, what-if, or execution-time deployment
admission.

The user deleted the temporary West test app and plan. The East-named test
resource group is observed empty. These observations do not prove that every
historical project or protection resource is absent subscription-wide.
Defender-managed Event Grid topics, `StorageAntimalwareSubscription`, and
unrelated resources are outside project cleanup.

## Approved architecture

```text
Authorized subscription deployment
  -> creates rg-azfuncsmb-dev-westus2
     -> creates CanNotDelete lock
        lock-azfuncsmb-protect
     -> creates 35-resource West baseline
        -> creates host and target storage in westus2

Public HTTPS caller
  |
  | POST /api/files + x-functions-key
  v
Public Function endpoint
  |
  v
Windows .NET 8 isolated Function on Dedicated PremiumV4 P0v4
  | system-assigned identity
  | Always On + Route All
  v
Functions integration subnet
  |
  +-- HTTPS 443 --> host Blob private endpoint
  +-- HTTPS 443 --> host Queue private endpoint
  +-- HTTPS 443 --> host Table private endpoint
  |
  +-- FileREST OAuth + backup intent over HTTPS 443
      --> target File private endpoint
      --> stafsmbdatawus2260806/default/poc-data

Public deployment agent
  |
  | Microsoft Entra bearer token + ZipDeploy
  v
Public SCM endpoint with basic publishing credentials disabled

Independent Windows verifier on connected private network
  |
  | nondomain-joined supported client + AzFilesSmbMIClient
  | separate identity + SMB 3.x over TCP 445
  v
Target File private endpoint
  |
  v
poc-data, followed by SHA-256 comparison

Authorized operator before verifier deployment
  |
  | az storage account update --enable-smb-oauth true
  | verify smbOAuthSettings.isSmbOAuthEnabled=true
  v
West target account SMB OAuth setting

Optional smbVerifierPrincipalId
  |
  | deterministic conditional share-scoped RBAC
  v
Storage File Data SMB MI Admin on poc-data
```

### Identity

The Function App uses one system-assigned managed identity for:

* Functions host storage
* Target FileREST operations
* Application Insights telemetry emitted through standard `ILogger`, with
  Entra authentication when local authentication is disabled

The Function identity receives:

* `Storage Blob Data Owner` on the new host storage account
* `Storage Table Data Contributor` on the new host storage account
* `Monitoring Metrics Publisher` on Application Insights when required
* `Storage File Data Privileged Contributor` on only
  `stafsmbdatawus2260806/default/poc-data`

The Azure Files role ID is
`69566ab7-960f-475b-8e7c-b3118f30c6bd`. Share scope is mandatory because the
built-in role includes permission-modification capability that the application
does not use.

The Function identity does not receive Owner, Contributor, Storage Account
Contributor, `listKeys`, or broad Azure Files data access.

The optional verifier identity is separate from the Function identity.
`infra/main.bicep` accepts nullable `smbVerifierPrincipalId`, constrained to a
36-character Microsoft Entra object ID. When supplied, the template creates a
deterministic `Storage File Data SMB MI Admin` assignment at only
`fileServices/default/fileshares/poc-data`. The role ID is
`a235d3ee-5935-4cfb-8cc5-a3303ad5995e`.

This SMB role has admin-level file data actions and is broader than read-only.
It is the current built-in role for the managed-identity SMB flow. Use a
dedicated identity, share scope, propagation gate, and authorized cleanup. The
assignment persists while parameterized. It is not PIM, eligible, time-bound,
or automatically removed.

### SMB verifier infrastructure parameter

| Parameter                  | Contract                                              |
|----------------------------|-------------------------------------------------------|
| `smbVerifierPrincipalId`   | Optional nullable 36-character principal object ID    |
| Parameter omitted or null  | No verifier role assignment is emitted                |
| Parameter supplied         | Deterministic share-scoped SMB MI Admin role is added |

### West resource graph

The baseline creates 35 resources:

| Group                                                       | Count |
|-------------------------------------------------------------|------:|
| Plan, app, app settings, FTP policy, and SCM policy         |     5 |
| VNet and three subnets                                      |     4 |
| Four private DNS zones and four links                       |     8 |
| Four private endpoints and four zone groups                 |     8 |
| Host storage, target storage, file service, and target share|     4 |
| Log Analytics and Application Insights                      |     2 |
| Required Function role assignments                          |     4 |
| **Total**                                                   | **35** |

Supplying `smbVerifierPrincipalId` creates the conditional thirty-sixth
resource. The compiled subscription wrapper has three symbols: target resource
group, protection deployment module, and application deployment module. The
protection module contains one resource-group `CanNotDelete` lock named
`lock-azfuncsmb-protect`. It runs after resource-group creation and before the
application deployment, protecting partial-failure resources while permitting
normal create and update operations. The wrapper emits secret-free lock
name/ID, target storage ID, VNet ID, Function name, and Function principal ID
outputs.

### Host and target storage separation

The redesigned architecture uses two storage roles.

The new host storage account supports `AzureWebJobsStorage` only. It has:

* Blob, Queue, and Table service endpoints
* Private endpoints for Blob, Queue, and Table
* Shared Key disabled from creation
* Public networking disabled from creation
* No Azure Files content share

The new West target storage account is created for application data. It has:

* File service `default`
* Share `poc-data`
* A File private endpoint
* Shared Key disabled
* Public networking disabled

This separation prevents host-storage lifecycle or permissions from expanding
into target data. It also limits the privileged FileREST role to one share.

### VNet and private DNS

The locked network baseline is:

* VNet `vnet-azfuncsmb-dev-westus2`: `10.40.0.0/24`
* Integration subnet `snet-functions-integration`: `10.40.0.0/26`
* Private endpoint subnet `snet-private-endpoints`: `10.40.0.64/27`
* Verifier subnet `snet-smb-verifier`: `10.40.0.96/27`

The integration subnet is empty and delegated only to
`Microsoft.Web/serverFarms`. The private endpoint subnet is not delegated.
CIDR overlap is a blocking predeployment check.

Private endpoint and zone pairs are:

| Service endpoint | Private DNS zone                         |
|------------------|------------------------------------------|
| Host Blob        | `privatelink.blob.core.windows.net`      |
| Host Queue       | `privatelink.queue.core.windows.net`     |
| Host Table       | `privatelink.table.core.windows.net`     |
| Target File      | `privatelink.file.core.windows.net`      |

Applications and clients use normal service names such as
`stafsmbdatawus2260806.file.core.windows.net`. Linked private DNS resolves those
names to private endpoint addresses. Runtime settings must not contain
`privatelink` hostnames.

### Function and SCM ingress

The approved inbound model keeps:

* A public Function HTTPS endpoint protected by function authorization
* A public SCM HTTPS endpoint protected by Microsoft Entra deployment
  authentication

Controls include HTTPS-only traffic, TLS 1.2 or later, `x-functions-key`, FTPS
disabled, SCM basic publishing credentials disabled, and no function key in a
query string or log.

Outbound VNet integration does not make inbound Function or SCM traffic
private. Function and SCM private endpoints are outside this design.
Their public exposure is an accepted POC trade-off and must not be described as
network-restricted.

### Keyless deployment

The deployment process:

1. Publishes the .NET isolated application locally.
2. Creates a ZIP with `host.json` at the archive root.
3. Records the ZIP SHA-256.
4. Sends the package to public SCM ZipDeploy with a Microsoft Entra bearer
   token.
5. Records the deployment ID and package hash.

`WEBSITE_RUN_FROM_PACKAGE=1` makes the deployed package immutable and keeps
`wwwroot` read-only. The design uses no package storage key, SAS, remote package
URL, or Functions Azure Files content connection.

## FileREST and SMB transport boundary

FileREST and SMB reach the same Azure Files object through different protocols
and authentication systems.

The Function path:

* Uses `Azure.Storage.Files.Shares`
* Uses a `ShareClient` built from `TargetFilesShareUri`
* Uses `ManagedIdentityCredential` in Azure
* Sends OAuth bearer authorization over HTTPS 443
* Sets `ShareTokenIntent.Backup`
* Uses share-scoped Azure Files data-plane RBAC

The verifier path:

* Uses a different principal
* Uses SMB 3.x over TCP 445
* Runs on a supported nondomain-joined Windows VM or client
* Uses `AzFilesSmbMIClient`
* Requires target-account SMB OAuth and the share-scoped SMB MI Admin role
* Does not use the Function's FileREST backup-intent authorization

The Function does not mount the share, open a UNC path, or send SMB traffic.
The verifier does not validate the Function's transport. It proves that the
bytes written through FileREST are interoperable with an independent SMB
client.

### Manual SMB OAuth account gate

Azure Files managed-identity SMB is generally available. The current Bicep
0.46.1 storage-account schema cannot express `smbOAuthSettings`. The template
does not invent an unsupported account or file-service property.

Before verifier deployment, an authorized operator must run:

```powershell
az storage account update `
  --subscription $subscriptionId `
  --resource-group 'rg-azfuncsmb-dev-westus2' `
  --name 'stafsmbdatawus2260806' `
  --enable-smb-oauth true `
  --only-show-errors

$smbOAuthEnabled = az storage account show `
  --subscription $subscriptionId `
  --resource-group 'rg-azfuncsmb-dev-westus2' `
  --name 'stafsmbdatawus2260806' `
  --query 'smbOAuthSettings.isSmbOAuthEnabled' `
  --output tsv

if ($smbOAuthEnabled -ne 'true') {
  throw 'SMB OAuth is not enabled on the West target account.'
}
```

This is a separately authorized Azure mutation, not a Bicep deployment step.
It exposes no storage secret. After read-back succeeds, supply the verifier
principal parameter, review the conditional share-scoped role, and wait for
RBAC propagation.

The verifier also requires private DNS resolution of the normal File service
name, File private endpoint reachability, outbound TCP 445, and successful
`AzFilesSmbMIClient` initialization. SMB validation is not ready before every
gate passes.

### Verifier privilege cleanup

When `smbVerifierPrincipalId` is non-null, the deterministic share-scoped SMB
MI Admin assignment persists while deployed. After the equal-hash proof:

1. Remove `smbVerifierPrincipalId` from the approved parameters.
2. Review subscription what-if and require it to show deletion of only the
   verifier assignment.
3. Obtain explicit role-cleanup authorization.
4. If inherited deletion protection blocks the operation, obtain separate
   unlock authorization and remove only `lock-azfuncsmb-protect`.
5. Query the exact target-share scope for the verifier principal and SMB MI
   Admin role ID.
6. Require exactly one matching assignment, delete that assignment by resource
   ID, and query again to verify absence.
7. Retain or reapply required protection when the resource group remains
   deployed.

The command sequence is in the README. This lifecycle is explicit cleanup, not
PIM or automatic expiration.

## Security and compliance improvements

The redesign removes the original concessions:

* No Storage Shared Key
* No storage connection strings
* No storage keys or SAS values
* No `listKeys`
* No public storage data-plane access
* No single storage account shared by host and application data
* No storage-key SMB mapping

It adds:

* System-assigned managed identity
* Least-scope data-plane RBAC
* Private storage endpoints and linked private DNS
* Separate integration, private-endpoint, and verifier subnets
* Entra-authenticated deployment
* Disabled SCM basic credentials
* Standard `ILogger` telemetry through Application Insights
* Controlled errors and redacted evidence

No OpenTelemetry-specific application setting remains.

The public Function endpoint and function key remain an explicit ingress
trade-off. The public SCM endpoint is also retained for deployment, but it uses
Microsoft Entra authentication and disables basic publishing credentials.

## Trade-offs and cost

Expected recurring cost categories include:

* One continuously billed Windows PremiumV4 P0v4 App Service plan
* New host storage capacity and transactions
* New target storage capacity and transactions
* Four private endpoints
* Four private DNS zones
* Application Insights and Log Analytics ingestion and retention
* A temporary Windows verifier VM and network charges, if required

P0v4 starts with one manually scaled instance. It does not provide event-driven
scaling. Any SKU, instance-count, or autoscale change requires a
fresh quota, subnet-capacity, cost, and startup validation review.

The private network improves isolation but adds DNS, routing, endpoint health,
and deployment-order dependencies. Managed identity removes stored credentials
but introduces directory replication and RBAC propagation delay.

## Readiness model

Repository readiness, ARM validation readiness, and deployment readiness are
separate:

* Repository readiness requires stable implementation, local validation,
  evidence, and independent review. It authorizes no Azure operation.
* ARM validation readiness additionally requires canonical artifacts, locked
  West targets, registered providers, live P0v4 location availability, and
  either exactly one positive known Microsoft.Web quota entry or an exact
  `0/0` or `-1/0` advisory sentinel with successful no-adjustable-quota
  diagnosis and at least one available Microsoft.Compute regional vCPU.
* Deployment readiness additionally requires official Azure Validate
  status/proof bound to the current artifact hashes and exact target, a
  fresh schema-versioned proof with its canonical 60-minute validity window,
  and a 37 Create / 0 Modify / 0 Delete result.
  Its final disposition is `PositiveKnown`, `UnsupportedAdvisory`, or
  `Blocked`.

`scripts/Test-WestPredeployment.ps1` accepts no arguments and exits nonzero
unless every deployment gate is independently verified. Azure CLI errors,
unsupported or malformed usage responses, malformed/mismatched proof,
alternate paths, drift, wrong scope/SKU/name/capacity, destructive
what-if, missing usage matches, unsupported negative values, exhaustion,
duplicate or contradictory telemetry, failed supporting diagnosis, and stale
proof all fail closed. Only exact `0/0` and `-1/0` can enter the fully
supported advisory path. Emitting
`ReadyForDeployment=false` never authorizes deployment.

Human authorization and one-attempt/no-retry enforcement are handled by the
orchestrator and are not represented by preflight switches or local
authorization files.

This is a disposable, data-free, single-operator POC. A workspace writer can
change both the gate and its local evidence. That risk is accepted because the
same operator controls the experiment; the hashes and canonical paths protect
against accidental drift, not a malicious workspace owner.

## Deployment ordering

Deployment follows this order:

1. Reconfirm subscription, West region and names, providers, policy, deny
   assignments, locks, CIDRs, and deployment permissions.
2. Require `PositiveKnown` or the complete `UnsupportedAdvisory` sentinel
   diagnosis. Prior P0v4 create/delete history is not admission evidence.
3. Reconcile historical East inventory subscription-wide without mutation.
4. Compile and locally validate the West graph and verify 35 nested baseline
   resources, only the optional verifier role, and one resource-group
   protection lock applied before the nested application deployment.
5. Run subscription-scope ARM validation and what-if with
   `infra/main.subscription.bicep`, without prematurely creating
   `rg-azfuncsmb-dev-westus2`.
6. Confirm what-if creates new West host and target storage and contains no East
   reference or delete.
7. Obtain separate deployment authorization.
8. Through the approved subscription deployment, create the West resource
   group, apply its `CanNotDelete` lock, and then create the 35-resource graph.
   The lock protects partial-failure resources while permitting create/update.
   Within that graph, serialize subnet child writes as integration, verifier,
   then private-endpoint subnet. Create the Function only after the integration
   subnet and all four storage private endpoints complete.
9. Validate endpoint approval, normal-name private DNS, identity replication,
   and RBAC propagation.
10. Apply identity-based host storage and target-share URI settings.
11. ZipDeploy the immutable package with Microsoft Entra authentication.
12. Restart and verify host health, function discovery, standard
    `ILogger`/Application Insights telemetry, DNS, and storage access.
13. Run HTTP, FileREST, negative, failure-injection, and shared-key tests.
14. Obtain separate mutation authorization, enable SMB OAuth on the deployed
    West target account, and verify
    `smbOAuthSettings.isSmbOAuthEnabled=true`.
15. Obtain the dedicated verifier principal ID, supply
   `smbVerifierPrincipalId`, and review the conditional share-scoped SMB MI
   Admin assignment.

The serialization order corrects deployment correlation
`15338a94-3421-43e3-ad79-a1c1aec4e33a` / integration failure
`5FA5296CA353907E`, where sibling subnet writes began within milliseconds. The
locked partial state remains stable at 22 top-level resources; the integration
subnet, Function App, settings/policies, and Function RBAC are absent. This
diagnosis and repository correction do not authorize retry or Azure mutation.
16. Wait for the verifier role to propagate.
17. Prepare the supported nondomain-joined verifier, install and initialize
    `AzFilesSmbMIClient`, verify private DNS and TCP 445, and connect through
    SMB.
18. Read the Function-created file and compare SHA-256 values.
19. Complete regression and independent reviews.
20. Remove and verify the persistent verifier assignment after proof under
    explicit role-cleanup authorization.
21. Request separate unlock authorization before removing the exact project
    lock.
22. Verify lock removal, then require explicit user confirmation and separate
    destructive authorization before deletion.

No step can temporarily enable Shared Key or public storage networking. The
manual SMB OAuth setting is the only target-account authentication change in
this sequence.

## Validation expectations

Fresh redesign evidence must prove:

* Bicep compile, lint, ARM validation, and what-if
* Exactly 35 baseline created resources and the optional conditional
  thirty-sixth verifier role
* Subscription wrapper creation of the resource group, then the
  `lock-azfuncsmb-protect` `CanNotDelete` lock, then the nested application
  deployment
* New West-local host and target storage, file service, and share
* No executable East/Canada resource reference or delete
* .NET restore, build, publish, package root, and package hash
* No forbidden settings, secret mechanisms, or public storage enablement
* Registered Network, Compute, and Quota providers
* Execution-time P0v4 admission despite contradictory telemetry
* Canonical `.azure/validation.parameters.json` containing only wrapper-safe
  West parameters
* Fail-closed predeployment behavior for incomplete gates, CLI/parsing errors,
  unsupported data, and nonpositive or contradictory capacity
* No invented `smbOAuthSettings` property in Bicep
* Authorized CLI enablement and read-back of
  `smbOAuthSettings.isSmbOAuthEnabled=true`
* Optional nullable 36-character `smbVerifierPrincipalId`
* Deterministic share-scoped `Storage File Data SMB MI Admin` role and
  propagation, persistence while parameterized, and verified removal after
  proof
* Exact role IDs, scopes, `ServicePrincipal` principal type, and propagation
* Private endpoint connection and normal-name private DNS
* Managed-identity Functions host startup
* FileREST bearer authorization, backup intent, and supported service version
* Entra-authenticated ZipDeploy and disabled SCM basic authentication
* Accepted public Function and SCM exposure without a false network-restriction
  claim
* Always On, restart, cold start, function discovery, standard `ILogger`, and
  Application Insights telemetry with no OpenTelemetry-specific setting
* Existing HTTP behavior, staging upload, no-replacement rename, lease and
  metadata cleanup, and controlled failure mappings
* Public and Shared Key storage access failures
* Supported nondomain-joined Windows verifier with `AzFilesSmbMIClient`,
  private DNS, File private endpoint reachability, and TCP 445
* Independent identity-based SMB read and equal SHA-256

The 2026-08-05 changes record remains historical evidence. It does not validate
the redesigned infrastructure, identity, network, deployment, or SMB path.

## Historical inventory boundary

The West implementation preserves historical documentation and evidence, not
an East target dependency. Bicep creates
`stafsmbdatawus2260806/default/poc-data` in West US 2.

The user deleted the temporary West test app and plan. No coordinator cleanup
remains for them. The East-named test resource group is observed empty, but a
complete absence claim still requires subscription-wide inventory
reconciliation. Do not delete or claim deletion of Defender-managed Event Grid
topics, `StorageAntimalwareSubscription`, or unrelated resources.

## Rollback and cleanup

There is no previous Function App to restore. Rollback means stopping or
removing only the new approved resources:

* Function App and P0v4 plan
* New host and target storage, including target proof data
* VNet and new subnets
* Private endpoints
* Private DNS links and zones
* Monitoring resources
* Function and verifier role assignments
* Temporary verifier VM, NIC, disks, and related access

Cleanup requires inventory, dependency, data-retention, ownership, and separate
destructive authorization. Deleting the West resource group deletes the target
account, share, and proof data. Do not re-enable Shared Key or public storage
networking as rollback.

The deployed `lock-azfuncsmb-protect` lock is inherited by project resources.
Cleanup therefore requires two distinct confirmations:

1. Explicit unlock authorization to verify and remove only
   `/subscriptions/<subscription>/resourceGroups/rg-azfuncsmb-dev-westus2/providers/Microsoft.Authorization/locks/lock-azfuncsmb-protect`.
2. After verifying lock absence and repeating inventory/data checks, explicit
   user confirmation and destructive authorization to delete only
   `rg-azfuncsmb-dev-westus2`.

Unlocking is not deletion authorization. If the resource group remains
deployed after verifier-role cleanup, retain or reapply required protection.

Safe evidence can retain resource names, UTC timestamps, correlation IDs,
deployment and package hashes, HTTP statuses, redacted DNS results, and
FileREST and SMB SHA-256 values. It must not retain tokens, keys, connection
strings, caller content, caller-provided file names, private IP addresses, or
raw SDK exceptions.

## Current status

The West US 2 Dedicated P0v4 implementation, local validation, and independent
review for the original validated graph completed. Paul authorized one
deployment attempt with no retry. That attempt was consumed and failed once
with `AnotherOperationInProgress`; no second attempt is authorized. Diagnosis
correlation: `15338a94-3421-43e3-ad79-a1c1aec4e33a`.

The stable partial state contains 22 indexed resources, all reporting
`Succeeded` and protected by the resource-group
`lock-azfuncsmb-protect` `CanNotDelete` lock. The P0v4 plan, both storage
accounts and target share, VNet with private-endpoint and verifier subnets,
four private endpoints and NICs, private DNS zones and links, Log Analytics,
and Application Insights exist.

The integration subnet, Function App and settings, FTP/SCM publishing policies,
and direct Function identity role assignments are absent. No publish, runtime,
SMB OAuth, FileREST, SMB, or equal-hash proof occurred.

The deterministic network serialization correction passed locally with
72 static, 146 predeployment, 50 contract, and 30 xUnit checks, 298 total. It
has not received fresh ARM validation or reviewed what-if against the partial
state. Independent review, partial-state validation, and new explicit retry
authorization are required before any second attempt.
