# Project Context

- **Owner:** Paul Sczurek
- **Project:** Disposable Windows Consumption Function App that writes caller-provided text through FileREST to an SMB-capable Azure Files share and proves byte identity from an independent SMB client.
- **Stack:** .NET 8 isolated Azure Functions, C#, Azure.Storage.Files.Shares, Bicep, Windows Consumption, Azure Storage, Azure Files/SMB, PowerShell
- **Source plan:** `.copilot-tracking/plans/2026-08-05/windows-function-azure-files-poc-plan.instructions.md`
- **Created:** 2026-08-05T18:55:27.332-04:00

## Learnings

- Apply minimal-mode infrastructure and code checks, emphasizing credentials, traversal, privacy, and safe claims.

- 2026-08-05: Completed focused read-only RAI/security review. Verdict 🟡 Yellow: bound request-body reads; replace legacy key-print/query examples; subscription-scope research cleanup; redact tracked personal/cloud identifiers. No critical secret, traversal, log, protocol-claim, or primary cleanup defect found.
