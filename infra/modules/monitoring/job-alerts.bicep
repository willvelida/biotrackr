metadata name = 'Job Alert Rules'
metadata description = 'Azure Monitor scheduled query rule that sends an email when a run of a Container App job fails'

@description('The base name given to all resources')
@minLength(5)
@maxLength(50)
param baseName string

@description('The environment that these resources will be deployed to')
param environment string

@description('Location for the alert rule')
@allowed([
  'australiaeast'
])
param location string

@description('The name of the Log Analytics workspace that holds the Container Apps system logs')
param logAnalyticsName string

@description('The full names of the Container App jobs to watch')
param jobNames string[]

@description('Email address for alert notifications')
param alertEmailAddress string

@description('The tags that will be applied to these resources')
param tags object

// Azure writes these entries itself, so a job that crashes before it can log is still caught.
var failedJobsQuery = replace('''
  ContainerAppSystemLogs_CL
  | where JobName_s in (dynamic(JOB_NAMES))
  | where Reason_s in ("BackoffLimitExceeded", "DeadlineExceeded")
  | summarize Failures = count() by JobName_s, ExecutionName_s
''', 'JOB_NAMES', string(jobNames))

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2023-09-01' existing = {
  name: logAnalyticsName
}

resource actionGroup 'Microsoft.Insights/actionGroups@2023-01-01' = {
  name: 'ag-${baseName}-job-alerts-${environment}'
  location: 'global'
  tags: tags
  properties: {
    groupShortName: 'JobAlerts'
    enabled: true
    emailReceivers: [
      {
        name: 'Biotrackr Admins'
        emailAddress: alertEmailAddress
      }
    ]
  }
}

resource failedJobsAlert 'Microsoft.Insights/scheduledQueryRules@2023-03-15-preview' = {
  name: 'alert-failed-jobs-${environment}'
  location: location
  tags: tags
  properties: {
    description: 'Fires when a run of a Garmin, Withings, activity, vitals or report job fails'
    severity: 1
    enabled: true
    evaluationFrequency: 'PT5M'
    windowSize: 'PT5M'
    scopes: [logAnalytics.id]
    skipQueryValidation: true
    // Otherwise Azure sends a second, "resolved" email after every failure.
    autoMitigate: false
    criteria: {
      allOf: [
        {
          query: failedJobsQuery
          timeAggregation: 'Count'
          operator: 'GreaterThan'
          threshold: 0
          // Puts the job's name in the email, and keeps two failed runs apart.
          dimensions: [
            {
              name: 'JobName_s'
              operator: 'Include'
              values: ['*']
            }
            {
              name: 'ExecutionName_s'
              operator: 'Include'
              values: ['*']
            }
          ]
          failingPeriods: {
            numberOfEvaluationPeriods: 1
            minFailingPeriodsToAlert: 1
          }
        }
      ]
    }
    actions: {
      actionGroups: [actionGroup.id]
    }
  }
}
