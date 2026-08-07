[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Split-Path $PSScriptRoot -Parent),
    [Parameter(Mandatory)][string]$CompiledPartialResumeTemplatePath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$failures = [System.Collections.Generic.List[string]]::new()
$passes = [System.Collections.Generic.List[string]]::new()

. (Join-Path $RepositoryRoot `
    'scripts\WestGovernancePartialResumeContract.ps1')

function Test-Contract {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][bool]$Condition,
        [string]$Detail = ''
    )

    if ($Condition) {
        $passes.Add($Name)
    }
    else {
        $failures.Add($(if ($Detail) {
            "$Name — $Detail"
        }
        else {
            $Name
        }))
    }
}

function Copy-TestObject {
    param([Parameter(Mandatory)][object]$Value)

    return $Value |
        ConvertTo-Json -Depth 100 |
        ConvertFrom-Json -Depth 100 -NoEnumerate
}

function Set-TestInventoryHash {
    param([Parameter(Mandatory)][object]$Inventory)

    $Inventory.stateSha256 = Get-WestGovernanceTextSha256 (
        ConvertTo-WestGovernanceCanonicalJson $Inventory.state)
    $protectedState = [pscustomobject][ordered]@{}
    foreach ($property in $Inventory.state.PSObject.Properties) {
        if ($property.Name -cne 'observations') {
            $protectedState | Add-Member `
                -NotePropertyName $property.Name `
                -NotePropertyValue $property.Value
        }
    }
    $Inventory | Add-Member -Force `
        -NotePropertyName protectedStateSha256 `
        -NotePropertyValue (
            Get-WestGovernanceTextSha256 (
                ConvertTo-WestGovernanceCanonicalJson $protectedState))
    return $Inventory
}

function Get-PassingInventory {
    $path = Join-Path $RepositoryRoot `
        '.azure\partial-resume-inventory-before.json'
    $inventory = Get-Content -LiteralPath $path -Raw |
        ConvertFrom-Json -Depth 100 -NoEnumerate
    $inventory.schemaVersion = [int64]$contract.SchemaVersion
    foreach ($nsg in $inventory.state.governanceNsgs) {
        $nsg | Add-Member -Force -NotePropertyName subnetIds `
            -NotePropertyValue @(
                if ($nsg.id -ieq $contract.PrivateEndpointNsgId) {
                    "$($contract.VirtualNetworkId)/subnets/" +
                        $contract.PrivateEndpointSubnetName
                }
                else {
                    "$($contract.VirtualNetworkId)/subnets/" +
                        $contract.VerifierSubnetName
                }
            )
        $nsg | Add-Member -Force -NotePropertyName securityRules `
            -NotePropertyValue @()
        $nsg | Add-Member -Force -NotePropertyName defaultSecurityRules `
            -NotePropertyValue (Copy-TestObject `
                $contract.ExpectedDefaultNsgRules)
    }
    foreach ($storage in $inventory.state.storage) {
        $storage | Add-Member -Force -NotePropertyName networkAcls `
            -NotePropertyValue ([pscustomobject][ordered]@{
                bypass = 'None'
                defaultAction = 'Deny'
                ipRules = @()
                ipv6Rules = @()
                virtualNetworkRules = @()
                resourceAccessRules = @()
            })
    }
    $now = [DateTimeOffset]::UtcNow
    $inventory.state | Add-Member -Force `
        -NotePropertyName observations `
        -NotePropertyValue ([pscustomobject][ordered]@{
            startedAtUtc = $now.AddSeconds(-5).ToString(
                'yyyy-MM-ddTHH:mm:ss.fffZ')
            completedAtUtc = $now.ToString(
                'yyyy-MM-ddTHH:mm:ss.fffZ')
            expiresAtUtc = $now.AddMinutes(
                $contract.ObservationMaxAgeMinutes).ToString(
                    'yyyy-MM-ddTHH:mm:ss.fffZ')
            sku = [pscustomobject][ordered]@{
                querySucceeded = $true
                observedAtUtc = $now.AddSeconds(-4).ToString(
                    'yyyy-MM-ddTHH:mm:ss.fffZ')
                locations = @('West US 2')
            }
            microsoftWebUsage = [pscustomobject][ordered]@{
                querySucceeded = $true
                observedAtUtc = $now.AddSeconds(-3).ToString(
                    'yyyy-MM-ddTHH:mm:ss.fffZ')
                value = @([pscustomobject][ordered]@{
                    name = [pscustomobject][ordered]@{
                        value = '*'
                        localizedValue = 'Total Regional VMs'
                    }
                    currentValue = [int64]0
                    limit = [int64]0
                    unit = 'Instances'
                })
            }
            microsoftWebQuotaDiagnosis =
                [pscustomobject][ordered]@{
                    querySucceeded = $true
                    observedAtUtc = $now.AddSeconds(-2).ToString(
                        'yyyy-MM-ddTHH:mm:ss.fffZ')
                    value = @([pscustomobject][ordered]@{
                        type = 'Microsoft.Quota/Quotas'
                        name = '*'
                        properties = [pscustomobject][ordered]@{
                            name = [pscustomobject][ordered]@{
                                value = '*'
                                localizedValue =
                                    'Total Regional VMs'
                            }
                            unit = 'Instances'
                            limit = [pscustomobject][ordered]@{
                                value = [int64]0
                            }
                            isQuotaApplicable = $false
                        }
                    })
                }
            computeQuotaLimit = [pscustomobject][ordered]@{
                querySucceeded = $true
                observedAtUtc = $now.AddSeconds(-1).ToString(
                    'yyyy-MM-ddTHH:mm:ss.fffZ')
                value = @([pscustomobject][ordered]@{
                    type = 'Microsoft.Quota/Quotas'
                    name = 'cores'
                    properties = [pscustomobject][ordered]@{
                        name = [pscustomobject][ordered]@{
                            value = 'cores'
                            localizedValue = 'Total Regional vCPUs'
                        }
                        unit = 'Count'
                        isQuotaApplicable = $true
                        limit = [pscustomobject][ordered]@{
                            value = [int64]100
                        }
                    }
                })
            }
            computeQuotaUsage = [pscustomobject][ordered]@{
                querySucceeded = $true
                observedAtUtc = $now.ToString(
                    'yyyy-MM-ddTHH:mm:ss.fffZ')
                value = @([pscustomobject][ordered]@{
                    type = 'Microsoft.Quota/Usages'
                    name = 'cores'
                    properties = [pscustomobject][ordered]@{
                        name = [pscustomobject][ordered]@{
                            value = 'cores'
                            localizedValue = 'Total Regional vCPUs'
                        }
                        unit = 'Count'
                        isQuotaApplicable = $true
                        usages = [pscustomobject][ordered]@{
                            value = [int64]0
                        }
                    }
                })
            }
        })
    $inventory.state.operations.activeDeployments = @()
    $inventory.state.operations.activeActivity = @()
    $inventory.state.governance | Add-Member -Force `
        -NotePropertyName nsgCreationWriters `
        -NotePropertyValue @(
            $contract.GovernanceNsgCreationEvidence |
                ForEach-Object {
                    [pscustomobject][ordered]@{
                        resourceId = $_.resourceId
                        caller = $contract.GovernanceWriterObjectId
                        appId = $contract.GovernanceWriterAppId
                        correlationId = $_.correlationId
                        eventTimestamp = $_.eventTimestamp
                    }
                })
    return Set-TestInventoryHash $inventory
}

function Get-CurrentWhatIf {
    $path = Join-Path $RepositoryRoot `
        '.azure\partial-resume-whatif.json'
    return (Get-Content -LiteralPath $path -Raw |
        ConvertFrom-Json -Depth 100 -NoEnumerate).result
}

