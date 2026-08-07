# Canada Central Region Migration Assessment

> **Status:** Assessment Complete — Blocked by Canada Central B1/Regional VM Quota and Network Provider Registration

Generated: 2026-08-06T16:34:24-04:00

## Scope

Assess whether the approved Windows Dedicated B1 architecture can be rebuilt independently in Canada Central, and prepare a targeted East US 2 cleanup plan. This artifact authorizes read-only discovery and planning only.

## Fixed Context

- Subscription: `f941228c-d6df-4b2f-93e0-2221773d2ba1`
- Current resource group: `rg-azfuncsmb-dev-eastus2`
- Target region: `canadacentral`
- Proposed target resource group: `rg-azfuncsmb-dev-canadacentral`

## Assessment Lanes

- [x] Resource and feature availability
- [x] Quota and regional capacity
- [x] Policy compatibility
- [x] Global and regional naming
- [x] Canada-specific Bicep redesign
- [x] East US 2 ownership inventory
- [x] Targeted cleanup manifest and dependency order
- [x] Sequential migration gates

## Mutation Boundary

Do not register providers, request quota, create or delete resources, deploy, publish, change RBAC or policy, enable SMB OAuth, commit, push, or change branches.

## Executive Decision

**Canada Central is a supported service region for the complete resource-type set, but this subscription cannot currently build the design there.**

Two capacity gates fail:

* App Service `B1 VMs`: usage `0`, limit `0`, available `0`.
* App Service `Total Regional VMs`: usage `0`, limit `0`, available `0`.

One provider gate also fails:

* `Microsoft.Network` is `NotRegistered`. The VNet, subnets, private endpoints, private DNS zones, links, and zone groups cannot be treated as deployment-ready until registration is separately authorized and confirmed.

`Microsoft.Quota` is also `NotRegistered`, so the mandatory `az quota` discovery calls failed with `MissingRegistrationForResourceProvider`. No provider was registered. Microsoft.Web service-specific usage APIs and service-specific Storage/Network fallbacks were then used as required.

Do not delete any East US 2 resource. The exact next decision is whether to authorize:

1. Canada Central App Service quota requests for at least one `B1 VM` and one `Total Regional VM`.
2. Registration of `Microsoft.Network`.
3. Optionally, registration of `Microsoft.Quota` for supported quota lifecycle management.

## Pass/Fail Matrix

| Lane | Result | Read-only evidence |
|---|---|---|
| Subscription context | PASS | `f941228c-d6df-4b2f-93e0-2221773d2ba1` / `msft-mcaps-paulsczurek`, Enabled |
| App Service/Functions in Canada Central | PASS for service availability | `Microsoft.Web/serverFarms` and `sites` list Canada Central; `az appservice list-locations --sku B1` lists Canada Central |
| Windows .NET 8 isolated | PASS | Windows Functions runtime list contains `dotnet-isolated` version `8` |
| Basic B1 quota | **FAIL** | `B1 VMs`: `0/0`, available `0` |
| Total Regional VM quota | **FAIL** | `Total Regional VMs`: `0/0`, available `0` |
| VNet integration and private endpoints | CONDITIONAL | Resource types list Canada Central and Basic supports VNet integration; `Microsoft.Network` is not registered |
| Private DNS zones and links | CONDITIONAL | Global resource types; `Microsoft.Network` is not registered |
| StorageV2/Azure Files | PASS | Storage provider registered; storage accounts and file services list Canada Central |
| Storage account quota | PASS | Canada Central usage `0`, limit `250`; redesigned Canada graph needs two accounts |
| Network scale | CONDITIONAL PASS | Design needs one VNet, three subnets, and four private endpoints, below documented limits; subscription usage API returned `SubscriptionHasNoUsages` because Network is unregistered |
| Log Analytics | PASS | Provider registered and Canada Central listed; current Canada Central count `0` |
| Application Insights | PASS | Provider registered and Canada Central listed; current Canada Central count `0` |
| Role assignments | PASS for availability | `Microsoft.Authorization` registered; role assignments are scope/global resources |
| Proposed global names | PASS | Function and both storage account names currently available |
| Proposed regional names | PASS | Target resource group does not exist; all names satisfy current length/character constraints |
| Storage governance policies | PASS-compatible | Effective Modify policies enforce public networking disabled, Shared Key disabled, and blob anonymous access disabled; proposed design already matches |
| Security baseline policies | PASS-compatible/advisory | Effective storage baseline actions are Audit/AuditIfNotExists; private link and secure transfer align with the design |
| Public Function and SCM policy compatibility | NOT YET CONFIRMED | No Web resource exists for effective state evaluation; management-group assignment details are not readable by the current principal |
| CIDR overlap inside subscription | PASS | No VNets, VNet gateways, connections, or ExpressRoute circuits found; external/other-subscription connectivity must still be checked |
| Current Bicep Canada independence | **FAIL** | Target storage, file service, and share are fixed `existing` East US 2 resources |
| East ownership inventory | PASS | Deployment operations and activity-log correlation identify the storage account, file service, and share |
| East share data disposition | UNKNOWN/BLOCKING FOR DELETE | Control-plane metadata is available; keyless data-plane count was unavailable while public networking is disabled and no File private endpoint exists |

