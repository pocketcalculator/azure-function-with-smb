[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Split-Path $PSScriptRoot -Parent),
    [string]$CompiledTemplatePath,
    [string]$CompiledSubscriptionTemplatePath
)

$ErrorActionPreference = 'Stop'
$failures = [System.Collections.Generic.List[string]]::new()
$passes = [System.Collections.Generic.List[string]]::new()

function Test-Contract {
    param(
        [Parameter(Mandatory)]
        [string]$Name,
        [Parameter(Mandatory)]
        [bool]$Condition,
        [string]$Detail = ''
    )

    if ($Condition) {
        $passes.Add($Name)
        return
    }

    $failures.Add($(if ($Detail) { "$Name — $Detail" } else { $Name }))
}

function Get-Text {
    param([Parameter(Mandatory)][string]$RelativePath)

    $path = Join-Path $RepositoryRoot $RelativePath
    if (-not (Test-Path -LiteralPath $path)) {
        return ''
    }

    return Get-Content -LiteralPath $path -Raw
}

function Test-ContainsAll {
    param(
        [Parameter(Mandatory)][string]$Text,
        [Parameter(Mandatory)][string[]]$Values
    )

    return @($Values | Where-Object { -not $Text.Contains($_, [StringComparison]::Ordinal) }).Count -eq 0
}

function Get-BicepResourceBlock {
    param(
        [Parameter(Mandatory)][string]$Text,
        [Parameter(Mandatory)][string]$Symbol
    )

    return [regex]::Match(
        $Text,
        "(?ms)^resource\s+$([regex]::Escape($Symbol))\s+.+?^\}").Value
}

function Get-CanonicalJson {
    param([Parameter(Mandatory)][string]$Path)

    return (Get-Content -LiteralPath $Path -Raw |
        ConvertFrom-Json -Depth 100 |
        ConvertTo-Json -Depth 100 -Compress)
}

function Get-ArmResources {
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object]$Resources
    )

    if ($Resources -is [System.Collections.IDictionary]) {
        return @($Resources.Values)
    }

    if ($Resources -is [System.Management.Automation.PSCustomObject]) {
        return @(
            $Resources.PSObject.Properties |
                ForEach-Object { $_.Value })
    }

    if ($Resources -is [System.Array]) {
        return @($Resources)
    }

    throw "ARM template 'resources' must be an array or object."
}

$runtimeFiles = Get-ChildItem `
    -LiteralPath (Join-Path $RepositoryRoot 'src') `
    -Filter '*.cs' `
    -File
$program = ($runtimeFiles | ForEach-Object {
    Get-Content -LiteralPath $_.FullName -Raw
}) -join "`n"
$writeFile = Get-Text 'src\WriteFile.cs'
$project = Get-Text 'src\AzureFunctionWithSmb.csproj'
$bicep = Get-Text 'infra\main.bicep'
$subscriptionBicep = Get-Text 'infra\main.subscription.bicep'
$lockBicep = Get-Text 'infra\resource-group-lock.bicep'
$readme = Get-Text 'README.md'
$architectureDocument = Get-Text 'docs\architecture-redesign.md'
$upgradeStatus = Get-Text 'upgrade-status.md'
$currentDocumentation = "$readme`n$architectureDocument`n$upgradeStatus"
$validationParametersText = Get-Text '.azure\validation.parameters.json'
$predeploymentScript = Get-Text 'scripts\Test-WestPredeployment.ps1'
$integrationSubnetBlock = Get-BicepResourceBlock $bicep 'integrationSubnet'
$verifierSubnetBlock = Get-BicepResourceBlock $bicep 'verifierSubnet'
$privateEndpointSubnetBlock =
    Get-BicepResourceBlock $bicep 'privateEndpointSubnet'
$functionAppBlock = Get-BicepResourceBlock $bicep 'functionApp'

Test-Contract 'Runtime consumes TargetFilesShareUri' ($program -match '\bTargetFilesShareUri\b')
Test-Contract 'Runtime rejects legacy target settings' (
    $program -notmatch '\bTargetFiles(Connection|ShareName)\b')
