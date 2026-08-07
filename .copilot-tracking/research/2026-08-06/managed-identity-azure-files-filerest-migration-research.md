<!-- markdownlint-disable-file -->

# Task Research: managed-identity-azure-files-filerest-migration

| Field | Value |
|-------|-------|
| Date | 2026-08-06 |
| Researcher / agent | Neo / rpi-research |
| Status | Complete |
| Artifact path | `.copilot-tracking/research/2026-08-06/managed-identity-azure-files-filerest-migration-research.md` |

## Research Brief

* What to research: Migration of the existing .NET 8 isolated Function from
  shared-key `ShareClient` authentication to system-assigned managed identity
  for Azure Files FileREST through a private endpoint.
* Why it matters: Establish whether the requested design is supported and
  provide evidence precise enough for later runtime and infrastructure planning.
* Audience or intended use: Paul Sczurek and the Squad members who would plan
  and implement runtime, infrastructure, validation, and operations changes.
* Scope: Current `src/**`; current infrastructure and planning/evidence/decision
  artifacts; Azure Files OAuth, RBAC, private networking, Azure Identity, and
  `Azure.Storage.Files.Shares` 12.27.1.
* Non-goals: No edits to runtime, infrastructure, README, deployment plan,
  decisions, or Azure resources. No deployment or role assignment.
* Criteria: Primary Microsoft documentation, direct installed-package reflection,
  and Microsoft SDK source/changelog. Unsupported or contradictory areas remain
  explicit.
* Requested outputs: Runtime migration plan, required roles/settings,
  compatibility risks, changed tests/error mappings, and validation matrix.
* Output mode: analysis, explicitly preparing a later plan when the hosting
  blocker is resolved.

## Research Parameters

| Field | Value |
|-------|-------|
| Research question | Can the existing Function safely use system-assigned identity for FileREST through a private endpoint, and what exact changes and risks apply? |
| Codebase scope | `src/**`, `infra/main.bicep`, `.azure/deployment-plan.md`, `.squad/decisions.md`, and `.copilot-tracking/**` |
| External scope | Microsoft Learn, Microsoft REST/ARM/Bicep references, Microsoft Azure SDK source/API documentation |
| Research posture | balanced |
| Posture provenance | Default for a bounded migration assessment with cross-domain uncertainty |
| Explicit limits | Assessment only; no implementation, documentation, infrastructure, decision, or Azure mutations |
| Completion basis | Every requested verification has authoritative evidence or a named residual gap |
| Resolved evidence root | `.copilot-tracking/research/2026-08-06/` |

## Extension Registry and Provenance

| Kind | Candidate | Provenance and authority | Disposition |
|------|-----------|--------------------------|-------------|
| Instruction | `.github/copilot-instructions.md` | Repository-wide Squad context and boundaries | Selected; canary was present |
| Instruction | Existing plan `applyTo` instruction | Governs the older changes record, not this artifact | Used only as read-only history |
| Skill | `rpi-research` | Evidence-first, three-wave research contract | Selected |
| Specialist | None | Parent did not request nested delegation | Inline research used |

## User Participation and Direction Controls

No intake question was needed: the caller supplied the target version, required
verifications, evidence standard, scope, and non-goals.

| Control | Direction | Effect |
|---------|-----------|--------|
| Narrow | Existing .NET 8 isolated Function and FileREST path | SMB mounting and SMB identity are out of scope |
| Change | Shared key/public endpoint to system-assigned identity/private endpoint | Previous POC concessions are migration baseline only |
| Exclude | Runtime, infra, README, deployment plan, decisions, Azure resources | Only this research artifact was written |
| Evidence | Authoritative citations and direct SDK inspection | Community inference cannot settle material claims |

## Research Questions

| ID | Question | Status |
|----|----------|--------|
| Q1 | Does SDK 12.27.1 support `ShareClient(Uri, TokenCredential)` and the required service versions/features? | Answered |
| Q2 | Must Azure Files OAuth over REST be enabled by a storage/file-service property? | Answered |
| Q3 | Which exact roles/dataActions cover the current operation sequence? | Answered |
| Q4 | Can propagation/caching affect first invocation? | Answered |
| Q5 | What application configuration and credential registration must change? | Answered |
| Q6 | What local-development behavior is possible without secrets? | Answered |
| Q7 | What private endpoint/DNS and hosting requirements apply? | Answered; hosting blocker found |
| Q8 | Are there SDK gaps for metadata, lease, rename, and cleanup under OAuth? | Partially answered; deployed validation remains required |
| Q9 | Which tests and error mappings change? | Answered |

## Prior Knowledge Gate

The prior design correctly separates Function-to-share FileREST from independent
SMB access. The existing publication sequence—unique staging file, complete
upload, rename without replacement, and lease/metadata-protected cleanup—remains
the behavior to preserve. Prior managed-identity notes were treated as claims
and revalidated against current SDK 12.27.1 and current Microsoft guidance.

## Research Cycle Log

### Cycle 1

#### Wave 1: Wider

* Inspected current package references, startup registration, operation sequence,
  app settings, hosting plan, network configuration, and existing decisions.
* Surveyed current Azure Files OAuth, built-in roles, Functions hosting/networking,
  private endpoint DNS, Azure Identity, Azurite, and RBAC guidance.
