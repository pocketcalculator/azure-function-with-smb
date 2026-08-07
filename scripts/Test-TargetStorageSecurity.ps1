[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$SubscriptionId,

    [Parameter(Mandatory)]
    [ValidateSet('rg-azfuncsmb-dev-westus2')]
    [string]$ResourceGroupName,

    [Parameter(Mandatory)]
    [ValidateSet('stafsmbdatawus2260806')]
    [string]$StorageAccountName
)

$ErrorActionPreference = 'Stop'

$rawResult = & az storage account show `
    --subscription $SubscriptionId `
    --resource-group $ResourceGroupName `
    --name $StorageAccountName `
    --query '{allowSharedKeyAccess:allowSharedKeyAccess,publicNetworkAccess:publicNetworkAccess,supportsHttpsTrafficOnly:enableHttpsTrafficOnly,minimumTlsVersion:minimumTlsVersion}' `
    --output json `
    --only-show-errors 2>$null

if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($rawResult)) {
    throw 'The read-only West target storage security query failed. The created target may not exist yet.'
}

try {
    $properties = $rawResult | ConvertFrom-Json
}
catch {
    throw 'The read-only target storage security query returned an invalid response.'
}

$sharedKeyDisabled = $properties.allowSharedKeyAccess -eq $false
$publicNetworkDisabled = $properties.publicNetworkAccess -eq 'Disabled'
$httpsOnly = $properties.supportsHttpsTrafficOnly -eq $true
$minimumTlsCompliant = $properties.minimumTlsVersion -in @('TLS1_2', 'TLS1_3')
$compliant = (
    $sharedKeyDisabled -and
    $publicNetworkDisabled -and
    $httpsOnly -and
    $minimumTlsCompliant
)

[pscustomobject]@{
    CreatedTargetExists = $true
    SharedKeyDisabled = $sharedKeyDisabled
    PublicNetworkDisabled = $publicNetworkDisabled
    HttpsOnly = $httpsOnly
    MinimumTls12OrLater = $minimumTlsCompliant
    Compliant = $compliant
} | ConvertTo-Json

if (-not $compliant) {
    exit 1
}