Test-Contract 'Runtime references Azure.Identity' (
    $project -match 'PackageReference\s+Include="Azure\.Identity"' -and
    $program -match '\bAzure\.Identity\b')
Test-Contract 'Production credential is system-assigned managed identity' (
    $program -match 'ManagedIdentityCredential' -and
    $program -match 'ManagedIdentityId\.SystemAssigned')
Test-Contract 'Developer credentials are explicitly bounded' (
    $program -notmatch '\bDefaultAzureCredential\b' -and
    $program -match '(AzureCliCredential|VisualStudioCredential|AzureDeveloperCliCredential)')
Test-Contract 'Share client requests backup intent' (
    $program -match 'ShareTokenIntent\s*=\s*ShareTokenIntent\.Backup')
Test-Contract 'URI validation requires HTTPS' (
    $program -match '(UriSchemeHttps|Scheme.+https|https.+Scheme)')
Test-Contract 'URI validation rejects query values' (
    $program -match '(Query|GetComponents\(.+Query)')
Test-Contract 'URI validation rejects user information' (
    $program -match '(UserInfo|userinfo)')
Test-Contract 'URI validation rejects fragments' (
    $program -match '(Fragment|fragment)')
Test-Contract 'URI validation constrains Azure Files host' (
    $program -match '(file\.core\.windows\.net|\.file\.)')
Test-Contract 'URI validation requires one share path segment' (
    $program -match '(Segments|AbsolutePath|LocalPath)')
Test-Contract 'Runtime preserves HTTP contract' (
    Test-ContainsAll $writeFile @(
        '[Function("WriteFile")]',
        'AuthorizationLevel.Function',
        'Route = "files"',
        'MaximumContentByteCount = 65_536',
        'ReplaceIfExists = false',
        'ResourceAlreadyExists',
        'FileAlreadyExists',
        'UploadIdMetadataName',
        'AcquireAsync',
        'DeleteAsync'
    ))
Test-Contract 'Runtime preserves cancellation semantics' (
    $writeFile -notmatch 'catch\s*\(\s*OperationCanceledException')

$expectedSettings = @(
    'TargetFilesShareUri',
    'AzureWebJobsStorage__blobServiceUri',
    'AzureWebJobsStorage__queueServiceUri',
    'AzureWebJobsStorage__tableServiceUri',
    'AzureWebJobsStorage__credential',
    'FUNCTIONS_EXTENSION_VERSION',
    'FUNCTIONS_WORKER_RUNTIME',
    'WEBSITE_RUN_FROM_PACKAGE',
    'WEBSITE_USE_PLACEHOLDER_DOTNETISOLATED',
    'APPLICATIONINSIGHTS_CONNECTION_STRING'
)

foreach ($setting in $expectedSettings) {
    Test-Contract "Setting '$setting' agrees across Bicep, runtime/docs" (
        $bicep.Contains($setting, [StringComparison]::Ordinal) -and
        ($program.Contains($setting, [StringComparison]::Ordinal) -or
         $readme.Contains($setting, [StringComparison]::Ordinal)))
}

$forbidden = @(
    'TargetFilesConnection',
    'TargetFilesShareName',
    'WEBSITE_CONTENTAZUREFILECONNECTIONSTRING',
    'WEBSITE_CONTENTSHARE',
    'listKeys(',
    'AccountKey=',
    'SharedAccessSignature='
)

foreach ($value in $forbidden) {
    Test-Contract "Forbidden production mechanism '$value' is absent" (
        -not ($bicep.Contains($value, [StringComparison]::OrdinalIgnoreCase) -or
              $program.Contains($value, [StringComparison]::OrdinalIgnoreCase)))
}

