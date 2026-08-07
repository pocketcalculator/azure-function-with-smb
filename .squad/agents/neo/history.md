# Project Context

- **Owner:** Paul Sczurek
- **Project:** Disposable Windows Consumption Function App that writes caller-provided text through FileREST to an SMB-capable Azure Files share and proves byte identity from an independent SMB client.
- **Stack:** .NET 8 isolated Azure Functions, C#, Azure.Storage.Files.Shares, Bicep, Windows Consumption, Azure Storage, Azure Files/SMB, PowerShell
- **Source plan:** `.copilot-tracking/plans/2026-08-05/windows-function-azure-files-poc-plan.instructions.md`
- **Created:** 2026-08-05T18:55:27.332-04:00

## Learnings

- Own the isolated worker, HTTP API, validation contract, and FileREST implementation.
- 2026-08-05: Implemented Phase 1 under `src/`: .NET 8 isolated runtime, validated singleton `ShareClient`, safe HTTP/FileREST contract, and successful restore/build/publish validation.

📌 Team update (2026-08-05T18:55:27.332-04:00): Atomic duplicate protection is implemented through a narrowly scoped per-call pipeline policy adding `If-None-Match: *` only to create-file requests; this was consolidated into the shared decision record — decided by Morpheus, Neo
📌 Team update (2026-08-05T18:55:27.332-04:00): Bicep build and documentation validation passed; environment-dependent validation remains pending because Azurite is missing — decided by Trinity, Tank, Switch

## 2026-08-06 — Managed-identity FileREST runtime migration

- Replaced target connection-string/share-name startup configuration with strict `TargetFilesShareUri` validation.
- Added deterministic system-assigned `ManagedIdentityCredential` selection in Azure and an explicit secret-free developer credential chain only for local Development.
- Registered one URI/token-based `ShareClient` with backup intent and pinned OAuth-compatible service version; preserved staging upload, no-replacement rename, and lease/metadata cleanup.
- Added controlled identity/network/storage failure classification while preserving cancellation and narrow duplicate mapping.
- Added focused configuration/auth/failure tests: 29 passed. Restore, Release build, and publish passed with zero warnings/errors.
- Deployed-only OAuth operation, RBAC, private DNS/network, failure-injection, rename ambiguity, and SMB hash gates remain pending authorization.

📌 Team update (2026-08-06T09:03:40.734-04:00): Trinity's 32-resource private B1 infrastructure, Tank's redesign documentation, and Switch's 50 runtime/49 static validation coverage completed around the managed-identity runtime. Local/static gates passed; Azure behavior remains deferred — approved by Morpheus.

## 2026-08-06 — West US 2 runtime compatibility

- Verified the managed-identity FileREST runtime remains compatible with the locked West US 2 Function, host storage, target share URI, identity, and private-network contracts.
- Batch validation passed 50 contract and 30 xUnit checks; the 56-check static suite also passed.
- Deployed OAuth, RBAC, DNS/network, SMBOAuth, FileREST/SMB, and cleanup gates remain deferred.

## 2026-08-06 — P0v4 runtime verification

- Verified the managed-identity FileREST runtime contract remains compatible with the West US 2 PremiumV4 P0v4 SKU, safe wrapper parameters, RG lock ordering, and unchanged application settings/network contracts.
- Integrated validation passed 50 contract and 30 xUnit checks; 67 static and 19 fail-closed predeployment checks also passed.
- Azure runtime, identity/RBAC/network, SMBOAuth, FileREST/SMB, and cleanup proof remain deferred.