## Resource-Type Availability

The current 32-resource baseline uses the following resource families:

| Family | Canada Central disposition |
|---|---|
| `Microsoft.Web/serverFarms`, `sites` | Regional support confirmed |
| `sites/config`, `sites/basicPublishingCredentialsPolicies` | Child resources inherit the Canada Central Function App location |
| `Microsoft.Storage/storageAccounts`, `fileServices`, `shares` | Regional support confirmed/inherited |
| `Microsoft.Network/virtualNetworks`, `subnets`, `privateEndpoints`, zone groups | Regional support confirmed; provider registration blocks readiness |
| `Microsoft.Network/privateDnsZones`, VNet links | Global; provider registration blocks readiness |
| `Microsoft.OperationalInsights/workspaces` | Regional support confirmed |
| `Microsoft.Insights/components` | Regional support confirmed |
| `Microsoft.Authorization/roleAssignments` | Scope/global; provider registered |

The Canada-specific baseline becomes **35 created resources**, because the target storage account, file service, and share must be created in Canada rather than referenced as existing. The optional verifier role remains a thirty-sixth conditional resource.

## Quota and Capacity Evidence

### Mandatory quota-first result

`az quota list` was attempted first for Microsoft.Web, Microsoft.Storage, and Microsoft.Network Canada Central scopes. Each failed because `Microsoft.Quota` is not registered. Registration was not attempted.

### Microsoft.Web fallback

The supported Microsoft.Web usage API reports:

| Quota | Usage | Limit | Available | Required | Result |
|---|---:|---:|---:|---:|---|
| B1 VMs | 0 | 0 | 0 | 1 | FAIL |
| Total Regional VMs | 0 | 0 | 0 | 1 | FAIL |

The older coarse `Basic` usage also reports `0/0`. B1 is advertised in Canada Central, so this is a subscription quota blocker, not a regional product-availability rejection. Quota does not prove physical capacity; after any approved increase, rerun usage and perform Azure Validate/what-if before deployment.

### Storage fallback

`az storage account show-usage --location canadacentral` reports:

* Storage accounts: usage `0`, limit `250`, available `250`.
* Required by revised design: `2`.

### Network fallback

`az network list-usages --location canadacentral` returned `SubscriptionHasNoUsages`; `Microsoft.Network` is not registered and the subscription contains no Network resources. The design's one VNet and four private endpoints are well below published service limits, but subscription-specific Network readiness remains conditional until provider registration and a fresh usage query.

## Proposed Canada Central Names

| Resource | Proposed name | Length | Availability/constraint result |
|---|---|---:|---|
| Resource group | `rg-azfuncsmb-dev-canadacentral` | 30 | Does not exist; valid |
| Function App | `func-azfuncsmb-pcsz-cac-260806` | 30 | Globally available; valid 2-60 character site name |
| App Service plan | `func-azfuncsmb-pcsz-cac-260806-plan` | 35 | Regional/RG-scoped; within locked 40-character template limit |
| Host storage | `stazfuncsmbhostca260806` | 23 | Globally available; valid lowercase alphanumeric 3-24 |
| Target storage | `stazfuncsmbdataca260806` | 23 | Globally available; valid lowercase alphanumeric 3-24 |
| VNet | `vnet-azfuncsmb-dev-canadacentral` | 32 | Regional/RG-scoped; valid |
| Log Analytics | `log-azfuncsmb-dev-canadacentral` | 31 | Regional/RG-scoped; valid |
| Application Insights | `appi-azfuncsmb-dev-canadacentral` | 32 | Regional/RG-scoped; valid |
| Target share | `poc-data` | 8 | Account-scoped; valid |

Name availability is time-sensitive and must be rechecked immediately before validation and deployment.

## Policy Assessment

Effective current storage policies were verified through policy state and management-group policy definitions:

