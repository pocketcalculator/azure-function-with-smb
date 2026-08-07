[CmdletBinding()]
param(
    [switch]$SkipDotNet
)

$ErrorActionPreference = 'Stop'
$repositoryRoot = Split-Path $PSScriptRoot -Parent
$validationRoot = Join-Path $repositoryRoot 'tests\.artifacts'
$validationDirectory = Join-Path $validationRoot ([Guid]::NewGuid().ToString('N'))
$compiledTemplate = Join-Path $validationDirectory 'main.json'
$compiledSubscriptionTemplate = Join-Path $validationDirectory 'main.subscription.json'
$compiledPartialResumeTemplate =
    Join-Path $validationDirectory 'partial-resume.json'
$validationSucceeded = $false

New-Item -ItemType Directory -Path $validationDirectory -Force | Out-Null

try {
    & az bicep lint --file (Join-Path $repositoryRoot 'infra\main.bicep')
    if ($LASTEXITCODE -ne 0) {
        throw 'Bicep lint failed.'
    }

    & az bicep build `
        --file (Join-Path $repositoryRoot 'infra\main.bicep') `
        --outfile $compiledTemplate
    if ($LASTEXITCODE -ne 0) {
        throw 'Bicep build failed.'
    }

    & az bicep lint --file (Join-Path $repositoryRoot 'infra\main.subscription.bicep')
    if ($LASTEXITCODE -ne 0) {
        throw 'Subscription Bicep lint failed.'
    }

    & az bicep build `
        --file (Join-Path $repositoryRoot 'infra\main.subscription.bicep') `
        --outfile $compiledSubscriptionTemplate
    if ($LASTEXITCODE -ne 0) {
        throw 'Subscription Bicep build failed.'
    }

    & az bicep lint `
        --file (Join-Path $repositoryRoot 'infra\partial-resume.bicep')
    if ($LASTEXITCODE -ne 0) {
        throw 'Partial-resume Bicep lint failed.'
    }

    & az bicep build `
        --file (Join-Path $repositoryRoot 'infra\partial-resume.bicep') `
        --outfile $compiledPartialResumeTemplate
    if ($LASTEXITCODE -ne 0) {
        throw 'Partial-resume Bicep build failed.'
    }

    if (-not $SkipDotNet) {
        & dotnet restore (Join-Path $repositoryRoot 'src\AzureFunctionWithSmb.csproj')
        if ($LASTEXITCODE -ne 0) { throw '.NET restore failed.' }

        & dotnet build `
            (Join-Path $repositoryRoot 'src\AzureFunctionWithSmb.csproj') `
            --configuration Release `
            --no-restore
        if ($LASTEXITCODE -ne 0) { throw '.NET build failed.' }

        & dotnet publish `
            (Join-Path $repositoryRoot 'src\AzureFunctionWithSmb.csproj') `
            --configuration Release `
            --no-build
        if ($LASTEXITCODE -ne 0) { throw '.NET publish failed.' }

        & dotnet run `
            --project (Join-Path $repositoryRoot 'tests\AzureFunctionWithSmb.ContractTests\AzureFunctionWithSmb.ContractTests.csproj') `
            --configuration Release
        if ($LASTEXITCODE -ne 0) { throw 'Runtime contract tests failed.' }

        $xunitProject = Join-Path `
            $repositoryRoot `
            'tests\AzureFunctionWithSmb.Tests\AzureFunctionWithSmb.Tests.csproj'
        if (Test-Path -LiteralPath $xunitProject) {
            & dotnet test $xunitProject --configuration Release
            if ($LASTEXITCODE -ne 0) { throw 'xUnit tests failed.' }
        }

        $publishRoot = Join-Path $repositoryRoot 'src\bin\Release\net8.0\publish'
        if (-not (Test-Path -LiteralPath (Join-Path $publishRoot 'host.json'))) {
            throw 'Published package root does not contain host.json.'
        }

        $packageHash = Get-FileHash `
            -Algorithm SHA256 `
            -LiteralPath (Join-Path $publishRoot 'AzureFunctionWithSmb.dll')
        Write-Output "Published assembly SHA-256: $($packageHash.Hash)"
    }

    & (Join-Path $repositoryRoot 'tests\Redesign.Static.Tests.ps1') `
        -RepositoryRoot $repositoryRoot `
        -CompiledTemplatePath $compiledTemplate `
        -CompiledSubscriptionTemplatePath $compiledSubscriptionTemplate
    if ($LASTEXITCODE -ne 0) {
        throw 'Redesign static contract checks failed.'
    }

    & (Join-Path $repositoryRoot 'tests\P0v4.Predeployment.Tests.ps1') `
        -RepositoryRoot $repositoryRoot `
        -CompiledSubscriptionTemplatePath $compiledSubscriptionTemplate
    if ($LASTEXITCODE -ne 0) {
        throw 'P0v4 predeployment parser tests failed.'
    }

    & (Join-Path $repositoryRoot `
        'tests\WestGovernancePartialResume.Tests.ps1') `
        -RepositoryRoot $repositoryRoot `
        -CompiledPartialResumeTemplatePath $compiledPartialResumeTemplate
    if ($LASTEXITCODE -ne 0) {
        throw 'West governance partial-resume tests failed.'
    }

    $validationSucceeded = $true
}
finally {
    $cleanupError = $null

    try {
        if (Test-Path -LiteralPath $validationDirectory) {
            Remove-Item -LiteralPath $validationDirectory -Recurse -Force
        }

        if ((Test-Path -LiteralPath $validationRoot) -and
            -not (Get-ChildItem -LiteralPath $validationRoot -Force)) {
            Remove-Item -LiteralPath $validationRoot -Force
        }
    }
    catch {
        $cleanupError = $_
        Write-Error "Validation artifact cleanup failed: $($_.Exception.Message)" `
            -ErrorAction Continue
    }

    if ($validationSucceeded -and $null -ne $cleanupError) {
        throw 'Validation succeeded, but temporary artifact cleanup failed.'
    }
}
