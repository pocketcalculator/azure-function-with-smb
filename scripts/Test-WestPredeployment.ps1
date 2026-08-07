[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'WestPartialResumeContract.ps1')
. (Join-Path $PSScriptRoot 'WestGovernancePartialResumeContract.ps1')

function Get-WestDeploymentContract {
    $partialContract = Get-WestPartialResumeContract
    return [pscustomobject]@{
        SubscriptionId = 'f941228c-d6df-4b2f-93e0-2221773d2ba1'
        Location = 'westus2'
        ResourceGroupName = 'rg-azfuncsmb-dev-westus2'
        ResourceGroupId = $partialContract.ResourceGroupId
        DeploymentName = 'windows-files-p0v4-validation'
        FunctionAppName = 'func-azfuncsmb-pcsz-wus2-260806'
        HostingPlanName = 'func-azfuncsmb-pcsz-wus2-260806-plan'
        HostStorageAccountName = 'stafsmbhostwus2260806'
        TargetStorageAccountName = 'stafsmbdatawus2260806'
        TargetShareName = 'poc-data'
        VirtualNetworkName = 'vnet-azfuncsmb-dev-westus2'
        IntegrationSubnetName = $partialContract.IntegrationSubnetName
        PrivateEndpointSubnetName =
            $partialContract.PrivateEndpointSubnetName
        VerifierSubnetName = $partialContract.VerifierSubnetName
        LockName = $partialContract.LockName
        LogAnalyticsWorkspaceName = 'log-azfuncsmb-dev-westus2'
        ApplicationInsightsName = 'appi-azfuncsmb-dev-westus2'
        ExpectedVirtualNetworkId =
            $partialContract.ExpectedVirtualNetworkId
        ExpectedPrivateEndpoints =
            $partialContract.ExpectedPrivateEndpoints
        SkuName = 'P0v4'
        SkuTier = 'PremiumV4'
        Capacity = 1
        ValidationProofMaxAgeMinutes = 60
        ValidationProofClockSkewMinutes = 5
        PreflightMaximumDurationMinutes = 10
        PreflightResultMaxAgeMinutes = 15
        ValidationProofSchemaVersion = 5
        InventorySchemaVersion = 2
        WhatIfEvidenceSchemaVersion = 2
        PreflightResultSchemaVersion = 3
        StatusRelativePath = '.azure\validate-status.json'
        ProofRelativePath = '.azure\validation-proof.json'
        PreflightResultRelativePath = '.azure\preflight-result.json'
        ParametersRelativePath = '.azure\validation.parameters.json'
        TemplateRelativePath = '.transient\azure-validate\main.subscription.json'
        PackageRelativePath = '.transient\azure-validate\function-package.zip'
        InventoryRelativePath = '.azure\validation-inventory.json'
        WhatIfRelativePath = '.azure\validation-whatif.json'
        PartialCreateCount = 9
        PartialModifyCount = 10
        PartialDeleteCount = 0
        PartialIgnoreCount = 5
        PartialNoChangeCount = 18
        PristineCreateCount = 37
        PristineModifyCount = 0
        PristineDeleteCount = 0
        PristineIgnoreCount = 0
        PristineNoChangeCount = 0
    }
}

function Test-ExactPropertySet {
    param(
        [Parameter(Mandatory)][object]$Value,
        [Parameter(Mandatory)][string[]]$Names
    )

    if ($Value -isnot [System.Management.Automation.PSCustomObject]) {
        return $false
    }

    $actual = @($Value.PSObject.Properties.Name)
    if ($actual.Count -ne $Names.Count) {
        return $false
    }

    $expectedSet = [System.Collections.Generic.HashSet[string]]::new(
        [StringComparer]::Ordinal)
    foreach ($name in $Names) {
        [void]$expectedSet.Add($name)
    }

    return @($actual | Where-Object {
        -not $expectedSet.Contains($_)
    }).Count -eq 0
}

function Test-NoDuplicateJsonProperties {
    param([Parameter(Mandatory)][System.Text.Json.JsonElement]$Element)

    if ($Element.ValueKind -eq [System.Text.Json.JsonValueKind]::Object) {
        $names = [System.Collections.Generic.HashSet[string]]::new(
            [StringComparer]::Ordinal)
        foreach ($property in $Element.EnumerateObject()) {
            if (-not $names.Add($property.Name) -or
                -not (Test-NoDuplicateJsonProperties $property.Value)) {
                return $false
            }
        }
    }
    elseif ($Element.ValueKind -eq [System.Text.Json.JsonValueKind]::Array) {
        foreach ($item in $Element.EnumerateArray()) {
            if (-not (Test-NoDuplicateJsonProperties $item)) {
                return $false
            }
        }
    }

    return $true
}

function ConvertFrom-StrictJson {
    param([Parameter(Mandatory)][string]$Json)

    $document = [System.Text.Json.JsonDocument]::Parse($Json)
    try {
        if (-not (Test-NoDuplicateJsonProperties $document.RootElement)) {
            throw 'JSON contains duplicate property names.'
        }
    }
    finally {
        $document.Dispose()
    }

    $convertParameters = @{
        InputObject = $Json
        Depth = 100
        NoEnumerate = $true
    }
    if ((Get-Command ConvertFrom-Json).Parameters.ContainsKey('DateKind')) {
        $convertParameters.DateKind = 'String'
    }
    return ConvertFrom-Json @convertParameters
}

function Get-CanonicalWorkspacePath {
    param(
        [Parameter(Mandatory)][string]$RepositoryRoot,
        [Parameter(Mandatory)][string]$RelativePath
    )

    return Get-WestGovernanceCanonicalRepositoryPath `
        -RepositoryRoot $RepositoryRoot `
        -RelativePath $RelativePath
}

function Open-CanonicalFile {
    param(
        [Parameter(Mandatory)][string]$RepositoryRoot,
        [Parameter(Mandatory)][string]$RelativePath,
        [Parameter(Mandatory)][int64]$MaximumLength
    )

    $path = Get-CanonicalWorkspacePath $RepositoryRoot $RelativePath
    $stream = [IO.FileStream]::new(
        $path,
        [IO.FileMode]::Open,
        [IO.FileAccess]::Read,
        [IO.FileShare]::Read,
        4096,
        [IO.FileOptions]::SequentialScan)
    if ($stream.Length -le 0 -or $stream.Length -gt $MaximumLength) {
        $stream.Dispose()
        throw "Canonical file '$RelativePath' has an invalid length."
    }

    return $stream
}

function Get-StreamSha256 {
    param([Parameter(Mandatory)][IO.Stream]$Stream)

    $Stream.Position = 0
    $sha256 = [Security.Cryptography.SHA256]::Create()
    try {
        return [Convert]::ToHexString($sha256.ComputeHash($Stream))
    }
    finally {
        $sha256.Dispose()
        $Stream.Position = 0
    }
}

function Read-StreamText {
    param([Parameter(Mandatory)][IO.Stream]$Stream)

    $Stream.Position = 0
    $reader = [IO.StreamReader]::new(
        $Stream,
        [Text.UTF8Encoding]::new($false, $true),
        $true,
        4096,
        $true)
    try {
        return $reader.ReadToEnd()
    }
    finally {
        $reader.Dispose()
        $Stream.Position = 0
    }
}

function Get-UsageItems {
    param([Parameter(Mandatory)][object]$Payload)

    if ($Payload -is [System.Array]) {
        return @($Payload)
    }

    if ($Payload -is [System.Management.Automation.PSCustomObject] -and
        $null -ne $Payload.PSObject.Properties['value'] -and
        $Payload.value -is [System.Array]) {
        return @($Payload.value)
    }

    throw 'Microsoft.Web usage payload must be an array or an object with a value array.'
}

function Test-KnownRegionalVmUsageEntry {
    param([Parameter(Mandatory)][object]$Item)

    if ($Item -isnot [System.Management.Automation.PSCustomObject]) {
        return $false
    }

    $nameProperty = $Item.PSObject.Properties['name']
    $unitProperty = $Item.PSObject.Properties['unit']
    $currentProperty = $Item.PSObject.Properties['currentValue']
    $limitProperty = $Item.PSObject.Properties['limit']
    if ($null -eq $nameProperty -or
        $nameProperty.Value -isnot
            [System.Management.Automation.PSCustomObject] -or
        $null -eq $unitProperty -or
        $null -eq $currentProperty -or
        $null -eq $limitProperty) {
        return $false
    }
    $valueProperty = $nameProperty.Value.PSObject.Properties['value']
    $localizedProperty =
        $nameProperty.Value.PSObject.Properties['localizedValue']
    return (
        $null -ne $valueProperty -and
        $null -ne $localizedProperty -and
        [string]$unitProperty.Value -ceq 'Instances' -and
        [string]$valueProperty.Value -ceq '*' -and
        [string]$localizedProperty.Value -ceq 'Total Regional VMs'
    )
}

function ConvertTo-NormalizedQuotaIdentityPart {
    param([AllowNull()][object]$Value)

    if ($null -eq $Value) {
        return ''
    }

    return (
        [regex]::Replace(([string]$Value).Trim(), '\s+', ' ')
    ).ToUpperInvariant()
}

function Test-QuotaIdentityNearMatch {
    param(
        [Parameter(Mandatory)][object]$Item,
        [Parameter(Mandatory)][string]$CanonicalValue,
        [Parameter(Mandatory)][string]$CanonicalLocalizedValue
    )

    if ($Item -isnot [System.Management.Automation.PSCustomObject]) {
        return $false
    }

    $values = [System.Collections.Generic.List[object]]::new()
    $localizedValues = [System.Collections.Generic.List[object]]::new()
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

        $name = $nameProperty.Value
        if ($name -is [System.Management.Automation.PSCustomObject]) {
            $valueProperty = $name.PSObject.Properties['value']
            if ($null -ne $valueProperty) {
                $values.Add($valueProperty.Value)
            }
            $localizedProperty =
                $name.PSObject.Properties['localizedValue']
            if ($null -ne $localizedProperty) {
                $localizedValues.Add($localizedProperty.Value)
            }
        }
        else {
            $values.Add($name)
            $localizedValues.Add($name)
        }
    }

    $normalizedValue = ConvertTo-NormalizedQuotaIdentityPart $CanonicalValue
    $normalizedLocalized = ConvertTo-NormalizedQuotaIdentityPart `
        $CanonicalLocalizedValue
    return (
        @($values | Where-Object {
            (ConvertTo-NormalizedQuotaIdentityPart $_) -ceq
                $normalizedValue
        }).Count -gt 0 -or
        @($localizedValues | Where-Object {
            (ConvertTo-NormalizedQuotaIdentityPart $_) -ceq
                $normalizedLocalized
        }).Count -gt 0
    )
}

function Find-QuotaIdentityCandidates {
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Items,
        [Parameter(Mandatory)][string]$CanonicalValue,
        [Parameter(Mandatory)][string]$CanonicalLocalizedValue
    )

    return @($Items | Where-Object {
        Test-QuotaIdentityNearMatch `
            $_ `
            $CanonicalValue `
            $CanonicalLocalizedValue
    })
}

function Find-RegionalVmUsage {
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Items
    )

    return @($Items | Where-Object {
        Test-KnownRegionalVmUsageEntry $_
    })
}

function Test-JsonInteger {
    param([AllowNull()][object]$Value)

    return (
        $Value -is [byte] -or
        $Value -is [sbyte] -or
        $Value -is [int16] -or
        $Value -is [uint16] -or
        $Value -is [int32] -or
        $Value -is [uint32] -or
        $Value -is [int64]
    )
}

function Get-QuotaTelemetryResult {
    param([Parameter(Mandatory)][object]$Payload)

    $errors = [System.Collections.Generic.List[string]]::new()
    try {
        $items = @(Get-UsageItems $Payload)
    }
    catch {
        $items = @()
        $errors.Add($_.Exception.Message)
    }

    $candidates = @(Find-QuotaIdentityCandidates `
        $items `
        '*' `
        'Total Regional VMs')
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
        $entry = $candidates[0]
        if (-not (Test-KnownRegionalVmUsageEntry $entry)) {
            $errors.Add('Total Regional VMs entry schema is invalid.')
        }
        else {
            $current = $entry.PSObject.Properties['currentValue'].Value
            $limit = $entry.PSObject.Properties['limit'].Value
        }
    }
    if ($candidates.Count -eq 1 -and
        $errors.Count -eq 0) {
        if (-not (Test-JsonInteger $current) -or
            -not (Test-JsonInteger $limit)) {
            $errors.Add('Quota currentValue and limit must be JSON integers.')
        }
        else {
            $currentValue = [int64]$current
            $limitValue = [int64]$limit
            if ($currentValue -ge 0 -and
                $limitValue -gt 0 -and
                $currentValue -lt $limitValue) {
                $candidateDisposition = 'PositiveKnown'
            }
            elseif ($limitValue -eq 0 -and
                    ($currentValue -eq 0 -or $currentValue -eq -1)) {
                $candidateDisposition = 'UnsupportedAdvisory'
            }
            else {
                $errors.Add(
                    'Quota is exhausted, negative, or not an approved unsupported sentinel.')
            }
        }
    }

    return [pscustomobject]@{
        Valid = $errors.Count -eq 0 -and
            $candidateDisposition -cne 'Blocked'
        CandidateDisposition = $candidateDisposition
        EntryCount = $candidates.Count
        CurrentValue = $current
        Limit = $limit
        Errors = @($errors)
    }
}

function Test-KnownMicrosoftWebQuotaLimitEntry {
    param([Parameter(Mandatory)][object]$Item)

    if ($Item -isnot [System.Management.Automation.PSCustomObject]) {
        return $false
    }
    $typeProperty = $Item.PSObject.Properties['type']
    $nameProperty = $Item.PSObject.Properties['name']
    $propertiesProperty = $Item.PSObject.Properties['properties']
    if ($null -eq $typeProperty -or
        $null -eq $nameProperty -or
        $null -eq $propertiesProperty -or
        $propertiesProperty.Value -isnot
            [System.Management.Automation.PSCustomObject]) {
        return $false
    }
    $properties = $propertiesProperty.Value
    $nestedNameProperty = $properties.PSObject.Properties['name']
    $unitProperty = $properties.PSObject.Properties['unit']
    $limitProperty = $properties.PSObject.Properties['limit']
    $applicableProperty =
        $properties.PSObject.Properties['isQuotaApplicable']
    if ($null -eq $nestedNameProperty -or
        $nestedNameProperty.Value -isnot
            [System.Management.Automation.PSCustomObject] -or
        $null -eq $unitProperty -or
        $null -eq $limitProperty -or
        $limitProperty.Value -isnot
            [System.Management.Automation.PSCustomObject] -or
        $null -eq $applicableProperty) {
        return $false
    }
    $valueProperty =
        $nestedNameProperty.Value.PSObject.Properties['value']
    $localizedProperty =
        $nestedNameProperty.Value.PSObject.Properties['localizedValue']
    $limitValueProperty =
        $limitProperty.Value.PSObject.Properties['value']
    return (
        $null -ne $valueProperty -and
        $null -ne $localizedProperty -and
        $null -ne $limitValueProperty -and
        [string]$typeProperty.Value -ceq 'Microsoft.Quota/Quotas' -and
        [string]$nameProperty.Value -ceq '*' -and
        [string]$valueProperty.Value -ceq '*' -and
        [string]$localizedProperty.Value -ceq
            'Total Regional VMs' -and
        [string]$unitProperty.Value -ceq 'Instances' -and
        (Test-JsonInteger $limitValueProperty.Value) -and
        [int64]$limitValueProperty.Value -eq 0 -and
        $applicableProperty.Value -is [bool] -and
        -not $applicableProperty.Value
    )
}

function Get-NoAdjustableMicrosoftWebQuotaResult {
    param([Parameter(Mandatory)][object]$Payload)

    $errors = [System.Collections.Generic.List[string]]::new()
    try {
        $items = @(Get-UsageItems $Payload)
    }
    catch {
        $items = @()
        $errors.Add($_.Exception.Message)
    }

    $candidates = @(Find-QuotaIdentityCandidates `
        $items `
        '*' `
        'Total Regional VMs')
    if ($candidates.Count -eq 0) {
        $errors.Add(
            'Microsoft.Web Total Regional VMs quota identity is missing.')
    }
    elseif ($candidates.Count -gt 1) {
        $errors.Add(
            'Duplicate or near-duplicate Microsoft.Web quota identities are not allowed.')
    }
    elseif (-not (Test-KnownMicrosoftWebQuotaLimitEntry $candidates[0])) {
        $errors.Add('Microsoft.Web quota diagnosis schema is invalid.')
    }
    if ($items.Count -ne 1) {
        $errors.Add(
            'Microsoft.Web quota diagnosis must contain exactly one entry.')
    }

    foreach ($item in $items) {
        if ($item -isnot [System.Management.Automation.PSCustomObject]) {
            $errors.Add('Microsoft.Web quota diagnosis is malformed.')
            break
        }
        $propertiesProperty = $item.PSObject.Properties['properties']
        if ($null -eq $propertiesProperty -or
            $propertiesProperty.Value -isnot
                [System.Management.Automation.PSCustomObject]) {
            $errors.Add('Microsoft.Web quota diagnosis is malformed.')
            break
        }
        $applicableProperty =
            $propertiesProperty.Value.PSObject.Properties[
                'isQuotaApplicable']
        if ($null -eq $applicableProperty -or
            $applicableProperty.Value -isnot [bool]) {
            $errors.Add('Microsoft.Web quota diagnosis is malformed.')
            break
        }
        if ($applicableProperty.Value) {
            $errors.Add(
                'Microsoft.Web quota diagnosis reports an adjustable quota.')
            break
        }
    }

    return [pscustomobject]@{
        Valid = $errors.Count -eq 0
        EntryCount = $candidates.Count
        NoAdjustableQuota = (
            $errors.Count -eq 0 -and $candidates.Count -eq 1)
        Errors = @($errors)
    }
}

