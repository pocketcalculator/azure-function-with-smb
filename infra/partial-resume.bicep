metadata name = 'Governance-safe West US 2 partial resume'
metadata description = 'Creates only the missing integration subnet, Function App configuration, and four direct identity role assignments. Existing core and governance resources are reference-only.'
metadata targetResourceGroup = 'rg-azfuncsmb-dev-westus2'

targetScope = 'resourceGroup'

@description('The locked Azure region for the partial-resume deployment.')
@allowed([
  'westus2'
])
param location string = 'westus2'

var functionAppName = 'func-azfuncsmb-pcsz-wus2-260806'
var hostingPlanName = 'func-azfuncsmb-pcsz-wus2-260806-plan'
var hostStorageAccountName = 'stafsmbhostwus2260806'
var targetStorageAccountName = 'stafsmbdatawus2260806'
var targetShareName = 'poc-data'
var virtualNetworkName = 'vnet-azfuncsmb-dev-westus2'
var integrationSubnetName = 'snet-functions-integration'
var privateEndpointSubnetName = 'snet-private-endpoints'
var verifierSubnetName = 'snet-smb-verifier'
var logAnalyticsWorkspaceName = 'log-azfuncsmb-dev-westus2'
var applicationInsightsName = 'appi-azfuncsmb-dev-westus2'
var privateEndpointNsgName = 'vnet-azfuncsmb-dev-westus2-snet-private-endpoints-nsg-westus2'
var verifierNsgName = 'vnet-azfuncsmb-dev-westus2-snet-smb-verifier-nsg-westus2'
var storageDnsSuffix = environment().suffixes.storage
var targetShareUri = 'https://${targetStorageAccountName}.file.${storageDnsSuffix}/${targetShareName}'

var storageBlobDataOwnerRoleId = 'b7e6dc6d-f1e8-4753-8033-0f276bb0955b'
var storageTableDataContributorRoleId = '0a9a7e1f-b9d0-4cc4-a60d-0319b160aaa3'
var storageFileDataPrivilegedContributorRoleId = '69566ab7-960f-475b-8e7c-b3118f30c6bd'
var monitoringMetricsPublisherRoleId = '3913510d-42f4-4e42-8a64-420c390055eb'

resource virtualNetwork 'Microsoft.Network/virtualNetworks@2024-05-01' existing = {
  name: virtualNetworkName
}

resource privateEndpointSubnet 'Microsoft.Network/virtualNetworks/subnets@2024-05-01' existing = {
  parent: virtualNetwork
  name: privateEndpointSubnetName
}

resource verifierSubnet 'Microsoft.Network/virtualNetworks/subnets@2024-05-01' existing = {
  parent: virtualNetwork
  name: verifierSubnetName
}

resource privateEndpointNsg 'Microsoft.Network/networkSecurityGroups@2024-05-01' existing = {
  name: privateEndpointNsgName
}

resource verifierNsg 'Microsoft.Network/networkSecurityGroups@2024-05-01' existing = {
  name: verifierNsgName
}

resource hostingPlan 'Microsoft.Web/serverfarms@2024-04-01' existing = {
  name: hostingPlanName
}

resource hostStorageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' existing = {
  name: hostStorageAccountName
}

resource targetStorageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' existing = {
  name: targetStorageAccountName
}

resource targetFileService 'Microsoft.Storage/storageAccounts/fileServices@2023-05-01' existing = {
  parent: targetStorageAccount
  name: 'default'
}

resource targetShare 'Microsoft.Storage/storageAccounts/fileServices/shares@2023-05-01' existing = {
  parent: targetFileService
  name: targetShareName
}

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' existing = {
  name: logAnalyticsWorkspaceName
}

resource applicationInsights 'Microsoft.Insights/components@2020-02-02' existing = {
  name: applicationInsightsName
}

resource hostBlobPrivateEndpoint 'Microsoft.Network/privateEndpoints@2024-05-01' existing = {
  name: 'pe-${hostStorageAccountName}-blob'
}

