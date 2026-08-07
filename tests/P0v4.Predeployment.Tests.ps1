[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Split-Path $PSScriptRoot -Parent),
    [string]$CompiledSubscriptionTemplatePath
)

$ErrorActionPreference = 'Stop'
$scriptPath = Join-Path $RepositoryRoot 'scripts\Test-WestPredeployment.ps1'
. (Join-Path $RepositoryRoot 'scripts\WestPartialResumeContract.ps1')
$tokens = $null
$parseErrors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile(
    $scriptPath,
    [ref]$tokens,
    [ref]$parseErrors)
if ($parseErrors.Count -gt 0) {
    throw 'Test-WestPredeployment.ps1 has parser errors.'
}

$requiredFunctions = @(
    'Get-WestDeploymentContract',
    'Test-ExactPropertySet',
    'Test-NoDuplicateJsonProperties',
    'ConvertFrom-StrictJson',
    'Get-CanonicalWorkspacePath',
    'Get-UsageItems',
    'Test-KnownRegionalVmUsageEntry',
    'ConvertTo-NormalizedQuotaIdentityPart',
    'Test-QuotaIdentityNearMatch',
    'Find-QuotaIdentityCandidates',
    'Find-RegionalVmUsage',
    'Test-JsonInteger',
    'Get-QuotaTelemetryResult',
    'Test-KnownMicrosoftWebQuotaLimitEntry',
    'Get-NoAdjustableMicrosoftWebQuotaResult',
    'Test-KnownComputeQuotaLimitEntry',
    'Test-KnownComputeQuotaUsageEntry',
    'Get-ComputeCapacityResult',
    'Test-Sha256',
    'Test-FreshValidationTimestamp',
    'Get-CanonicalUtcTimestampResult',
    'Test-PreflightObservationTimeline',
    'New-PreflightAttemptEvidence',
    'Test-PreflightAttemptEvidence',
    'Write-CanonicalPreflightResult',
    'Test-ValidationEvidence',
    'Get-ArmResources',
    'Test-CanonicalTemplateContract',
    'Test-PackageArchive',
    'Get-PredeploymentReadiness'
)
foreach ($name in $requiredFunctions) {
    $functionAst = $ast.Find({
        param($node)
        $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and
        $node.Name -eq $name
    }, $true)
    if ($null -eq $functionAst) {
        throw "Required parser function '$name' is missing."
    }
    Invoke-Expression $functionAst.Extent.Text
}

$failures = [System.Collections.Generic.List[string]]::new()
$passes = [System.Collections.Generic.List[string]]::new()

function Test-Case {
    param([string]$Name, [bool]$Condition)
    if ($Condition) {
        $passes.Add($Name)
    }
    else {
        $failures.Add($Name)
    }
}

function Test-Rejected {
    param([Parameter(Mandatory)][scriptblock]$Action)
    try {
        & $Action | Out-Null
        return $false
    }
    catch {
        return $true
    }
}

function Copy-JsonObject {
    param([Parameter(Mandatory)][object]$Value)
    return $Value | ConvertTo-Json -Depth 100 -Compress |
        ConvertFrom-Json -Depth 100 -NoEnumerate
}

function New-Usage {
    param(
        [object]$Current,
        [object]$Limit,
        [string]$Value = '*',
        [string]$LocalizedValue = 'Total Regional VMs',
        [string]$Unit = 'Instances'
    )
    return [pscustomobject]@{
        name = [pscustomobject]@{
            value = $Value
            localizedValue = $LocalizedValue
        }
        currentValue = $Current
        limit = $Limit
        unit = $Unit
    }
}

function New-Proof {
    param(
        [Parameter(Mandatory)][object]$Contract,
        [Parameter(Mandatory)][hashtable]$Digests,
        [Parameter(Mandatory)][object]$Inventory,
        [Parameter(Mandatory)][object]$WhatIfEvidence,
        [DateTimeOffset]$ValidatedAtUtc = [DateTimeOffset]::UtcNow
    )
    return [pscustomobject]@{
        schemaVersion = [int64]$Contract.ValidationProofSchemaVersion
        workflow = 'azure-validate'
        mode = 'PartialResume'
        validatedAtUtc = $ValidatedAtUtc.ToString(
            'yyyy-MM-ddTHH:mm:ss.fffZ')
        expiresAtUtc = $ValidatedAtUtc.AddMinutes(
            $Contract.ValidationProofMaxAgeMinutes).ToString(
                'yyyy-MM-ddTHH:mm:ss.fffZ')
        subscriptionId = $Contract.SubscriptionId
        deploymentName = $Contract.DeploymentName
        scope = 'subscription'
        location = $Contract.Location
        resourceGroupName = $Contract.ResourceGroupName
        template = [pscustomobject]@{
            path = $Contract.TemplateRelativePath
            sha256 = $Digests.Template
        }
        parameters = [pscustomobject]@{
            path = $Contract.ParametersRelativePath
            sha256 = $Digests.Parameters
        }
        package = [pscustomobject]@{
            path = $Contract.PackageRelativePath
            sha256 = $Digests.Package
        }
        inventory = [pscustomobject]@{
            path = $Contract.InventoryRelativePath
            sha256 = $Digests.Inventory
            stateSha256 = $Inventory.stateSha256
            schemaVersion = [int64]$Contract.InventorySchemaVersion
        }
        target = [pscustomobject]@{
            skuName = $Contract.SkuName
            skuTier = $Contract.SkuTier
            capacity = [int64]$Contract.Capacity
            functionAppName = $Contract.FunctionAppName
            hostingPlanName = $Contract.HostingPlanName
            hostStorageAccountName = $Contract.HostStorageAccountName
            targetStorageAccountName = $Contract.TargetStorageAccountName
            targetShareName = $Contract.TargetShareName
            virtualNetworkName = $Contract.VirtualNetworkName
            logAnalyticsWorkspaceName = $Contract.LogAnalyticsWorkspaceName
            applicationInsightsName = $Contract.ApplicationInsightsName
        }
        armValidation = [pscustomobject]@{
            passed = $true
            validationLevel = 'Provider'
        }
        whatIf = [pscustomobject]@{
            path = $Contract.WhatIfRelativePath
            sha256 = $Digests.WhatIf
            tupleSha256 = $WhatIfEvidence.tupleSha256
            resultFormat = 'FullResourcePayloads'
            create = [int64]9
            modify = [int64]10
            delete = [int64]0
            ignore = [int64]5
            noChange = [int64]18
        }
        review = [pscustomobject]@{
            required = $true
            status = 'PendingIndependentReview'
        }
        preflight = [pscustomobject]@{
            resultPath = $Contract.PreflightResultRelativePath
            attemptSchemaVersion =
                [int64]$Contract.PreflightResultSchemaVersion
            maximumDurationMinutes =
                [int64]$Contract.PreflightMaximumDurationMinutes
            resultMaxAgeMinutes =
                [int64]$Contract.PreflightResultMaxAgeMinutes
            clockSkewMinutes =
                [int64]$Contract.ValidationProofClockSkewMinutes
        }
    }
}

