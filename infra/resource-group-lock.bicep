targetScope = 'resourceGroup'

metadata name = 'Project resource-group deletion protection'
metadata description = 'Applies the deterministic CanNotDelete lock before the nested application deployment to protect partial-failure resources while permitting create and update operations.'

@description('The predictable lock name used for explicit authorized cleanup.')
param lockName string

resource resourceGroupDeletionLock 'Microsoft.Authorization/locks@2020-05-01' = {
  name: lockName
  properties: {
    level: 'CanNotDelete'
    notes: 'Protects the project resource group. Remove this exact lock only after explicit unlock authorization and before separately authorized cleanup.'
  }
}

@description('The predictable name of the project resource-group deletion lock.')
output lockName string = resourceGroupDeletionLock.name

@description('The resource ID of the project resource-group deletion lock.')
output lockId string = resourceGroupDeletionLock.id