| Policy | Effect | Canada design impact |
|---|---|---|
| Disable public network access on Storage | Modify | Compatible; both host and target accounts must declare `publicNetworkAccess: Disabled` |
| Disable local/Shared Key authentication | Modify | Compatible; both accounts must declare `allowSharedKeyAccess: false` |
| Disable blob anonymous access | Modify | Compatible; both accounts must declare `allowBlobPublicAccess: false` |
| Azure Security Baseline storage controls | Audit/AuditIfNotExists | Private endpoints, TLS, HTTPS, and Shared Key-disabled settings align; diagnostic recommendations require later what-if/validation review |

No subscription-scope policy assignment found by the current principal targets this graph beyond Defender initiatives. The management-group assignment is effective but its full assignment/initiative cannot be read at management-group scope by the current principal. Public Function and public SCM ingress, basic-publishing credential policy resources, role assignments, and Network resources therefore remain policy-validation gates. ARM validation and what-if must be deferred until the Canada-compatible Bicep exists.

No deny assignments or resource locks were returned at subscription or current resource-group scope.

## Required Bicep Redesign

Do not edit production infrastructure during this assessment. The next implementation phase must:

1. Change safe defaults or supply a Canada parameter set:
   * `location=canadacentral`
   * Canada Function, plan, host storage, target storage, VNet, Log Analytics, and Application Insights names.
2. Introduce an explicit target-storage mode, preferably a module boundary:
   * `createTargetStorage=true` creates a new Canada `StorageV2` Standard LRS account.
   * The existing-target mode remains available only for an explicitly supplied, same-region existing account.
3. In create mode, create:
   * Target storage account with Shared Key disabled, public networking disabled, blob public access disabled, HTTPS-only, TLS 1.2+, and OAuth-default preference.
   * File service `default` with approved SMB protocol versions and seven-day-or-approved share soft delete.
   * SMB share `poc-data`, Transaction Optimized, quota 100 GiB.
4. Keep the target File private endpoint, private DNS zone/group/link, normal service URI, Function FileREST role, and optional verifier role scoped to the new Canada share.
5. Add a same-region assertion or validation test preventing a Canada Function from referencing the East US 2 target account.
6. Preserve separate host and target accounts and the FileREST/SMB protocol boundary.
7. Keep SMBOAuth as a separately authorized account mutation until the Bicep schema officially exposes the supported property; never invent a schema property.
8. Update tests and documentation for 35 baseline created resources, Canada names, no East dependency, cleanup ordering, and data disposition.
9. Add a Canada resource-group parameter file or subscription wrapper; the current Bicep is resource-group scoped and does not create the resource group.

The current `10.40.0.0/24` baseline has no overlap with Network resources in this subscription. It may remain the proposed Canada CIDR only after checking any external, peered, VPN, ExpressRoute, or other-subscription networks.

## East US 2 Ownership Inventory

Deployment: `windows-files-poc-20260805-230358`  
Correlation ID: `711f97a6-580f-42f1-9392-27629cebb74b`  
State: Failed, Incremental

### Project-created resource IDs

The deployment operations and activity log identify these exact successful project writes:

1. `/subscriptions/f941228c-d6df-4b2f-93e0-2221773d2ba1/resourceGroups/rg-azfuncsmb-dev-eastus2/providers/Microsoft.Storage/storageAccounts/stazfuncsmbpcsz260805`
2. `/subscriptions/f941228c-d6df-4b2f-93e0-2221773d2ba1/resourceGroups/rg-azfuncsmb-dev-eastus2/providers/Microsoft.Storage/storageAccounts/stazfuncsmbpcsz260805/fileServices/default`
3. `/subscriptions/f941228c-d6df-4b2f-93e0-2221773d2ba1/resourceGroups/rg-azfuncsmb-dev-eastus2/providers/Microsoft.Storage/storageAccounts/stazfuncsmbpcsz260805/fileServices/default/shares/poc-data`

The failed App Service plan resource does not exist and is not a cleanup target:

`/subscriptions/f941228c-d6df-4b2f-93e0-2221773d2ba1/resourceGroups/rg-azfuncsmb-dev-eastus2/providers/Microsoft.Web/serverfarms/func-azfuncsmb-pcsz-260805-plan`

### Current share/account metadata

* Account: StorageV2, Standard LRS, East US 2.
* Created: `2026-08-06T03:30:14.779194Z`.
* Shared Key disabled; public networking disabled; HTTPS-only; TLS 1.2.
* No private endpoint; SMBOAuth not enabled.
* Share: `poc-data`, Transaction Optimized, quota 100 GiB, unlocked, last modified `2026-08-06T03:30:35Z`.
* File share soft delete: enabled for seven days.
* Root entry count: unavailable through the current keyless path because no reachable File private endpoint exists. No file names or contents were displayed.