resource hostQueuePrivateEndpoint 'Microsoft.Network/privateEndpoints@2024-05-01' existing = {
  name: 'pe-${hostStorageAccountName}-queue'
}

resource hostTablePrivateEndpoint 'Microsoft.Network/privateEndpoints@2024-05-01' existing = {
  name: 'pe-${hostStorageAccountName}-table'
}

resource targetFilePrivateEndpoint 'Microsoft.Network/privateEndpoints@2024-05-01' existing = {
  name: 'pe-${targetStorageAccountName}-file'
}

resource blobPrivateDnsZone 'Microsoft.Network/privateDnsZones@2024-06-01' existing = {
  name: 'privatelink.blob.${storageDnsSuffix}'
}

resource queuePrivateDnsZone 'Microsoft.Network/privateDnsZones@2024-06-01' existing = {
  name: 'privatelink.queue.${storageDnsSuffix}'
}

resource tablePrivateDnsZone 'Microsoft.Network/privateDnsZones@2024-06-01' existing = {
  name: 'privatelink.table.${storageDnsSuffix}'
}

resource filePrivateDnsZone 'Microsoft.Network/privateDnsZones@2024-06-01' existing = {
  name: 'privatelink.file.${storageDnsSuffix}'
}

resource blobPrivateDnsLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' existing = {
  parent: blobPrivateDnsZone
  name: '${virtualNetworkName}-link'
}

resource queuePrivateDnsLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' existing = {
  parent: queuePrivateDnsZone
  name: '${virtualNetworkName}-link'
}

resource tablePrivateDnsLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' existing = {
  parent: tablePrivateDnsZone
  name: '${virtualNetworkName}-link'
}

resource filePrivateDnsLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' existing = {
  parent: filePrivateDnsZone
  name: '${virtualNetworkName}-link'
}

resource hostBlobPrivateDnsZoneGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' existing = {
  parent: hostBlobPrivateEndpoint
  name: 'default'
}

resource hostQueuePrivateDnsZoneGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' existing = {
  parent: hostQueuePrivateEndpoint
  name: 'default'
}

resource hostTablePrivateDnsZoneGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' existing = {
  parent: hostTablePrivateEndpoint
  name: 'default'
}

resource targetFilePrivateDnsZoneGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' existing = {
  parent: targetFilePrivateEndpoint
  name: 'default'
}

resource smartDetectionActionGroup 'Microsoft.Insights/actionGroups@2023-01-01' existing = {
  name: 'Application Insights Smart Detection'
}

resource resourceGroupLock 'Microsoft.Authorization/locks@2020-05-01' existing = {
  name: 'lock-azfuncsmb-protect'
}

resource integrationSubnet 'Microsoft.Network/virtualNetworks/subnets@2024-05-01' = {
  parent: virtualNetwork
  name: integrationSubnetName
  properties: {
    addressPrefix: '10.40.0.0/26'
    delegations: [
      {
        name: 'Microsoft.Web-serverFarms'
        properties: {
          serviceName: 'Microsoft.Web/serverFarms'
        }
      }
    ]
    privateEndpointNetworkPolicies: 'Enabled'
    privateLinkServiceNetworkPolicies: 'Enabled'
  }
}

resource functionApp 'Microsoft.Web/sites@2024-04-01' = {
  name: functionAppName
  location: location
  tags: {}
  kind: 'functionapp'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    clientCertEnabled: false
    httpsOnly: true
    publicNetworkAccess: 'Enabled'
    serverFarmId: hostingPlan.id
    siteConfig: {
      alwaysOn: true
      ftpsState: 'Disabled'
      http20Enabled: true
      minTlsVersion: '1.2'
      netFrameworkVersion: 'v8.0'
      scmMinTlsVersion: '1.2'
      use32BitWorkerProcess: false
    }
    virtualNetworkSubnetId: integrationSubnet.id
    vnetRouteAllEnabled: true
  }
}

