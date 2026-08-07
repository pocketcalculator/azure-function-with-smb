# West US 2 Region Migration Assessment

> **Status:** Superseded Supporting Assessment — P0v4 Evidence Correction Required
>
> **CORRECTION:** The deleted West test deployment proved Windows PremiumV4
> `P0v4`, not B1. All successful-B1 claims below are superseded and must not be
> used for readiness or capacity decisions. Current authority is
> `.azure/deployment-plan.md` section 21.

Generated: 2026-08-06T16:55:14-04:00

## Scope

Assess and support implementation of the approved Windows Dedicated B1
architecture independently in West US 2. Repository implementation is now
authorized under the separate West implementation plan. Azure mutation and
deployment remain separately gated. The Canada Central assessment is retained
as historical comparison evidence.

## Fixed Context

- Subscription: `f941228c-d6df-4b2f-93e0-2221773d2ba1`
- Subscription name: `msft-mcaps-paulsczurek`
- Current resource group: `rg-azfuncsmb-dev-eastus2`
- Target region: `westus2`
- Proposed target resource group: `rg-azfuncsmb-dev-westus2`

## Mutation Boundary

Do not register providers, request quota, create or delete resources, deploy,
publish, change RBAC or policy, enable SMB OAuth, edit production
infrastructure/runtime/documentation, commit, push, or change branches.

## Executive Decision

**West US 2 is confirmed as the implementation target.**

The legacy Microsoft.Web usage API reports West US 2 `Basic` usage `0`, limit
`-1`, unit `Cores`. `-1` is the service sentinel indicating that this endpoint
does not expose a finite Basic tier-specific quota. B1 is advertised in West
US 2. By comparison, the same API reports Canada Central Basic `0/0`.

The current Microsoft.Web API reports West US 2 `Total Regional VMs` usage
`0`, limit `0`, available `0`, but the user's successful P0v4 create/delete in
West US 2 proves this telemetry is not a complete admission decision. Treat
the quota signals as contradictory and execution-time capacity as an Azure
Validate/deployment gate rather than a repository implementation blocker.

On 2026-08-06, the user separately authorized provider registration only.
Prechecks showed `Microsoft.Network`, `Microsoft.Compute`, and
`Microsoft.Quota` were all `NotRegistered`. Azure CLI registered exactly those
three providers with explicit subscription scope and waited for each to reach
`Registered`. Provider registration is subscription-wide, not regional.

Quota API visibility is now available. It confirms a West US 2 Total Regional
VM limit of `0`; the quota API usage value is `-1` (not exposed), while the
Microsoft.Web usage fallback reports actual usage `0` and limit `0`.

Subsequent user-directed activity left `rg-azfuncsmb-dev-eastus2` empty and
removed the temporary West app/plan. This assessment did not perform those
deletions. The empty RG does not by itself prove subscription-wide absence of
every historical storage or Defender-managed resource. Reconcile inventory by
resource ID/name and Resource Graph before making a complete-absence or
cleanup claim. The former cleanup manifest is historical.

## Pass/Fail Matrix

| Lane | Result | Read-only evidence |
|---|---|---|
| Subscription context | PASS | Correct subscription is Enabled |
| App Service/Functions in West US 2 | PASS for availability | `serverFarms` and `sites` list West US 2; B1 location list contains West US 2 |
| Windows .NET 8 isolated | PASS | Windows runtime list contains `dotnet-isolated` version `8` |
| Basic/B1 tier-specific quota | CONDITIONAL PASS | Legacy API: Basic usage `0`, limit `-1`; no finite Basic cap exposed; B1 is advertised |
| Total Regional VM quota | INCONCLUSIVE | Quota API limit `0`, usage sentinel `-1`; Web fallback `0/0`; successful P0v4 create/delete is supporting evidence |
| Physical App Service capacity | PRACTICAL PASS FOR P0v4 PLANNING | Intended P0v4 was created and deleted successfully; ARM validation/what-if and fresh deployment remain authoritative gates |
| VNet integration | PASS for provider/quota readiness | Network registered; VNet usage `0/1000` |
| Private endpoints | PASS for provider/quota readiness | Network registered; private endpoint usage `0/65536` |
| Private DNS zones and links | PASS for provider readiness | Global resource types; Network registered |
| StorageV2/Azure Files | PASS | Storage account and file-service resource types list West US 2 |
| Storage account quota | PASS | Usage `1`, limit `250`, available `249`; two new accounts required |
| Network limits | PASS | VNet `0/1000`, private endpoints `0/65536`; design requires one and four |
| Log Analytics | PASS | Provider registered; West US 2 supported; current regional count `1` |
| Application Insights | PASS | Provider registered; West US 2 supported; current regional count `0` |
| Role assignments | PASS for availability | Authorization provider registered; assignments are scope resources |
| Function global name | PASS | Currently available |
| Host and target storage global names | PASS | Both currently available |
| Regional names | PASS | RG absent and derived names satisfy constraints |
| Storage governance policies | PASS-compatible | Shared Key-disabled, public-network-disabled, anonymous-access-disabled design matches effective controls |
| Security baseline policies | PASS-compatible/advisory | Current storage actions are Audit/AuditIfNotExists |
| Public Function and SCM policy compatibility | NOT YET CONFIRMED | Requires validation/what-if against the future West-compatible template |
| CIDR overlap inside subscription | PASS | No VNets, gateways, connections, or ExpressRoute circuits found |
| Current Bicep West independence | **FAIL** | Target account/share remain fixed existing East US 2 resources |
| SMB OAuth and verifier design | CONDITIONAL | Feature/client model is region-independent; account enablement and client prerequisites remain manual gates |
| Former East resource group | PASS for absence | ARG and direct CLI return zero resources; RG remains |
| Former East data disposition | UNVERIFIED/HISTORICAL | Resources are absent; no retained data/hash proof was observed by this assessment |

