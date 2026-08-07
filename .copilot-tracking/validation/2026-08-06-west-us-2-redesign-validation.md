# West US 2 P0v4 Validation and Attempt Evidence

Updated: 2026-08-07

## Current result

The original graph passed canonical ARM validation, reviewed what-if, and
technical `UnsupportedAdvisory` admission before the first authorized
deployment attempt. That one-attempt/no-retry authorization was consumed.

The attempt failed once with `AnotherOperationInProgress`. Diagnosis
correlation: `15338a94-3421-43e3-ad79-a1c1aec4e33a`. No deployment success is
claimed and no retry is authorized.

The independent governance-safe overlay passed local validation and Provider
ARM validation. Full-payload what-if is create-only for the nine missing
resources and changes no existing resource. Readiness remains blocked because
governance attached the verifier NSG and Microsoft.Web quota remains `0/0`.

## Current local validation

| Gate | Result |
|---|---|
| Main, subscription, and lock-module Bicep lint/build | Passed |
| .NET restore, Release build, and publish | Passed; 0 warnings, 0 errors |
| Executable runtime contract tests | 50/50 passed |
| xUnit tests | 30/30 passed |
| Static and compiled ARM contracts | 76/76 passed |
| Predeployment parser/readiness tests | 130/130 passed |
| Governance partial-resume tests | 74/74 passed |
| Total repository checks | 360/360 passed |

Validation confirms the overlay emits only a standalone integration-subnet
child PUT, Function configuration, and four exact role assignments. It emits
no parent VNet, existing-subnet, or governance-NSG PUT.

Provider ARM validation also passed without mutation. Independent review and
a conforming fresh partial-state what-if remain required.

## Fresh rejected partial-resume evidence

This section records the superseded parent-VNet approach. It is rejection
history, not the current overlay proof.

| Evidence | Result |
|---|---|
| Captured | `2026-08-07T17:50:24.181Z` |
| Expires | `2026-08-07T18:50:24.181Z` |
| Expected mode/counts | PartialResume; 9 Create / 10 Modify / 0 Delete / 5 Ignore / 18 NoChange |
| Actual counts | 9 Create / 11 Modify / 0 Delete / 7 Ignore / 17 NoChange |
| Expected tuple SHA-256 | `59068DA3D7C0A0F1BC06FABB6B5E2F4B54266EA6FC249733EE980161474C8749` |
| Actual tuple SHA-256 | `68004F48965F44CBC397DC5C0CB3B339F1E69E5C34D05967F8213CFB4D42002D` |
| Result | Rejected; no proof issued |
| Preflight | `ReadyForArmValidation=false`; `ReadyForDeployment=false` |

Two unexpected NSGs now appear in the resource group. The private-endpoint
NSG is attached to `snet-private-endpoints`, producing an unlisted Modify that
would remove `properties.networkSecurityGroup`; both NSGs also produce
unlisted Ignore changes. No detach, deletion, policy change, unlock, retry, or
other Azure mutation was performed.

## Consumed pre-attempt evidence

The schema-version-3 proof, exact 37 Create / 0 Modify / 0 Delete what-if, and
`UnsupportedAdvisory` technical result were valid for the consumed first
attempt. They are historical pre-attempt evidence, not retry authorization.

The preflight returned `ReadyForDeployment=true` before execution. Human
authorization remained separate, and Paul authorized exactly one attempt with
no retry.

## Attempt outcome

| Evidence | Result |
|---|---|
| Attempt count | One |
| Terminal result | Failed |
| Error | `AnotherOperationInProgress` |
| Diagnosis correlation | `15338a94-3421-43e3-ad79-a1c1aec4e33a` |
| Retry authorization | None |
| Publication/runtime/SMB | Not attempted |
| Cleanup | Not authorized or performed |

## Protected partial inventory

The target resource group exists and is protected by
`lock-azfuncsmb-protect` at resource-group scope with `CanNotDelete`.

The original twenty-two indexed project resources still exist and report
`Succeeded`. The fresh inventory additionally observes two NSGs, one attached
to the private-endpoint subnet:

* Windows Dedicated PremiumV4 P0v4 App Service plan
* Host and target storage accounts, target file service, and `poc-data` share
* VNet with private-endpoint and SMB verifier subnets
* Four private endpoints and their four generated NICs
* Four private DNS zones and four VNet links
* Log Analytics workspace and Application Insights
* Unexpected NSGs
  `vnet-azfuncsmb-dev-westus2-snet-private-endpoints-nsg-westus2` and
  `vnet-azfuncsmb-dev-westus2-snet-smb-verifier-nsg-westus2`

Absent:

* Function integration subnet
* Function App and application settings
* FTP and SCM publishing policies
* Direct Function identity role assignments

No Function endpoint, package publication, runtime behavior, SMBOAuth change,
FileREST write, SMB read, or equal SHA-256 proof exists.

## Remaining gates

* Independent review of the serialization correction
* Independent review of the exact partial-resume implementation
* Explicit disposition of the unexpected NSGs before a new validation cycle
* Fresh conforming ARM validation and reviewed what-if against the partial state
* Time-sensitive policy, permission, lock, capacity, and name checks
* New explicit authorization before any second deployment attempt
* Runtime, SMBOAuth, SMB, verifier-role removal, unlock, and cleanup proof

## Independent governance-safe overlay revision

Updated 2026-08-07T19:01:46.112Z.

The prior parent-VNet partial-resume approach remains rejected. A new
resource-group-scoped `infra/partial-resume.bicep` overlay treats every existing
core and governance resource as reference-only and emits only the missing
integration subnet, Function App/settings/publishing policies, and four exact
Function identity role assignments.

Official Provider validation passed without mutation. Full-payload what-if
returned:

* 9 Create
* 0 Modify
* 0 Delete
* 25 unchanged Ignore
* 0 NoChange

No parent VNet, existing subnet, governance NSG, storage, private endpoint, DNS,
plan, monitoring, lock, or unrelated-resource update appears. The exact tuple
SHA-256 is
`CB3B7F369C47E91E7729B463A59A90CC804407EECFF6FFF9603E9D42B1B92922`.
Compiled template, parameters, and package SHA-256 values are:

* `86C1EAB3F2061FB30F8D3A468BF0E3823FC2157835B75CA480B0DD58724E133E`
* `B3EBDBE8741B1EFB2EE9C79140436A99D91CD93A03EBEC493421994FB6279515`
* `B9C7E4BE51C696C205526DD3B310911EDF1D8C772526EA83965BAEDEDB446D77`

Pre/post inventory state SHA-256 remained identical:
`92146DEB716BB5BEDB6C578C1F4B3D786BDE3D1CBA256585445BC9058C06FA9F`.
No active deployment or Network write was observed during validation.

The proof is still `Blocked`. Governance automation attached the verifier NSG
to `snet-smb-verifier`, contrary to the required unattached baseline, and the
single Microsoft.Web `Total Regional VMs` entry remains `0/0`. No governance
resource was adopted, detached, modified, or deleted. A governance disposition,
positive quota, fresh proof, independent review, and new explicit authorization
are required before any deployment attempt.

The final local suite passed 360/360 checks:

* 76 static/compiled ARM checks
* 130 predeployment tests
* 74 governance partial-resume tests
* 50 executable contract tests
* 30 xUnit tests
