@description('The name of the Auth Garmin Service application')
param name string

@description('The image that the Auth Garmin Service will use')
param imageName string

@description('The region where the Auth Garmin Service application will be deployed')
param location string

@description('The tags that will be applied to the Auth Garmin Service application')
param tags object

@description('The name of the Container App Environment that this Auth Garmin Service Application will use')
param containerAppEnvironmentName string

@description('The name of the Container Registry this Auth Garmin Service will pull images from')
param containerRegistryName string

@description('The name of the user-assigned identity that the Auth Garmin Service will use')
param uaiName string

@description('The name of the Key Vault that will be used by the Auth Garmin Service')
param keyVaultName string

@description('The name of the App Insights workspace that the Auth Garmin Service sends logs to')
param appInsightsName string

resource uai 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' existing = {
  name: uaiName
}

resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' existing = {
  name: keyVaultName
}

resource appInsights 'Microsoft.Insights/components@2020-02-02' existing = {
  name: appInsightsName
}

module authGarminService '../../modules/host/container-app-jobs.bicep' = {
  name: 'auth-garmin-svc'
  params: {
    name: name
    location: location
    tags: tags
    containerAppEnvironmentName: containerAppEnvironmentName
    containerRegistryName: containerRegistryName
    cronExpression: '0 */6 * * *'
    envVariables: [
      {
        name: 'keyvaulturl'
        value: keyVault.properties.vaultUri
      }
      {
        name: 'managedidentityclientid'
        value: uai.properties.clientId
      }
      {
        name: 'applicationinsightsconnectionstring'
        value: appInsights.properties.ConnectionString
      }
      {
        name: 'provider'
        value: 'garmin'
      }
    ]
    imageName: imageName
    uaiName: uaiName
  }
}
