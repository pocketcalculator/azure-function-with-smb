[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'WestGovernancePartialResumeContract.ps1')

$contract = Get-WestGovernancePartialResumeContract
$repositoryRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$statusPath = Join-Path $repositoryRoot '.azure\validate-status.json'
$parametersPath = Join-Path $repositoryRoot $contract.ParametersRelativePath
$inventoryBeforePath =
    Join-Path $repositoryRoot $contract.InventoryBeforeRelativePath
$inventoryAfterPath =
    Join-Path $repositoryRoot $contract.InventoryAfterRelativePath
$whatIfPath = Join-Path $repositoryRoot $contract.WhatIfRelativePath
$proofPath = Join-Path $repositoryRoot $contract.ProofRelativePath
$preAttemptPath =
    Join-Path $repositoryRoot $contract.PreAttemptRelativePath
$canonicalPreflightPath =
    Join-Path $repositoryRoot $contract.CanonicalPreflightRelativePath
$bundlePath =
    Join-Path $repositoryRoot '.transient\azure-validate-partial'
$bundleStagingPath =
    Join-Path $repositoryRoot '.transient\azure-validate-partial-staging'
$bundleBackupPath =
    Join-Path $repositoryRoot '.transient\azure-validate-partial-previous'
$stagingTemplatePath =
    Join-Path $bundleStagingPath 'partial-resume.json'
$stagingPackagePath =
    Join-Path $bundleStagingPath 'function-package.zip'
$publishPath =
    Join-Path $repositoryRoot 'src\bin\Release\net8.0\publish'
$inventoryBeforeStagingPath = "$inventoryBeforePath.new"
$inventoryAfterStagingPath = "$inventoryAfterPath.new"
$whatIfStagingPath = "$whatIfPath.new"
$proofStagingPath = "$proofPath.new"

function Write-WestPartialUtf8File {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Content
    )

    [IO.File]::WriteAllText(
        $Path,
        $Content + [Environment]::NewLine,
        [Text.UTF8Encoding]::new($false))
}

if (-not (Test-Path -LiteralPath $statusPath -PathType Leaf)) {
    throw 'The official Azure Validate workflow status file is missing.'
}
$status = Get-Content -LiteralPath $statusPath -Raw | ConvertFrom-Json
if (@($status.PSObject.Properties).Count -ne 1 -or
    $status.completedStep -cne 'AddValidationSteps') {
    throw 'Run this helper only at the official Azure Validate RunValidation step.'
}

$account = Invoke-WestGovernanceAzJson @(
    'account', 'show',
    '--subscription', $contract.SubscriptionId,
    '--output', 'json',
    '--only-show-errors'
)
if ($account.id -cne $contract.SubscriptionId -or
    $account.state -cne 'Enabled') {
    throw 'The Azure account does not match the locked enabled subscription.'
}

foreach ($path in @(
    $bundleStagingPath,
    $bundleBackupPath,
    $inventoryBeforeStagingPath,
    $inventoryAfterStagingPath,
    $whatIfStagingPath,
    $proofStagingPath
)) {
    if (Test-Path -LiteralPath $path) {
        throw "Stale validation staging path exists: $path"
    }
    foreach ($path in @($preAttemptPath, $canonicalPreflightPath)) {
        if (Test-Path -LiteralPath $path) {
            Remove-Item -LiteralPath $path -Force
        }
    }
}

New-Item -ItemType Directory -Path $bundleStagingPath -ErrorAction Stop |
    Out-Null
$bundlePromoted = $false

