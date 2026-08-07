Set-StrictMode -Version Latest

function Get-WestGovernancePartialResumeContract {
    $subscriptionId = 'f941228c-d6df-4b2f-93e0-2221773d2ba1'
    $resourceGroupName = 'rg-azfuncsmb-dev-westus2'
    $resourceGroupId =
        "/subscriptions/$subscriptionId/resourceGroups/$resourceGroupName"
    $providers = "$resourceGroupId/providers"
    $vnetId =
        "$providers/Microsoft.Network/virtualNetworks/" +
        'vnet-azfuncsmb-dev-westus2'
    $functionId =
        "$providers/Microsoft.Web/sites/func-azfuncsmb-pcsz-wus2-260806"
    $hostStorageId =
        "$providers/Microsoft.Storage/storageAccounts/stafsmbhostwus2260806"
    $targetStorageId =
        "$providers/Microsoft.Storage/storageAccounts/stafsmbdatawus2260806"
    $applicationInsightsId =
        "$providers/Microsoft.Insights/components/appi-azfuncsmb-dev-westus2"
    $shareId =
        "$targetStorageId/fileServices/default/shares/poc-data"
    $privateNsgId =
        "$providers/Microsoft.Network/networkSecurityGroups/" +
        'vnet-azfuncsmb-dev-westus2-snet-private-endpoints-nsg-westus2'
    $verifierNsgId =
        "$providers/Microsoft.Network/networkSecurityGroups/" +
        'vnet-azfuncsmb-dev-westus2-snet-smb-verifier-nsg-westus2'
    $principalReference =
        "[reference('$functionId', '2024-04-01', " +
        "'full').identity.principalId]"
    $defaultNsgRules = @(
        [pscustomobject][ordered]@{
            name = 'AllowVnetInBound'
            priority = [int64]65000
            direction = 'Inbound'
            access = 'Allow'
            protocol = '*'
            sourceAddressPrefix = 'VirtualNetwork'
            sourcePortRange = '*'
            destinationAddressPrefix = 'VirtualNetwork'
            destinationPortRange = '*'
        },
        [pscustomobject][ordered]@{
            name = 'AllowAzureLoadBalancerInBound'
            priority = [int64]65001
            direction = 'Inbound'
            access = 'Allow'
            protocol = '*'
            sourceAddressPrefix = 'AzureLoadBalancer'
            sourcePortRange = '*'
            destinationAddressPrefix = '*'
            destinationPortRange = '*'
        },
        [pscustomobject][ordered]@{
            name = 'DenyAllInBound'
            priority = [int64]65500
            direction = 'Inbound'
            access = 'Deny'
            protocol = '*'
            sourceAddressPrefix = '*'
            sourcePortRange = '*'
            destinationAddressPrefix = '*'
            destinationPortRange = '*'
        },
        [pscustomobject][ordered]@{
            name = 'AllowVnetOutBound'
            priority = [int64]65000
            direction = 'Outbound'
            access = 'Allow'
            protocol = '*'
            sourceAddressPrefix = 'VirtualNetwork'
            sourcePortRange = '*'
            destinationAddressPrefix = 'VirtualNetwork'
            destinationPortRange = '*'
        },
        [pscustomobject][ordered]@{
            name = 'AllowInternetOutBound'
            priority = [int64]65001
            direction = 'Outbound'
            access = 'Allow'
            protocol = '*'
            sourceAddressPrefix = '*'
            sourcePortRange = '*'
            destinationAddressPrefix = 'Internet'
            destinationPortRange = '*'
        },
        [pscustomobject][ordered]@{
            name = 'DenyAllOutBound'
            priority = [int64]65500
            direction = 'Outbound'
            access = 'Deny'
            protocol = '*'
            sourceAddressPrefix = '*'
            sourcePortRange = '*'
            destinationAddressPrefix = '*'
            destinationPortRange = '*'
        }
    )

    $createResources = @(
        [pscustomobject][ordered]@{
            Id = "$applicationInsightsId/providers/" +
                'Microsoft.Authorization/roleAssignments/' +
                '065cf002-4b94-56bf-8a5c-2161fecc78e0'
            Type = 'Microsoft.Authorization/roleAssignments'
            Name = '065cf002-4b94-56bf-8a5c-2161fecc78e0'
            RoleDefinitionId =
                "/subscriptions/$subscriptionId/providers/" +
                'Microsoft.Authorization/roleDefinitions/' +
                '3913510d-42f4-4e42-8a64-420c390055eb'
        },
        [pscustomobject][ordered]@{
            Id = "$vnetId/subnets/snet-functions-integration"
            Type = 'Microsoft.Network/virtualNetworks/subnets'
            Name = 'snet-functions-integration'
            RoleDefinitionId = $null
        },
        [pscustomobject][ordered]@{
            Id = "$targetStorageId/fileServices/default/fileshares/" +
                'poc-data/providers/Microsoft.Authorization/' +
                'roleAssignments/0e9fc1c4-49d8-511e-9bf1-51159e341aba'
            Type = 'Microsoft.Authorization/roleAssignments'
            Name = '0e9fc1c4-49d8-511e-9bf1-51159e341aba'
            RoleDefinitionId =
                "/subscriptions/$subscriptionId/providers/" +
                'Microsoft.Authorization/roleDefinitions/' +
                '69566ab7-960f-475b-8e7c-b3118f30c6bd'
        },
        [pscustomobject][ordered]@{
            Id = "$hostStorageId/providers/" +
                'Microsoft.Authorization/roleAssignments/' +
                'ba199000-6130-5450-8172-eab8bf9b201c'
            Type = 'Microsoft.Authorization/roleAssignments'
            Name = 'ba199000-6130-5450-8172-eab8bf9b201c'
            RoleDefinitionId =
                "/subscriptions/$subscriptionId/providers/" +
                'Microsoft.Authorization/roleDefinitions/' +
                '0a9a7e1f-b9d0-4cc4-a60d-0319b160aaa3'
        },
        [pscustomobject][ordered]@{
            Id = "$hostStorageId/providers/" +
                'Microsoft.Authorization/roleAssignments/' +
                'e6bde2d1-a279-5a82-8b40-46d5814d61eb'
            Type = 'Microsoft.Authorization/roleAssignments'
            Name = 'e6bde2d1-a279-5a82-8b40-46d5814d61eb'
            RoleDefinitionId =
                "/subscriptions/$subscriptionId/providers/" +
                'Microsoft.Authorization/roleDefinitions/' +
                'b7e6dc6d-f1e8-4753-8033-0f276bb0955b'
        },
        [pscustomobject][ordered]@{
            Id = $functionId
            Type = 'Microsoft.Web/sites'
            Name = 'func-azfuncsmb-pcsz-wus2-260806'
            RoleDefinitionId = $null
        },
        [pscustomobject][ordered]@{
            Id = "$functionId/basicPublishingCredentialsPolicies/ftp"
            Type =
                'Microsoft.Web/sites/basicPublishingCredentialsPolicies'
            Name = 'ftp'
            RoleDefinitionId = $null
        },
        [pscustomobject][ordered]@{
            Id = "$functionId/basicPublishingCredentialsPolicies/scm"
            Type =
                'Microsoft.Web/sites/basicPublishingCredentialsPolicies'
            Name = 'scm'
            RoleDefinitionId = $null
        },
        [pscustomobject][ordered]@{
            Id = "$functionId/config/appsettings"
            Type = 'Microsoft.Web/sites/config'
            Name = 'appsettings'
            RoleDefinitionId = $null
        }
    )

    $nicIds = @(
        (
            "$providers/Microsoft.Network/networkInterfaces/" +
            'pe-stafsmbdatawus2260806-file.nic.' +
            '56583a73-2ba5-49f1-8542-0febfae5b206'
        )
        (
            "$providers/Microsoft.Network/networkInterfaces/" +
            'pe-stafsmbhostwus2260806-blob.nic.' +
            'f26eb7f7-eb06-4671-a82d-651170a40a2b'
        )
        (
            "$providers/Microsoft.Network/networkInterfaces/" +
            'pe-stafsmbhostwus2260806-queue.nic.' +
            'a291c5b3-ce34-43bc-9ed8-7ffc655591cb'
        )
        (
            "$providers/Microsoft.Network/networkInterfaces/" +
            'pe-stafsmbhostwus2260806-table.nic.' +
            '4c908d64-5862-4eac-bd6b-aa6862c1338a'
        )
    )
    $zoneNames = @(
        'privatelink.blob.core.windows.net',
        'privatelink.file.core.windows.net',
        'privatelink.queue.core.windows.net',
        'privatelink.table.core.windows.net'
    )
    $topLevelIds = [System.Collections.Generic.List[string]]::new()
    $topLevelIds.Add(
        "$providers/microsoft.insights/actiongroups/" +
        'Application Insights Smart Detection')
    $topLevelIds.Add($applicationInsightsId)
    foreach ($id in $nicIds) {
        $topLevelIds.Add($id)
    }
    $topLevelIds.Add($privateNsgId)
    $topLevelIds.Add($verifierNsgId)
    foreach ($zone in $zoneNames) {
        $zoneId = "$providers/Microsoft.Network/privateDnsZones/$zone"
        $topLevelIds.Add($zoneId)
        $topLevelIds.Add(
            "$zoneId/virtualNetworkLinks/" +
            'vnet-azfuncsmb-dev-westus2-link')
    }
    foreach ($name in @(
        'pe-stafsmbdatawus2260806-file',
        'pe-stafsmbhostwus2260806-blob',
        'pe-stafsmbhostwus2260806-queue',
        'pe-stafsmbhostwus2260806-table'
    )) {
        $topLevelIds.Add(
            "$providers/Microsoft.Network/privateEndpoints/$name")
    }
    $topLevelIds.Add($vnetId)
    $topLevelIds.Add(
        "$providers/Microsoft.OperationalInsights/workspaces/" +
        'log-azfuncsmb-dev-westus2')
    $topLevelIds.Add($targetStorageId)
    $topLevelIds.Add($hostStorageId)
    $topLevelIds.Add(
        "$providers/Microsoft.Web/serverFarms/" +
        'func-azfuncsmb-pcsz-wus2-260806-plan')

    return [pscustomobject][ordered]@{
        SchemaVersion = [int64]2
        ValidationProofSchemaVersion = [int64]3
        PreAttemptSchemaVersion = [int64]2
        Mode = 'PartialResumeOverlay'
        ValidationProofMaxAgeMinutes = [int64]60
        ObservationMaxAgeMinutes = [int64]10
        ObservationClockSkewMinutes = [int64]2
        PreAttemptMaxAgeMinutes = [int64]5
        SubscriptionId = $subscriptionId
        Location = 'westus2'
        ResourceGroupName = $resourceGroupName
        ResourceGroupId = $resourceGroupId
        DeploymentName = 'windows-files-p0v4-partial-resume-validation'
        FunctionAppName = 'func-azfuncsmb-pcsz-wus2-260806'
        FunctionAppId = $functionId
        HostingPlanName = 'func-azfuncsmb-pcsz-wus2-260806-plan'
        HostStorageAccountName = 'stafsmbhostwus2260806'
        HostStorageAccountId = $hostStorageId
        TargetStorageAccountName = 'stafsmbdatawus2260806'
        TargetStorageAccountId = $targetStorageId
        TargetShareName = 'poc-data'
        TargetShareId = $shareId
        VirtualNetworkName = 'vnet-azfuncsmb-dev-westus2'
        VirtualNetworkId = $vnetId
        IntegrationSubnetName = 'snet-functions-integration'
        PrivateEndpointSubnetName = 'snet-private-endpoints'
        VerifierSubnetName = 'snet-smb-verifier'
        PrivateEndpointNsgId = $privateNsgId
        VerifierNsgId = $verifierNsgId
        GovernanceWriterObjectId = '7355f99c-0211-455d-aa02-4a559687ae60'
        GovernanceWriterAppId = 'eadea216-1d5c-4a4b-beaf-4f145e6b1cb4'
        GovernanceWriterDisplayName = 'MCAPSGov-AutomationApp'
        GovernanceNsgCreationEvidence = @(
            [pscustomobject][ordered]@{
                resourceId = $privateNsgId
                correlationId = '3b595261-de3b-46cd-ae32-cb8a35b98faa'
                eventTimestamp = '2026-08-07T17:14:44.101Z'
            },
            [pscustomobject][ordered]@{
                resourceId = $verifierNsgId
                correlationId = '3893e3fd-62df-46f3-ab53-c973c391e575'
                eventTimestamp = '2026-08-07T17:14:43.868Z'
            }
        )
        ExpectedDefaultNsgRules = $defaultNsgRules
        LogAnalyticsWorkspaceName = 'log-azfuncsmb-dev-westus2'
        ApplicationInsightsName = 'appi-azfuncsmb-dev-westus2'
        ApplicationInsightsId = $applicationInsightsId
        LockName = 'lock-azfuncsmb-protect'
        TemplateRelativePath =
            '.transient\azure-validate-partial\partial-resume.json'
        ParametersRelativePath = '.azure\partial-resume.parameters.json'
        PackageRelativePath =
            '.transient\azure-validate-partial\function-package.zip'
        InventoryBeforeRelativePath =
            '.azure\partial-resume-inventory-before.json'
        InventoryAfterRelativePath =
            '.azure\partial-resume-inventory-after.json'
        WhatIfRelativePath = '.azure\partial-resume-whatif.json'
        FinalInventoryRelativePath =
            '.azure\partial-resume-final-inventory.json'
        FinalWhatIfRelativePath =
            '.azure\partial-resume-final-whatif.json'
        ProofRelativePath =
            '.azure\partial-resume-validation-proof.json'
        PreAttemptRelativePath =
            '.azure\partial-resume-pre-attempt.json'
        CanonicalPreflightRelativePath = '.azure\preflight-result.json'
        PrincipalReference = $principalReference
        ExpectedTopLevelIds = @($topLevelIds | Sort-Object)
        ExpectedCreateResources = $createResources
        ExpectedTupleSha256 =
            'CB3B7F369C47E91E7729B463A59A90CC804407EECFF6FFF9603E9D42B1B92922'
    }
}