function New-PartialInventory {
        param(
            [Parameter(Mandatory)][object]$Contract,
            [DateTimeOffset]$ObservedAtUtc = [DateTimeOffset]::UtcNow
        )

        $rg = $Contract.ResourceGroupId
        $vnetId = $Contract.ExpectedVirtualNetworkId
        $privateSubnetId =
            "$vnetId/subnets/$($Contract.PrivateEndpointSubnetName)"
        $topLevelIds = @(
            "$rg/providers/Microsoft.Insights/components/$($Contract.ApplicationInsightsName)",
            "$rg/providers/Microsoft.Network/privateDnsZones/privatelink.blob.core.windows.net",
            "$rg/providers/Microsoft.Network/privateDnsZones/privatelink.blob.core.windows.net/virtualNetworkLinks/$($Contract.VirtualNetworkName)-link",
            "$rg/providers/Microsoft.Network/privateDnsZones/privatelink.file.core.windows.net",
            "$rg/providers/Microsoft.Network/privateDnsZones/privatelink.file.core.windows.net/virtualNetworkLinks/$($Contract.VirtualNetworkName)-link",
            "$rg/providers/Microsoft.Network/privateDnsZones/privatelink.queue.core.windows.net",
            "$rg/providers/Microsoft.Network/privateDnsZones/privatelink.queue.core.windows.net/virtualNetworkLinks/$($Contract.VirtualNetworkName)-link",
            "$rg/providers/Microsoft.Network/privateDnsZones/privatelink.table.core.windows.net",
            "$rg/providers/Microsoft.Network/privateDnsZones/privatelink.table.core.windows.net/virtualNetworkLinks/$($Contract.VirtualNetworkName)-link",
            "$rg/providers/Microsoft.Network/privateEndpoints/pe-$($Contract.HostStorageAccountName)-blob",
            "$rg/providers/Microsoft.Network/privateEndpoints/pe-$($Contract.HostStorageAccountName)-queue",
            "$rg/providers/Microsoft.Network/privateEndpoints/pe-$($Contract.HostStorageAccountName)-table",
            "$rg/providers/Microsoft.Network/privateEndpoints/pe-$($Contract.TargetStorageAccountName)-file",
            $vnetId,
            "$rg/providers/Microsoft.OperationalInsights/workspaces/$($Contract.LogAnalyticsWorkspaceName)",
            "$rg/providers/Microsoft.Storage/storageAccounts/$($Contract.HostStorageAccountName)",
            "$rg/providers/Microsoft.Storage/storageAccounts/$($Contract.TargetStorageAccountName)",
            "$rg/providers/Microsoft.Web/serverfarms/$($Contract.HostingPlanName)",
            "$rg/providers/microsoft.insights/actiongroups/Application Insights Smart Detection"
        )
        $topLevelIds += @(
            $Contract.ExpectedPrivateEndpoints.PSObject.Properties |
                ForEach-Object { $_.Value.NicId }
        )
        $privateEndpoints = @(
            foreach ($property in @(
                $Contract.ExpectedPrivateEndpoints.PSObject.Properties |
                    Sort-Object Name
            )) {
                $expected = $property.Value
                [pscustomobject][ordered]@{
                    id =
                        "$rg/providers/Microsoft.Network/privateEndpoints/" +
                        $property.Name
                    name = $property.Name
                    provisioningState = 'Succeeded'
                    isIPv6EnabledPrivateEndpoint = $false
                    connectionStatus = 'Approved'
                    connectionDescription = 'Auto-Approved'
                    privateLinkServiceId = $expected.PrivateLinkServiceId
                    groupIds = @($expected.GroupId)
                    nicIds = @($expected.NicId)
                    subnetId = $privateSubnetId
                }
            }
        )
        $dnsLinks = @(
            foreach ($property in @(
                $Contract.ExpectedPrivateEndpoints.PSObject.Properties |
                    Sort-Object { $_.Value.Zone }
            )) {
                $expected = $property.Value
                [pscustomobject][ordered]@{
                    id =
                        "$rg/providers/Microsoft.Network/privateDnsZones/" +
                        "$($expected.Zone)/virtualNetworkLinks/" +
                        "$($Contract.VirtualNetworkName)-link"
                    zone = $expected.Zone
                    name = "$($Contract.VirtualNetworkName)-link"
                    provisioningState = 'Succeeded'
                    registrationEnabled = $false
                    resolutionPolicy = 'Default'
                    virtualNetworkId = $vnetId
                }
            }
        )
        $zoneGroups = @(
            foreach ($property in @(
                $Contract.ExpectedPrivateEndpoints.PSObject.Properties |
                    Sort-Object Name
            )) {
                $endpointName = $property.Name
                $expected = $property.Value
                $groupId =
                    "$rg/providers/Microsoft.Network/privateEndpoints/" +
                    "$endpointName/privateDnsZoneGroups/default"
                [pscustomobject][ordered]@{
                    id = $groupId
                    endpointName = $endpointName
                    name = 'default'
                    provisioningState = 'Succeeded'
                    configs = @(
                        [pscustomobject][ordered]@{
                            id =
                                "$groupId/privateDnsZoneConfigs/" +
                                $expected.GroupId
                            name = $expected.GroupId
                            type =
                                'Microsoft.Network/privateEndpoints/privateDnsZoneGroups/privateDnsZoneConfigs'
                            etag = $expected.ZoneConfigEtag
                            provisioningState = 'Succeeded'
                            privateDnsZoneId =
                                "$rg/providers/Microsoft.Network/" +
                                "privateDnsZones/$($expected.Zone)"
                            recordSetCount = [int64]1
                        }
                    )
                }
            }
        )
        $targetFileServiceId =
            "$rg/providers/Microsoft.Storage/storageAccounts/" +
            "$($Contract.TargetStorageAccountName)/fileServices/default"
        $state = [pscustomobject][ordered]@{
            mode = 'PartialResume'
            resourceGroup = [pscustomobject][ordered]@{
                id = $rg
                location = $Contract.Location
                provisioningState = 'Succeeded'
            }
            lock = [pscustomobject][ordered]@{
                id =
                    "$rg/providers/Microsoft.Authorization/locks/" +
                    $Contract.LockName
                name = $Contract.LockName
                level = 'CanNotDelete'
                scope = $rg
            }
            topLevelResources = @(
                $topLevelIds |
                    Sort-Object |
                    ForEach-Object {
                        [pscustomobject][ordered]@{
                            id = $_
                            name = $_.Substring($_.LastIndexOf('/') + 1)
                            type = 'pinned'
                        }
                    }
            )
            virtualNetwork = [pscustomobject][ordered]@{
                id = $vnetId
                provisioningState = 'Succeeded'
                privateEndpointVNetPolicies = 'Disabled'
                addressPrefixes = @('10.40.0.0/24')
                subnets = @(
                    [pscustomobject][ordered]@{
                        id =
                            "$vnetId/subnets/" +
                            $Contract.PrivateEndpointSubnetName
                        name = $Contract.PrivateEndpointSubnetName
                        provisioningState = 'Succeeded'
                        addressPrefix = '10.40.0.64/27'
                        privateEndpointNetworkPolicies = 'Disabled'
                        privateLinkServiceNetworkPolicies = 'Enabled'
                        networkSecurityGroupId = $null
                        delegations = @()
                    },
                    [pscustomobject][ordered]@{
                        id =
                            "$vnetId/subnets/" +
                            $Contract.VerifierSubnetName
                        name = $Contract.VerifierSubnetName
                        provisioningState = 'Succeeded'
                        addressPrefix = '10.40.0.96/27'
                        privateEndpointNetworkPolicies = 'Enabled'
                        privateLinkServiceNetworkPolicies = 'Enabled'
                        networkSecurityGroupId = $null
                        delegations = @()
                    }
                )
            }
            privateEndpoints = $privateEndpoints
            dnsLinks = $dnsLinks
            zoneGroups = $zoneGroups
            storage = @(
                foreach ($name in @(
                    $Contract.HostStorageAccountName,
                    $Contract.TargetStorageAccountName
                )) {
                    [pscustomobject][ordered]@{
                        id =
                            "$rg/providers/Microsoft.Storage/" +
                            "storageAccounts/$name"
                        name = $name
                        kind = 'StorageV2'
                        skuName = 'Standard_LRS'
                        provisioningState = 'Succeeded'
                        allowSharedKeyAccess = $false
                        allowBlobPublicAccess = $false
                        defaultToOAuthAuthentication = $true
                        publicNetworkAccess = 'Disabled'
                        minimumTlsVersion = 'TLS1_2'
                    }
                }
            )
            fileService = [pscustomobject][ordered]@{
                id = $targetFileServiceId
                name = 'default'
            }
            share = [pscustomobject][ordered]@{
                id =
                    "$targetFileServiceId/shares/" +
                    $Contract.TargetShareName
                name = $Contract.TargetShareName
                accessTier = 'TransactionOptimized'
                enabledProtocols = $null
                shareQuota = [int64]100
            }
            applicationInsights = [pscustomobject][ordered]@{
                id =
                    "$rg/providers/Microsoft.Insights/components/" +
                    $Contract.ApplicationInsightsName
                provisioningState = 'Succeeded'
                applicationType = 'web'
                disableLocalAuth = $true
                ingestionMode = 'LogAnalytics'
                flowType = $null
                requestSource = $null
            }
            hostingPlan = [pscustomobject][ordered]@{
                id =
                    "$rg/providers/Microsoft.Web/serverfarms/" +
                    $Contract.HostingPlanName
                provisioningState = 'Succeeded'
                skuName = 'P0v4'
                skuTier = 'PremiumV4'
                capacity = [int64]1
                reserved = $false
            }
            roleAssignments = @()
        }
        return [pscustomobject][ordered]@{
            schemaVersion = [int64]$Contract.InventorySchemaVersion
            workflow = 'west-deployment-inventory'
            observedAtUtc = $ObservedAtUtc.ToString(
                'yyyy-MM-ddTHH:mm:ss.fffZ')
            stateSha256 = Get-WestTextSha256 (
                ConvertTo-WestCanonicalJson $state)
            state = $state
        }
    }

    function ConvertFrom-TestTupleJson {
        param([Parameter(Mandatory)][string]$Json)
        if ($Json -ceq 'null') {
            return $null
        }
        return $Json | ConvertFrom-Json -Depth 100 -NoEnumerate
    }

    function New-PartialWhatIf {
        param(
            [Parameter(Mandatory)][object]$Contract,
            [Parameter(Mandatory)][object]$Inventory
        )

        $changes = @(
            foreach ($group in @(
                Get-WestPartialExpectedTuples $Inventory $Contract |
                    Group-Object resourceId
            )) {
                $root = @($group.Group | Where-Object path -ceq '')[0]
                $deltas = @(
                    $group.Group |
                        Where-Object path -cne '' |
                        ForEach-Object {
                            [pscustomobject][ordered]@{
                                path = $_.path
                                propertyChangeType = $_.propertyChangeType
                                before =
                                    ConvertFrom-TestTupleJson $_.beforeJson
                                after =
                                    ConvertFrom-TestTupleJson $_.afterJson
                                children = $null
                            }
                        }
                )
                [pscustomobject][ordered]@{
                    after = ConvertFrom-TestTupleJson $root.afterJson
                    before = ConvertFrom-TestTupleJson $root.beforeJson
                    changeType = $root.changeType
                    delta = if ($deltas.Count -eq 0) { $null } else {
                        $deltas
                    }
                    deploymentId = $null
                    extension = $null
                    identifiers = $null
                    resourceId = $group.Name
                    symbolicName = $null
                    unsupportedReason = $null
                }
            }
        )
        return [pscustomobject][ordered]@{
            status = 'Succeeded'
            changes = $changes
        }
    }

    function New-WhatIfEvidence {
        param(
            [Parameter(Mandatory)][object]$Contract,
            [Parameter(Mandatory)][hashtable]$Digests,
            [Parameter(Mandatory)][object]$Inventory,
            [Parameter(Mandatory)][object]$WhatIf,
            [DateTimeOffset]$CapturedAtUtc = [DateTimeOffset]::UtcNow
        )

        $result = Test-WestPartialResumeWhatIf `
            $WhatIf $Inventory (Get-WestPartialResumeContract)
        return [pscustomobject][ordered]@{
            schemaVersion = [int64]$Contract.WhatIfEvidenceSchemaVersion
            workflow = 'west-full-what-if'
            capturedAtUtc = $CapturedAtUtc.ToString(
                'yyyy-MM-ddTHH:mm:ss.fffZ')
            expiresAtUtc = $CapturedAtUtc.AddMinutes(
                $Contract.ValidationProofMaxAgeMinutes).ToString(
                    'yyyy-MM-ddTHH:mm:ss.fffZ')
            subscriptionId = $Contract.SubscriptionId
            resourceGroupName = $Contract.ResourceGroupName
            deploymentName = $Contract.DeploymentName
            scope = 'subscription'
            location = $Contract.Location
            mode = 'PartialResume'
            template = [pscustomobject]@{
                path = $Contract.TemplateRelativePath
                sha256 = $Digests.Template
            }
            parameters = [pscustomobject]@{
                path = $Contract.ParametersRelativePath
                sha256 = $Digests.Parameters
            }
            package = [pscustomobject]@{
                path = $Contract.PackageRelativePath
                sha256 = $Digests.Package
            }
            inventory = [pscustomobject]@{
                path = $Contract.InventoryRelativePath
                sha256 = $Digests.Inventory
                stateSha256 = $Inventory.stateSha256
                schemaVersion = [int64]$Contract.InventorySchemaVersion
            }
            resultFormat = 'FullResourcePayloads'
            counts = $result.Counts
            tupleSha256 = $result.TupleSha256
            tuples = $result.Tuples
            result = $WhatIf
        }
    }

function New-WebQuotaDiagnosis {
    param(
        [bool]$IsQuotaApplicable = $false,
        [object]$Limit = [int64]0,
        [string]$Name = '*',
        [string]$LocalizedValue = 'Total Regional VMs',
        [string]$Unit = 'Instances'
    )
    return [pscustomobject]@{
        id = 'quota-id'
        name = $Name
        properties = [pscustomobject]@{
            isQuotaApplicable = $IsQuotaApplicable
            limit = [pscustomobject]@{
                limitObjectType = 'LimitValue'
                limitType = 'Independent'
                value = $Limit
            }
            name = [pscustomobject]@{
                localizedValue = $LocalizedValue
                value = $Name
            }
            properties = [pscustomobject]@{}
            unit = $Unit
        }
        type = 'Microsoft.Quota/Quotas'
    }
}

function New-ComputeLimit {
    param(
        [object]$Limit = [int64]100,
        [string]$Name = 'cores',
        [string]$LocalizedValue = 'Total Regional vCPUs',
        [string]$Unit = 'Count'
    )
    return [pscustomobject]@{
        id = 'compute-limit-id'
        name = $Name
        properties = [pscustomobject]@{
            isQuotaApplicable = $true
            limit = [pscustomobject]@{
                limitObjectType = 'LimitValue'
                limitType = 'Independent'
                value = $Limit
            }
            name = [pscustomobject]@{
                localizedValue = $LocalizedValue
                value = $Name
            }
            properties = [pscustomobject]@{}
            unit = $Unit
        }
        type = 'Microsoft.Quota/Quotas'
    }
}

function New-ComputeUsage {
    param(
        [object]$Usage = [int64]0,
        [string]$Name = 'cores',
        [string]$LocalizedValue = 'Total Regional vCPUs',
        [string]$Unit = 'Count'
    )
    return [pscustomobject]@{
        id = 'compute-usage-id'
        name = $Name
        properties = [pscustomobject]@{
            isQuotaApplicable = $true
            name = [pscustomobject]@{
                localizedValue = $LocalizedValue
                value = $Name
            }
            properties = [pscustomobject]@{}
            unit = $Unit
            usages = [pscustomobject]@{
                usagesType = 'Individual'
                value = $Usage
            }
        }
        type = 'Microsoft.Quota/Usages'
    }
}

function New-ZipStream {
    param([Parameter(Mandatory)][hashtable]$Entries)
    $stream = [IO.MemoryStream]::new()
    $archive = [IO.Compression.ZipArchive]::new(
        $stream,
        [IO.Compression.ZipArchiveMode]::Create,
        $true)
    foreach ($name in $Entries.Keys) {
        $entry = $archive.CreateEntry($name)
        $writer = [IO.StreamWriter]::new($entry.Open())
        try {
            $writer.Write([string]$Entries[$name])
        }
        finally {
            $writer.Dispose()
        }
    }
    $archive.Dispose()
    $stream.Position = 0
    return $stream
}

$contract = Get-WestDeploymentContract
$digests = @{
    Template = 'A' * 64
    Parameters = 'B' * 64
    Package = 'C' * 64
    Inventory = 'D' * 64
    WhatIf = 'E' * 64
}
$status = [pscustomobject]@{ completedStep = 'UpdateStatus' }
$fixtureTime = [DateTimeOffset]::UtcNow
$inventory = New-PartialInventory $contract $fixtureTime.AddSeconds(-1)
$liveInventory = Copy-JsonObject $inventory
$partialWhatIf = New-PartialWhatIf $contract $inventory
$whatIfEvidence = New-WhatIfEvidence `
    $contract $digests $inventory $partialWhatIf $fixtureTime
$proof = New-Proof `
    $contract $digests $inventory $whatIfEvidence $fixtureTime
$scriptText = Get-Content -LiteralPath $scriptPath -Raw

$helperPath =
    Join-Path $RepositoryRoot 'scripts\Invoke-WestAzureValidation.ps1'
$helperText = Get-Content -LiteralPath $helperPath -Raw
$helperTokens = $null
$helperErrors = $null
$helperAst = [System.Management.Automation.Language.Parser]::ParseFile(
    $helperPath,
    [ref]$helperTokens,
    [ref]$helperErrors)

Test-Case 'Preflight parses cleanly' ($parseErrors.Count -eq 0)
Test-Case 'Preflight accepts no caller parameters' (
    $ast.ParamBlock.Parameters.Count -eq 0)
Test-Case 'Validation helper parses cleanly' ($helperErrors.Count -eq 0)
Test-Case 'Validation helper accepts no caller parameters' (
    $helperAst.ParamBlock.Parameters.Count -eq 0)
Test-Case 'Validation helper requires official RunValidation stage' (
    $helperText -match "completedStep -cne 'AddValidationSteps'")
Test-Case 'Validation helper runs Provider ARM validation' (
    $helperText -match 'az deployment sub validate' -and
    $helperText -match 'validation-level Provider')
Test-Case 'Validation helper runs structured what-if' (
    $helperText -match 'az deployment sub what-if' -and
    $helperText -match 'result-format FullResourcePayloads')
Test-Case 'Validation helper enforces exact dual-mode result' (
    $helperText -match 'Test-WestPristineWhatIf' -and
    $helperText -match 'Test-WestPartialResumeWhatIf')
Test-Case 'Validation helper routes existing target to PartialResumeOverlay' (
    $helperText -match 'az group exists' -and
    $helperText -match 'Invoke-WestPartialResumeValidation\.ps1')
Test-Case 'Validation helper uses fixed deployment name' (
    $helperText -match 'Get-WestPartialResumeContract' -and
    (Get-WestPartialResumeContract).DeploymentName -ceq
        'windows-files-p0v4-validation')
Test-Case 'Validation helper emits fresh schema version five proof' (
    $helperText -match 'schemaVersion = \[int64\]5' -and
    $helperText -match 'AddMinutes\(60\)' -and
    $helperText -match [regex]::Escape('.azure\preflight-result.json'))
Test-Case 'Production authorization infrastructure is absent' (
    "$scriptText`n$helperText" -notmatch
        '(?i)DeploymentAuthorization|workflowRunId|nonce|OIDC|protected GitHub|signing')
