# Spec: Failed jobs show as succeeded

## Goal

When a Withings or report job fails, Azure shows that run as failed, and the owner gets an email about it.

## Who it is for

The owner, who runs these jobs and has no other sign that one has stopped working

## Why

These jobs report success even when they fail, so a broken login, a missing day of vitals or a missing report goes unnoticed. The proof is in [research.md](research.md).

## Acceptance checks

The jobs are the Withings login, Vitals, and the weekly, monthly and yearly reports.

| ID | What must be true | How it is proven |
|---|---|---|
| AC1 | When one of these jobs hits an error while it is working, the run ends with an exit code other than 0 | A test for each of the three workers, which fails without the change |
| AC2 | When the work succeeds, the run ends with exit code 0 | A test for each of the three workers |
| AC3 | The error is still written to the logs, and the job still stops by itself | Existing unit tests still pass |
| AC4 | A report job that fails is not run again by Azure | The compiled Bicep has a retry limit of 0 for all three. After a deliberate failure in `dev`, the run has one attempt. |
| AC5 | When a run of any of the five jobs fails, the owner gets an email within 15 minutes that names the job | The compiled Bicep covers all five jobs. After a deliberate failure in `dev`, the run shows as failed and the email arrives. |
| AC6 | A run that succeeds sends no email | A successful run in `dev` |
| AC7 | No `AGENTS.md` says that these jobs exit with 0 when they fail | Read the files for Auth.Svc, Vitals.Svc and Reporting.Svc |

## Ideas for the plan

* Set the process exit code where the worker catches the error. Letting the error escape was tried, and does not work.
* Azure publishes a [Job Executions metric](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/supported-metrics/microsoft-app-jobs-metrics) that can be split by state. The other way is a search of the logs, as `infra/modules/monitoring/agent-alerts.bicep` does for the Chat API.
* For the deliberate failure, start a report job once with a `summarycadence` that does not exist. `SummaryService.cs:37` rejects it before any data is read, so no report or email is made. Do not use the login job for this.

## Not included

* The Fitbit jobs: Activity, Food, Sleep and the Fitbit login. They keep the fault until they are retired.
* Removing the monthly and yearly reports
* A report that is sent with some of its data missing. It raises no error, so it still counts as a success.
* Running a failed job again automatically

## Services affected

* `src/Biotrackr.Auth.Svc/`: the Withings worker only. The Fitbit login is built from the same folder, so its deployment starts too.
* `src/Biotrackr.Vitals.Svc/`
* `src/Biotrackr.Reporting.Svc/`
* `infra/`: the retry limit for the three report jobs, and the alert
* `.github/workflows/deploy-core-infra.yml`: passes the owner's email address to the deployment that creates the alert

## Hard limits reached

* Touches `infra/`, which deploys after merge. It needs review and a `what-if` preview.
* Touches `.github/workflows/`, to pass an existing secret to the core deployment.

## Risks

* **A short outage now needs a person.** Azure maintenance can also stop a report partway. With no retry, the owner has to start a failed report again by hand. Each report works out its dates from the day it runs, so a weekly one has to be started again before the next Sunday (UTC), and a monthly one in the same month.
* **The alert may not work and nobody would know.** AC5 is there to prove it once with a real failure.
* **A new alert may add a small monthly charge.** The plan should give the figure.

## Open questions

None. The owner answered these on 2026-12-26:

* One email for each failed run is fine, even if a long outage of the Withings login sends up to 12 a day.
* 15 minutes is soon enough for the email.