function Get-WestGovernanceCanonicalRepositoryPath {
    param(
        [Parameter(Mandatory)][string]$RepositoryRoot,
        [Parameter(Mandatory)][string]$RelativePath,
        [switch]$AllowMissingLeaf
    )

    if ([string]::IsNullOrWhiteSpace($RelativePath) -or
        [IO.Path]::IsPathFullyQualified($RelativePath) -or
        $RelativePath.Contains([IO.Path]::AltDirectorySeparatorChar)) {
        throw 'Canonical repository paths must use a relative Windows path.'
    }

    $segments = @($RelativePath.Split(
        [IO.Path]::DirectorySeparatorChar,
        [StringSplitOptions]::None))
    if ($segments.Count -eq 0 -or
        @($segments | Where-Object {
            [string]::IsNullOrWhiteSpace($_) -or $_ -in @('.', '..')
        }).Count -gt 0) {
        throw 'Canonical repository paths must not contain aliases or traversal.'
    }

    $root = [IO.Path]::GetFullPath($RepositoryRoot).TrimEnd(
        [IO.Path]::DirectorySeparatorChar)
    $rootItem = Get-Item -LiteralPath $root -Force
    if ($rootItem.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        throw 'Repository root must not be a reparse point.'
    }

    $current = $root
    for ($index = 0; $index -lt $segments.Count; $index++) {
        $segment = $segments[$index]
        $isLeaf = $index -eq ($segments.Count - 1)
        $exact = @(
            Get-ChildItem -LiteralPath $current -Force |
                Where-Object Name -CEQ $segment
        )
        if ($exact.Count -ne 1) {
            $candidate = Join-Path $current $segment
            if ($isLeaf -and $AllowMissingLeaf -and
                -not (Test-Path -LiteralPath $candidate)) {
                $current = $candidate
                continue
            }
            if (Test-Path -LiteralPath $candidate) {
                throw "Path '$RelativePath' does not use canonical casing."
            }
            throw "Required canonical path '$RelativePath' is missing."
        }
        $item = $exact[0]
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw "Canonical path '$RelativePath' must not traverse a reparse point."
        }
        $current = $item.FullName
    }

    $candidateFullPath = [IO.Path]::GetFullPath($current)
    $canonicalRelative = [IO.Path]::GetRelativePath($root, $candidateFullPath)
    if ($canonicalRelative -cne $RelativePath) {
        throw "Path '$RelativePath' is not canonical."
    }
    return $candidateFullPath
}

function ConvertTo-WestGovernanceCanonicalValue {
    param([AllowNull()][object]$Value)

    if ($null -eq $Value) {
        return $null
    }
    if ($Value -is [System.Collections.IDictionary]) {
        $ordered = [ordered]@{}
        foreach ($key in @($Value.Keys | Sort-Object)) {
            $ordered[[string]$key] =
                ConvertTo-WestGovernanceCanonicalValue $Value[$key]
        }
        return [pscustomobject]$ordered
    }
    if ($Value -is [System.Management.Automation.PSCustomObject]) {
        $ordered = [ordered]@{}
        foreach ($property in @(
            $Value.PSObject.Properties | Sort-Object Name
        )) {
            $ordered[$property.Name] =
                ConvertTo-WestGovernanceCanonicalValue $property.Value
        }
        return [pscustomobject]$ordered
    }
    if ($Value -is [System.Array]) {
        return ,@($Value | ForEach-Object {
            ConvertTo-WestGovernanceCanonicalValue $_
        })
    }
    return $Value
}

function ConvertTo-WestGovernanceCanonicalJson {
    param([AllowNull()][object]$Value)

    return ConvertTo-Json `
        -InputObject (ConvertTo-WestGovernanceCanonicalValue $Value) `
        -Depth 100 `
        -Compress
}

function Get-WestGovernanceTextSha256 {
    param([Parameter(Mandatory)][string]$Text)

    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        return [Convert]::ToHexString(
            $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($Text)))
    }
    finally {
        $sha.Dispose()
    }
}

function Invoke-WestGovernanceAzJson {
    param([Parameter(Mandatory)][string[]]$Arguments)

    $output = & az @Arguments 2>$null
    if ($LASTEXITCODE -ne 0 -or
        [string]::IsNullOrWhiteSpace([string]$output)) {
        throw "Azure CLI query failed: az $($Arguments -join ' ')"
    }
    return ($output -join [Environment]::NewLine) |
        ConvertFrom-Json -Depth 100 -NoEnumerate
}

function Invoke-WestGovernanceArmGet {
    param([Parameter(Mandatory)][string]$Url)

    return Invoke-WestGovernanceAzJson @(
        'rest',
        '--method', 'get',
        '--url', $Url,
        '--output', 'json',
        '--only-show-errors'
    )
}

function Test-WestGovernanceJsonInteger {
    param([AllowNull()][object]$Value)

    return (
        $Value -is [sbyte] -or
        $Value -is [byte] -or
        $Value -is [int16] -or
        $Value -is [uint16] -or
        $Value -is [int32] -or
        $Value -is [uint32] -or
        $Value -is [int64] -or
        $Value -is [uint64]
    )
}

function Get-WestGovernancePayloadItems {
    param([Parameter(Mandatory)][object]$Payload)

    if ($Payload -is [System.Array]) {
        return @($Payload)
    }
    if ($Payload -is [System.Management.Automation.PSCustomObject] -and
        $null -ne $Payload.PSObject.Properties['value'] -and
        $Payload.value -is [System.Array]) {
        return @($Payload.value)
    }
    throw 'Quota payload must be an array or an object with a value array.'
}

function ConvertTo-WestGovernanceNormalizedIdentity {
    param([AllowNull()][object]$Value)

    if ($null -eq $Value) {
        return ''
    }
    return (
        [regex]::Replace(([string]$Value).Trim(), '\s+', ' ')
    ).ToUpperInvariant()
}

function Test-WestGovernanceQuotaIdentityNearMatch {
    param(
        [Parameter(Mandatory)][object]$Item,
        [Parameter(Mandatory)][string]$CanonicalValue,
        [Parameter(Mandatory)][string]$CanonicalLocalizedValue
    )

    if ($Item -isnot [System.Management.Automation.PSCustomObject]) {
        return $false
    }
    $values = [System.Collections.Generic.List[object]]::new()
    $localized = [System.Collections.Generic.List[object]]::new()
    $containers = [System.Collections.Generic.List[object]]::new()
    $containers.Add($Item)
    $propertiesProperty = $Item.PSObject.Properties['properties']
    if ($null -ne $propertiesProperty) {
        $containers.Add($propertiesProperty.Value)
    }
    foreach ($container in $containers) {
        if ($container -isnot
            [System.Management.Automation.PSCustomObject]) {
            continue
        }
        $nameProperty = $container.PSObject.Properties['name']
        if ($null -eq $nameProperty) {
            continue
        }
        if ($nameProperty.Value -is
            [System.Management.Automation.PSCustomObject]) {
            $valueProperty =
                $nameProperty.Value.PSObject.Properties['value']
            $localizedProperty =
                $nameProperty.Value.PSObject.Properties['localizedValue']
            if ($null -ne $valueProperty) {
                $values.Add($valueProperty.Value)
            }
            if ($null -ne $localizedProperty) {
                $localized.Add($localizedProperty.Value)
            }
        }
        else {
            $values.Add($nameProperty.Value)
            $localized.Add($nameProperty.Value)
        }
    }
    $canonicalName =
        ConvertTo-WestGovernanceNormalizedIdentity $CanonicalValue
    $canonicalLocalized =
        ConvertTo-WestGovernanceNormalizedIdentity $CanonicalLocalizedValue
    return (
        @($values | Where-Object {
            (ConvertTo-WestGovernanceNormalizedIdentity $_) -ceq
                $canonicalName
        }).Count -gt 0 -or
        @($localized | Where-Object {
            (ConvertTo-WestGovernanceNormalizedIdentity $_) -ceq
                $canonicalLocalized
        }).Count -gt 0
    )
}

function Find-WestGovernanceQuotaCandidates {
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Items,
        [Parameter(Mandatory)][string]$CanonicalValue,
        [Parameter(Mandatory)][string]$CanonicalLocalizedValue
    )

    return @($Items | Where-Object {
        Test-WestGovernanceQuotaIdentityNearMatch `
            $_ $CanonicalValue $CanonicalLocalizedValue
    })
}

function Test-WestGovernanceWebUsageEntry {
    param([Parameter(Mandatory)][object]$Item)

    if ($Item -isnot [System.Management.Automation.PSCustomObject]) {
        return $false
    }
    $name = $Item.PSObject.Properties['name'].Value
    return (
        $name -is [System.Management.Automation.PSCustomObject] -and
        [string]$name.value -ceq '*' -and
        [string]$name.localizedValue -ceq 'Total Regional VMs' -and
        [string]$Item.unit -ceq 'Instances' -and
        $null -ne $Item.PSObject.Properties['currentValue'] -and
        $null -ne $Item.PSObject.Properties['limit']
    )
}

function Get-WestGovernanceWebQuotaResult {
    param([Parameter(Mandatory)][object]$Payload)

    $errors = [System.Collections.Generic.List[string]]::new()
    try {
        $items = @(Get-WestGovernancePayloadItems $Payload)
    }
    catch {
        $items = @()
        $errors.Add($_.Exception.Message)
    }
    $candidates = @(Find-WestGovernanceQuotaCandidates `
        $items '*' 'Total Regional VMs')
    if ($candidates.Count -eq 0) {
        $errors.Add('Total Regional VMs identity is missing.')
    }
    elseif ($candidates.Count -gt 1) {
        $errors.Add(
            'Duplicate or near-duplicate Total Regional VMs identities are not allowed.')
    }

    $current = $null
    $limit = $null
    $candidateDisposition = 'Blocked'
    if ($candidates.Count -eq 1) {
        if (-not (Test-WestGovernanceWebUsageEntry $candidates[0])) {
            $errors.Add('Total Regional VMs entry schema is invalid.')
        }
        else {
            $current = $candidates[0].currentValue
            $limit = $candidates[0].limit
        }
    }
    if ($errors.Count -eq 0) {
        if (-not (Test-WestGovernanceJsonInteger $current) -or
            -not (Test-WestGovernanceJsonInteger $limit)) {
            $errors.Add(
                'Quota currentValue and limit must be JSON integers.')
        }
        elseif ([int64]$current -ge 0 -and
                [int64]$limit -gt 0 -and
                [int64]$current -lt [int64]$limit) {
            $candidateDisposition = 'PositiveKnown'
        }
        elseif ([int64]$limit -eq 0 -and
                [int64]$current -in @(0, -1)) {
            $candidateDisposition = 'UnsupportedAdvisory'
        }
        else {
            $errors.Add(
                'Quota is exhausted, negative, or not an approved unsupported sentinel.')
        }
    }
    return [pscustomobject][ordered]@{
        Valid = $errors.Count -eq 0
        CandidateDisposition = $candidateDisposition
        EntryCount = $candidates.Count
        CurrentValue = $current
        Limit = $limit
        Errors = @($errors)
    }
}

function Test-WestGovernanceWebQuotaDiagnosisEntry {
    param([Parameter(Mandatory)][object]$Item)

    if ($Item -isnot [System.Management.Automation.PSCustomObject]) {
        return $false
    }
    $properties = $Item.PSObject.Properties['properties'].Value
    if ($properties -isnot
        [System.Management.Automation.PSCustomObject]) {
        return $false
    }
    $name = $properties.PSObject.Properties['name'].Value
    $limit = $properties.PSObject.Properties['limit'].Value
    return (
        [string]$Item.type -ceq 'Microsoft.Quota/Quotas' -and
        [string]$Item.name -ceq '*' -and
        $name -is [System.Management.Automation.PSCustomObject] -and
        [string]$name.value -ceq '*' -and
        [string]$name.localizedValue -ceq 'Total Regional VMs' -and
        [string]$properties.unit -ceq 'Instances' -and
        $limit -is [System.Management.Automation.PSCustomObject] -and
        (Test-WestGovernanceJsonInteger $limit.value) -and
        [int64]$limit.value -eq 0 -and
        $properties.isQuotaApplicable -is [bool] -and
        -not $properties.isQuotaApplicable
    )
}

function Get-WestGovernanceNoAdjustableWebQuotaResult {
    param([Parameter(Mandatory)][object]$Payload)

    $errors = [System.Collections.Generic.List[string]]::new()
    try {
        $items = @(Get-WestGovernancePayloadItems $Payload)
    }
    catch {
        $items = @()
        $errors.Add($_.Exception.Message)
    }
    $candidates = @(Find-WestGovernanceQuotaCandidates `
        $items '*' 'Total Regional VMs')
    if ($candidates.Count -eq 0) {
        $errors.Add(
            'Microsoft.Web Total Regional VMs quota identity is missing.')
    }
    elseif ($candidates.Count -gt 1) {
        $errors.Add(
            'Duplicate or near-duplicate Microsoft.Web quota identities are not allowed.')
    }
    elseif (-not (
        Test-WestGovernanceWebQuotaDiagnosisEntry $candidates[0])) {
        $errors.Add('Microsoft.Web quota diagnosis schema is invalid.')
    }
    if ($items.Count -ne 1) {
        $errors.Add(
            'Microsoft.Web quota diagnosis must contain exactly one entry.')
    }
    return [pscustomobject][ordered]@{
        Valid = $errors.Count -eq 0
        EntryCount = $candidates.Count
        NoAdjustableQuota = $errors.Count -eq 0
        Errors = @($errors)
    }
}

