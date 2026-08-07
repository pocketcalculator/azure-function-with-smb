# PartialResumeOverlay Validator Revision

Validated: 2026-08-07

## Result

The repository and non-mutating Azure validation gates pass for the governance
safe partial-resume overlay. This is technical evidence only. It records no
orchestrator authorization and permits no deployment, retry, unlock, cleanup,
or other Azure mutation.

## Local Validation

| Lane | Result |
|---|---|
| Static/compiled | 76/76 |
| Predeployment | 139/139 |
| Governance overlay | 109/109 |
| Runtime contract | 50/50 |
| xUnit | 30/30 |
| Total | 404/404 |

Bicep lint/build, ARM-schema parsing, .NET restore/build/publish, and generated
artifact cleanup passed.

## Azure Read-Only Proof

Provider ARM validation passed. Full structured what-if was exactly 9 Create,
0 Modify, 0 Delete, 25 Ignore, and 0 NoChange. The tuple SHA-256 is
`CB3B7F369C47E91E7729B463A59A90CC804407EECFF6FFF9603E9D42B1B92922`.

| Canonical artifact | SHA-256 |
|---|---|
| `.azure\partial-resume-validation-proof.json` | `322C3C1FE23AC06A53E27DD899F3050C56443C36185F68131C48064FB447E95F` |
| `.azure\partial-resume-whatif.json` | `4AACF443B10CA54234F6A560F0C51D326ADA720BFA1A96E8BEF378D3CEBB7726` |
| `.azure\partial-resume-final-inventory.json` | `372F9AE6731B40A67D67367A6CD40BDE6C802F08D22E83B2411568656B2EFA29` |
| `.azure\partial-resume-final-whatif.json` | `2099B97D321E5171335B2081018FF34A8406E488B0252683C845A607B733E05E` |
| `.azure\partial-resume-pre-attempt.json` | `1221BC57D4EB54A4BFDA7D46EA2E3B73D69EC226F9FF778202B0BEA06606DEA2` |
| `.azure\preflight-result.json` | `37BE1B1B3D6219509456821AA8DCC5DFD897EC9D3433DCEEC4883442FBF1F575` |

The proof window is `2026-08-07T20:42:19.107Z` through
`2026-08-07T21:42:19.107Z`. The short pre-attempt result window is
`2026-08-07T20:46:12.252Z` through `2026-08-07T20:51:12.252Z`; expiry during
review is expected.

## Final Recheck Ordering

After the live full what-if, provider/SKU, Microsoft.Web usage, Azure Quotas,
and Compute quota queries completed, the gate captured a new inventory from
`2026-08-07T20:44:58.404Z` through `2026-08-07T20:46:12.250Z`. It revalidated:

* both governance NSG attachments and exact default-rule sets;
* private, Shared-Key-disabled, default-deny storage;
* resource and lock health;
* no active ARM deployment or Network write; and
* protected-state stability against the initial and validation snapshots.

Only then were the canonical final inventory/full-what-if artifacts written,
reopened, hashed, and bound to the pre-attempt and canonical result.

## Disposition

Quota remains strict tri-state `UnsupportedAdvisory`; it is not positive quota.
Technical `ReadyForDeployment=true` was valid only for the short evidence
window. Human one-attempt authorization remains separately orchestrator-owned
and was not issued or claimed.