## Complete 35-Resource Graph

All regional resource families required by the redesigned graph list West US 2,
or are global/scope child resources:

| Group | Count | Resources | West US 2 disposition |
|---|---:|---|---|
| Web | 5 | P0v4 plan, Function App, app settings, FTP policy, SCM policy | Supported/inherited |
| VNet/subnets | 4 | VNet, integration subnet, private-endpoint subnet, verifier subnet | Supported; provider and quota gates pass |
| Private DNS | 8 | Four zones and four VNet links | Global; provider gate passes |
| Private Link | 8 | Four private endpoints and four zone groups | Supported/inherited; provider and quota gates pass |
| Storage | 4 | Host account, target account, target file service, target share | Supported/inherited |
| Monitoring | 2 | Log Analytics and Application Insights | Supported |
| Required RBAC | 4 | Blob owner, Table contributor, Metrics publisher, FileREST share role | Scope resources |
| **Baseline** | **35** | Complete West-created graph | Service availability passes |

The optional verifier `Storage File Data SMB MI Admin` role is a thirty-sixth
conditional resource.

## Quota and Capacity Evidence

### Mandatory quota-first result

After the explicitly authorized provider registration, `az quota list` and
`az quota usage list` succeeded for Microsoft.Web, Microsoft.Storage, and
Microsoft.Network West US 2 scopes:

| Provider/quota | Usage | Limit | Required | Result |
|---|---:|---:|---:|---|
| Microsoft.Web Total Regional VMs (`*`) | `-1` sentinel | 0 | 1 | INCONCLUSIVE |
| Microsoft.Storage Storage Accounts | 1 | 250 | 2 | PASS |
| Microsoft.Network Virtual Networks | 0 | 1000 | 1 | PASS |
| Microsoft.Network Private Endpoints | 0 | 65536 | 4 | PASS |

The Microsoft.Web quota usage API does not expose a numeric usage value for
this quota. The service-specific fallback supplies actual usage `0`.

### Microsoft.Web fallback

| Quota/API | Usage | Limit | Available | Required | Result |
|---|---:|---:|---:|---:|---|
| Basic cores, API `2024-04-01` | 0 | -1 | Not numerically exposed | B1/one instance | CONDITIONAL PASS |
| Total Regional VMs, API `2026-07-15` | 0 | 0 | 0 | 1 | INCONCLUSIVE |

The older Basic result must not be interpreted as infinite physical capacity.
It means there is no finite Basic limit exposed by that API for West US 2. B1
location availability and the practical create/delete test pass; fresh ARM
validation and an authorized deployment remain the final admission gates.

Comparison:

| Region | Basic | Total Regional VMs | Current readiness |
|---|---|---|---|
| West US 2 | Historical Basic `0/-1` | `0/0` | P0v4 accepted previously; fresh admission awaits validation |
| Canada Central | `0/0` | `0/0` | Blocked |

West US 2 is preferable because the Basic-specific Canada blocker is absent.
The subsequent transient deployment shows that Total Regional VMs `0/0` cannot
be treated as a complete B1 admission decision. Fresh admission for the new
project-owned plan remains an execution-time validation.