function Test-WestGovernanceComputeLimitEntry {
    param([Parameter(Mandatory)][object]$Item)

    if ($Item -isnot [System.Management.Automation.PSCustomObject]) {
        return $false
    }
    $properties = $Item.PSObject.Properties['properties'].Value
    $name = $properties.PSObject.Properties['name'].Value
    $limit = $properties.PSObject.Properties['limit'].Value
    return (
        [string]$Item.type -ceq 'Microsoft.Quota/Quotas' -and
        [string]$Item.name -ceq 'cores' -and
        $name -is [System.Management.Automation.PSCustomObject] -and
        [string]$name.value -ceq 'cores' -and
        [string]$name.localizedValue -ceq 'Total Regional vCPUs' -and
        [string]$properties.unit -ceq 'Count' -and
        $properties.isQuotaApplicable -is [bool] -and
        $properties.isQuotaApplicable -and
        $limit -is [System.Management.Automation.PSCustomObject] -and
        (Test-WestGovernanceJsonInteger $limit.value)
    )
}

function Test-WestGovernanceComputeUsageEntry {
    param([Parameter(Mandatory)][object]$Item)

    if ($Item -isnot [System.Management.Automation.PSCustomObject]) {
        return $false
    }
    $properties = $Item.PSObject.Properties['properties'].Value
    $name = $properties.PSObject.Properties['name'].Value
    $usages = $properties.PSObject.Properties['usages'].Value
    return (
        [string]$Item.type -ceq 'Microsoft.Quota/Usages' -and
        [string]$Item.name -ceq 'cores' -and
        $name -is [System.Management.Automation.PSCustomObject] -and
        [string]$name.value -ceq 'cores' -and
        [string]$name.localizedValue -ceq 'Total Regional vCPUs' -and
        [string]$properties.unit -ceq 'Count' -and
        $properties.isQuotaApplicable -is [bool] -and
        $properties.isQuotaApplicable -and
        $usages -is [System.Management.Automation.PSCustomObject] -and
        (Test-WestGovernanceJsonInteger $usages.value)
    )
}

function Get-WestGovernanceComputeCapacityResult {
    param(
        [Parameter(Mandatory)][object]$LimitPayload,
        [Parameter(Mandatory)][object]$UsagePayload
    )

    $errors = [System.Collections.Generic.List[string]]::new()
    try {
        $limitItems = @(Get-WestGovernancePayloadItems $LimitPayload)
        $usageItems = @(Get-WestGovernancePayloadItems $UsagePayload)
    }
    catch {
        $limitItems = @()
        $usageItems = @()
        $errors.Add($_.Exception.Message)
    }
    $limits = @(Find-WestGovernanceQuotaCandidates `
        $limitItems 'cores' 'Total Regional vCPUs')
    $usages = @(Find-WestGovernanceQuotaCandidates `
        $usageItems 'cores' 'Total Regional vCPUs')
    if ($limits.Count -ne 1 -or $usages.Count -ne 1) {
        $errors.Add(
            'Exactly one non-duplicated Compute regional-vCPU limit and usage identity are required.')
    }
    elseif (-not (Test-WestGovernanceComputeLimitEntry $limits[0]) -or
            -not (Test-WestGovernanceComputeUsageEntry $usages[0])) {
        $errors.Add('Compute regional-vCPU quota schema is invalid.')
    }
    $current = $null
    $limit = $null
    $available = $null
    if ($errors.Count -eq 0) {
        $limit = [int64]$limits[0].properties.limit.value
        $current = [int64]$usages[0].properties.usages.value
        $available = $limit - $current
        if ($limit -lt 0 -or $current -lt 0 -or $available -lt 1) {
            $errors.Add(
                'Compute Total Regional vCPUs must have at least one available unit.')
        }
    }
    return [pscustomobject][ordered]@{
        Valid = $errors.Count -eq 0
        LimitEntryCount = $limits.Count
        UsageEntryCount = $usages.Count
        CurrentValue = $current
        Limit = $limit
        Available = $available
        Errors = @($errors)
    }
}

function Get-WestGovernanceUtcTimestamp {
    param([AllowNull()][object]$Value)

    $parsed = [DateTimeOffset]::MinValue
    $valid = if ($Value -is [DateTimeOffset]) {
        $parsed = $Value.ToUniversalTime()
        $true
    }
    elseif ($Value -is [DateTime]) {
        $parsed = [DateTimeOffset]::new($Value.ToUniversalTime())
        $true
    }
    elseif ($Value -is [string]) {
        [DateTimeOffset]::TryParseExact(
            $Value,
            'yyyy-MM-ddTHH:mm:ss.fffZ',
            [Globalization.CultureInfo]::InvariantCulture,
            (
                [Globalization.DateTimeStyles]::AssumeUniversal -bor
                [Globalization.DateTimeStyles]::AdjustToUniversal
            ),
            [ref]$parsed)
    }
    else {
        $false
    }
    return [pscustomobject][ordered]@{
        Valid = $valid
        Value = if ($valid) { $parsed } else { $null }
        CanonicalValue = if ($valid) {
            $parsed.ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
        }
        else {
            $null
        }
    }
}

function Invoke-WestGovernanceAzObservation {
    param([Parameter(Mandatory)][string[]]$Arguments)

    $output = & az @Arguments 2>$null
    $observedAt = [DateTimeOffset]::UtcNow.ToString(
        'yyyy-MM-ddTHH:mm:ss.fffZ')
    if ($LASTEXITCODE -ne 0 -or
        [string]::IsNullOrWhiteSpace([string]$output)) {
        return [pscustomobject][ordered]@{
            querySucceeded = $false
            observedAtUtc = $observedAt
            value = $null
        }
    }
    try {
        return [pscustomobject][ordered]@{
            querySucceeded = $true
            observedAtUtc = $observedAt
            value = ($output -join [Environment]::NewLine) |
                ConvertFrom-Json -Depth 100 -NoEnumerate
        }
    }
    catch {
        return [pscustomobject][ordered]@{
            querySucceeded = $false
            observedAtUtc = $observedAt
            value = $null
        }
    }
}

function Get-WestGovernanceActiveActivity {
    param([Parameter(Mandatory)][object[]]$Events)

    $operationEvents = @(
        $Events |
            Where-Object {
                [string]$_.operationName.value -like
                    'Microsoft.Network/*/write' -or
                [string]$_.operationName.value -ceq
                    'Microsoft.Resources/deployments/write'
            }
    )
    $active = [System.Collections.Generic.List[object]]::new()
    foreach ($group in @(
        $operationEvents |
            Group-Object {
                "$($_.correlationId)|$($_.resourceId)|" +
                "$($_.operationName.value)"
            }
    )) {
        $latest = @(
            $group.Group |
                Sort-Object {
                    [DateTimeOffset]::Parse([string]$_.eventTimestamp)
                } -Descending
        )[0]
        if ([string]$latest.status.value -cin @('Started', 'Accepted')) {
            $active.Add([pscustomobject][ordered]@{
                correlationId = [string]$latest.correlationId
                resourceId = [string]$latest.resourceId
                operation = [string]$latest.operationName.value
                status = [string]$latest.status.value
                eventTimestamp = ([DateTimeOffset]$latest.eventTimestamp).
                    ToUniversalTime().ToString(
                        'yyyy-MM-ddTHH:mm:ss.fffZ')
            })
        }
    }
    return @($active | Sort-Object correlationId, resourceId, operation)
}

function Get-WestGovernanceLatestVnetWriter {
    param(
        [Parameter(Mandatory)][object[]]$Events,
        [Parameter(Mandatory)][string]$VirtualNetworkId
    )

    $match = @(
        $Events |
            Where-Object {
                [string]$_.operationName.value -ceq
                    'Microsoft.Network/virtualNetworks/write' -and
                [string]$_.status.value -ceq 'Succeeded' -and
                [string]$_.resourceId -ieq $VirtualNetworkId
            } |
            Sort-Object {
                [DateTimeOffset]::Parse([string]$_.eventTimestamp)
            } -Descending
    )
    if ($match.Count -eq 0) {
        return $null
    }
    return [pscustomobject][ordered]@{
        caller = [string]$match[0].caller
        correlationId = [string]$match[0].correlationId
        eventTimestamp = ([DateTimeOffset]$match[0].eventTimestamp).
            ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
    }
}

function Get-WestGovernanceLatestResourceWriter {
    param(
        [Parameter(Mandatory)][object[]]$Events,
        [Parameter(Mandatory)][string]$ResourceId,
        [Parameter(Mandatory)][string]$Operation
    )

    $match = @(
        $Events |
            Where-Object {
                [string]$_.operationName.value -ceq $Operation -and
                [string]$_.status.value -ceq 'Succeeded' -and
                [string]$_.resourceId -ieq $ResourceId
            } |
            Sort-Object {
                [DateTimeOffset]::Parse([string]$_.eventTimestamp)
            } -Descending
    )
    if ($match.Count -eq 0) {
        return $null
    }
    $claimsProperty = $match[0].PSObject.Properties['claims']
    $claims = if ($null -eq $claimsProperty) {
        $null
    }
    else {
        $claimsProperty.Value
    }
    return [pscustomobject][ordered]@{
        resourceId = [string]$match[0].resourceId
        caller = [string]$match[0].caller
        appId = if ($claims -is
            [System.Management.Automation.PSCustomObject] -and
            $null -ne $claims.PSObject.Properties['appid']) {
            [string]$claims.appid
        }
        else {
            ''
        }
        correlationId = [string]$match[0].correlationId
        eventTimestamp = ([DateTimeOffset]$match[0].eventTimestamp).
            ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
    }
}

function ConvertTo-WestGovernanceNsgRule {
    param([Parameter(Mandatory)][object]$Rule)

    return [pscustomobject][ordered]@{
        name = [string]$Rule.name
        priority = [int64]$Rule.priority
        direction = [string]$Rule.direction
        access = [string]$Rule.access
        protocol = [string]$Rule.protocol
        sourceAddressPrefix = [string]$Rule.sourceAddressPrefix
        sourcePortRange = [string]$Rule.sourcePortRange
        destinationAddressPrefix =
            [string]$Rule.destinationAddressPrefix
        destinationPortRange = [string]$Rule.destinationPortRange
    }
}