* Reflection: Runtime OAuth is supported, but private endpoint reachability is
  incompatible with the existing Windows Consumption hosting plan.

#### Wave 2: Deeper

* Reflected the installed 12.27.1 assembly to confirm the exact token constructor,
  service-version enum, and current file/lease method surfaces.
* Inspected the matching Microsoft SDK source and changelog. SDK 12.20.0 added
  token authentication for all APIs; 12.27.1 defaults to service version
  `2026-06-06`.
* Queried Azure CLI's current built-in role definitions to capture exact IDs and
  dataActions.
* Mapped the existing create/upload/rename/get-properties/lease/delete sequence
  to read/write/delete plus backup-semantics permissions.
* Reflection: `Storage File Data Privileged Contributor` covers the sequence,
  but overgrants ACL modification; scoping and a separate target account matter.

#### Wave 3: Contrarian

* Tested the assumption that constructor availability proves end-to-end support.
  It does not: service version, backup intent, RBAC, network/DNS, and hosting are
  independent gates.
* Found stale/contradictory documentation: current SDK constructor remarks still
  describe limited share-level token operations, while the SDK changelog states
  token support for all APIs since 12.20.0. Lease and metadata REST pages include
  an old “Only the account owner” authorization sentence while also explicitly
  defining the OAuth request-intent header.
* Tested the assumption that an “OAuth enable” File service setting exists. The
  current File service ARM schema exposes CORS, protocol settings, and retention,
  but no REST OAuth enable property.
* Tested the assumption that the current account can simply become private.
  Windows Consumption lacks outbound VNet integration, and the same account
  currently hosts Function content/host storage and target data.
* Reflection: The runtime can migrate, but the requested private-endpoint design
  cannot be implemented on the current hosting topology.

#### Parent Synthesis and Disposition

| Material claim | Evidence | Disposition | Rationale |
|----------------|----------|-------------|-----------|
| SDK 12.27.1 supports token construction and the current methods | C1-C3, W1-W4 | Accepted | API docs, source, changelog, and reflection agree |
| A File service OAuth enable property is required | W5-W7 | Rejected | OAuth is gated by version, intent, and RBAC; no such ARM property exists |
| Control-plane Contributor authorizes data writes | W8-W10 | Rejected | Contributor has no dataActions |
| Current Windows Consumption can reach a private endpoint | C8-C9, W11-W14 | Rejected | It has no outbound VNet integration |
| Current cleanup is proven end-to-end under OAuth | W3, W15-W17 | Deferred | Static support exists, but authoritative pages conflict and no deployed test has run |

#### Cycle Re-entry Evaluation

* Another complete cycle needed: no.
* Stop basis: All requested areas are covered; remaining uncertainty requires
  an authorized deployed validation environment rather than more desk research.
* Planning readiness effect: **Not ready for an implementation plan that assumes
  the current Windows Consumption host.** Ready for a hosting-decision plan.

## Evidence Log

### Codebase Evidence

| ID | Claim / finding | Location | Confidence |
|----|-----------------|----------|------------|
| C1 | The project pins `Azure.Storage.Files.Shares` 12.27.1 and has no `Azure.Identity` package. | `src/AzureFunctionWithSmb.csproj:12` | High |
| C2 | Startup requires `TargetFilesConnection` and `TargetFilesShareName`, constructs `ShareClient(connectionString, shareName)`, and registers it singleton. | `src/Program.cs:6-15,32-36` | High |
| C3 | Direct assembly reflection confirmed public `ShareClient(Uri, TokenCredential, ShareClientOptions)`, service versions through `V2026_06_06`, and the methods used by the app. | Installed NuGet package `Azure.Storage.Files.Shares/12.27.1` | High |
| C4 | The write sequence creates a metadata-tagged staging file, uploads a range, and renames it without replacement. | `src/WriteFile.cs:122-213` | High |
| C5 | Cleanup acquires a lease, reads metadata, deletes with the lease condition, and releases the lease if needed. | `src/WriteFile.cs:293-364` | High |
| C6 | Storage calls catch `RequestFailedException`; token acquisition exceptions are not currently controlled. | `src/WriteFile.cs:134,156,185,202,339,355` | High |
| C7 | Local settings use Azurite for host storage and a target Azure Files connection string. | `src/local.settings.json.example:4-7` | High |
| C8 | Infrastructure enables shared key/public storage and supplies the target connection string. | `infra/main.bicep:61-63,121-128` | High |
| C9 | Infrastructure uses Windows Consumption `Y1`/Dynamic. | `infra/main.bicep:94-107` | High |
| C10 | The approved decision preserves staging/rename and warns of post-commit rename ambiguity. | `.squad/decisions.md:26-29` | High |
| C11 | The deployment plan already identifies separate-account managed-identity FileREST as a production follow-up. | `.azure/deployment-plan.md:201-217,342` | High |

### External Evidence

