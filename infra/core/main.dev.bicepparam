using 'main.bicep'

param tags = {
  ApplicationName: 'Biotrackr'
  Component: 'Core-Infra'
  Environment: 'Dev'
}
param baseName = 'biotrackr'
param environment = 'dev'
// Left empty because this repository is public. The deploy workflow passes the real address.
param alertEmailAddress = ''