function Get-WestGovernancePartialResumeInventorySnapshot {
    param(
        [Parameter(Mandatory)][object]$Contract,
        [DateTimeOffset]$ObservedAtUtc = [DateTimeOffset]::UtcNow
    )

    $subscriptionId = $Contract.SubscriptionId
    $resourceGroupName = $Contract.ResourceGroupName
    $observationStartedAtUtc = $ObservedAtUtc.ToUniversalTime()
    $base =
        "https://management.azure.com$($Contract.ResourceGroupId)/providers"

    $resourceGroup = Invoke-WestGovernanceAzJson @(
        'group', 'show',
        '--subscription', $subscriptionId,
        '--name', $resourceGroupName,
        '--output', 'json',
        '--only-show-errors'
    )
    $lock = Invoke-WestGovernanceAzJson @(
        'lock', 'show',
        '--subscription', $subscriptionId,
        '--resource-group', $resourceGroupName,
        '--name', $Contract.LockName,
        '--output', 'json',
        '--only-show-errors'
    )
    $topLevelPayload = Invoke-WestGovernanceAzJson @(
        'resource', 'list',
        '--subscription', $subscriptionId,
        '--resource-group', $resourceGroupName,
        '--output', 'json',
        '--only-show-errors'
    )
    $vnet = Invoke-WestGovernanceArmGet (
        "$base/Microsoft.Network/virtualNetworks/" +
        "$($Contract.VirtualNetworkName)?api-version=2024-05-01")
    $nsgPayload = Invoke-WestGovernanceAzJson @(
        'network', 'nsg', 'list',
        '--subscription', $subscriptionId,
        '--resource-group', $resourceGroupName,
        '--output', 'json',
        '--only-show-errors'
    )
    $hostStorage = Invoke-WestGovernanceArmGet (
        "$base/Microsoft.Storage/storageAccounts/" +
        "$($Contract.HostStorageAccountName)?api-version=2023-05-01")
    $targetStorage = Invoke-WestGovernanceArmGet (
        "$base/Microsoft.Storage/storageAccounts/" +
        "$($Contract.TargetStorageAccountName)?api-version=2023-05-01")
    $share = Invoke-WestGovernanceArmGet (
        "$base/Microsoft.Storage/storageAccounts/" +
        "$($Contract.TargetStorageAccountName)/fileServices/default/" +
        "shares/$($Contract.TargetShareName)?api-version=2023-05-01")
    $hostingPlan = Invoke-WestGovernanceArmGet (
        "$base/Microsoft.Web/serverfarms/" +
        "$($Contract.HostingPlanName)?api-version=2024-04-01")
    $applicationInsights = Invoke-WestGovernanceArmGet (
        "$base/Microsoft.Insights/components/" +
        "$($Contract.ApplicationInsightsName)?api-version=2020-02-02")
    $logAnalytics = Invoke-WestGovernanceArmGet (
        "$base/Microsoft.OperationalInsights/workspaces/" +
        "$($Contract.LogAnalyticsWorkspaceName)?api-version=2023-09-01")
    $privateEndpointPayload = Invoke-WestGovernanceArmGet (
        "$base/Microsoft.Network/privateEndpoints?api-version=2024-05-01")
    $rolePayload = Invoke-WestGovernanceAzJson @(
        'role', 'assignment', 'list',
        '--subscription', $subscriptionId,
        '--resource-group', $resourceGroupName,
        '--output', 'json',
        '--only-show-errors'
    )
    $groupDeployments = Invoke-WestGovernanceAzJson @(
        'deployment', 'group', 'list',
        '--subscription', $subscriptionId,
        '--resource-group', $resourceGroupName,
        '--output', 'json',
        '--only-show-errors'
    )
    $subscriptionDeployments = Invoke-WestGovernanceAzJson @(
        'deployment', 'sub', 'list',
        '--subscription', $subscriptionId,
        '--output', 'json',
        '--only-show-errors'
    )
    $activityStart = $ObservedAtUtc.AddHours(-24).ToString(
        'yyyy-MM-ddTHH:mm:ssZ')
    $activityPayload = Invoke-WestGovernanceAzJson @(
        'monitor', 'activity-log', 'list',
        '--subscription', $subscriptionId,
        '--resource-id', $Contract.ResourceGroupId,
        '--start-time', $activityStart,
        '--offset', '24h',
        '--max-events', '1000',
        '--output', 'json',
        '--only-show-errors'
    )
    $skuObservation = Invoke-WestGovernanceAzObservation @(
        'appservice', 'list-locations',
        '--subscription', $subscriptionId,
        '--sku', 'P0v4',
        '--output', 'json',
        '--only-show-errors'
    )
    $usageObservation = Invoke-WestGovernanceAzObservation @(
        'rest',
        '--method', 'get',
        '--url', (
            "https://management.azure.com/subscriptions/$subscriptionId/" +
            'providers/Microsoft.Web/locations/westus2/usages' +
            '?api-version=2024-11-01'),
        '--output', 'json',
        '--only-show-errors'
    )
    $webQuotaScope =
        "/subscriptions/$subscriptionId/providers/" +
        'Microsoft.Web/locations/westus2'
    $webQuotaObservation = Invoke-WestGovernanceAzObservation @(
        'quota', 'list',
        '--scope', $webQuotaScope,
        '--output', 'json',
        '--only-show-errors'
    )
    $computeQuotaScope =
        "/subscriptions/$subscriptionId/providers/" +
        'Microsoft.Compute/locations/westus2'
    $computeLimitObservation = Invoke-WestGovernanceAzObservation @(
        'quota', 'list',
        '--scope', $computeQuotaScope,
        '--output', 'json',
        '--only-show-errors'
    )
    $computeUsageObservation = Invoke-WestGovernanceAzObservation @(
        'quota', 'usage', 'list',
        '--scope', $computeQuotaScope,
        '--output', 'json',
        '--only-show-errors'
    )

    $zoneNames = @(
        'privatelink.blob.core.windows.net',
        'privatelink.file.core.windows.net',
        'privatelink.queue.core.windows.net',
        'privatelink.table.core.windows.net'
    )
    $dnsLinks = @(
        foreach ($zoneName in $zoneNames) {
            $link = Invoke-WestGovernanceArmGet (
                "$base/Microsoft.Network/privateDnsZones/$zoneName/" +
                'virtualNetworkLinks/' +
                "$($Contract.VirtualNetworkName)-link" +
                '?api-version=2024-06-01')
            [pscustomobject][ordered]@{
                id = [string]$link.id
                name = [string]$link.name
                etag = [string]$link.etag
                provisioningState =
                    [string]$link.properties.provisioningState
                registrationEnabled =
                    [bool]$link.properties.registrationEnabled
                resolutionPolicy =
                    [string]$link.properties.resolutionPolicy
                virtualNetworkId =
                    [string]$link.properties.virtualNetwork.id
            }
        }
    )

    $activeDeploymentStates = @(
        'Accepted', 'Running', 'Creating', 'Updating', 'Deleting'
    )
    $activeDeployments = @(
        @($groupDeployments) + @($subscriptionDeployments) |
            Where-Object {
                [string]$_.properties.provisioningState -cin
                    $activeDeploymentStates
            } |
            Sort-Object id |
            ForEach-Object {
                [pscustomobject][ordered]@{
                    id = [string]$_.id
                    name = [string]$_.name
                    provisioningState =
                        [string]$_.properties.provisioningState
                    correlationId =
                        [string]$_.properties.correlationId
                }
            }
    )
    $activeActivity = @(
        Get-WestGovernanceActiveActivity @($activityPayload)
    )
    $latestWriter = Get-WestGovernanceLatestVnetWriter `
        @($activityPayload) $Contract.VirtualNetworkId
    $nsgWriters = @(
        foreach ($nsgId in @(
            $Contract.PrivateEndpointNsgId,
            $Contract.VerifierNsgId
        )) {
            Get-WestGovernanceLatestResourceWriter `
                @($activityPayload) `
                $nsgId `
                'Microsoft.Network/networkSecurityGroups/write'
        }
    )
    $usageItems = if ($usageObservation.querySucceeded) {
        @(Get-WestGovernancePayloadItems $usageObservation.value)
    }
    else {
        @()
    }
    $webQuotaItems = if ($webQuotaObservation.querySucceeded) {
        @(Get-WestGovernancePayloadItems $webQuotaObservation.value)
    }
    else {
        @()
    }
    $computeLimitItems = if ($computeLimitObservation.querySucceeded) {
        @(Get-WestGovernancePayloadItems $computeLimitObservation.value)
    }
    else {
        @()
    }
    $computeUsageItems = if ($computeUsageObservation.querySucceeded) {
        @(Get-WestGovernancePayloadItems $computeUsageObservation.value)
    }
    else {
        @()
    }
    $observationCompletedAtUtc = [DateTimeOffset]::UtcNow

    $state = [pscustomobject][ordered]@{
        resourceGroup = [pscustomobject][ordered]@{
            id = [string]$resourceGroup.id
            location = [string]$resourceGroup.location
            provisioningState =
                [string]$resourceGroup.properties.provisioningState
        }
        lock = [pscustomobject][ordered]@{
            id = [string]$lock.id
            name = [string]$lock.name
            level = [string]$lock.level
        }
        topLevelResources = @(
            $topLevelPayload |
                Sort-Object id |
                ForEach-Object {
                    $propertiesProperty =
                        $_.PSObject.Properties['properties']
                    $provisioningStateProperty = if (
                        $null -eq $propertiesProperty -or
                        $null -eq $propertiesProperty.Value) {
                        $null
                    }
                    else {
                        $propertiesProperty.Value.PSObject.Properties[
                            'provisioningState']
                    }
                    [pscustomobject][ordered]@{
                        id = [string]$_.id
                        name = [string]$_.name
                        type = [string]$_.type
                        provisioningState = if (
                            $null -eq $provisioningStateProperty) {
                            ''
                        }
                        else {
                            [string]$provisioningStateProperty.Value
                        }
                    }
                }
        )
        virtualNetwork = [pscustomobject][ordered]@{
            id = [string]$vnet.id
            etag = [string]$vnet.etag
            provisioningState =
                [string]$vnet.properties.provisioningState
            addressPrefixes =
                @($vnet.properties.addressSpace.addressPrefixes)
            subnets = @(
                $vnet.properties.subnets |
                    Sort-Object name |
                    ForEach-Object {
                        $nsgProperty =
                            $_.properties.PSObject.Properties[
                                'networkSecurityGroup']
                        [pscustomobject][ordered]@{
                            id = [string]$_.id
                            name = [string]$_.name
                            etag = [string]$_.etag
                            provisioningState =
                                [string]$_.properties.provisioningState
                            addressPrefix =
                                [string]$_.properties.addressPrefix
                            privateEndpointNetworkPolicies =
                                [string]$_.properties.
                                    privateEndpointNetworkPolicies
                            privateLinkServiceNetworkPolicies =
                                [string]$_.properties.
                                    privateLinkServiceNetworkPolicies
                            networkSecurityGroupId = if (
                                $null -eq $nsgProperty) {
                                $null
                            }
                            else {
                                [string]$nsgProperty.Value.id
                            }
                            delegations = @(
                                $_.properties.delegations |
                                    ForEach-Object {
                                        [string]$_.properties.serviceName
                                    } |
                                    Sort-Object)
                        }
                    }
            )
        }
        governanceNsgs = @(
            $nsgPayload |
                Sort-Object id |
                ForEach-Object {
                    $managedByProperty =
                        $_.PSObject.Properties['managedBy']
                    $tagsProperty = $_.PSObject.Properties['tags']
                    [pscustomobject][ordered]@{
                        id = [string]$_.id
                        name = [string]$_.name
                        etag = [string]$_.etag
                        provisioningState =
                            [string]$_.provisioningState
                        managedBy = if ($null -eq $managedByProperty) {
                            $null
                        }
                        else {
                            [string]$managedByProperty.Value
                        }
                        tags = if ($null -eq $tagsProperty) {
                            [pscustomobject]@{}
                        }
                        else {
                            $tagsProperty.Value
                        }
                        subnetIds = @(
                            @($_.subnets) |
                                ForEach-Object { [string]$_.id } |
                                Sort-Object)
                        securityRules = @(
                            @($_.securityRules) |
                                ForEach-Object {
                                    ConvertTo-WestGovernanceNsgRule $_
                                } |
                                Sort-Object name)
                        defaultSecurityRules = @(
                            @($_.defaultSecurityRules) |
                                ForEach-Object {
                                    ConvertTo-WestGovernanceNsgRule $_
                                } |
                                Sort-Object name)
                    }
                }
        )
        storage = @(
            foreach ($storage in @($hostStorage, $targetStorage)) {
                $networkAcls = $storage.properties.networkAcls
                $ipRulesProperty =
                    $networkAcls.PSObject.Properties['ipRules']
                $ipv6RulesProperty =
                    $networkAcls.PSObject.Properties['ipv6Rules']
                $virtualNetworkRulesProperty =
                    $networkAcls.PSObject.Properties[
                        'virtualNetworkRules']
                $resourceAccessRulesProperty =
                    $networkAcls.PSObject.Properties[
                        'resourceAccessRules']
                [pscustomobject][ordered]@{
                    id = [string]$storage.id
                    name = [string]$storage.name
                    kind = [string]$storage.kind
                    skuName = [string]$storage.sku.name
                    provisioningState =
                        [string]$storage.properties.provisioningState
                    allowSharedKeyAccess =
                        [bool]$storage.properties.allowSharedKeyAccess
                    allowBlobPublicAccess =
                        [bool]$storage.properties.allowBlobPublicAccess
                    defaultToOAuthAuthentication =
                        [bool]$storage.properties.
                            defaultToOAuthAuthentication
                    publicNetworkAccess =
                        [string]$storage.properties.publicNetworkAccess
                    minimumTlsVersion =
                        [string]$storage.properties.minimumTlsVersion
                    networkAcls = [pscustomobject][ordered]@{
                        bypass = [string]$storage.properties.
                            networkAcls.bypass
                        defaultAction = [string]$storage.properties.
                            networkAcls.defaultAction
                        ipRules = @(
                            @($(if ($null -ne $ipRulesProperty) {
                                $ipRulesProperty.Value
                            })) |
                                ForEach-Object {
                                    [pscustomobject][ordered]@{
                                        value = [string]$_.value
                                        action = [string]$_.action
                                    }
                                } |
                                Sort-Object value, action)
                        ipv6Rules = @(
                            @($(if ($null -ne $ipv6RulesProperty) {
                                $ipv6RulesProperty.Value
                            })) |
                                ForEach-Object {
                                    [pscustomobject][ordered]@{
                                        value = [string]$_.value
                                        action = [string]$_.action
                                    }
                                } |
                                Sort-Object value, action)
                        virtualNetworkRules = @(
                            @($(if (
                                $null -ne $virtualNetworkRulesProperty
                            ) {
                                $virtualNetworkRulesProperty.Value
                            })) |
                                ForEach-Object {
                                    [pscustomobject][ordered]@{
                                        id = [string]$_.id
                                        action = [string]$_.action
                                        state = [string]$_.state
                                    }
                                } |
                                Sort-Object id, action, state)
                        resourceAccessRules = @(
                            @($(if (
                                $null -ne $resourceAccessRulesProperty
                            ) {
                                $resourceAccessRulesProperty.Value
                            })) |
                                ForEach-Object {
                                    [pscustomobject][ordered]@{
                                        resourceId =
                                            [string]$_.resourceId
                                        tenantId = [string]$_.tenantId
                                    }
                                } |
                                Sort-Object resourceId, tenantId)
                    }
                }
            }
        )
        share = [pscustomobject][ordered]@{
            id = [string]$share.id
            name = [string]$share.name
            accessTier = [string]$share.properties.accessTier
            shareQuota = [int64]$share.properties.shareQuota
        }
        hostingPlan = [pscustomobject][ordered]@{
            id = [string]$hostingPlan.id
            provisioningState =
                [string]$hostingPlan.properties.provisioningState
            skuName = [string]$hostingPlan.sku.name
            skuTier = [string]$hostingPlan.sku.tier
            capacity = [int64]$hostingPlan.sku.capacity
            reserved = [bool]$hostingPlan.properties.reserved
        }
        applicationInsights = [pscustomobject][ordered]@{
            id = [string]$applicationInsights.id
            provisioningState =
                [string]$applicationInsights.properties.provisioningState
            disableLocalAuth =
                [bool]$applicationInsights.properties.DisableLocalAuth
            ingestionMode =
                [string]$applicationInsights.properties.IngestionMode
        }
        logAnalytics = [pscustomobject][ordered]@{
            id = [string]$logAnalytics.id
            provisioningState =
                [string]$logAnalytics.properties.provisioningState
        }
        privateEndpoints = @(
            $privateEndpointPayload.value |
                Sort-Object id |
                ForEach-Object {
                    [pscustomobject][ordered]@{
                        id = [string]$_.id
                        name = [string]$_.name
                        etag = [string]$_.etag
                        provisioningState =
                            [string]$_.properties.provisioningState
                        subnetId = [string]$_.properties.subnet.id
                        privateLinkServiceId =
                            [string]$_.properties.
                                privateLinkServiceConnections[0].properties.
                                privateLinkServiceId
                        groupIds = @(
                            $_.properties.privateLinkServiceConnections[0].
                                properties.groupIds)
                        connectionStatus =
                            [string]$_.properties.
                                privateLinkServiceConnections[0].properties.
                                privateLinkServiceConnectionState.status
                    }
                }
        )
        dnsLinks = @($dnsLinks | Sort-Object id)
        roleAssignments = @(
            @($rolePayload) |
                Sort-Object id |
                ForEach-Object {
                    [pscustomobject][ordered]@{
                        id = [string]$_.id
                        principalId = [string]$_.principalId
                        roleDefinitionId = [string]$_.roleDefinitionId
                        scope = [string]$_.scope
                    }
                }
        )
        observations = [pscustomobject][ordered]@{
            startedAtUtc = $observationStartedAtUtc.ToString(
                'yyyy-MM-ddTHH:mm:ss.fffZ')
            completedAtUtc = $observationCompletedAtUtc.ToString(
                'yyyy-MM-ddTHH:mm:ss.fffZ')
            expiresAtUtc = $observationCompletedAtUtc.AddMinutes(
                $Contract.ObservationMaxAgeMinutes).ToString(
                    'yyyy-MM-ddTHH:mm:ss.fffZ')
            sku = [pscustomobject][ordered]@{
                querySucceeded = [bool]$skuObservation.querySucceeded
                observedAtUtc = $skuObservation.observedAtUtc
                locations = @(
                    if ($skuObservation.querySucceeded) {
                        @($skuObservation.value) |
                            ForEach-Object {
                                if ($_ -is [string]) {
                                    [string]$_
                                }
                                else {
                                    [string]$_.name
                                }
                            } |
                            Sort-Object
                    }
                )
            }
            microsoftWebUsage = [pscustomobject][ordered]@{
                querySucceeded =
                    [bool]$usageObservation.querySucceeded
                observedAtUtc = $usageObservation.observedAtUtc
                value = @($usageItems)
            }
            microsoftWebQuotaDiagnosis =
                [pscustomobject][ordered]@{
                    querySucceeded =
                        [bool]$webQuotaObservation.querySucceeded
                    observedAtUtc =
                        $webQuotaObservation.observedAtUtc
                    value = @($webQuotaItems)
                }
            computeQuotaLimit = [pscustomobject][ordered]@{
                querySucceeded =
                    [bool]$computeLimitObservation.querySucceeded
                observedAtUtc =
                    $computeLimitObservation.observedAtUtc
                value = @(
                    Find-WestGovernanceQuotaCandidates `
                        $computeLimitItems `
                        'cores' `
                        'Total Regional vCPUs')
            }
            computeQuotaUsage = [pscustomobject][ordered]@{
                querySucceeded =
                    [bool]$computeUsageObservation.querySucceeded
                observedAtUtc =
                    $computeUsageObservation.observedAtUtc
                value = @(
                    Find-WestGovernanceQuotaCandidates `
                        $computeUsageItems `
                        'cores' `
                        'Total Regional vCPUs')
            }
        }
        operations = [pscustomobject][ordered]@{
            activeDeployments = $activeDeployments
            activeActivity = $activeActivity
        }
        governance = [pscustomobject][ordered]@{
            expectedDisplayName =
                $Contract.GovernanceWriterDisplayName
            latestSuccessfulVnetWriter = $latestWriter
            nsgCreationWriters = @($nsgWriters | Sort-Object resourceId)
        }
    }

    $stateJson = ConvertTo-WestGovernanceCanonicalJson $state
    $protectedState = [pscustomobject][ordered]@{}
    foreach ($property in $state.PSObject.Properties) {
        if ($property.Name -cne 'observations') {
            $protectedState | Add-Member `
                -NotePropertyName $property.Name `
                -NotePropertyValue $property.Value
        }
    }
    return [pscustomobject][ordered]@{
        schemaVersion = [int64]$Contract.SchemaVersion
        workflow = 'west-governance-partial-resume-inventory'
        observedAtUtc = $ObservedAtUtc.ToString(
            'yyyy-MM-ddTHH:mm:ss.fffZ')
        stateSha256 = Get-WestGovernanceTextSha256 $stateJson
        protectedStateSha256 = Get-WestGovernanceTextSha256 (
            ConvertTo-WestGovernanceCanonicalJson $protectedState)
        state = $state
    }
}

