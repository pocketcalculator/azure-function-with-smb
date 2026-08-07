---
description: Superseded West US 2 Dedicated B1 implementation plan
status: superseded
---
<!-- markdownlint-disable-file -->

# SUPERSEDED: West US 2 B1 Redesign Implementation Plan

> **NON-EXECUTABLE HISTORY — DO NOT IMPLEMENT OR VALIDATE**
>
> The deleted West test deployment proved PremiumV4 `P0v4`, not B1. Use
> `.copilot-tracking/plans/2026-08-06/west-us-2-p0v4-implementation-plan.instructions.md`
> and `.azure/deployment-plan.md` section 21.

## Locked Contract

* Region: `westus2`.
* Resource group: `rg-azfuncsmb-dev-westus2`.
* Function: `func-azfuncsmb-pcsz-wus2-260806`.
* Plan: `func-azfuncsmb-pcsz-wus2-260806-plan`, Windows Basic B1.
* Host storage: `stafsmbhostwus2260806`.
* Target storage: `stafsmbdatawus2260806`.
* Target: newly created `default/poc-data`.
* Baseline: 35 created resources plus one optional verifier role.
* Function runtime: unchanged .NET 8 isolated managed-identity FileREST.
* Host and target storage: separate, Shared Key-disabled, public-network-disabled.
* Network: VNet integration, separate integration/private-endpoint/verifier subnets, four private endpoint/DNS services.
* Ingress: public function-key HTTPS and public Entra-authenticated SCM with basic publishing credentials disabled.
* Deployment: local `WEBSITE_RUN_FROM_PACKAGE=1` plus Entra ZipDeploy.
* SMB: optional share-scoped verifier RBAC in Bicep; manual SMBOAuth/client gate remains external.

## Implementation Checklist

### Trinity — Infrastructure and Plan

- [x] Change defaults and derived names to West US 2.
- [x] Create target storage, file service, and `poc-data` instead of referencing East resources.
- [x] Harden both storage accounts at creation.
- [x] Retarget File endpoint, URI, FileREST RBAC, and optional verifier RBAC.
- [x] Produce exactly 35 baseline created resources and one conditional verifier role.
- [x] Add a subscription-scope validation/wrapper strategy that does not require premature RG creation.
- [x] Build/lint and hand off exact compiled counts and scopes.

Trinity completion evidence:

* `infra/main.bicep` creates the complete West-local graph.
* `infra/main.subscription.bicep` creates the locked RG and scopes the nested
  35-resource deployment for future subscription validation/what-if.
* Main and wrapper Bicep lint/build pass with no diagnostics.
* Compiled main graph: 35 baseline resources plus one conditional verifier
  role; two private/keyless storage accounts; one target file service/share;
  four private endpoints; four private DNS zones; five total role resources
  including the conditional verifier assignment.
* Compiled schema/security/forbidden-secret/stale-region checks pass.
* After Switch's update completed, the full static runner passed 56/56 with no
  failures and removed its temporary compiled artifact.

### Tank — Documentation

- [ ] Update README operational values and parameter guidance.
- [ ] Update architecture documentation from preserved East target to new West-local target.
- [ ] Document successful B1 create/delete versus contradictory telemetry.
- [ ] Document empty test RG without claiming subscription-wide resource absence.
- [ ] Preserve Defender/unrelated-resource and destructive-cleanup boundaries.

### Switch — Tests, Scripts, and Evidence

- [ ] Replace East resource assertions with locked West values.
- [ ] Assert target account/file service/share are created and same-region.
- [ ] Assert 35 baseline resources and conditional thirty-sixth verifier role.
- [ ] Assert no East account, RG, URI, or role scope remains in executable artifacts.
- [ ] Validate both storage accounts are keyless/private.
- [ ] Run complete Bicep/.NET/contract/xUnit/static/documentation suite.
- [ ] Create current West implementation evidence and separate local, Azure Validate, deployed, and cleanup lanes.

### Neo — Runtime Cross-Contract Verification

- [ ] Confirm runtime remains region-neutral and consumes only `TargetFilesShareUri`.
- [ ] Confirm no East account or RG is embedded in source.
- [ ] Request reassignment before editing runtime if a real contract mismatch exists.

### Independent Reviews

- [ ] Integration review passes.
- [ ] Fact Checker verifies West names, region-local storage, counts, scopes, and evidence.
- [ ] Rai verifies identity/data handling, public ingress, verifier privilege, and cleanup safety.

## Ready for Validation Gate

Set **Ready for Validation** only after every repository checklist and review above passes.

Then:

1. Recheck global names, providers, policy, permissions, locks, and CIDRs.
2. Reconcile historical East inventory subscription-wide without mutation.
3. Run Azure Validate ARM validation and what-if for the West graph.
4. Prefer subscription-scope validation without creating the RG.
5. If tooling requires a pre-existing RG, stop and obtain explicit authorization to create the empty West RG.
6. Request explicit deployment authorization only after validation/what-if are accepted.

## External and Deployed Gates

* Contradictory quota telemetry; successful B1 create/delete is the stronger practical signal.
* Execution-time B1 admission.
* Public Function/SCM effective policy.
* Identity and RBAC propagation.
* Private endpoint approval and DNS/routing.
* Entra ZipDeploy and startup.
* FileREST behavior and negative tests.
* Manual SMBOAuth enablement/read-back.
* Dedicated verifier identity/client/private path/TCP 445.
* Equal FileREST/SMB SHA-256 proof.
* Separate destructive-cleanup authorization.

## Cleanup and Inventory Boundary

The user already deleted the temporary West test app/plan; no coordinator cleanup remains for them.

The East-named test RG is observed empty. Do not infer or claim that every historical East project resource is absent until subscription-wide inventory is reconciled. Never delete Defender-managed Event Grid topics, `StorageAntimalwareSubscription`, or unrelated resources.
