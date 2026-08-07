Set-StrictMode -Version Latest

function Get-WestPartialResumeContract {
    $subscriptionId = 'f941228c-d6df-4b2f-93e0-2221773d2ba1'
    $resourceGroupName = 'rg-azfuncsmb-dev-westus2'
    $resourceGroupId =
        "/subscriptions/$subscriptionId/resourceGroups/$resourceGroupName"
    $hostStorageId =
        "$resourceGroupId/providers/Microsoft.Storage/storageAccounts/" +
        'stafsmbhostwus2260806'
    $targetStorageId =
        "$resourceGroupId/providers/Microsoft.Storage/storageAccounts/" +
        'stafsmbdatawus2260806'
    $vnetId =
        "$resourceGroupId/providers/Microsoft.Network/virtualNetworks/" +
        'vnet-azfuncsmb-dev-westus2'
    return [pscustomobject][ordered]@{
        SchemaVersion = 2
        SubscriptionId = $subscriptionId
        Location = 'westus2'
        ResourceGroupName = $resourceGroupName
        ResourceGroupId = $resourceGroupId
        DeploymentName = 'windows-files-p0v4-validation'
        FunctionAppName = 'func-azfuncsmb-pcsz-wus2-260806'
        HostingPlanName = 'func-azfuncsmb-pcsz-wus2-260806-plan'
        HostStorageAccountName = 'stafsmbhostwus2260806'
        TargetStorageAccountName = 'stafsmbdatawus2260806'
        TargetShareName = 'poc-data'
        VirtualNetworkName = 'vnet-azfuncsmb-dev-westus2'
        IntegrationSubnetName = 'snet-functions-integration'
        PrivateEndpointSubnetName = 'snet-private-endpoints'
        VerifierSubnetName = 'snet-smb-verifier'
        LogAnalyticsWorkspaceName = 'log-azfuncsmb-dev-westus2'
        ApplicationInsightsName = 'appi-azfuncsmb-dev-westus2'
        LockName = 'lock-azfuncsmb-protect'
        InventoryRelativePath = '.azure\validation-inventory.json'
        WhatIfRelativePath = '.azure\validation-whatif.json'
        ExpectedPrivateEndpoints = [pscustomobject][ordered]@{
            'pe-stafsmbdatawus2260806-file' =
                [pscustomobject][ordered]@{
                    GroupId = 'file'
                    PrivateLinkServiceId = $targetStorageId
                    NicId =
                        "$resourceGroupId/providers/Microsoft.Network/" +
                        'networkInterfaces/' +
                        'pe-stafsmbdatawus2260806-file.nic.' +
                        '56583a73-2ba5-49f1-8542-0febfae5b206'
                    Zone = 'privatelink.file.core.windows.net'
                    ZoneConfigEtag =
                        'W/"1caa2475-3b9c-4a57-a9e6-19977124b2a8"'
                }
            'pe-stafsmbhostwus2260806-blob' =
                [pscustomobject][ordered]@{
                    GroupId = 'blob'
                    PrivateLinkServiceId = $hostStorageId
                    NicId =
                        "$resourceGroupId/providers/Microsoft.Network/" +
                        'networkInterfaces/' +
                        'pe-stafsmbhostwus2260806-blob.nic.' +
                        'f26eb7f7-eb06-4671-a82d-651170a40a2b'
                    Zone = 'privatelink.blob.core.windows.net'
                    ZoneConfigEtag =
                        'W/"6ea2b44e-667a-41fc-bc52-5e2c1dd4d894"'
                }
            'pe-stafsmbhostwus2260806-queue' =
                [pscustomobject][ordered]@{
                    GroupId = 'queue'
                    PrivateLinkServiceId = $hostStorageId
                    NicId =
                        "$resourceGroupId/providers/Microsoft.Network/" +
                        'networkInterfaces/' +
                        'pe-stafsmbhostwus2260806-queue.nic.' +
                        'a291c5b3-ce34-43bc-9ed8-7ffc655591cb'
                    Zone = 'privatelink.queue.core.windows.net'
                    ZoneConfigEtag =
                        'W/"6678c7bb-86f1-4406-869c-ec708cb20aae"'
                }
            'pe-stafsmbhostwus2260806-table' =
                [pscustomobject][ordered]@{
                    GroupId = 'table'
                    PrivateLinkServiceId = $hostStorageId
                    NicId =
                        "$resourceGroupId/providers/Microsoft.Network/" +
                        'networkInterfaces/' +
                        'pe-stafsmbhostwus2260806-table.nic.' +
                        '4c908d64-5862-4eac-bd6b-aa6862c1338a'
                    Zone = 'privatelink.table.core.windows.net'
                    ZoneConfigEtag =
                        'W/"6d9cb57c-8927-4616-86b0-473d12f3ca46"'
                }
        }
        ExpectedVirtualNetworkId = $vnetId
        PartialTupleSha256 =
            '59068DA3D7C0A0F1BC06FABB6B5E2F4B54266EA6FC249733EE980161474C8749'
        PartialCounts = [pscustomobject][ordered]@{
            Create = 9
            Modify = 10
            Delete = 0
            Ignore = 5
            NoChange = 18
        }
        PristineCounts = [pscustomobject][ordered]@{
            Create = 37
            Modify = 0
            Delete = 0
            Ignore = 0
            NoChange = 0
        }
    }
}

function ConvertTo-WestCanonicalValue {
    param([AllowNull()][object]$Value)

    if ($null -eq $Value) {
        return $null
    }
    if ($Value -is [System.Collections.IDictionary]) {
        $ordered = [ordered]@{}
        foreach ($key in @($Value.Keys | Sort-Object)) {
            $ordered[[string]$key] =
                ConvertTo-WestCanonicalValue $Value[$key]
        }
        return [pscustomobject]$ordered
    }
    if ($Value -is [System.Management.Automation.PSCustomObject]) {
        $ordered = [ordered]@{}
        foreach ($property in @(
            $Value.PSObject.Properties | Sort-Object Name
        )) {
            $ordered[$property.Name] =
                ConvertTo-WestCanonicalValue $property.Value
        }
        return [pscustomobject]$ordered
    }
    if ($Value -is [System.Array]) {
        $values = @($Value | ForEach-Object {
            ConvertTo-WestCanonicalValue $_
        })
        return ,$values
    }
    return $Value
}