function Test-WestGovernanceObservations {
    param(
        [Parameter(Mandatory)][object]$Observations,
        [Parameter(Mandatory)][object]$Contract,
        [DateTimeOffset]$NowUtc = [DateTimeOffset]::UtcNow
    )

    $errors = [System.Collections.Generic.List[string]]::new()
    $started = Get-WestGovernanceUtcTimestamp $Observations.startedAtUtc
    $completed = Get-WestGovernanceUtcTimestamp $Observations.completedAtUtc
    $expires = Get-WestGovernanceUtcTimestamp $Observations.expiresAtUtc
    if (-not $started.Valid -or -not $completed.Valid -or
        -not $expires.Valid) {
        $errors.Add('Observation timeline is missing or malformed.')
    }
    else {
        if ($completed.Value -lt $started.Value -or
            $completed.Value -gt $started.Value.AddMinutes(
                $Contract.ObservationMaxAgeMinutes)) {
            $errors.Add('Observation duration is invalid.')
        }
        if ($expires.Value -ne $completed.Value.AddMinutes(
                $Contract.ObservationMaxAgeMinutes)) {
            $errors.Add('Observation expiry is inconsistent.')
        }
        if ($NowUtc -gt $expires.Value) {
            $errors.Add('Supporting observations are stale.')
        }
        if ($NowUtc -lt $completed.Value.AddMinutes(
                -$Contract.ObservationClockSkewMinutes)) {
            $errors.Add('Supporting observations are from the future.')
        }
    }

    $observationNames = @(
        'sku',
        'microsoftWebUsage',
        'microsoftWebQuotaDiagnosis',
        'computeQuotaLimit',
        'computeQuotaUsage'
    )
    foreach ($name in $observationNames) {
        $property = $Observations.PSObject.Properties[$name]
        if ($null -eq $property -or
            $property.Value -isnot
                [System.Management.Automation.PSCustomObject]) {
            $errors.Add("Required observation '$name' is missing.")
            continue
        }
        $observation = $property.Value
        if ($observation.querySucceeded -isnot [bool]) {
            $errors.Add("Observation '$name' query status is invalid.")
            continue
        }
        $timestamp =
            Get-WestGovernanceUtcTimestamp $observation.observedAtUtc
        if (-not $timestamp.Valid) {
            $errors.Add("Observation '$name' timestamp is malformed.")
        }
        elseif ($started.Valid -and $completed.Valid -and
            ($timestamp.Value -lt $started.Value -or
             $timestamp.Value -gt $completed.Value)) {
            $errors.Add(
                "Observation '$name' timestamp is outside the query interval.")
        }
    }

    $skuVerified = $false
    if ($null -ne $Observations.PSObject.Properties['sku'] -and
        $Observations.sku.querySucceeded -eq $true) {
        $matches = @($Observations.sku.locations | Where-Object {
            ([string]$_).Replace(' ', '').ToLowerInvariant() -ceq
                $Contract.Location
        })
        $skuVerified = $matches.Count -eq 1
    }
    if (-not $skuVerified) {
        $errors.Add(
            'P0v4/PremiumV4 availability in westus2 was not verified.')
    }

    $webResult = if (
        $null -ne $Observations.PSObject.Properties[
            'microsoftWebUsage'] -and
        $Observations.microsoftWebUsage.querySucceeded -eq $true
    ) {
        Get-WestGovernanceWebQuotaResult `
            $Observations.microsoftWebUsage.value
    }
    else {
        [pscustomobject]@{
            Valid = $false
            CandidateDisposition = 'Blocked'
            EntryCount = 0
            CurrentValue = $null
            Limit = $null
            Errors = @('Microsoft.Web usage query failed.')
        }
    }
    foreach ($errorMessage in $webResult.Errors) {
        $errors.Add($errorMessage)
    }

    $diagnosisResult = [pscustomobject]@{
        Valid = $false
        EntryCount = 0
        NoAdjustableQuota = $false
        Errors = @()
    }
    $computeResult = [pscustomobject]@{
        Valid = $false
        LimitEntryCount = 0
        UsageEntryCount = 0
        CurrentValue = $null
        Limit = $null
        Available = $null
        Errors = @()
    }
    if ($webResult.CandidateDisposition -ceq 'UnsupportedAdvisory') {
        if ($Observations.microsoftWebQuotaDiagnosis.querySucceeded -eq
            $true) {
            $diagnosisResult =
                Get-WestGovernanceNoAdjustableWebQuotaResult `
                    $Observations.microsoftWebQuotaDiagnosis.value
        }
        else {
            $diagnosisResult.Errors =
                @('Microsoft.Web quota diagnosis query failed.')
        }
        if ($Observations.computeQuotaLimit.querySucceeded -eq $true -and
            $Observations.computeQuotaUsage.querySucceeded -eq $true) {
            $computeResult = Get-WestGovernanceComputeCapacityResult `
                $Observations.computeQuotaLimit.value `
                $Observations.computeQuotaUsage.value
        }
        else {
            $computeResult.Errors =
                @('Microsoft.Compute capacity query failed.')
        }
        foreach ($errorMessage in @(
            $diagnosisResult.Errors
            $computeResult.Errors
        )) {
            $errors.Add($errorMessage)
        }
    }

    $disposition = 'Blocked'
    if ($errors.Count -eq 0 -and $webResult.Valid) {
        if ($webResult.CandidateDisposition -ceq 'PositiveKnown') {
            $disposition = 'PositiveKnown'
        }
        elseif ($webResult.CandidateDisposition -ceq
                'UnsupportedAdvisory' -and
            $diagnosisResult.Valid -and
            $computeResult.Valid) {
            $disposition = 'UnsupportedAdvisory'
        }
    }
    return [pscustomobject][ordered]@{
        Valid = $errors.Count -eq 0 -and $disposition -cne 'Blocked'
        CandidateDisposition = $webResult.CandidateDisposition
        Disposition = $disposition
        SkuVerified = $skuVerified
        WebQuota = $webResult
        NoAdjustableWebQuota = $diagnosisResult
        ComputeCapacity = $computeResult
        Errors = @($errors)
    }
}

