[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'WestGovernancePartialResumeContract.ps1')

$contract = Get-WestGovernancePartialResumeContract
$repositoryRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$preflightScript = Join-Path $PSScriptRoot 'Test-WestPredeployment.ps1'

& pwsh -NoProfile -File $preflightScript
if ($LASTEXITCODE -ne 0) {
    throw 'Immediate PartialResumeOverlay pre-attempt validation failed.'
}

$preAttemptPath = Get-WestGovernanceCanonicalRepositoryPath `
    -RepositoryRoot $repositoryRoot `
    -RelativePath $contract.PreAttemptRelativePath
if (-not (Test-Path -LiteralPath $preAttemptPath -PathType Leaf)) {
    throw 'Immediate PartialResumeOverlay pre-attempt evidence is missing.'
}
$evidence = Get-Content -LiteralPath $preAttemptPath -Raw |
    ConvertFrom-Json -Depth 100 -NoEnumerate
$preflightPath = Get-WestGovernanceCanonicalRepositoryPath `
    -RepositoryRoot $repositoryRoot `
    -RelativePath $contract.CanonicalPreflightRelativePath
$preflightResult = Get-Content -LiteralPath $preflightPath -Raw |
    ConvertFrom-Json -Depth 100 -NoEnumerate
$now = [DateTimeOffset]::UtcNow
$expires = Get-WestGovernanceUtcTimestamp $evidence.expiresAtUtc
if ($evidence.schemaVersion -ne $contract.PreAttemptSchemaVersion -or
    $evidence.workflow -cne 'west-partial-resume-pre-attempt' -or
    $evidence.mode -cne $contract.Mode -or
    $evidence.readyForDeployment -ne $true -or
    $evidence.exitCode -ne 0 -or
    -not $expires.Valid -or
    $now -gt $expires.Value) {
    throw 'Immediate PartialResumeOverlay pre-attempt evidence is invalid or stale.'
}
if ($evidence.inventory.path -cne $contract.FinalInventoryRelativePath -or
    $evidence.whatIf.path -cne $contract.FinalWhatIfRelativePath -or
    $preflightResult.CanonicalInventoryPath -cne
        $contract.FinalInventoryRelativePath -or
    $preflightResult.CanonicalWhatIfPath -cne
        $contract.FinalWhatIfRelativePath -or
    $preflightResult.InventorySha256 -cne $evidence.inventory.sha256 -or
    $preflightResult.InventoryStateSha256 -cne
        $evidence.inventory.stateSha256 -or
    $preflightResult.WhatIfSha256 -cne $evidence.whatIf.sha256 -or
    $preflightResult.WhatIfTupleSha256 -cne
        $evidence.whatIf.tupleSha256 -or
    $preflightResult.FinalInventoryObservedAtUtc -cne
        $evidence.inventory.observedAtUtc -or
    $preflightResult.FinalRecheckStartedAtUtc -cne
        $evidence.finalRecheck.startedAtUtc -or
    $preflightResult.FinalRecheckCompletedAtUtc -cne
        $evidence.finalRecheck.completedAtUtc -or
    $evidence.finalRecheck.inventorySha256 -cne
        $evidence.inventory.sha256 -or
    $evidence.finalRecheck.inventoryStateSha256 -cne
        $evidence.inventory.stateSha256) {
    throw 'Final inventory, what-if, and preflight result bindings are inconsistent.'
}
foreach ($binding in @(
    @{
        Path = $contract.ProofRelativePath
        Expected = $evidence.proof.sha256
    },
    @{
        Path = $contract.TemplateRelativePath
        Expected = $evidence.template.sha256
    },
    @{
        Path = $contract.ParametersRelativePath
        Expected = $evidence.parameters.sha256
    },
    @{
        Path = $contract.PackageRelativePath
        Expected = $evidence.package.sha256
    },
    @{
        Path = $contract.FinalInventoryRelativePath
        Expected = $evidence.inventory.sha256
    },
    @{
        Path = $contract.FinalWhatIfRelativePath
        Expected = $evidence.whatIf.sha256
    }
)) {
    $canonicalPath = Get-WestGovernanceCanonicalRepositoryPath `
        -RepositoryRoot $repositoryRoot `
        -RelativePath $binding.Path
    $actual = (
        Get-FileHash `
            -LiteralPath $canonicalPath `
            -Algorithm SHA256
    ).Hash
    if ($actual -cne $binding.Expected) {
        throw 'A deployment artifact changed after pre-attempt validation.'
    }
}

& az deployment group create `
    --subscription $contract.SubscriptionId `
    --resource-group $contract.ResourceGroupName `
    --name $contract.DeploymentName `
    --template-file (
        Get-WestGovernanceCanonicalRepositoryPath `
            -RepositoryRoot $repositoryRoot `
            -RelativePath $contract.TemplateRelativePath) `
    --parameters (
        '@' + (Get-WestGovernanceCanonicalRepositoryPath `
            -RepositoryRoot $repositoryRoot `
            -RelativePath $contract.ParametersRelativePath)) `
    --output json `
    --only-show-errors
if ($LASTEXITCODE -ne 0) {
    throw 'The single orchestrator-authorized overlay deployment attempt failed.'
}
