---
title: Windows Function Azure Files POC Planning Log
description: Discrepancies, implementation alternatives, and follow-on work for the Azure Files POC plan
ms.date: 2026-08-05
ms.topic: reference
---
<!-- markdownlint-disable-file -->

## Discrepancy Log

Gaps and differences identified between research findings and the implementation plan.

### Unaddressed Research Items

* DR-01: API behavior defaults lack explicit user confirmation
  * Source: `.copilot-tracking/research/subagents/2026-08-05/windows-function-azure-files-poc-repository-research.md` (Lines 250-265)
  * Reason: The plan adopts the research recommendations of a 64 KiB UTF-8 limit, 409 on duplicate names, and support for empty files. These choices do not alter the architecture and can be adjusted during implementation.
  * Impact: low
* DR-02: Subscription, region, Azure Policy, and TCP 445 feasibility are unknown
  * Source: `.copilot-tracking/research/2026-08-05/windows-function-azure-files-poc-research.md` (Lines 310-315)
  * Reason: Repository planning cannot inspect the eventual deployment environment. The plan converts these unknowns into explicit preflight gates before resource creation and SMB testing.
  * Impact: medium
* DR-03: Application Insights inclusion is undecided
  * Source: `.copilot-tracking/research/subagents/2026-08-05/windows-function-azure-files-poc-repository-research.md` (Lines 263-265)
  * Reason: The baseline uses immediate Function App log streaming for correlation evidence. Durable telemetry is outside the minimum cross-protocol proof.
  * Impact: low

### Plan Deviations from Research

* DD-01: The plan intentionally retains shared-key access and a public Storage endpoint
  * Research recommends: Use one account with shared key and public access only for the disposable baseline, then prefer managed-identity FileREST and stronger networking for production.
  * Plan implements: One shared-key-enabled StorageV2 account serving Functions host storage and the target share, with secrets injected only into app settings.
  * Rationale: This is the selected minimum supported Windows Consumption POC and avoids identity, second-account, RBAC propagation, and private-network complexity that does not strengthen the FileREST-to-SMB proof.
* DD-02: Private-networking follow-on initially cited the wrong research range
  * Research recommends: Trace requirements and implementation guidance to the source ranges that contain the cited behavior, resource, test, or decision.
  * Plan implements: Resolved. Plan, details, and follow-on references now resolve to the cited source content.
  * Rationale: The `WI-02` source was corrected to the private-networking scope statement on Line 16.

## Implementation Paths Considered

### Selected: Windows Consumption with FileREST and SMB interoperability

* Approach: Use a .NET 8 isolated Windows Consumption Function App to write through `Azure.Storage.Files.Shares` over HTTPS 443, then read the same Azure file from an independent Windows client over SMB 3.x on TCP 445.
* Rationale: This path preserves Windows, Azure Functions, HTTP invocation, Azure Files, documented SDK support, low disposable cost, and measurable SMB interoperability.
* Evidence: `.copilot-tracking/research/2026-08-05/windows-function-azure-files-poc-research.md` (Lines 180-245)

### IP-01: Linux Premium or Dedicated Functions with an Azure Files mount

* Approach: Mount Azure Files into a Linux Function App and use filesystem APIs so compute communicates through mounted SMB semantics.
* Trade-offs: This path provides a documented Functions mount but violates the Windows requirement and incurs a continuously allocated hosting plan.
* Rejection rationale: The stated POC requires a Windows Function App, and SMB transport from function compute is not established as mandatory.

### IP-02: Windows App Service with an Azure Files mount

* Approach: Replace Azure Functions with a Windows App Service code app and configure its documented Azure Files mount.
* Trade-offs: This path preserves Windows and mounted filesystem access but loses the Function App hosting and trigger model.
* Rejection rationale: Azure Functions is a stated requirement and FileREST satisfies the required share interoperability.

### IP-03: Direct UNC access from Windows Functions

* Approach: Establish storage credentials in the Function App worker session and write to the Azure Files UNC path over TCP 445.
* Trade-offs: This path would attempt SMB directly but depends on sandbox networking, service-session credential behavior, and an undocumented Functions credential lifecycle.
* Rejection rationale: A successful experiment would not establish a supported or repeatable architecture.

### IP-04: Two-account managed-identity FileREST

* Approach: Keep a shared-key host account and use a second data account with system identity, data-plane RBAC, and FileREST backup intent.
* Trade-offs: This path improves data-account credential posture but adds identity, RBAC propagation, role assignments, and a second account.
* Rejection rationale: The additional controls obscure the minimum interoperability proof and belong in production hardening.

## Suggested Follow-On Work

Items identified during planning that fall outside current scope.

* WI-01: Harden data access with managed identity - Split host and data storage, disable shared key on the data account, grant least-privilege Azure Files data-plane RBAC, and use FileREST OAuth backup intent (high priority, medium effort)
  * Source: `.copilot-tracking/research/subagents/2026-08-05/windows-function-azure-files-poc-repository-research.md` (Lines 269-272)
  * Dependency: Complete and accept the baseline interoperability POC
* WI-02: Add private networking - Restrict Storage and Function App paths with the hosting plan, private endpoints, DNS, and test-client connectivity appropriate to production (high priority, high effort)
  * Source: `.copilot-tracking/research/2026-08-05/windows-function-azure-files-poc-research.md` (Line 16)
  * Dependency: Select the production hosting tier and network topology
* WI-03: Add durable observability - Provision workspace-based Application Insights and define retained correlation evidence if log streaming is insufficient (medium priority, low effort)
  * Source: `.copilot-tracking/research/subagents/2026-08-05/windows-function-azure-files-poc-repository-research.md` (Lines 92-110)
  * Dependency: Confirm telemetry retention requirements
* WI-04: Automate behavior tests - Add a focused test project for request validation, duplicate handling, response mapping, and storage failure sanitization (medium priority, medium effort)
  * Source: Planner-derived coverage objective
  * Dependency: Stabilize the POC HTTP contract