function Test-InventoryRejected {
    param(
        [Parameter(Mandatory)][object]$Inventory,
        [Parameter(Mandatory)][string]$ExpectedError
    )

    $result = Test-WestGovernancePartialResumeInventory `
        (Set-TestInventoryHash $Inventory) $contract
    return (
        -not $result.Valid -and
        @($result.Errors | Where-Object {
            $_ -like "*$ExpectedError*"
        }).Count -gt 0
    )
}

function Test-WhatIfRejected {
    param([Parameter(Mandatory)][object]$WhatIf)

    return -not (
        Test-WestGovernancePartialResumeWhatIf $WhatIf $contract
    ).Valid
}

$contract = Get-WestGovernancePartialResumeContract
$overlayPath = Join-Path $RepositoryRoot 'infra\partial-resume.bicep'
$overlayText = Get-Content -LiteralPath $overlayPath -Raw
$validatorText = Get-Content -LiteralPath (
    Join-Path $RepositoryRoot `
        'scripts\Invoke-WestPartialResumeValidation.ps1') -Raw
$deploymentText = Get-Content -LiteralPath (
    Join-Path $RepositoryRoot `
        'scripts\Invoke-WestPartialResumeDeployment.ps1') -Raw
$compiled = Get-Content `
    -LiteralPath $CompiledPartialResumeTemplatePath `
    -Raw |
    ConvertFrom-Json -Depth 100 -NoEnumerate
$resources = @($compiled.resources)

Test-Contract 'Overlay compiles to exactly nine deployable resources' (
    $resources.Count -eq 9)
Test-Contract 'Overlay emits no parent VNet PUT' (
    @($resources | Where-Object {
        $_.type -ceq 'Microsoft.Network/virtualNetworks'
    }).Count -eq 0)
Test-Contract 'Overlay emits exactly one integration subnet child PUT' (
    @($resources | Where-Object {
        $_.type -ceq 'Microsoft.Network/virtualNetworks/subnets'
    }).Count -eq 1 -and
    ($resources | Where-Object {
        $_.type -ceq 'Microsoft.Network/virtualNetworks/subnets'
    }).name -match
        'integrationSubnetName')
Test-Contract 'Overlay emits no existing private or verifier subnet PUT' (
    ($resources | ConvertTo-Json -Depth 100) -notmatch
        'snet-private-endpoints|snet-smb-verifier')
Test-Contract 'Overlay emits no governance NSG PUT' (
    @($resources | Where-Object {
        $_.type -ceq 'Microsoft.Network/networkSecurityGroups'
    }).Count -eq 0)
Test-Contract 'Overlay declares VNet and existing subnets reference-only' (
    $overlayText -match
        "resource virtualNetwork '.+virtualNetworks@.+?' existing" -and
    $overlayText -match
        "resource privateEndpointSubnet '.+subnets@.+?' existing" -and
    $overlayText -match
        "resource verifierSubnet '.+subnets@.+?' existing")
Test-Contract 'Overlay declares both governance NSGs reference-only' (
    $overlayText -match
        "resource privateEndpointNsg '.+networkSecurityGroups@.+?' existing" -and
    $overlayText -match
        "resource verifierNsg '.+networkSecurityGroups@.+?' existing")
Test-Contract 'Overlay declares existing storage plan and monitoring' (
    $overlayText -match
        "resource hostStorageAccount '.+storageAccounts@.+?' existing" -and
    $overlayText -match
        "resource targetStorageAccount '.+storageAccounts@.+?' existing" -and
    $overlayText -match
        "resource hostingPlan '.+serverfarms@.+?' existing" -and
    $overlayText -match
        "resource applicationInsights '.+components@.+?' existing" -and
    $overlayText -match
        "resource logAnalyticsWorkspace '.+workspaces@.+?' existing")
Test-Contract 'Overlay declares private endpoints and DNS reference-only' ((
    @(
        'hostBlobPrivateEndpoint',
        'hostQueuePrivateEndpoint',
        'hostTablePrivateEndpoint',
        'targetFilePrivateEndpoint',
        'blobPrivateDnsZone',
        'queuePrivateDnsZone',
        'tablePrivateDnsZone',
        'filePrivateDnsZone'
    ) | Where-Object {
        $overlayText -notmatch (
            "resource $($_) '.+?' existing")
    } | Measure-Object | Select-Object -ExpandProperty Count
) -eq 0)
Test-Contract 'Integration subnet has exact prefix and delegation' (
    $overlayText -match "addressPrefix: '10\.40\.0\.0/26'" -and
    $overlayText -match "serviceName: 'Microsoft\.Web/serverFarms'" -and
    $overlayText -notmatch
        '(?ms)resource integrationSubnet.+?networkSecurityGroup')
Test-Contract 'Function remains Windows P0v4 capacity-one dependent' (
    $overlayText -match "serverFarmId: hostingPlan\.id" -and
    $overlayText -match "virtualNetworkSubnetId: integrationSubnet\.id" -and
    $overlayText -match "kind: 'functionapp'" -and
    $overlayText -match "vnetRouteAllEnabled: true")
Test-Contract 'Basic publishing credentials remain disabled' (
    @($resources | Where-Object {
        $_.type -ceq
            'Microsoft.Web/sites/basicPublishingCredentialsPolicies'
    }).Count -eq 2 -and
    @($resources | Where-Object {
        $_.type -ceq
            'Microsoft.Web/sites/basicPublishingCredentialsPolicies' -and
        $_.properties.allow -ne $false
    }).Count -eq 0)
Test-Contract 'Overlay emits exactly four Function identity roles' (
    @($resources | Where-Object {
        $_.type -match 'roleAssignments$'
    }).Count -eq 4)
foreach ($roleId in @(
    'b7e6dc6d-f1e8-4753-8033-0f276bb0955b',
    '0a9a7e1f-b9d0-4cc4-a60d-0319b160aaa3',
    '69566ab7-960f-475b-8e7c-b3118f30c6bd',
    '3913510d-42f4-4e42-8a64-420c390055eb'
)) {
    Test-Contract "Overlay contains exact role $roleId" (
        $overlayText.Contains($roleId, [StringComparison]::Ordinal))
}
Test-Contract 'Overlay has no optional verifier or Queue role' (
    $overlayText -notmatch
        'smbVerifierPrincipalId|storageQueueData|queueDataContributor')
Test-Contract 'All role assignments require ServicePrincipal identity' (
    @($resources | Where-Object {
        $_.type -match 'roleAssignments$' -and
        $_.properties.principalType -cne 'ServicePrincipal'
    }).Count -eq 0)
Test-Contract 'Overlay preserves managed identity and keyless settings' (
    $overlayText -match "type: 'SystemAssigned'" -and
    $overlayText -match
        "AzureWebJobsStorage__credential: 'managedidentity'" -and
    $overlayText -notmatch
        'AccountKey|listKeys|SharedAccessSignature|AzureWebJobsStorage=')
Test-Contract 'Canonical overlay parameters expose only location' (
    @((Get-Content -LiteralPath (
        Join-Path $RepositoryRoot `
            '.azure\partial-resume.parameters.json') -Raw |
        ConvertFrom-Json).parameters.PSObject.Properties).Count -eq 1)
