---
description: Implement a Windows Consumption Function App that writes through FileREST to an SMB-capable Azure Files share
applyTo: '.copilot-tracking/changes/2026-08-05/windows-function-azure-files-poc-changes.md'
status: superseded
supersededBy: '.copilot-tracking/plans/2026-08-06/windows-function-azure-files-dedicated-b1-redesign-plan.instructions.md'
---
<!-- markdownlint-disable-file -->

> [!CAUTION]
> **SUPERSEDED HISTORICAL PLAN — DO NOT EXECUTE**
>
> This 2026-08-05 plan records the original Windows Consumption, Shared Key,
> public-storage-networking proof of concept. Management-group policy and App
> Service quota evidence invalidated that architecture. Its checklist,
> dependencies, settings, deployment commands, and success criteria are
> historical only and are not current instructions.
>
> Current authority:
>
> 1. `.azure/deployment-plan.md`, sections 16 and 17, for approved architecture,
>    locked contracts, gates, deployment ordering, and preservation rules.
> 2. `.copilot-tracking/plans/2026-08-06/windows-function-azure-files-dedicated-b1-redesign-plan.instructions.md`
>    for the current implementation and validation checklist.
> 3. `.squad/decisions.md`, section **Dedicated B1 Redesign Decisions**, for
>    binding team decisions.
>
> Preserve the content below as historical evidence. Do not use it to deploy,
> validate, or revise the Dedicated B1 redesign.

## Overview

Implement a disposable .NET 8 Windows Function App and Azure Files proof of concept that writes caller-provided text through FileREST and proves byte-for-byte access from an independent SMB client.

## Objectives

### User Requirements

* Create Bicep templates for a Windows Function App and Azure Files share - Source: `.copilot-tracking/research/2026-08-05/windows-function-azure-files-poc-research.md` (Lines 6-11)
* Use the fewest supported moving parts for Function App access to the share - Source: `.copilot-tracking/research/2026-08-05/windows-function-azure-files-poc-research.md` (Lines 6-11)
* Implement a minimal HTTP trigger that writes caller-provided data - Source: `.copilot-tracking/research/2026-08-05/windows-function-azure-files-poc-research.md` (Lines 6-11)
* Provide infrastructure, local, deployed, negative, and SMB interoperability verification - Source: `.copilot-tracking/research/2026-08-05/windows-function-azure-files-poc-research.md` (Lines 6-11)
* Distinguish an SMB-capable destination from SMB transport used by function compute - Source: `.copilot-tracking/research/2026-08-05/windows-function-azure-files-poc-research.md` (Lines 6-11)

### Derived Objectives

* Use Windows Consumption, .NET 8 isolated, and `Azure.Storage.Files.Shares` over HTTPS - Derived from: documented Windows hosting support and the absence of a supported Windows Functions custom mount
* Keep the POC disposable and credential-safe - Derived from: shared-key and public-endpoint concessions in the selected baseline
* Bound and validate caller input before storage access - Derived from: root-share-only writes, predictable test behavior, and traversal prevention
* Prove content identity across FileREST and SMB with SHA-256 hashes - Derived from: the cross-protocol success criterion
* Gate environment-dependent operations on Azure Policy, regional availability, and TCP 445 checks - Derived from: deployment facts that repository research cannot establish

## Context Summary

### Project Files

* `infra/main.bicep` - New Bicep resource graph for Storage, Azure Files, Consumption hosting, and Function App settings
* `src/AzureFunctionWithSmb.csproj` - New .NET 8 isolated Functions project
* `src/Program.cs` - New worker startup and reusable `ShareClient` registration
* `src/WriteFile.cs` - New HTTP contract, validation, FileREST write, and safe response handling
* `src/host.json` - New Functions host configuration
* `src/local.settings.json.example` - New credential-free local settings template
* `.gitignore` - New protection for local settings and generated output
* `README.md` - New deployment, validation, interoperability, and cleanup guide

### References

* `.copilot-tracking/research/2026-08-05/windows-function-azure-files-poc-research.md` - Consolidated platform, architecture, implementation, and testing research
* `.copilot-tracking/research/subagents/2026-08-05/windows-function-azure-files-poc-repository-research.md` - Repository-specific file layout, defaults, dependencies, and validation commands

### Standards References

* `c:/Users/paulsczurek/.vscode-insiders/extensions/ise-hve-essentials.hve-coding-standards-3.2.2/.github/instructions/coding-standards/csharp/csharp.instructions.md` - Required C# implementation standards to load before editing `.cs` files
* `c:/Users/paulsczurek/.vscode-insiders/extensions/ise-hve-essentials.hve-coding-standards-3.2.2/.github/instructions/coding-standards/bicep/bicep.instructions.md` - Required Bicep standards to load before editing `infra/main.bicep`
* `c:/Users/paulsczurek/.vscode-insiders/extensions/ise-hve-essentials.hve-core-3.2.2/.github/instructions/hve-core/markdown.instructions.md` - Required Markdown conventions for `README.md`
* `c:/Users/paulsczurek/.vscode-insiders/extensions/ise-hve-essentials.hve-core-3.2.2/.github/instructions/hve-core/writing-style.instructions.md` - Required documentation voice and style