$bicepUsesLockedWestNames = Test-ContainsAll $bicep @(
    "param location string = 'westus2'",
    'func-azfuncsmb-pcsz-wus2-260806',
    'func-azfuncsmb-pcsz-wus2-260806-plan',
    'stafsmbhostwus2260806',
    'stafsmbdatawus2260806',
    'vnet-azfuncsmb-dev-westus2',
    'log-azfuncsmb-dev-westus2',
    'appi-azfuncsmb-dev-westus2'
)
$docsUseLockedWestNames = Test-ContainsAll $currentDocumentation @(
    'westus2',
    'rg-azfuncsmb-dev-westus2',
    'func-azfuncsmb-pcsz-wus2-260806',
    'stafsmbhostwus2260806',
    'stafsmbdatawus2260806'
)
Test-Contract 'West US 2 and locked names agree across Bicep and current docs' (
    $bicepUsesLockedWestNames -and $docsUseLockedWestNames)
Test-Contract 'Current hosting plan is PremiumV4 P0v4 with no executable B1 SKU' (
    $bicep -match "name:\s*'P0v4'" -and
    $bicep -match "tier:\s*'PremiumV4'" -and
    $bicep -notmatch "name:\s*'B1'" -and
    $bicep -notmatch "tier:\s*'Basic'")
Test-Contract 'Current executable validation has no caller evidence switches' (
    $predeploymentScript -notmatch '(?i)PriorP0v4CreateDeleteSucceeded|PriorB1|B1CreateDelete' -and
    $predeploymentScript -notmatch '(?i)\[switch\]\s*\$(ArmValidationPassed|WhatIfReviewed|DeploymentAuthorized)' -and
    $predeploymentScript -match [regex]::Escape('.azure\validation-proof.json') -and
    $predeploymentScript -match [regex]::Escape('.transient\azure-validate\main.subscription.json') -and
    $validationParametersText -notmatch '(?i)"B1"|"Basic"|"Y1"|"Dynamic"')
Test-Contract 'Current Bicep has no East or Canada dependency' (
    $bicep -notmatch '(?i)(eastus2|canadacentral|rg-azfuncsmb-dev-eastus2|stazfuncsmbpcsz260805)')
Test-Contract 'Target storage account, file service, and share are created' (
    $bicep -match "resource\s+targetStorageAccount\s+'Microsoft\.Storage/storageAccounts@[^']+'\s*=" -and
    $bicep -notmatch "resource\s+targetStorageAccount\s+'[^']+'\s+existing" -and
    $bicep -match "resource\s+targetFileService\s+'Microsoft\.Storage/storageAccounts/fileServices@[^']+'\s*=" -and
    $bicep -match "resource\s+targetShare\s+'Microsoft\.Storage/storageAccounts/fileServices/shares@[^']+'\s*=")
Test-Contract 'Target endpoint and RBAC bind to the created West target' (
    $bicep -match 'targetFilePrivateEndpoint' -and
    $bicep -match 'privateLinkServiceId:\s*targetStorageAccount\.id' -and
    $bicep -match 'targetShareDataRoleAssignment' -and
    $bicep -match 'guid\(targetShare\.id,\s*functionApp\.id')
Test-Contract 'Role names are deterministic' (
    $bicep -match "Microsoft\.Authorization/roleAssignments@" -and
    $bicep -match '\bguid\s*\(')
Test-Contract 'Privileged File role ID is present' (
    $bicep -match '69566ab7-960f-475b-8e7c-b3118f30c6bd')
Test-Contract 'Privileged File role is scoped through the target fileshare path' (
    $bicep -match 'fileServices/fileshares/providers/roleAssignments' -and
    $bicep -match 'targetShareDataRoleAssignment')
Test-Contract 'Role assignments identify ServicePrincipal' (
    $bicep -match "principalType:\s*'ServicePrincipal'")
Test-Contract 'Integration subnet delegates to Microsoft.Web/serverFarms' (
    $bicep -match "serviceName:\s*'Microsoft\.Web/serverFarms'")
Test-Contract 'Integration, private endpoint, and verifier subnets are separate' (
    Test-ContainsAll $bicep @(
        'snet-functions-integration',
        'snet-private-endpoints',
        'snet-smb-verifier'
    ))