## Post-Registration Web App Evidence Reconciliation

Read-only reconciliation at 2026-08-06T17:21:12-04:00 found:

- Active West US 2 App Service plans: `0`.
- Active West US 2 Web/Function Apps: `0`.
- Resource Graph, `az appservice plan list`, `az webapp list`, and ARM resource
  inventory agree.

The only recent App Service lifecycle in the confirmed subscription is
unambiguous:

| Resource | Safe metadata |
|---|---|
| App | `azfuncsmb` |
| Plan | `ASP-rgazfuncsmbdeveastus2-96c9` |
| Resource group | `rg-azfuncsmb-dev-eastus2` |
| Deleted-site geo region | `West US 2` |
| Plan create/update succeeded | `2026-08-06T20:54:30Z` |
| App create/update succeeded | `2026-08-06T20:55:22Z` |
| Deleted app record | ID `7363235`, deleted `2026-08-06T21:13:16.7261165Z` |
| Plan deletion succeeded | `2026-08-06T21:13:31Z` |
| Final app deletion event | `2026-08-06T21:14:02Z` |

The app was therefore deployed in West US 2 despite the East-named resource
group, then deliberately deleted to release capacity. The user clarified that
this deployment is evidence West US 2 accepted the intended SKU. No current
plan remains to inspect or share.

### Sharing assessment

If a surviving plan were confirmed as Windows Basic B1, a Windows Function App
in the same subscription and region could technically target it. That would
still require policy validation, sufficient shared CPU/memory capacity,
compatible VNet integration, and an explicit ownership decision.

Sharing is not the approved default because plan workers, scaling, cost,
capacity pressure, and failure domain would be shared with the unrelated web
app. The current redesign assumes a project-owned plan for predictable
isolation. No reuse or modification is authorized.

The observed plan is deleted, so reuse is neither available nor planned. User
evidence establishes that West US 2 accepted the intended P0v4 SKU. A separate
new project-owned P0v4 plan is therefore an evidence-supported validation
candidate, while execution-time admission still requires Azure validation and
an authorized deployment.

### Quota signal interpretation after deletion

The post-deletion signals remain:

| Source | Signal | Meaning |
|---|---|---|
| Quota API limit | Total Regional VMs `0` | Reported regional ceiling is zero |
| Quota API usage | `-1` | Usage is unsupported/not numerically exposed |
| Legacy Web usage | Basic `0/-1` | No finite Basic tier cap exposed; not unlimited-capacity proof |
| Current Web usage | Total Regional VMs `0/0` | No current usage after deletion and reported zero limit |

These APIs are internally inconsistent with the observed successful P0v4
deployment. The deployment and subsequent deletion are stronger evidence that
`0/0` is not a complete B1 admission signal for this subscription/region.

The safe conclusion is:

1. Reuse is prohibited by the clarified plan and impossible because no West
   plan exists.
2. Capacity released successfully: active West plans `0`, active West apps `0`.
3. A separate P0v4 plan can proceed to ARM validation/what-if after the approved
   West-compatible template exists.
4. Deployment remains separately authorized and is the final capacity proof.

### Storage fallback

`az storage account show-usage --location westus2` reports:

- Storage accounts: usage `1`, limit `250`, available `249`.
- Required by the West redesign: `2`.
- Result: PASS with `247` accounts remaining after the proposed deployment.

### Network fallback and published limits

After registration, both quota API and `az network list-usages` return current
West US 2 values:

- Virtual Networks: usage `0`, limit `1000`; one required.
- Private Endpoints: usage `0`, limit `65536`; four required.
- Subnets per VNet: limit `3000`; three required.

The Network quota/provider gate now passes.

## Proposed West US 2 Names

| Resource | Proposed name | Length | Result |
|---|---|---:|---|
| Resource group | `rg-azfuncsmb-dev-westus2` | 24 | Does not exist; valid |
| Function App | `func-azfuncsmb-pcsz-wus2-260806` | 31 | Globally available; valid |
| App Service plan | `func-azfuncsmb-pcsz-wus2-260806-plan` | 36 | Regional/RG-scoped; valid |
| Host storage | `stafsmbhostwus2260806` | 21 | Globally available; valid |
| Target storage | `stafsmbdatawus2260806` | 21 | Globally available; valid |
| VNet | `vnet-azfuncsmb-dev-westus2` | 26 | Regional/RG-scoped; valid |
| Log Analytics | `log-azfuncsmb-dev-westus2` | 25 | Regional/RG-scoped; valid |
| Application Insights | `appi-azfuncsmb-dev-westus2` | 26 | Regional/RG-scoped; valid |
| Target share | `poc-data` | 8 | Account-scoped; valid |

