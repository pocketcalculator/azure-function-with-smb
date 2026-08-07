# Security-Bound Predeployment Revision

Date: 2026-08-07

Rai's Red identified caller-controlled switches that could self-attest prior
P0v4 evidence, ARM validation, what-if review, and deployment authorization.

The final scope-corrected revision removes every caller input from the
predeployment script. It adds:

* fixed repository-owned subscription, scope, region, SKU, capacity, names,
  paths, and 37/0/0 what-if contract;
* strict known Microsoft.Web quota parsing;
* a no-argument official Azure Validate helper producing canonical
  template/package artifacts and current SHA-256 proof;
* strict proof schema, artifact, template, package, target, and 37/0/0
  ARM/what-if verification;
* tests for self-attestation, malformed or mismatched proof, drift, alternate
  paths, wrong scope/SKU/name/capacity, destructive what-if, unsafe packages,
  and unsafe quota telemetry.

Paul corrected the threat model: this is a disposable, data-free,
single-operator POC. Human deployment authorization is an orchestrator concern,
not a script gate. Local evidence is tamperable by a workspace writer; that
risk is accepted because the same operator controls the experiment. The gate
is for accidental drift and unsafe-plan detection, not production
tamper-resistance.