Test-Contract 'Sibling subnet writes are serialized integration then verifier then private endpoint' (
    $integrationSubnetBlock -notmatch 'dependsOn' -and
    $verifierSubnetBlock -match '(?s)dependsOn:\s*\[\s*integrationSubnet\s*\]' -and
    $privateEndpointSubnetBlock -match '(?s)dependsOn:\s*\[\s*verifierSubnet\s*\]')
Test-Contract 'VNet retains the live private endpoint VNet policy' (
    $bicep -match "privateEndpointVNetPolicies:\s*'Disabled'" -and
    $privateEndpointSubnetBlock -match
        "privateEndpointNetworkPolicies:\s*'Disabled'")
Test-Contract 'All private DNS links retain Default resolution policy' (
    ([regex]::Matches(
        $bicep,
        "resolutionPolicy:\s*'Default'")).Count -eq 4)
Test-Contract 'Existing share update omits create-only enabledProtocols' (
    $bicep -match "accessTier:\s*'TransactionOptimized'" -and
    $bicep -match 'shareQuota:\s*100' -and
    $bicep -notmatch 'enabledProtocols:')
Test-Contract 'Function waits for integration subnet and all private endpoints' (
    $functionAppBlock -match 'virtualNetworkSubnetId:\s*integrationSubnet\.id' -and
    (Test-ContainsAll $functionAppBlock @(
        'hostBlobPrivateEndpoint',
        'hostQueuePrivateEndpoint',
        'hostTablePrivateEndpoint',
        'targetFilePrivateEndpoint'
    )))
Test-Contract 'SCM and app basic publishing credentials are disabled' (
    $bicep -match 'basicPublishingCredentialsPolicies' -and
    $bicep -match "name:\s*'scm'" -and
    $bicep -match "allow:\s*false")
Test-Contract 'Four required private DNS zone definitions are present' (
    Test-ContainsAll $bicep @(
        'privatelink.blob.',
        'privatelink.queue.',
        'privatelink.table.',
        'privatelink.file.'
    ))
Test-Contract 'Four required private endpoint group IDs are present' (
    $bicep -match "'blob'" -and $bicep -match "'queue'" -and
    $bicep -match "'table'" -and $bicep -match "'file'")
Test-Contract 'Public Function and SCM ingress are explicitly accepted and storage remains private' (
    $bicep -match "publicNetworkAccess:\s*'Enabled'" -and
    $bicep -match 'basicPublishingCredentialsPolicies' -and
    $currentDocumentation -match '(?i)public Function' -and
    $currentDocumentation -match '(?i)public SCM' -and
    $currentDocumentation -match '(?i)(accepted|accepts).*(trade-off|exposure)')
Test-Contract 'Verifier role is persistent when parameterized and cleanup removes it explicitly' (
    $bicep -match 'smbVerifierShareDataRoleAssignment.+if\s*\(smbVerifierPrincipalId\s*!=\s*null\)' -and
    $currentDocumentation -match '(?i)persistent' -and
    $currentDocumentation -match '(?i)remove.+smbVerifierPrincipalId' -and
    $currentDocumentation -match '(?i)(remove|delete).+verifier.+(role|assignment)')
Test-Contract 'Project deletion lock is named, fail-safe, and documented for explicit removal' (
    $subscriptionBicep -match "lockName:\s*'lock-azfuncsmb-protect'" -and
    $lockBicep -match "level:\s*'CanNotDelete'" -and
    $currentDocumentation -match '(?i)lock-azfuncsmb-protect' -and
    $currentDocumentation -match '(?i)unlock authorization' -and
    $currentDocumentation -match '(?i)cleanup')