Global availability is time-sensitive and must be rechecked immediately before
validation and deployment.

## Provider and Policy Assessment

| Provider | State |
|---|---|
| Microsoft.Web | Registered |
| Microsoft.Storage | Registered |
| Microsoft.Network | **Registered on 2026-08-06 under explicit authorization** |
| Microsoft.Compute | **Registered on 2026-08-06 under explicit authorization** |
| Microsoft.OperationalInsights | Registered |
| Microsoft.Insights | Registered |
| Microsoft.Authorization | Registered |
| Microsoft.Quota | **Registered on 2026-08-06 under explicit authorization** |

`Microsoft.Network` registration is subscription-wide. It is not necessary to
register it separately for each Azure region.

Effective storage governance remains compatible with the redesign:

- Storage public networking must be disabled.
- Storage Shared Key/local authentication must be disabled.
- Blob anonymous public access must be disabled.
- Security baseline storage policies are Audit/AuditIfNotExists.

No subscription/current-RG locks or deny assignments were returned. The current
principal still cannot prove the complete management-group initiative impact
on public Function and SCM ingress. That remains a future ARM validation and
what-if gate; no validation was run during this assessment.

## Approved West US 2 Bicep Redesign

The authorized repository implementation phase must:

1. Use `location=westus2` and the approved West names.
2. Introduce explicit target-storage create/existing modes.
3. In West create mode, create `stafsmbdatawus2260806`, file service
   `default`, and `poc-data` in West US 2.
4. Harden both accounts with Shared Key disabled, public networking disabled,
   anonymous blob access disabled, HTTPS-only, TLS 1.2+, and OAuth-default
   preference.
5. Resolve the target File private endpoint, DNS, Function FileREST URI and
   share role, and optional verifier role to the West target.
6. Add validation that prevents West compute from referencing an East account.
7. Preserve separate host/target accounts and the FileREST/SMB protocol
   boundary.
8. Update tests and documentation for 35 baseline resources and safe
   deploy-before-delete migration ordering.
9. Add an approved West resource-group parameter file or subscription wrapper.

SMBOAuth remains a separately authorized post-deployment account prerequisite
until the selected Bicep schema officially exposes it. Do not invent a Bicep
property.

The existing `10.40.0.0/24` proposal has no overlap with Network resources in
this subscription. External, peered, VPN, ExpressRoute, and other-subscription
networks must still be checked before implementation.

## SMB OAuth and Independent Client

Managed-identity Azure Files SMB (`SMBOAuth`) is region-independent for the
selected account design. The verifier still requires:

1. Separate authorization to enable SMBOAuth and verify the account property.
2. A dedicated verifier managed identity.
3. Conditional, deterministic `Storage File Data SMB MI Admin` at the exact
   `poc-data` share scope.
4. A supported nondomain-joined Windows VM/client using
   `AzFilesSmbMIClient`.
5. Private DNS, target File private endpoint reachability, and TCP 445.
6. Time-bounded role cleanup after equal-hash proof.

The Function remains FileREST/HTTPS-only and does not mount SMB.

## Historical East US 2 Ownership and Cleanup Manifest

> Superseded: read-only verification now shows this resource group is empty.
> The IDs below are retained only as historical ownership evidence.

Deployment: `windows-files-poc-20260805-230358`  
Correlation ID: `711f97a6-580f-42f1-9392-27629cebb74b`

Project-created IDs:

1. `/subscriptions/f941228c-d6df-4b2f-93e0-2221773d2ba1/resourceGroups/rg-azfuncsmb-dev-eastus2/providers/Microsoft.Storage/storageAccounts/stazfuncsmbpcsz260805`
2. `/subscriptions/f941228c-d6df-4b2f-93e0-2221773d2ba1/resourceGroups/rg-azfuncsmb-dev-eastus2/providers/Microsoft.Storage/storageAccounts/stazfuncsmbpcsz260805/fileServices/default`
3. `/subscriptions/f941228c-d6df-4b2f-93e0-2221773d2ba1/resourceGroups/rg-azfuncsmb-dev-eastus2/providers/Microsoft.Storage/storageAccounts/stazfuncsmbpcsz260805/fileServices/default/shares/poc-data`