Test-Case 'Caller truth switches are absent' (
    $scriptText -notmatch
        '(?i)PriorP0v4CreateDeleteSucceeded|ArmValidationPassed|WhatIfReviewed|DeploymentAuthorized')
Test-Case 'Prior P0v4 evidence is advisory only' (
    $scriptText -match 'PriorP0v4EvidenceAdvisoryOnly')
Test-Case 'Accepted local-workspace risk is explicit' (
    $scriptText -match 'tamperable by a workspace writer')
Test-Case 'Canonical official evidence path is fixed' (
    $scriptText -match [regex]::Escape('.azure\validation-proof.json') -and
    $scriptText -match 'overlayContract\.ProofRelativePath')
Test-Case 'Canonical preflight recognizes explicit overlay mode' (
    $scriptText -match 'PartialResumeOverlay' -and
    $scriptText -match 'overlayContract\.PreAttemptRelativePath' -and
    $scriptText -match "'deployment', 'group', 'what-if'")
Test-Case 'Canonical artifact paths are fixed' (
    $scriptText -match [regex]::Escape(
        '.transient\azure-validate\main.subscription.json') -and
    $scriptText -match [regex]::Escape(
        '.transient\azure-validate\function-package.zip'))
Test-Case 'Canonical path traversal is rejected' (
    Test-Rejected {
        Get-CanonicalWorkspacePath `
            $RepositoryRoot `
            'tests\..\.azure\preflight-result.json'
    })
Test-Case 'Canonical path alternate casing is rejected' (
    Test-Rejected {
        Get-CanonicalWorkspacePath `
            $RepositoryRoot `
            '.AZURE\preflight-result.json'
    })