try {
    $validationParameters = $validationParametersText | ConvertFrom-Json -Depth 20
    $parameterNames = @($validationParameters.parameters.PSObject.Properties.Name)
    $allowedParameterNames = @('location', 'resourceGroupName', 'tags', 'smbVerifierPrincipalId')
    $parametersAreSafe = (
        @($parameterNames | Where-Object { $_ -notin $allowedParameterNames }).Count -eq 0 -and
        $validationParameters.parameters.location.value -eq 'westus2' -and
        $validationParameters.parameters.resourceGroupName.value -eq 'rg-azfuncsmb-dev-westus2' -and
        $validationParametersText -notmatch '(?i)(eastus2|canadacentral|B1|Consumption|AccountKey|listKeys)'
    )
}
catch {
    $parametersAreSafe = $false
}
Test-Contract 'Validation parameters contain only safe locked West wrapper inputs' $parametersAreSafe

$infraJsonFiles = @(
    Get-ChildItem `
        -LiteralPath (Join-Path $RepositoryRoot 'infra') `
        -Filter '*.json' `
        -File `
        -ErrorAction SilentlyContinue
)

if ($infraJsonFiles.Count -eq 0) {
    Test-Contract 'No generated deployable ARM JSON remains under infra' $true
}
else {
    foreach ($infraJsonFile in $infraJsonFiles) {
        $infraJsonText = Get-Content -LiteralPath $infraJsonFile.FullName -Raw
        try {
            $infraJson = $infraJsonText | ConvertFrom-Json -Depth 100
            $isDeploymentTemplate = [string]$infraJson.'$schema' -match 'deploymentTemplate'
            if (-not $isDeploymentTemplate) {
                continue
            }

            $infraResources = @(Get-ArmResources $infraJson.resources)
            $infraStorageResources = @(
                $infraResources |
                    Where-Object type -eq 'Microsoft.Storage/storageAccounts')
            $containsOldArchitecture = (
                $infraJsonText -match '(?i)("Y1"|"Dynamic"|listKeys|TargetFilesConnection|TargetFilesShareName|WEBSITE_CONTENTAZUREFILECONNECTIONSTRING|WEBSITE_CONTENTSHARE|AccountKey=)' -or
                @($infraStorageResources | Where-Object {
                    $_.properties.allowSharedKeyAccess -eq $true -or
                    $_.properties.publicNetworkAccess -eq 'Enabled'
                }).Count -gt 0
            )

            Test-Contract "Generated template '$($infraJsonFile.Name)' has no old architecture markers" (
                -not $containsOldArchitecture)

            if ($CompiledTemplatePath -and (Test-Path -LiteralPath $CompiledTemplatePath)) {
                Test-Contract "Generated template '$($infraJsonFile.Name)' matches current Bicep" (
                    (Get-CanonicalJson $infraJsonFile.FullName) -ceq
                    (Get-CanonicalJson $CompiledTemplatePath))
            }
        }
        catch {
            Test-Contract "Infra JSON '$($infraJsonFile.Name)' is valid deployable JSON" $false
        }
    }
}

