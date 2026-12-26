# Plan: Failed jobs show as succeeded

Spec: [spec.md](spec.md)

## Approach

Each worker sets the exit code of its process when it catches an error, so Azure sees the failure. One alert watches the logs that Azure itself writes about the five jobs, and sends an email for each failed run. Azure writes those logs even when a job crashes before it can log anything, so the alert does not depend on our code.

Choices made:

* **Logs, not the Job Executions metric.** Microsoft does not document what the metric calls a failed run, or whether an old failure keeps being counted. The log entries for a failed run are [described by Azure support engineers](https://azureossd.github.io/2023/10/30/Troubleshooting-failed-job-executions-on-Container-App-Jobs/): `Reason_s` is `BackoffLimitExceeded`, or `DeadlineExceeded` when the run took too long.
* **The alert lives in `infra/core/`, with its own email group.** It covers jobs from five templates. The existing group belongs to the Chat API's template, and a new environment deploys core before any app, so core must not depend on it.
* **The alert is expected to cost about US$1.50 a month** for a check every 5 minutes, plus a little when jobs fail. That comes from a third-party price list, so look at the price Azure shows on the rule. Every 15 minutes is about US$0.50, but could miss the 15-minute limit in AC5.

## Tasks

### T1: A failed run of any of the five jobs sends an email that names it

* Files: `infra/modules/monitoring/job-alerts.bicep`, `infra/core/main.bicep`, `infra/core/main.dev.bicepparam`, `.github/workflows/deploy-core-infra.yml`, `docs/infrastructure.md`
* Covers: AC5, AC6
* Do:
  * Add the module `job-alerts.bicep`, in the style of `infra/modules/monitoring/agent-alerts.bicep`. Parameters: `baseName`, `environment`, `location`, `logAnalyticsName`, `jobNames` (array), `alertEmailAddress` and `tags`.
  * It creates an action group named `ag-${baseName}-job-alerts-${environment}` with the short name `JobAlerts`, and a `Microsoft.Insights/scheduledQueryRules@2023-03-15-preview` named `alert-failed-jobs-${environment}`.
  * The rule's scope is the Log Analytics workspace, not Application Insights. Set `evaluationFrequency` and `windowSize` to `PT5M`, and `skipQueryValidation` to `true`. Set `autoMitigate` to `false`, or Azure also sends a "resolved" email after each failure.
  * Split by the dimensions `JobName_s` and `ExecutionName_s`, each with `operator: 'Include'` and `values: ['*']`. This puts the job's name in the email, and keeps two failed runs apart. One run can still send two emails if Azure logs both reasons more than 5 minutes apart. Use `timeAggregation: 'Count'`, `operator: 'GreaterThan'`, `threshold: 0`, and `failingPeriods` of 1 out of 1.
  * The query, with `JOB_NAMES` replaced through `replace(..., 'JOB_NAMES', string(jobNames))`. A draft of this compiled on 2026-12-26.

    ```kusto
    ContainerAppSystemLogs_CL
    | where JobName_s in (dynamic(JOB_NAMES))
    | where Reason_s in ("BackoffLimitExceeded", "DeadlineExceeded")
    | summarize Failures = count() by JobName_s, ExecutionName_s
    ```

  * Call the module from `infra/core/main.bicep`. Build the five names from `baseName` and `environment`: `biotrackr-auth-withings-svc-dev`, `biotrackr-vitals-svc-dev`, `biotrackr-rpt-svc-weekly-dev`, `biotrackr-rpt-svc-monthly-dev` and `biotrackr-rpt-svc-yearly-dev`. They must match `param name` in each job's `main.dev.bicepparam`.
  * Add `param alertEmailAddress` to `infra/core/main.bicep`, and set it to `''` in `main.dev.bicepparam`. The file does not compile without a value. Do not put a real address there, because the repository is public.
  * In `deploy-core-infra.yml`, add `inject-alert-email: true` under `with`, and `alert-email-address: ${{ secrets.EMAIL_ADDRESS }}` under `secrets`, to the `validate`, `preview` and `deploy-dev` jobs. `deploy-chat-api.yml:105` and `111` show the pattern.
  * Add "job alerts" to the `monitoring/` row in `docs/infrastructure.md:35`.
* Check: `az bicep build --file infra/core/main.bicep` and `az bicep build-params --file infra/core/main.dev.bicepparam` both succeed. In the compiled core template, `jobNames` holds five expressions, for `auth-withings`, `vitals` and the three `rpt-svc` jobs, and none for a Fitbit job. The compiled query is built from `jobNames`. The full names are only filled in at deployment, so compare them with the `what-if`.
* Needs: nothing

### T2: A failed report run exits with 1, and Azure does not run it again

* Files: `src/Biotrackr.Reporting.Svc/`, `infra/apps/reporting-service-weekly/main.bicep`, `infra/apps/reporting-service-monthly/main.bicep`, `infra/apps/reporting-service-yearly/main.bicep`
* Covers: AC1, AC2, AC3, AC4, AC7
* Do:
  * In `Workers/ReportingWorker.cs`, replace `return 1;` (line 33) with `Environment.ExitCode = 1;`. Then remove `return 0;` and make `ExecuteAsync` return `Task`. Nothing reads the number, and it is what hid this fault. Keep the log line and the `finally` block.
  * Do not remove the `catch`. Letting the error escape still exits with 0 (see `research.md`).
  * In `ReportingWorkerShould.cs`, add a test that `Environment.ExitCode` is 1 after a failure, and one that it is 0 after a success. The failure test also checks for one `LogLevel.Error` call, because no test here covers that log line today and AC3 needs it. The value belongs to the whole test process, so set it to 0 in the constructor and again in `Dispose`.
  * Set `replicaRetryLimit` to `0` in the three Bicep files (weekly line 79, monthly and yearly line 63), with a short comment: a retry would generate and email the report again.
  * In `AGENTS.md`, replace line 11 with what is true now: a failed run exits with 1 because the worker sets `Environment.ExitCode`, and letting the error escape would exit with 0.
* Check: the new failure test fails before the change and passes after it. `bash scripts/verify.sh --contract Biotrackr.Reporting.Svc` passes. `az bicep build` succeeds for all three templates, and each shows a retry limit of 0.
* Needs: nothing. The code and the Bicep must be merged together, or a failed report would run twice.

### T3: A failed vitals run exits with 1

* Files: `src/Biotrackr.Vitals.Svc/`
* Covers: AC1, AC2, AC3, AC7
* Do: the same change in `Workers/VitalsWorker.cs` (`return 1;` is on line 94), the same two tests in `VitalsWorkerShould.cs`, and the same change to line 11 of `AGENTS.md`.
* Check: the new failure test fails before the change and passes after it. `bash scripts/verify.sh --contract Biotrackr.Vitals.Svc` passes.
* Needs: nothing

### T4: A failed Withings login exits with 1

* Files: `src/Biotrackr.Auth.Svc/`
* Covers: AC1, AC2, AC3, AC7
* Do:
  * The same change in `WithingsAuthWorker.cs` (`return 1;` is on line 33), and the same two tests in `WithingsAuthWorkerShould.cs`.
  * Leave `AuthWorker.cs` alone. It is the Fitbit login, which the spec leaves out.
  * Change line 8 of `AGENTS.md` to say that only the Fitbit login still exits with 0 when it fails.
  * Do not add a retry, and do not call a real token endpoint. Each refresh replaces the saved token.
* Check: the new failure test fails before the change and passes after it. `bash scripts/verify.sh --contract Biotrackr.Auth.Svc` passes.
* Needs: nothing

### T5: The email and the failed status are proven in `dev`

* Files: `specs/0001-failed-jobs/changes.md`, `specs/0001-failed-jobs/review.md`
* Covers: AC4, AC5, AC6
* Do: this runs after T1 to T4 are merged and deployed. The owner runs the commands, or approves each one, because they change Azure.
  1. Save the weekly report job's template to a file outside the repository, because it holds a connection string. Use `az containerapp job show --query properties.template --output yaml`. Change `summarycadence` to `not-a-cadence`, and start the job once with `az containerapp job start --yaml`. This does not change the job itself. `SummaryService.cs:37` rejects the value before any data is read, so no report and no email summary is made. Delete the saved file afterwards.
  2. Check that the run shows as Failed in the execution history, that it had one attempt, and that an email naming `biotrackr-rpt-svc-weekly-dev` arrives within 15 minutes. Count the emails.
  3. Azure may leave a failed run as Running until the job's time limit, which is 30 minutes here. If the email takes longer than 15 minutes, stop and go back to the owner, because AC5 is not met.
  4. Wait for one scheduled run of the Withings login that succeeds, and check that no email comes. Do not start that job by hand.
  5. Record the times and results in `changes.md`, and update AC4 to AC6 in `review.md`. Leave out the email address.
* Check: `changes.md` has the time the container stopped, the time the run was marked Failed, the time and number of emails, and the result of the login run.
* Needs: T1, T2, T3, T4

## Order and deployment

Build T1 to T4 on one branch and review them. The review marks the `dev` parts of AC4 to AC6 as not proven yet. T5 then goes in a second, small pull request.

Merging the first one starts seven deployments, and each waits for the owner: core, the Withings login, the Fitbit login, Vitals, and the three reports. The Fitbit login has no change in behaviour, so its deployment can be cancelled.

They can go live in any order. If the alert is late, a failed run shows as failed but sends no email. If a job is late, it keeps reporting success, as it does today.

**The log columns are there.** The owner ran this on 2026-12-26, and both `JobName_s` and `ExecutionName_s` exist:

```kusto
ContainerAppSystemLogs_CL
| where TimeGenerated > ago(30d) and isnotempty(JobName_s)
| summarize Runs = dcount(ExecutionName_s) by JobName_s, Reason_s
```

* Only the Withings login ran in those 30 days: 360 runs, all logged as `Completed` under its full name.
* No run was logged as failed, so `BackoffLimitExceeded` has not been seen in this subscription yet. T5 is what proves it.
* A few entries use the name without `-dev`. They look like entries about the schedule and not about a run, because the 360 runs are all under the full name. The query in T1 leaves them out.
**Before approving the core deployment**, the owner should read the `what-if` closely. This deployment covers everything shared, including Cosmos DB, Key Vault and API Management. It should add one email group and one alert rule, and nothing else that matters.

A job that is switched off is updated but not switched on. The weekly report job did not run in the 30 days before 2026-12-26, so it is probably off, and T5 may need the owner to switch it on first.

## Hard limits

* **Touches `infra/`:** T1 and T2.
* **Touches `.github/workflows/`:** T1. It passes an existing secret to the core deployment, as the Chat API's workflow already does.

## If it goes wrong

* **Too many emails, or wrong ones:** turn off the alert rule `alert-failed-jobs-dev` in the portal, then fix the query. The next core deployment turns it back on, so merge the fix before that.
* **A job misbehaves:** revert the pull request and approve the deployments again. The jobs go back to reporting success when they fail. A deployment does not delete what was removed from a template, so also delete `alert-failed-jobs-dev` and `ag-biotrackr-job-alerts-dev` by hand, or the rule keeps costing money. No data or schema changes.

## Critique

A fresh subagent, 2026-12-26

| Finding | How bad | What was done |
|---|---|---|
| T1's check could not pass, because the compiled template does not hold the full job names | Medium | Fixed. It now checks the expressions, and the `what-if` shows the names. |
| No test checks that the report worker logs its error, so nothing proved AC3 for it | Medium | Fixed. T2's new test checks it. |
| Reverting would leave the alert and email group behind, and turning the rule off by hand does not last | Medium | Fixed under "If it goes wrong" |
| Azure may show a failed run as Running for up to 30 minutes, which could break AC5 | Medium | T5 now measures it, and stops if the email is late. Only a real run can settle it. |
| The check on the log columns came after the merge, and had no time limit | Low | Fixed. The owner ran it before merging the plan, and the columns exist. |
| One failed run could send two emails | Low | The plan now says so, and T5 counts them. AC5 is still met. |
| T5 saved a file with a connection string and did not say where | Low | Fixed. It goes outside the repository and is deleted. |

## Changes to this plan

None