function Test-KnownComputeQuotaLimitEntry {
    param([Parameter(Mandatory)][object]$Item)

    if ($Item -isnot [System.Management.Automation.PSCustomObject]) {
        return $false
    }
    $typeProperty = $Item.PSObject.Properties['type']
    $nameProperty = $Item.PSObject.Properties['name']
    $propertiesProperty = $Item.PSObject.Properties['properties']
    if ($null -eq $typeProperty -or
        $null -eq $nameProperty -or
        $null -eq $propertiesProperty -or
        $propertiesProperty.Value -isnot
            [System.Management.Automation.PSCustomObject]) {
        return $false
    }
    $properties = $propertiesProperty.Value
    $nestedNameProperty = $properties.PSObject.Properties['name']
    $unitProperty = $properties.PSObject.Properties['unit']
    $applicableProperty =
        $properties.PSObject.Properties['isQuotaApplicable']
    $limitProperty = $properties.PSObject.Properties['limit']
    if ($null -eq $nestedNameProperty -or
        $nestedNameProperty.Value -isnot
            [System.Management.Automation.PSCustomObject] -or
        $null -eq $unitProperty -or
        $null -eq $applicableProperty -or
        $null -eq $limitProperty -or
        $limitProperty.Value -isnot
            [System.Management.Automation.PSCustomObject]) {
        return $false
    }
    $valueProperty =
        $nestedNameProperty.Value.PSObject.Properties['value']
    $localizedProperty =
        $nestedNameProperty.Value.PSObject.Properties['localizedValue']
    $limitValueProperty =
        $limitProperty.Value.PSObject.Properties['value']
    return (
        $null -ne $valueProperty -and
        $null -ne $localizedProperty -and
        $null -ne $limitValueProperty -and
        [string]$typeProperty.Value -ceq 'Microsoft.Quota/Quotas' -and
        [string]$nameProperty.Value -ceq 'cores' -and
        [string]$valueProperty.Value -ceq 'cores' -and
        [string]$localizedProperty.Value -ceq
            'Total Regional vCPUs' -and
        [string]$unitProperty.Value -ceq 'Count' -and
        $applicableProperty.Value -is [bool] -and
        $applicableProperty.Value -and
        (Test-JsonInteger $limitValueProperty.Value)
    )
}

function Test-KnownComputeQuotaUsageEntry {
    param([Parameter(Mandatory)][object]$Item)

    if ($Item -isnot [System.Management.Automation.PSCustomObject]) {
        return $false
    }
    $typeProperty = $Item.PSObject.Properties['type']
    $nameProperty = $Item.PSObject.Properties['name']
    $propertiesProperty = $Item.PSObject.Properties['properties']
    if ($null -eq $typeProperty -or
        $null -eq $nameProperty -or
        $null -eq $propertiesProperty -or
        $propertiesProperty.Value -isnot
            [System.Management.Automation.PSCustomObject]) {
        return $false
    }
    $properties = $propertiesProperty.Value
    $nestedNameProperty = $properties.PSObject.Properties['name']
    $unitProperty = $properties.PSObject.Properties['unit']
    $applicableProperty =
        $properties.PSObject.Properties['isQuotaApplicable']
    $usagesProperty = $properties.PSObject.Properties['usages']
    if ($null -eq $nestedNameProperty -or
        $nestedNameProperty.Value -isnot
            [System.Management.Automation.PSCustomObject] -or
        $null -eq $unitProperty -or
        $null -eq $applicableProperty -or
        $null -eq $usagesProperty -or
        $usagesProperty.Value -isnot
            [System.Management.Automation.PSCustomObject]) {
        return $false
    }
    $valueProperty =
        $nestedNameProperty.Value.PSObject.Properties['value']
    $localizedProperty =
        $nestedNameProperty.Value.PSObject.Properties['localizedValue']
    $usageValueProperty =
        $usagesProperty.Value.PSObject.Properties['value']
    return (
        $null -ne $valueProperty -and
        $null -ne $localizedProperty -and
        $null -ne $usageValueProperty -and
        [string]$typeProperty.Value -ceq 'Microsoft.Quota/Usages' -and
        [string]$nameProperty.Value -ceq 'cores' -and
        [string]$valueProperty.Value -ceq 'cores' -and
        [string]$localizedProperty.Value -ceq
            'Total Regional vCPUs' -and
        [string]$unitProperty.Value -ceq 'Count' -and
        $applicableProperty.Value -is [bool] -and
        $applicableProperty.Value -and
        (Test-JsonInteger $usageValueProperty.Value)
    )
}

function Get-ComputeCapacityResult {
    param(
        [Parameter(Mandatory)][object]$LimitPayload,
        [Parameter(Mandatory)][object]$UsagePayload
    )

    $errors = [System.Collections.Generic.List[string]]::new()
    try {
        $limitItems = @(Get-UsageItems $LimitPayload)
        $usageItems = @(Get-UsageItems $UsagePayload)
    }
    catch {
        $limitItems = @()
        $usageItems = @()
        $errors.Add($_.Exception.Message)
    }

    $limitCandidates = @(Find-QuotaIdentityCandidates `
        $limitItems `
        'cores' `
        'Total Regional vCPUs')
    $usageCandidates = @(Find-QuotaIdentityCandidates `
        $usageItems `
        'cores' `
        'Total Regional vCPUs')
    if ($limitCandidates.Count -ne 1 -or
        $usageCandidates.Count -ne 1) {
        $errors.Add(
            'Exactly one non-duplicated Compute regional-vCPU limit and usage identity are required.')
    }
    elseif (-not (Test-KnownComputeQuotaLimitEntry $limitCandidates[0]) -or
            -not (Test-KnownComputeQuotaUsageEntry $usageCandidates[0])) {
        $errors.Add('Compute regional-vCPU quota schema is invalid.')
    }

    $current = $null
    $limit = $null
    $available = $null
    if ($errors.Count -eq 0) {
        $limit = $limitCandidates[0].properties.limit.value
        $current = $usageCandidates[0].properties.usages.value
        if ([int64]$limit -lt 0 -or [int64]$current -lt 0) {
            $errors.Add('Compute capacity values must be nonnegative.')
        }
        else {
            $available = [int64]$limit - [int64]$current
            if ($available -lt 1) {
                $errors.Add(
                    'Compute Total Regional vCPUs must have at least one available unit.')
            }
        }
    }

    return [pscustomobject]@{
        Valid = $errors.Count -eq 0
        LimitEntryCount = $limitCandidates.Count
        UsageEntryCount = $usageCandidates.Count
        CurrentValue = $current
        Limit = $limit
        Available = $available
        Errors = @($errors)
    }
}

function Test-Sha256 {
    param([AllowNull()][object]$Value)
    return $Value -is [string] -and $Value -cmatch '^[0-9A-F]{64}$'
}

function Test-FreshValidationTimestamp {
    param(
        [AllowNull()][object]$ValidatedAtUtc,
        [AllowNull()][object]$ExpiresAtUtc,
        [Parameter(Mandatory)][object]$Contract,
        [DateTimeOffset]$NowUtc = [DateTimeOffset]::UtcNow
    )

    $errors = [System.Collections.Generic.List[string]]::new()
    $validated = [DateTimeOffset]::MinValue
    $expires = [DateTimeOffset]::MinValue
    $format = 'yyyy-MM-ddTHH:mm:ss.fffZ'
    $styles = [Globalization.DateTimeStyles]::AssumeUniversal -bor
        [Globalization.DateTimeStyles]::AdjustToUniversal
    $validatedParsed = if ($ValidatedAtUtc -is [DateTimeOffset]) {
        $validated = $ValidatedAtUtc.ToUniversalTime()
        $true
    }
    elseif ($ValidatedAtUtc -is [DateTime]) {
        $validated = [DateTimeOffset]::new(
            $ValidatedAtUtc.ToUniversalTime())
        $true
    }
    elseif ($ValidatedAtUtc -is [string]) {
        [DateTimeOffset]::TryParseExact(
            $ValidatedAtUtc,
            $format,
            [Globalization.CultureInfo]::InvariantCulture,
            $styles,
            [ref]$validated)
    }
    else {
        $false
    }
    if (-not $validatedParsed) {
        $errors.Add('Validation proof timestamp is malformed.')
    }

    $expiresParsed = if ($ExpiresAtUtc -is [DateTimeOffset]) {
        $expires = $ExpiresAtUtc.ToUniversalTime()
        $true
    }
    elseif ($ExpiresAtUtc -is [DateTime]) {
        $expires = [DateTimeOffset]::new(
            $ExpiresAtUtc.ToUniversalTime())
        $true
    }
    elseif ($ExpiresAtUtc -is [string]) {
        [DateTimeOffset]::TryParseExact(
            $ExpiresAtUtc,
            $format,
            [Globalization.CultureInfo]::InvariantCulture,
            $styles,
            [ref]$expires)
    }
    else {
        $false
    }
    if (-not $expiresParsed) {
        $errors.Add('Validation proof expiry is malformed.')
    }

    if ($errors.Count -eq 0) {
        $expectedExpiry = $validated.AddMinutes(
            $Contract.ValidationProofMaxAgeMinutes)
        if ($expires -ne $expectedExpiry) {
            $errors.Add('Validation proof expiry is not canonical.')
        }
        if ($NowUtc -lt $validated.AddMinutes(
                -$Contract.ValidationProofClockSkewMinutes)) {
            $errors.Add('Validation proof timestamp is in the future.')
        }
        if ($NowUtc -gt $expires) {
            $errors.Add('Validation proof is stale.')
        }
    }

    return [pscustomobject]@{
        Valid = $errors.Count -eq 0
        ValidatedAtUtc = if ($validated -eq [DateTimeOffset]::MinValue) {
            $null
        }
        else {
            $validated.ToString($format)
        }
        ExpiresAtUtc = if ($expires -eq [DateTimeOffset]::MinValue) {
            $null
        }
        else {
            $expires.ToString($format)
        }
        Errors = @($errors)
    }
}

function Get-CanonicalUtcTimestampResult {
    param(
        [AllowNull()][object]$Value,
        [Parameter(Mandatory)][string]$Name
    )

    $parsed = [DateTimeOffset]::MinValue
    $format = 'yyyy-MM-ddTHH:mm:ss.fffZ'
    $styles = [Globalization.DateTimeStyles]::AssumeUniversal -bor
        [Globalization.DateTimeStyles]::AdjustToUniversal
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
            $format,
            [Globalization.CultureInfo]::InvariantCulture,
            $styles,
            [ref]$parsed)
    }
    else {
        $false
    }

    return [pscustomobject]@{
        Valid = $valid
        Value = $parsed
        CanonicalValue = if ($valid) {
            $parsed.ToString($format)
        }
        else {
            $null
        }
        Error = if ($valid) {
            $null
        }
        else {
            "$Name timestamp is missing or malformed."
        }
    }
}