$reparseTestRoot = Join-Path `
    $RepositoryRoot `
    "tests\.artifacts\reparse-$([Guid]::NewGuid().ToString('N'))"
$reparseRejected = $false
try {
    New-Item -ItemType Directory -Path $reparseTestRoot -Force | Out-Null
    $linkPath = Join-Path $reparseTestRoot 'evidence-link'
    New-Item `
        -ItemType Junction `
        -Path $linkPath `
        -Target (Join-Path $RepositoryRoot '.azure') |
        Out-Null
    $relativeLink = [IO.Path]::GetRelativePath(
        $RepositoryRoot,
        (Join-Path $linkPath 'preflight-result.json'))
    $reparseRejected = Test-Rejected {
        Get-CanonicalWorkspacePath $RepositoryRoot $relativeLink
    }
}
finally {
    Remove-Item -LiteralPath $reparseTestRoot `
        -Recurse `
        -Force `
        -ErrorAction SilentlyContinue
    $artifactRoot = Join-Path $RepositoryRoot 'tests\.artifacts'
    if ((Test-Path -LiteralPath $artifactRoot) -and
        -not (Get-ChildItem -LiteralPath $artifactRoot -Force |
            Select-Object -First 1)) {
        Remove-Item -LiteralPath $artifactRoot -Force
    }
}
Test-Case 'Canonical symlink or reparse traversal is rejected' $reparseRejected

$topLevel = @(New-Usage ([int64]1) ([int64]10))
$wrapped = [pscustomobject]@{ value = $topLevel }
Test-Case 'Top-level usage array is supported' (
    @(Get-UsageItems $topLevel).Count -eq 1)
Test-Case 'Wrapped usage array is supported' (
    @(Get-UsageItems $wrapped).Count -eq 1)
Test-Case 'Unsupported usage object fails closed' (
    Test-Rejected { Get-UsageItems ([pscustomobject]@{ items = @() }) })
Test-Case 'Wrapped non-array usage fails closed' (
    Test-Rejected { Get-UsageItems ([pscustomobject]@{ value = 'invalid' }) })

foreach ($case in @(
    @{ Name = 'Positive known quota is classified'; Payload = $wrapped; Disposition = 'PositiveKnown' },
    @{ Name = 'Zero over zero is the supported advisory sentinel'; Payload = [pscustomobject]@{ value = @(New-Usage ([int64]0) ([int64]0)) }; Disposition = 'UnsupportedAdvisory' },
    @{ Name = 'Negative-one over zero is the supported advisory sentinel'; Payload = [pscustomobject]@{ value = @(New-Usage ([int64]-1) ([int64]0)) }; Disposition = 'UnsupportedAdvisory' },
    @{ Name = 'Other negative current is blocked'; Payload = [pscustomobject]@{ value = @(New-Usage ([int64]-2) ([int64]0)) }; Disposition = 'Blocked' },
    @{ Name = 'Negative current with positive limit is blocked'; Payload = [pscustomobject]@{ value = @(New-Usage ([int64]-1) ([int64]10)) }; Disposition = 'Blocked' },
    @{ Name = 'Negative limit is blocked'; Payload = [pscustomobject]@{ value = @(New-Usage ([int64]0) ([int64]-1)) }; Disposition = 'Blocked' },
    @{ Name = 'Usage at limit is blocked'; Payload = [pscustomobject]@{ value = @(New-Usage ([int64]10) ([int64]10)) }; Disposition = 'Blocked' },
    @{ Name = 'Usage above limit is blocked'; Payload = [pscustomobject]@{ value = @(New-Usage ([int64]11) ([int64]10)) }; Disposition = 'Blocked' },
    @{ Name = 'String quota values are blocked'; Payload = [pscustomobject]@{ value = @(New-Usage '1' '10') }; Disposition = 'Blocked' },
    @{ Name = 'Floating quota values are blocked'; Payload = [pscustomobject]@{ value = @(New-Usage ([double]1) ([double]10)) }; Disposition = 'Blocked' },
    @{ Name = 'Unknown unit is blocked'; Payload = [pscustomobject]@{ value = @(New-Usage ([int64]1) ([int64]10) -Unit 'Count') }; Disposition = 'Blocked' },
    @{ Name = 'Unknown name is blocked'; Payload = [pscustomobject]@{ value = @(New-Usage ([int64]1) ([int64]10) -LocalizedValue 'Regional Apps') }; Disposition = 'Blocked' },
    @{ Name = 'Missing entry is blocked'; Payload = [pscustomobject]@{ value = @() }; Disposition = 'Blocked' },
    @{ Name = 'Duplicate identical entries are blocked'; Payload = [pscustomobject]@{ value = @((New-Usage ([int64]1) ([int64]10)), (New-Usage ([int64]1) ([int64]10))) }; Disposition = 'Blocked' },
    @{ Name = 'Duplicate contradictory entries are blocked'; Payload = [pscustomobject]@{ value = @((New-Usage ([int64]1) ([int64]10)), (New-Usage ([int64]0) ([int64]0))) }; Disposition = 'Blocked' },
    @{ Name = 'Malformed usage payload is blocked'; Payload = [pscustomobject]@{ items = @() }; Disposition = 'Blocked' }
)) {
    $quotaCaseResult = Get-QuotaTelemetryResult $case.Payload
    Test-Case $case.Name (
        $quotaCaseResult.CandidateDisposition -ceq $case.Disposition -and
        $quotaCaseResult.Valid -eq ($case.Disposition -cne 'Blocked'))
}

$validUsage = New-Usage ([int64]1) ([int64]10)
$malformedNearUsage =
    New-Usage ([int64]1) ([int64]10) -Unit 'Count'
$mixedUsageResult = Get-QuotaTelemetryResult @(
    $validUsage,
    $malformedNearUsage
)
Test-Case 'Valid plus malformed near-match usage is rejected before schema validation' (
    $mixedUsageResult.CandidateDisposition -ceq 'Blocked' -and
    $mixedUsageResult.Errors.Count -eq 1 -and
    $mixedUsageResult.Errors[0] -ceq
        'Duplicate or near-duplicate Total Regional VMs identities are not allowed.')
$multipleMalformedUsageResult = Get-QuotaTelemetryResult @(
    (New-Usage ([int64]1) ([int64]10) -Unit 'Count'),
    (New-Usage 'bad' 'bad')
)
Test-Case 'Multiple malformed near-match usage entries are rejected deterministically' (
    $multipleMalformedUsageResult.Errors.Count -eq 1 -and
    $multipleMalformedUsageResult.Errors[0] -match
        '^Duplicate or near-duplicate')
$identityVariantUsage = New-Usage `
    ([int64]1) `
    ([int64]10) `
    -Value ' * ' `
    -LocalizedValue ' total   regional vms '
$identityVariantResult = Get-QuotaTelemetryResult @(
    $validUsage,
    $identityVariantUsage
)
Test-Case 'Case and whitespace identity variants are duplicate usage identities' (
    $identityVariantResult.Errors.Count -eq 1 -and
    $identityVariantResult.Errors[0] -match
        '^Duplicate or near-duplicate')
$conflictingSchemaUsage = [pscustomobject]@{
    name = 'Total Regional VMs'
    currentValue = [int64]1
    limit = [int64]10
    unit = 'Instances'
}
$conflictingSchemaResult = Get-QuotaTelemetryResult @(
    $validUsage,
    $conflictingSchemaUsage
)
Test-Case 'Conflicting identity schema cannot bypass duplicate detection' (
    $conflictingSchemaResult.Errors.Count -eq 1 -and
    $conflictingSchemaResult.Errors[0] -match
        '^Duplicate or near-duplicate')

$webDiagnosis = @(New-WebQuotaDiagnosis)
Test-Case 'Strict non-adjustable Microsoft.Web diagnosis passes' (
    (Get-NoAdjustableMicrosoftWebQuotaResult $webDiagnosis).Valid)
Test-Case 'Wrapped non-adjustable Microsoft.Web diagnosis passes' (
    (Get-NoAdjustableMicrosoftWebQuotaResult (
        [pscustomobject]@{ value = $webDiagnosis })).Valid)
Test-Case 'Absent Microsoft.Web diagnosis is blocked' (
    -not (Get-NoAdjustableMicrosoftWebQuotaResult @()).Valid)
Test-Case 'Duplicate Microsoft.Web diagnosis is blocked' (
    -not (Get-NoAdjustableMicrosoftWebQuotaResult @(
        (New-WebQuotaDiagnosis),
        (New-WebQuotaDiagnosis)
    )).Valid)
Test-Case 'Adjustable Microsoft.Web diagnosis is contradictory' (
    -not (Get-NoAdjustableMicrosoftWebQuotaResult @(
        (New-WebQuotaDiagnosis -IsQuotaApplicable $true)
    )).Valid)
Test-Case 'Nonzero Microsoft.Web diagnosis limit is blocked' (
    -not (Get-NoAdjustableMicrosoftWebQuotaResult @(
        (New-WebQuotaDiagnosis -Limit ([int64]1))
    )).Valid)
Test-Case 'Malformed Microsoft.Web diagnosis is blocked' (
    -not (Get-NoAdjustableMicrosoftWebQuotaResult (
        [pscustomobject]@{ items = @() })).Valid)
$extraAdjustableDiagnosis = @(
    (New-WebQuotaDiagnosis),
    (New-WebQuotaDiagnosis `
        -IsQuotaApplicable $true `
        -Name 'other' `
        -LocalizedValue 'Other quota')
)
Test-Case 'Any adjustable Microsoft.Web quota blocks advisory diagnosis' (
    -not (Get-NoAdjustableMicrosoftWebQuotaResult `
        $extraAdjustableDiagnosis).Valid)