Test-Contract 'Validator accepts no caller truth or evidence arguments' (
    $validatorText -match '(?ms)^\[CmdletBinding\(\)\]\s*param\(\)' -and
    $validatorText -notmatch
        'ArmValidationPassed|WhatIfReviewed|DeploymentAuthorized|EvidencePath')
Test-Contract 'Validator uses resource-group Provider validation and full what-if' (
    $validatorText -match 'deployment group validate' -and
    $validatorText -match 'deployment group what-if' -and
    $validatorText -match 'FullResourcePayloads' -and
    $validatorText -match 'validation-level Provider')
Test-Contract 'Validator emits explicit PartialResumeOverlay technical readiness' (
    $validatorText -match 'mode = \$contract\.Mode' -and
    $validatorText -match 'independentReviewRequired = \$false' -and
    $validatorText -match
        'readyForDeployment = \$technicalValidationPassed')
Test-Contract 'Validator stages and atomically promotes canonical evidence' (
    $validatorText -match 'azure-validate-partial-staging' -and
    $validatorText -match 'azure-validate-partial-previous' -and
    $validatorText -match '\[IO\.File\]::Move' -and
    $validatorText -match '\.new')
Test-Contract 'Tuple allowlist hash is pinned' (
    $contract.ExpectedTupleSha256 -ceq
        'CB3B7F369C47E91E7729B463A59A90CC804407EECFF6FFF9603E9D42B1B92922')

Test-Contract 'Overlay proof contract uses schema three and a 60-minute window' (
    $contract.ValidationProofSchemaVersion -eq 3 -and
    $contract.ValidationProofMaxAgeMinutes -eq 60)
Test-Contract 'Immediate pre-attempt contract is explicit and short-lived' (
    $contract.PreAttemptRelativePath -ceq
        '.azure\partial-resume-pre-attempt.json' -and
    $contract.PreAttemptSchemaVersion -eq 2 -and
    $contract.PreAttemptMaxAgeMinutes -eq 5)
Test-Contract 'Final inventory and what-if paths are repository canonical' (
    $contract.FinalInventoryRelativePath -ceq
        '.azure\partial-resume-final-inventory.json' -and
    $contract.FinalWhatIfRelativePath -ceq
        '.azure\partial-resume-final-whatif.json')