function Test-PreflightObservationTimeline {
    param(
        [AllowNull()][object]$StartedAtUtc,
        [AllowNull()][object]$QueryObservedAtUtc,
        [AllowNull()][object]$CompletedAtUtc,
        [AllowNull()][object]$ExpiresAtUtc,
        [AllowNull()][object]$ProofExpiresAtUtc,
        [Parameter(Mandatory)]
        [ValidateSet('PositiveKnown', 'UnsupportedAdvisory', 'Blocked')]
        [string]$QuotaCandidateDisposition,
        [Parameter(Mandatory)][object]$Contract,
        [DateTimeOffset]$NowUtc = [DateTimeOffset]::UtcNow
    )

    $errors = [System.Collections.Generic.List[string]]::new()
    $queryNames = @(
        'p0v4SkuLocations',
        'microsoftWebUsage',
        'microsoftWebQuotaDiagnosis',
        'computeQuotaLimit',
        'computeQuotaUsage'
    )
    if (-not (Test-ExactPropertySet $QueryObservedAtUtc $queryNames)) {
        $errors.Add('Preflight query timestamp schema is invalid.')
        return [pscustomobject]@{
            Valid = $false
            StartedAtUtc = $null
            QueryObservedAtUtc = $null
            CompletedAtUtc = $null
            ExpiresAtUtc = $null
            Errors = @($errors)
        }
    }

    $started = Get-CanonicalUtcTimestampResult `
        $StartedAtUtc `
        'Preflight start'
    $completed = Get-CanonicalUtcTimestampResult `
        $CompletedAtUtc `
        'Preflight completion'
    $expires = Get-CanonicalUtcTimestampResult `
        $ExpiresAtUtc `
        'Preflight expiry'
    $proofExpires = Get-CanonicalUtcTimestampResult `
        $ProofExpiresAtUtc `
        'Validation proof expiry'
    foreach ($result in @($started, $completed, $expires, $proofExpires)) {
        if (-not $result.Valid) {
            $errors.Add($result.Error)
        }
    }

    $requiredQueries = [System.Collections.Generic.HashSet[string]]::new(
        [StringComparer]::Ordinal)
    [void]$requiredQueries.Add('p0v4SkuLocations')
    [void]$requiredQueries.Add('microsoftWebUsage')
    if ($QuotaCandidateDisposition -ceq 'UnsupportedAdvisory') {
        [void]$requiredQueries.Add('microsoftWebQuotaDiagnosis')
        [void]$requiredQueries.Add('computeQuotaLimit')
        [void]$requiredQueries.Add('computeQuotaUsage')
    }

    $parsedQueries = @{}
    $canonicalQueries = [ordered]@{}
    foreach ($queryName in $queryNames) {
        $rawValue = $QueryObservedAtUtc.PSObject.Properties[
            $queryName].Value
        if ($null -eq $rawValue) {
            $canonicalQueries[$queryName] = $null
            if ($requiredQueries.Contains($queryName)) {
                $errors.Add(
                    "Required query '$queryName' timestamp is missing.")
            }
            continue
        }

        $queryTimestamp = Get-CanonicalUtcTimestampResult `
            $rawValue `
            "Query '$queryName'"
        if (-not $queryTimestamp.Valid) {
            $errors.Add($queryTimestamp.Error)
            $canonicalQueries[$queryName] = $null
            continue
        }
        $parsedQueries[$queryName] = $queryTimestamp.Value
        $canonicalQueries[$queryName] =
            $queryTimestamp.CanonicalValue
    }

    if ($started.Valid -and $completed.Valid) {
        if ($completed.Value -lt $started.Value) {
            $errors.Add(
                'Preflight completion precedes the preflight start.')
        }
        if ($completed.Value -gt $started.Value.AddMinutes(
                $Contract.PreflightMaximumDurationMinutes)) {
            $errors.Add('Preflight duration exceeds the canonical maximum.')
        }
        foreach ($queryName in $parsedQueries.Keys) {
            $queryTimestamp = $parsedQueries[$queryName]
            if ($queryTimestamp -lt $started.Value -or
                $queryTimestamp -gt $completed.Value) {
                $errors.Add(
                    "Query '$queryName' timestamp is outside the preflight interval.")
            }
        }
        if ($NowUtc -lt $completed.Value.AddMinutes(
                -$Contract.ValidationProofClockSkewMinutes)) {
            $errors.Add('Preflight completion timestamp is in the future.')
        }
    }

    if ($completed.Valid -and $proofExpires.Valid -and $expires.Valid) {
        if ($proofExpires.Value -lt $completed.Value) {
            $errors.Add(
                'Validation proof expired before preflight completion.')
        }
        $expectedExpiry = $completed.Value.AddMinutes(
            $Contract.PreflightResultMaxAgeMinutes)
        if ($proofExpires.Value -lt $expectedExpiry) {
            $expectedExpiry = $proofExpires.Value
        }
        if ($expires.Value -ne $expectedExpiry) {
            $errors.Add('Preflight result expiry is inconsistent.')
        }
        if ($NowUtc -gt $expires.Value) {
            $errors.Add('Preflight attempt evidence is stale.')
        }
    }

    return [pscustomobject]@{
        Valid = $errors.Count -eq 0
        StartedAtUtc = $started.CanonicalValue
        QueryObservedAtUtc = [pscustomobject]$canonicalQueries
        CompletedAtUtc = $completed.CanonicalValue
        ExpiresAtUtc = $expires.CanonicalValue
        Errors = @($errors)
    }
}

function New-PreflightAttemptEvidence {
    param(
        [Parameter(Mandatory)][object]$Timeline,
        [Parameter(Mandatory)]
        [ValidateSet(
            'Pristine',
            'PartialResume',
            'PartialResumeOverlay',
            'Unknown'
        )]
        [string]$Mode,
        [Parameter(Mandatory)][string]$ProofSha256,
        [Parameter(Mandatory)][string]$InventorySha256,
        [Parameter(Mandatory)][string]$InventoryStateSha256,
        [Parameter(Mandatory)][string]$WhatIfSha256,
        [Parameter(Mandatory)][string]$WhatIfTupleSha256,
        [Parameter(Mandatory)][bool]$IndependentReviewRequired,
        [Parameter(Mandatory)]
        [ValidateSet('PositiveKnown', 'UnsupportedAdvisory', 'Blocked')]
        [string]$QuotaCandidateDisposition,
        [Parameter(Mandatory)]
        [ValidateSet('PositiveKnown', 'UnsupportedAdvisory', 'Blocked')]
        [string]$QuotaDisposition,
        [Parameter(Mandatory)][bool]$ReadyForArmValidation,
        [Parameter(Mandatory)][bool]$ReadyForDeployment,
        [Parameter(Mandatory)][ValidateSet(0, 1)][int]$ExitCode,
        [Parameter(Mandatory)][object]$Contract
    )

    return [pscustomobject][ordered]@{
        schemaVersion = [int64]$Contract.PreflightResultSchemaVersion
        workflow = 'west-preflight'
        startedAtUtc = $Timeline.StartedAtUtc
        queryObservedAtUtc = $Timeline.QueryObservedAtUtc
        completedAtUtc = $Timeline.CompletedAtUtc
        expiresAtUtc = $Timeline.ExpiresAtUtc
        mode = $Mode
        proofSha256 = $ProofSha256
        inventorySha256 = $InventorySha256
        inventoryStateSha256 = $InventoryStateSha256
        whatIfSha256 = $WhatIfSha256
        whatIfTupleSha256 = $WhatIfTupleSha256
        independentReviewRequired = $IndependentReviewRequired
        quotaCandidateDisposition = $QuotaCandidateDisposition
        quotaDisposition = $QuotaDisposition
        readyForArmValidation = $ReadyForArmValidation
        readyForDeployment = $ReadyForDeployment
        exitCode = [int64]$ExitCode
    }
}

function Test-PreflightAttemptEvidence {
    param(
        [Parameter(Mandatory)][object]$Attempt,
        [AllowNull()][object]$ProofExpiresAtUtc,
        [Parameter(Mandatory)][hashtable]$ExpectedDigests,
        [Parameter(Mandatory)][object]$Contract,
        [DateTimeOffset]$NowUtc = [DateTimeOffset]::UtcNow
    )

    $errors = [System.Collections.Generic.List[string]]::new()
    $properties = @(
        'schemaVersion',
        'workflow',
        'startedAtUtc',
        'queryObservedAtUtc',
        'completedAtUtc',
        'expiresAtUtc',
        'mode',
        'proofSha256',
        'inventorySha256',
        'inventoryStateSha256',
        'whatIfSha256',
        'whatIfTupleSha256',
        'independentReviewRequired',
        'quotaCandidateDisposition',
        'quotaDisposition',
        'readyForArmValidation',
        'readyForDeployment',
        'exitCode'
    )
    if (-not (Test-ExactPropertySet $Attempt $properties)) {
        $errors.Add('Preflight attempt evidence schema is invalid.')
        return [pscustomobject]@{
            Valid = $false
            Errors = @($errors)
        }
    }

    if (-not (Test-JsonInteger $Attempt.schemaVersion) -or
        [int64]$Attempt.schemaVersion -ne
            $Contract.PreflightResultSchemaVersion -or
        $Attempt.workflow -cne 'west-preflight') {
        $errors.Add('Preflight attempt evidence identity is invalid.')
    }
    if ($Attempt.mode -cnotin @(
        'Pristine',
        'PartialResume',
        'PartialResumeOverlay',
        'Unknown'
    ) -or
        -not (Test-Sha256 $Attempt.proofSha256) -or
        -not (Test-Sha256 $Attempt.inventorySha256) -or
        -not (Test-Sha256 $Attempt.inventoryStateSha256) -or
        -not (Test-Sha256 $Attempt.whatIfSha256) -or
        -not (Test-Sha256 $Attempt.whatIfTupleSha256) -or
        $Attempt.independentReviewRequired -isnot [bool] -or
        ($Attempt.mode -ceq 'PartialResume' -and
         -not $Attempt.independentReviewRequired) -or
        ($Attempt.mode -ceq 'PartialResumeOverlay' -and
         $Attempt.independentReviewRequired) -or
        ($Attempt.mode -ceq 'Pristine' -and
         $Attempt.independentReviewRequired) -or
        ($Attempt.mode -ceq 'Unknown' -and
         -not $Attempt.independentReviewRequired)) {
        $errors.Add('Preflight attempt proof binding is invalid.')
    }
    foreach ($binding in @(
        @{
            Actual = $Attempt.proofSha256
            Expected = $ExpectedDigests.Proof
        },
        @{
            Actual = $Attempt.inventorySha256
            Expected = $ExpectedDigests.Inventory
        },
        @{
            Actual = $Attempt.inventoryStateSha256
            Expected = $ExpectedDigests.InventoryState
        },
        @{
            Actual = $Attempt.whatIfSha256
            Expected = $ExpectedDigests.WhatIf
        },
        @{
            Actual = $Attempt.whatIfTupleSha256
            Expected = $ExpectedDigests.WhatIfTuple
        }
    )) {
        if ($binding.Actual -cne $binding.Expected) {
            $errors.Add(
                'Preflight attempt digest binding is invalid.')
            break
        }
    }

    $candidate = [string]$Attempt.quotaCandidateDisposition
    $disposition = [string]$Attempt.quotaDisposition
    if ($candidate -cnotin @(
        'PositiveKnown',
        'UnsupportedAdvisory',
        'Blocked'
    ) -or
        $disposition -cnotin @(
            'PositiveKnown',
            'UnsupportedAdvisory',
            'Blocked'
        )) {
        $errors.Add('Preflight attempt disposition is invalid.')
    }

    $timeline = Test-PreflightObservationTimeline `
        -StartedAtUtc $Attempt.startedAtUtc `
        -QueryObservedAtUtc $Attempt.queryObservedAtUtc `
        -CompletedAtUtc $Attempt.completedAtUtc `
        -ExpiresAtUtc $Attempt.expiresAtUtc `
        -ProofExpiresAtUtc $ProofExpiresAtUtc `
        -QuotaCandidateDisposition $candidate `
        -Contract $Contract `
        -NowUtc $NowUtc
    foreach ($timelineError in $timeline.Errors) {
        $errors.Add($timelineError)
    }

    if ($Attempt.readyForArmValidation -isnot [bool] -or
        $Attempt.readyForDeployment -isnot [bool] -or
        -not (Test-JsonInteger $Attempt.exitCode) -or
        [int64]$Attempt.exitCode -notin @(0, 1)) {
        $errors.Add('Preflight attempt result types are invalid.')
    }
    else {
        $accepted = $disposition -cin @(
            'PositiveKnown',
            'UnsupportedAdvisory'
        )
        $deploymentAccepted = (
            $accepted -and
            -not $Attempt.independentReviewRequired
        )
        if ($Attempt.readyForDeployment -ne $deploymentAccepted -or
            [int64]$Attempt.exitCode -ne $(
                if ($deploymentAccepted) { 0 } else { 1 }) -or
            ($Attempt.readyForDeployment -and
             -not $Attempt.readyForArmValidation) -or
            ($accepted -and $candidate -cne $disposition)) {
            $errors.Add(
                'Preflight attempt disposition, readiness, and exit code are inconsistent.')
        }
    }

    return [pscustomobject]@{
        Valid = $errors.Count -eq 0
        Errors = @($errors)
    }
}

function Write-CanonicalRepositoryArtifact {
    param(
        [Parameter(Mandatory)][string]$RepositoryRoot,
        [Parameter(Mandatory)][string]$RelativePath,
        [Parameter(Mandatory)][string]$Json
    )

    $path = Get-WestGovernanceCanonicalRepositoryPath `
        -RepositoryRoot $RepositoryRoot `
        -RelativePath $RelativePath `
        -AllowMissingLeaf

    $stagingPath = "$path.new"
    try {
        [IO.File]::WriteAllText(
            $stagingPath,
            $Json + [Environment]::NewLine,
            [Text.UTF8Encoding]::new($false))
        [IO.File]::Move($stagingPath, $path, $true)
    }
    finally {
        if (Test-Path -LiteralPath $stagingPath) {
            Remove-Item -LiteralPath $stagingPath -Force
        }
    }
    return $path
}

function Write-CanonicalPreflightResult {
    param(
        [Parameter(Mandatory)][string]$RepositoryRoot,
        [Parameter(Mandatory)][object]$Contract,
        [Parameter(Mandatory)][string]$Json
    )

    $null = Write-CanonicalRepositoryArtifact `
        -RepositoryRoot $RepositoryRoot `
        -RelativePath $Contract.PreflightResultRelativePath `
        -Json $Json
}