resource disableFtpBasicPublishingCredentials 'Microsoft.Web/sites/basicPublishingCredentialsPolicies@2024-04-01' = {
  parent: functionApp
  name: 'ftp'
  properties: {
    allow: false
  }
}

resource disableScmBasicPublishingCredentials 'Microsoft.Web/sites/basicPublishingCredentialsPolicies@2024-04-01' = {
  parent: functionApp
  name: 'scm'
  properties: {
    allow: false
  }
}

resource hostBlobDataOwnerRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(hostStorageAccount.id, functionApp.id, storageBlobDataOwnerRoleId)
  scope: hostStorageAccount
  properties: {
    principalId: functionApp.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', storageBlobDataOwnerRoleId)
  }
}

resource hostTableDataContributorRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(hostStorageAccount.id, functionApp.id, storageTableDataContributorRoleId)
  scope: hostStorageAccount
  properties: {
    principalId: functionApp.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      storageTableDataContributorRoleId
    )
  }
}

resource monitoringMetricsPublisherRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(applicationInsights.id, functionApp.id, monitoringMetricsPublisherRoleId)
  scope: applicationInsights
  properties: {
    principalId: functionApp.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      monitoringMetricsPublisherRoleId
    )
  }
}

// Azure Files data-plane share scopes use the "fileshares" segment rather than the ARM child resource's "shares" segment.
#disable-next-line BCP174
resource targetShareDataRoleAssignment 'Microsoft.Storage/storageAccounts/fileServices/fileshares/providers/roleAssignments@2022-04-01' = {
  name: '${targetStorageAccountName}/default/${targetShareName}/Microsoft.Authorization/${guid(targetShare.id, functionApp.id, storageFileDataPrivilegedContributorRoleId)}'
  properties: {
    principalId: functionApp.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      storageFileDataPrivilegedContributorRoleId
    )
  }
}

resource functionAppSettings 'Microsoft.Web/sites/config@2024-04-01' = {
  parent: functionApp
  name: 'appsettings'
  properties: {
    APPLICATIONINSIGHTS_AUTHENTICATION_STRING: 'Authorization=AAD'
    APPLICATIONINSIGHTS_CONNECTION_STRING: applicationInsights.properties.ConnectionString
    AzureWebJobsStorage__blobServiceUri: 'https://${hostStorageAccountName}.blob.${storageDnsSuffix}'
    AzureWebJobsStorage__credential: 'managedidentity'
    AzureWebJobsStorage__queueServiceUri: 'https://${hostStorageAccountName}.queue.${storageDnsSuffix}'
    AzureWebJobsStorage__tableServiceUri: 'https://${hostStorageAccountName}.table.${storageDnsSuffix}'
    FUNCTIONS_EXTENSION_VERSION: '~4'
    FUNCTIONS_WORKER_RUNTIME: 'dotnet-isolated'
    TargetFilesShareUri: targetShareUri
    WEBSITE_RUN_FROM_PACKAGE: '1'
    WEBSITE_USE_PLACEHOLDER_DOTNETISOLATED: '1'
  }
  dependsOn: [
    disableFtpBasicPublishingCredentials
    disableScmBasicPublishingCredentials
    hostBlobDataOwnerRoleAssignment
    hostTableDataContributorRoleAssignment
    monitoringMetricsPublisherRoleAssignment
    targetShareDataRoleAssignment
  ]
}

output functionAppName string = functionApp.name
output integrationSubnetId string = integrationSubnet.id
output referenceOnlyResourceIds array = [
  privateEndpointSubnet.id
  verifierSubnet.id
  privateEndpointNsg.id
  verifierNsg.id
  logAnalyticsWorkspace.id
  blobPrivateDnsLink.id
  queuePrivateDnsLink.id
  tablePrivateDnsLink.id
  filePrivateDnsLink.id
  hostBlobPrivateDnsZoneGroup.id
  hostQueuePrivateDnsZoneGroup.id
  hostTablePrivateDnsZoneGroup.id
  targetFilePrivateDnsZoneGroup.id
  smartDetectionActionGroup.id
  resourceGroupLock.id
]
