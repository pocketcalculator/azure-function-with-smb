# Squad Team

> Disposable Windows Function App and Azure Files interoperability proof of concept.

## Coordinator

| Name | Role | Notes |
|------|------|-------|
| Morpheus | Lead/Architect | Coordinates scope, protocol boundaries, and design review. |

## Members

| Name | Role | Charter | Status |
|------|------|---------|--------|
| Morpheus | Lead/Architect | [charter](agents/morpheus/charter.md) | 🏗️ Lead |
| Neo | .NET Functions Engineer | [charter](agents/neo/charter.md) | 🔧 Active |
| Trinity | Azure Infrastructure Engineer | [charter](agents/trinity/charter.md) | ☁️ Active |
| Switch | Validation Engineer | [charter](agents/switch/charter.md) | 🧪 Active |
| Apoc | Security Engineer | [charter](agents/apoc/charter.md) | 🔒 Active |
| Dozer | Platform Engineer | [charter](agents/dozer/charter.md) | ⚙️ Active |
| Tank | Operations/Docs Engineer | [charter](agents/tank/charter.md) | 📚 Active |
| Scribe | Session Logger | [charter](agents/scribe/charter.md) | 📋 Silent |
| Ralph | Work Monitor | [charter](agents/ralph/charter.md) | 🔄 Monitor |
| Rai | RAI Reviewer | [charter](agents/rai/charter.md) | 🛡️ Background |
| Fact Checker | Verifier | [charter](agents/fact-checker/charter.md) | 🔍 Verifier |

## Coding Agent

<!-- copilot-auto-assign: false -->

| Name | Role | Charter | Status |
|------|------|---------|--------|
| @copilot | Coding Agent | — | 🤖 Coding Agent |

### Capabilities

**🟢 Good fit — auto-route when enabled:**
- Bug fixes with clear reproduction steps
- Test coverage (adding missing tests, fixing flaky tests)
- Lint/format fixes and code style cleanup
- Dependency updates and version bumps
- Small isolated features with clear specs
- Boilerplate/scaffolding generation
- Documentation fixes and README updates

**🟡 Needs review — route to @copilot but flag for squad member PR review:**
- Medium features with clear specs and acceptance criteria
- Refactoring with existing test coverage
- API endpoint additions following established patterns
- Migration scripts with well-defined schemas

**🔴 Not suitable — route to squad member instead:**
- Architecture decisions and system design
- Multi-system integration requiring coordination
- Ambiguous requirements needing clarification
- Security-critical changes (auth, encryption, access control)
- Performance-critical paths requiring benchmarking
- Changes requiring cross-team discussion

## Project Context

- **User:** Paul Sczurek
- **Project:** A disposable Windows Dedicated B1 Azure Function proof of concept that writes caller-provided text with managed identity through Azure Files FileREST and verifies byte identity from an independent identity-authenticated SMB client against the preserved SMB-capable `poc-data` share.
- **Architecture:** .NET 8 isolated Function with system-assigned identity; separate keyless host storage; VNet integration and private Blob, Queue, Table, and File endpoints with private DNS; public function-key-protected HTTPS; public SCM using Microsoft Entra deployment authentication with basic publishing credentials disabled.
- **Stack:** .NET 8 isolated Azure Functions, C#, Azure.Identity, Azure.Storage.Files.Shares/FileREST over HTTPS, Bicep, Windows Dedicated Basic B1, private Azure Storage, Azure Files/SMB, PowerShell validation
- **Status:** Preparation Complete — Blocked Before Ready for Validation (B1 Quota 0)
- **Source plan:** `.copilot-tracking/plans/2026-08-06/windows-function-azure-files-dedicated-b1-redesign-plan.instructions.md`
- **Created:** 2026-08-05T18:55:27.332-04:00
