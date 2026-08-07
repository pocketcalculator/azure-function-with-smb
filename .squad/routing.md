# Work Routing

How to decide who handles what.

## Routing Table

| Work Type | Route To | Examples |
|-----------|----------|----------|
| Scope, architecture, protocol boundaries, design review | Morpheus | FileREST-versus-SMB boundaries, contracts, trade-offs, cross-agent review |
| .NET 8 isolated Functions and HTTP API | Neo | Worker setup, dependency injection, validation, FileREST upload behavior |
| Azure infrastructure | Trinity | Bicep, Windows Consumption hosting, StorageV2, Azure Files, app settings |
| Validation and proof | Switch | Negative cases, static checks, deployment checks, SHA-256 SMB/FileREST comparison |
| Security-critical validation and authorization gates | Apoc | Evidence provenance, anti-replay controls, authorization binding, trust boundaries |
| Platform admission and Azure service capacity | Dozer | Quota interpretation, deployment admission, platform readiness gates |
| Operations and documentation | Tank | Deployment steps, security limitations, operator guidance, cleanup |
| Session logging and decisions | Scribe | Automatic session logs, decision merging, cross-agent context |
| Work queue monitoring | Ralph | Issue triage, assigned work, PR status, CI and review follow-up |
| RAI review | Rai | Credential exposure, privacy, content safety, responsible-AI checks |
| Verification and challenge | Fact Checker | Fact checks, source verification, counter-hypotheses, pre-mortems |

## Issue Routing

| Label | Action | Who |
|-------|--------|-----|
| `squad` | Triage: analyze issue, assign `squad:{member}` label | Morpheus |
| `squad:{name}` | Pick up issue and complete the work | Named member |

### How Issue Assignment Works

1. When a GitHub issue gets the `squad` label, **Morpheus** triages it — analyzing content, assigning the right `squad:{member}` label, and commenting with triage notes.
2. When a `squad:{member}` label is applied, that member picks up the issue in their next session.
3. Members can reassign by removing their label and adding another member's label.
4. The `squad` label is the "inbox" — untriaged issues waiting for Lead review.

## Rules

1. **Eager by default** — spawn all agents who could usefully start work, including anticipatory downstream work.
2. **Scribe always runs** after substantial work, always as `mode: "background"`. Never blocks.
3. **Quick facts → coordinator answers directly.** Don't spawn an agent for "what port does the server run on?"
4. **When two agents could handle it**, pick the one whose domain is the primary concern.
5. **"Team, ..." → fan-out.** Spawn all relevant agents in parallel as `mode: "background"`.
6. **Anticipate downstream work.** If a feature is being built, spawn the tester to write test cases from requirements simultaneously.
7. **Issue-labeled work** — when a `squad:{member}` label is applied to an issue, route to that member. The Lead handles all `squad` (base label) triage.
