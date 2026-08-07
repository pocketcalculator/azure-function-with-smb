metadata name = 'Windows PremiumV4 Function with private keyless storage'
metadata description = 'Deploys the West US 2 Windows Dedicated P0v4 Function App with managed identity, VNet integration, and separate private keyless host and target storage.'
metadata targetResourceGroup = 'rg-azfuncsmb-dev-westus2'

targetScope = 'resourceGroup'

@description('The locked Azure region for the West US 2 deployment.')
@allowed([
  'westus2'
])
param location string = 'westus2'

@description('Tags to apply to resources created by this template.')
param tags object = {}

@description('The globally unique name of the Windows Function App.')
@minLength(2)
@maxLength(60)
param functionAppName string = 'func-azfuncsmb-pcsz-wus2-260806'

@description('The name of the Windows PremiumV4 P0v4 App Service plan.')
@minLength(1)
@maxLength(40)
param hostingPlanName string = 'func-azfuncsmb-pcsz-wus2-260806-plan'

@description('The globally unique name of the new keyless Functions host storage account.')
@minLength(3)
@maxLength(24)
param hostStorageAccountName string = 'stafsmbhostwus2260806'

@description('The globally unique name of the new West-local keyless target StorageV2 account.')
@minLength(3)
@maxLength(24)
param targetStorageAccountName string = 'stafsmbdatawus2260806'

@description('The name of the newly created SMB-enabled Azure Files share.')
@minLength(3)
@maxLength(63)
param targetShareName string = 'poc-data'

@description('Optional object ID of the managed identity used by the independent SMB verifier. Supply a 36-character principal ID only after SMBOAuth is enabled on the target account.')
@minLength(36)
@maxLength(36)
param smbVerifierPrincipalId string?

@description('The name of the dedicated virtual network.')
param virtualNetworkName string = 'vnet-azfuncsmb-dev-westus2'

@description('The VNet address space. Confirm non-overlap before deployment.')
param virtualNetworkAddressPrefix string = '10.40.0.0/24'

@description('The name of the delegated App Service regional VNet integration subnet.')
param integrationSubnetName string = 'snet-functions-integration'

@description('The App Service regional VNet integration subnet prefix.')
param integrationSubnetAddressPrefix string = '10.40.0.0/26'

@description('The name of the private endpoint subnet.')
param privateEndpointSubnetName string = 'snet-private-endpoints'

@description('The private endpoint subnet prefix.')
param privateEndpointSubnetAddressPrefix string = '10.40.0.64/27'

@description('The name of the reserved independent SMB verifier subnet.')
param verifierSubnetName string = 'snet-smb-verifier'

@description('The reserved independent SMB verifier subnet prefix.')
param verifierSubnetAddressPrefix string = '10.40.0.96/27'

@description('The Log Analytics workspace name.')
param logAnalyticsWorkspaceName string = 'log-azfuncsmb-dev-westus2'

@description('The Application Insights component name.')
param applicationInsightsName string = 'appi-azfuncsmb-dev-westus2'

var storageDnsSuffix = environment().suffixes.storage
var targetShareUri = 'https://${targetStorageAccountName}.file.${storageDnsSuffix}/${targetShareName}'

var blobPrivateDnsZoneName = 'privatelink.blob.${storageDnsSuffix}'
var queuePrivateDnsZoneName = 'privatelink.queue.${storageDnsSuffix}'
var tablePrivateDnsZoneName = 'privatelink.table.${storageDnsSuffix}'
var filePrivateDnsZoneName = 'privatelink.file.${storageDnsSuffix}'

var storageBlobDataOwnerRoleId = 'b7e6dc6d-f1e8-4753-8033-0f276bb0955b'
var storageTableDataContributorRoleId = '0a9a7e1f-b9d0-4cc4-a60d-0319b160aaa3'
var storageFileDataPrivilegedContributorRoleId = '69566ab7-960f-475b-8e7c-b3118f30c6bd'
var storageFileDataSmbMiAdminRoleId = 'a235d3ee-5935-4cfb-8cc5-a3303ad5995e'
var monitoringMetricsPublisherRoleId = '3913510d-42f4-4e42-8a64-420c390055eb'