## Implementation Checklist

### [ ] Implementation Phase 1: Function Runtime

<!-- parallelizable: true -->

* [ ] Step 1.1: Scaffold the .NET 8 isolated worker project and credential-free local settings example
  * Details: `.copilot-tracking/details/2026-08-05/windows-function-azure-files-poc-details.md` (Lines 19-43)
* [ ] Step 1.2: Register validated target-share configuration and one reusable `ShareClient`
  * Details: `.copilot-tracking/details/2026-08-05/windows-function-azure-files-poc-details.md` (Lines 44-65)
* [ ] Step 1.3: Implement `POST /api/files` validation, FileREST upload, status mapping, and safe logging
  * Details: `.copilot-tracking/details/2026-08-05/windows-function-azure-files-poc-details.md` (Lines 66-98)
* [ ] Step 1.4: Validate runtime changes with focused restore, build, and publish commands
  * Details: `.copilot-tracking/details/2026-08-05/windows-function-azure-files-poc-details.md` (Lines 99-108)

### [ ] Implementation Phase 2: Azure Infrastructure

<!-- parallelizable: true -->

* [ ] Step 2.1: Create the parameterized Windows Consumption, StorageV2, target share, and Function App Bicep graph
  * Details: `.copilot-tracking/details/2026-08-05/windows-function-azure-files-poc-details.md` (Lines 113-146)
* [ ] Step 2.2: Validate infrastructure syntax with the Bicep compiler
  * Details: `.copilot-tracking/details/2026-08-05/windows-function-azure-files-poc-details.md` (Lines 147-154)

### [ ] Implementation Phase 3: Operator Documentation

<!-- parallelizable: false -->

* [ ] Step 3.1: Add repository hygiene rules for secrets and generated artifacts
  * Details: `.copilot-tracking/details/2026-08-05/windows-function-azure-files-poc-details.md` (Lines 159-176)
* [ ] Step 3.2: Document setup, deployment, HTTP behavior, cross-protocol proof, security limits, and cleanup
  * Details: `.copilot-tracking/details/2026-08-05/windows-function-azure-files-poc-details.md` (Lines 177-207)

### [ ] Implementation Phase 4: Static Validation

<!-- parallelizable: false -->

* [ ] Step 4.1: Run complete Bicep and .NET static validation
  * Details: `.copilot-tracking/details/2026-08-05/windows-function-azure-files-poc-details.md` (Lines 212-231)

### [ ] Implementation Phase 5: Azure and Cross-Protocol Validation

<!-- parallelizable: false -->

* [ ] Step 5.1: Run Azure validation and what-if before deploying infrastructure
  * Details: `.copilot-tracking/details/2026-08-05/windows-function-azure-files-poc-details.md` (Lines 236-256)
* [ ] Step 5.2: Exercise local valid, empty, malformed, traversal, oversized, duplicate, and configuration-failure cases
  * Details: `.copilot-tracking/details/2026-08-05/windows-function-azure-files-poc-details.md` (Lines 257-271)
* [ ] Step 5.3: Publish and invoke the deployed function with a function-scoped key
  * Details: `.copilot-tracking/details/2026-08-05/windows-function-azure-files-poc-details.md` (Lines 272-286)
* [ ] Step 5.4: Compare FileREST and SMB SHA-256 hashes from a trusted Windows client
  * Details: `.copilot-tracking/details/2026-08-05/windows-function-azure-files-poc-details.md` (Lines 287-302)
* [ ] Step 5.5: Rerun the complete static suite and affected behavior checks after fixes
  * Details: `.copilot-tracking/details/2026-08-05/windows-function-azure-files-poc-details.md` (Lines 303-323)
* [ ] Step 5.6: Remove credentials, mappings, downloads, and disposable resources, then report blockers
  * Details: `.copilot-tracking/details/2026-08-05/windows-function-azure-files-poc-details.md` (Lines 324-337)

## Planning Log

See `.copilot-tracking/plans/logs/2026-08-05/windows-function-azure-files-poc-log.md` for discrepancy tracking, implementation paths considered, and suggested follow-on work.

## Dependencies

* .NET 8 SDK
* Azure Functions Core Tools v4
* Azure CLI with Bicep support
* Azurite
* Azure subscription and resource group permitting Windows Consumption, public Storage, shared key, and storage key listing
* Trusted Windows test client with outbound TCP 445 access to Azure Files
* Globally unique Function App and storage account names
* Permission to create resources and list storage account keys
* Permission to retrieve the `WriteFile` function-scoped key

## Success Criteria

* Bicep provisions the complete disposable POC without outputting credentials - Traces to: user infrastructure requirement and DD-01
* `POST /api/files` creates exact UTF-8 content in the target share and enforces the documented validation contract - Traces to: user HTTP implementation requirement and DR-01
* FileREST and SMB reads of the created object produce equal SHA-256 hashes - Traces to: user SMB interoperability requirement
* Documentation and runtime behavior never claim or imply SMB transport from the Function App - Traces to: user protocol-boundary requirement
* Local and deployed failures expose correlation IDs without credentials or raw storage details - Traces to: derived credential-safety objective
* Environment-dependent blockers are detected before irreversible work and reported with next steps - Traces to: DR-02
