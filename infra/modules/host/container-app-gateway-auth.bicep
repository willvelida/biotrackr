metadata name = 'Container App Gateway Authentication'
metadata description = 'Makes a Container App refuse every request that does not carry a token from an allowed identity'

@description('The name of the Container App to protect')
param containerAppName string

@description('The Microsoft Entra tenant ID that issues the tokens')
param tenantId string

@description('The application (client) ID of the app registration that tokens must be issued for')
param apiClientId string

@description('The application (client) IDs of the identities that may call the Container App')
@minLength(1)
param allowedClientIds array

@description('Paths that anyone can reach without a token. Keep this to health checks that return no data')
param excludedPaths array

resource containerApp 'Microsoft.App/containerApps@2024-03-01' existing = {
  name: containerAppName
}

resource gatewayAuth 'Microsoft.App/containerApps/authConfigs@2024-03-01' = {
  name: 'current'
  parent: containerApp
  properties: {
    platform: {
      enabled: true
    }
    globalValidation: {
      unauthenticatedClientAction: 'Return401'
      excludedPaths: excludedPaths
    }
    identityProviders: {
      azureActiveDirectory: {
        enabled: true
        registration: {
          clientId: apiClientId
          openIdIssuer: '${environment().authentication.loginEndpoint}${tenantId}/v2.0'
        }
        validation: {
          allowedAudiences: [
            apiClientId
          ]
          defaultAuthorizationPolicy: {
            allowedApplications: allowedClientIds
          }
        }
      }
    }
  }
}
