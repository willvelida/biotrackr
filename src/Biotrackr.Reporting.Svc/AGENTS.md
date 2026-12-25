# Biotrackr.Reporting.Svc

One project, deployed three times: weekly, monthly and yearly. The `summarycadence` environment variable picks which, so every code change affects all three.

* Never run it with real settings. It sends a real email.
* The date ranges in `SummaryService.cs` depend on the schedules in Bicep. The yearly report runs on 27 December and covers the year up to that day, so change both together.
* The email settings and the API key are created only by `infra/apps/reporting-service-weekly/main.bicep`. The monthly and yearly jobs read them from App Configuration.
* In `Program.cs`, environment variables load after App Configuration on purpose. The other way round, the job signs in as the Chat API.
* Keep `ReportTimeoutMinutes` (25) below `replicaTimeout` (30 minutes) in all three Bicep files. Otherwise Azure stops the job before it can log the timeout.
* If a health data tool fails twice, the report goes out without that data. Check the logs for `returned error` before blaming the report generator.
* A failed run still exits with code 0, so Azure shows the job as succeeded. The `1` that `ExecuteAsync` returns is ignored. Look for `Exception thrown` in the logs.