$extraNonAdjustableDiagnosis = @(
    (New-WebQuotaDiagnosis),
    (New-WebQuotaDiagnosis `
        -Name 'other' `
        -LocalizedValue 'Other quota')
)
Test-Case 'Extra Microsoft.Web diagnosis entries are blocked' (
    -not (Get-NoAdjustableMicrosoftWebQuotaResult `
        $extraNonAdjustableDiagnosis).Valid)
$malformedNearDiagnosis = New-WebQuotaDiagnosis -Unit 'Count'
$mixedDiagnosisResult = Get-NoAdjustableMicrosoftWebQuotaResult @(
    (New-WebQuotaDiagnosis),
    $malformedNearDiagnosis
)
Test-Case 'Valid plus malformed Web quota diagnosis is rejected as duplicate identity' (
    $mixedDiagnosisResult.Errors[0] -match
        '^Duplicate or near-duplicate Microsoft\.Web quota identities')
$caseVariantDiagnosis = New-WebQuotaDiagnosis `
    -Name ' * ' `
    -LocalizedValue ' TOTAL   REGIONAL VMS '
$caseVariantDiagnosisResult = Get-NoAdjustableMicrosoftWebQuotaResult @(
    (New-WebQuotaDiagnosis),
    $caseVariantDiagnosis
)
Test-Case 'Web quota diagnosis identity variants are duplicates' (
    $caseVariantDiagnosisResult.Errors[0] -match
        '^Duplicate or near-duplicate Microsoft\.Web quota identities')

$computeLimit = @(New-ComputeLimit)
$computeUsage = @(New-ComputeUsage)
$computeResult = Get-ComputeCapacityResult $computeLimit $computeUsage
Test-Case 'Compute capacity of at least one passes' (
    $computeResult.Valid -and $computeResult.Available -eq 100)
Test-Case 'Compute capacity exactly one passes' (
    (Get-ComputeCapacityResult `
        @(New-ComputeLimit -Limit ([int64]1)) `
        @(New-ComputeUsage -Usage ([int64]0))).Valid)
Test-Case 'Exhausted Compute capacity is blocked' (
    -not (Get-ComputeCapacityResult `
        @(New-ComputeLimit -Limit ([int64]1)) `
        @(New-ComputeUsage -Usage ([int64]1))).Valid)
Test-Case 'Zero Compute capacity is blocked' (
    -not (Get-ComputeCapacityResult `
        @(New-ComputeLimit -Limit ([int64]0)) `
        @(New-ComputeUsage -Usage ([int64]0))).Valid)
Test-Case 'Negative Compute usage is blocked' (
    -not (Get-ComputeCapacityResult `
        $computeLimit `
        @(New-ComputeUsage -Usage ([int64]-1))).Valid)
Test-Case 'Missing Compute limit is blocked' (
    -not (Get-ComputeCapacityResult @() $computeUsage).Valid)
Test-Case 'Missing Compute usage is blocked' (
    -not (Get-ComputeCapacityResult $computeLimit @()).Valid)
Test-Case 'Duplicate Compute limit is blocked' (
    -not (Get-ComputeCapacityResult `
        @((New-ComputeLimit), (New-ComputeLimit)) `
        $computeUsage).Valid)
Test-Case 'Malformed Compute payload is blocked' (
    -not (Get-ComputeCapacityResult `
        ([pscustomobject]@{ items = @() }) `
        $computeUsage).Valid)
Test-Case 'Wrong Compute quota name is blocked' (
    -not (Get-ComputeCapacityResult `
        @(New-ComputeLimit -Name 'regionalCores') `
        $computeUsage).Valid)
$mixedComputeLimitResult = Get-ComputeCapacityResult `
    @(
        (New-ComputeLimit),
        (New-ComputeLimit -Unit 'Instances')
    ) `
    $computeUsage
Test-Case 'Valid plus malformed Compute limit identity is blocked' (
    -not $mixedComputeLimitResult.Valid -and
    $mixedComputeLimitResult.LimitEntryCount -eq 2)
$variantComputeUsageResult = Get-ComputeCapacityResult `
    $computeLimit `
    @(
        (New-ComputeUsage),
        (New-ComputeUsage `
            -Name ' CORES ' `
            -LocalizedValue ' total   regional vcpus ')
    )
Test-Case 'Compute case and whitespace identity variants are duplicates' (
    -not $variantComputeUsageResult.Valid -and
    $variantComputeUsageResult.UsageEntryCount -eq 2)

function Test-FixtureEvidence {
    param(
        [Parameter(Mandatory)][object]$CandidateProof,
        [Parameter(Mandatory)][object]$CandidateInventory,
        [Parameter(Mandatory)][object]$CandidateWhatIf,
        [Parameter(Mandatory)][object]$CandidateLiveInventory,
        [hashtable]$CandidateDigests = $digests,
        [DateTimeOffset]$NowUtc = $fixtureTime
    )
    return Test-ValidationEvidence `
        -Status $status `
        -Proof $CandidateProof `
        -Inventory $CandidateInventory `
        -WhatIfEvidence $CandidateWhatIf `
        -LiveInventory $CandidateLiveInventory `
        -ActualDigests $CandidateDigests `
        -Contract $contract `
        -NowUtc $NowUtc
}

function Sync-TestTupleBindings {
    param(
        [Parameter(Mandatory)][object]$CandidateProof,
        [Parameter(Mandatory)][object]$CandidateWhatIf
    )
    $tuples = @(
        ConvertTo-WestWhatIfTuples $CandidateWhatIf.result)
    $hash = Get-WestTextSha256 (
        ConvertTo-WestCanonicalJson $tuples)
    $counts = Get-WestWhatIfCounts $CandidateWhatIf.result
    $CandidateWhatIf.tuples = $tuples
    $CandidateWhatIf.tupleSha256 = $hash
    $CandidateWhatIf.counts = $counts
    $CandidateProof.whatIf.tupleSha256 = $hash
    $CandidateProof.whatIf.create = [int64]$counts.Create
    $CandidateProof.whatIf.modify = [int64]$counts.Modify
    $CandidateProof.whatIf.delete = [int64]$counts.Delete
    $CandidateProof.whatIf.ignore = [int64]$counts.Ignore
    $CandidateProof.whatIf.noChange = [int64]$counts.NoChange
}

$exactEvidenceResult = Test-FixtureEvidence `
    $proof $inventory $whatIfEvidence $liveInventory
Test-Case 'Exact partial-resume validation evidence passes' (
    $exactEvidenceResult.Valid)
$roundTripProof = Copy-JsonObject $proof
$roundTripInventory = Copy-JsonObject $inventory
$roundTripWhatIf = Copy-JsonObject $whatIfEvidence
Test-Case 'JSON-deserialized exact partial-resume evidence passes' (
    (Test-FixtureEvidence `
        $roundTripProof `
        $roundTripInventory `
        $roundTripWhatIf `
        (Copy-JsonObject $liveInventory)).Valid)

$staleProof = Copy-JsonObject $proof
$staleProof.validatedAtUtc =
    $fixtureTime.AddMinutes(
        -$contract.ValidationProofMaxAgeMinutes - 1).ToString(
            'yyyy-MM-ddTHH:mm:ss.fffZ')
$staleProof.expiresAtUtc =
    $fixtureTime.AddMinutes(-1).ToString(
        'yyyy-MM-ddTHH:mm:ss.fffZ')
Test-Case 'Stale validation proof fails' (
    -not (Test-FixtureEvidence `
        $staleProof $inventory $whatIfEvidence $liveInventory).Valid)

$hashMismatch = $digests.Clone()
$hashMismatch.Template = 'F' * 64
Test-Case 'Canonical artifact hash mismatch fails' (
    -not (Test-FixtureEvidence `
        $proof `
        $inventory `
        $whatIfEvidence `
        $liveInventory `
        $hashMismatch).Valid)

foreach ($binding in @(
    @{
        Name = 'Wrong subscription fails'
        Property = 'subscriptionId'
        Value = [Guid]::NewGuid().ToString()
    },
    @{
        Name = 'Wrong deployment name fails'
        Property = 'deploymentName'
        Value = 'forged'
    },
    @{
        Name = 'Wrong resource group fails'
        Property = 'resourceGroupName'
        Value = 'rg-forged'
    }
)) {
    $wrong = Copy-JsonObject $proof
    $wrong.($binding.Property) = $binding.Value
    Test-Case $binding.Name (
        -not (Test-FixtureEvidence `
            $wrong $inventory $whatIfEvidence $liveInventory).Valid)
}

$modeConfusion = Copy-JsonObject $proof
$modeConfusion.mode = 'Pristine'
$modeConfusion.review.required = $false
$modeConfusion.review.status = 'NotRequired'
Test-Case 'Pristine and partial-resume mode confusion fails' (
    -not (Test-FixtureEvidence `
        $modeConfusion `
        $inventory `
        $whatIfEvidence `
        $liveInventory).Valid)

$countProof = Copy-JsonObject $proof
$countEvidence = Copy-JsonObject $whatIfEvidence
$countProof.whatIf.modify = [int64]11
$countEvidence.counts.Modify = [int64]11
Test-Case 'Changed partial-resume counts fail' (
    -not (Test-FixtureEvidence `
        $countProof $inventory $countEvidence $liveInventory).Valid)

$tupleCases = @(
    @{
        Name = 'Altered resource ID fails'
        Mutate = {
            param($candidate)
            $candidate.result.changes[0].resourceId += '-forged'
        }
    },
    @{
        Name = 'Altered property path fails'
        Mutate = {
            param($candidate)
            $change = @($candidate.result.changes | Where-Object {
                $_.changeType -ceq 'Modify' -and
                $null -ne $_.delta
            })[0]
            $change.delta[0].path += '.forged'
        }
    },
    @{
        Name = 'Altered before value fails'
        Mutate = {
            param($candidate)
            $change = @($candidate.result.changes | Where-Object {
                $_.resourceId -like '*privateEndpoints/pe-*' -and
                $_.resourceId -notlike '*privateDnsZoneGroups*'
            })[0]
            $change.delta[0].before = $true
        }
    },
    @{
        Name = 'Altered after value fails'
        Mutate = {
            param($candidate)
            $change = @($candidate.result.changes | Where-Object {
                $_.resourceId -like '*Microsoft.Insights/components/*'
            })[0]
            $change.delta[0].after = 'forged'
        }
    },
    @{
        Name = 'Altered property change type fails'
        Mutate = {
            param($candidate)
            $change = @($candidate.result.changes | Where-Object {
                $_.changeType -ceq 'Modify' -and
                $null -ne $_.delta
            })[0]
            $change.delta[0].propertyChangeType = 'Modify'
        }
    },
    @{
        Name = 'Altered resource change type fails'
        Mutate = {
            param($candidate)
            $modify = @($candidate.result.changes | Where-Object {
                $_.changeType -ceq 'Modify'
            })[0]
            $noChange = @($candidate.result.changes | Where-Object {
                $_.changeType -ceq 'NoChange'
            })[0]
            $modify.changeType = 'NoChange'
            $noChange.changeType = 'Modify'
        }
    },
    @{
        Name = 'Extra tuple fails'
        Mutate = {
            param($candidate)
            $change = @($candidate.result.changes | Where-Object {
                $_.resourceId -like '*Microsoft.Insights/components/*'
            })[0]
            $change.delta = @($change.delta) + [pscustomobject]@{
                path = 'properties.Forged'
                propertyChangeType = 'Create'
                before = $null
                after = $true
                children = $null
            }
        }
    },
    @{
        Name = 'Missing tuple fails'
        Mutate = {
            param($candidate)
            $change = @($candidate.result.changes | Where-Object {
                $_.resourceId -like '*Microsoft.Insights/components/*'
            })[0]
            $change.delta = @($change.delta | Select-Object -Skip 1)
        }
    }
)
foreach ($case in $tupleCases) {
    $candidateProof = Copy-JsonObject $proof
    $candidateWhatIf = Copy-JsonObject $whatIfEvidence
    & $case.Mutate $candidateWhatIf
    Sync-TestTupleBindings $candidateProof $candidateWhatIf
    Test-Case $case.Name (
        -not (Test-FixtureEvidence `
            $candidateProof `
            $inventory `
            $candidateWhatIf `
            $liveInventory).Valid)
}

$deleteProof = Copy-JsonObject $proof
$deleteWhatIf = Copy-JsonObject $whatIfEvidence
$deleteChange = @($deleteWhatIf.result.changes | Where-Object {
    $_.changeType -ceq 'NoChange'
})[0]
$deleteChange.changeType = 'Delete'
Sync-TestTupleBindings $deleteProof $deleteWhatIf
Test-Case 'Any delete fails' (
    -not (Test-FixtureEvidence `
        $deleteProof $inventory $deleteWhatIf $liveInventory).Valid)

foreach ($securityCase in @(
    @{
        Name = 'Public storage access drift fails'
        Property = 'publicNetworkAccess'
        Value = 'Enabled'
    },
    @{
        Name = 'Shared-key storage drift fails'
        Property = 'allowSharedKeyAccess'
        Value = $true
    }
)) {
    $candidateInventory = Copy-JsonObject $inventory
    $candidateInventory.state.storage[0].
        ($securityCase.Property) = $securityCase.Value
    $candidateInventory.stateSha256 = Get-WestTextSha256 (
        ConvertTo-WestCanonicalJson $candidateInventory.state)
    $candidateProof = Copy-JsonObject $proof
    $candidateProof.inventory.stateSha256 =
        $candidateInventory.stateSha256
    $candidateWhatIf = Copy-JsonObject $whatIfEvidence
    $candidateWhatIf.inventory.stateSha256 =
        $candidateInventory.stateSha256
    Test-Case $securityCase.Name (
        -not (Test-FixtureEvidence `
            $candidateProof `
            $candidateInventory `
            $candidateWhatIf `
            (Copy-JsonObject $candidateInventory)).Valid)
}

$roleChanges = @(
    @{
        Name = 'RBAC scope drift fails'
        Mutate = {
            param($change)
            $change.resourceId = $change.resourceId.Replace(
                '/fileServices/default/fileshares/poc-data/',
                '/')
            $change.after.id = $change.resourceId
        }
    },
    @{
        Name = 'RBAC role drift fails'
        Mutate = {
            param($change)
            $change.after.properties.roleDefinitionId =
                $change.after.properties.roleDefinitionId.Replace(
                    '69566ab7-960f-475b-8e7c-b3118f30c6bd',
                    '11111111-1111-1111-1111-111111111111')
        }
    },
    @{
        Name = 'RBAC principal drift fails'
        Mutate = {
            param($change)
            $change.after.properties.principalId =
                '00000000-0000-0000-0000-000000000000'
        }
    }
)
foreach ($case in $roleChanges) {
    $candidateProof = Copy-JsonObject $proof
    $candidateWhatIf = Copy-JsonObject $whatIfEvidence
    $roleChange = @($candidateWhatIf.result.changes | Where-Object {
        $_.resourceId -like '*fileshares/poc-data/providers/*'
    })[0]
    & $case.Mutate $roleChange
    Sync-TestTupleBindings $candidateProof $candidateWhatIf
    Test-Case $case.Name (
        -not (Test-FixtureEvidence `
            $candidateProof `
            $inventory `
            $candidateWhatIf `
            $liveInventory).Valid)
}

$lockInventory = Copy-JsonObject $inventory
$lockInventory.state.lock.level = 'ReadOnly'
$lockInventory.stateSha256 = Get-WestTextSha256 (
    ConvertTo-WestCanonicalJson $lockInventory.state)
$lockProof = Copy-JsonObject $proof
$lockProof.inventory.stateSha256 = $lockInventory.stateSha256
$lockWhatIf = Copy-JsonObject $whatIfEvidence
$lockWhatIf.inventory.stateSha256 = $lockInventory.stateSha256
Test-Case 'Lock drift fails' (
    -not (Test-FixtureEvidence `
        $lockProof `
        $lockInventory `
        $lockWhatIf `
        (Copy-JsonObject $lockInventory)).Valid)

$inventoryDrift = Copy-JsonObject $inventory
$inventoryDrift.state.topLevelResources += [pscustomobject]@{
    id = "$($contract.ResourceGroupName)/forged"
    name = 'forged'
    type = 'forged'
}
$inventoryDrift.stateSha256 = Get-WestTextSha256 (
    ConvertTo-WestCanonicalJson $inventoryDrift.state)
$inventoryProof = Copy-JsonObject $proof
$inventoryProof.inventory.stateSha256 = $inventoryDrift.stateSha256
$inventoryWhatIf = Copy-JsonObject $whatIfEvidence
$inventoryWhatIf.inventory.stateSha256 = $inventoryDrift.stateSha256
Test-Case 'Inventory drift fails' (
    -not (Test-FixtureEvidence `
        $inventoryProof `
        $inventoryDrift `
        $inventoryWhatIf `
        (Copy-JsonObject $inventoryDrift)).Valid)

Test-Case 'Duplicate JSON properties fail' (
    Test-Rejected {
        ConvertFrom-StrictJson '{"completedStep":"UpdateStatus","completedStep":"None"}'
    })

$timestampFormat = 'yyyy-MM-ddTHH:mm:ss.fffZ'
$attemptCompletedValue = [DateTimeOffset]::ParseExact(
    [DateTimeOffset]::UtcNow.ToString($timestampFormat),
    $timestampFormat,
    [Globalization.CultureInfo]::InvariantCulture)
$attemptStartedValue = $attemptCompletedValue.AddMinutes(-1)
$attemptProofExpiryValue = $attemptCompletedValue.AddMinutes(30)
$attemptExpiryValue = $attemptCompletedValue.AddMinutes(
    $contract.PreflightResultMaxAgeMinutes)
$attemptQueries = [pscustomobject][ordered]@{
    p0v4SkuLocations =
        $attemptStartedValue.AddSeconds(10).ToString($timestampFormat)
    microsoftWebUsage =
        $attemptStartedValue.AddSeconds(20).ToString($timestampFormat)
    microsoftWebQuotaDiagnosis =
        $attemptStartedValue.AddSeconds(30).ToString($timestampFormat)
    computeQuotaLimit =
        $attemptStartedValue.AddSeconds(40).ToString($timestampFormat)
    computeQuotaUsage =
        $attemptStartedValue.AddSeconds(50).ToString($timestampFormat)
}
$attemptTimeline = Test-PreflightObservationTimeline `
    -StartedAtUtc $attemptStartedValue.ToString($timestampFormat) `
    -QueryObservedAtUtc $attemptQueries `
    -CompletedAtUtc $attemptCompletedValue.ToString($timestampFormat) `
    -ExpiresAtUtc $attemptExpiryValue.ToString($timestampFormat) `
    -ProofExpiresAtUtc $attemptProofExpiryValue.ToString($timestampFormat) `
    -QuotaCandidateDisposition 'UnsupportedAdvisory' `
    -Contract $contract `
    -NowUtc $attemptCompletedValue
$attemptDigests = @{
    Proof = 'F' * 64
    Inventory = $digests.Inventory
    InventoryState = $inventory.stateSha256
    WhatIf = $digests.WhatIf
    WhatIfTuple = $whatIfEvidence.tupleSha256
}
$validAttempt = New-PreflightAttemptEvidence `
    -Timeline $attemptTimeline `
    -Mode 'PartialResume' `
    -ProofSha256 $attemptDigests.Proof `
    -InventorySha256 $attemptDigests.Inventory `
    -InventoryStateSha256 $attemptDigests.InventoryState `
    -WhatIfSha256 $attemptDigests.WhatIf `
    -WhatIfTupleSha256 $attemptDigests.WhatIfTuple `
    -IndependentReviewRequired $true `
    -QuotaCandidateDisposition 'UnsupportedAdvisory' `
    -QuotaDisposition 'UnsupportedAdvisory' `
    -ReadyForArmValidation $true `
    -ReadyForDeployment $false `
    -ExitCode 1 `
    -Contract $contract
function Test-AttemptFixture {
    param(
        [Parameter(Mandatory)][object]$Attempt,
        [DateTimeOffset]$NowUtc = $attemptCompletedValue
    )
    return Test-PreflightAttemptEvidence `
        -Attempt $Attempt `
        -ProofExpiresAtUtc $attemptProofExpiryValue.ToString(
            $timestampFormat) `
        -ExpectedDigests $attemptDigests `
        -Contract $contract `
        -NowUtc $NowUtc
}
Test-Case 'Canonical per-query preflight attempt evidence passes' (
    $attemptTimeline.Valid -and
    (Test-AttemptFixture $validAttempt).Valid)

$overlayAttempt = New-PreflightAttemptEvidence `
    -Timeline $attemptTimeline `
    -Mode 'PartialResumeOverlay' `
    -ProofSha256 $attemptDigests.Proof `
    -InventorySha256 $attemptDigests.Inventory `
    -InventoryStateSha256 $attemptDigests.InventoryState `
    -WhatIfSha256 $attemptDigests.WhatIf `
    -WhatIfTupleSha256 $attemptDigests.WhatIfTuple `
    -IndependentReviewRequired $false `
    -QuotaCandidateDisposition 'UnsupportedAdvisory' `
    -QuotaDisposition 'UnsupportedAdvisory' `
    -ReadyForArmValidation $true `
    -ReadyForDeployment $true `
    -ExitCode 0 `
    -Contract $contract
Test-Case 'PartialResumeOverlay attempt evidence is deployment-ready' (
    (Test-AttemptFixture $overlayAttempt).Valid)
$overlayReviewConfusion = Copy-JsonObject $overlayAttempt
$overlayReviewConfusion.independentReviewRequired = $true
Test-Case 'Overlay attempt review-state confusion fails' (
    -not (Test-AttemptFixture $overlayReviewConfusion).Valid)

$missingQueryAttempt = Copy-JsonObject $validAttempt
$missingQueryAttempt.queryObservedAtUtc.computeQuotaUsage = $null
Test-Case 'Missing required supporting query timestamp fails' (
    -not (Test-AttemptFixture $missingQueryAttempt).Valid)
$missingSkuTimestamp = Copy-JsonObject $validAttempt
$missingSkuTimestamp.queryObservedAtUtc.p0v4SkuLocations = $null
Test-Case 'Missing SKU observation timestamp fails' (
    -not (Test-AttemptFixture $missingSkuTimestamp).Valid)
$missingCompletionTimestamp = Copy-JsonObject $validAttempt
$missingCompletionTimestamp.completedAtUtc = $null
Test-Case 'Missing preflight completion timestamp fails' (
    -not (Test-AttemptFixture $missingCompletionTimestamp).Valid)
$staleAttemptNow = $attemptExpiryValue.AddSeconds(1)
Test-Case 'Stale preflight attempt evidence fails' (
    -not (Test-AttemptFixture $validAttempt $staleAttemptNow).Valid)
Test-Case 'Future preflight completion timestamp fails' (
    -not (Test-AttemptFixture `
        $validAttempt `
        $attemptCompletedValue.AddMinutes(
            -$contract.ValidationProofClockSkewMinutes - 1)).Valid)
$inconsistentQueryAttempt = Copy-JsonObject $validAttempt
$inconsistentQueryAttempt.queryObservedAtUtc.microsoftWebUsage =
    $attemptCompletedValue.AddSeconds(1).ToString($timestampFormat)
Test-Case 'Query timestamp after preflight completion fails' (
    -not (Test-AttemptFixture $inconsistentQueryAttempt).Valid)
$wrongAttemptExpiry = Copy-JsonObject $validAttempt
$wrongAttemptExpiry.expiresAtUtc =
    $attemptCompletedValue.AddMinutes(5).ToString($timestampFormat)
Test-Case 'Inconsistent preflight attempt expiry fails' (
    -not (Test-AttemptFixture $wrongAttemptExpiry).Valid)
$wrongAttemptResult = Copy-JsonObject $validAttempt
$wrongAttemptResult.exitCode = [int64]0
Test-Case 'Disposition and attempt exit result must agree' (
    -not (Test-AttemptFixture $wrongAttemptResult).Valid)
$wrongAttemptDisposition = Copy-JsonObject $validAttempt
$wrongAttemptDisposition.quotaDisposition = 'PositiveKnown'
Test-Case 'Final disposition must match the admitted quota candidate' (
    -not (Test-AttemptFixture $wrongAttemptDisposition).Valid)
$wrongAttemptDigest = Copy-JsonObject $validAttempt
$wrongAttemptDigest.inventoryStateSha256 = '0' * 64
Test-Case 'One-attempt proof and inventory digest mismatch fails' (
    -not (Test-AttemptFixture $wrongAttemptDigest).Valid)
$positiveQueries = Copy-JsonObject $attemptQueries
$positiveQueries.microsoftWebQuotaDiagnosis = $null
$positiveQueries.computeQuotaLimit = $null
$positiveQueries.computeQuotaUsage = $null
$positiveTimeline = Test-PreflightObservationTimeline `
    -StartedAtUtc $attemptStartedValue.ToString($timestampFormat) `
    -QueryObservedAtUtc $positiveQueries `
    -CompletedAtUtc $attemptCompletedValue.ToString($timestampFormat) `
    -ExpiresAtUtc $attemptExpiryValue.ToString($timestampFormat) `
    -ProofExpiresAtUtc $attemptProofExpiryValue.ToString($timestampFormat) `
    -QuotaCandidateDisposition 'PositiveKnown' `
    -Contract $contract `
    -NowUtc $attemptCompletedValue
Test-Case 'PositiveKnown permits absent advisory-only query timestamps' (
    $positiveTimeline.Valid)

$generatedDirectory = $null
if (-not $CompiledSubscriptionTemplatePath) {
    $generatedDirectory = Join-Path `
        $RepositoryRoot `
        "tests\.artifacts\preflight-$([Guid]::NewGuid().ToString('N'))"
    New-Item -ItemType Directory -Path $generatedDirectory -Force | Out-Null
    $CompiledSubscriptionTemplatePath =
        Join-Path $generatedDirectory 'main.subscription.json'
    & az bicep build `
        --file (Join-Path $RepositoryRoot 'infra\main.subscription.bicep') `
        --outfile $CompiledSubscriptionTemplatePath
    if ($LASTEXITCODE -ne 0) {
        throw 'Subscription Bicep compilation failed for tests.'
    }
}

try {
    $compiled = Get-Content `
        -LiteralPath $CompiledSubscriptionTemplatePath `
        -Raw |
        ConvertFrom-Json -Depth 100
    $parameters = Get-Content `
        -LiteralPath (
            Join-Path $RepositoryRoot '.azure\validation.parameters.json') `
        -Raw |
        ConvertFrom-Json -Depth 100

    Test-Case 'Current compiled template is canonical' (
        (Test-CanonicalTemplateContract `
            $compiled $parameters $contract).Valid)

    $wrongScope = Copy-JsonObject $compiled
    $wrongScope.'$schema' =
        'https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#'
    Test-Case 'Wrong compiled scope fails' (
        -not (Test-CanonicalTemplateContract `
            $wrongScope $parameters $contract).Valid)

    foreach ($binding in @(
        @{ Name = 'Compiled wrong SKU fails'; Property = 'name'; Value = 'B1' },
        @{ Name = 'Compiled wrong tier fails'; Property = 'tier'; Value = 'Basic' },
        @{ Name = 'Compiled wrong capacity fails'; Property = 'capacity'; Value = [int64]2 }
    )) {
        $wrong = Copy-JsonObject $compiled
        $application = @(
            Get-ArmResources $wrong.resources |
                Where-Object name -eq 'west-us-2-function-redesign'
        )[0]
        $plan = @(
            Get-ArmResources $application.properties.template.resources |
                Where-Object type -eq 'Microsoft.Web/serverfarms'
        )[0]
        $plan.sku.($binding.Property) = $binding.Value
        Test-Case $binding.Name (
            -not (Test-CanonicalTemplateContract `
                $wrong $parameters $contract).Valid)
    }

    $wrongName = Copy-JsonObject $compiled
    $application = @(
        Get-ArmResources $wrongName.resources |
            Where-Object name -eq 'west-us-2-function-redesign'
    )[0]
    $application.properties.template.parameters.functionAppName.defaultValue =
        'func-forged'
    Test-Case 'Compiled wrong name fails' (
        -not (Test-CanonicalTemplateContract `
            $wrongName $parameters $contract).Valid)

    $parallelSubnets = Copy-JsonObject $compiled
    $parallelApplication = @(
        Get-ArmResources $parallelSubnets.resources |
            Where-Object name -eq 'west-us-2-function-redesign'
    )[0]
    $parallelApplication.properties.template.resources.verifierSubnet.dependsOn =
        @($parallelApplication.properties.template.resources.verifierSubnet.dependsOn |
            Where-Object { $_ -ne 'integrationSubnet' })
    Test-Case 'Compiled parallel sibling subnet regression fails' (
        -not (Test-CanonicalTemplateContract `
            $parallelSubnets $parameters $contract).Valid)

    $wrongSubnetOrder = Copy-JsonObject $compiled
    $wrongSubnetApplication = @(
        Get-ArmResources $wrongSubnetOrder.resources |
            Where-Object name -eq 'west-us-2-function-redesign'
    )[0]
    $wrongSubnetApplication.properties.template.resources.privateEndpointSubnet.dependsOn =
        @($wrongSubnetApplication.properties.template.resources.privateEndpointSubnet.dependsOn |
            Where-Object { $_ -ne 'verifierSubnet' })
    Test-Case 'Compiled broken subnet serialization order fails' (
        -not (Test-CanonicalTemplateContract `
            $wrongSubnetOrder $parameters $contract).Valid)

    $missingEndpointWait = Copy-JsonObject $compiled
    $missingEndpointApplication = @(
        Get-ArmResources $missingEndpointWait.resources |
            Where-Object name -eq 'west-us-2-function-redesign'
    )[0]
    $missingEndpointApplication.properties.template.resources.functionApp.dependsOn =
        @($missingEndpointApplication.properties.template.resources.functionApp.dependsOn |
            Where-Object { $_ -ne 'hostBlobPrivateEndpoint' })
    Test-Case 'Compiled Function missing private endpoint wait fails' (
        -not (Test-CanonicalTemplateContract `
            $missingEndpointWait $parameters $contract).Valid)

    $wrongParameters = Copy-JsonObject $parameters
    $wrongParameters.parameters.resourceGroupName.value = 'rg-forged'
    Test-Case 'Parameter drift fails' (
        -not (Test-CanonicalTemplateContract `
            $compiled $wrongParameters $contract).Valid)
}
finally {
    if ($generatedDirectory -and
        (Test-Path -LiteralPath $generatedDirectory)) {
        Remove-Item -LiteralPath $generatedDirectory -Recurse -Force
        $artifactRoot = Split-Path $generatedDirectory -Parent
        if ((Test-Path -LiteralPath $artifactRoot) -and
            -not (Get-ChildItem -LiteralPath $artifactRoot -Force)) {
            Remove-Item -LiteralPath $artifactRoot -Force
        }
    }
}

$validPackage = New-ZipStream @{
    'host.json' = '{}'
    'AzureFunctionWithSmb.dll' = 'assembly'
}
try {
    Test-Case 'Canonical package passes' (
        (Test-PackageArchive $validPackage).Valid)
}
finally {
    $validPackage.Dispose()
}

$traversalPackage = New-ZipStream @{
    '..\forged.txt' = 'forged'
    'host.json' = '{}'
    'AzureFunctionWithSmb.dll' = 'assembly'
}
try {
    Test-Case 'Package traversal fails' (
        -not (Test-PackageArchive $traversalPackage).Valid)
}
finally {
    $traversalPackage.Dispose()
}

$secretPackage = New-ZipStream @{
    'host.json' = '{}'
    'AzureFunctionWithSmb.dll' = 'assembly'
    'local.settings.json' = '{}'
}
try {
    Test-Case 'Secret-bearing package fails' (
        -not (Test-PackageArchive $secretPackage).Valid)
}
finally {
    $secretPackage.Dispose()
}

$nestedPackage = New-ZipStream @{
    'nested\host.json' = '{}'
    'nested\AzureFunctionWithSmb.dll' = 'assembly'
}
try {
    Test-Case 'Missing root package files fail' (
        -not (Test-PackageArchive $nestedPackage).Valid)
}
finally {
    $nestedPackage.Dispose()
}

function New-PositiveReadinessArguments {
    return @{
        ValidationMode = 'Pristine'
        IndependentReviewRequired = $false
        CanonicalArtifactsVerified = $true
        AccountContextVerified = $true
        ProvidersVerified = $true
        SkuLocationVerified = $true
        QuotaCandidateDisposition = 'PositiveKnown'
        NoAdjustableMicrosoftWebQuotaVerified = $false
        ComputeCapacityVerified = $false
        OfficialValidationEvidenceVerified = $true
        ObservationTimelineVerified = $true
    }
}

$positiveArguments = New-PositiveReadinessArguments
$positive = Get-PredeploymentReadiness @positiveArguments
Test-Case 'PositiveKnown technical gates are deployment-ready' (
    $positive.QuotaDisposition -ceq 'PositiveKnown' -and
    $positive.ReadyForArmValidation -and
    $positive.ReadyForDeployment)
Test-Case 'PositiveKnown does not require advisory-only support' (
    -not $positiveArguments.NoAdjustableMicrosoftWebQuotaVerified -and
    -not $positiveArguments.ComputeCapacityVerified -and
    $positive.ReadyForDeployment)

$partialArguments = New-PositiveReadinessArguments
$partialArguments.ValidationMode = 'PartialResume'
$partialArguments.IndependentReviewRequired = $true
$partialReadiness = Get-PredeploymentReadiness @partialArguments
Test-Case 'Partial resume remains blocked pending independent review' (
    $partialReadiness.ReadyForArmValidation -and
    -not $partialReadiness.ReadyForDeployment -and
    $partialReadiness.IndependentReviewRequired)

$overlayArguments = New-PositiveReadinessArguments
$overlayArguments.ValidationMode = 'PartialResumeOverlay'
$overlayReadiness = Get-PredeploymentReadiness @overlayArguments
Test-Case 'Governance-safe PartialResumeOverlay is technically ready' (
    $overlayReadiness.ReadyForArmValidation -and
    $overlayReadiness.ReadyForDeployment -and
    -not $overlayReadiness.IndependentReviewRequired)
$overlayReview = $overlayArguments.Clone()
$overlayReview.IndependentReviewRequired = $true
Test-Case 'Overlay review-state confusion fails deployment readiness' (
    -not (Get-PredeploymentReadiness @overlayReview).
        ReadyForDeployment)

$advisoryArguments = New-PositiveReadinessArguments
$advisoryArguments.QuotaCandidateDisposition = 'UnsupportedAdvisory'
$advisoryArguments.NoAdjustableMicrosoftWebQuotaVerified = $true
$advisoryArguments.ComputeCapacityVerified = $true
$advisory = Get-PredeploymentReadiness @advisoryArguments
Test-Case 'UnsupportedAdvisory complete technical gates are deployment-ready' (
    $advisory.QuotaDisposition -ceq 'UnsupportedAdvisory' -and
    $advisory.ReadyForArmValidation -and
    $advisory.ReadyForDeployment)

foreach ($key in @(
    'CanonicalArtifactsVerified',
    'AccountContextVerified',
    'ProvidersVerified',
    'SkuLocationVerified',
    'OfficialValidationEvidenceVerified',
    'ObservationTimelineVerified'
)) {
    $arguments = New-PositiveReadinessArguments
    $arguments[$key] = $false
    Test-Case "Missing $key fails technical deployment readiness" (
        (Get-PredeploymentReadiness @arguments).QuotaDisposition -ceq
            'Blocked' -and
        -not (Get-PredeploymentReadiness @arguments).ReadyForDeployment)
}

$advisoryWithoutDiagnosis = $advisoryArguments.Clone()
$advisoryWithoutDiagnosis.NoAdjustableMicrosoftWebQuotaVerified = $false
Test-Case 'UnsupportedAdvisory without quota diagnosis is blocked' (
    (Get-PredeploymentReadiness @advisoryWithoutDiagnosis).
        QuotaDisposition -ceq 'Blocked')
$advisoryWithoutCompute = $advisoryArguments.Clone()
$advisoryWithoutCompute.ComputeCapacityVerified = $false
Test-Case 'UnsupportedAdvisory without Compute capacity is blocked' (
    (Get-PredeploymentReadiness @advisoryWithoutCompute).
        QuotaDisposition -ceq 'Blocked')
$advisoryWithoutProof = $advisoryArguments.Clone()
$advisoryWithoutProof.OfficialValidationEvidenceVerified = $false
$advisoryNoProofResult =
    Get-PredeploymentReadiness @advisoryWithoutProof
Test-Case 'UnsupportedAdvisory without fresh proof is blocked' (
    $advisoryNoProofResult.ReadyForArmValidation -and
    $advisoryNoProofResult.QuotaDisposition -ceq 'Blocked' -and
    -not $advisoryNoProofResult.ReadyForDeployment)
$blockedArguments = New-PositiveReadinessArguments
$blockedArguments.QuotaCandidateDisposition = 'Blocked'
Test-Case 'Known exhaustion or query failure is blocked' (
    -not (Get-PredeploymentReadiness @blockedArguments).
        ReadyForDeployment)
$unavailableSku = New-PositiveReadinessArguments
$unavailableSku.SkuLocationVerified = $false
Test-Case 'Unavailable or wrong SKU region is blocked' (
    (Get-PredeploymentReadiness @unavailableSku).
        QuotaDisposition -ceq 'Blocked')

[pscustomobject]@{
    Passed = $passes.Count
    Failed = $failures.Count
    Passes = $passes
    Failures = $failures
} | ConvertTo-Json -Depth 5

if ($failures.Count -gt 0) {
    exit 1
}