Test-Contract 'Activity recheck cannot truncate governance writers at CLI default' (
    (Get-Content -LiteralPath (
        Join-Path $RepositoryRoot `
            'scripts\WestGovernancePartialResumeContract.ps1') -Raw) -match
        "'--max-events', '1000'")
Test-Contract 'Deployment consumes immediate no-argument pre-attempt evidence' (
    $deploymentText -match
        "Test-WestPredeployment\.ps1" -and
    $deploymentText -match
        'PreAttemptRelativePath' -and
    $deploymentText -match 'FinalInventoryRelativePath' -and
    $deploymentText -match 'FinalWhatIfRelativePath' -and
    $deploymentText -match 'FinalRecheckCompletedAtUtc' -and
    $deploymentText -match 'deployment group create' -and
    $deploymentText -notmatch
        'DeploymentAuthorized|HumanAuthorization|Retry|Nonce|Signature')

$passingInventory = Get-PassingInventory
$passingInventoryResult =
    Test-WestGovernancePartialResumeInventory `
        $passingInventory $contract
Test-Contract 'Canonical UnsupportedAdvisory inventory passes' (
    $passingInventoryResult.Valid -and
    $passingInventoryResult.QuotaDisposition -ceq
        'UnsupportedAdvisory') (
    $passingInventoryResult.Errors -join '; ')

$forgedHash = Copy-TestObject $passingInventory
$forgedHash.state.virtualNetwork.addressPrefixes[0] = '10.99.0.0/16'
$forgedHashResult = Test-WestGovernancePartialResumeInventory `
    $forgedHash $contract
Test-Contract 'Forged inventory hash fails closed' (
    -not $forgedHashResult.Valid -and
    $forgedHashResult.Errors -contains 'Inventory state hash is invalid.')

$verifierDetached = Copy-TestObject $passingInventory
(@($verifierDetached.state.virtualNetwork.subnets |
    Where-Object name -ceq 'snet-smb-verifier')[0]).
    networkSecurityGroupId = $null
Test-Contract 'Verifier NSG detachment fails closed' (
    Test-InventoryRejected `
        $verifierDetached 'Verifier subnet')

$privateDetached = Copy-TestObject $passingInventory
(@($privateDetached.state.virtualNetwork.subnets |
    Where-Object name -ceq 'snet-private-endpoints')[0]).
    networkSecurityGroupId = $null
Test-Contract 'Private-endpoint NSG detachment fails closed' (
    Test-InventoryRejected `
        $privateDetached 'Private-endpoint subnet')

$wrongPrivateNsg = Copy-TestObject $passingInventory
(@($wrongPrivateNsg.state.virtualNetwork.subnets |
    Where-Object name -ceq 'snet-private-endpoints')[0]).
    networkSecurityGroupId = $contract.VerifierNsgId
Test-Contract 'Wrong private-endpoint NSG fails closed' (
    Test-InventoryRejected `
        $wrongPrivateNsg 'Private-endpoint subnet')

$wrongVerifierNsg = Copy-TestObject $passingInventory
(@($wrongVerifierNsg.state.virtualNetwork.subnets |
    Where-Object name -ceq 'snet-smb-verifier')[0]).
    networkSecurityGroupId = $contract.PrivateEndpointNsgId
Test-Contract 'Wrong verifier NSG fails closed' (
    Test-InventoryRejected $wrongVerifierNsg 'Verifier subnet')

$nsgIdentityDrift = Copy-TestObject $passingInventory
$nsgIdentityDrift.state.governanceNsgs[0].id += '-forged'
Test-Contract 'Governance NSG identity drift fails closed' (
    Test-InventoryRejected `
        $nsgIdentityDrift 'Governance NSG identity')

$customRule = Copy-TestObject $passingInventory
$customRule.state.governanceNsgs[0].securityRules = @(
    [pscustomobject]@{
        name = 'AllowInternet'
        priority = 100
        direction = 'Inbound'
        access = 'Allow'
        protocol = '*'
        sourceAddressPrefix = 'Internet'
        sourcePortRange = '*'
        destinationAddressPrefix = '*'
        destinationPortRange = '*'
    }
)
Test-Contract 'Unexpected NSG custom rule fails closed' (
    Test-InventoryRejected $customRule 'rules')

$defaultRuleDrift = Copy-TestObject $passingInventory
$defaultRuleDrift.state.governanceNsgs[0].
    defaultSecurityRules[0].access = 'Deny'
Test-Contract 'NSG default-rule drift fails closed' (
    Test-InventoryRejected $defaultRuleDrift 'rules')

$extraAssociation = Copy-TestObject $passingInventory
$extraAssociation.state.governanceNsgs[0].subnetIds +=
    "$($contract.VirtualNetworkId)/subnets/unexpected"
Test-Contract 'Unexpected NSG association fails closed' (
    Test-InventoryRejected $extraAssociation 'association')

$nsgOwnerDrift = Copy-TestObject $passingInventory
$nsgOwnerDrift.state.governance.nsgCreationWriters[0].appId =
    '00000000-0000-0000-0000-000000000000'
Test-Contract 'NSG ownership evidence drift fails closed' (
    Test-InventoryRejected $nsgOwnerDrift 'ownership evidence')

$writerDrift = Copy-TestObject $passingInventory
$writerDrift.state.governance.latestSuccessfulVnetWriter.caller =
    '00000000-0000-0000-0000-000000000000'
Test-Contract 'Governance writer identity drift fails closed' (
    Test-InventoryRejected `
        $writerDrift 'latest successful VNet writer')

$activeDeployment = Copy-TestObject $passingInventory
$activeDeployment.state.operations.activeDeployments = @(
    [pscustomobject]@{
        id = '/deployment'
        name = 'active'
        provisioningState = 'Running'
        correlationId = 'active'
    }
)
Test-Contract 'Active ARM deployment fails closed' (
    Test-InventoryRejected `
        $activeDeployment 'still active')

$activeNetwork = Copy-TestObject $passingInventory
$activeNetwork.state.operations.activeActivity = @(
    [pscustomobject]@{
        correlationId = 'active'
        resourceId = $contract.VirtualNetworkId
        operation = 'Microsoft.Network/virtualNetworks/write'
        status = 'Accepted'
        eventTimestamp = '2026-08-07T18:00:00Z'
    }
)
Test-Contract 'Active Network write fails closed' (
    Test-InventoryRejected `
        $activeNetwork 'still active')

$positiveKnown = Copy-TestObject $passingInventory
$positiveKnown.state.observations.microsoftWebUsage.value[0].
    limit = [int64]1
Test-Contract 'PositiveKnown capacity passes' (
    (Test-WestGovernancePartialResumeInventory `
        (Set-TestInventoryHash $positiveKnown) $contract).
        QuotaDisposition -ceq 'PositiveKnown')
$positiveWithoutAdvisoryQueries = Copy-TestObject $positiveKnown
$positiveWithoutAdvisoryQueries.state.observations.
    microsoftWebQuotaDiagnosis.querySucceeded = $false
$positiveWithoutAdvisoryQueries.state.observations.
    computeQuotaLimit.querySucceeded = $false
$positiveWithoutAdvisoryQueries.state.observations.
    computeQuotaUsage.querySucceeded = $false
Test-Contract 'PositiveKnown does not require advisory-only support' (
    (Test-WestGovernancePartialResumeInventory `
        (Set-TestInventoryHash $positiveWithoutAdvisoryQueries) `
        $contract).QuotaDisposition -ceq 'PositiveKnown')

$negativeSentinel = Copy-TestObject $passingInventory
$negativeSentinel.state.observations.microsoftWebUsage.value[0].
    currentValue = [int64]-1
Test-Contract 'Exact -1/0 UnsupportedAdvisory sentinel passes' (
    (Test-WestGovernancePartialResumeInventory `
        (Set-TestInventoryHash $negativeSentinel) $contract).
        QuotaDisposition -ceq 'UnsupportedAdvisory')

foreach ($quotaCase in @(
    @{
        Name = 'Unapproved negative quota'
        Current = [int64]-2
        Limit = [int64]0
    },
    @{
        Name = 'Negative quota with positive limit'
        Current = [int64]-1
        Limit = [int64]1
    },
    @{
        Name = 'Exhausted quota'
        Current = [int64]1
        Limit = [int64]1
    },
    @{
        Name = 'Malformed quota'
        Current = '0'
        Limit = [int64]1
    }
)) {
    $candidate = Copy-TestObject $passingInventory
    $candidate.state.observations.microsoftWebUsage.value[0].
        currentValue = $quotaCase.Current
    $candidate.state.observations.microsoftWebUsage.value[0].
        limit = $quotaCase.Limit
    Test-Contract "$($quotaCase.Name) fails closed" (
        Test-InventoryRejected $candidate 'Quota')
}

$missingQuota = Copy-TestObject $passingInventory
$missingQuota.state.observations.microsoftWebUsage.value = @()
Test-Contract 'Missing Web quota fails closed' (
    Test-InventoryRejected $missingQuota 'identity is missing')

$duplicateQuota = Copy-TestObject $passingInventory
$duplicateQuota.state.observations.microsoftWebUsage.value +=
    Copy-TestObject `
        $duplicateQuota.state.observations.microsoftWebUsage.value[0]
Test-Contract 'Duplicate Web quota fails closed' (
    Test-InventoryRejected $duplicateQuota 'Duplicate or near-duplicate')

$nearDuplicateQuota = Copy-TestObject $passingInventory
$nearDuplicateQuota.state.observations.microsoftWebUsage.value +=
    [pscustomobject]@{
        name = [pscustomobject]@{
            value = ' * '
            localizedValue = ' TOTAL   REGIONAL VMS '
        }
        currentValue = 'malformed'
        limit = [int64]0
        unit = 'Count'
    }
Test-Contract 'Malformed identity variant duplicate fails closed' (
    Test-InventoryRejected $nearDuplicateQuota 'Duplicate or near-duplicate')

$multipleMalformedQuota = Copy-TestObject $passingInventory
$multipleMalformedQuota.state.observations.microsoftWebUsage.value = @(
    [pscustomobject]@{
        name = [pscustomobject]@{
            value = ' * '
            localizedValue = 'total regional vms'
        }
        currentValue = 'bad'
        limit = [int64]0
        unit = 'Count'
    },
    [pscustomobject]@{
        name = [pscustomobject]@{
            value = '*'
            localizedValue = ' TOTAL   REGIONAL VMS '
        }
        currentValue = $null
        limit = 'bad'
        unit = 'Instances'
    }
)
Test-Contract 'Multiple malformed identity variants fail deterministically' (
    Test-InventoryRejected `
        $multipleMalformedQuota `
        'Duplicate or near-duplicate')

$webQueryError = Copy-TestObject $passingInventory
$webQueryError.state.observations.microsoftWebUsage.querySucceeded = $false
Test-Contract 'Web quota query failure fails closed' (
    Test-InventoryRejected $webQueryError 'query failed')

$diagnosisMissing = Copy-TestObject $passingInventory
$diagnosisMissing.state.observations.
    microsoftWebQuotaDiagnosis.value = @()
Test-Contract 'Missing Web supporting diagnosis fails closed' (
    Test-InventoryRejected $diagnosisMissing 'identity is missing')

$diagnosisContradictory = Copy-TestObject $passingInventory
$diagnosisContradictory.state.observations.
    microsoftWebQuotaDiagnosis.value[0].properties.
    isQuotaApplicable = $true
Test-Contract 'Adjustable Web quota diagnosis fails closed' (
    Test-InventoryRejected $diagnosisContradictory 'schema is invalid')

$computeExhausted = Copy-TestObject $passingInventory
$computeExhausted.state.observations.computeQuotaUsage.
    value[0].properties.usages.value = [int64]100
Test-Contract 'Insufficient Compute capacity fails closed' (
    Test-InventoryRejected $computeExhausted 'at least one')

$computeQueryError = Copy-TestObject $passingInventory
$computeQueryError.state.observations.computeQuotaUsage.
    querySucceeded = $false
Test-Contract 'Compute supporting query failure fails closed' (
    Test-InventoryRejected $computeQueryError 'capacity query failed')

$wrongRegion = Copy-TestObject $passingInventory
$wrongRegion.state.observations.sku.locations = @('West US')
Test-Contract 'Unavailable westus2 P0v4 fails closed' (
    Test-InventoryRejected $wrongRegion 'availability')

$staleObservations = Copy-TestObject $passingInventory
$staleBase = [DateTimeOffset]::UtcNow.AddMinutes(-20)
$staleObservations.state.observations.startedAtUtc =
    $staleBase.AddSeconds(-5).ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
$staleObservations.state.observations.completedAtUtc =
    $staleBase.ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
$staleObservations.state.observations.expiresAtUtc =
    $staleBase.AddMinutes($contract.ObservationMaxAgeMinutes).
        ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
foreach ($name in @(
    'sku',
    'microsoftWebUsage',
    'microsoftWebQuotaDiagnosis',
    'computeQuotaLimit',
    'computeQuotaUsage'
)) {
    $staleObservations.state.observations.$name.observedAtUtc =
        $staleBase.ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
}
Test-Contract 'Stale supporting observations fail closed' (
    Test-InventoryRejected $staleObservations 'stale')

$futureObservations = Copy-TestObject $passingInventory
$futureBase = [DateTimeOffset]::UtcNow.AddMinutes(5)
$futureObservations.state.observations.startedAtUtc =
    $futureBase.AddSeconds(-5).ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
$futureObservations.state.observations.completedAtUtc =
    $futureBase.ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
$futureObservations.state.observations.expiresAtUtc =
    $futureBase.AddMinutes($contract.ObservationMaxAgeMinutes).
        ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
foreach ($name in @(
    'sku',
    'microsoftWebUsage',
    'microsoftWebQuotaDiagnosis',
    'computeQuotaLimit',
    'computeQuotaUsage'
)) {
    $futureObservations.state.observations.$name.observedAtUtc =
        $futureBase.ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
}
Test-Contract 'Future supporting observations fail closed' (
    Test-InventoryRejected $futureObservations 'future')

$missingObservationTimestamp = Copy-TestObject $passingInventory
$missingObservationTimestamp.state.observations.
    computeQuotaLimit.observedAtUtc = $null
Test-Contract 'Missing supporting query timestamp fails closed' (
    Test-InventoryRejected `
        $missingObservationTimestamp `
        'timestamp is malformed')

$inconsistentObservationExpiry = Copy-TestObject $passingInventory
$inconsistentObservationExpiry.state.observations.expiresAtUtc =
    [DateTimeOffset]::UtcNow.AddMinutes(1).ToString(
        'yyyy-MM-ddTHH:mm:ss.fffZ')
Test-Contract 'Inconsistent observation expiry fails closed' (
    Test-InventoryRejected `
        $inconsistentObservationExpiry `
        'expiry is inconsistent')

$extraResource = Copy-TestObject $passingInventory
$extraResource.state.topLevelResources += [pscustomobject]@{
    id = "$($contract.ResourceGroupId)/providers/Example.Type/items/unrelated"
    name = 'unrelated'
    type = 'Example.Type/items'
    provisioningState = 'Succeeded'
}
Test-Contract 'Unrelated top-level resource fails closed' (
    Test-InventoryRejected $extraResource 'Top-level inventory')

$integrationExists = Copy-TestObject $passingInventory
$integrationExists.state.virtualNetwork.subnets += [pscustomobject]@{
    id = "$($contract.VirtualNetworkId)/subnets/" +
        $contract.IntegrationSubnetName
    name = $contract.IntegrationSubnetName
    etag = 'etag'
    provisioningState = 'Succeeded'
    addressPrefix = '10.40.0.0/26'
    privateEndpointNetworkPolicies = 'Enabled'
    privateLinkServiceNetworkPolicies = 'Enabled'
    networkSecurityGroupId = $null
    delegations = @('Microsoft.Web/serverFarms')
}
Test-Contract 'Pre-existing integration subnet fails closed' (
    Test-InventoryRejected $integrationExists 'Integration subnet')

$wrongSku = Copy-TestObject $passingInventory
$wrongSku.state.hostingPlan.skuName = 'P1v4'
Test-Contract 'Wrong hosting SKU fails closed' (
    Test-InventoryRejected $wrongSku 'Windows P0v4')

$wrongCapacity = Copy-TestObject $passingInventory
$wrongCapacity.state.hostingPlan.capacity = 2
Test-Contract 'Wrong hosting capacity fails closed' (
    Test-InventoryRejected $wrongCapacity 'Windows P0v4')

$wrongPlan = Copy-TestObject $passingInventory
$wrongPlan.state.hostingPlan.id += '-other'
Test-Contract 'Wrong hosting plan name fails closed' (
    Test-InventoryRejected $wrongPlan 'Windows P0v4')

$sharedKey = Copy-TestObject $passingInventory
$sharedKey.state.storage[0].allowSharedKeyAccess = $true
Test-Contract 'Shared Key re-enablement fails closed' (
    Test-InventoryRejected $sharedKey 'deny-by-default')

$publicStorage = Copy-TestObject $passingInventory
$publicStorage.state.storage[0].publicNetworkAccess = 'Enabled'
Test-Contract 'Public storage re-enablement fails closed' (
    Test-InventoryRejected $publicStorage 'deny-by-default')

$defaultAllowStorage = Copy-TestObject $passingInventory
$defaultAllowStorage.state.storage[0].networkAcls.defaultAction = 'Allow'
Test-Contract 'Storage defaultAction Allow fails closed' (
    Test-InventoryRejected $defaultAllowStorage 'deny-by-default')

$storageBypass = Copy-TestObject $passingInventory
$storageBypass.state.storage[0].networkAcls.bypass = 'AzureServices'
Test-Contract 'Storage bypass weakening fails closed' (
    Test-InventoryRejected $storageBypass 'deny-by-default')

$storageIpRule = Copy-TestObject $passingInventory
$storageIpRule.state.storage[0].networkAcls.ipRules = @(
    [pscustomobject]@{ value = '10.0.0.1'; action = 'Allow' }
)
Test-Contract 'Unexpected storage network rule fails closed' (
    Test-InventoryRejected $storageIpRule 'deny-by-default')

$existingRole = Copy-TestObject $passingInventory
$existingRole.state.roleAssignments = @(
    [pscustomobject]@{
        id = '/role'
        principalId = 'principal'
        roleDefinitionId = '/definition'
        scope = '/scope'
    }
)
Test-Contract 'Unexpected existing role assignment fails closed' (
    Test-InventoryRejected $existingRole 'must be absent')

$stableAfter = Copy-TestObject $passingInventory
Set-TestInventoryHash $stableAfter | Out-Null
Test-Contract 'Identical pre/post inventories pass stability check' (
    Test-WestGovernanceInventoryStability `
        $passingInventory $stableAfter)
$driftAfter = Copy-TestObject $passingInventory
$driftAfter.state.virtualNetwork.etag = 'drifted'
Set-TestInventoryHash $driftAfter | Out-Null
Test-Contract 'Pre/post ETag drift fails stability check' (
    -not (Test-WestGovernanceInventoryStability `
        $passingInventory $driftAfter))

$whatIf = Get-CurrentWhatIf
$whatIfResult =
    Test-WestGovernancePartialResumeWhatIf $whatIf $contract
Test-Contract 'Captured overlay what-if matches full tuple allowlist' (
    $whatIfResult.Valid) ($whatIfResult.Errors -join '; ')
Test-Contract 'Captured overlay is nine creates with no modify/delete' (
    $whatIfResult.Counts.Create -eq 9 -and
    $whatIfResult.Counts.Modify -eq 0 -and
    $whatIfResult.Counts.Delete -eq 0 -and
    $whatIfResult.Counts.Ignore -eq 25 -and
    $whatIfResult.TupleSha256 -ceq
        $contract.ExpectedTupleSha256)
Test-Contract 'Captured overlay has no parent VNet or existing-subnet change' (
    @($whatIf.changes | Where-Object {
        $_.changeType -cin @('Create', 'Modify', 'Delete') -and
        ($_.resourceId -ieq $contract.VirtualNetworkId -or
         $_.resourceId -imatch
            '/subnets/(snet-private-endpoints|snet-smb-verifier)$')
    }).Count -eq 0)
Test-Contract 'Captured governance NSGs are unchanged Ignore entries' (
    @($whatIf.changes | Where-Object {
        $_.resourceId -iin @(
            $contract.PrivateEndpointNsgId,
            $contract.VerifierNsgId) -and
        $_.changeType -ceq 'Ignore'
    }).Count -eq 2)

$parentModify = Copy-TestObject $whatIf
(@($parentModify.changes | Where-Object {
    $_.resourceId -ieq $contract.VirtualNetworkId
})[0]).changeType = 'Modify'
Test-Contract 'Parent VNet Modify fails closed' (
    Test-WhatIfRejected $parentModify)

$nsgDelete = Copy-TestObject $whatIf
(@($nsgDelete.changes | Where-Object {
    $_.resourceId -ieq $contract.PrivateEndpointNsgId
})[0]).changeType = 'Delete'
Test-Contract 'Governance NSG Delete fails closed' (
    Test-WhatIfRejected $nsgDelete)

$existingSubnetModify = Copy-TestObject $whatIf
$existingSubnetModify.changes += [pscustomobject]@{
    resourceId = "$($contract.VirtualNetworkId)/subnets/" +
        $contract.PrivateEndpointSubnetName
    changeType = 'Modify'
    before = [pscustomobject]@{}
    after = [pscustomobject]@{}
    delta = @()
}
Test-Contract 'Existing subnet update fails closed' (
    Test-WhatIfRejected $existingSubnetModify)

$destructive = Copy-TestObject $whatIf
$destructive.changes[0].changeType = 'Delete'
Test-Contract 'Any destructive what-if fails closed' (
    Test-WhatIfRejected $destructive)

$unexpectedCreate = Copy-TestObject $whatIf
$unexpectedCreate.changes += [pscustomobject]@{
    resourceId = "$($contract.ResourceGroupId)/providers/Example.Type/items/x"
    changeType = 'Create'
    after = [pscustomobject]@{
        id = "$($contract.ResourceGroupId)/providers/Example.Type/items/x"
        name = 'x'
        type = 'Example.Type/items'
        resourceGroup = $contract.ResourceGroupName
    }
}
Test-Contract 'Unexpected create fails closed' (
    Test-WhatIfRejected $unexpectedCreate)

$missingCreate = Copy-TestObject $whatIf
$missingCreate.changes = @($missingCreate.changes | Where-Object {
    $_.resourceId -ine $contract.FunctionAppId
})
Test-Contract 'Missing Function create fails closed' (
    Test-WhatIfRejected $missingCreate)

$wrongSubnetPrefix = Copy-TestObject $whatIf
(@($wrongSubnetPrefix.changes | Where-Object {
    $_.resourceId -ieq (
        "$($contract.VirtualNetworkId)/subnets/" +
        $contract.IntegrationSubnetName)
})[0]).after.properties.addressPrefix =
        '10.40.0.128/26'
Test-Contract 'Wrong integration subnet prefix fails closed' (
    Test-WhatIfRejected $wrongSubnetPrefix)

$subnetNsg = Copy-TestObject $whatIf
$subnetCreate = @($subnetNsg.changes | Where-Object {
    $_.resourceId -ieq (
        "$($contract.VirtualNetworkId)/subnets/" +
        $contract.IntegrationSubnetName)
})[0]
$subnetCreate.after.properties |
    Add-Member networkSecurityGroup ([pscustomobject]@{
        id = $contract.VerifierNsgId
    })
Test-Contract 'Integration subnet NSG adoption fails closed' (
    Test-WhatIfRejected $subnetNsg)

$wrongPlanScope = Copy-TestObject $whatIf
(@($wrongPlanScope.changes | Where-Object {
    $_.resourceId -ieq $contract.FunctionAppId
})[0]).after.properties.serverFarmId += '-other'
Test-Contract 'Function wrong plan scope fails closed' (
    Test-WhatIfRejected $wrongPlanScope)

$wrongRole = Copy-TestObject $whatIf
$roleChange = @($wrongRole.changes | Where-Object {
    $_.resourceId -match 'roleAssignments/' -and
    $_.changeType -ceq 'Create'
})[0]
$roleChange.after.properties.roleDefinitionId =
    '/subscriptions/other/providers/Microsoft.Authorization/roleDefinitions/x'
Test-Contract 'Wrong role definition or subscription fails closed' (
    Test-WhatIfRejected $wrongRole)

$wrongAppSetting = Copy-TestObject $whatIf
$settingsChange = @($wrongAppSetting.changes | Where-Object {
    $_.resourceId -ieq "$($contract.FunctionAppId)/config/appsettings"
})[0]
$settingsChange.after.properties.AzureWebJobsStorage__credential = 'key'
Test-Contract 'Unsafe app setting fails closed' (
    Test-WhatIfRejected $wrongAppSetting)

$ignoredPayloadDrift = Copy-TestObject $whatIf
$ignoredPayloadDrift.changes |
    Where-Object changeType -ceq 'Ignore' |
    Select-Object -First 1 |
    ForEach-Object {
        $_.after | Add-Member forgedProperty 'forged'
    }
Test-Contract 'Changed Ignore payload fails closed' (
    Test-WhatIfRejected $ignoredPayloadDrift)

$missingIgnoredResource = Copy-TestObject $whatIf
$missingIgnoredResource.changes = @(
    $missingIgnoredResource.changes |
        Where-Object resourceId -ine $contract.VerifierNsgId)
Test-Contract 'Missing governance Ignore tuple fails closed' (
    Test-WhatIfRejected $missingIgnoredResource)

$reorderedWhatIf = Copy-TestObject $whatIf
[array]::Reverse($reorderedWhatIf.changes)
Test-Contract 'What-if tuple order does not affect validation' (
    (Test-WestGovernancePartialResumeWhatIf `
        $reorderedWhatIf $contract).Valid)

$evidenceNow = [DateTimeOffset]::UtcNow
$digests = @{
    Template = 'A' * 64
    Parameters = 'B' * 64
    Package = 'C' * 64
    InventoryBefore = 'D' * 64
    InventoryAfter = 'E' * 64
    WhatIf = 'F' * 64
}
$evidenceWhatIf = [pscustomobject][ordered]@{
    schemaVersion = [int64]$contract.ValidationProofSchemaVersion
    workflow = 'west-governance-partial-resume-what-if'
    mode = $contract.Mode
    capturedAtUtc = $evidenceNow.ToString(
        'yyyy-MM-ddTHH:mm:ss.fffZ')
    expiresAtUtc = $evidenceNow.AddMinutes(60).ToString(
        'yyyy-MM-ddTHH:mm:ss.fffZ')
    subscriptionId = $contract.SubscriptionId
    resourceGroupName = $contract.ResourceGroupName
    deploymentName = $contract.DeploymentName
    scope = 'resourceGroup'
    location = $contract.Location
    template = [pscustomobject]@{
        path = $contract.TemplateRelativePath
        sha256 = $digests.Template
    }
    parameters = [pscustomobject]@{
        path = $contract.ParametersRelativePath
        sha256 = $digests.Parameters
    }
    package = [pscustomobject]@{
        path = $contract.PackageRelativePath
        sha256 = $digests.Package
    }
    inventoryBefore = [pscustomobject]@{
        path = $contract.InventoryBeforeRelativePath
        sha256 = $digests.InventoryBefore
        stateSha256 = $passingInventory.stateSha256
        protectedStateSha256 =
            $passingInventory.protectedStateSha256
        schemaVersion = [int64]$contract.SchemaVersion
    }
    inventoryAfter = [pscustomobject]@{
        path = $contract.InventoryAfterRelativePath
        sha256 = $digests.InventoryAfter
        stateSha256 = $stableAfter.stateSha256
        protectedStateSha256 =
            $stableAfter.protectedStateSha256
        schemaVersion = [int64]$contract.SchemaVersion
    }
    stateStable = $true
    resultFormat = 'FullResourcePayloads'
    counts = $whatIfResult.Counts
    tupleSha256 = $whatIfResult.TupleSha256
    tuples = $whatIfResult.Tuples
    result = $whatIf
}
$evidenceProof = [pscustomobject][ordered]@{
    schemaVersion = [int64]$contract.ValidationProofSchemaVersion
    workflow = 'azure-validate'
    mode = $contract.Mode
    status = 'Validated'
    validatedAtUtc = $evidenceNow.ToString(
        'yyyy-MM-ddTHH:mm:ss.fffZ')
    expiresAtUtc = $evidenceNow.AddMinutes(
        $contract.ValidationProofMaxAgeMinutes).ToString(
            'yyyy-MM-ddTHH:mm:ss.fffZ')
    subscriptionId = $contract.SubscriptionId
    resourceGroupName = $contract.ResourceGroupName
    deploymentName = $contract.DeploymentName
    scope = 'resourceGroup'
    location = $contract.Location
    template = $evidenceWhatIf.template
    parameters = $evidenceWhatIf.parameters
    package = $evidenceWhatIf.package
    inventoryBefore = $evidenceWhatIf.inventoryBefore
    inventoryAfter = $evidenceWhatIf.inventoryAfter
    armValidation = [pscustomobject]@{
        passed = $true
        validationLevel = 'Provider'
    }
    whatIf = [pscustomobject]@{
        path = $contract.WhatIfRelativePath
        sha256 = $digests.WhatIf
        resultFormat = 'FullResourcePayloads'
        tupleSha256 = $whatIfResult.TupleSha256
        create = [int64]9
        modify = [int64]0
        delete = [int64]0
        ignore = [int64]25
        noChange = [int64]0
    }
    protectedStateStable = $true
    governance = [pscustomobject]@{
        writerObjectId = $contract.GovernanceWriterObjectId
        writerDisplayName = $contract.GovernanceWriterDisplayName
        privateEndpointNsgId = $contract.PrivateEndpointNsgId
        verifierNsgId = $contract.VerifierNsgId
    }
    quota = [pscustomobject]@{
        candidateDisposition = 'UnsupportedAdvisory'
        disposition = 'UnsupportedAdvisory'
        observationsExpiresAtUtc =
            $stableAfter.state.observations.expiresAtUtc
    }
    technicalValidationPassed = $true
    independentReviewRequired = $false
    readyForDeployment = $true
    preAttempt = [pscustomobject]@{
        command = 'scripts\Test-WestPredeployment.ps1'
        resultPath = $contract.PreAttemptRelativePath
        schemaVersion = [int64]$contract.PreAttemptSchemaVersion
        maxAgeMinutes = [int64]$contract.PreAttemptMaxAgeMinutes
    }
    errors = @()
}
$evidenceResult = Test-WestGovernanceValidationEvidence `
    $evidenceProof `
    $passingInventory `
    $stableAfter `
    $evidenceWhatIf `
    $digests `
    $contract `
    $evidenceNow
Test-Contract 'Exact PartialResumeOverlay proof bundle passes' (
    $evidenceResult.Valid) ($evidenceResult.Errors -join '; ')

$modeConfusion = Copy-TestObject $evidenceProof
$modeConfusion.mode = 'PartialResume'
Test-Contract 'Overlay/full-template mode confusion fails closed' (
    -not (Test-WestGovernanceValidationEvidence `
        $modeConfusion `
        $passingInventory `
        $stableAfter `
        $evidenceWhatIf `
        $digests `
        $contract `
        $evidenceNow).Valid)