function ConvertTo-WestCanonicalJson {
    param([AllowNull()][object]$Value)

    return ConvertTo-Json `
        -InputObject (ConvertTo-WestCanonicalValue $Value) `
        -Depth 100 `
        -Compress
}

function Get-WestTextSha256 {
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

function Invoke-WestAzJson {
    param([Parameter(Mandatory)][string[]]$Arguments)

    $output = & az @Arguments 2>$null
    if ($LASTEXITCODE -ne 0 -or
        [string]::IsNullOrWhiteSpace([string]$output)) {
        throw "Azure CLI query failed: az $($Arguments -join ' ')"
    }
    return ($output -join [Environment]::NewLine) |
        ConvertFrom-Json -Depth 100 -NoEnumerate
}

function Invoke-WestArmGet {
    param([Parameter(Mandatory)][string]$Url)

    return Invoke-WestAzJson @(
        'rest',
        '--method', 'get',
        '--url', $Url,
        '--output', 'json',
        '--only-show-errors'
    )
}

function Get-WestDeploymentInventorySnapshot {
    param(
        [Parameter(Mandatory)][object]$Contract,
        [DateTimeOffset]$ObservedAtUtc = [DateTimeOffset]::UtcNow
    )

    $existsOutput = & az group exists `
        --subscription $Contract.SubscriptionId `
        --name $Contract.ResourceGroupName `
        --only-show-errors 2>$null
    if ($LASTEXITCODE -ne 0 -or
        [string]::IsNullOrWhiteSpace([string]$existsOutput)) {
        throw 'Target resource-group existence query failed.'
    }
    $resourceGroupExists =
        [string]$existsOutput.Trim() -ceq 'true'

    if (-not $resourceGroupExists) {
        $subscriptionResourcePayload = Invoke-WestAzJson @(
            'resource', 'list',
            '--subscription', $Contract.SubscriptionId,
            '--output', 'json',
            '--only-show-errors'
        )
        $subscriptionResources = @(
            $subscriptionResourcePayload
        )
        $lockedNames = @(
            $Contract.FunctionAppName,
            $Contract.HostingPlanName,
            $Contract.HostStorageAccountName,
            $Contract.TargetStorageAccountName,
            $Contract.VirtualNetworkName,
            $Contract.LogAnalyticsWorkspaceName,
            $Contract.ApplicationInsightsName
        )
        $targetResources = @(
            $subscriptionResources |
                Where-Object {
                    $lockedNames -contains [string]$_.name -or
                    [string]$_.name -like 'pe-stafsmbhostwus2260806-*' -or
                    [string]$_.name -like 'pe-stafsmbdatawus2260806-*'
                } |
                Sort-Object id |
                ForEach-Object {
                    [pscustomobject][ordered]@{
                        id = [string]$_.id
                        name = [string]$_.name
                        type = [string]$_.type
                    }
                }
        )
        $deploymentPayload = Invoke-WestAzJson @(
            'deployment', 'sub', 'list',
            '--subscription', $Contract.SubscriptionId,
            '--output', 'json',
            '--only-show-errors'
        )
        $deployments = @(
            $deploymentPayload |
                Where-Object name -ceq $Contract.DeploymentName |
                Sort-Object id |
                ForEach-Object {
                    [pscustomobject][ordered]@{
                        id = [string]$_.id
                        name = [string]$_.name
                    }
                }
        )
        $state = [pscustomobject][ordered]@{
            mode = 'Pristine'
            resourceGroupExists = $false
            targetResources = $targetResources
            deploymentRecords = $deployments
        }
    }
    else {
        $subscriptionId = $Contract.SubscriptionId
        $resourceGroupName = $Contract.ResourceGroupName
        $base =
            "https://management.azure.com$($Contract.ResourceGroupId)/providers"
        $resourceGroup = Invoke-WestAzJson @(
            'group', 'show',
            '--subscription', $subscriptionId,
            '--name', $resourceGroupName,
            '--output', 'json',
            '--only-show-errors'
        )
        $lock = Invoke-WestAzJson @(
            'lock', 'show',
            '--subscription', $subscriptionId,
            '--resource-group', $resourceGroupName,
            '--name', $Contract.LockName,
            '--output', 'json',
            '--only-show-errors'
        )
        $topLevelPayload = Invoke-WestAzJson @(
            'resource', 'list',
            '--subscription', $subscriptionId,
            '--resource-group', $resourceGroupName,
            '--output', 'json',
            '--only-show-errors'
        )
        $topLevel = @(
            $topLevelPayload |
                Sort-Object id |
                ForEach-Object {
                    [pscustomobject][ordered]@{
                        id = [string]$_.id
                        name = [string]$_.name
                        type = [string]$_.type
                    }
                }
        )
        $vnet = Invoke-WestArmGet (
            "$base/Microsoft.Network/virtualNetworks/" +
            "$($Contract.VirtualNetworkName)?api-version=2024-05-01")
        $privateEndpointList = Invoke-WestArmGet (
            "$base/Microsoft.Network/privateEndpoints" +
            '?api-version=2024-05-01')
        $privateEndpoints = @(
            $privateEndpointList.value |
                Sort-Object id |
                ForEach-Object {
                    [pscustomobject][ordered]@{
                        id = [string]$_.id
                        name = [string]$_.name
                        provisioningState =
                            [string]$_.properties.provisioningState
                        isIPv6EnabledPrivateEndpoint =
                            [bool]$_.properties.isIPv6EnabledPrivateEndpoint
                        connectionStatus = [string]$_.properties.
                            privateLinkServiceConnections[0].properties.
                            privateLinkServiceConnectionState.status
                        connectionDescription = [string]$_.properties.
                            privateLinkServiceConnections[0].properties.
                            privateLinkServiceConnectionState.description
                        privateLinkServiceId = [string]$_.properties.
                            privateLinkServiceConnections[0].properties.
                            privateLinkServiceId
                        groupIds = @(
                            $_.properties.privateLinkServiceConnections[0].
                                properties.groupIds)
                        nicIds = @(
                            $_.properties.networkInterfaces.id |
                                Sort-Object)
                        subnetId = [string]$_.properties.subnet.id
                    }
                }
        )
        $zones = @(
            'privatelink.blob.core.windows.net',
            'privatelink.file.core.windows.net',
            'privatelink.queue.core.windows.net',
            'privatelink.table.core.windows.net'
        )
        $dnsLinks = @(
            foreach ($zone in $zones) {
                $link = Invoke-WestArmGet (
                    "$base/Microsoft.Network/privateDnsZones/$zone/" +
                    'virtualNetworkLinks/' +
                    "$($Contract.VirtualNetworkName)-link" +
                    '?api-version=2024-06-01')
                [pscustomobject][ordered]@{
                    id = [string]$link.id
                    zone = $zone
                    name = [string]$link.name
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
        $zoneGroups = @(
            foreach ($privateEndpoint in $privateEndpoints) {
                $group = Invoke-WestArmGet (
                    "$base/Microsoft.Network/privateEndpoints/" +
                    "$($privateEndpoint.name)/privateDnsZoneGroups/default" +
                    '?api-version=2024-05-01')
                [pscustomobject][ordered]@{
                    id = [string]$group.id
                    endpointName = $privateEndpoint.name
                    name = [string]$group.name
                    provisioningState =
                        [string]$group.properties.provisioningState
                    configs = @(
                        $group.properties.privateDnsZoneConfigs |
                            Sort-Object id |
                            ForEach-Object {
                                [pscustomobject][ordered]@{
                                    id = [string]$_.id
                                    name = [string]$_.name
                                    type = [string]$_.type
                                    etag = [string]$_.etag
                                    provisioningState =
                                        [string]$_.properties.provisioningState
                                    privateDnsZoneId =
                                        [string]$_.properties.privateDnsZoneId
                                    recordSetCount =
                                        [int64]@($_.properties.recordSets).Count
                                }
                            }
                    )
                }
            }
        )
        $hostStorage = Invoke-WestArmGet (
            "$base/Microsoft.Storage/storageAccounts/" +
            "$($Contract.HostStorageAccountName)?api-version=2023-05-01")
        $targetStorage = Invoke-WestArmGet (
            "$base/Microsoft.Storage/storageAccounts/" +
            "$($Contract.TargetStorageAccountName)?api-version=2023-05-01")
        $fileService = Invoke-WestArmGet (
            "$base/Microsoft.Storage/storageAccounts/" +
            "$($Contract.TargetStorageAccountName)/fileServices/default" +
            '?api-version=2023-05-01')
        $share = Invoke-WestArmGet (
            "$base/Microsoft.Storage/storageAccounts/" +
            "$($Contract.TargetStorageAccountName)/fileServices/default/" +
            "shares/$($Contract.TargetShareName)?api-version=2023-05-01")
        $applicationInsights = Invoke-WestArmGet (
            "$base/Microsoft.Insights/components/" +
            "$($Contract.ApplicationInsightsName)?api-version=2020-02-02")
        $hostingPlan = Invoke-WestArmGet (
            "$base/Microsoft.Web/serverfarms/" +
            "$($Contract.HostingPlanName)?api-version=2024-04-01")
        $enabledProtocolsProperty =
            $share.properties.PSObject.Properties['enabledProtocols']
        $flowTypeProperty =
            $applicationInsights.properties.PSObject.Properties['Flow_Type']
        $requestSourceProperty =
            $applicationInsights.properties.PSObject.Properties[
                'Request_Source']
        $rolePayload = Invoke-WestAzJson @(
            'role', 'assignment', 'list',
            '--subscription', $subscriptionId,
            '--resource-group', $resourceGroupName,
            '--output', 'json',
            '--only-show-errors'
        )
        $roleAssignments = if (@($rolePayload).Count -eq 0) {
            @()
        }
        else {
            @(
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
        }
        $state = [pscustomobject][ordered]@{
            mode = 'PartialResume'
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
                scope = $Contract.ResourceGroupId
            }
            topLevelResources = $topLevel
            virtualNetwork = [pscustomobject][ordered]@{
                id = [string]$vnet.id
                provisioningState =
                    [string]$vnet.properties.provisioningState
                privateEndpointVNetPolicies =
                    [string]$vnet.properties.privateEndpointVNetPolicies
                addressPrefixes =
                    @($vnet.properties.addressSpace.addressPrefixes)
                subnets = @(
                    $vnet.properties.subnets |
                        Sort-Object name |
                        ForEach-Object {
                            $networkSecurityGroupProperty =
                                $_.properties.PSObject.Properties[
                                    'networkSecurityGroup']
                            [pscustomobject][ordered]@{
                                id = [string]$_.id
                                name = [string]$_.name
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
                                networkSecurityGroupId = if ($null -eq
                                    $networkSecurityGroupProperty) {
                                    $null
                                }
                                else {
                                    [string]$networkSecurityGroupProperty.
                                        Value.id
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
            privateEndpoints = $privateEndpoints
            dnsLinks = @($dnsLinks | Sort-Object id)
            zoneGroups = @($zoneGroups | Sort-Object id)
            storage = @(
                foreach ($storage in @($hostStorage, $targetStorage)) {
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
                    }
                }
            )
            fileService = [pscustomobject][ordered]@{
                id = [string]$fileService.id
                name = [string]$fileService.name
            }
            share = [pscustomobject][ordered]@{
                id = [string]$share.id
                name = [string]$share.name
                accessTier = [string]$share.properties.accessTier
                enabledProtocols = if ($null -eq $enabledProtocolsProperty) {
                    $null
                }
                else {
                    $enabledProtocolsProperty.Value
                }
                shareQuota = [int64]$share.properties.shareQuota
            }
            applicationInsights = [pscustomobject][ordered]@{
                id = [string]$applicationInsights.id
                provisioningState =
                    [string]$applicationInsights.properties.provisioningState
                applicationType =
                    [string]$applicationInsights.properties.Application_Type
                disableLocalAuth =
                    [bool]$applicationInsights.properties.DisableLocalAuth
                ingestionMode =
                    [string]$applicationInsights.properties.IngestionMode
                flowType = if ($null -eq $flowTypeProperty) {
                    $null
                }
                else {
                    $flowTypeProperty.Value
                }
                requestSource = if ($null -eq $requestSourceProperty) {
                    $null
                }
                else {
                    $requestSourceProperty.Value
                }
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
            roleAssignments = $roleAssignments
        }
    }

    $stateJson = ConvertTo-WestCanonicalJson $state
    return [pscustomobject][ordered]@{
        schemaVersion = [int64]$Contract.SchemaVersion
        workflow = 'west-deployment-inventory'
        observedAtUtc = $ObservedAtUtc.ToString(
            'yyyy-MM-ddTHH:mm:ss.fffZ')
        stateSha256 = Get-WestTextSha256 $stateJson
        state = $state
    }
}

function Test-WestPartialResumeInventory {
    param(
        [Parameter(Mandatory)][object]$Inventory,
        [Parameter(Mandatory)][object]$Contract
    )

    $errors = [System.Collections.Generic.List[string]]::new()
    if ($Inventory.schemaVersion -ne $Contract.SchemaVersion -or
        $Inventory.workflow -cne 'west-deployment-inventory' -or
        $Inventory.state.mode -cne 'PartialResume') {
        $errors.Add('Inventory identity or mode is invalid.')
        return [pscustomobject]@{
            Valid = $false
            Errors = @($errors)
        }
    }
    $stateJson = ConvertTo-WestCanonicalJson $Inventory.state
    if ($Inventory.stateSha256 -cne (Get-WestTextSha256 $stateJson)) {
        $errors.Add('Inventory state hash is invalid.')
    }
    $state = $Inventory.state
    if ($state.resourceGroup.id -cne $Contract.ResourceGroupId -or
        $state.resourceGroup.location -cne $Contract.Location -or
        $state.resourceGroup.provisioningState -cne 'Succeeded') {
        $errors.Add('Resource group is not the exact succeeded target.')
    }
    $expectedLockId =
        "$($Contract.ResourceGroupId)/providers/" +
        "Microsoft.Authorization/locks/$($Contract.LockName)"
    if ($state.lock.id -ine $expectedLockId -or
        $state.lock.name -cne $Contract.LockName -or
        $state.lock.level -cne 'CanNotDelete' -or
        $state.lock.scope -ine $Contract.ResourceGroupId) {
        $errors.Add('Resource-group protection is not canonical.')
    }
    if (@($state.roleAssignments).Count -ne 0) {
        $errors.Add('Partial state contains unexpected role assignments.')
    }
    if ($state.virtualNetwork.id -ine $Contract.ExpectedVirtualNetworkId -or
        $state.virtualNetwork.provisioningState -cne 'Succeeded' -or
        $state.virtualNetwork.privateEndpointVNetPolicies -cne 'Disabled' -or
        @($state.virtualNetwork.addressPrefixes).Count -ne 1 -or
        $state.virtualNetwork.addressPrefixes[0] -cne '10.40.0.0/24') {
        $errors.Add('Virtual network state is not canonical.')
    }
    $subnets = @($state.virtualNetwork.subnets)
    if ($subnets.Count -ne 2 -or
        @($subnets | Where-Object {
            $_.name -ceq $Contract.IntegrationSubnetName
        }).Count -ne 0) {
        $errors.Add('Partial state subnet inventory is not exact.')
    }
    foreach ($expected in @(
        @{
            Name = $Contract.PrivateEndpointSubnetName
            Prefix = '10.40.0.64/27'
            PePolicy = 'Disabled'
        },
        @{
            Name = $Contract.VerifierSubnetName
            Prefix = '10.40.0.96/27'
            PePolicy = 'Enabled'
        }
    )) {
        $match = @($subnets | Where-Object name -ceq $expected.Name)
        if ($match.Count -ne 1 -or
            $match[0].provisioningState -cne 'Succeeded' -or
            $match[0].addressPrefix -cne $expected.Prefix -or
            $match[0].privateEndpointNetworkPolicies -cne
                $expected.PePolicy -or
            $match[0].privateLinkServiceNetworkPolicies -cne 'Enabled' -or
            $null -ne $match[0].networkSecurityGroupId -or
            @($match[0].delegations).Count -ne 0) {
            $errors.Add("Subnet '$($expected.Name)' state is not canonical.")
        }
    }
    $privateEndpoints = @($state.privateEndpoints)
    $expectedEndpointGroups = [ordered]@{
        "pe-$($Contract.HostStorageAccountName)-blob" = 'blob'
        "pe-$($Contract.HostStorageAccountName)-queue" = 'queue'
        "pe-$($Contract.HostStorageAccountName)-table" = 'table'
        "pe-$($Contract.TargetStorageAccountName)-file" = 'file'
    }
    if ($privateEndpoints.Count -ne 4) {
        $errors.Add('Private endpoint inventory count is not four.')
    }
    foreach ($entry in $expectedEndpointGroups.GetEnumerator()) {
        $match = @($privateEndpoints | Where-Object name -ceq $entry.Key)
        $expectedEndpoint =
            $Contract.ExpectedPrivateEndpoints.PSObject.
                Properties[$entry.Key].Value
        $expectedId =
            "$($Contract.ResourceGroupId)/providers/" +
            "Microsoft.Network/privateEndpoints/$($entry.Key)"
        $expectedSubnetId =
            "$($Contract.ExpectedVirtualNetworkId)/subnets/" +
            $Contract.PrivateEndpointSubnetName
        if ($match.Count -ne 1 -or
            $match[0].id -ine $expectedId -or
            $match[0].provisioningState -cne 'Succeeded' -or
            $match[0].isIPv6EnabledPrivateEndpoint -ne $false -or
            $match[0].connectionStatus -cne 'Approved' -or
            $match[0].connectionDescription -cne 'Auto-Approved' -or
            $match[0].privateLinkServiceId -ine
                $expectedEndpoint.PrivateLinkServiceId -or
            $match[0].subnetId -ine $expectedSubnetId -or
            @($match[0].groupIds).Count -ne 1 -or
            $match[0].groupIds[0] -cne $entry.Value -or
            @($match[0].nicIds).Count -ne 1 -or
            $match[0].nicIds[0] -ine $expectedEndpoint.NicId) {
            $errors.Add(
                "Private endpoint '$($entry.Key)' state is not canonical.")
        }
    }
    $dnsLinks = @($state.dnsLinks)
    if ($dnsLinks.Count -ne 4) {
        $errors.Add('Private DNS link state is not canonical.')
    }
    foreach ($endpointProperty in @(
        $Contract.ExpectedPrivateEndpoints.PSObject.Properties
    )) {
        $expectedEndpoint = $endpointProperty.Value
        $expectedZoneId =
            "$($Contract.ResourceGroupId)/providers/" +
            "Microsoft.Network/privateDnsZones/$($expectedEndpoint.Zone)"
        $expectedLinkId =
            "$expectedZoneId/virtualNetworkLinks/" +
            "$($Contract.VirtualNetworkName)-link"
        $match = @($dnsLinks | Where-Object {
            $_.zone -ceq $expectedEndpoint.Zone
        })
        if ($match.Count -ne 1 -or
            $match[0].id -ine $expectedLinkId -or
            $match[0].name -cne
                "$($Contract.VirtualNetworkName)-link" -or
            $match[0].provisioningState -cne 'Succeeded' -or
            $match[0].registrationEnabled -ne $false -or
            $match[0].resolutionPolicy -cne 'Default' -or
            $match[0].virtualNetworkId -ine
                $Contract.ExpectedVirtualNetworkId) {
            $errors.Add(
                "Private DNS link '$($expectedEndpoint.Zone)' is not canonical.")
        }
    }
    $zoneGroups = @($state.zoneGroups)
    if ($zoneGroups.Count -ne 4) {
        $errors.Add('Private DNS zone-group state is not canonical.')
    }
    foreach ($endpointProperty in @(
        $Contract.ExpectedPrivateEndpoints.PSObject.Properties
    )) {
        $endpointName = $endpointProperty.Name
        $expectedEndpoint = $endpointProperty.Value
        $expectedGroupId =
            "$($Contract.ResourceGroupId)/providers/" +
            "Microsoft.Network/privateEndpoints/$endpointName/" +
            'privateDnsZoneGroups/default'
        $expectedConfigId =
            "$expectedGroupId/privateDnsZoneConfigs/" +
            $expectedEndpoint.GroupId
        $expectedZoneId =
            "$($Contract.ResourceGroupId)/providers/" +
            "Microsoft.Network/privateDnsZones/$($expectedEndpoint.Zone)"
        $match = @($zoneGroups | Where-Object {
            $_.endpointName -ceq $endpointName
        })
        if ($match.Count -ne 1 -or
            $match[0].id -ine $expectedGroupId -or
            $match[0].name -cne 'default' -or
            $match[0].provisioningState -cne 'Succeeded' -or
            @($match[0].configs).Count -ne 1 -or
            $match[0].configs[0].id -ine $expectedConfigId -or
            $match[0].configs[0].name -cne
                $expectedEndpoint.GroupId -or
            $match[0].configs[0].type -cne
                'Microsoft.Network/privateEndpoints/privateDnsZoneGroups/privateDnsZoneConfigs' -or
            $match[0].configs[0].etag -cne
                $expectedEndpoint.ZoneConfigEtag -or
            $match[0].configs[0].provisioningState -cne 'Succeeded' -or
            $match[0].configs[0].privateDnsZoneId -ine
                $expectedZoneId -or
            $match[0].configs[0].recordSetCount -ne 1) {
            $errors.Add(
                "Private DNS zone group '$endpointName' is not canonical.")
        }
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
            $_.minimumTlsVersion -cne 'TLS1_2'
        }).Count -ne 0) {
        $errors.Add('Storage security state is not canonical.')
    }
    $expectedFileServiceId =
        "$($Contract.ResourceGroupId)/providers/" +
        "Microsoft.Storage/storageAccounts/" +
        "$($Contract.TargetStorageAccountName)/fileServices/default"
    $expectedShareId =
        "$expectedFileServiceId/shares/$($Contract.TargetShareName)"
    if ($state.fileService.id -ine $expectedFileServiceId -or
        $state.fileService.name -cne 'default') {
        $errors.Add('Target file service state is not canonical.')
    }
    if ($state.share.id -ine $expectedShareId -or
        $state.share.name -cne $Contract.TargetShareName -or
        $state.share.accessTier -cne 'TransactionOptimized' -or
        $null -ne $state.share.enabledProtocols -or
        $state.share.shareQuota -ne 100) {
        $errors.Add('Existing SMB-default share state is not canonical.')
    }
    $expectedApplicationInsightsId =
        "$($Contract.ResourceGroupId)/providers/" +
        "Microsoft.Insights/components/" +
        $Contract.ApplicationInsightsName
    if ($state.applicationInsights.id -ine $expectedApplicationInsightsId -or
        $state.applicationInsights.provisioningState -cne 'Succeeded' -or
        $state.applicationInsights.applicationType -cne 'web' -or
        $state.applicationInsights.disableLocalAuth -ne $true -or
        $state.applicationInsights.ingestionMode -cne 'LogAnalytics' -or
        $null -ne $state.applicationInsights.flowType -or
        $null -ne $state.applicationInsights.requestSource) {
        $errors.Add('Application Insights state is not canonical.')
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
        $errors.Add('Hosting plan state is not canonical.')
    }

    $expectedStaticIds = @(
        "$($Contract.ResourceGroupId)/providers/Microsoft.Insights/components/$($Contract.ApplicationInsightsName)",
        "$($Contract.ResourceGroupId)/providers/Microsoft.Network/privateDnsZones/privatelink.blob.core.windows.net",
        "$($Contract.ResourceGroupId)/providers/Microsoft.Network/privateDnsZones/privatelink.blob.core.windows.net/virtualNetworkLinks/$($Contract.VirtualNetworkName)-link",
        "$($Contract.ResourceGroupId)/providers/Microsoft.Network/privateDnsZones/privatelink.file.core.windows.net",
        "$($Contract.ResourceGroupId)/providers/Microsoft.Network/privateDnsZones/privatelink.file.core.windows.net/virtualNetworkLinks/$($Contract.VirtualNetworkName)-link",
        "$($Contract.ResourceGroupId)/providers/Microsoft.Network/privateDnsZones/privatelink.queue.core.windows.net",
        "$($Contract.ResourceGroupId)/providers/Microsoft.Network/privateDnsZones/privatelink.queue.core.windows.net/virtualNetworkLinks/$($Contract.VirtualNetworkName)-link",
        "$($Contract.ResourceGroupId)/providers/Microsoft.Network/privateDnsZones/privatelink.table.core.windows.net",
        "$($Contract.ResourceGroupId)/providers/Microsoft.Network/privateDnsZones/privatelink.table.core.windows.net/virtualNetworkLinks/$($Contract.VirtualNetworkName)-link",
        "$($Contract.ResourceGroupId)/providers/Microsoft.Network/privateEndpoints/pe-$($Contract.HostStorageAccountName)-blob",
        "$($Contract.ResourceGroupId)/providers/Microsoft.Network/privateEndpoints/pe-$($Contract.HostStorageAccountName)-queue",
        "$($Contract.ResourceGroupId)/providers/Microsoft.Network/privateEndpoints/pe-$($Contract.HostStorageAccountName)-table",
        "$($Contract.ResourceGroupId)/providers/Microsoft.Network/privateEndpoints/pe-$($Contract.TargetStorageAccountName)-file",
        "$($Contract.ResourceGroupId)/providers/Microsoft.Network/virtualNetworks/$($Contract.VirtualNetworkName)",
        "$($Contract.ResourceGroupId)/providers/Microsoft.OperationalInsights/workspaces/$($Contract.LogAnalyticsWorkspaceName)",
        "$($Contract.ResourceGroupId)/providers/Microsoft.Storage/storageAccounts/$($Contract.HostStorageAccountName)",
        "$($Contract.ResourceGroupId)/providers/Microsoft.Storage/storageAccounts/$($Contract.TargetStorageAccountName)",
        "$($Contract.ResourceGroupId)/providers/Microsoft.Web/serverFarms/$($Contract.HostingPlanName)",
        "$($Contract.ResourceGroupId)/providers/microsoft.insights/actiongroups/Application Insights Smart Detection"
    )
    $expectedNicIds = @(
        $Contract.ExpectedPrivateEndpoints.PSObject.Properties |
            ForEach-Object { $_.Value.NicId }
    )
    $expectedIds = @($expectedStaticIds + $expectedNicIds) | Sort-Object
    $actualIds = @($state.topLevelResources.id | Sort-Object)
    $expectedIdSet = [Collections.Generic.HashSet[string]]::new(
        [StringComparer]::OrdinalIgnoreCase)
    foreach ($expectedId in $expectedIds) {
        [void]$expectedIdSet.Add($expectedId)
    }
    if ($actualIds.Count -ne 23 -or
        $expectedIdSet.Count -ne 23 -or
        @($actualIds | Where-Object {
            -not $expectedIdSet.Contains([string]$_)
        }).Count -ne 0) {
        $errors.Add('Top-level partial inventory is not the exact 22 project resources plus Smart Detection.')
    }

    return [pscustomobject]@{
        Valid = $errors.Count -eq 0
        Errors = @($errors)
    }
}

function Test-WestPristineInventory {
    param(
        [Parameter(Mandatory)][object]$Inventory,
        [Parameter(Mandatory)][object]$Contract
    )

    $valid = (
        $Inventory.schemaVersion -eq $Contract.SchemaVersion -and
        $Inventory.workflow -ceq 'west-deployment-inventory' -and
        $Inventory.state.mode -ceq 'Pristine' -and
        $Inventory.state.resourceGroupExists -eq $false -and
        @($Inventory.state.targetResources).Count -eq 0 -and
        @($Inventory.state.deploymentRecords).Count -eq 0 -and
        $Inventory.stateSha256 -ceq (
            Get-WestTextSha256 (
                ConvertTo-WestCanonicalJson $Inventory.state))
    )
    return [pscustomobject]@{
        Valid = $valid
        Errors = if ($valid) { @() } else {
            @('Pristine inventory is not exact.')
        }
    }
}

function New-WestWhatIfTuple {
    param(
        [Parameter(Mandatory)][string]$ResourceId,
        [Parameter(Mandatory)][string]$ChangeType,
        [string]$Path = '',
        [string]$PropertyChangeType = '',
        [AllowNull()][object]$Before = $null,
        [AllowNull()][object]$After = $null
    )

    return [pscustomobject][ordered]@{
        resourceId = $ResourceId
        changeType = $ChangeType
        path = $Path
        propertyChangeType = $PropertyChangeType
        beforeJson = ConvertTo-WestCanonicalJson $Before
        afterJson = ConvertTo-WestCanonicalJson $After
    }
}

function ConvertTo-WestWhatIfTuples {
    param([Parameter(Mandatory)][object]$WhatIf)

    $tuples = [System.Collections.Generic.List[object]]::new()
    function Add-DeltaTuples {
        param(
            [Parameter(Mandatory)][string]$ResourceId,
            [Parameter(Mandatory)][string]$ChangeType,
            [AllowNull()][object[]]$Deltas,
            [string]$ParentPath = ''
        )
        foreach ($delta in @($Deltas)) {
            if ($null -eq $delta) {
                continue
            }
            $path = [string]$delta.path
            if (-not [string]::IsNullOrEmpty($ParentPath) -and
                -not [string]::IsNullOrEmpty($path)) {
                if ($path -match '^\d+$') {
                    $resolvedPath = "$ParentPath[$path]"
                }
                else {
                    $resolvedPath = "$ParentPath.$path"
                }
            }
            elseif ([string]::IsNullOrEmpty($path)) {
                $resolvedPath = $ParentPath
            }
            else {
                $resolvedPath = $path
            }
            $tuples.Add((New-WestWhatIfTuple `
                -ResourceId $ResourceId `
                -ChangeType $ChangeType `
                -Path $resolvedPath `
                -PropertyChangeType ([string]$delta.propertyChangeType) `
                -Before $delta.before `
                -After $delta.after))
            if ($null -ne $delta.children) {
                Add-DeltaTuples `
                    -ResourceId $ResourceId `
                    -ChangeType $ChangeType `
                    -Deltas @($delta.children) `
                    -ParentPath $resolvedPath
            }
        }
    }

    foreach ($change in @($WhatIf.changes)) {
        $resourceId = [string]$change.resourceId
        $changeType = [string]$change.changeType
        $rootBefore = $null
        $rootAfter = $null
        if ($changeType -cin @('Create', 'Delete')) {
            $beforeProperty = $change.PSObject.Properties['before']
            $afterProperty = $change.PSObject.Properties['after']
            if ($null -ne $beforeProperty) {
                $rootBefore = $beforeProperty.Value
            }
            if ($null -ne $afterProperty) {
                $rootAfter = $afterProperty.Value
            }
        }
        $tuples.Add((New-WestWhatIfTuple `
            -ResourceId $resourceId `
            -ChangeType $changeType `
            -Before $rootBefore `
            -After $rootAfter))
        if ($null -ne $change.delta) {
            Add-DeltaTuples `
                -ResourceId $resourceId `
                -ChangeType $changeType `
                -Deltas @($change.delta)
        }
    }
    return @(
        $tuples |
            Sort-Object resourceId, path, propertyChangeType,
                changeType, beforeJson, afterJson
    )
}

function Get-WestWhatIfCounts {
    param([Parameter(Mandatory)][object]$WhatIf)

    $changes = @($WhatIf.changes)
    return [pscustomobject][ordered]@{
        Create = [int64]@(
            $changes | Where-Object changeType -ceq 'Create').Count
        Modify = [int64]@(
            $changes | Where-Object changeType -ceq 'Modify').Count
        Delete = [int64]@(
            $changes | Where-Object changeType -ceq 'Delete').Count
        Ignore = [int64]@(
            $changes | Where-Object changeType -ceq 'Ignore').Count
        NoChange = [int64]@(
            $changes | Where-Object changeType -ceq 'NoChange').Count
    }
}

function Get-WestPartialCreatePayloads {
    param([Parameter(Mandatory)][object]$Contract)

    $rg = $Contract.ResourceGroupId
    $functionId =
        "$rg/providers/Microsoft.Web/sites/$($Contract.FunctionAppName)"
    $principalReference =
        "[reference('$functionId', '2024-04-01', " +
        "'full').identity.principalId]"
    $roleDefinitionBase =
        "/subscriptions/$($Contract.SubscriptionId)/providers/" +
        'Microsoft.Authorization/roleDefinitions'
    $payloads = [ordered]@{}

    function Add-RolePayload {
        param(
            [Parameter(Mandatory)][string]$Id,
            [Parameter(Mandatory)][string]$RoleDefinitionId
        )
        $payloads[$Id] = [pscustomobject][ordered]@{
            apiVersion = '2022-04-01'
            id = $Id
            name = $Id.Substring($Id.LastIndexOf('/') + 1)
            properties = [pscustomobject][ordered]@{
                principalId = $principalReference
                roleDefinitionId =
                    "$roleDefinitionBase/$RoleDefinitionId"
            }
            resourceGroup = $Contract.ResourceGroupName
            type = 'Microsoft.Authorization/roleAssignments'
        }
    }

    $applicationInsightsRoleId =
        "$rg/providers/Microsoft.Insights/components/" +
        "$($Contract.ApplicationInsightsName)/providers/" +
        'Microsoft.Authorization/roleAssignments/' +
        '065cf002-4b94-56bf-8a5c-2161fecc78e0'
    Add-RolePayload `
        $applicationInsightsRoleId `
        '3913510d-42f4-4e42-8a64-420c390055eb'

    $integrationSubnetId =
        "$($Contract.ExpectedVirtualNetworkId)/subnets/" +
        $Contract.IntegrationSubnetName
    $payloads[$integrationSubnetId] = [pscustomobject][ordered]@{
        apiVersion = '2024-05-01'
        id = $integrationSubnetId
        name = $Contract.IntegrationSubnetName
        properties = [pscustomobject][ordered]@{
            addressPrefix = '10.40.0.0/26'
            delegations = @(
                [pscustomobject][ordered]@{
                    name = 'Microsoft.Web-serverFarms'
                    properties = [pscustomobject][ordered]@{
                        serviceName = 'Microsoft.Web/serverFarms'
                    }
                }
            )
            privateEndpointNetworkPolicies = 'Enabled'
            privateLinkServiceNetworkPolicies = 'Enabled'
        }
        resourceGroup = $Contract.ResourceGroupName
        type = 'Microsoft.Network/virtualNetworks/subnets'
    }

    $targetShareRoleId =
        "$rg/providers/Microsoft.Storage/storageAccounts/" +
        "$($Contract.TargetStorageAccountName)/fileServices/default/" +
        "fileshares/$($Contract.TargetShareName)/providers/" +
        'Microsoft.Authorization/roleAssignments/' +
        '0e9fc1c4-49d8-511e-9bf1-51159e341aba'
    Add-RolePayload `
        $targetShareRoleId `
        '69566ab7-960f-475b-8e7c-b3118f30c6bd'

    $hostBlobRoleId =
        "$rg/providers/Microsoft.Storage/storageAccounts/" +
        "$($Contract.HostStorageAccountName)/providers/" +
        'Microsoft.Authorization/roleAssignments/' +
        'ba199000-6130-5450-8172-eab8bf9b201c'
    Add-RolePayload `
        $hostBlobRoleId `
        '0a9a7e1f-b9d0-4cc4-a60d-0319b160aaa3'

    $hostTableRoleId =
        "$rg/providers/Microsoft.Storage/storageAccounts/" +
        "$($Contract.HostStorageAccountName)/providers/" +
        'Microsoft.Authorization/roleAssignments/' +
        'e6bde2d1-a279-5a82-8b40-46d5814d61eb'
    Add-RolePayload `
        $hostTableRoleId `
        'b7e6dc6d-f1e8-4753-8033-0f276bb0955b'

    $payloads[$functionId] = [pscustomobject][ordered]@{
        apiVersion = '2024-04-01'
        id = $functionId
        identity = '*******'
        kind = 'functionapp'
        location = $Contract.Location
        name = $Contract.FunctionAppName
        properties = [pscustomobject][ordered]@{
            clientCertEnabled = $false
            httpsOnly = $true
            publicNetworkAccess = 'Enabled'
            serverFarmId =
                "$rg/providers/Microsoft.Web/serverfarms/" +
                $Contract.HostingPlanName
            siteConfig = '*******'
            virtualNetworkSubnetId = $integrationSubnetId
            vnetRouteAllEnabled = $true
        }
        resourceGroup = $Contract.ResourceGroupName
        type = 'Microsoft.Web/sites'
    }

    foreach ($policyName in @('ftp', 'scm')) {
        $policyId =
            "$functionId/basicPublishingCredentialsPolicies/$policyName"
        $payloads[$policyId] = [pscustomobject][ordered]@{
            apiVersion = '2024-04-01'
            id = $policyId
            name = $policyName
            properties = [pscustomobject][ordered]@{
                allow = $false
            }
            resourceGroup = $Contract.ResourceGroupName
            type =
                'Microsoft.Web/sites/basicPublishingCredentialsPolicies'
        }
    }

    $appSettingsId = "$functionId/config/appsettings"
    $applicationInsightsId =
        "$rg/providers/Microsoft.Insights/components/" +
        $Contract.ApplicationInsightsName
    $payloads[$appSettingsId] = [pscustomobject][ordered]@{
        apiVersion = '2024-04-01'
        id = $appSettingsId
        name = 'appsettings'
        properties = [pscustomobject][ordered]@{
            APPLICATIONINSIGHTS_AUTHENTICATION_STRING =
                'Authorization=AAD'
            APPLICATIONINSIGHTS_CONNECTION_STRING =
                "[reference('$applicationInsightsId', " +
                "'2020-02-02').ConnectionString]"
            AzureWebJobsStorage__blobServiceUri =
                "https://$($Contract.HostStorageAccountName)." +
                'blob.core.windows.net'
            AzureWebJobsStorage__credential = 'managedidentity'
            AzureWebJobsStorage__queueServiceUri =
                "https://$($Contract.HostStorageAccountName)." +
                'queue.core.windows.net'
            AzureWebJobsStorage__tableServiceUri =
                "https://$($Contract.HostStorageAccountName)." +
                'table.core.windows.net'
            FUNCTIONS_EXTENSION_VERSION = '~4'
            FUNCTIONS_WORKER_RUNTIME = 'dotnet-isolated'
            TargetFilesShareUri =
                "https://$($Contract.TargetStorageAccountName)." +
                "file.core.windows.net/$($Contract.TargetShareName)"
            WEBSITE_RUN_FROM_PACKAGE = '1'
            WEBSITE_USE_PLACEHOLDER_DOTNETISOLATED = '1'
        }
        resourceGroup = $Contract.ResourceGroupName
        type = 'Microsoft.Web/sites/config'
    }

    return [pscustomobject]$payloads
}

function Get-WestPartialExpectedTuples {
    param(
        [Parameter(Mandatory)][object]$Inventory,
        [Parameter(Mandatory)][object]$Contract
    )

    $rg = $Contract.ResourceGroupId
    $ids = [ordered]@{
        ResourceGroup = $rg
        Lock = "$rg/providers/Microsoft.Authorization/locks/$($Contract.LockName)"
        AppInsights = "$rg/providers/Microsoft.Insights/components/$($Contract.ApplicationInsightsName)"
        AppInsightsRole = "$rg/providers/Microsoft.Insights/components/$($Contract.ApplicationInsightsName)/providers/Microsoft.Authorization/roleAssignments/065cf002-4b94-56bf-8a5c-2161fecc78e0"
        VNet = "$rg/providers/Microsoft.Network/virtualNetworks/$($Contract.VirtualNetworkName)"
        IntegrationSubnet = "$rg/providers/Microsoft.Network/virtualNetworks/$($Contract.VirtualNetworkName)/subnets/$($Contract.IntegrationSubnetName)"
        PrivateEndpointSubnet = "$rg/providers/Microsoft.Network/virtualNetworks/$($Contract.VirtualNetworkName)/subnets/$($Contract.PrivateEndpointSubnetName)"
        VerifierSubnet = "$rg/providers/Microsoft.Network/virtualNetworks/$($Contract.VirtualNetworkName)/subnets/$($Contract.VerifierSubnetName)"
        LogAnalytics = "$rg/providers/Microsoft.OperationalInsights/workspaces/$($Contract.LogAnalyticsWorkspaceName)"
        HostStorage = "$rg/providers/Microsoft.Storage/storageAccounts/$($Contract.HostStorageAccountName)"
        TargetStorage = "$rg/providers/Microsoft.Storage/storageAccounts/$($Contract.TargetStorageAccountName)"
        FileService = "$rg/providers/Microsoft.Storage/storageAccounts/$($Contract.TargetStorageAccountName)/fileServices/default"
        Share = "$rg/providers/Microsoft.Storage/storageAccounts/$($Contract.TargetStorageAccountName)/fileServices/default/shares/$($Contract.TargetShareName)"
        ShareRole = "$rg/providers/Microsoft.Storage/storageAccounts/$($Contract.TargetStorageAccountName)/fileServices/default/fileshares/$($Contract.TargetShareName)/providers/Microsoft.Authorization/roleAssignments/0e9fc1c4-49d8-511e-9bf1-51159e341aba"
        HostBlobRole = "$rg/providers/Microsoft.Storage/storageAccounts/$($Contract.HostStorageAccountName)/providers/Microsoft.Authorization/roleAssignments/ba199000-6130-5450-8172-eab8bf9b201c"
        HostTableRole = "$rg/providers/Microsoft.Storage/storageAccounts/$($Contract.HostStorageAccountName)/providers/Microsoft.Authorization/roleAssignments/e6bde2d1-a279-5a82-8b40-46d5814d61eb"
        Plan = "$rg/providers/Microsoft.Web/serverfarms/$($Contract.HostingPlanName)"
        Function = "$rg/providers/Microsoft.Web/sites/$($Contract.FunctionAppName)"
        FtpPolicy = "$rg/providers/Microsoft.Web/sites/$($Contract.FunctionAppName)/basicPublishingCredentialsPolicies/ftp"
        ScmPolicy = "$rg/providers/Microsoft.Web/sites/$($Contract.FunctionAppName)/basicPublishingCredentialsPolicies/scm"
        AppSettings = "$rg/providers/Microsoft.Web/sites/$($Contract.FunctionAppName)/config/appsettings"
        SmartDetection = "$rg/providers/microsoft.insights/actiongroups/Application Insights Smart Detection"
    }
    $tuples = [System.Collections.Generic.List[object]]::new()
    $createPayloads = Get-WestPartialCreatePayloads $Contract
    foreach ($resourceId in @(
        $createPayloads.PSObject.Properties.Name | Sort-Object
    )) {
        $tuples.Add((New-WestWhatIfTuple `
            -ResourceId $resourceId `
            -ChangeType 'Create' `
            -Before $null `
            -After $createPayloads.PSObject.Properties[$resourceId].Value))
    }
    foreach ($resourceId in @(
        $ids.ResourceGroup,
        $ids.Lock,
        $ids.LogAnalytics,
        $ids.HostStorage,
        $ids.TargetStorage,
        $ids.FileService,
        $ids.Share,
        $ids.Plan,
        $ids.PrivateEndpointSubnet,
        $ids.VerifierSubnet
    )) {
        $tuples.Add((New-WestWhatIfTuple $resourceId 'NoChange'))
    }
    $tuples.Add((New-WestWhatIfTuple `
        $ids.LogAnalytics 'NoChange' `
        'properties.features' 'NoEffect' $null `
        ([pscustomobject][ordered]@{
            enableLogAccessUsingOnlyResourcePermissions = $true
        })))
    $tuples.Add((New-WestWhatIfTuple `
        $ids.Plan 'NoChange' `
        'sku.tier' 'NoEffect' $null 'PremiumV4'))
    foreach ($link in @($Inventory.state.dnsLinks)) {
        $zoneId = $link.id.Substring(
            0,
            $link.id.LastIndexOf(
                '/virtualNetworkLinks/',
                [StringComparison]::OrdinalIgnoreCase))
        $tuples.Add((New-WestWhatIfTuple $zoneId 'NoChange'))
        $tuples.Add((New-WestWhatIfTuple $link.id 'NoChange'))
    }
    $tuples.Add((New-WestWhatIfTuple $ids.AppInsights 'Modify'))
    $tuples.Add((New-WestWhatIfTuple `
        $ids.AppInsights 'Modify' `
        'properties.Flow_Type' 'Create' $null 'Bluefield'))
    $tuples.Add((New-WestWhatIfTuple `
        $ids.AppInsights 'Modify' `
        'properties.Request_Source' 'Create' $null 'rest'))

    foreach ($privateEndpoint in @($Inventory.state.privateEndpoints)) {
        $tuples.Add((New-WestWhatIfTuple $privateEndpoint.id 'Modify'))
        $tuples.Add((New-WestWhatIfTuple `
            $privateEndpoint.id 'Modify' `
            'properties.isIPv6EnabledPrivateEndpoint' `
            'Delete' $false $null))
        $tuples.Add((New-WestWhatIfTuple `
            $privateEndpoint.id 'Modify' `
            'properties.privateLinkServiceConnections[0].properties.privateLinkServiceConnectionState' `
            'NoEffect' `
            $null `
            ([pscustomobject][ordered]@{
                actionsRequired = 'None'
                description = 'Approved by the infrastructure deployment.'
                status = 'Approved'
            })))
        foreach ($nicId in @($privateEndpoint.nicIds)) {
            $tuples.Add((New-WestWhatIfTuple $nicId 'Ignore'))
        }
    }
    $tuples.Add((New-WestWhatIfTuple $ids.SmartDetection 'Ignore'))

    foreach ($zoneGroup in @($Inventory.state.zoneGroups)) {
        $tuples.Add((New-WestWhatIfTuple $zoneGroup.id 'Modify'))
        $tuples.Add((New-WestWhatIfTuple `
            $zoneGroup.id 'Modify' `
            'properties.privateDnsZoneConfigs' 'Array'))
        $tuples.Add((New-WestWhatIfTuple `
            $zoneGroup.id 'Modify' `
            'properties.privateDnsZoneConfigs[0]' 'Modify'))
        $config = $zoneGroup.configs[0]
        foreach ($property in @(
            @{
                Path = 'etag'
                Value = $config.etag
            },
            @{
                Path = 'id'
                Value = $config.id
            },
            @{
                Path = 'properties.provisioningState'
                Value = $config.provisioningState
            },
            @{
                Path = 'type'
                Value = $config.type
            }
        )) {
            $tuples.Add((New-WestWhatIfTuple `
                $zoneGroup.id 'Modify' `
                "properties.privateDnsZoneConfigs[0].$($property.Path)" `
                'Delete' $property.Value $null))
        }
    }

    $tuples.Add((New-WestWhatIfTuple $ids.VNet 'Modify'))
    $tuples.Add((New-WestWhatIfTuple `
        $ids.VNet 'Modify' 'properties.subnets' 'Array'))
    $tuples.Add((New-WestWhatIfTuple `
        $ids.VNet 'Modify' 'properties.subnets[0]' 'Create' `
        $null `
        ([pscustomobject][ordered]@{
            name = $Contract.IntegrationSubnetName
            properties = [pscustomobject][ordered]@{
                addressPrefix = '10.40.0.0/26'
                delegations = @(
                    [pscustomobject][ordered]@{
                        name = 'Microsoft.Web-serverFarms'
                        properties = [pscustomobject][ordered]@{
                            serviceName = 'Microsoft.Web/serverFarms'
                        }
                    }
                )
                privateEndpointNetworkPolicies = 'Enabled'
                privateLinkServiceNetworkPolicies = 'Enabled'
            }
        })))
    foreach ($index in 0..2) {
        $tuples.Add((New-WestWhatIfTuple `
            $ids.VNet 'Modify' "properties.subnets[$index].type" `
            'NoEffect' $null `
            'Microsoft.Network/virtualNetworks/subnets'))
    }
    return @(
        $tuples |
            Sort-Object resourceId, path, propertyChangeType,
                changeType, beforeJson, afterJson
    )
}

function Test-WestPartialResumeWhatIf {
    param(
        [Parameter(Mandatory)][object]$WhatIf,
        [Parameter(Mandatory)][object]$Inventory,
        [Parameter(Mandatory)][object]$Contract
    )

    $errors = [System.Collections.Generic.List[string]]::new()
    if ($WhatIf.status -cne 'Succeeded' -or
        $WhatIf.changes -isnot [System.Array]) {
        $errors.Add('Full what-if did not succeed with a changes array.')
    }
    $counts = Get-WestWhatIfCounts $WhatIf
    foreach ($name in @('Create', 'Modify', 'Delete', 'Ignore', 'NoChange')) {
        if ($counts.$name -ne $Contract.PartialCounts.$name) {
            $errors.Add("Partial what-if $name count is not canonical.")
        }
    }
    if (@($WhatIf.changes | Where-Object {
        $unsupportedProperty = $_.PSObject.Properties['unsupported']
        $unsupportedReasonProperty =
            $_.PSObject.Properties['unsupportedReason']
        $_.changeType -ceq 'Delete' -or
        ($null -ne $unsupportedProperty -and
         $unsupportedProperty.Value -eq $true) -or
        ($null -ne $unsupportedReasonProperty -and
         -not [string]::IsNullOrWhiteSpace(
            [string]$unsupportedReasonProperty.Value))
    }).Count -ne 0) {
        $errors.Add('Partial what-if contains a delete or unsupported change.')
    }
    $actualTuples = @(ConvertTo-WestWhatIfTuples $WhatIf)
    $expectedTuples = @(
        Get-WestPartialExpectedTuples $Inventory $Contract)
    $expectedTupleSha256 = Get-WestTextSha256 (
        ConvertTo-WestCanonicalJson $expectedTuples)
    if ($expectedTupleSha256 -cne $Contract.PartialTupleSha256) {
        $errors.Add('Partial what-if allowlist definition is not canonical.')
    }
    if ((ConvertTo-WestCanonicalJson $actualTuples) -cne
        (ConvertTo-WestCanonicalJson $expectedTuples)) {
        $errors.Add('Partial what-if tuple set is not the exact allowlist.')
    }
    return [pscustomobject]@{
        Valid = $errors.Count -eq 0
        Counts = $counts
        Tuples = $actualTuples
        TupleSha256 = Get-WestTextSha256 (
            ConvertTo-WestCanonicalJson $actualTuples)
        Errors = @($errors)
    }
}

function Test-WestPristineWhatIf {
    param(
        [Parameter(Mandatory)][object]$WhatIf,
        [Parameter(Mandatory)][object]$Contract
    )

    $errors = [System.Collections.Generic.List[string]]::new()
    if ($WhatIf.status -cne 'Succeeded' -or
        $WhatIf.changes -isnot [System.Array]) {
        $errors.Add('Full what-if did not succeed with a changes array.')
    }
    $counts = Get-WestWhatIfCounts $WhatIf
    foreach ($name in @('Create', 'Modify', 'Delete', 'Ignore', 'NoChange')) {
        if ($counts.$name -ne $Contract.PristineCounts.$name) {
            $errors.Add("Pristine what-if $name count is not canonical.")
        }
    }
    $changes = @($WhatIf.changes)
    $ids = [Collections.Generic.HashSet[string]]::new(
        [StringComparer]::OrdinalIgnoreCase)
    foreach ($change in $changes) {
        $id = [string]$change.resourceId
        $unsupportedReason =
            $change.PSObject.Properties['unsupportedReason']
        if ($change.changeType -cne 'Create' -or
            [string]::IsNullOrWhiteSpace($id) -or
            -not $ids.Add($id) -or
            ($null -ne $unsupportedReason -and
             -not [string]::IsNullOrWhiteSpace(
                [string]$unsupportedReason.Value)) -or
            ($id -cne $Contract.ResourceGroupId -and
             -not $id.StartsWith(
                 "$($Contract.ResourceGroupId)/providers/",
                 [StringComparison]::OrdinalIgnoreCase))) {
            $errors.Add('Pristine what-if contains an unsafe resource change.')
            break
        }
    }
    $tuples = @(ConvertTo-WestWhatIfTuples $WhatIf)
    return [pscustomobject]@{
        Valid = $errors.Count -eq 0
        Counts = $counts
        Tuples = $tuples
        TupleSha256 = Get-WestTextSha256 (
            ConvertTo-WestCanonicalJson $tuples)
        Errors = @($errors)
    }
}