function Test-ValidationEvidence {
    param(
        [Parameter(Mandatory)][object]$Status,
        [Parameter(Mandatory)][object]$Proof,
        [Parameter(Mandatory)][object]$Inventory,
        [Parameter(Mandatory)][object]$WhatIfEvidence,
        [Parameter(Mandatory)][object]$LiveInventory,
        [Parameter(Mandatory)][hashtable]$ActualDigests,
        [Parameter(Mandatory)][object]$Contract,
        [DateTimeOffset]$NowUtc = [DateTimeOffset]::UtcNow
    )

    $errors = [System.Collections.Generic.List[string]]::new()
    if (-not (Test-ExactPropertySet $Status @('completedStep')) -or
        $Status.completedStep -cne 'UpdateStatus') {
        $errors.Add('Official Azure Validate status is not UpdateStatus.')
    }

    $proofProperties = @(
        'schemaVersion',
        'workflow',
        'mode',
        'validatedAtUtc',
        'expiresAtUtc',
        'subscriptionId',
        'deploymentName',
        'scope',
        'location',
        'resourceGroupName',
        'template',
        'parameters',
        'package',
        'inventory',
        'target',
        'armValidation',
        'whatIf',
        'review',
        'preflight'
    )
    if (-not (Test-ExactPropertySet $Proof $proofProperties)) {
        $errors.Add('Validation proof has an unexpected schema.')
        return [pscustomobject]@{
            Valid = $false
            DeploymentName = $null
            Mode = $null
            ValidatedAtUtc = $null
            ExpiresAtUtc = $null
            InventoryStateSha256 = $null
            WhatIfTupleSha256 = $null
            IndependentReviewRequired = $true
            Errors = @($errors)
        }
    }

    if (-not (Test-JsonInteger $Proof.schemaVersion) -or
        [int64]$Proof.schemaVersion -ne
            $Contract.ValidationProofSchemaVersion -or
        $Proof.workflow -cne 'azure-validate' -or
        $Proof.mode -cnotin @('Pristine', 'PartialResume')) {
        $errors.Add('Validation proof identity is invalid.')
    }

    $timestampResult = Test-FreshValidationTimestamp `
        $Proof.validatedAtUtc `
        $Proof.expiresAtUtc `
        $Contract `
        $NowUtc
    foreach ($timestampError in $timestampResult.Errors) {
        $errors.Add($timestampError)
    }

    foreach ($binding in @(
        @{ Actual = $Proof.subscriptionId; Expected = $Contract.SubscriptionId; Name = 'subscription' },
        @{ Actual = $Proof.deploymentName; Expected = $Contract.DeploymentName; Name = 'deployment name' },
        @{ Actual = $Proof.scope; Expected = 'subscription'; Name = 'scope' },
        @{ Actual = $Proof.location; Expected = $Contract.Location; Name = 'location' },
        @{ Actual = $Proof.resourceGroupName; Expected = $Contract.ResourceGroupName; Name = 'resource group' }
    )) {
        if ($binding.Actual -cne $binding.Expected) {
            $errors.Add("Validation proof $($binding.Name) is not canonical.")
        }
    }

    foreach ($artifact in @(
        @{ Name = 'template'; Value = $Proof.template; Path = $Contract.TemplateRelativePath; Digest = $ActualDigests.Template },
        @{ Name = 'parameters'; Value = $Proof.parameters; Path = $Contract.ParametersRelativePath; Digest = $ActualDigests.Parameters },
        @{ Name = 'package'; Value = $Proof.package; Path = $Contract.PackageRelativePath; Digest = $ActualDigests.Package }
    )) {
        if (-not (Test-ExactPropertySet $artifact.Value @('path', 'sha256')) -or
            $artifact.Value.path -cne $artifact.Path -or
            -not (Test-Sha256 $artifact.Value.sha256) -or
            $artifact.Value.sha256 -cne $artifact.Digest) {
            $errors.Add("Validation proof $($artifact.Name) binding is invalid.")
        }
    }

    if (-not (Test-ExactPropertySet $Proof.inventory @(
        'path',
        'sha256',
        'stateSha256',
        'schemaVersion'
    )) -or
        $Proof.inventory.path -cne $Contract.InventoryRelativePath -or
        -not (Test-Sha256 $Proof.inventory.sha256) -or
        $Proof.inventory.sha256 -cne $ActualDigests.Inventory -or
        -not (Test-Sha256 $Proof.inventory.stateSha256) -or
        -not (Test-JsonInteger $Proof.inventory.schemaVersion) -or
        [int64]$Proof.inventory.schemaVersion -ne
            $Contract.InventorySchemaVersion) {
        $errors.Add('Validation proof inventory binding is invalid.')
    }

    $targetProperties = @(
        'skuName',
        'skuTier',
        'capacity',
        'functionAppName',
        'hostingPlanName',
        'hostStorageAccountName',
        'targetStorageAccountName',
        'targetShareName',
        'virtualNetworkName',
        'logAnalyticsWorkspaceName',
        'applicationInsightsName'
    )
    if (-not (Test-ExactPropertySet $Proof.target $targetProperties)) {
        $errors.Add('Validation proof target schema is invalid.')
    }
    else {
        foreach ($binding in @(
            @{ Actual = $Proof.target.skuName; Expected = $Contract.SkuName; Name = 'SKU' },
            @{ Actual = $Proof.target.skuTier; Expected = $Contract.SkuTier; Name = 'SKU tier' },
            @{ Actual = $Proof.target.functionAppName; Expected = $Contract.FunctionAppName; Name = 'Function name' },
            @{ Actual = $Proof.target.hostingPlanName; Expected = $Contract.HostingPlanName; Name = 'plan name' },
            @{ Actual = $Proof.target.hostStorageAccountName; Expected = $Contract.HostStorageAccountName; Name = 'host storage name' },
            @{ Actual = $Proof.target.targetStorageAccountName; Expected = $Contract.TargetStorageAccountName; Name = 'target storage name' },
            @{ Actual = $Proof.target.targetShareName; Expected = $Contract.TargetShareName; Name = 'share name' },
            @{ Actual = $Proof.target.virtualNetworkName; Expected = $Contract.VirtualNetworkName; Name = 'VNet name' },
            @{ Actual = $Proof.target.logAnalyticsWorkspaceName; Expected = $Contract.LogAnalyticsWorkspaceName; Name = 'Log Analytics name' },
            @{ Actual = $Proof.target.applicationInsightsName; Expected = $Contract.ApplicationInsightsName; Name = 'Application Insights name' }
        )) {
            if ($binding.Actual -cne $binding.Expected) {
                $errors.Add("Validation proof $($binding.Name) is not canonical.")
            }
        }
        if (-not (Test-JsonInteger $Proof.target.capacity) -or
            [int64]$Proof.target.capacity -ne $Contract.Capacity) {
            $errors.Add('Validation proof capacity is not canonical.')
        }
    }

    if (-not (Test-ExactPropertySet $Proof.armValidation @(
        'passed',
        'validationLevel'
    )) -or
        $Proof.armValidation.passed -isnot [bool] -or
        -not $Proof.armValidation.passed -or
        $Proof.armValidation.validationLevel -cne 'Provider') {
        $errors.Add('ARM validation evidence is invalid.')
    }

    if (-not (Test-ExactPropertySet $Proof.whatIf @(
        'path',
        'sha256',
        'tupleSha256',
        'resultFormat',
        'create',
        'modify',
        'delete',
        'ignore',
        'noChange'
    )) -or
        $Proof.whatIf.path -cne $Contract.WhatIfRelativePath -or
        -not (Test-Sha256 $Proof.whatIf.sha256) -or
        $Proof.whatIf.sha256 -cne $ActualDigests.WhatIf -or
        -not (Test-Sha256 $Proof.whatIf.tupleSha256) -or
        $Proof.whatIf.resultFormat -cne 'FullResourcePayloads' -or
        -not (Test-JsonInteger $Proof.whatIf.create) -or
        -not (Test-JsonInteger $Proof.whatIf.modify) -or
        -not (Test-JsonInteger $Proof.whatIf.delete) -or
        -not (Test-JsonInteger $Proof.whatIf.ignore) -or
        -not (Test-JsonInteger $Proof.whatIf.noChange)) {
        $errors.Add('What-if proof binding is invalid.')
    }

    $expectedCounts = if ($Proof.mode -ceq 'Pristine') {
        [pscustomobject]@{
            Create = $Contract.PristineCreateCount
            Modify = $Contract.PristineModifyCount
            Delete = $Contract.PristineDeleteCount
            Ignore = $Contract.PristineIgnoreCount
            NoChange = $Contract.PristineNoChangeCount
        }
    }
    else {
        [pscustomobject]@{
            Create = $Contract.PartialCreateCount
            Modify = $Contract.PartialModifyCount
            Delete = $Contract.PartialDeleteCount
            Ignore = $Contract.PartialIgnoreCount
            NoChange = $Contract.PartialNoChangeCount
        }
    }
    foreach ($name in @('Create', 'Modify', 'Delete', 'Ignore', 'NoChange')) {
        $proofName = if ($name -ceq 'NoChange') { 'noChange' } else {
            $name.ToLowerInvariant()
        }
        if ([int64]$Proof.whatIf.$proofName -ne $expectedCounts.$name) {
            $errors.Add("What-if $name count is not canonical.")
        }
    }

    if (-not (Test-ExactPropertySet $Inventory @(
        'schemaVersion',
        'workflow',
        'observedAtUtc',
        'stateSha256',
        'state'
    )) -or
        -not (Test-JsonInteger $Inventory.schemaVersion) -or
        [int64]$Inventory.schemaVersion -ne
            $Contract.InventorySchemaVersion -or
        $Inventory.workflow -cne 'west-deployment-inventory' -or
        $Inventory.state.mode -cne $Proof.mode -or
        $Inventory.stateSha256 -cne $Proof.inventory.stateSha256 -or
        -not (Test-JsonInteger $LiveInventory.schemaVersion) -or
        [int64]$LiveInventory.schemaVersion -ne
            $Contract.InventorySchemaVersion -or
        $LiveInventory.state.mode -cne $Proof.mode -or
        $LiveInventory.stateSha256 -cne $Inventory.stateSha256) {
        $errors.Add('Inventory artifact or live-state binding is invalid.')
    }
    else {
        $inventoryObserved = Get-CanonicalUtcTimestampResult `
            $Inventory.observedAtUtc `
            'Inventory observation timestamp'
        if (-not $inventoryObserved.Valid) {
            foreach ($inventoryTimestampError in $inventoryObserved.Errors) {
                $errors.Add($inventoryTimestampError)
            }
        }
        elseif ($null -ne $timestampResult.ValidatedAtUtc) {
            $validatedAt = [DateTimeOffset]::ParseExact(
                $timestampResult.ValidatedAtUtc,
                'yyyy-MM-ddTHH:mm:ss.fffZ',
                [Globalization.CultureInfo]::InvariantCulture)
            if ($inventoryObserved.Value -gt $validatedAt -or
                $inventoryObserved.Value -lt
                    $validatedAt.AddMinutes(
                        -$Contract.ValidationProofMaxAgeMinutes)) {
                $errors.Add(
                    'Inventory observation is outside the validation window.')
            }
        }
        $inventoryResult = if ($Proof.mode -ceq 'Pristine') {
            Test-WestPristineInventory `
                $Inventory (Get-WestPartialResumeContract)
        }
        else {
            Test-WestPartialResumeInventory `
                $Inventory (Get-WestPartialResumeContract)
        }
        if (-not $inventoryResult.Valid) {
            foreach ($inventoryError in $inventoryResult.Errors) {
                $errors.Add($inventoryError)
            }
        }
    }

    if (-not (Test-ExactPropertySet $WhatIfEvidence @(
        'schemaVersion',
        'workflow',
        'capturedAtUtc',
        'expiresAtUtc',
        'subscriptionId',
        'resourceGroupName',
        'deploymentName',
        'scope',
        'location',
        'mode',
        'template',
        'parameters',
        'package',
        'inventory',
        'resultFormat',
        'counts',
        'tupleSha256',
        'tuples',
        'result'
    )) -or
        -not (Test-JsonInteger $WhatIfEvidence.schemaVersion) -or
        [int64]$WhatIfEvidence.schemaVersion -ne
            $Contract.WhatIfEvidenceSchemaVersion -or
        $WhatIfEvidence.workflow -cne 'west-full-what-if' -or
        $WhatIfEvidence.subscriptionId -cne $Contract.SubscriptionId -or
        $WhatIfEvidence.resourceGroupName -cne
            $Contract.ResourceGroupName -or
        $WhatIfEvidence.deploymentName -cne $Contract.DeploymentName -or
        $WhatIfEvidence.scope -cne 'subscription' -or
        $WhatIfEvidence.location -cne $Contract.Location -or
        $WhatIfEvidence.mode -cne $Proof.mode -or
        $WhatIfEvidence.resultFormat -cne 'FullResourcePayloads' -or
        $WhatIfEvidence.capturedAtUtc -cne $Proof.validatedAtUtc -or
        $WhatIfEvidence.expiresAtUtc -cne $Proof.expiresAtUtc -or
        -not (Test-ExactPropertySet $WhatIfEvidence.template @(
            'path',
            'sha256'
        )) -or
        $WhatIfEvidence.template.path -cne
            $Contract.TemplateRelativePath -or
        $WhatIfEvidence.template.sha256 -cne $ActualDigests.Template -or
        $WhatIfEvidence.template.sha256 -cne $Proof.template.sha256 -or
        -not (Test-ExactPropertySet $WhatIfEvidence.parameters @(
            'path',
            'sha256'
        )) -or
        $WhatIfEvidence.parameters.path -cne
            $Contract.ParametersRelativePath -or
        $WhatIfEvidence.parameters.sha256 -cne
            $ActualDigests.Parameters -or
        $WhatIfEvidence.parameters.sha256 -cne
            $Proof.parameters.sha256 -or
        -not (Test-ExactPropertySet $WhatIfEvidence.package @(
            'path',
            'sha256'
        )) -or
        $WhatIfEvidence.package.path -cne $Contract.PackageRelativePath -or
        $WhatIfEvidence.package.sha256 -cne $ActualDigests.Package -or
        $WhatIfEvidence.package.sha256 -cne $Proof.package.sha256 -or
        -not (Test-ExactPropertySet $WhatIfEvidence.inventory @(
            'path',
            'sha256',
            'stateSha256',
            'schemaVersion'
        )) -or
        $WhatIfEvidence.inventory.path -cne
            $Contract.InventoryRelativePath -or
        $WhatIfEvidence.inventory.sha256 -cne $ActualDigests.Inventory -or
        $WhatIfEvidence.inventory.sha256 -cne $Proof.inventory.sha256 -or
        $WhatIfEvidence.inventory.stateSha256 -cne
            $Inventory.stateSha256 -or
        -not (Test-JsonInteger `
            $WhatIfEvidence.inventory.schemaVersion) -or
        [int64]$WhatIfEvidence.inventory.schemaVersion -ne
            $Contract.InventorySchemaVersion -or
        -not (Test-ExactPropertySet $WhatIfEvidence.counts @(
            'Create',
            'Modify',
            'Delete',
            'Ignore',
            'NoChange'
        ))) {
        $errors.Add('Full what-if artifact schema or mode is invalid.')
    }
    else {
        $actualTuples = @(
            ConvertTo-WestWhatIfTuples $WhatIfEvidence.result)
        $tupleHash = Get-WestTextSha256 (
            ConvertTo-WestCanonicalJson $actualTuples)
        if ($tupleHash -cne $WhatIfEvidence.tupleSha256 -or
            $tupleHash -cne $Proof.whatIf.tupleSha256 -or
            (ConvertTo-WestCanonicalJson $actualTuples) -cne
                (ConvertTo-WestCanonicalJson $WhatIfEvidence.tuples)) {
            $errors.Add('Full what-if tuple binding is invalid.')
        }
        $actualCounts = Get-WestWhatIfCounts $WhatIfEvidence.result
        foreach ($name in @(
            'Create',
            'Modify',
            'Delete',
            'Ignore',
            'NoChange'
        )) {
            $proofName = if ($name -ceq 'NoChange') {
                'noChange'
            }
            else {
                $name.ToLowerInvariant()
            }
            if (-not (Test-JsonInteger $WhatIfEvidence.counts.$name) -or
                [int64]$WhatIfEvidence.counts.$name -ne
                    $actualCounts.$name -or
                [int64]$WhatIfEvidence.counts.$name -ne
                    [int64]$Proof.whatIf.$proofName) {
                $errors.Add(
                    "Full what-if $name count binding is invalid.")
            }
        }
        $whatIfResult = if ($Proof.mode -ceq 'Pristine') {
            Test-WestPristineWhatIf `
                $WhatIfEvidence.result (Get-WestPartialResumeContract)
        }
        else {
            Test-WestPartialResumeWhatIf `
                $WhatIfEvidence.result `
                $Inventory `
                (Get-WestPartialResumeContract)
        }
        if (-not $whatIfResult.Valid) {
            foreach ($whatIfError in $whatIfResult.Errors) {
                $errors.Add($whatIfError)
            }
        }
    }

    if (-not (Test-ExactPropertySet $Proof.review @(
        'required',
        'status'
    )) -or
        $Proof.review.required -isnot [bool] -or
        ($Proof.mode -ceq 'PartialResume' -and
         (-not $Proof.review.required -or
          $Proof.review.status -cne 'PendingIndependentReview')) -or
        ($Proof.mode -ceq 'Pristine' -and
         ($Proof.review.required -or
          $Proof.review.status -cne 'NotRequired'))) {
        $errors.Add('Independent-review proof state is invalid.')
    }

    if (-not (Test-ExactPropertySet $Proof.preflight @(
        'resultPath',
        'attemptSchemaVersion',
        'maximumDurationMinutes',
        'resultMaxAgeMinutes',
        'clockSkewMinutes'
    )) -or
        $Proof.preflight.resultPath -cne
            $Contract.PreflightResultRelativePath -or
        -not (Test-JsonInteger $Proof.preflight.attemptSchemaVersion) -or
        [int64]$Proof.preflight.attemptSchemaVersion -ne
            $Contract.PreflightResultSchemaVersion -or
        -not (Test-JsonInteger $Proof.preflight.maximumDurationMinutes) -or
        [int64]$Proof.preflight.maximumDurationMinutes -ne
            $Contract.PreflightMaximumDurationMinutes -or
        -not (Test-JsonInteger $Proof.preflight.resultMaxAgeMinutes) -or
        [int64]$Proof.preflight.resultMaxAgeMinutes -ne
            $Contract.PreflightResultMaxAgeMinutes -or
        -not (Test-JsonInteger $Proof.preflight.clockSkewMinutes) -or
        [int64]$Proof.preflight.clockSkewMinutes -ne
            $Contract.ValidationProofClockSkewMinutes) {
        $errors.Add('Preflight attempt evidence contract is invalid.')
    }

    return [pscustomobject]@{
        Valid = $errors.Count -eq 0
        DeploymentName = $Proof.deploymentName
        Mode = $Proof.mode
        ValidatedAtUtc = $timestampResult.ValidatedAtUtc
        ExpiresAtUtc = $timestampResult.ExpiresAtUtc
        InventoryStateSha256 = $Proof.inventory.stateSha256
        WhatIfTupleSha256 = $Proof.whatIf.tupleSha256
        IndependentReviewRequired = $Proof.review.required
        Errors = @($errors)
    }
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
        return @($Resources.PSObject.Properties | ForEach-Object { $_.Value })
    }
    if ($Resources -is [System.Array]) {
        return @($Resources)
    }

    throw "ARM template 'resources' must be an array or object."
}

function Test-CanonicalTemplateContract {
    param(
        [Parameter(Mandatory)][object]$Template,
        [Parameter(Mandatory)][object]$Parameters,
        [Parameter(Mandatory)][object]$Contract
    )

    $errors = [System.Collections.Generic.List[string]]::new()
    if ([string]$Template.'$schema' -notmatch 'subscriptionDeploymentTemplate') {
        $errors.Add('Compiled template is not subscription scoped.')
    }

    if (-not (Test-ExactPropertySet $Parameters @(
        '$schema',
        'contentVersion',
        'parameters'
    )) -or
        -not (Test-ExactPropertySet $Parameters.parameters @(
            'location',
            'resourceGroupName',
            'tags'
        )) -or
        $Parameters.parameters.location.value -cne $Contract.Location -or
        $Parameters.parameters.resourceGroupName.value -cne $Contract.ResourceGroupName -or
        @($Parameters.parameters.tags.value.PSObject.Properties).Count -ne 0) {
        $errors.Add('Validation parameters are not the canonical wrapper inputs.')
    }

    try {
        $topResources = @(Get-ArmResources $Template.resources)
        $resourceGroups = @(
            $topResources |
                Where-Object type -eq 'Microsoft.Resources/resourceGroups')
        $deployments = @(
            $topResources |
                Where-Object type -eq 'Microsoft.Resources/deployments')
        $applicationDeployment = @(
            $deployments |
                Where-Object name -eq 'west-us-2-function-redesign')
        $protectionDeployment = @(
            $deployments |
                Where-Object name -eq 'apply-resource-group-protection')
        if ($topResources.Count -ne 3 -or
            $resourceGroups.Count -ne 1 -or
            $applicationDeployment.Count -ne 1 -or
            $protectionDeployment.Count -ne 1) {
            $errors.Add('Subscription wrapper resources are not canonical.')
        }
        else {
            $applicationTemplate = $applicationDeployment[0].properties.template
            foreach ($binding in @(
                @{ Name = 'location'; Expected = $Contract.Location },
                @{ Name = 'functionAppName'; Expected = $Contract.FunctionAppName },
                @{ Name = 'hostingPlanName'; Expected = $Contract.HostingPlanName },
                @{ Name = 'hostStorageAccountName'; Expected = $Contract.HostStorageAccountName },
                @{ Name = 'targetStorageAccountName'; Expected = $Contract.TargetStorageAccountName },
                @{ Name = 'targetShareName'; Expected = $Contract.TargetShareName },
                @{ Name = 'virtualNetworkName'; Expected = $Contract.VirtualNetworkName },
                @{ Name = 'logAnalyticsWorkspaceName'; Expected = $Contract.LogAnalyticsWorkspaceName },
                @{ Name = 'applicationInsightsName'; Expected = $Contract.ApplicationInsightsName }
            )) {
                if ($applicationTemplate.parameters.($binding.Name).defaultValue -cne
                    $binding.Expected) {
                    $errors.Add("Compiled template $($binding.Name) is not canonical.")
                }
            }

            $applicationResources = @(
                Get-ArmResources $applicationTemplate.resources)
            $plans = @(
                $applicationResources |
                    Where-Object type -eq 'Microsoft.Web/serverfarms')
            if ($plans.Count -ne 1 -or
                $plans[0].sku.name -cne $Contract.SkuName -or
                $plans[0].sku.tier -cne $Contract.SkuTier -or
                $plans[0].sku.capacity -ne $Contract.Capacity -or
                $plans[0].properties.reserved -ne $false) {
                $errors.Add('Compiled hosting plan is not Windows P0v4 capacity one.')
            }

            $conditionalRoles = @(
                $applicationResources | Where-Object {
                    $conditionProperty =
                        $_.PSObject.Properties['condition']
                    $condition = if ($null -eq $conditionProperty) {
                        ''
                    }
                    else {
                        [string]$conditionProperty.Value
                    }
                    $_.type -like '*roleAssignments' -and
                    -not [string]::IsNullOrWhiteSpace($condition) -and
                    [string]$_.name -match 'smbVerifierPrincipalId'
                })
            $baseline = @(
                $applicationResources |
                    Where-Object { $_ -notin $conditionalRoles })
            if ($baseline.Count -ne 35 -or $conditionalRoles.Count -ne 1) {
                $errors.Add('Compiled graph is not 35 baseline plus one conditional verifier role.')
            }

            $integrationSubnet =
                $applicationTemplate.resources.PSObject.Properties[
                    'integrationSubnet'].Value
            $verifierSubnet =
                $applicationTemplate.resources.PSObject.Properties[
                    'verifierSubnet'].Value
            $privateEndpointSubnet =
                $applicationTemplate.resources.PSObject.Properties[
                    'privateEndpointSubnet'].Value
            $functionApp =
                $applicationTemplate.resources.PSObject.Properties[
                    'functionApp'].Value
            if ($null -eq $integrationSubnet -or
                $null -eq $verifierSubnet -or
                $null -eq $privateEndpointSubnet -or
                $null -eq $functionApp -or
                @($verifierSubnet.dependsOn) -notcontains 'integrationSubnet' -or
                @($privateEndpointSubnet.dependsOn) -notcontains 'verifierSubnet' -or
                @($privateEndpointSubnet.dependsOn) -contains 'integrationSubnet') {
                $errors.Add('Compiled sibling subnet writes are not deterministically serialized.')
            }

            $requiredFunctionDependencies = @(
                'integrationSubnet'
                'hostBlobPrivateEndpoint'
                'hostQueuePrivateEndpoint'
                'hostTablePrivateEndpoint'
                'targetFilePrivateEndpoint'
            )
            if ($null -eq $functionApp -or
                @($requiredFunctionDependencies | Where-Object {
                    @($functionApp.dependsOn) -notcontains $_
                }).Count -ne 0) {
                $errors.Add('Compiled Function does not wait for the subnet and all private endpoints.')
            }

            $virtualNetwork =
                $applicationTemplate.resources.PSObject.Properties[
                    'virtualNetwork'].Value
            $targetShare =
                $applicationTemplate.resources.PSObject.Properties[
                    'targetShare'].Value
            $privateEndpointSubnet =
                $applicationTemplate.resources.PSObject.Properties[
                    'privateEndpointSubnet'].Value
            $dnsLinks = @(
                'blobPrivateDnsLink',
                'queuePrivateDnsLink',
                'tablePrivateDnsLink',
                'filePrivateDnsLink'
            ) | ForEach-Object {
                $applicationTemplate.resources.PSObject.Properties[$_].Value
            }
            if ($null -eq $virtualNetwork -or
                $virtualNetwork.properties.privateEndpointVNetPolicies -cne
                    'Disabled' -or
                $null -eq $privateEndpointSubnet -or
                $privateEndpointSubnet.properties.
                    privateEndpointNetworkPolicies -cne 'Disabled' -or
                @($dnsLinks | Where-Object {
                    $_.properties.registrationEnabled -ne $false -or
                    $_.properties.resolutionPolicy -cne 'Default'
                }).Count -ne 0) {
                $errors.Add('Compiled network defaults are not explicit and secure.')
            }
            if ($null -eq $targetShare -or
                $null -ne $targetShare.properties.PSObject.Properties[
                    'enabledProtocols'] -or
                $targetShare.properties.accessTier -cne
                    'TransactionOptimized' -or
                $targetShare.properties.shareQuota -ne 100) {
                $errors.Add('Compiled existing-share update contract is unsafe.')
            }

            $lockResources = @(
                Get-ArmResources `
                    $protectionDeployment[0].properties.template.resources)
            if ($lockResources.Count -ne 1 -or
                $lockResources[0].type -cne 'Microsoft.Authorization/locks' -or
                $lockResources[0].properties.level -cne 'CanNotDelete') {
                $errors.Add('Compiled protection lock is not canonical.')
            }
        }
    }
    catch {
        $errors.Add("Compiled template inspection failed: $($_.Exception.Message)")
    }

    return [pscustomobject]@{
        Valid = $errors.Count -eq 0
        Errors = @($errors)
    }
}