function Test-WestGovernancePartialResumeInventory {
    param(
        [Parameter(Mandatory)][object]$Inventory,
        [Parameter(Mandatory)][object]$Contract,
        [DateTimeOffset]$NowUtc = [DateTimeOffset]::UtcNow
    )

    $errors = [System.Collections.Generic.List[string]]::new()
    if ($Inventory.schemaVersion -ne $Contract.SchemaVersion -or
        $Inventory.workflow -cne
            'west-governance-partial-resume-inventory') {
        $errors.Add('Inventory identity is invalid.')
        return [pscustomobject]@{
            Valid = $false
            Errors = @($errors)
        }
    }
    $stateJson = ConvertTo-WestGovernanceCanonicalJson $Inventory.state
    if ($Inventory.stateSha256 -cne (
            Get-WestGovernanceTextSha256 $stateJson)) {
        $errors.Add('Inventory state hash is invalid.')
    }
    $protectedState = [pscustomobject][ordered]@{}
    foreach ($property in $Inventory.state.PSObject.Properties) {
        if ($property.Name -cne 'observations') {
            $protectedState | Add-Member `
                -NotePropertyName $property.Name `
                -NotePropertyValue $property.Value
        }
    }
    if (-not ($Inventory.PSObject.Properties[
            'protectedStateSha256']) -or
        $Inventory.protectedStateSha256 -cne (
            Get-WestGovernanceTextSha256 (
                ConvertTo-WestGovernanceCanonicalJson $protectedState))) {
        $errors.Add('Protected inventory state hash is invalid.')
    }
    $state = $Inventory.state
    if ($state.resourceGroup.id -ine $Contract.ResourceGroupId -or
        $state.resourceGroup.location -cne $Contract.Location -or
        $state.resourceGroup.provisioningState -cne 'Succeeded') {
        $errors.Add('Resource group is not the exact succeeded target.')
    }
    $expectedLockId =
        "$($Contract.ResourceGroupId)/providers/" +
        "Microsoft.Authorization/locks/$($Contract.LockName)"
    if ($state.lock.id -ine $expectedLockId -or
        $state.lock.name -cne $Contract.LockName -or
        $state.lock.level -cne 'CanNotDelete') {
        $errors.Add('Resource-group lock is not canonical.')
    }
    $actualTopIds = @($state.topLevelResources.id | Sort-Object)
    $expectedTopIds = @($Contract.ExpectedTopLevelIds | Sort-Object)
    if ($actualTopIds.Count -ne 25 -or
        $expectedTopIds.Count -ne 25 -or
        (ConvertTo-WestGovernanceCanonicalJson $actualTopIds) -ine
            (ConvertTo-WestGovernanceCanonicalJson $expectedTopIds)) {
        $errors.Add(
            'Top-level inventory is not the exact 22 core resources, two governance NSGs, and Smart Detection.')
    }
    if (@($state.topLevelResources | Where-Object {
        -not [string]::IsNullOrEmpty([string]$_.provisioningState) -and
        [string]$_.provisioningState -cne 'Succeeded'
    }).Count -ne 0) {
        $errors.Add('A top-level resource is not in Succeeded state.')
    }

    if ($state.virtualNetwork.id -ine $Contract.VirtualNetworkId -or
        [string]::IsNullOrWhiteSpace([string]$state.virtualNetwork.etag) -or
        $state.virtualNetwork.provisioningState -cne 'Succeeded' -or
        @($state.virtualNetwork.addressPrefixes).Count -ne 1 -or
        $state.virtualNetwork.addressPrefixes[0] -cne '10.40.0.0/24') {
        $errors.Add('Virtual network identity or state is not canonical.')
    }
    $subnets = @($state.virtualNetwork.subnets)
    if ($subnets.Count -ne 2 -or
        @($subnets | Where-Object {
            $_.name -ceq $Contract.IntegrationSubnetName
        }).Count -ne 0) {
        $errors.Add('Integration subnet must be absent before partial resume.')
    }
    $privateSubnet = @($subnets | Where-Object {
        $_.name -ceq $Contract.PrivateEndpointSubnetName
    })
    if ($privateSubnet.Count -ne 1 -or
        $privateSubnet[0].addressPrefix -cne '10.40.0.64/27' -or
        $privateSubnet[0].provisioningState -cne 'Succeeded' -or
        $privateSubnet[0].privateEndpointNetworkPolicies -cne 'Disabled' -or
        $privateSubnet[0].privateLinkServiceNetworkPolicies -cne 'Enabled' -or
        $privateSubnet[0].networkSecurityGroupId -ine
            $Contract.PrivateEndpointNsgId -or
        @($privateSubnet[0].delegations).Count -ne 0 -or
        [string]::IsNullOrWhiteSpace([string]$privateSubnet[0].etag)) {
        $errors.Add(
            'Private-endpoint subnet or governance NSG attachment drifted.')
    }
    $verifierSubnet = @($subnets | Where-Object {
        $_.name -ceq $Contract.VerifierSubnetName
    })
    if ($verifierSubnet.Count -ne 1 -or
        $verifierSubnet[0].addressPrefix -cne '10.40.0.96/27' -or
        $verifierSubnet[0].provisioningState -cne 'Succeeded' -or
        $verifierSubnet[0].privateEndpointNetworkPolicies -cne 'Enabled' -or
        $verifierSubnet[0].privateLinkServiceNetworkPolicies -cne 'Enabled' -or
        $verifierSubnet[0].networkSecurityGroupId -ine
            $Contract.VerifierNsgId -or
        @($verifierSubnet[0].delegations).Count -ne 0 -or
        [string]::IsNullOrWhiteSpace([string]$verifierSubnet[0].etag)) {
        $errors.Add(
            'Verifier subnet or governance NSG attachment drifted.')
    }

    $nsgs = @($state.governanceNsgs)
    $expectedNsgIds = @(
        $Contract.PrivateEndpointNsgId
        $Contract.VerifierNsgId
    ) | Sort-Object
    $expectedNsgAssociations = @{
        $Contract.PrivateEndpointNsgId =
            "$($Contract.VirtualNetworkId)/subnets/" +
            $Contract.PrivateEndpointSubnetName
        $Contract.VerifierNsgId =
            "$($Contract.VirtualNetworkId)/subnets/" +
            $Contract.VerifierSubnetName
    }
    if ($nsgs.Count -ne 2 -or
        (ConvertTo-WestGovernanceCanonicalJson @(
            $nsgs.id | Sort-Object)) -ine
            (ConvertTo-WestGovernanceCanonicalJson @(
                $expectedNsgIds)) -or
        @($nsgs | Where-Object {
            $_.provisioningState -cne 'Succeeded' -or
            [string]::IsNullOrWhiteSpace([string]$_.etag) -or
            @($_.securityRules).Count -ne 0 -or
            (ConvertTo-WestGovernanceCanonicalJson @(
                $_.defaultSecurityRules | Sort-Object name)) -cne
                (ConvertTo-WestGovernanceCanonicalJson @(
                    $Contract.ExpectedDefaultNsgRules |
                        Sort-Object name)) -or
            @($_.subnetIds).Count -ne 1 -or
            [string]$_.subnetIds[0] -ine
                $expectedNsgAssociations[[string]$_.id]
        }).Count -ne 0) {
        $errors.Add(
            'Governance NSG identity, rules, or subnet association drifted.')
    }

    if (@($state.storage).Count -ne 2 -or
        @($state.storage | Where-Object {
            $_.id -inotmatch (
                '^' + [regex]::Escape(
                    "$($Contract.ResourceGroupId)/providers/" +
                    'Microsoft.Storage/storageAccounts/') +
                '(' + [regex]::Escape(
                    $Contract.HostStorageAccountName) + '|' +
                [regex]::Escape(
                    $Contract.TargetStorageAccountName) + ')$') -or
            $_.kind -cne 'StorageV2' -or
            $_.skuName -cne 'Standard_LRS' -or
            $_.provisioningState -cne 'Succeeded' -or
            $_.allowSharedKeyAccess -ne $false -or
            $_.allowBlobPublicAccess -ne $false -or
            $_.defaultToOAuthAuthentication -ne $true -or
            $_.publicNetworkAccess -cne 'Disabled' -or
            $_.minimumTlsVersion -cne 'TLS1_2' -or
            $_.networkAcls.bypass -cne 'None' -or
            $_.networkAcls.defaultAction -cne 'Deny' -or
            @($_.networkAcls.ipRules).Count -ne 0 -or
            @($_.networkAcls.ipv6Rules).Count -ne 0 -or
            @($_.networkAcls.virtualNetworkRules).Count -ne 0 -or
            @($_.networkAcls.resourceAccessRules).Count -ne 0
        }).Count -ne 0) {
        $errors.Add('Private keyless deny-by-default storage state drifted.')
    }
    if ($state.share.id -ine $Contract.TargetShareId -or
        $state.share.name -cne $Contract.TargetShareName -or
        $state.share.accessTier -cne 'TransactionOptimized' -or
        $state.share.shareQuota -ne 100) {
        $errors.Add('Target share state drifted.')
    }
    $expectedPlanId =
        "$($Contract.ResourceGroupId)/providers/Microsoft.Web/serverfarms/" +
        $Contract.HostingPlanName
    if ($state.hostingPlan.id -ine $expectedPlanId -or
        $state.hostingPlan.provisioningState -cne 'Succeeded' -or
        $state.hostingPlan.skuName -cne 'P0v4' -or
        $state.hostingPlan.skuTier -cne 'PremiumV4' -or
        $state.hostingPlan.capacity -ne 1 -or
        $state.hostingPlan.reserved -ne $false) {
        $errors.Add('Existing Windows P0v4 plan state drifted.')
    }
    if ($state.applicationInsights.id -ine
            $Contract.ApplicationInsightsId -or
        $state.applicationInsights.provisioningState -cne 'Succeeded' -or
        $state.applicationInsights.disableLocalAuth -ne $true -or
        $state.applicationInsights.ingestionMode -cne 'LogAnalytics') {
        $errors.Add('Application Insights state drifted.')
    }
    $expectedLogId =
        "$($Contract.ResourceGroupId)/providers/" +
        "Microsoft.OperationalInsights/workspaces/" +
        $Contract.LogAnalyticsWorkspaceName
    if ($state.logAnalytics.id -ine $expectedLogId -or
        $state.logAnalytics.provisioningState -cne 'Succeeded') {
        $errors.Add('Log Analytics state drifted.')
    }

    $privateEndpoints = @($state.privateEndpoints)
    $expectedEndpointNames = @(
        'pe-stafsmbdatawus2260806-file',
        'pe-stafsmbhostwus2260806-blob',
        'pe-stafsmbhostwus2260806-queue',
        'pe-stafsmbhostwus2260806-table'
    )
    if ($privateEndpoints.Count -ne 4 -or
        (ConvertTo-WestGovernanceCanonicalJson @(
            $privateEndpoints.name | Sort-Object)) -ine
            (ConvertTo-WestGovernanceCanonicalJson @(
                $expectedEndpointNames | Sort-Object)) -or
        @($privateEndpoints | Where-Object {
            $_.provisioningState -cne 'Succeeded' -or
            $_.connectionStatus -cne 'Approved' -or
            $_.subnetId -ine (
                "$($Contract.VirtualNetworkId)/subnets/" +
                $Contract.PrivateEndpointSubnetName) -or
            [string]::IsNullOrWhiteSpace([string]$_.etag)
        }).Count -ne 0) {
        $errors.Add('Private endpoint identity or state drifted.')
    }
    if (@($state.dnsLinks).Count -ne 4 -or
        @($state.dnsLinks | Where-Object {
            $_.provisioningState -cne 'Succeeded' -or
            $_.registrationEnabled -ne $false -or
            $_.resolutionPolicy -cne 'Default' -or
            $_.virtualNetworkId -ine $Contract.VirtualNetworkId -or
            [string]::IsNullOrWhiteSpace([string]$_.etag)
        }).Count -ne 0) {
        $errors.Add('Private DNS link state drifted.')
    }
    if (@($state.roleAssignments).Count -ne 0) {
        $errors.Add('Function identity role assignments must be absent.')
    }

    $observationResult = if (
        $null -ne $state.PSObject.Properties['observations']
    ) {
        Test-WestGovernanceObservations `
            $state.observations $Contract $NowUtc
    }
    else {
        [pscustomobject]@{
            Valid = $false
            CandidateDisposition = 'Blocked'
            Disposition = 'Blocked'
            Errors = @('Supporting observations are missing.')
        }
    }
    foreach ($observationError in $observationResult.Errors) {
        $errors.Add($observationError)
    }
    if (@($state.operations.activeDeployments).Count -ne 0 -or
        @($state.operations.activeActivity).Count -ne 0) {
        $errors.Add('An Azure deployment or network write is still active.')
    }
    $writer = $state.governance.latestSuccessfulVnetWriter
    if ($null -eq $writer -or
        $writer.caller -ine $Contract.GovernanceWriterObjectId) {
        $errors.Add(
            'The latest successful VNet writer is not the pinned governance automation identity.')
    }
    $actualNsgWriters = @($state.governance.nsgCreationWriters)
    $expectedNsgWriters = @($Contract.GovernanceNsgCreationEvidence)
    if ($actualNsgWriters.Count -ne 2 -or
        @($actualNsgWriters | Where-Object {
            $actual = $_
            $expected = @($expectedNsgWriters | Where-Object {
                $_.resourceId -ieq $actual.resourceId
            })
            $expected.Count -ne 1 -or
            $actual.caller -ine $Contract.GovernanceWriterObjectId -or
            $actual.appId -ine $Contract.GovernanceWriterAppId -or
            $actual.correlationId -ine $expected[0].correlationId -or
            (Get-WestGovernanceUtcTimestamp `
                $actual.eventTimestamp).CanonicalValue -cne
                $expected[0].eventTimestamp
        }).Count -ne 0) {
        $errors.Add(
            'Governance NSG creation ownership evidence drifted.')
    }

    return [pscustomobject][ordered]@{
        Valid = $errors.Count -eq 0
        QuotaCandidateDisposition =
            $observationResult.CandidateDisposition
        QuotaDisposition = if ($errors.Count -eq 0) {
            $observationResult.Disposition
        }
        else {
            'Blocked'
        }
        Errors = @($errors)
    }
}

