# Project Context

- **Owner:** Paul Sczurek
- **Project:** Disposable Windows Consumption Function App that writes caller-provided text through FileREST to an SMB-capable Azure Files share and proves byte identity from an independent SMB client.
- **Stack:** .NET 8 isolated Azure Functions, C#, Azure.Storage.Files.Shares, Bicep, Windows Consumption, Azure Storage, Azure Files/SMB, PowerShell
- **Source plan:** `.copilot-tracking/plans/2026-08-05/windows-function-azure-files-poc-plan.instructions.md`
- **Created:** 2026-08-05T18:55:27.332-04:00

## Learnings

- Verify platform, API, file-path, and test-evidence claims and challenge load-bearing assumptions.

## 2026-08-05 — Windows Function/Azure Files verification

- Directly observed successful `az bicep build`, .NET restore/build/publish, Azure CLI 2.82.0, Bicep 0.42.1, .NET 8.0.423, and Functions Core Tools 4.12.0.
- Verified Windows Consumption supports .NET isolated and .NET 8 is currently supported through 2026-11-10; verified FileREST/HTTPS versus independent SMB/TCP 445 boundary, Azure Files SDK create/range flow, Bicep resource properties/API schemas, CLI command existence, content-share omission guidance, TCP 445 caveat, SHA-256 byte-comparison procedure, and published Functions limits.
- Contradicted the claimed supported atomic create-if-absent mechanism: Create File docs omit `If-None-Match`, and Azure.Storage.Files.Shares 12.27.1 exposes only lease conditions. Also found broad 409/412-to-duplicate mapping unsafe.
- Found the explicit Y1 plan omits documented `computeMode: 'Dynamic'`; compilation passes but deployment semantics need reconciliation.
- Found the deployment plan’s statement that no share-count limit is documented is outdated; current HDD pay-as-you-go StorageV2 guidance says unlimited, recommended 50 or fewer.
- Wrote decision inbox entry `Fact-Checker-block-conditional-azure-files-create-claim-reconci.md`.