| ID | Claim / finding | Source | Retrieved | Confidence |
|----|-----------------|--------|-----------|------------|
| W1 | `ShareClient(Uri, TokenCredential, ShareClientOptions)` is present in package 12.27.1 and requires `ShareTokenIntent` for token auth. | [ShareClient constructors](https://learn.microsoft.com/en-us/dotnet/api/azure.storage.files.shares.shareclient.-ctor?view=azure-dotnet) | 2026-08-06 | High |
| W2 | `ShareTokenIntent.Backup` is the available token intent. | [ShareTokenIntent](https://learn.microsoft.com/en-us/dotnet/api/azure.storage.files.shares.models.sharetokenintent?view=azure-dotnet) | 2026-08-06 | High |
| W3 | SDK 12.20.0 added token authentication for all APIs; 12.27.1 is current and includes later versions/fixes. | [Azure.Storage.Files.Shares changelog](https://github.com/Azure/azure-sdk-for-net/blob/e6cb2e254d405749603377c499ce123378d15385/sdk/storage/Azure.Storage.Files.Shares/CHANGELOG.md) | 2026-08-06 | High |
| W4 | SDK 12.27.1 defaults `ShareClientOptions` to service version `V2026_06_06`, well above the OAuth minimum. | [ShareClientOptions constructor](https://learn.microsoft.com/en-us/dotnet/api/azure.storage.files.shares.shareclientoptions.-ctor?view=azure-dotnet) | 2026-08-06 | High |
| W5 | File/directory OAuth requires REST API 2022-11-02+; FileService/FileShare management requires 2024-11-04+. | [Azure Files OAuth over REST](https://learn.microsoft.com/en-us/azure/storage/files/authorize-oauth-rest) | 2026-08-06 | High |
| W6 | OAuth calls require explicit backup intent and privileged backup-semantics dataActions. | [Azure Files OAuth over REST](https://learn.microsoft.com/en-us/azure/storage/files/authorize-oauth-rest) | 2026-08-06 | High |
| W7 | Current File service ARM/Bicep schema has no OAuth enable property. Storage account `defaultToOAuthAuthentication` exists but selects an authorization preference; it is not the FileREST OAuth capability gate. | [File service Bicep reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.storage/storageaccounts/fileservices), [Storage account Bicep reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.storage/storageaccounts) | 2026-08-06 | High |
| W8 | Privileged Contributor ID is `69566ab7-960f-475b-8e7c-b3118f30c6bd`; it has file read/write/delete, modify-permissions, and write-backup-semantics dataActions. | [Built-in Storage roles](https://learn.microsoft.com/en-us/azure/role-based-access-control/built-in-roles/storage) and read-only `az role definition list` | 2026-08-06 | High |
| W9 | Privileged Reader ID is `b8eda974-7b85-4f76-af95-65846b26df6d`; it has file read and read-backup-semantics only. | [Built-in Storage roles](https://learn.microsoft.com/en-us/azure/role-based-access-control/built-in-roles/storage) and read-only `az role definition list` | 2026-08-06 | High |
| W10 | Control-plane Contributor ID `b24988ac-6180-42a0-ab88-20f7382dd24c` has no dataActions and therefore does not authorize file data operations. | [Azure role definitions](https://learn.microsoft.com/en-us/azure/role-based-access-control/role-definitions) and read-only `az role definition list` | 2026-08-06 | High |
| W11 | Windows Consumption has no outbound VNet integration; Premium and Dedicated do. Flex supports VNet integration but not Windows. | [Functions networking options](https://learn.microsoft.com/en-us/azure/azure-functions/functions-networking-options), [Functions hosting](https://learn.microsoft.com/en-us/azure/azure-functions/functions-scale) | 2026-08-06 | High |
| W12 | Consumption cannot use a network-secured storage account. | [Functions storage considerations](https://learn.microsoft.com/en-us/azure/azure-functions/storage-considerations) | 2026-08-06 | High |
| W13 | A File private endpoint uses target subresource `file`; clients keep using `https://<account>.file.core.windows.net`, not the `privatelink` hostname. | [Storage private endpoints](https://learn.microsoft.com/en-us/azure/storage/common/storage-private-endpoints) | 2026-08-06 | High |
| W14 | The private DNS zone is `privatelink.file.core.windows.net` and must be linked/resolvable from the Function integration VNet; custom DNS must forward/delegate correctly. | [Private endpoint DNS](https://learn.microsoft.com/en-us/azure/private-link/private-endpoint-dns), [Storage private endpoints](https://learn.microsoft.com/en-us/azure/storage/common/storage-private-endpoints) | 2026-08-06 | High |
| W15 | Rename supports OAuth backup intent with API 2022-11-02+ and remains SMB-only. | [Rename File](https://learn.microsoft.com/en-us/rest/api/storageservices/rename-file) | 2026-08-06 | High |
| W16 | Lease File defines OAuth backup intent for 2022-11-02+, but its authorization section still says “Only the account owner,” creating documentation tension. | [Lease File](https://learn.microsoft.com/en-us/rest/api/storageservices/lease-file) | 2026-08-06 | Medium |
| W17 | Set File Metadata similarly defines OAuth backup intent but retains the same legacy authorization sentence. | [Set File Metadata](https://learn.microsoft.com/en-us/rest/api/storageservices/set-file-metadata) | 2026-08-06 | Medium |
| W18 | Direct RBAC role assignment changes can take up to 10 minutes; newly created principals can also have replication delay. | [Troubleshoot Azure RBAC](https://learn.microsoft.com/en-us/azure/role-based-access-control/troubleshooting) | 2026-08-06 | High |
| W19 | Managed-identity group/role membership claims can remain cached for around 24 hours and cannot be force-refreshed. | [Managed identity best practices](https://learn.microsoft.com/en-us/entra/identity/managed-identities-azure-resources/managed-identity-best-practice-recommendations) | 2026-08-06 | High |
| W20 | `DefaultAzureCredential` supports local developer tools and managed identity; Microsoft now recommends a specific credential in production. | [Credential chains](https://learn.microsoft.com/en-us/dotnet/azure/sdk/authentication/credential-chains), [DefaultAzureCredential](https://learn.microsoft.com/en-us/dotnet/api/azure.identity.defaultazurecredential?view=azure-dotnet) | 2026-08-06 | High |
| W21 | `ManagedIdentityCredential(ManagedIdentityId.SystemAssigned)` explicitly selects the system-assigned identity. | [ManagedIdentityCredential](https://learn.microsoft.com/en-us/dotnet/api/azure.identity.managedidentitycredential.-ctor?view=azure-dotnet), [SystemAssigned](https://learn.microsoft.com/en-us/dotnet/api/azure.identity.managedidentityid.systemassigned?view=azure-dotnet) | 2026-08-06 | High |
| W22 | Azurite supports Blob, Queue, and Table only, not Azure Files. | [Use Azurite](https://learn.microsoft.com/en-us/azure/storage/common/storage-use-azurite) | 2026-08-06 | High |
| W23 | Local Azure Identity can use signed-in Azure CLI, Azure PowerShell, Visual Studio, VS Code, or Azure Developer CLI credentials without application secrets. | [Local developer authentication](https://learn.microsoft.com/en-us/dotnet/azure/sdk/authentication/local-development-dev-accounts) | 2026-08-06 | High |

### Contradictions / Conflicts

* The 12.27.1 `ShareClient` constructor remarks still describe only a few
  share-level token operations, but the authoritative SDK changelog states that
  12.20.0 added token auth for all APIs. This does not affect the current app,
  which operates on derived file clients against a precreated share. Treat
  share-management OAuth as a separate validation concern. (W1, W3, W5)
* Lease and metadata REST pages explicitly document OAuth request intent while
  retaining “Only the account owner may call this operation.” The OAuth article,
  SDK support, and request-header definition support OAuth, but the cleanup path
  must be proven against Azure before acceptance. (W5, W16, W17)

## Findings Mapped to Questions

### Q1 — SDK and API compatibility

**Finding:** Yes. Package 12.27.1 exposes
`ShareClient(Uri, TokenCredential, ShareClientOptions)`. Token authentication
requires HTTPS and `ShareClientOptions.ShareTokenIntent =
ShareTokenIntent.Backup`. The package defaults to REST version `2026-06-06`;
current file/directory OAuth needs only `2022-11-02+`. (C1, C3, W1-W6)

The app does not create or manage the share itself. If later code adds
FileService/FileShare management through OAuth, service version `2024-11-04+`
is required. (W5)

### Q2 — OAuth enablement and Bicep

**Finding:** There is no Azure Files FileREST OAuth enable switch in the current
storage account or File service Bicep schema. OAuth availability is governed by:

1. A supported REST version.
2. Bearer-token authentication.
3. `x-ms-file-request-intent: backup`.
4. RBAC containing the required file data and backup-semantics dataActions.

`defaultToOAuthAuthentication: true` can be set on the storage account as an
authorization preference for tools/portal. It does not enable the service
feature. `azureFilesIdentityBasedAuthentication` settings configure Kerberos
identity for **SMB**, not OAuth over FileREST, and are not required here.
(W5-W7)

Security hardening may set `allowSharedKeyAccess: false` on a **separate target
data account** after all key-dependent clients are removed. That setting is not
the OAuth enable switch. (C8, W7)

### Q3 — Exact roles and dataActions

The current operation sequence needs:

| Operation | Required data capability |
|-----------|--------------------------|
| Create staging file and initial metadata | `.../files/write` + write backup semantics |
| Upload range | `.../files/write` + write backup semantics |
| Rename without replacement | Source read/write behavior covered by privileged contributor; backup intent required |
| Read properties/metadata for ownership | `.../files/read` plus an accepted backup-semantics action |
| Acquire/release lease | `.../files/write` + write backup semantics |
| Delete failed staging file | `.../files/delete` + write backup semantics |

The built-in role that covers the complete sequence is:

**Storage File Data Privileged Contributor**  
Role ID: `69566ab7-960f-475b-8e7c-b3118f30c6bd`

```text
Microsoft.Storage/storageAccounts/fileServices/fileshares/files/read
Microsoft.Storage/storageAccounts/fileServices/fileshares/files/write
Microsoft.Storage/storageAccounts/fileServices/fileshares/files/delete
Microsoft.Storage/storageAccounts/fileServices/fileshares/files/modifypermissions/action
Microsoft.Storage/storageAccounts/fileServices/writeFileBackupSemantics/action
```

The role currently also includes `modifypermissions/action`, which this app
doesn't need. A custom role could remove that overgrant, but built-in-role-only
planning must accept it. (W6, W8)

**Storage File Data Privileged Reader** is insufficient because it cannot create,
upload, lease, rename, or delete. (W9)

**Contributor** is control-plane only for this purpose. Its wildcard `Actions`
do not include any `DataActions`; it does not grant FileREST data access. The
runtime identity does not need Contributor merely to use a preconfigured URI and
precreated share. (W10)

Scope should be the smallest supported scope. Azure Files documents the
data-plane share scope with `fileshares`, not the ARM child name `shares`:

```text
/subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.Storage/
storageAccounts/<account>/fileServices/default/fileshares/<share>
```

Because this syntax is easy to mis-model in Bicep, validate the emitted role
assignment scope. A dedicated target account with the role assigned at account
scope is operationally simpler and prevents access to the Function content
share or unrelated data accounts. (W6, C11)

### Q4 — Propagation and first invocation

Yes. A direct role assignment can take up to about 10 minutes to take effect,
and a newly created system-assigned principal can have directory replication
delay. The first invocation can therefore receive 403 even after deployment
reports the assignment resource as successful. (W18)

Do not use Microsoft Entra group membership as the rollout mechanism for this
identity if prompt revocation/grant is required. Managed-identity tokens cache
group/role membership claims for around 24 hours and cannot be force-refreshed.
(W19)

Deployment validation should poll an explicit harmless data-plane probe until
success or a bounded timeout before enabling traffic. Do not classify an initial
403 as proof that the role definition is wrong.

### Q5 — Runtime and application settings

Required package/configuration changes:

* Add `Azure.Identity`.
* Replace `TargetFilesConnection` with a nonsecret endpoint setting:
  `TargetFilesShareUri=https://<account>.file.core.windows.net/<share>`.
* Continue using the normal `file.core.windows.net` hostname. DNS selects the
  private endpoint; do not use a `privatelink` URI. (W13-W14)
* Validate absolute HTTPS URI, expected file endpoint host, and one share path at
  startup without logging the value.
* Register singleton `TokenCredential`, `ShareClientOptions`, and `ShareClient`.

Recommended environment-specific credential policy:

```csharp
// Azure deployment: deterministic system-assigned identity only.
TokenCredential credential =
    new ManagedIdentityCredential(ManagedIdentityId.SystemAssigned);

var options = new ShareClientOptions
{
    ShareTokenIntent = ShareTokenIntent.Backup,
};

var shareClient = new ShareClient(shareUri, credential, options);
```

For local development, either:

* Use `DefaultAzureCredential` with developer credentials enabled and deployed
  credentials excluded, or
* Use an explicit development chain such as `AzureCliCredential` then
  `VisualStudioCredential`.

Using a production `ManagedIdentityCredential` and a local
`DefaultAzureCredential` selected by environment is clearer than allowing the
full default chain in production. It introduces no application secret. The
developer identity must receive equivalent data-plane RBAC on the test share.
(W20-W23)

Host storage is separate from this client SDK connection. Changing the target
`ShareClient` does not automatically make `AzureWebJobsStorage` or the Functions
content share keyless. On Windows Consumption/Premium, the content Azure Files
connection remains a separate platform concern. (W12 and
[Functions connection guidance](https://learn.microsoft.com/en-us/azure/azure-functions/manage-connections))

### Q6 — Local development

Azurite can continue to provide local Function host Blob/Queue/Table storage,
but it cannot emulate Azure Files or FileREST OAuth. The target must be an actual
Azure Files account reachable from the development machine. (C7, W22)

Credential-free local workflow:

1. Sign in with an approved developer tool (`az login`, `Connect-AzAccount`,
   Visual Studio, VS Code, or `azd auth login`).
2. Assign the developer or its development group the required privileged data
   role on a nonproduction test share/account.
3. Configure only `TargetFilesShareUri`; no account key, SAS, client secret,
   tenant ID, or app registration secret is needed.
4. Keep `AzureWebJobsStorage=UseDevelopmentStorage=true`.

Local execution cannot prove managed-identity endpoint behavior or VNet/private
DNS reachability. It proves only the same token-authenticated SDK path using a
developer principal.

### Q7 — Private endpoint, DNS, and hosting

Required network path:

1. Function App uses a hosting plan with outbound VNet integration.
2. App integrates with a dedicated integration subnet.
3. Target storage account has a private endpoint with group/subresource `file`
   in a private-endpoint subnet.
4. Private DNS zone `privatelink.file.core.windows.net` is linked to the
   Function integration VNet.
5. `<account>.file.core.windows.net` resolves from the Function worker to the
   private IP through its CNAME chain.
6. Custom DNS, if used, delegates/forwards the private zone correctly.
7. NSG/UDR/firewall permits HTTPS 443 between the integration subnet and private
   endpoint.
8. Public network access can then be disabled on the target account.

**Blocking incompatibility:** The current Windows Consumption plan cannot use
outbound VNet integration. Flex Consumption supports VNet integration but does
not support Windows. Therefore the supported choices are:

* Rehost the existing Windows Function on Windows Elastic Premium.
* Rehost it on a Windows Dedicated/App Service plan that supports regional VNet
  integration.
* Drop the Windows requirement and migrate to Linux Flex Consumption.

The runtime code itself is portable, but the requested private endpoint is not
an in-place network setting on the existing `Y1` plan. (C9, W11-W12)

A separate target storage account is strongly recommended. It prevents target
data RBAC from reaching the platform content share, allows shared key to be
disabled for target data independently, and avoids making Function host/content
storage private before its own hosting/storage design is ready. (C8, C11, W12)

### Q8 — Operation gaps and compatibility risks

| Operation | Static support in 12.27.1 | OAuth evidence | Residual risk |
|-----------|---------------------------|----------------|---------------|
| Create file with metadata | Method present | OAuth file operations 2022-11-02+ | Deploy test required |
| Upload range | Method present | OAuth file operations 2022-11-02+ | Deploy test required |
| Rename | Method present; SDK supports token APIs | REST page explicitly requires backup intent | Post-commit network ambiguity remains |
| Get properties/metadata | Method present | Privileged read included | Verify under contributor/write intent |
| Acquire/release file lease | Methods present | REST page defines OAuth intent | Page retains stale account-owner sentence |
| Conditional delete cleanup | Method present | Delete dataAction present | Must prove lease + metadata + delete sequence |

No compile-time SDK gap was found for the current operations. The risk is
service authorization/documentation consistency and deployed behavior, not
missing .NET methods. The existing rename atomicity/post-commit ambiguity is
unchanged by OAuth. (C3-C6, C10, W3, W15-W17)

### Q9 — Tests and error mappings

#### Startup/configuration tests

Replace connection-string tests with:

* Missing/empty `TargetFilesShareUri`.
* Relative, malformed, non-HTTPS, query-bearing, SAS-bearing, wrong-service, or
  shareless URI.
* Successful construction with a fake `TokenCredential`.
* `ShareTokenIntent.Backup` configured.
* No credential values in settings, responses, or logs.

#### SDK pipeline tests

Use a fake token credential and `MockTransport` to assert every current request
includes:

* `Authorization: Bearer ...`
* `x-ms-file-request-intent: backup`
* `x-ms-version >= 2022-11-02`

Exercise create, upload, rename, lease acquire/release, get properties, and
delete. Preserve conflict mapping only for the known 409/412 destination codes.

#### Error mapping changes

Current code catches `RequestFailedException` only. Token acquisition can throw
`CredentialUnavailableException` or `AuthenticationFailedException` before a
storage response exists. These must become controlled `502/storage_failure`
responses (or one new stable internal code if the API contract is intentionally
revised), without exposing identity diagnostics. Do not catch
`OperationCanceledException` as storage failure. (C6, W20-W21)

Recommended controlled categories:

| Failure | External mapping | Safe internal classification |
|---------|------------------|------------------------------|
| Token unavailable/authentication failed | 502 `storage_failure` | `CredentialFailure` |
| Storage 401/403 | 502 `storage_failure` | `StorageAuthorizationFailure` |
| DNS/connectivity/timeout | 502 `storage_failure` | `StorageNetworkFailure` |
| Share/file unexpected 404 | 502 `storage_failure` | `StorageConfigurationFailure` |
| Known destination conflict 409/412 + known code | 409 `file_exists` | Existing behavior |
| Cleanup auth/network failure | Original request remains 502; safe cleanup log | `CleanupFailed` |

Do not expose whether the identity exists, which role is absent, token claims,
private IPs, or raw SDK exceptions to callers.

## Concrete Conditional Migration Plan

1. **Resolve hosting first.** Select Windows Premium or Windows Dedicated if
   Windows remains mandatory; otherwise assess Linux Flex. Do not plan private
   endpoint access on the current Windows Consumption plan. (W11-W12)
2. **Separate storage responsibilities.** Retain/rework host storage separately;
   create a dedicated target Azure Files account/share for application data.
3. **Enable system identity.** Add `identity: { type: 'SystemAssigned' }` to the
   Function App and use its `principalId` for a deterministic role assignment.
4. **Assign data-plane RBAC.** Assign Storage File Data Privileged Contributor
   directly to the identity at the target share scope (`fileshares` path) or,
   for simpler Bicep on a dedicated target account, at target account scope.
   Set `principalType: 'ServicePrincipal'`.
5. **Do not add runtime Contributor.** Deployment principals separately need
   permissions to create resources, identities, private endpoints, DNS links,
   and role assignments; the Function identity does not.
6. **Create private network path.** Integration subnet, `file` private endpoint,
   private DNS zone/link, and required NSG/UDR/DNS forwarding.
7. **Harden the target account.** After proving MI access, disable public network
   access and optionally disable shared-key access. `defaultToOAuthAuthentication`
   may be true but is not an enablement requirement.
8. **Change runtime registration.** Add Azure.Identity; replace the target
   connection string with the HTTPS share URI; use system-assigned
   `ManagedIdentityCredential` in Azure, development credentials locally, and
   `ShareTokenIntent.Backup`.
9. **Expand controlled failures.** Handle Azure Identity authentication failures
   and preserve the public HTTP contract.
10. **Validate propagation before traffic.** Poll a data-plane probe after role
    assignment and identity creation; tolerate expected transient 403 during the
    documented propagation window.
11. **Run the full operation matrix.** Do not declare migration complete until
    create/upload/rename/metadata/lease/delete cleanup works with shared key
    disabled and public access disabled.
12. **Retain cross-protocol proof.** FileREST write and independent SMB read/hash
    remain distinct; private endpoint changes reachability, not protocol.

## Validation Matrix

| Layer | Scenario | Expected evidence | Gate |
|-------|----------|-------------------|------|
| Static SDK | Reflect/compile token constructor and all used methods | 12.27.1 constructor/methods present | Passed in research |
| Unit config | Valid/invalid share URI and environment credential selection | Controlled startup behavior; no secret | Required |
| Mock transport | All operations carry Bearer, backup intent, and supported version | Captured request headers | Required |
| RBAC definition | Role ID/dataActions and exact scope | Deployed role assignment matches privileged contributor | Required |
| RBAC propagation | Probe immediately and poll | Initial 403 allowed; eventual success within deployment timeout | Required |
| DNS | Resolve account FQDN from Function worker | Private IP; not public IP/NXDOMAIN | Required |
| Network | TCP/HTTPS from Function to file endpoint | Successful TLS connection over private path | Required |
| Public isolation | Probe from non-VNet client | Rejected when public access disabled | Required |
| Shared-key isolation | Confirm target account rejects shared key | MI call still succeeds | Required if keyless target is a goal |
| Create | Zero and nonzero file | Correct size and metadata | Required |
| Upload | 65,536-byte boundary | Exact bytes | Required |
| Rename | New destination | 201 and no staging residue | Required |
| Duplicate | Existing destination | 409, original bytes preserved, staging cleaned | Required |
| Cleanup lease | Inject upload/rename failure | Ownership checked; only owned staging file deleted | Required |
| Cleanup authorization | Remove/deny delete permission in controlled test | Safe 502/log; unrelated file untouched | Required |
| Identity failure | Disable/remove identity or role in test environment | Controlled 502, no raw identity detail | Required |
| Network failure | Break DNS/route in controlled environment | Controlled 502, no raw endpoint detail | Required |
| Cross-protocol | FileREST write, independent SMB read | Equal SHA-256 | Required |

## Alternatives and Decision State

### Decision State

* State: Hosting prerequisite unresolved; no implementation selection is made by
  this analysis.
* Supported runtime approach: URI + token credential + backup intent is supported.
* Unsupported current topology: Windows Consumption + private endpoint.
* Next owner/trigger: Morpheus/Trinity must resolve hosting and target-account
  topology before an implementation plan can be approved.

### Alternative A — Windows Elastic Premium

Preserves Windows and enables outbound VNet integration. It retains the Premium
Azure Files content-share considerations and costs more than Consumption.

### Alternative B — Windows Dedicated/App Service

Preserves Windows and supports VNet integration. Billing/scaling differs and the
plan must be selected from tiers supporting regional VNet integration.

### Alternative C — Linux Flex Consumption

Provides serverless scaling, VNet integration, and the cleanest identity-based
host-storage model, but violates the current Windows requirement.

### Alternative D — Keep Windows Consumption and public target endpoint

Managed identity for FileREST can still be assessed over the public endpoint,
but this does not satisfy the caller's private-endpoint requirement.

## Risks and Residual Uncertainty

* **Blocking:** Hosting plan cannot remain Windows Consumption if private endpoint
  access is mandatory.
* **High:** The current single account couples application data to host/content
  storage; disabling public/shared-key access can break the Function platform.
* **High:** Privileged Contributor bypasses file/directory ACLs and includes ACL
  modification. Use a dedicated account or validated share scope.
* **Medium:** Lease/metadata authorization pages contain contradictory legacy
  text. Deployed operation testing is mandatory.
* **Medium:** Rename post-commit ambiguity remains: the service can commit while
  the client receives a failure.
* **Medium:** First invocation can fail during identity/RBAC propagation.
* **Low:** SDK constructor documentation retains stale share-level caveats, but
  current file-client APIs and changelog support the app's operations.

## Planning Readiness

* Status: **Not ready** for a plan that assumes the current hosting topology.
* Decision state: Runtime approach is supported; hosting and storage-account
  topology require an architecture decision.
* Evidence basis: C1-C11, W1-W23.
* Preconditions met: SDK, API-version, RBAC, credential, DNS, local-development,
  operation, and test requirements are identified.
* Blocker: Choose Windows Premium/Dedicated or remove the Windows requirement.
* Smallest action to change readiness: Confirm the hosting alternative and
  whether a separate keyless target storage account is required.

## Closeout Record

| Field | Record |
|-------|--------|
| Research execution status | Complete |
| Completed waves | Wider, Deeper, Contrarian |
| Lane evidence | Inline; nested delegation was not requested |
| Research disposition | executed |
| Planning Readiness | Not ready due to hosting decision |
| Blockers | Windows Consumption cannot use outbound VNet integration |
| Continuation | Advisory only; parent/user must resolve hosting before planning |

## Sources

* W1 - [ShareClient constructors](https://learn.microsoft.com/en-us/dotnet/api/azure.storage.files.shares.shareclient.-ctor?view=azure-dotnet) (retrieved 2026-08-06)
* W2 - [ShareTokenIntent](https://learn.microsoft.com/en-us/dotnet/api/azure.storage.files.shares.models.sharetokenintent?view=azure-dotnet) (retrieved 2026-08-06)
* W3 - [Azure.Storage.Files.Shares changelog](https://github.com/Azure/azure-sdk-for-net/blob/e6cb2e254d405749603377c499ce123378d15385/sdk/storage/Azure.Storage.Files.Shares/CHANGELOG.md) (retrieved 2026-08-06)
* W4 - [ShareClientOptions constructor](https://learn.microsoft.com/en-us/dotnet/api/azure.storage.files.shares.shareclientoptions.-ctor?view=azure-dotnet) (retrieved 2026-08-06)
* W5 - [Azure Files OAuth over REST](https://learn.microsoft.com/en-us/azure/storage/files/authorize-oauth-rest) (retrieved 2026-08-06)
* W6 - [Azure Files OAuth over REST](https://learn.microsoft.com/en-us/azure/storage/files/authorize-oauth-rest) (retrieved 2026-08-06)
* W7 - [File service Bicep reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.storage/storageaccounts/fileservices) and [Storage account Bicep reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.storage/storageaccounts) (retrieved 2026-08-06)
* W8 - [Built-in Storage roles](https://learn.microsoft.com/en-us/azure/role-based-access-control/built-in-roles/storage) (retrieved 2026-08-06)
* W9 - [Built-in Storage roles](https://learn.microsoft.com/en-us/azure/role-based-access-control/built-in-roles/storage) (retrieved 2026-08-06)
* W10 - [Role definitions](https://learn.microsoft.com/en-us/azure/role-based-access-control/role-definitions) (retrieved 2026-08-06)
* W11 - [Functions networking options](https://learn.microsoft.com/en-us/azure/azure-functions/functions-networking-options) and [Functions hosting](https://learn.microsoft.com/en-us/azure/azure-functions/functions-scale) (retrieved 2026-08-06)
* W12 - [Functions storage considerations](https://learn.microsoft.com/en-us/azure/azure-functions/storage-considerations) (retrieved 2026-08-06)
* W13 - [Storage private endpoints](https://learn.microsoft.com/en-us/azure/storage/common/storage-private-endpoints) (retrieved 2026-08-06)
* W14 - [Private endpoint DNS](https://learn.microsoft.com/en-us/azure/private-link/private-endpoint-dns) (retrieved 2026-08-06)
* W15 - [Rename File](https://learn.microsoft.com/en-us/rest/api/storageservices/rename-file) (retrieved 2026-08-06)
* W16 - [Lease File](https://learn.microsoft.com/en-us/rest/api/storageservices/lease-file) (retrieved 2026-08-06)
* W17 - [Set File Metadata](https://learn.microsoft.com/en-us/rest/api/storageservices/set-file-metadata) (retrieved 2026-08-06)
* W18 - [Troubleshoot Azure RBAC](https://learn.microsoft.com/en-us/azure/role-based-access-control/troubleshooting) (retrieved 2026-08-06)
* W19 - [Managed identity best practices](https://learn.microsoft.com/en-us/entra/identity/managed-identities-azure-resources/managed-identity-best-practice-recommendations) (retrieved 2026-08-06)
* W20 - [Credential chains](https://learn.microsoft.com/en-us/dotnet/azure/sdk/authentication/credential-chains) (retrieved 2026-08-06)
* W21 - [ManagedIdentityCredential](https://learn.microsoft.com/en-us/dotnet/api/azure.identity.managedidentitycredential.-ctor?view=azure-dotnet) (retrieved 2026-08-06)
* W22 - [Use Azurite](https://learn.microsoft.com/en-us/azure/storage/common/storage-use-azurite) (retrieved 2026-08-06)
* W23 - [Local developer authentication](https://learn.microsoft.com/en-us/dotnet/azure/sdk/authentication/local-development-dev-accounts) (retrieved 2026-08-06)

## Artifact Self-Check

* [x] Every research question is answered or has the smallest residual gap named.
* [x] Wider, Deeper, and Contrarian waves completed in order.
* [x] Posture, provenance, limits, and completion basis are recorded.
* [x] Codebase evidence uses `C#` IDs and workspace locations.
* [x] External evidence uses `W#` IDs, authoritative URLs, and retrieval date.
* [x] Findings, alternatives, risks, and readiness cite evidence.
* [x] Contradictory documentation is preserved rather than silently resolved.
* [x] No secrets or non-evidence files were written.
* Checked sections: All.
* Missing or limited sections: Deployed Azure validation is intentionally
  unavailable in assessment-only scope.

## Relevant Existing Artifacts

| Artifact | Description |
|----------|-------------|
| [.squad/decisions.md](.squad/decisions.md) | Current protocol, publication, cleanup, and security decisions |
| [.copilot-tracking/plans/2026-08-05/windows-function-azure-files-poc-plan.instructions.md](.copilot-tracking/plans/2026-08-05/windows-function-azure-files-poc-plan.instructions.md) | Existing implementation plan |
| [.copilot-tracking/changes/2026-08-05/windows-function-azure-files-poc-changes.md](.copilot-tracking/changes/2026-08-05/windows-function-azure-files-poc-changes.md) | Static validation and deferred runtime evidence |
| [.azure/deployment-plan.md](.azure/deployment-plan.md) | Current deployment topology and blockers |

## Next Steps

No implementation action is authorized. The parent should obtain a hosting
decision—Windows Premium, Windows Dedicated, or removal of the Windows
requirement—and confirm a separate target data account before invoking
`/rpi-plan`.