$proofModify = Copy-TestObject $evidenceProof
$proofModify.whatIf.modify = [int64]1
Test-Contract 'Proof declaring any Modify fails closed' (
    -not (Test-WestGovernanceValidationEvidence `
        $proofModify `
        $passingInventory `
        $stableAfter `
        $evidenceWhatIf `
        $digests `
        $contract `
        $evidenceNow).Valid)

$staleProof = Copy-TestObject $evidenceProof
$staleProof.validatedAtUtc = $evidenceNow.AddHours(-2).ToString(
    'yyyy-MM-ddTHH:mm:ss.fffZ')
$staleProof.expiresAtUtc = $evidenceNow.AddHours(-1).ToString(
    'yyyy-MM-ddTHH:mm:ss.fffZ')
Test-Contract 'Stale overlay proof fails closed' (
    -not (Test-WestGovernanceValidationEvidence `
        $staleProof `
        $passingInventory `
        $stableAfter `
        $evidenceWhatIf `
        $digests `
        $contract `
        $evidenceNow).Valid)

$preAttempt = [pscustomobject][ordered]@{
    schemaVersion = [int64]$contract.PreAttemptSchemaVersion
    workflow = 'west-partial-resume-pre-attempt'
    mode = $contract.Mode
    startedAtUtc = $evidenceNow.AddSeconds(-10).ToString(
        'yyyy-MM-ddTHH:mm:ss.fffZ')
    completedAtUtc = $evidenceNow.ToString(
        'yyyy-MM-ddTHH:mm:ss.fffZ')
    expiresAtUtc = $evidenceNow.AddMinutes(
        $contract.PreAttemptMaxAgeMinutes).ToString(
            'yyyy-MM-ddTHH:mm:ss.fffZ')
    proof = [pscustomobject]@{ sha256 = '1' * 64 }
    template = [pscustomobject]@{ sha256 = $digests.Template }
    parameters = [pscustomobject]@{ sha256 = $digests.Parameters }
    package = [pscustomobject]@{ sha256 = $digests.Package }
    inventory = [pscustomobject]@{
        path = $contract.FinalInventoryRelativePath
        sha256 = '2' * 64
        stateSha256 = $stableAfter.stateSha256
        protectedStateSha256 =
            $stableAfter.protectedStateSha256
        observedAtUtc = $evidenceNow.AddSeconds(-1).ToString(
            'yyyy-MM-ddTHH:mm:ss.fffZ')
    }
    whatIf = [pscustomobject]@{
        path = $contract.FinalWhatIfRelativePath
        sha256 = '3' * 64
        tupleSha256 = $whatIfResult.TupleSha256
        create = [int64]9
        modify = [int64]0
        delete = [int64]0
        ignore = [int64]25
        noChange = [int64]0
    }
    finalRecheck = [pscustomobject]@{
        startedAtUtc = $evidenceNow.AddSeconds(-2).ToString(
            'yyyy-MM-ddTHH:mm:ss.fffZ')
        completedAtUtc = $evidenceNow.ToString(
            'yyyy-MM-ddTHH:mm:ss.fffZ')
        inventorySha256 = '2' * 64
        inventoryStateSha256 = $stableAfter.stateSha256
    }
    quotaCandidateDisposition = 'UnsupportedAdvisory'
    quotaDisposition = 'UnsupportedAdvisory'
    readyForDeployment = $true
    exitCode = [int64]0
}
$preAttemptDigests = @{
    Proof = '1' * 64
    Template = $digests.Template
    Parameters = $digests.Parameters
    Package = $digests.Package
    Inventory = '2' * 64
    InventoryState = $stableAfter.stateSha256
    ProtectedState = $stableAfter.protectedStateSha256
    WhatIf = '3' * 64
    WhatIfTuple = $whatIfResult.TupleSha256
}
Test-Contract 'Exact immediate pre-attempt evidence passes' (
    (Test-WestGovernancePreAttemptEvidence `
        $preAttempt $preAttemptDigests $contract $evidenceNow).Valid)
$stalePreAttempt = Copy-TestObject $preAttempt
$stalePreAttempt.completedAtUtc = $evidenceNow.AddMinutes(-10).
    ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
$stalePreAttempt.expiresAtUtc = $evidenceNow.AddMinutes(-5).
    ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
Test-Contract 'Stale pre-attempt evidence fails closed' (
    -not (Test-WestGovernancePreAttemptEvidence `
        $stalePreAttempt `
        $preAttemptDigests `
        $contract `
        $evidenceNow).Valid)
$driftedPreAttempt = Copy-TestObject $preAttempt
$driftedPreAttempt.whatIf.modify = [int64]1
Test-Contract 'Pre-attempt what-if drift fails closed' (
    -not (Test-WestGovernancePreAttemptEvidence `
        $driftedPreAttempt `
        $preAttemptDigests `
        $contract `
        $evidenceNow).Valid)

$pathAliasPreAttempt = Copy-TestObject $preAttempt
$pathAliasPreAttempt.inventory.path =
    $contract.InventoryAfterRelativePath
Test-Contract 'Canonical versus validation inventory path mismatch fails' (
    -not (Test-WestGovernancePreAttemptEvidence `
        $pathAliasPreAttempt `
        $preAttemptDigests `
        $contract `
        $evidenceNow).Valid)

$substitutedDigests = $preAttemptDigests.Clone()
$substitutedDigests.Inventory = $preAttemptDigests.WhatIf
$substitutedPreAttempt = Copy-TestObject $preAttempt
$substitutedPreAttempt.inventory.sha256 =
    $substitutedDigests.Inventory
Test-Contract 'Hash-of-different-file substitution fails binding' (
    -not (Test-WestGovernancePreAttemptEvidence `
        $substitutedPreAttempt `
        $substitutedDigests `
        $contract `
        $evidenceNow).Valid)

$snapshotMismatch = Copy-TestObject $preAttempt
$snapshotMismatch.finalRecheck.inventoryStateSha256 = 'F' * 64
Test-Contract 'Final snapshot and result mismatch fails closed' (
    -not (Test-WestGovernancePreAttemptEvidence `
        $snapshotMismatch `
        $preAttemptDigests `
        $contract `
        $evidenceNow).Valid)

$lateDriftInventory = Copy-TestObject $stableAfter
$lateDriftInventory.state.governance.nsgCreationWriters[0].correlationId =
    '00000000-0000-0000-0000-000000000000'
$lateDriftInventory = Set-TestInventoryHash $lateDriftInventory
$validResult = [pscustomobject]@{ Valid = $true; Errors = @() }
$validWhatIfResult = [pscustomobject]@{ Valid = $true; Errors = @() }
Test-Contract 'Drift introduced after live queries fails final recheck' (
    -not (Test-WestGovernanceFinalRecheck `
        -InitialInventory $stableAfter `
        -FinalInventory $lateDriftInventory `
        -FinalInventoryResult $validResult `
        -LiveWhatIfResult $validWhatIfResult).Valid)

$lateOperationInventory = Copy-TestObject $stableAfter
$lateOperationInventory.state.operations.activeDeployments = @(
    [pscustomobject]@{
        name = 'late-running-deployment'
        provisioningState = 'Running'
    })
$lateOperationInventory = Set-TestInventoryHash $lateOperationInventory
Test-Contract 'Active operation appearing late fails final recheck' (
    -not (Test-WestGovernanceFinalRecheck `
        -InitialInventory $stableAfter `
        -FinalInventory $lateOperationInventory `
        -FinalInventoryResult $validResult `
        -LiveWhatIfResult $validWhatIfResult).Valid)

Write-Output (
    "West governance partial-resume tests: $($passes.Count) passed, " +
    "$($failures.Count) failed.")
if ($failures.Count -gt 0) {
    $failures | ForEach-Object { Write-Error $_ -ErrorAction Continue }
    exit 1
}