if ($CompiledTemplatePath) {
    Test-Contract 'Compiled ARM template exists' (Test-Path -LiteralPath $CompiledTemplatePath)
    if (Test-Path -LiteralPath $CompiledTemplatePath) {
        $templateText = Get-Content -LiteralPath $CompiledTemplatePath -Raw
        $template = $templateText | ConvertFrom-Json -Depth 100
        $resources = @(Get-ArmResources $template.resources)
        $resourcesHaveValidShape = (
            $resources.Count -gt 0 -and
            @($resources | Where-Object {
                $null -eq $_ -or
                [string]::IsNullOrWhiteSpace([string]$_.type)
            }).Count -eq 0
        )
        $plan = @($resources | Where-Object type -eq 'Microsoft.Web/serverfarms')
        $site = @($resources | Where-Object type -eq 'Microsoft.Web/sites')
        $storage = @($resources | Where-Object type -eq 'Microsoft.Storage/storageAccounts')
        $fileServices = @(
            $resources |
                Where-Object type -eq 'Microsoft.Storage/storageAccounts/fileServices')
        $shares = @(
            $resources |
                Where-Object type -eq 'Microsoft.Storage/storageAccounts/fileServices/shares')
        $privateDnsZones = @(
            $resources | Where-Object type -eq 'Microsoft.Network/privateDnsZones')
        $conditionalVerifierRoles = @(
            $resources |
                Where-Object {
                    $_.type -like '*roleAssignments' -and
                    -not [string]::IsNullOrWhiteSpace([string]$_.condition) -and
                    ([string]$_.name -match 'smbVerifierPrincipalId')
                })
        $baselineResources = @(
            $resources |
                Where-Object { $_ -notin $conditionalVerifierRoles })

        Test-Contract 'Compiled ARM resources normalize to typed resource objects' (
            $resourcesHaveValidShape)
        Test-Contract 'Dedicated plan is Windows PremiumV4 P0v4' (
            $plan.Count -eq 1 -and
            $plan[0].sku.name -eq 'P0v4' -and
            $plan[0].sku.tier -eq 'PremiumV4' -and
            -not $plan[0].properties.reserved)
        Test-Contract 'Function has system identity and Always On' (
            $site.Count -ge 1 -and
            $site[0].identity.type -match 'SystemAssigned' -and
            $site[0].properties.siteConfig.alwaysOn -eq $true)
        Test-Contract 'Function uses regional VNet integration' (
            $site.Count -ge 1 -and
            $null -ne $site[0].properties.virtualNetworkSubnetId)
        $integrationSubnetResource = $template.resources.integrationSubnet
        $verifierSubnetResource = $template.resources.verifierSubnet
        $privateEndpointSubnetResource = $template.resources.privateEndpointSubnet
        $functionAppResource = $template.resources.functionApp
        Test-Contract 'Compiled graph serializes sibling subnet writes' (
            @($verifierSubnetResource.dependsOn) -contains 'integrationSubnet' -and
            @($privateEndpointSubnetResource.dependsOn) -contains 'verifierSubnet' -and
            @($privateEndpointSubnetResource.dependsOn) -notcontains 'integrationSubnet')
        Test-Contract 'Compiled Function waits for subnet and four private endpoints' (
            @(@(
                'integrationSubnet',
                'hostBlobPrivateEndpoint',
                'hostQueuePrivateEndpoint',
                'hostTablePrivateEndpoint',
                'targetFilePrivateEndpoint'
            ) | Where-Object {
                @($functionAppResource.dependsOn) -notcontains $_
            }).Count -eq 0)
        Test-Contract 'Compiled partial-resume normalization is exact' (
            $template.resources.virtualNetwork.properties.
                privateEndpointVNetPolicies -eq 'Disabled' -and
            $template.resources.privateEndpointSubnet.properties.
                privateEndpointNetworkPolicies -eq 'Disabled' -and
            @(@(
                'blobPrivateDnsLink',
                'queuePrivateDnsLink',
                'tablePrivateDnsLink',
                'filePrivateDnsLink'
            ) | Where-Object {
                $template.resources.$_.properties.resolutionPolicy -ne
                    'Default'
            }).Count -eq 0 -and
            $null -eq $template.resources.targetShare.properties.
                PSObject.Properties['enabledProtocols'])
        Test-Contract 'Created storage is private and keyless' (
            $storage.Count -eq 2 -and
            @($storage | Where-Object {
                $_.properties.allowSharedKeyAccess -ne $false -or
                $_.properties.publicNetworkAccess -ne 'Disabled' -or
                $_.properties.supportsHttpsTrafficOnly -ne $true -or
                $_.properties.minimumTlsVersion -notin @('TLS1_2', 'TLS1_3') -or
                $_.properties.allowBlobPublicAccess -ne $false -or
                $_.properties.defaultToOAuthAuthentication -ne $true
            }).Count -eq 0)
        Test-Contract 'Compiled template creates the target file service and share' (
            $fileServices.Count -eq 1 -and $shares.Count -eq 1)
        Test-Contract 'Compiled template has 35 baseline resources plus optional verifier role' (
            $baselineResources.Count -eq 35 -and
            $conditionalVerifierRoles.Count -eq 1)
        Test-Contract 'Compiled template creates four private DNS zones' (
            $privateDnsZones.Count -eq 4)
        Test-Contract 'Compiled template is West-local with no historical resource dependency' (
            $templateText -match '(?i)westus2' -and
            $templateText -notmatch '(?i)(eastus2|canadacentral|rg-azfuncsmb-dev-eastus2|stazfuncsmbpcsz260805)')
        Test-Contract 'Compiled template contains no secret-bearing outputs' (
            $templateText -notmatch '(?i)(AccountKey=|SharedAccessSignature=|listKeys|connectionString.+value)')
        Test-Contract 'Compiled template contains no executable B1 or Consumption plan' (
            $templateText -notmatch '(?i)("B1"|"Basic"|"Y1"|"Dynamic")')
    }
}