resource targetStorageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: targetStorageAccountName
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS'
  }
  properties: {
    accessTier: 'Hot'
    allowBlobPublicAccess: false
    allowCrossTenantReplication: false
    allowSharedKeyAccess: false
    defaultToOAuthAuthentication: true
    isHnsEnabled: false
    minimumTlsVersion: 'TLS1_2'
    networkAcls: {
      bypass: 'None'
      defaultAction: 'Deny'
      ipRules: []
      virtualNetworkRules: []
    }
    publicNetworkAccess: 'Disabled'
    supportsHttpsTrafficOnly: true
  }
}

resource targetFileService 'Microsoft.Storage/storageAccounts/fileServices@2023-05-01' = {
  parent: targetStorageAccount
  name: 'default'
  properties: {
    shareDeleteRetentionPolicy: {
      days: 7
      enabled: true
    }
  }
}

resource targetShare 'Microsoft.Storage/storageAccounts/fileServices/shares@2023-05-01' = {
  parent: targetFileService
  name: targetShareName
  properties: {
    accessTier: 'TransactionOptimized'
    shareQuota: 100
  }
}

resource virtualNetwork 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: virtualNetworkName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        virtualNetworkAddressPrefix
      ]
    }
    privateEndpointVNetPolicies: 'Disabled'
  }
}

resource integrationSubnet 'Microsoft.Network/virtualNetworks/subnets@2024-05-01' = {
  parent: virtualNetwork
  name: integrationSubnetName
  properties: {
    addressPrefix: integrationSubnetAddressPrefix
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

resource privateEndpointSubnet 'Microsoft.Network/virtualNetworks/subnets@2024-05-01' = {
  parent: virtualNetwork
  name: privateEndpointSubnetName
  properties: {
    addressPrefix: privateEndpointSubnetAddressPrefix
    privateEndpointNetworkPolicies: 'Disabled'
    privateLinkServiceNetworkPolicies: 'Enabled'
  }
  dependsOn: [
    verifierSubnet
  ]
}

resource verifierSubnet 'Microsoft.Network/virtualNetworks/subnets@2024-05-01' = {
  parent: virtualNetwork
  name: verifierSubnetName
  properties: {
    addressPrefix: verifierSubnetAddressPrefix
    privateEndpointNetworkPolicies: 'Enabled'
    privateLinkServiceNetworkPolicies: 'Enabled'
  }
  dependsOn: [
    integrationSubnet
  ]
}

resource blobPrivateDnsZone 'Microsoft.Network/privateDnsZones@2024-06-01' = {
  name: blobPrivateDnsZoneName
  location: 'global'
  tags: tags
}

resource queuePrivateDnsZone 'Microsoft.Network/privateDnsZones@2024-06-01' = {
  name: queuePrivateDnsZoneName
  location: 'global'
  tags: tags
}

resource tablePrivateDnsZone 'Microsoft.Network/privateDnsZones@2024-06-01' = {
  name: tablePrivateDnsZoneName
  location: 'global'
  tags: tags
}

resource filePrivateDnsZone 'Microsoft.Network/privateDnsZones@2024-06-01' = {
  name: filePrivateDnsZoneName
  location: 'global'
  tags: tags
}

resource blobPrivateDnsLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = {
  parent: blobPrivateDnsZone
  name: '${virtualNetworkName}-link'
  location: 'global'
  tags: tags
  properties: {
    registrationEnabled: false
    resolutionPolicy: 'Default'
    virtualNetwork: {
      id: virtualNetwork.id
    }
  }
}

resource queuePrivateDnsLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = {
  parent: queuePrivateDnsZone
  name: '${virtualNetworkName}-link'
  location: 'global'
  tags: tags
  properties: {
    registrationEnabled: false
    resolutionPolicy: 'Default'
    virtualNetwork: {
      id: virtualNetwork.id
    }
  }
}

resource tablePrivateDnsLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = {
  parent: tablePrivateDnsZone
  name: '${virtualNetworkName}-link'
  location: 'global'
  tags: tags
  properties: {
    registrationEnabled: false
    resolutionPolicy: 'Default'
    virtualNetwork: {
      id: virtualNetwork.id
    }
  }
}

resource filePrivateDnsLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = {
  parent: filePrivateDnsZone
  name: '${virtualNetworkName}-link'
  location: 'global'
  tags: tags
  properties: {
    registrationEnabled: false
    resolutionPolicy: 'Default'
    virtualNetwork: {
      id: virtualNetwork.id
    }
  }
}

resource hostStorageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: hostStorageAccountName
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS'
  }
  properties: {
    accessTier: 'Hot'
    allowBlobPublicAccess: false
    allowCrossTenantReplication: false
    allowSharedKeyAccess: false
    defaultToOAuthAuthentication: true
    isHnsEnabled: false
    minimumTlsVersion: 'TLS1_2'
    networkAcls: {
      bypass: 'None'
      defaultAction: 'Deny'
      ipRules: []
      virtualNetworkRules: []
    }
    publicNetworkAccess: 'Disabled'
    supportsHttpsTrafficOnly: true
  }
}