### Unrelated/protection resource to exclude

Do **not** explicitly delete:

`/subscriptions/f941228c-d6df-4b2f-93e0-2221773d2ba1/resourceGroups/rg-azfuncsmb-dev-eastus2/providers/Microsoft.EventGrid/systemTopics/stazfuncsmbpcsz260805-b78bab36-33b1-4d88-b4a1-2073c8c934c5`

It contains `StorageAntimalwareSubscription` and points to the Defender Storage malware-scanning endpoint. It was not present in the project deployment operations and is not project-owned. Because its source is the project storage account, Azure or Defender may remove or orphan it when the source account is later deleted; re-inventory immediately before and after cleanup, but never target it independently under this manifest.

The resource group itself and the failed deployment record are also excluded. The resource group was an existing deployment target and contains a non-project protection resource. Do not delete the resource group.

## Targeted Cleanup Manifest and Order

### Manifest

The three project-created IDs above are the complete ownership manifest. Operationally, deleting the storage account removes its file service and share as child resources. Do not issue a separate file-service deletion.

### Required pre-delete gates

1. Canada capacity, provider, policy, names, code, tests, and Azure Validate gates all pass.
2. Re-inventory the East resource group and deployment operations.
3. Establish the share's root and recursive file count through an authorized private/keyless path.
4. Record whether data must be copied to Canada or is disposable.
5. Verify no snapshots, backups, legal holds, locks, private endpoints, role assignments, or external clients depend on the account/share.
6. Obtain explicit user confirmation quoting the storage account ID and the irreversible data-loss warning.

### Deletion dependency order after confirmation

1. Stop all writers and verifier access.
2. Remove project-owned role assignments/private endpoints only if any were created after this assessment.
3. If preserving data, copy and verify hashes in Canada before deletion.
4. Delete the project storage account by exact resource ID. The file service and share cascade.
5. Verify the three manifest IDs no longer resolve.
6. Re-inventory the Event Grid protection topic; do not explicitly delete it.
7. Retain the resource group and deployment history unless separately authorized.

### Irreversible warning

Deleting the storage account deletes `poc-data` and all files, snapshots, and soft-deleted shares within it. Seven-day Azure Files share soft delete does **not** protect data when the storage account itself is deleted. Storage-account recovery may be available for up to 14 days only as a best-effort service and is not guaranteed. The old storage name may remain unavailable during recovery retention/backend cleanup. The proposed Canada design uses a different storage name and does not depend on East name release.

## Sequential Migration Gates

1. **Canada capacity/policy/names**
   * Increase and recheck B1 VMs and Total Regional VMs to at least one available each.
   * Register and verify Microsoft.Network; optionally register Microsoft.Quota.
   * Recheck policy, deny assignments, locks, names, and CIDRs.
2. **Update Bicep/docs/tests**
   * Implement Canada target creation and eliminate the cross-region existing dependency.
   * Run Bicep and full local-safe validation.
3. **Azure Validate Canada**
   * Create/use the approved Canada resource group context.
   * Run ARM validation and what-if only against the Canada-compatible graph.
   * Require no East US 2 resource references and no deletes.
4. **Explicit deletion confirmation**
   * Present the exact East manifest, content disposition, and irreversible warning.
5. **Delete targeted East resources**
   * Delete only the project storage account by exact ID and verify cascade.
   * Never delete the resource group or explicitly delete the Defender Event Grid topic under this authorization.
6. **Azure Deploy Canada**
   * Deploy only after separate deployment authorization.
7. **Verify**
   * Private endpoints/DNS, identities/RBAC, host startup, Entra ZipDeploy, HTTP/FileREST, independent SMB, equal hashes, and cleanup evidence.

## Commands Executed

Read-only commands included:

* `az quota list` for Microsoft.Web, Storage, and Network Canada Central scopes.
* Microsoft.Web location usages and B1 location listing.
* Storage and Network service-specific usage fallbacks.
* Provider/resource-type registration and location queries.
* Function runtime listing.
* Name-availability and resource-group existence checks.
* Policy assignment/state/definition, deny-assignment, and lock queries.
* Resource Graph VNet/connectivity queries.
* Deployment, deployment-operation, activity-log, resource inventory, storage account, file service, and share metadata queries.

No mutation was performed.