try {
    & az bicep build `
        --file (Join-Path $repositoryRoot 'infra\partial-resume.bicep') `
        --outfile $stagingTemplatePath `
        --only-show-errors
    if ($LASTEXITCODE -ne 0) {
        throw 'Partial-resume Bicep compilation failed.'
    }

    & dotnet publish `
        (Join-Path $repositoryRoot 'src\AzureFunctionWithSmb.csproj') `
        --configuration Release
    if ($LASTEXITCODE -ne 0) {
        throw 'Release publish failed while creating the validation package.'
    }
    if (-not (Test-Path -LiteralPath (
            Join-Path $publishPath 'host.json')) -or
        -not (Test-Path -LiteralPath (
            Join-Path $publishPath 'AzureFunctionWithSmb.dll'))) {
        throw 'Release publish output is missing required package-root files.'
    }
    Compress-Archive `
        -Path (Join-Path $publishPath '*') `
        -DestinationPath $stagingPackagePath `
        -CompressionLevel Optimal `
        -ErrorAction Stop

    $templateHash = (
        Get-FileHash -LiteralPath $stagingTemplatePath -Algorithm SHA256
    ).Hash
    $parametersHash = (
        Get-FileHash -LiteralPath $parametersPath -Algorithm SHA256
    ).Hash
    $packageHash = (
        Get-FileHash -LiteralPath $stagingPackagePath -Algorithm SHA256
    ).Hash

    $inventoryBefore =
        Get-WestGovernancePartialResumeInventorySnapshot $contract
    $inventoryBeforeTest =
        Test-WestGovernancePartialResumeInventory `
            $inventoryBefore $contract

    $validationOutput = & az deployment group validate `
        --subscription $contract.SubscriptionId `
        --resource-group $contract.ResourceGroupName `
        --name $contract.DeploymentName `
        --template-file $stagingTemplatePath `
        --parameters "@$parametersPath" `
        --validation-level Provider `
        --output json `
        --only-show-errors 2>$null
    if ($LASTEXITCODE -ne 0 -or
        [string]::IsNullOrWhiteSpace([string]$validationOutput)) {
        throw 'Resource-group Provider ARM validation failed.'
    }
    $null = $validationOutput | ConvertFrom-Json -Depth 100

    $whatIfOutput = & az deployment group what-if `
        --subscription $contract.SubscriptionId `
        --resource-group $contract.ResourceGroupName `
        --name $contract.DeploymentName `
        --template-file $stagingTemplatePath `
        --parameters "@$parametersPath" `
        --validation-level Provider `
        --result-format FullResourcePayloads `
        --no-pretty-print `
        --output json `
        --only-show-errors 2>$null
    if ($LASTEXITCODE -ne 0 -or
        [string]::IsNullOrWhiteSpace([string]$whatIfOutput)) {
        throw 'Resource-group full structured what-if failed.'
    }
    $whatIf = ($whatIfOutput -join [Environment]::NewLine) |
        ConvertFrom-Json -Depth 100 -NoEnumerate
    $whatIfTest =
        Test-WestGovernancePartialResumeWhatIf $whatIf $contract

    $inventoryAfter =
        Get-WestGovernancePartialResumeInventorySnapshot $contract
    $inventoryAfterTest =
        Test-WestGovernancePartialResumeInventory `
            $inventoryAfter $contract

    $capturedAt = [DateTimeOffset]::UtcNow
    $expiresAt = $capturedAt.AddMinutes(
        $contract.ValidationProofMaxAgeMinutes)
    $stateStable =
        Test-WestGovernanceInventoryStability `
            $inventoryBefore $inventoryAfter

    Write-WestPartialUtf8File `
        $inventoryBeforeStagingPath `
        ($inventoryBefore | ConvertTo-Json -Depth 100)
    Write-WestPartialUtf8File `
        $inventoryAfterStagingPath `
        ($inventoryAfter | ConvertTo-Json -Depth 100)
    $inventoryBeforeFileHash = (
        Get-FileHash `
            -LiteralPath $inventoryBeforeStagingPath `
            -Algorithm SHA256
    ).Hash
    $inventoryAfterFileHash = (
        Get-FileHash `
            -LiteralPath $inventoryAfterStagingPath `
            -Algorithm SHA256
    ).Hash

    $whatIfEvidence = [pscustomobject][ordered]@{
        schemaVersion = [int64]$contract.ValidationProofSchemaVersion
        workflow = 'west-governance-partial-resume-what-if'
        mode = $contract.Mode
        capturedAtUtc = $capturedAt.ToString(
            'yyyy-MM-ddTHH:mm:ss.fffZ')
        expiresAtUtc = $expiresAt.ToString(
            'yyyy-MM-ddTHH:mm:ss.fffZ')
        subscriptionId = $contract.SubscriptionId
        resourceGroupName = $contract.ResourceGroupName
        deploymentName = $contract.DeploymentName
        scope = 'resourceGroup'
        location = $contract.Location
        template = [pscustomobject][ordered]@{
            path = $contract.TemplateRelativePath
            sha256 = $templateHash
        }
        parameters = [pscustomobject][ordered]@{
            path = $contract.ParametersRelativePath
            sha256 = $parametersHash
        }
        package = [pscustomobject][ordered]@{
            path = $contract.PackageRelativePath
            sha256 = $packageHash
        }
        inventoryBefore = [pscustomobject][ordered]@{
            path = $contract.InventoryBeforeRelativePath
            sha256 = $inventoryBeforeFileHash
            stateSha256 = $inventoryBefore.stateSha256
            protectedStateSha256 =
                $inventoryBefore.protectedStateSha256
            schemaVersion = [int64]$inventoryBefore.schemaVersion
        }
        inventoryAfter = [pscustomobject][ordered]@{
            path = $contract.InventoryAfterRelativePath
            sha256 = $inventoryAfterFileHash
            stateSha256 = $inventoryAfter.stateSha256
            protectedStateSha256 =
                $inventoryAfter.protectedStateSha256
            schemaVersion = [int64]$inventoryAfter.schemaVersion
        }
        stateStable = $stateStable
        resultFormat = 'FullResourcePayloads'
        counts = $whatIfTest.Counts
        tupleSha256 = $whatIfTest.TupleSha256
        tuples = $whatIfTest.Tuples
        result = $whatIf
    }
    Write-WestPartialUtf8File `
        $whatIfStagingPath `
        ($whatIfEvidence | ConvertTo-Json -Depth 100)
    $whatIfFileHash = (
        Get-FileHash -LiteralPath $whatIfStagingPath -Algorithm SHA256
    ).Hash

    $errors = @(
        $inventoryBeforeTest.Errors
        $whatIfTest.Errors
        $inventoryAfterTest.Errors
        if (-not $stateStable) {
            'Protected inventory changed during non-mutating validation.'
        }
    ) | Sort-Object -Unique
    $technicalValidationPassed = (
        $inventoryBeforeTest.Valid -and
        $whatIfTest.Valid -and
        $inventoryAfterTest.Valid -and
        $stateStable
    )
    $proof = [pscustomobject][ordered]@{
        schemaVersion = [int64]$contract.ValidationProofSchemaVersion
        workflow = 'azure-validate'
        mode = $contract.Mode
        status = if ($technicalValidationPassed) {
            'Validated'
        }
        else {
            'Blocked'
        }
        validatedAtUtc = $capturedAt.ToString(
            'yyyy-MM-ddTHH:mm:ss.fffZ')
        expiresAtUtc = $expiresAt.ToString(
            'yyyy-MM-ddTHH:mm:ss.fffZ')
        subscriptionId = $contract.SubscriptionId
        resourceGroupName = $contract.ResourceGroupName
        deploymentName = $contract.DeploymentName
        scope = 'resourceGroup'
        location = $contract.Location
        template = [pscustomobject][ordered]@{
            path = $contract.TemplateRelativePath
            sha256 = $templateHash
        }
        parameters = [pscustomobject][ordered]@{
            path = $contract.ParametersRelativePath
            sha256 = $parametersHash
        }
        package = [pscustomobject][ordered]@{
            path = $contract.PackageRelativePath
            sha256 = $packageHash
        }
        inventoryBefore = [pscustomobject][ordered]@{
            path = $contract.InventoryBeforeRelativePath
            sha256 = $inventoryBeforeFileHash
            stateSha256 = $inventoryBefore.stateSha256
            protectedStateSha256 =
                $inventoryBefore.protectedStateSha256
            schemaVersion = [int64]$inventoryBefore.schemaVersion
        }
        inventoryAfter = [pscustomobject][ordered]@{
            path = $contract.InventoryAfterRelativePath
            sha256 = $inventoryAfterFileHash
            stateSha256 = $inventoryAfter.stateSha256
            protectedStateSha256 =
                $inventoryAfter.protectedStateSha256
            schemaVersion = [int64]$inventoryAfter.schemaVersion
        }
        armValidation = [pscustomobject][ordered]@{
            passed = $true
            validationLevel = 'Provider'
        }
        whatIf = [pscustomobject][ordered]@{
            path = $contract.WhatIfRelativePath
            sha256 = $whatIfFileHash
            resultFormat = 'FullResourcePayloads'
            tupleSha256 = $whatIfTest.TupleSha256
            create = [int64]$whatIfTest.Counts.Create
            modify = [int64]$whatIfTest.Counts.Modify
            delete = [int64]$whatIfTest.Counts.Delete
            ignore = [int64]$whatIfTest.Counts.Ignore
            noChange = [int64]$whatIfTest.Counts.NoChange
        }
        protectedStateStable = $stateStable
        governance = [pscustomobject][ordered]@{
            writerObjectId = $contract.GovernanceWriterObjectId
            writerDisplayName = $contract.GovernanceWriterDisplayName
            privateEndpointNsgId = $contract.PrivateEndpointNsgId
            verifierNsgId = $contract.VerifierNsgId
        }
        quota = [pscustomobject][ordered]@{
            candidateDisposition =
                $inventoryAfterTest.QuotaCandidateDisposition
            disposition = $inventoryAfterTest.QuotaDisposition
            observationsExpiresAtUtc =
                $inventoryAfter.state.observations.expiresAtUtc
        }
        technicalValidationPassed = $technicalValidationPassed
        independentReviewRequired = $false
        readyForDeployment = $technicalValidationPassed
        preAttempt = [pscustomobject][ordered]@{
            command = 'scripts\Test-WestPredeployment.ps1'
            resultPath = $contract.PreAttemptRelativePath
            schemaVersion = [int64]$contract.PreAttemptSchemaVersion
            maxAgeMinutes = [int64]$contract.PreAttemptMaxAgeMinutes
        }
        errors = $errors
    }

    if (Test-Path -LiteralPath $bundlePath) {
        Move-Item `
            -LiteralPath $bundlePath `
            -Destination $bundleBackupPath `
            -ErrorAction Stop
    }
    try {
        Move-Item `
            -LiteralPath $bundleStagingPath `
            -Destination $bundlePath `
            -ErrorAction Stop
        $bundlePromoted = $true
    }
    catch {
        if (Test-Path -LiteralPath $bundleBackupPath) {
            Move-Item `
                -LiteralPath $bundleBackupPath `
                -Destination $bundlePath `
                -ErrorAction Stop
        }
        throw
    }

    [IO.File]::Move(
        $inventoryBeforeStagingPath, $inventoryBeforePath, $true)
    [IO.File]::Move(
        $inventoryAfterStagingPath, $inventoryAfterPath, $true)
    [IO.File]::Move($whatIfStagingPath, $whatIfPath, $true)
    Write-WestPartialUtf8File `
        $proofStagingPath `
        ($proof | ConvertTo-Json -Depth 100)
    [IO.File]::Move($proofStagingPath, $proofPath, $true)
    if (Test-Path -LiteralPath $bundleBackupPath) {
        Remove-Item -LiteralPath $bundleBackupPath -Recurse -Force
    }

    $result = [pscustomobject][ordered]@{
        Status = $proof.status
        DeploymentName = $contract.DeploymentName
        TemplateSha256 = $templateHash
        ParametersSha256 = $parametersHash
        PackageSha256 = $packageHash
        InventoryBeforeSha256 = $inventoryBeforeFileHash
        InventoryAfterSha256 = $inventoryAfterFileHash
        ProtectedStateStable = $stateStable
        WhatIfSha256 = $whatIfFileHash
        WhatIfTupleSha256 = $whatIfTest.TupleSha256
        WhatIfCreate = $whatIfTest.Counts.Create
        WhatIfModify = $whatIfTest.Counts.Modify
        WhatIfDelete = $whatIfTest.Counts.Delete
        WhatIfIgnore = $whatIfTest.Counts.Ignore
        WhatIfNoChange = $whatIfTest.Counts.NoChange
        TechnicalValidationPassed = $technicalValidationPassed
        QuotaDisposition = $inventoryAfterTest.QuotaDisposition
        IndependentReviewRequired = $false
        ReadyForDeployment = $technicalValidationPassed
        Errors = $errors
        ProofPath = $contract.ProofRelativePath
    }
    $result | ConvertTo-Json -Depth 20
    if (-not $technicalValidationPassed) {
        exit 1
    }
}
finally {
    if (-not $bundlePromoted -and
        (Test-Path -LiteralPath $bundleStagingPath)) {
        Remove-Item -LiteralPath $bundleStagingPath -Recurse -Force
    }
    foreach ($path in @(
        $inventoryBeforeStagingPath,
        $inventoryAfterStagingPath,
        $whatIfStagingPath,
        $proofStagingPath
    )) {
        if (Test-Path -LiteralPath $path) {
            Remove-Item -LiteralPath $path -Force
        }
    }
}
