metadata name = 'West US 2 subscription deployment wrapper'
metadata description = 'Creates the locked West US 2 resource group, deploys the 35-resource P0v4 Function graph, and applies the project deletion lock.'

targetScope = 'subscription'

@description('The locked Azure region for the West US 2 deployment.')
@allowed([
  'westus2'
])
param location string = 'westus2'

@description('The resource group created for the West US 2 deployment.')
param resourceGroupName string = 'rg-azfuncsmb-dev-westus2'

@description('Tags to apply to the resource group and resources.')
param tags object = {}

@description('Optional object ID of the independent SMB verifier managed identity.')
@minLength(36)
@maxLength(36)
param smbVerifierPrincipalId string?

resource targetResourceGroup 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: resourceGroupName
  location: location
  tags: tags
}

module resourceGroupProtection 'resource-group-lock.bicep' = {
  name: 'apply-resource-group-protection'
  scope: targetResourceGroup
  params: {
    lockName: 'lock-azfuncsmb-protect'
  }
}

module westDeployment 'main.bicep' = {
  name: 'west-us-2-function-redesign'
  scope: targetResourceGroup
  params: {
    location: location
    tags: tags
    smbVerifierPrincipalId: smbVerifierPrincipalId
  }
  dependsOn: [
    resourceGroupProtection
  ]
}

@description('The resource ID of the West US 2 resource group.')
output resourceGroupId string = targetResourceGroup.id

@description('The predictable name of the project resource-group deletion lock.')
output resourceGroupLockName string = resourceGroupProtection.outputs.lockName

@description('The resource ID of the project resource-group deletion lock.')
output resourceGroupLockId string = resourceGroupProtection.outputs.lockId

@description('The name of the deployed Windows Function App.')
output functionAppName string = westDeployment.outputs.functionAppName

@description('The resource ID of the protected target storage account.')
output targetStorageAccountId string = westDeployment.outputs.targetStorageAccountId

@description('The resource ID of the protected virtual network.')
output virtualNetworkId string = westDeployment.outputs.virtualNetworkId

@description('The system-assigned Function identity principal ID.')
output functionPrincipalId string = westDeployment.outputs.functionPrincipalId