function Test-WestGovernanceInventoryStability {
    param(
        [Parameter(Mandatory)][object]$Before,
        [Parameter(Mandatory)][object]$After
    )

    return (
        $Before.schemaVersion -eq $After.schemaVersion -and
        $Before.workflow -ceq $After.workflow -and
        $Before.protectedStateSha256 -ceq
            $After.protectedStateSha256
    )
}

function Test-WestGovernanceFinalRecheck {
    param(
        [Parameter(Mandatory)][object]$InitialInventory,
        [Parameter(Mandatory)][object]$FinalInventory,
        [Parameter(Mandatory)][object]$FinalInventoryResult,
        [Parameter(Mandatory)][object]$LiveWhatIfResult
    )

    $errors = [System.Collections.Generic.List[string]]::new()
    if (-not $FinalInventoryResult.Valid) {
        foreach ($errorMessage in @($FinalInventoryResult.Errors)) {
            $errors.Add([string]$errorMessage)
        }
    }
    if (-not $LiveWhatIfResult.Valid) {
        foreach ($errorMessage in @($LiveWhatIfResult.Errors)) {
            $errors.Add([string]$errorMessage)
        }
    }
    if (-not (Test-WestGovernanceInventoryStability `
            $InitialInventory $FinalInventory)) {
        $errors.Add(
            'Protected inventory drifted between initial and final rechecks.')
    }
    if (@($FinalInventory.state.operations.activeDeployments).Count -ne 0 -or
        @($FinalInventory.state.operations.activeActivity).Count -ne 0) {
        $errors.Add(
            'An Azure deployment or network write appeared during final recheck.')
    }

    return [pscustomobject][ordered]@{
        Valid = $errors.Count -eq 0
        Errors = @($errors | Sort-Object -Unique)
    }
}

function Get-WestGovernanceWhatIfTuples {
    param([Parameter(Mandatory)][object]$WhatIf)

    return @(
        @($WhatIf.changes) |
            ForEach-Object {
                [pscustomobject][ordered]@{
                    resourceId = [string]$_.resourceId
                    changeType = [string]$_.changeType
                    afterJson = if (
                        [string]$_.changeType -ceq 'Create') {
                        ConvertTo-WestGovernanceCanonicalJson $_.after
                    }
                    else {
                        'null'
                    }
                }
            } |
            Sort-Object resourceId, changeType
    )
}

function Test-WestGovernancePartialResumeWhatIf {
    param(
        [Parameter(Mandatory)][object]$WhatIf,
        [Parameter(Mandatory)][object]$Contract
    )

    $errors = [System.Collections.Generic.List[string]]::new()
    $changes = @($WhatIf.changes)
    $counts = [ordered]@{
        Create = [int64]@($changes | Where-Object {
            $_.changeType -ceq 'Create'
        }).Count
        Modify = [int64]@($changes | Where-Object {
            $_.changeType -ceq 'Modify'
        }).Count
        Delete = [int64]@($changes | Where-Object {
            $_.changeType -ceq 'Delete'
        }).Count
        Ignore = [int64]@($changes | Where-Object {
            $_.changeType -ceq 'Ignore'
        }).Count
        NoChange = [int64]@($changes | Where-Object {
            $_.changeType -ceq 'NoChange'
        }).Count
        Unsupported = [int64]@($changes | Where-Object {
            $_.changeType -cnotin @(
                'Create', 'Modify', 'Delete', 'Ignore', 'NoChange')
        }).Count
    }
    if ($counts.Create -ne 9 -or
        $counts.Modify -ne 0 -or
        $counts.Delete -ne 0 -or
        $counts.Ignore -ne 25 -or
        $counts.NoChange -ne 0 -or
        $counts.Unsupported -ne 0) {
        $errors.Add(
            'What-if must contain exactly 9 Create, 25 unchanged Ignore, and no Modify/Delete/other changes.')
    }

    $expected = @($Contract.ExpectedCreateResources | Sort-Object Id)
    $createChanges = @($changes | Where-Object {
        $_.changeType -ceq 'Create'
    })
    $actualIds = @($createChanges.resourceId | Sort-Object)
    $expectedIds = @($expected.Id | Sort-Object)
    if ($createChanges.Count -ne 9 -or
        (ConvertTo-WestGovernanceCanonicalJson $actualIds) -ine
            (ConvertTo-WestGovernanceCanonicalJson $expectedIds)) {
        $errors.Add('What-if resource IDs are not the exact create allowlist.')
    }
    $ignoreChanges = @($changes | Where-Object {
        $_.changeType -ceq 'Ignore'
    })
    $ignoredIds = @($ignoreChanges.resourceId | Sort-Object)
    $expectedIgnoredIds = @($Contract.ExpectedTopLevelIds | Sort-Object)
    if ($ignoreChanges.Count -ne 25 -or
        (ConvertTo-WestGovernanceCanonicalJson $ignoredIds) -ine
            (ConvertTo-WestGovernanceCanonicalJson $expectedIgnoredIds) -or
        @($ignoreChanges | Where-Object {
            $null -ne $_.delta -or
            (ConvertTo-WestGovernanceCanonicalJson $_.before) -cne
                (ConvertTo-WestGovernanceCanonicalJson $_.after)
        }).Count -ne 0) {
        $errors.Add(
            'What-if ignored resources are not the exact unchanged live inventory.')
    }

    foreach ($expectedResource in $expected) {
        $match = @($changes | Where-Object {
            $_.resourceId -ieq $expectedResource.Id
        })
        if ($match.Count -ne 1 -or
            $match[0].changeType -cne 'Create') {
            continue
        }
        $after = $match[0].after
        if ([string]$after.id -ine $expectedResource.Id -or
            [string]$after.type -cne $expectedResource.Type -or
            [string]$after.name -cne $expectedResource.Name -or
            [string]$after.resourceGroup -cne
                $Contract.ResourceGroupName) {
            $errors.Add(
                "Create payload identity drifted: $($expectedResource.Id)")
            continue
        }
        if ($expectedResource.Type -ceq
            'Microsoft.Authorization/roleAssignments') {
            if ([string]$after.properties.principalId -cne
                    $Contract.PrincipalReference -or
                [string]$after.properties.roleDefinitionId -ine
                    $expectedResource.RoleDefinitionId) {
                $errors.Add(
                    "Role assignment payload drifted: $($expectedResource.Id)")
            }
        }
        elseif ($expectedResource.Type -ceq
            'Microsoft.Network/virtualNetworks/subnets') {
            if ([string]$after.apiVersion -cne '2024-05-01' -or
                [string]$after.properties.addressPrefix -cne
                    '10.40.0.0/26' -or
                [string]$after.properties.
                    privateEndpointNetworkPolicies -cne 'Enabled' -or
                [string]$after.properties.
                    privateLinkServiceNetworkPolicies -cne 'Enabled' -or
                @($after.properties.delegations).Count -ne 1 -or
                [string]$after.properties.delegations[0].name -cne
                    'Microsoft.Web-serverFarms' -or
                [string]$after.properties.delegations[0].properties.
                    serviceName -cne 'Microsoft.Web/serverFarms' -or
                $null -ne $after.properties.PSObject.Properties[
                    'networkSecurityGroup']) {
                $errors.Add('Integration subnet create payload drifted.')
            }
        }
        elseif ($expectedResource.Type -ceq 'Microsoft.Web/sites') {
            $expectedPlanId =
                "$($Contract.ResourceGroupId)/providers/" +
                "Microsoft.Web/serverfarms/$($Contract.HostingPlanName)"
            $expectedSubnetId =
                "$($Contract.VirtualNetworkId)/subnets/" +
                $Contract.IntegrationSubnetName
            if ([string]$after.apiVersion -cne '2024-04-01' -or
                [string]$after.location -cne $Contract.Location -or
                [string]$after.kind -cne 'functionapp' -or
                [bool]$after.properties.clientCertEnabled -ne $false -or
                [bool]$after.properties.httpsOnly -ne $true -or
                [string]$after.properties.publicNetworkAccess -cne
                    'Enabled' -or
                [string]$after.properties.serverFarmId -ine
                    $expectedPlanId -or
                [string]$after.properties.virtualNetworkSubnetId -ine
                    $expectedSubnetId -or
                [bool]$after.properties.vnetRouteAllEnabled -ne $true) {
                $errors.Add('Function App create payload drifted.')
            }
        }
        elseif ($expectedResource.Type -ceq
            'Microsoft.Web/sites/basicPublishingCredentialsPolicies') {
            if ([string]$after.apiVersion -cne '2024-04-01' -or
                [bool]$after.properties.allow -ne $false) {
                $errors.Add(
                    "Publishing policy payload drifted: $($expectedResource.Id)")
            }
        }
        elseif ($expectedResource.Type -ceq
            'Microsoft.Web/sites/config') {
            $expectedSettings = [ordered]@{
                APPLICATIONINSIGHTS_AUTHENTICATION_STRING =
                    'Authorization=AAD'
                APPLICATIONINSIGHTS_CONNECTION_STRING =
                    "[reference('$($Contract.ApplicationInsightsId)', " +
                    "'2020-02-02').ConnectionString]"
                AzureWebJobsStorage__blobServiceUri =
                    'https://stafsmbhostwus2260806.blob.core.windows.net'
                AzureWebJobsStorage__credential = 'managedidentity'
                AzureWebJobsStorage__queueServiceUri =
                    'https://stafsmbhostwus2260806.queue.core.windows.net'
                AzureWebJobsStorage__tableServiceUri =
                    'https://stafsmbhostwus2260806.table.core.windows.net'
                FUNCTIONS_EXTENSION_VERSION = '~4'
                FUNCTIONS_WORKER_RUNTIME = 'dotnet-isolated'
                TargetFilesShareUri =
                    'https://stafsmbdatawus2260806.file.core.windows.net/poc-data'
                WEBSITE_RUN_FROM_PACKAGE = '1'
                WEBSITE_USE_PLACEHOLDER_DOTNETISOLATED = '1'
            }
            if ([string]$after.apiVersion -cne '2024-04-01' -or
                (ConvertTo-WestGovernanceCanonicalJson $after.properties) -cne
                    (ConvertTo-WestGovernanceCanonicalJson (
                        [pscustomobject]$expectedSettings))) {
                $errors.Add('Function app-settings payload drifted.')
            }
        }
    }

    $tuples = Get-WestGovernanceWhatIfTuples $WhatIf
    $tupleSha256 = Get-WestGovernanceTextSha256 (
        ConvertTo-WestGovernanceCanonicalJson $tuples)
    if (-not [string]::IsNullOrWhiteSpace(
            [string]$Contract.ExpectedTupleSha256) -and
        $tupleSha256 -cne $Contract.ExpectedTupleSha256) {
        $errors.Add('What-if tuple SHA-256 does not match the pinned allowlist.')
    }

    return [pscustomobject][ordered]@{
        Valid = $errors.Count -eq 0
        Errors = @($errors)
        Counts = [pscustomobject]$counts
        Tuples = $tuples
        TupleSha256 = $tupleSha256
    }
}

function Test-WestGovernanceValidationEvidence {
    param(
        [Parameter(Mandatory)][object]$Proof,
        [Parameter(Mandatory)][object]$InventoryBefore,
        [Parameter(Mandatory)][object]$InventoryAfter,
        [Parameter(Mandatory)][object]$WhatIfEvidence,
        [Parameter(Mandatory)][hashtable]$Digests,
        [Parameter(Mandatory)][object]$Contract,
        [DateTimeOffset]$NowUtc = [DateTimeOffset]::UtcNow
    )

    $errors = [System.Collections.Generic.List[string]]::new()
    if ($Proof.schemaVersion -ne $Contract.ValidationProofSchemaVersion -or
        $Proof.workflow -cne 'azure-validate' -or
        $Proof.mode -cne $Contract.Mode -or
        $Proof.subscriptionId -cne $Contract.SubscriptionId -or
        $Proof.resourceGroupName -cne $Contract.ResourceGroupName -or
        $Proof.deploymentName -cne $Contract.DeploymentName -or
        $Proof.scope -cne 'resourceGroup' -or
        $Proof.location -cne $Contract.Location) {
        $errors.Add('Overlay validation proof identity is invalid.')
    }
    $validated = Get-WestGovernanceUtcTimestamp $Proof.validatedAtUtc
    $expires = Get-WestGovernanceUtcTimestamp $Proof.expiresAtUtc
    if (-not $validated.Valid -or -not $expires.Valid) {
        $errors.Add('Overlay validation proof timestamp is malformed.')
    }
    else {
        if ($expires.Value -ne $validated.Value.AddMinutes(
                $Contract.ValidationProofMaxAgeMinutes)) {
            $errors.Add('Overlay validation proof expiry is inconsistent.')
        }
        if ($NowUtc -gt $expires.Value) {
            $errors.Add('Overlay validation proof is stale.')
        }
        if ($NowUtc -lt $validated.Value.AddMinutes(
                -$Contract.ObservationClockSkewMinutes)) {
            $errors.Add('Overlay validation proof is from the future.')
        }
    }
    foreach ($binding in @(
        @{
            Value = $Proof.template
            Path = $Contract.TemplateRelativePath
            Digest = $Digests.Template
            Name = 'template'
        },
        @{
            Value = $Proof.parameters
            Path = $Contract.ParametersRelativePath
            Digest = $Digests.Parameters
            Name = 'parameters'
        },
        @{
            Value = $Proof.package
            Path = $Contract.PackageRelativePath
            Digest = $Digests.Package
            Name = 'package'
        }
    )) {
        if ($binding.Value.path -cne $binding.Path -or
            $binding.Value.sha256 -cne $binding.Digest -or
            $binding.Digest -cnotmatch '^[0-9A-F]{64}$') {
            $errors.Add(
                "Overlay proof $($binding.Name) binding is invalid.")
        }
    }
    foreach ($binding in @(
        @{
            Value = $Proof.inventoryBefore
            Inventory = $InventoryBefore
            Path = $Contract.InventoryBeforeRelativePath
            Digest = $Digests.InventoryBefore
            Name = 'before'
        },
        @{
            Value = $Proof.inventoryAfter
            Inventory = $InventoryAfter
            Path = $Contract.InventoryAfterRelativePath
            Digest = $Digests.InventoryAfter
            Name = 'after'
        }
    )) {
        if ($binding.Value.path -cne $binding.Path -or
            $binding.Value.sha256 -cne $binding.Digest -or
            $binding.Value.stateSha256 -cne
                $binding.Inventory.stateSha256 -or
            $binding.Value.protectedStateSha256 -cne
                $binding.Inventory.protectedStateSha256 -or
            $binding.Value.schemaVersion -ne $Contract.SchemaVersion) {
            $errors.Add(
                "Overlay proof inventory $($binding.Name) binding is invalid.")
        }
    }
    $evidenceTime = if ($validated.Valid) {
        $validated.Value
    }
    else {
        $NowUtc
    }
    $beforeResult = Test-WestGovernancePartialResumeInventory `
        $InventoryBefore $Contract $evidenceTime
    $afterResult = Test-WestGovernancePartialResumeInventory `
        $InventoryAfter $Contract $evidenceTime
    foreach ($inventoryError in @(
        $beforeResult.Errors
        $afterResult.Errors
    )) {
        $errors.Add($inventoryError)
    }
    if (-not (Test-WestGovernanceInventoryStability `
            $InventoryBefore $InventoryAfter)) {
        $errors.Add(
            'Protected inventory changed during overlay validation.')
    }
    if ($WhatIfEvidence.schemaVersion -ne
            $Contract.ValidationProofSchemaVersion -or
        $WhatIfEvidence.workflow -cne
            'west-governance-partial-resume-what-if' -or
        $WhatIfEvidence.mode -cne $Contract.Mode -or
        $WhatIfEvidence.subscriptionId -cne $Contract.SubscriptionId -or
        $WhatIfEvidence.resourceGroupName -cne
            $Contract.ResourceGroupName -or
        $WhatIfEvidence.deploymentName -cne $Contract.DeploymentName -or
        $WhatIfEvidence.scope -cne 'resourceGroup' -or
        $WhatIfEvidence.template.sha256 -cne $Digests.Template -or
        $WhatIfEvidence.parameters.sha256 -cne $Digests.Parameters -or
        $WhatIfEvidence.package.sha256 -cne $Digests.Package -or
        $Proof.whatIf.path -cne $Contract.WhatIfRelativePath -or
        $Proof.whatIf.sha256 -cne $Digests.WhatIf -or
        $Proof.whatIf.tupleSha256 -cne
            $WhatIfEvidence.tupleSha256 -or
        $Proof.whatIf.create -ne 9 -or
        $Proof.whatIf.modify -ne 0 -or
        $Proof.whatIf.delete -ne 0 -or
        $Proof.whatIf.ignore -ne 25 -or
        $Proof.whatIf.noChange -ne 0) {
        $errors.Add('Overlay what-if evidence binding is invalid.')
    }
    else {
        $whatIfResult = Test-WestGovernancePartialResumeWhatIf `
            $WhatIfEvidence.result $Contract
        foreach ($whatIfError in $whatIfResult.Errors) {
            $errors.Add($whatIfError)
        }
        if ($whatIfResult.TupleSha256 -cne
                $WhatIfEvidence.tupleSha256 -or
            $whatIfResult.TupleSha256 -cne
                $Proof.whatIf.tupleSha256) {
            $errors.Add('Overlay what-if tuple binding is invalid.')
        }
    }
    if ($Proof.armValidation.passed -ne $true -or
        $Proof.armValidation.validationLevel -cne 'Provider') {
        $errors.Add('Overlay Provider ARM validation is not proven.')
    }
    if ($Proof.quota.candidateDisposition -cne
            $afterResult.QuotaCandidateDisposition -or
        $Proof.quota.disposition -cne
            $afterResult.QuotaDisposition -or
        $Proof.quota.disposition -cnotin @(
            'PositiveKnown',
            'UnsupportedAdvisory'
        )) {
        $errors.Add('Overlay quota disposition binding is invalid.')
    }
    $valid = $errors.Count -eq 0
    if ($Proof.technicalValidationPassed -ne $valid -or
        $Proof.independentReviewRequired -ne $false -or
        $Proof.readyForDeployment -ne $valid -or
        $Proof.status -cne $(if ($valid) { 'Validated' } else {
            'Blocked'
        })) {
        $errors.Add(
            'Overlay proof status and technical readiness are inconsistent.')
    }
    return [pscustomobject][ordered]@{
        Valid = $errors.Count -eq 0
        Mode = $Contract.Mode
        QuotaCandidateDisposition =
            $afterResult.QuotaCandidateDisposition
        QuotaDisposition = if ($errors.Count -eq 0) {
            $afterResult.QuotaDisposition
        }
        else {
            'Blocked'
        }
        InventoryStateSha256 = $InventoryAfter.stateSha256
        ProtectedStateSha256 =
            $InventoryAfter.protectedStateSha256
        WhatIfTupleSha256 = $Proof.whatIf.tupleSha256
        ExpiresAtUtc = $Proof.expiresAtUtc
        Errors = @($errors)
    }
}

function Test-WestGovernancePreAttemptEvidence {
    param(
        [Parameter(Mandatory)][object]$Evidence,
        [Parameter(Mandatory)][hashtable]$Digests,
        [Parameter(Mandatory)][object]$Contract,
        [DateTimeOffset]$NowUtc = [DateTimeOffset]::UtcNow
    )

    $errors = [System.Collections.Generic.List[string]]::new()
    if ($Evidence.schemaVersion -ne $Contract.PreAttemptSchemaVersion -or
        $Evidence.workflow -cne 'west-partial-resume-pre-attempt' -or
        $Evidence.mode -cne $Contract.Mode) {
        $errors.Add('Overlay pre-attempt evidence identity is invalid.')
    }
    $started = Get-WestGovernanceUtcTimestamp $Evidence.startedAtUtc
    $completed = Get-WestGovernanceUtcTimestamp $Evidence.completedAtUtc
    $expires = Get-WestGovernanceUtcTimestamp $Evidence.expiresAtUtc
    if (-not $started.Valid -or -not $completed.Valid -or
        -not $expires.Valid) {
        $errors.Add('Overlay pre-attempt timestamp is malformed.')
    }
    else {
        if ($completed.Value -lt $started.Value -or
            $expires.Value -ne $completed.Value.AddMinutes(
                $Contract.PreAttemptMaxAgeMinutes)) {
            $errors.Add('Overlay pre-attempt timeline is inconsistent.')
        }
        if ($NowUtc -gt $expires.Value) {
            $errors.Add('Overlay pre-attempt evidence is stale.')
        }
        if ($NowUtc -lt $completed.Value.AddMinutes(
                -$Contract.ObservationClockSkewMinutes)) {
            $errors.Add('Overlay pre-attempt evidence is from the future.')
        }
    }
    foreach ($binding in @(
        @{ Actual = $Evidence.proof.sha256; Expected = $Digests.Proof },
        @{ Actual = $Evidence.template.sha256; Expected = $Digests.Template },
        @{ Actual = $Evidence.parameters.sha256; Expected = $Digests.Parameters },
        @{ Actual = $Evidence.package.sha256; Expected = $Digests.Package },
        @{ Actual = $Evidence.inventory.sha256; Expected = $Digests.Inventory },
        @{ Actual = $Evidence.whatIf.sha256; Expected = $Digests.WhatIf }
    )) {
        if ($binding.Actual -cne $binding.Expected -or
            $binding.Expected -cnotmatch '^[0-9A-F]{64}$') {
            $errors.Add('Overlay pre-attempt digest binding is invalid.')
            break
        }
    }
    if ($Evidence.inventory.path -cne
            $Contract.FinalInventoryRelativePath -or
        $Evidence.whatIf.path -cne
            $Contract.FinalWhatIfRelativePath) {
        $errors.Add(
            'Overlay pre-attempt canonical artifact paths are invalid.')
    }
    $inventoryObserved =
        Get-WestGovernanceUtcTimestamp $Evidence.inventory.observedAtUtc
    $finalStarted =
        Get-WestGovernanceUtcTimestamp $Evidence.finalRecheck.startedAtUtc
    $finalCompleted =
        Get-WestGovernanceUtcTimestamp $Evidence.finalRecheck.completedAtUtc
    if (-not $completed.Valid -or
        -not $inventoryObserved.Valid -or
        -not $finalStarted.Valid -or
        -not $finalCompleted.Valid -or
        $finalCompleted.Value -lt $finalStarted.Value -or
        $inventoryObserved.Value -lt $finalStarted.Value -or
        $inventoryObserved.Value -gt $finalCompleted.Value -or
        $finalCompleted.Value -gt $completed.Value -or
        $Evidence.finalRecheck.inventorySha256 -cne
            $Digests.Inventory -or
        $Evidence.finalRecheck.inventoryStateSha256 -cne
            $Digests.InventoryState) {
        $errors.Add(
            'Overlay final snapshot hash or timestamp binding is invalid.')
    }
    if ($Evidence.inventory.stateSha256 -cne
            $Digests.InventoryState -or
        $Evidence.inventory.protectedStateSha256 -cne
            $Digests.ProtectedState -or
        $Evidence.whatIf.tupleSha256 -cne $Digests.WhatIfTuple -or
        $Evidence.whatIf.create -ne 9 -or
        $Evidence.whatIf.modify -ne 0 -or
        $Evidence.whatIf.delete -ne 0 -or
        $Evidence.whatIf.ignore -ne 25 -or
        $Evidence.whatIf.noChange -ne 0) {
        $errors.Add('Overlay pre-attempt state or what-if binding is invalid.')
    }
    if ($Evidence.quotaCandidateDisposition -cnotin @(
            'PositiveKnown',
            'UnsupportedAdvisory'
        ) -or
        $Evidence.quotaDisposition -cne
            $Evidence.quotaCandidateDisposition -or
        $Evidence.readyForDeployment -ne $true -or
        $Evidence.exitCode -ne 0) {
        $errors.Add(
            'Overlay pre-attempt disposition and readiness are inconsistent.')
    }
    return [pscustomobject][ordered]@{
        Valid = $errors.Count -eq 0
        Errors = @($errors)
    }
}