Do not explicitly delete:

`/subscriptions/f941228c-d6df-4b2f-93e0-2221773d2ba1/resourceGroups/rg-azfuncsmb-dev-eastus2/providers/Microsoft.EventGrid/systemTopics/stazfuncsmbpcsz260805-b78bab36-33b1-4d88-b4a1-2073c8c934c5`

It and `StorageAntimalwareSubscription` are Defender-created protection
resources, not project deployment outputs. Do not delete the resource group.

Deleting the storage account cascades the file service/share and can destroy
all data. Share soft delete does not protect data when the account is deleted;
storage-account recovery is best effort and not guaranteed.

## Safe Sequential Migration Gates

The safe sequence supersedes any earlier delete-before-build ordering:

1. **Capacity/provider/policy/names**
   - Treat the `0/0` Total Regional VM signal as unresolved rather than a
     definitive B1 rejection because a West App Service plan was created.
   - Recheck quota and use later ARM validation/what-if; a quota request remains
     an option only if B1 admission is actually rejected.
   - Microsoft.Network, Microsoft.Compute, and Microsoft.Quota registration is complete.
   - Recheck Basic, total regional capacity, policies, names, and CIDRs.
2. **Update Bicep/docs/tests**
   - Implement the independent West target and remove every East dependency.
   - Run Bicep and complete local-safe validation.
3. **Azure Validate West**
   - Run ARM validation and what-if only after a West-compatible template exists.
   - Require no East references and no deletes.
4. **Deploy West under separate authorization**
   - Deploy the complete 35-resource target graph.
5. **Prove the independent target**
   - Verify private DNS/endpoints, identity/RBAC, host startup, Entra ZipDeploy,
     FileREST, independent SMB, generated test data, and equal SHA-256 hashes.

No coordinator cleanup step remains for the user-deleted temporary app/plan.
Before claiming all East project resources are gone, perform a read-only
subscription-wide inventory reconciliation. Never target Defender-managed or
unrelated resources.

## Immediate Read-Only Gate Matrix

| Gate | Result | Exact evidence |
|---|---|---|
| Identified test RG | PASS with naming note | Activity logs identify `rg-azfuncsmb-dev-eastus2`; no separate West-named test RG exists |
| Test RG empty | PASS | Resource Graph count `0`; direct CLI `[]`; RG still exists |
| West App Service test plan absent | PASS | Resource Graph and direct App Service plan list return `0` |
| West Web Apps absent | PASS | Resource Graph and direct Web App list return `0` |
| Prior East storage/protection IDs absent | PASS | ARM returns `ResourceNotFound` |
| Microsoft.Network | PASS | Registered |
| Microsoft.Compute | PASS | Registered |
| Microsoft.Quota | PASS | Registered |
| P0v4 practical signal | PASS with caveat | West P0v4 previously created successfully; ARM validation/what-if remain authoritative |
| Total Regional VM signal | INCONCLUSIVE | Quota limit `0`, usage `-1`; Web fallback `0/0`, contradicted by successful create/delete |
| Target RG name | PASS | `rg-azfuncsmb-dev-westus2` does not exist |
| Function global name | PASS | Available |
| Host storage global name | PASS | Available |
| Target storage global name | PASS | Available |
| West Bicep modification readiness | PASS | New West-local target account/file service/share is now mandatory |
| Azure Prepare readiness | PASS | West repository implementation is authorized and in progress |
| Azure Validate readiness | **BLOCKED** | Current Bicep still references absent East resources; implement/build/test West template and set plan Ready for Validation first |

## Exact Next Decision

The old plan is gone and must not be reused. Implement the West-specific
Bicep/docs/tests/evidence batch using a separate project-owned P0v4 plan and new
West-local target storage/share. After local build/static tests and reviewers
pass, update the plan to Ready for Validation and invoke Azure Validate before
any deployment.

## Commands Executed

The only Azure mutations were the explicitly authorized, subscription-scoped
registrations:

- `az provider register --subscription <id> --namespace Microsoft.Network --wait`
- `az provider register --subscription <id> --namespace Microsoft.Compute --wait`
- `az provider register --subscription <id> --namespace Microsoft.Quota --wait`

Read-only follow-up commands included provider verification, quota list/usage
queries, Microsoft.Web usage fallbacks, and Storage/Network usage queries.

This assessment performed no quota request, resource creation/deletion,
policy/RBAC change, deployment, or cleanup. The now-observed empty resource
group resulted from user-directed activity outside this read-only turn.