resource hostBlobPrivateEndpoint 'Microsoft.Network/privateEndpoints@2024-05-01' = {
  name: 'pe-${hostStorageAccountName}-blob'
  location: location
  tags: tags
  properties: {
    privateLinkServiceConnections: [
      {
        name: 'host-blob'
        properties: {
          groupIds: [
            'blob'
          ]
          privateLinkServiceId: hostStorageAccount.id
          privateLinkServiceConnectionState: {
            status: 'Approved'
            description: 'Approved by the infrastructure deployment.'
            actionsRequired: 'None'
          }
        }
      }
    ]
    subnet: {
      id: privateEndpointSubnet.id
    }
  }
}

resource hostQueuePrivateEndpoint 'Microsoft.Network/privateEndpoints@2024-05-01' = {
  name: 'pe-${hostStorageAccountName}-queue'
  location: location
  tags: tags
  properties: {
    privateLinkServiceConnections: [
      {
        name: 'host-queue'
        properties: {
          groupIds: [
            'queue'
          ]
          privateLinkServiceId: hostStorageAccount.id
          privateLinkServiceConnectionState: {
            status: 'Approved'
            description: 'Approved by the infrastructure deployment.'
            actionsRequired: 'None'
          }
        }
      }
    ]
    subnet: {
      id: privateEndpointSubnet.id
    }
  }
}

resource hostTablePrivateEndpoint 'Microsoft.Network/privateEndpoints@2024-05-01' = {
  name: 'pe-${hostStorageAccountName}-table'
  location: location
  tags: tags
  properties: {
    privateLinkServiceConnections: [
      {
        name: 'host-table'
        properties: {
          groupIds: [
            'table'
          ]
          privateLinkServiceId: hostStorageAccount.id
          privateLinkServiceConnectionState: {
            status: 'Approved'
            description: 'Approved by the infrastructure deployment.'
            actionsRequired: 'None'
          }
        }
      }
    ]
    subnet: {
      id: privateEndpointSubnet.id
    }
  }
}

resource targetFilePrivateEndpoint 'Microsoft.Network/privateEndpoints@2024-05-01' = {
  name: 'pe-${targetStorageAccountName}-file'
  location: location
  tags: tags
  properties: {
    privateLinkServiceConnections: [
      {
        name: 'target-file'
        properties: {
          groupIds: [
            'file'
          ]
          privateLinkServiceId: targetStorageAccount.id
          privateLinkServiceConnectionState: {
            status: 'Approved'
            description: 'Approved by the infrastructure deployment.'
            actionsRequired: 'None'
          }
        }
      }
    ]
    subnet: {
      id: privateEndpointSubnet.id
    }
  }
}

resource hostBlobPrivateDnsZoneGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' = {
  parent: hostBlobPrivateEndpoint
  name: 'default'
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'blob'
        properties: {
          privateDnsZoneId: blobPrivateDnsZone.id
        }
      }
    ]
  }
  dependsOn: [
    blobPrivateDnsLink
  ]
}

resource hostQueuePrivateDnsZoneGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' = {
  parent: hostQueuePrivateEndpoint
  name: 'default'
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'queue'
        properties: {
          privateDnsZoneId: queuePrivateDnsZone.id
        }
      }
    ]
  }
  dependsOn: [
    queuePrivateDnsLink
  ]
}

resource hostTablePrivateDnsZoneGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' = {
  parent: hostTablePrivateEndpoint
  name: 'default'
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'table'
        properties: {
          privateDnsZoneId: tablePrivateDnsZone.id
        }
      }
    ]
  }
  dependsOn: [
    tablePrivateDnsLink
  ]
}

resource targetFilePrivateDnsZoneGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' = {
  parent: targetFilePrivateEndpoint
  name: 'default'
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'file'
        properties: {
          privateDnsZoneId: filePrivateDnsZone.id
        }
      }
    ]
  }
  dependsOn: [
    filePrivateDnsLink
  ]
}

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: logAnalyticsWorkspaceName
  location: location
  tags: tags
  properties: {
    features: {
      enableLogAccessUsingOnlyResourcePermissions: true
    }
    publicNetworkAccessForIngestion: 'Enabled'
    publicNetworkAccessForQuery: 'Enabled'
    retentionInDays: 30
    sku: {
      name: 'PerGB2018'
    }
  }
}

resource applicationInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: applicationInsightsName
  location: location
  tags: tags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    DisableLocalAuth: true
    IngestionMode: 'LogAnalytics'
    RetentionInDays: 30
    WorkspaceResourceId: logAnalyticsWorkspace.id
    publicNetworkAccessForIngestion: 'Enabled'
    publicNetworkAccessForQuery: 'Enabled'
  }
}

resource hostingPlan 'Microsoft.Web/serverfarms@2024-04-01' = {
  name: hostingPlanName
  location: location
  tags: tags
  kind: 'app'
  sku: {
    name: 'P0v4'
    tier: 'PremiumV4'
    capacity: 1
  }
  properties: {
    reserved: false
  }
}

resource functionApp 'Microsoft.Web/sites@2024-04-01' = {
  name: functionAppName
  location: location
  tags: tags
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
  dependsOn: [
    hostBlobPrivateEndpoint
    hostQueuePrivateEndpoint
    hostTablePrivateEndpoint
    targetFilePrivateEndpoint
  ]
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

// SMBOAuth currently requires the SMB MI Admin role. Share scope limits the otherwise broad data actions to the proof share.
#disable-next-line BCP174
resource smbVerifierShareDataRoleAssignment 'Microsoft.Storage/storageAccounts/fileServices/fileshares/providers/roleAssignments@2022-04-01' = if (smbVerifierPrincipalId != null) {
  name: '${targetStorageAccountName}/default/${targetShareName}/Microsoft.Authorization/${guid(targetShare.id, smbVerifierPrincipalId!, storageFileDataSmbMiAdminRoleId)}'
  properties: {
    principalId: smbVerifierPrincipalId!
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', storageFileDataSmbMiAdminRoleId)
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
    hostBlobPrivateDnsZoneGroup
    hostQueuePrivateDnsZoneGroup
    hostTableDataContributorRoleAssignment
    hostTablePrivateDnsZoneGroup
    monitoringMetricsPublisherRoleAssignment
    targetFilePrivateDnsZoneGroup
    targetShareDataRoleAssignment
  ]
}

@description('The name of the Windows Function App.')
output functionAppName string = functionApp.name

@description('The default public hostname of the Windows Function App.')
output functionAppHostName string = functionApp.properties.defaultHostName

@description('The public SCM hostname used for Microsoft Entra-authenticated ZipDeploy.')
output functionAppScmHostName string = '${functionApp.name}.scm.azurewebsites.net'

@description('The name of the new keyless Functions host storage account.')
output hostStorageAccountName string = hostStorageAccount.name

@description('The name of the new West-local keyless target storage account.')
output targetStorageAccountName string = targetStorageAccount.name

@description('The resource ID of the new West-local keyless target storage account.')
output targetStorageAccountId string = targetStorageAccount.id

@description('The name of the newly created target Azure Files share.')
output targetShareName string = targetShare.name

@description('The name of the dedicated virtual network.')
output virtualNetworkName string = virtualNetwork.name

@description('The resource ID of the dedicated virtual network.')
output virtualNetworkId string = virtualNetwork.id

@description('The system-assigned identity principal ID for propagation and validation checks.')
output functionPrincipalId string = functionApp.identity.principalId