function Test-PackageArchive {
    param([Parameter(Mandatory)][IO.Stream]$PackageStream)

    $errors = [System.Collections.Generic.List[string]]::new()
    $archive = $null
    $PackageStream.Position = 0
    try {
        $archive = [IO.Compression.ZipArchive]::new(
            $PackageStream,
            [IO.Compression.ZipArchiveMode]::Read,
            $true)
        $names = [System.Collections.Generic.HashSet[string]]::new(
            [StringComparer]::OrdinalIgnoreCase)
        foreach ($entry in $archive.Entries) {
            $name = $entry.FullName.Replace('/', '\')
            if ([string]::IsNullOrWhiteSpace($name) -or
                [IO.Path]::IsPathFullyQualified($name) -or
                $name -match '(^|\\)\.\.(\\|$)' -or
                -not $names.Add($name)) {
                $errors.Add('Deployment package has an unsafe or duplicate path.')
                break
            }
            if ($name -match '(?i)(^|\\)(local\.settings(\..+)?\.json|\.env(\..+)?|.+\.(pfx|key|publishsettings))$') {
                $errors.Add('Deployment package has a forbidden secret-bearing file.')
                break
            }
        }

        if (-not $names.Contains('host.json') -or
            -not $names.Contains('AzureFunctionWithSmb.dll')) {
            $errors.Add('Deployment package is missing required root files.')
        }
    }
    catch {
        $errors.Add("Deployment package is not a readable ZIP: $($_.Exception.Message)")
    }
    finally {
        if ($null -ne $archive) {
            $archive.Dispose()
        }
        $PackageStream.Position = 0
    }

    return [pscustomobject]@{
        Valid = $errors.Count -eq 0
        Errors = @($errors)
    }
}

function Get-PredeploymentReadiness {
    param(
        [Parameter(Mandatory)]
        [ValidateSet(
            'Pristine',
            'PartialResume',
            'PartialResumeOverlay',
            'Unknown'
        )]
        [string]$ValidationMode,
        [Parameter(Mandatory)][bool]$IndependentReviewRequired,
        [Parameter(Mandatory)][bool]$CanonicalArtifactsVerified,
        [Parameter(Mandatory)][bool]$AccountContextVerified,
        [Parameter(Mandatory)][bool]$ProvidersVerified,
        [Parameter(Mandatory)][bool]$SkuLocationVerified,
        [Parameter(Mandatory)]
        [ValidateSet('PositiveKnown', 'UnsupportedAdvisory', 'Blocked')]
        [string]$QuotaCandidateDisposition,
        [Parameter(Mandatory)]
        [bool]$NoAdjustableMicrosoftWebQuotaVerified,
        [Parameter(Mandatory)][bool]$ComputeCapacityVerified,
        [Parameter(Mandatory)][bool]$OfficialValidationEvidenceVerified,
        [Parameter(Mandatory)][bool]$ObservationTimelineVerified
    )

    $commonGatesVerified = (
        $CanonicalArtifactsVerified -and
        $AccountContextVerified -and
        $ProvidersVerified -and
        $SkuLocationVerified -and
        $ObservationTimelineVerified
    )
    $quotaAdmissionVerified = (
        $QuotaCandidateDisposition -ceq 'PositiveKnown' -or
        (
            $QuotaCandidateDisposition -ceq 'UnsupportedAdvisory' -and
            $NoAdjustableMicrosoftWebQuotaVerified -and
            $ComputeCapacityVerified
        )
    )
    $readyForArmValidation = (
        $commonGatesVerified -and $quotaAdmissionVerified)
    $disposition = 'Blocked'
    if ($readyForArmValidation -and
        $OfficialValidationEvidenceVerified) {
        $disposition = $QuotaCandidateDisposition
    }

    return [pscustomobject]@{
        QuotaDisposition = $disposition
        ReadyForArmValidation = $readyForArmValidation
        ReadyForDeployment = (
            $disposition -cne 'Blocked' -and
            -not $IndependentReviewRequired -and
            $ValidationMode -cin @(
                'Pristine',
                'PartialResumeOverlay'
            )
        )
        IndependentReviewRequired = $IndependentReviewRequired
    }
}

function Invoke-AzJson {
    param([Parameter(Mandatory)][string[]]$Arguments)

    $output = & az @Arguments 2>$null
    $observedAtUtc = [DateTimeOffset]::UtcNow.ToString(
        'yyyy-MM-ddTHH:mm:ss.fffZ')
    if ($LASTEXITCODE -ne 0 -or
        [string]::IsNullOrWhiteSpace([string]$output)) {
        return [pscustomobject]@{
            Succeeded = $false
            Value = $null
            ObservedAtUtc = $observedAtUtc
        }
    }

    try {
        return [pscustomobject]@{
            Succeeded = $true
            Value = ConvertFrom-StrictJson (
                $output -join [Environment]::NewLine)
            ObservedAtUtc = $observedAtUtc
        }
    }
    catch {
        return [pscustomobject]@{
            Succeeded = $false
            Value = $null
            ObservedAtUtc = $observedAtUtc
        }
    }
}

$contract = Get-WestDeploymentContract
$overlayContract = Get-WestGovernancePartialResumeContract
$repositoryRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$canonicalProofExists = Test-Path -LiteralPath (
    Join-Path $repositoryRoot $contract.ProofRelativePath) -PathType Leaf
$overlayProofExists = Test-Path -LiteralPath (
    Join-Path $repositoryRoot $overlayContract.ProofRelativePath) -PathType Leaf
$overlayModeSelected = $overlayProofExists -and -not $canonicalProofExists
$preflightStartedAtUtc = [DateTimeOffset]::UtcNow
$streams = [System.Collections.Generic.List[IO.Stream]]::new()
$artifactErrors = [System.Collections.Generic.List[string]]::new()
$platformErrors = [System.Collections.Generic.List[string]]::new()
$templateDigest = $null
$parametersDigest = $null
$packageDigest = $null
$proofDigest = $null
$inventoryBeforeDigest = $null
$inventoryDigest = $null
$whatIfDigest = $null
$status = $null
$proof = $null
$inventory = $null
$inventoryBefore = $null
$whatIfEvidence = $null
$parameters = $null
$template = $null
$liveInventory = $null
$liveOverlayWhatIf = $null
$liveOverlayWhatIfDigest = $null
$liveOverlayWhatIfResult = $null
$finalInventory = $null
$finalInventoryResult = $null
$finalInventoryDigest = $null
$finalRecheckResult = $null
$finalRecheckStartedAtUtc = $null
$finalRecheckCompletedAtUtc = $null
$evidenceResult = [pscustomobject]@{
    Valid = $false
    DeploymentName = $null
    Mode = $null
    ValidatedAtUtc = $null
    ExpiresAtUtc = $null
    InventoryStateSha256 = $null
    WhatIfTupleSha256 = $null
    IndependentReviewRequired = $true
    Errors = @('Official validation evidence was not verified.')
}
$templateResult = [pscustomobject]@{
    Valid = $false
    Errors = @('Compiled template was not verified.')
}
$packageResult = [pscustomobject]@{
    Valid = $false
    Errors = @('Deployment package was not verified.')
}

try {
    try {
        if ($canonicalProofExists -and $overlayProofExists) {
            throw (
                'Canonical full-template and PartialResumeOverlay proofs ' +
                'cannot coexist.')
        }
        $statusStream = Open-CanonicalFile `
            $repositoryRoot $contract.StatusRelativePath 4096
        $streams.Add($statusStream)
        $proofStream = Open-CanonicalFile `
            $repositoryRoot $(if ($overlayModeSelected) {
                $overlayContract.ProofRelativePath
            }
            else {
                $contract.ProofRelativePath
            }) 65536
        $streams.Add($proofStream)
        if ($overlayModeSelected) {
            $inventoryBeforeStream = Open-CanonicalFile `
                $repositoryRoot `
                $overlayContract.InventoryBeforeRelativePath `
                4194304
            $streams.Add($inventoryBeforeStream)
        }
        $inventoryStream = Open-CanonicalFile `
            $repositoryRoot $(if ($overlayModeSelected) {
                $overlayContract.InventoryAfterRelativePath
            }
            else {
                $contract.InventoryRelativePath
            }) 4194304
        $streams.Add($inventoryStream)
        $whatIfStream = Open-CanonicalFile `
            $repositoryRoot $(if ($overlayModeSelected) {
                $overlayContract.WhatIfRelativePath
            }
            else {
                $contract.WhatIfRelativePath
            }) 10485760
        $streams.Add($whatIfStream)
        $parametersStream = Open-CanonicalFile `
            $repositoryRoot $(if ($overlayModeSelected) {
                $overlayContract.ParametersRelativePath
            }
            else {
                $contract.ParametersRelativePath
            }) 65536
        $streams.Add($parametersStream)
        $templateStream = Open-CanonicalFile `
            $repositoryRoot $(if ($overlayModeSelected) {
                $overlayContract.TemplateRelativePath
            }
            else {
                $contract.TemplateRelativePath
            }) 5242880
        $streams.Add($templateStream)
        $packageStream = Open-CanonicalFile `
            $repositoryRoot $(if ($overlayModeSelected) {
                $overlayContract.PackageRelativePath
            }
            else {
                $contract.PackageRelativePath
            }) 268435456
        $streams.Add($packageStream)

        $status = ConvertFrom-StrictJson (Read-StreamText $statusStream)
        $proof = ConvertFrom-StrictJson (Read-StreamText $proofStream)
        if ($overlayModeSelected) {
            $inventoryBefore = ConvertFrom-StrictJson (
                Read-StreamText $inventoryBeforeStream)
            $inventoryBeforeDigest =
                Get-StreamSha256 $inventoryBeforeStream
        }
        $inventory = ConvertFrom-StrictJson (
            Read-StreamText $inventoryStream)
        $whatIfEvidence = ConvertFrom-StrictJson (
            Read-StreamText $whatIfStream)
        $parameters = ConvertFrom-StrictJson (
            Read-StreamText $parametersStream)
        $template = ConvertFrom-StrictJson (Read-StreamText $templateStream)
        $templateDigest = Get-StreamSha256 $templateStream
        $parametersDigest = Get-StreamSha256 $parametersStream
        $packageDigest = Get-StreamSha256 $packageStream
        $proofDigest = Get-StreamSha256 $proofStream
        $inventoryDigest = Get-StreamSha256 $inventoryStream
        $whatIfDigest = Get-StreamSha256 $whatIfStream

        $templateResult = if ($overlayModeSelected) {
            [pscustomobject]@{
                Valid = (
                    $proof.mode -ceq $overlayContract.Mode -and
                    @($template.resources).Count -eq 9
                )
                Errors = @()
            }
        }
        else {
            Test-CanonicalTemplateContract `
                $template $parameters $contract
        }
        $packageResult = Test-PackageArchive $packageStream

        if ($templateDigest -cne (Get-StreamSha256 $templateStream) -or
            $parametersDigest -cne (Get-StreamSha256 $parametersStream) -or
            $packageDigest -cne (Get-StreamSha256 $packageStream) -or
            $proofDigest -cne (Get-StreamSha256 $proofStream) -or
            ($overlayModeSelected -and
             $inventoryBeforeDigest -cne
                (Get-StreamSha256 $inventoryBeforeStream)) -or
            $inventoryDigest -cne (Get-StreamSha256 $inventoryStream) -or
            $whatIfDigest -cne (Get-StreamSha256 $whatIfStream)) {
            $artifactErrors.Add('Canonical artifacts changed during verification.')
        }
    }
    catch {
        $artifactErrors.Add($_.Exception.Message)
    }

    $account = Invoke-AzJson @(
        'account', 'show',
        '--subscription', $contract.SubscriptionId,
        '--output', 'json',
        '--only-show-errors'
    )
    $accountContextVerified = (
        $account.Succeeded -and
        $account.Value.id -ceq $contract.SubscriptionId -and
        $account.Value.state -ceq 'Enabled'
    )
    if (-not $accountContextVerified) {
        $platformErrors.Add(
            'Azure account query failed or did not match the locked subscription.')
    }

    if ($accountContextVerified -and $artifactErrors.Count -eq 0) {
        try {
            if ($overlayModeSelected) {
                $officialOverlayEvidence =
                    Test-WestGovernanceValidationEvidence `
                        -Proof $proof `
                        -InventoryBefore $inventoryBefore `
                        -InventoryAfter $inventory `
                        -WhatIfEvidence $whatIfEvidence `
                        -Digests @{
                            Template = $templateDigest
                            Parameters = $parametersDigest
                            Package = $packageDigest
                            InventoryBefore = $inventoryBeforeDigest
                            InventoryAfter = $inventoryDigest
                            WhatIf = $whatIfDigest
                        } `
                        -Contract $overlayContract
                $liveInventory =
                    Get-WestGovernancePartialResumeInventorySnapshot `
                        $overlayContract
                $liveInventoryResult =
                    Test-WestGovernancePartialResumeInventory `
                        $liveInventory `
                        $overlayContract
                $liveWhatIfQuery = Invoke-AzJson @(
                    'deployment', 'group', 'what-if',
                    '--subscription', $overlayContract.SubscriptionId,
                    '--resource-group',
                        $overlayContract.ResourceGroupName,
                    '--name', $overlayContract.DeploymentName,
                    '--template-file', (
                        Join-Path $repositoryRoot `
                            $overlayContract.TemplateRelativePath),
                    '--parameters', (
                        '@' + (Join-Path $repositoryRoot `
                            $overlayContract.ParametersRelativePath)),
                    '--validation-level', 'Provider',
                    '--result-format', 'FullResourcePayloads',
                    '--no-pretty-print',
                    '--output', 'json',
                    '--only-show-errors'
                )
                if ($liveWhatIfQuery.Succeeded) {
                    $liveOverlayWhatIf = $liveWhatIfQuery.Value
                    $liveOverlayWhatIfResult =
                        Test-WestGovernancePartialResumeWhatIf `
                            $liveOverlayWhatIf `
                            $overlayContract
                    $liveOverlayWhatIfDigest =
                        Get-WestGovernanceTextSha256 (
                            ConvertTo-WestGovernanceCanonicalJson `
                                $liveOverlayWhatIf)
                }
                else {
                    $liveOverlayWhatIfResult = [pscustomobject]@{
                        Valid = $false
                        TupleSha256 = '0' * 64
                        Counts = [pscustomobject]@{
                            Create = 0
                            Modify = 0
                            Delete = 0
                            Ignore = 0
                            NoChange = 0
                        }
                        Errors = @(
                            'Immediate overlay what-if query failed.')
                    }
                    $liveOverlayWhatIfDigest = '0' * 64
                }
                $overlayErrors = @(
                    $officialOverlayEvidence.Errors
                    $liveInventoryResult.Errors
                    $liveOverlayWhatIfResult.Errors
                    if ($liveInventory.protectedStateSha256 -cne
                        $inventory.protectedStateSha256) {
                        'Immediate protected inventory hash drifted.'
                    }
                )
                $overlayValid = (
                    $officialOverlayEvidence.Valid -and
                    $liveInventoryResult.Valid -and
                    $liveOverlayWhatIfResult.Valid -and
                    $liveInventory.protectedStateSha256 -ceq
                        $inventory.protectedStateSha256
                )
                $evidenceResult = [pscustomobject]@{
                    Valid = $overlayValid
                    DeploymentName = $overlayContract.DeploymentName
                    Mode = $overlayContract.Mode
                    ValidatedAtUtc = $proof.validatedAtUtc
                    ExpiresAtUtc = $proof.expiresAtUtc
                    InventoryStateSha256 =
                        $liveInventory.stateSha256
                    WhatIfTupleSha256 =
                        $liveOverlayWhatIfResult.TupleSha256
                    IndependentReviewRequired = $false
                    Errors = @($overlayErrors | Sort-Object -Unique)
                }
            }
            else {
                $liveInventory = Get-WestDeploymentInventorySnapshot (
                    Get-WestPartialResumeContract)
                $evidenceResult = Test-ValidationEvidence `
                    -Status $status `
                    -Proof $proof `
                    -Inventory $inventory `
                    -WhatIfEvidence $whatIfEvidence `
                    -LiveInventory $liveInventory `
                    -ActualDigests @{
                        Template = $templateDigest
                        Parameters = $parametersDigest
                        Package = $packageDigest
                        Inventory = $inventoryDigest
                        WhatIf = $whatIfDigest
                    } `
                    -Contract $contract
            }
        }
        catch {
            $platformErrors.Add(
                "Live inventory verification failed: $($_.Exception.Message)")
        }
    }

    $providerStates = @{}
    $providersVerified = $true
    foreach ($namespace in @(
        'Microsoft.Resources',
        'Microsoft.Authorization',
        'Microsoft.Network',
        'Microsoft.Storage',
        'Microsoft.Web',
        'Microsoft.OperationalInsights',
        'Microsoft.Insights',
        'Microsoft.Compute',
        'Microsoft.Quota'
    )) {
        $provider = Invoke-AzJson @(
            'provider', 'show',
            '--subscription', $contract.SubscriptionId,
            '--namespace', $namespace,
            '--output', 'json',
            '--only-show-errors'
        )
        $registered = (
            $provider.Succeeded -and
            $provider.Value.registrationState -ceq 'Registered'
        )
        $providerStates[$namespace] = $registered
        $providersVerified = $providersVerified -and $registered
        if (-not $registered) {
            $platformErrors.Add(
                "Provider '$namespace' query failed or is not registered.")
        }
    }

    $skuLocations = Invoke-AzJson @(
        'appservice', 'list-locations',
        '--subscription', $contract.SubscriptionId,
        '--sku', $contract.SkuName,
        '--output', 'json',
        '--only-show-errors'
    )
    $skuLocationVerified = $false
    if ($skuLocations.Succeeded -and
        $skuLocations.Value -is [System.Array]) {
        $locationMatches = @($skuLocations.Value | Where-Object {
            $name = if ($_ -is [string]) {
                $_
            }
            elseif ($_ -is [System.Management.Automation.PSCustomObject] -and
                    $null -ne $_.PSObject.Properties['name']) {
                [string]$_.name
            }
            else {
                ''
            }
            $name.Replace(' ', '').ToLowerInvariant() -ceq $contract.Location
        })
        $skuLocationVerified = $locationMatches.Count -eq 1
    }
    if (-not $skuLocationVerified) {
        $platformErrors.Add(
            'P0v4 availability in westus2 was not verified.')
    }

    $usageUri =
        "https://management.azure.com/subscriptions/$($contract.SubscriptionId)/providers/Microsoft.Web/locations/$($contract.Location)/usages?api-version=2024-11-01"
    $usage = Invoke-AzJson @(
        'rest',
        '--method', 'get',
        '--url', $usageUri,
        '--output', 'json',
        '--only-show-errors'
    )
    $quotaResult = if ($usage.Succeeded) {
        Get-QuotaTelemetryResult $usage.Value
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

    $webQuotaDiagnosisQuerySucceeded = $null
    $computeLimitQuerySucceeded = $null
    $computeUsageQuerySucceeded = $null
    $webQuotaDiagnosisObservedAtUtc = $null
    $computeLimitObservedAtUtc = $null
    $computeUsageObservedAtUtc = $null
    $webQuotaDiagnosisResult = [pscustomobject]@{
        Valid = $false
        EntryCount = 0
        NoAdjustableQuota = $false
        Errors = @()
    }
    $computeCapacityResult = [pscustomobject]@{
        Valid = $false
        LimitEntryCount = 0
        UsageEntryCount = 0
        CurrentValue = $null
        Limit = $null
        Available = $null
        Errors = @()
    }
    if ($quotaResult.CandidateDisposition -ceq 'UnsupportedAdvisory') {
        $webQuotaScope =
            "/subscriptions/$($contract.SubscriptionId)/providers/Microsoft.Web/locations/$($contract.Location)"
        $webQuotaDiagnosis = Invoke-AzJson @(
            'quota', 'list',
            '--scope', $webQuotaScope,
            '--output', 'json',
            '--only-show-errors'
        )
        $webQuotaDiagnosisQuerySucceeded = $webQuotaDiagnosis.Succeeded
        $webQuotaDiagnosisObservedAtUtc =
            $webQuotaDiagnosis.ObservedAtUtc
        $webQuotaDiagnosisResult = if ($webQuotaDiagnosis.Succeeded) {
            Get-NoAdjustableMicrosoftWebQuotaResult $webQuotaDiagnosis.Value
        }
        else {
            [pscustomobject]@{
                Valid = $false
                EntryCount = 0
                NoAdjustableQuota = $false
                Errors = @(
                    'Microsoft.Web adjustable-quota diagnosis query failed.')
            }
        }

        $computeQuotaScope =
            "/subscriptions/$($contract.SubscriptionId)/providers/Microsoft.Compute/locations/$($contract.Location)"
        $computeLimitQuery = Invoke-AzJson @(
            'quota', 'list',
            '--scope', $computeQuotaScope,
            '--output', 'json',
            '--only-show-errors'
        )
        $computeUsageQuery = Invoke-AzJson @(
            'quota', 'usage', 'list',
            '--scope', $computeQuotaScope,
            '--output', 'json',
            '--only-show-errors'
        )
        $computeLimitQuerySucceeded = $computeLimitQuery.Succeeded
        $computeUsageQuerySucceeded = $computeUsageQuery.Succeeded
        $computeLimitObservedAtUtc =
            $computeLimitQuery.ObservedAtUtc
        $computeUsageObservedAtUtc =
            $computeUsageQuery.ObservedAtUtc
        $computeCapacityResult = if (
            $computeLimitQuery.Succeeded -and
            $computeUsageQuery.Succeeded
        ) {
            Get-ComputeCapacityResult `
                $computeLimitQuery.Value `
                $computeUsageQuery.Value
        }
        else {
            [pscustomobject]@{
                Valid = $false
                LimitEntryCount = 0
                UsageEntryCount = 0
                CurrentValue = $null
                Limit = $null
                Available = $null
                Errors = @('Microsoft.Compute capacity query failed.')
            }
        }
    }

    if ($overlayModeSelected) {
        $finalRecheckStartedAtUtc = [DateTimeOffset]::UtcNow
        try {
            $finalInventory =
                Get-WestGovernancePartialResumeInventorySnapshot `
                    $overlayContract
            $finalInventoryResult =
                Test-WestGovernancePartialResumeInventory `
                    $finalInventory `
                    $overlayContract
            $finalRecheckResult =
                Test-WestGovernanceFinalRecheck `
                    -InitialInventory $liveInventory `
                    -FinalInventory $finalInventory `
                    -FinalInventoryResult $finalInventoryResult `
                    -LiveWhatIfResult $liveOverlayWhatIfResult

            $finalInventoryJson =
                ConvertTo-WestGovernanceCanonicalJson $finalInventory
            $finalWhatIfJson =
                ConvertTo-WestGovernanceCanonicalJson $liveOverlayWhatIf
            $finalInventoryPath = Write-CanonicalRepositoryArtifact `
                -RepositoryRoot $repositoryRoot `
                -RelativePath $overlayContract.FinalInventoryRelativePath `
                -Json $finalInventoryJson
            $finalWhatIfPath = Write-CanonicalRepositoryArtifact `
                -RepositoryRoot $repositoryRoot `
                -RelativePath $overlayContract.FinalWhatIfRelativePath `
                -Json $finalWhatIfJson

            $finalInventoryStream = Open-CanonicalFile `
                $repositoryRoot `
                $overlayContract.FinalInventoryRelativePath `
                4194304
            $finalWhatIfStream = Open-CanonicalFile `
                $repositoryRoot `
                $overlayContract.FinalWhatIfRelativePath `
                10485760
            try {
                $finalInventoryDigest =
                    Get-StreamSha256 $finalInventoryStream
                $liveOverlayWhatIfDigest =
                    Get-StreamSha256 $finalWhatIfStream
                $persistedFinalInventory = ConvertFrom-StrictJson (
                    Read-StreamText $finalInventoryStream)
                $persistedFinalWhatIf = ConvertFrom-StrictJson (
                    Read-StreamText $finalWhatIfStream)
                if ($persistedFinalInventory.stateSha256 -cne
                        $finalInventory.stateSha256 -or
                    (Test-WestGovernancePartialResumeWhatIf `
                        $persistedFinalWhatIf `
                        $overlayContract).TupleSha256 -cne
                            $liveOverlayWhatIfResult.TupleSha256) {
                    throw (
                        'Persisted final inventory or what-if does not ' +
                        'match the live recheck.')
                }
            }
            finally {
                $finalInventoryStream.Dispose()
                $finalWhatIfStream.Dispose()
            }

            $finalRecheckCompletedAtUtc = [DateTimeOffset]::UtcNow
            $finalStableAgainstProof = (
                $finalInventory.protectedStateSha256 -ceq
                    $inventory.protectedStateSha256
            )
            $overlayErrors = @(
                $evidenceResult.Errors
                $finalRecheckResult.Errors
                if (-not $finalStableAgainstProof) {
                    'Final protected inventory hash drifted from validation proof.'
                }
            ) | Sort-Object -Unique
            $evidenceResult = [pscustomobject]@{
                Valid = (
                    $evidenceResult.Valid -and
                    $finalRecheckResult.Valid -and
                    $finalStableAgainstProof
                )
                DeploymentName = $overlayContract.DeploymentName
                Mode = $overlayContract.Mode
                ValidatedAtUtc = $proof.validatedAtUtc
                ExpiresAtUtc = $proof.expiresAtUtc
                InventoryStateSha256 = $finalInventory.stateSha256
                WhatIfTupleSha256 =
                    $liveOverlayWhatIfResult.TupleSha256
                IndependentReviewRequired = $false
                Errors = @($overlayErrors)
            }
        }
        catch {
            $platformErrors.Add(
                "Final overlay recheck failed: $($_.Exception.Message)")
            $finalRecheckCompletedAtUtc = [DateTimeOffset]::UtcNow
            $evidenceResult = [pscustomobject]@{
                Valid = $false
                DeploymentName = $overlayContract.DeploymentName
                Mode = $overlayContract.Mode
                ValidatedAtUtc = $proof.validatedAtUtc
                ExpiresAtUtc = $proof.expiresAtUtc
                InventoryStateSha256 = '0' * 64
                WhatIfTupleSha256 = '0' * 64
                IndependentReviewRequired = $false
                Errors = @(
                    $evidenceResult.Errors
                    $_.Exception.Message
                )
            }
        }
    }

    $canonicalArtifactsVerified = (
        $artifactErrors.Count -eq 0 -and
        $templateResult.Valid -and
        $packageResult.Valid -and
        (
            -not $overlayModeSelected -or
            (
                $null -ne $finalRecheckResult -and
                $finalRecheckResult.Valid -and
                (Test-Sha256 $finalInventoryDigest) -and
                (Test-Sha256 $liveOverlayWhatIfDigest)
            )
        )
    )

    $preflightCompletedAtUtc = [DateTimeOffset]::UtcNow
    $proofExpiry = Get-CanonicalUtcTimestampResult `
        $evidenceResult.ExpiresAtUtc `
        'Validation proof expiry'
    $preflightExpiresAtUtc = $preflightCompletedAtUtc
    if ($proofExpiry.Valid) {
        $preflightResultMaxAgeMinutes = if ($overlayModeSelected) {
            $overlayContract.PreAttemptMaxAgeMinutes
        }
        else {
            $contract.PreflightResultMaxAgeMinutes
        }
        $preflightExpiresAtUtc = $preflightCompletedAtUtc.AddMinutes(
            $preflightResultMaxAgeMinutes)
        if ($proofExpiry.Value -lt $preflightExpiresAtUtc) {
            $preflightExpiresAtUtc = $proofExpiry.Value
        }
    }
    $queryObservedAtUtc = [pscustomobject][ordered]@{
        p0v4SkuLocations = $skuLocations.ObservedAtUtc
        microsoftWebUsage = $usage.ObservedAtUtc
        microsoftWebQuotaDiagnosis = $webQuotaDiagnosisObservedAtUtc
        computeQuotaLimit = $computeLimitObservedAtUtc
        computeQuotaUsage = $computeUsageObservedAtUtc
    }
    $attemptContract = $contract |
        ConvertTo-Json -Depth 20 -Compress |
        ConvertFrom-Json -Depth 20 -NoEnumerate
    if ($overlayModeSelected) {
        $attemptContract.PreflightResultMaxAgeMinutes =
            [int64]$overlayContract.PreAttemptMaxAgeMinutes
    }
    $timeline = Test-PreflightObservationTimeline `
        -StartedAtUtc $preflightStartedAtUtc `
        -QueryObservedAtUtc $queryObservedAtUtc `
        -CompletedAtUtc $preflightCompletedAtUtc `
        -ExpiresAtUtc $preflightExpiresAtUtc `
        -ProofExpiresAtUtc $evidenceResult.ExpiresAtUtc `
        -QuotaCandidateDisposition $quotaResult.CandidateDisposition `
        -Contract $attemptContract `
        -NowUtc $preflightCompletedAtUtc

    $validationMode = if ($evidenceResult.Mode -cin @(
        'Pristine',
        'PartialResume',
        'PartialResumeOverlay'
    )) {
        $evidenceResult.Mode
    }
    else {
        'Unknown'
    }
    $independentReviewRequired = if (
        $validationMode -ceq 'PartialResumeOverlay'
    ) {
        [bool]$evidenceResult.IndependentReviewRequired
    }
    else {
        (
            $validationMode -cne 'Pristine' -or
            $evidenceResult.IndependentReviewRequired
        )
    }
    $attemptProofSha = if (Test-Sha256 $proofDigest) {
        $proofDigest
    }
    else {
        '0' * 64
    }
    $attemptInventoryFileSha = if (Test-Sha256 $inventoryDigest) {
        $inventoryDigest
    }
    else {
        '0' * 64
    }
    $attemptInventoryStateSha = if (
        Test-Sha256 $evidenceResult.InventoryStateSha256
    ) {
        $evidenceResult.InventoryStateSha256
    }
    else {
        '0' * 64
    }
    $attemptWhatIfFileSha = if (Test-Sha256 $whatIfDigest) {
        $whatIfDigest
    }
    else {
        '0' * 64
    }
    $attemptTupleSha = if (
        Test-Sha256 $evidenceResult.WhatIfTupleSha256
    ) {
        $evidenceResult.WhatIfTupleSha256
    }
    else {
        '0' * 64
    }

    $readiness = Get-PredeploymentReadiness `
        -ValidationMode $validationMode `
        -IndependentReviewRequired $independentReviewRequired `
        -CanonicalArtifactsVerified $canonicalArtifactsVerified `
        -AccountContextVerified $accountContextVerified `
        -ProvidersVerified $providersVerified `
        -SkuLocationVerified $skuLocationVerified `
        -QuotaCandidateDisposition $quotaResult.CandidateDisposition `
        -NoAdjustableMicrosoftWebQuotaVerified `
            $webQuotaDiagnosisResult.Valid `
        -ComputeCapacityVerified $computeCapacityResult.Valid `
        -OfficialValidationEvidenceVerified $evidenceResult.Valid `
        -ObservationTimelineVerified $timeline.Valid

    $overlayPreAttemptResult = [pscustomobject]@{
        Valid = -not $overlayModeSelected
        Errors = @()
    }
    if ($overlayModeSelected) {
        if ($null -eq $finalInventory) {
            $finalInventory = [pscustomobject]@{
                observedAtUtc = $preflightCompletedAtUtc.ToString(
                    'yyyy-MM-ddTHH:mm:ss.fffZ')
                stateSha256 = '0' * 64
                protectedStateSha256 = '0' * 64
            }
        }
        if ($null -eq $finalInventoryResult) {
            $finalInventoryResult = [pscustomobject]@{
                Valid = $false
                QuotaDisposition = 'Blocked'
                Errors = @('Final inventory recheck did not complete.')
            }
        }
        if (-not (Test-Sha256 $finalInventoryDigest)) {
            $finalInventoryDigest = '0' * 64
        }
        if ($null -eq $liveOverlayWhatIfResult) {
            $liveOverlayWhatIfResult = [pscustomobject]@{
                Valid = $false
                TupleSha256 = '0' * 64
                Counts = [pscustomobject]@{
                    Create = 0
                    Modify = 0
                    Delete = 0
                    Ignore = 0
                    NoChange = 0
                }
                Errors = @('Final live what-if did not complete.')
            }
        }
        if (-not (Test-Sha256 $liveOverlayWhatIfDigest)) {
            $liveOverlayWhatIfDigest = '0' * 64
        }
        if ($null -eq $finalRecheckStartedAtUtc) {
            $finalRecheckStartedAtUtc = $preflightCompletedAtUtc
        }
        if ($null -eq $finalRecheckCompletedAtUtc) {
            $finalRecheckCompletedAtUtc = $preflightCompletedAtUtc
        }
        $attemptInventoryFileSha = $finalInventoryDigest
        $attemptInventoryStateSha = $finalInventory.stateSha256
        $attemptWhatIfFileSha = $liveOverlayWhatIfDigest
        $attemptTupleSha = $liveOverlayWhatIfResult.TupleSha256
        if ($finalInventoryResult.QuotaDisposition -cne
                $readiness.QuotaDisposition) {
            $readiness = [pscustomobject]@{
                QuotaDisposition = 'Blocked'
                ReadyForArmValidation = $false
                ReadyForDeployment = $false
                IndependentReviewRequired = $false
            }
        }
        $preAttemptEvidence = [pscustomobject][ordered]@{
            schemaVersion =
                [int64]$overlayContract.PreAttemptSchemaVersion
            workflow = 'west-partial-resume-pre-attempt'
            mode = $overlayContract.Mode
            startedAtUtc = $preflightStartedAtUtc.ToString(
                'yyyy-MM-ddTHH:mm:ss.fffZ')
            completedAtUtc = $preflightCompletedAtUtc.ToString(
                'yyyy-MM-ddTHH:mm:ss.fffZ')
            expiresAtUtc = $preflightExpiresAtUtc.ToString(
                'yyyy-MM-ddTHH:mm:ss.fffZ')
            proof = [pscustomobject][ordered]@{
                path = $overlayContract.ProofRelativePath
                sha256 = $proofDigest
            }
            template = [pscustomobject][ordered]@{
                path = $overlayContract.TemplateRelativePath
                sha256 = $templateDigest
            }
            parameters = [pscustomobject][ordered]@{
                path = $overlayContract.ParametersRelativePath
                sha256 = $parametersDigest
            }
            package = [pscustomobject][ordered]@{
                path = $overlayContract.PackageRelativePath
                sha256 = $packageDigest
            }
            inventory = [pscustomobject][ordered]@{
                path = $overlayContract.FinalInventoryRelativePath
                sha256 = $finalInventoryDigest
                stateSha256 = $finalInventory.stateSha256
                protectedStateSha256 =
                    $finalInventory.protectedStateSha256
                observedAtUtc = $finalInventory.observedAtUtc
            }
            whatIf = [pscustomobject][ordered]@{
                path = $overlayContract.FinalWhatIfRelativePath
                sha256 = $liveOverlayWhatIfDigest
                tupleSha256 = $liveOverlayWhatIfResult.TupleSha256
                observedAtUtc =
                    $liveWhatIfQuery.ObservedAtUtc
                create =
                    [int64]$liveOverlayWhatIfResult.Counts.Create
                modify =
                    [int64]$liveOverlayWhatIfResult.Counts.Modify
                delete =
                    [int64]$liveOverlayWhatIfResult.Counts.Delete
                ignore =
                    [int64]$liveOverlayWhatIfResult.Counts.Ignore
                noChange =
                    [int64]$liveOverlayWhatIfResult.Counts.NoChange
            }
            finalRecheck = [pscustomobject][ordered]@{
                startedAtUtc = $finalRecheckStartedAtUtc.ToString(
                    'yyyy-MM-ddTHH:mm:ss.fffZ')
                completedAtUtc = $finalRecheckCompletedAtUtc.ToString(
                    'yyyy-MM-ddTHH:mm:ss.fffZ')
                inventorySha256 = $finalInventoryDigest
                inventoryStateSha256 = $finalInventory.stateSha256
            }
            quotaCandidateDisposition =
                $quotaResult.CandidateDisposition
            quotaDisposition = $readiness.QuotaDisposition
            readyForDeployment = $readiness.ReadyForDeployment
            exitCode = [int64]$(if (
                $readiness.ReadyForDeployment) { 0 } else { 1 })
        }
        if ($readiness.ReadyForDeployment) {
            $overlayPreAttemptResult =
                Test-WestGovernancePreAttemptEvidence `
                    -Evidence $preAttemptEvidence `
                    -Digests @{
                        Proof = $proofDigest
                        Template = $templateDigest
                        Parameters = $parametersDigest
                        Package = $packageDigest
                        Inventory = $finalInventoryDigest
                        InventoryState = $finalInventory.stateSha256
                        ProtectedState =
                            $finalInventory.protectedStateSha256
                        WhatIf = $liveOverlayWhatIfDigest
                        WhatIfTuple =
                            $liveOverlayWhatIfResult.TupleSha256
                    } `
                    -Contract $overlayContract `
                    -NowUtc $preflightCompletedAtUtc
        }
        else {
            $overlayPreAttemptResult = [pscustomobject]@{
                Valid = $false
                Errors = @(
                    'Overlay technical revalidation did not pass.')
            }
        }
        if (-not $overlayPreAttemptResult.Valid -and
            $readiness.ReadyForDeployment) {
            $readiness = [pscustomobject]@{
                QuotaDisposition = 'Blocked'
                ReadyForArmValidation = $false
                ReadyForDeployment = $false
                IndependentReviewRequired = $false
            }
            $preAttemptEvidence.quotaDisposition = 'Blocked'
            $preAttemptEvidence.readyForDeployment = $false
            $preAttemptEvidence.exitCode = [int64]1
        }
        $preAttemptPath = Join-Path `
            $repositoryRoot `
            $overlayContract.PreAttemptRelativePath
        $preAttemptStagingPath = "$preAttemptPath.new"
        try {
            [IO.File]::WriteAllText(
                $preAttemptStagingPath,
                (
                    $preAttemptEvidence |
                        ConvertTo-Json -Depth 100
                ) + [Environment]::NewLine,
                [Text.UTF8Encoding]::new($false))
            [IO.File]::Move(
                $preAttemptStagingPath,
                $preAttemptPath,
                $true)
        }
        finally {
            if (Test-Path -LiteralPath $preAttemptStagingPath) {
                Remove-Item -LiteralPath `
                    $preAttemptStagingPath -Force
            }
        }
    }

    $attemptExitCode = if ($readiness.ReadyForDeployment) { 0 } else { 1 }
    $attempt = New-PreflightAttemptEvidence `
        -Timeline $timeline `
        -Mode $validationMode `
        -ProofSha256 $attemptProofSha `
        -InventorySha256 $attemptInventoryFileSha `
        -InventoryStateSha256 $attemptInventoryStateSha `
        -WhatIfSha256 $attemptWhatIfFileSha `
        -WhatIfTupleSha256 $attemptTupleSha `
        -IndependentReviewRequired $independentReviewRequired `
        -QuotaCandidateDisposition $quotaResult.CandidateDisposition `
        -QuotaDisposition $readiness.QuotaDisposition `
        -ReadyForArmValidation $readiness.ReadyForArmValidation `
        -ReadyForDeployment $readiness.ReadyForDeployment `
        -ExitCode $attemptExitCode `
        -Contract $attemptContract
    $attemptExpectedDigests = @{
        Proof = $attemptProofSha
        Inventory = $attemptInventoryFileSha
        InventoryState = $attemptInventoryStateSha
        WhatIf = $attemptWhatIfFileSha
        WhatIfTuple = $attemptTupleSha
    }
    $attemptResult = Test-PreflightAttemptEvidence `
        -Attempt $attempt `
        -ProofExpiresAtUtc $evidenceResult.ExpiresAtUtc `
        -ExpectedDigests $attemptExpectedDigests `
        -Contract $attemptContract `
        -NowUtc $preflightCompletedAtUtc
    if (-not $attemptResult.Valid -and
        $readiness.ReadyForDeployment) {
        $attemptIndependentReviewRequired =
            $validationMode -cne 'PartialResumeOverlay'
        $readiness = [pscustomobject]@{
            QuotaDisposition = 'Blocked'
            ReadyForArmValidation = $false
            ReadyForDeployment = $false
            IndependentReviewRequired =
                $attemptIndependentReviewRequired
        }
        $attemptExitCode = 1
        $attempt = New-PreflightAttemptEvidence `
            -Timeline $timeline `
            -Mode $validationMode `
            -ProofSha256 $attemptProofSha `
            -InventorySha256 $attemptInventoryFileSha `
            -InventoryStateSha256 $attemptInventoryStateSha `
            -WhatIfSha256 $attemptWhatIfFileSha `
            -WhatIfTupleSha256 $attemptTupleSha `
            -IndependentReviewRequired `
                $attemptIndependentReviewRequired `
            -QuotaCandidateDisposition $quotaResult.CandidateDisposition `
            -QuotaDisposition 'Blocked' `
            -ReadyForArmValidation $false `
            -ReadyForDeployment $false `
            -ExitCode 1 `
            -Contract $attemptContract
        $attemptResult = Test-PreflightAttemptEvidence `
            -Attempt $attempt `
            -ProofExpiresAtUtc $evidenceResult.ExpiresAtUtc `
            -ExpectedDigests $attemptExpectedDigests `
            -Contract $attemptContract `
            -NowUtc $preflightCompletedAtUtc
    }

    $outputObject = [pscustomobject][ordered]@{
        SchemaVersion = [int64]3
        Workflow = 'west-preflight-result'
        SubscriptionId = $contract.SubscriptionId
        Location = $contract.Location
        ResourceGroupName = $contract.ResourceGroupName
        DeploymentName = $evidenceResult.DeploymentName
        CanonicalPreflightResultPath =
            $contract.PreflightResultRelativePath
        CanonicalTemplatePath = if ($overlayModeSelected) {
            $overlayContract.TemplateRelativePath
        }
        else {
            $contract.TemplateRelativePath
        }
        CanonicalParametersPath = if ($overlayModeSelected) {
            $overlayContract.ParametersRelativePath
        }
        else {
            $contract.ParametersRelativePath
        }
        CanonicalPackagePath = if ($overlayModeSelected) {
            $overlayContract.PackageRelativePath
        }
        else {
            $contract.PackageRelativePath
        }
        CanonicalInventoryPath = if ($overlayModeSelected) {
            $overlayContract.FinalInventoryRelativePath
        }
        else {
            $contract.InventoryRelativePath
        }
        CanonicalWhatIfPath = if ($overlayModeSelected) {
            $overlayContract.FinalWhatIfRelativePath
        }
        else {
            $contract.WhatIfRelativePath
        }
        ValidationMode = $validationMode
        ProofSha256 = $proofDigest
        TemplateSha256 = $templateDigest
        ParametersSha256 = $parametersDigest
        PackageSha256 = $packageDigest
        InventorySha256 = $attemptInventoryFileSha
        InventoryStateSha256 =
            $evidenceResult.InventoryStateSha256
        FinalInventoryObservedAtUtc = if ($overlayModeSelected) {
            $finalInventory.observedAtUtc
        }
        else {
            $null
        }
        FinalRecheckStartedAtUtc = if ($overlayModeSelected) {
            $finalRecheckStartedAtUtc.ToString(
                'yyyy-MM-ddTHH:mm:ss.fffZ')
        }
        else {
            $null
        }
        FinalRecheckCompletedAtUtc = if ($overlayModeSelected) {
            $finalRecheckCompletedAtUtc.ToString(
                'yyyy-MM-ddTHH:mm:ss.fffZ')
        }
        else {
            $null
        }
        WhatIfSha256 = $attemptWhatIfFileSha
        WhatIfTupleSha256 =
            $evidenceResult.WhatIfTupleSha256
        CanonicalArtifactsVerified = $canonicalArtifactsVerified
        PackageArchiveVerified = $packageResult.Valid
        AccountContextVerified = $accountContextVerified
        ProvidersVerified = $providersVerified
        ProviderStates = $providerStates
        P0v4SkuLocationVerified = $skuLocationVerified
        UsageQuerySucceeded = $usage.Succeeded
        TotalRegionalVmsEntryCount = $quotaResult.EntryCount
        RawCurrentValue = $quotaResult.CurrentValue
        RawLimit = $quotaResult.Limit
        QuotaTelemetryVerified = $quotaResult.Valid
        QuotaCandidateDisposition = $quotaResult.CandidateDisposition
        MicrosoftWebQuotaDiagnosisQuerySucceeded =
            $webQuotaDiagnosisQuerySucceeded
        NoAdjustableMicrosoftWebQuotaVerified =
            $webQuotaDiagnosisResult.Valid
        MicrosoftWebQuotaDiagnosisEntryCount =
            $webQuotaDiagnosisResult.EntryCount
        ComputeQuotaLimitQuerySucceeded = $computeLimitQuerySucceeded
        ComputeQuotaUsageQuerySucceeded = $computeUsageQuerySucceeded
        ComputeCapacityVerified = $computeCapacityResult.Valid
        ComputeCurrentValue = $computeCapacityResult.CurrentValue
        ComputeLimit = $computeCapacityResult.Limit
        ComputeAvailable = $computeCapacityResult.Available
        OfficialValidationEvidenceVerified = $evidenceResult.Valid
        LiveInventoryVerified = (
            $evidenceResult.Valid -and
            $null -ne $finalInventory -and
            $finalInventory.stateSha256 -ceq
                $evidenceResult.InventoryStateSha256
        )
        ValidationProofValidatedAtUtc = $evidenceResult.ValidatedAtUtc
        ValidationProofExpiresAtUtc = $evidenceResult.ExpiresAtUtc
        TechnicalAttempt = $attempt
        PreflightAttemptEvidenceVerified = $attemptResult.Valid
        PartialResumeOverlayPreAttemptPath = if ($overlayModeSelected) {
            $overlayContract.PreAttemptRelativePath
        }
        else {
            $null
        }
        PartialResumeOverlayPreAttemptVerified =
            $overlayPreAttemptResult.Valid
        QuotaDisposition = $readiness.QuotaDisposition
        ReadyForArmValidation = $readiness.ReadyForArmValidation
        ReadyForDeployment = $readiness.ReadyForDeployment
        IndependentReviewRequired =
            $readiness.IndependentReviewRequired
        HumanAuthorizationRequiredSeparately = $true
        PriorP0v4EvidenceAdvisoryOnly = $true
        AcceptedPocRisk =
            'Canonical local evidence is tamperable by a workspace writer; accepted for this operator-controlled, disposable, data-free POC.'
        Errors = @(
            $artifactErrors
            $platformErrors
            $templateResult.Errors
            $packageResult.Errors
            $evidenceResult.Errors
            $quotaResult.Errors
            $webQuotaDiagnosisResult.Errors
            $computeCapacityResult.Errors
            $timeline.Errors
            $attemptResult.Errors
            $overlayPreAttemptResult.Errors
        )
    }
    $outputJson = $outputObject | ConvertTo-Json -Depth 12
    Write-CanonicalPreflightResult `
        -RepositoryRoot $repositoryRoot `
        -Contract $contract `
        -Json $outputJson
    Write-Output $outputJson

    if ($attemptExitCode -ne 0) {
        exit $attemptExitCode
    }
}
finally {
    foreach ($stream in $streams) {
        $stream.Dispose()
    }
}
