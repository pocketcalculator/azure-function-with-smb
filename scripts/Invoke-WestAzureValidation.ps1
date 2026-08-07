[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'WestPartialResumeContract.ps1')
. (Join-Path $PSScriptRoot 'WestGovernancePartialResumeContract.ps1')

$contract = Get-WestPartialResumeContract
$repositoryRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$resourceGroupExistsOutput = & az group exists `
    --subscription $contract.SubscriptionId `
    --name $contract.ResourceGroupName `
    --output tsv `
    --only-show-errors 2>$null
if ($LASTEXITCODE -ne 0) {
    throw 'Unable to determine the exact target resource-group state.'
}
if (([string]$resourceGroupExistsOutput).Trim() -ceq 'true') {
    & (Join-Path $PSScriptRoot 'Invoke-WestPartialResumeValidation.ps1')
    exit $LASTEXITCODE
}
$statusPath = Join-Path $repositoryRoot '.azure\validate-status.json'
$parametersPath =
    Join-Path $repositoryRoot '.azure\validation.parameters.json'
$proofPath = Join-Path $repositoryRoot '.azure\validation-proof.json'
$inventoryPath =
    Join-Path $repositoryRoot $contract.InventoryRelativePath
$whatIfPath = Join-Path $repositoryRoot $contract.WhatIfRelativePath
$preflightResultPath =
    Join-Path $repositoryRoot '.azure\preflight-result.json'
$bundlePath = Join-Path $repositoryRoot '.transient\azure-validate'
$bundleStagingPath =
    Join-Path $repositoryRoot '.transient\azure-validate-staging'
$bundleBackupPath =
    Join-Path $repositoryRoot '.transient\azure-validate-previous'
$stagingTemplatePath =
    Join-Path $bundleStagingPath 'main.subscription.json'
$stagingPackagePath =
    Join-Path $bundleStagingPath 'function-package.zip'
$publishPath =
    Join-Path $repositoryRoot 'src\bin\Release\net8.0\publish'
$proofStagingPath = "$proofPath.new"
$inventoryStagingPath = "$inventoryPath.new"
$whatIfStagingPath = "$whatIfPath.new"

function Write-Utf8File {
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

$account = Invoke-WestAzJson @(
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
    $proofStagingPath,
    $inventoryStagingPath,
    $whatIfStagingPath
)) {
    if (Test-Path -LiteralPath $path) {
        throw "Stale validation staging path exists: $path"
    }
}

foreach ($path in @($proofPath, $preflightResultPath)) {
    if (Test-Path -LiteralPath $path) {
        Remove-Item -LiteralPath $path -Force
    }
}

New-Item -ItemType Directory -Path $bundleStagingPath -ErrorAction Stop |
    Out-Null
$bundlePromoted = $false