if ($CompiledSubscriptionTemplatePath) {
    Test-Contract 'Compiled subscription ARM template exists' (
        Test-Path -LiteralPath $CompiledSubscriptionTemplatePath)
    if (Test-Path -LiteralPath $CompiledSubscriptionTemplatePath) {
        $subscriptionTemplateText = Get-Content `
            -LiteralPath $CompiledSubscriptionTemplatePath `
            -Raw
        $subscriptionTemplate = $subscriptionTemplateText |
            ConvertFrom-Json -Depth 100
        $subscriptionResources = @(
            Get-ArmResources $subscriptionTemplate.resources)
        $resourceGroups = @(
            $subscriptionResources |
                Where-Object type -eq 'Microsoft.Resources/resourceGroups')
        $deployments = @(
            $subscriptionResources |
                Where-Object type -eq 'Microsoft.Resources/deployments')
        $applicationDeployments = @(
            $deployments |
                Where-Object {
                    @(Get-ArmResources $_.properties.template.resources |
                        Where-Object type -eq 'Microsoft.Web/serverfarms').Count -eq 1
                })
        $protectionDeployments = @(
            $deployments |
                Where-Object {
                    @(Get-ArmResources $_.properties.template.resources |
                        Where-Object type -eq 'Microsoft.Authorization/locks').Count -eq 1
                })
        $nestedLocks = @(
            $protectionDeployments |
                ForEach-Object {
                    Get-ArmResources $_.properties.template.resources |
                        Where-Object type -eq 'Microsoft.Authorization/locks'
                })

        Test-Contract 'Subscription wrapper has exact RG, deployment, and protection resources' (
            $subscriptionResources.Count -eq 3 -and
            $resourceGroups.Count -eq 1 -and
            $deployments.Count -eq 2 -and
            $applicationDeployments.Count -eq 1 -and
            $protectionDeployments.Count -eq 1 -and
            $nestedLocks.Count -eq 1)
        $protectionDependencies = [string]::Join(
            ' ',
            @($protectionDeployments[0].dependsOn))
        $applicationDependencies = [string]::Join(
            ' ',
            @($applicationDeployments[0].dependsOn))
        Test-Contract 'Subscription protection lock is CanNotDelete' (
            $nestedLocks[0].properties.level -eq 'CanNotDelete')
        Test-Contract 'Subscription deployment order is RG then lock then application graph' (
            $resourceGroups.Count -eq 1 -and
            @($protectionDeployments[0].dependsOn).Count -gt 0 -and
            $protectionDependencies -match 'targetResourceGroup' -and
            $protectionDependencies -notmatch 'westDeployment' -and
            @($applicationDeployments[0].dependsOn).Count -gt 0 -and
            $applicationDependencies -match 'resourceGroupProtection')
        Test-Contract 'Subscription wrapper contains no executable B1 or stale region guidance' (
            $subscriptionTemplateText -notmatch '(?i)("B1"|"Basic"|"Y1"|"Dynamic"|eastus2|canadacentral)')
    }
}

[pscustomobject]@{
    Passed = $passes.Count
    Failed = $failures.Count
    Passes = $passes
    Failures = $failures
} | ConvertTo-Json -Depth 5

if ($failures.Count -gt 0) {
    exit 1
}