try {
    & az bicep build `
        --file (Join-Path $repositoryRoot 'infra\main.subscription.bicep') `
        --outfile $stagingTemplatePath `
        --only-show-errors
    if ($LASTEXITCODE -ne 0) {
        throw 'Canonical subscription template compilation failed.'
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

    $inventory = Get-WestDeploymentInventorySnapshot $contract
    $inventoryTest = if ($inventory.state.mode -ceq 'Pristine') {
        Test-WestPristineInventory $inventory $contract
    }
    elseif ($inventory.state.mode -ceq 'PartialResume') {
        Test-WestPartialResumeInventory $inventory $contract
    }
    else {
        [pscustomobject]@{
            Valid = $false
            Errors = @('Deployment inventory mode is unsupported.')
        }
    }
    $validationOutput = & az deployment sub validate `
        --subscription $contract.SubscriptionId `
        --name $contract.DeploymentName `
        --location $contract.Location `
        --template-file $stagingTemplatePath `
        --parameters "@$parametersPath" `
        --validation-level Provider `
        --output json `
        --only-show-errors 2>$null
    if ($LASTEXITCODE -ne 0 -or
        [string]::IsNullOrWhiteSpace([string]$validationOutput)) {
        throw 'Subscription-scope ARM validation failed.'
    }
    $null = $validationOutput | ConvertFrom-Json -Depth 100

    $whatIfOutput = & az deployment sub what-if `
        --subscription $contract.SubscriptionId `
        --name $contract.DeploymentName `
        --location $contract.Location `
        --template-file $stagingTemplatePath `
        --parameters "@$parametersPath" `
        --validation-level Provider `
        --result-format FullResourcePayloads `
        --no-pretty-print `
        --output json `
        --only-show-errors 2>$null
    if ($LASTEXITCODE -ne 0 -or
        [string]::IsNullOrWhiteSpace([string]$whatIfOutput)) {
        throw 'Subscription-scope full structured what-if failed.'
    }
    $whatIf = ($whatIfOutput -join [Environment]::NewLine) |
        ConvertFrom-Json -Depth 100 -NoEnumerate
    $whatIfTest = if ($inventory.state.mode -ceq 'Pristine') {
        Test-WestPristineWhatIf $whatIf $contract
    }
    else {
        Test-WestPartialResumeWhatIf $whatIf $inventory $contract
    }
    $capturedAt = [DateTimeOffset]::UtcNow
    $expiresAt = $capturedAt.AddMinutes(60)
    $inventoryJson = $inventory | ConvertTo-Json -Depth 100
    Write-Utf8File $inventoryStagingPath $inventoryJson
    $inventoryFileHash = (
        Get-FileHash -LiteralPath $inventoryStagingPath -Algorithm SHA256
    ).Hash
    $whatIfEvidence = [pscustomobject][ordered]@{
        schemaVersion = [int64]2
        workflow = 'west-full-what-if'
        capturedAtUtc = $capturedAt.ToString(
            'yyyy-MM-ddTHH:mm:ss.fffZ')
        expiresAtUtc = $expiresAt.ToString(
            'yyyy-MM-ddTHH:mm:ss.fffZ')
        subscriptionId = $contract.SubscriptionId
        resourceGroupName = $contract.ResourceGroupName
        deploymentName = $contract.DeploymentName
        scope = 'subscription'
        location = $contract.Location
        mode = $inventory.state.mode
        template = [pscustomobject][ordered]@{
            path = '.transient\azure-validate\main.subscription.json'
            sha256 = $templateHash
        }
        parameters = [pscustomobject][ordered]@{
            path = '.azure\validation.parameters.json'
            sha256 = $parametersHash
        }
        package = [pscustomobject][ordered]@{
            path = '.transient\azure-validate\function-package.zip'
            sha256 = $packageHash
        }
        inventory = [pscustomobject][ordered]@{
            path = $contract.InventoryRelativePath
            sha256 = $inventoryFileHash
            stateSha256 = $inventory.stateSha256
            schemaVersion = [int64]$inventory.schemaVersion
        }
        resultFormat = 'FullResourcePayloads'
        counts = $whatIfTest.Counts
        tupleSha256 = $whatIfTest.TupleSha256
        tuples = $whatIfTest.Tuples
        result = $whatIf
    }
    $whatIfJson = $whatIfEvidence | ConvertTo-Json -Depth 100
    Write-Utf8File $whatIfStagingPath $whatIfJson
    $whatIfFileHash = (
        Get-FileHash -LiteralPath $whatIfStagingPath -Algorithm SHA256
    ).Hash

    $proof = [pscustomobject][ordered]@{
        schemaVersion = [int64]5
        workflow = 'azure-validate'
        mode = $inventory.state.mode
        validatedAtUtc = $capturedAt.ToString(
            'yyyy-MM-ddTHH:mm:ss.fffZ')
        expiresAtUtc = $expiresAt.ToString(
            'yyyy-MM-ddTHH:mm:ss.fffZ')
        subscriptionId = $contract.SubscriptionId
        deploymentName = $contract.DeploymentName
        scope = 'subscription'
        location = $contract.Location
        resourceGroupName = $contract.ResourceGroupName
        template = [pscustomobject][ordered]@{
            path = '.transient\azure-validate\main.subscription.json'
            sha256 = $templateHash
        }
        parameters = [pscustomobject][ordered]@{
            path = '.azure\validation.parameters.json'
            sha256 = $parametersHash
        }
        package = [pscustomobject][ordered]@{
            path = '.transient\azure-validate\function-package.zip'
            sha256 = $packageHash
        }
        inventory = [pscustomobject][ordered]@{
            path = $contract.InventoryRelativePath
            sha256 = $inventoryFileHash
            stateSha256 = $inventory.stateSha256
            schemaVersion = [int64]$inventory.schemaVersion
        }
        target = [pscustomobject][ordered]@{
            skuName = 'P0v4'
            skuTier = 'PremiumV4'
            capacity = [int64]1
            functionAppName = $contract.FunctionAppName
            hostingPlanName = $contract.HostingPlanName
            hostStorageAccountName = $contract.HostStorageAccountName
            targetStorageAccountName = $contract.TargetStorageAccountName
            targetShareName = $contract.TargetShareName
            virtualNetworkName = $contract.VirtualNetworkName
            logAnalyticsWorkspaceName =
                $contract.LogAnalyticsWorkspaceName
            applicationInsightsName =
                $contract.ApplicationInsightsName
        }
        armValidation = [pscustomobject][ordered]@{
            passed = $true
            validationLevel = 'Provider'
        }
        whatIf = [pscustomobject][ordered]@{
            path = $contract.WhatIfRelativePath
            sha256 = $whatIfFileHash
            tupleSha256 = $whatIfTest.TupleSha256
            resultFormat = 'FullResourcePayloads'
            create = [int64]$whatIfTest.Counts.Create
            modify = [int64]$whatIfTest.Counts.Modify
            delete = [int64]$whatIfTest.Counts.Delete
            ignore = [int64]$whatIfTest.Counts.Ignore
            noChange = [int64]$whatIfTest.Counts.NoChange
        }
        review = [pscustomobject][ordered]@{
            required = $inventory.state.mode -ceq 'PartialResume'
            status = if ($inventory.state.mode -ceq 'PartialResume') {
                'PendingIndependentReview'
            }
            else {
                'NotRequired'
            }
        }
        preflight = [pscustomobject][ordered]@{
            resultPath = '.azure\preflight-result.json'
            attemptSchemaVersion = [int64]2
            maximumDurationMinutes = [int64]10
            resultMaxAgeMinutes = [int64]15
            clockSkewMinutes = [int64]5
        }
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

    [IO.File]::Move($inventoryStagingPath, $inventoryPath, $true)
    [IO.File]::Move($whatIfStagingPath, $whatIfPath, $true)
    if (Test-Path -LiteralPath $bundleBackupPath) {
        Remove-Item -LiteralPath $bundleBackupPath -Recurse -Force
    }
    if (-not $inventoryTest.Valid -or -not $whatIfTest.Valid) {
        $validationErrors = @(
            $inventoryTest.Errors
            $whatIfTest.Errors
        )
        throw (
            'Partial-resume validation evidence was captured but rejected: ' +
            ($validationErrors -join ' '))
    }

    Write-Utf8File `
        $proofStagingPath `
        ($proof | ConvertTo-Json -Depth 20)
    [IO.File]::Move($proofStagingPath, $proofPath, $true)

    [pscustomobject][ordered]@{
        DeploymentName = $contract.DeploymentName
        Mode = $proof.mode
        TemplateSha256 = $templateHash
        ParametersSha256 = $parametersHash
        PackageSha256 = $packageHash
        InventorySha256 = $inventoryFileHash
        InventoryStateSha256 = $inventory.stateSha256
        WhatIfSha256 = $whatIfFileHash
        WhatIfTupleSha256 = $whatIfTest.TupleSha256
        ValidatedAtUtc = $proof.validatedAtUtc
        ExpiresAtUtc = $proof.expiresAtUtc
        ArmValidation = 'Passed'
        WhatIfCreate = $whatIfTest.Counts.Create
        WhatIfModify = $whatIfTest.Counts.Modify
        WhatIfDelete = $whatIfTest.Counts.Delete
        WhatIfIgnore = $whatIfTest.Counts.Ignore
        WhatIfNoChange = $whatIfTest.Counts.NoChange
        IndependentReviewRequired = $proof.review.required
        ReadyForDeployment = $false
        ProofPath = '.azure\validation-proof.json'
    } | ConvertTo-Json -Depth 5
}
finally {
    if (-not $bundlePromoted -and
        (Test-Path -LiteralPath $bundleStagingPath)) {
        Remove-Item -LiteralPath $bundleStagingPath -Recurse -Force
    }
    foreach ($path in @(
        $proofStagingPath,
        $inventoryStagingPath,
        $whatIfStagingPath
    )) {
        if (Test-Path -LiteralPath $path) {
            Remove-Item -LiteralPath $path -Force
        }
    }
}
