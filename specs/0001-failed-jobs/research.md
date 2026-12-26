# Research: Failed jobs show as succeeded

## In short

All seven workers in the six job services exit with code 0 when they fail, so Azure records the run as a success. Letting the error escape the worker does not fix it, because the exit code is still 0. Setting the exit code does. Reporting failures correctly also turns on a retry that has never worked for the three report jobs, and the owner needs to decide whether to keep it.

## Findings

### Every worker exits with 0 when it fails

* **Status:** Confirmed
* **Proof:** On 2026-12-26 a small test program outside the repository ran each real worker in a .NET 10 host (`Microsoft.Extensions.Hosting` 10.0.3, the version the jobs use), with a fake dependency that throws. Nothing real was contacted. Activity, Food, Sleep, Vitals, Reporting, Fitbit auth and Withings auth all exited with 0.
* **Why it matters:** the bug is in all six job services, not only the three whose `AGENTS.md` mentions it.

### The worker returns 1, and nothing reads it

* **Status:** Confirmed
* **Proof:** each worker catches the error and returns 1 from `Task<int> ExecuteAsync`. `BackgroundService.ExecuteAsync` is declared as `Task`, so the host never sees the number. Each `Program.cs` ends with `host.Run()`, which returns nothing. No service sets `ExitCode` (`git grep -E "ExitCode|Environment\.Exit" -- "src/*.cs"` finds nothing).

  | Worker | `return 1` | `host.Run()` |
  |---|---|---|
  | `src/Biotrackr.Activity.Svc/Biotrackr.Activity.Svc/Workers/ActivityWorker.cs` | line 46 | `Program.cs:109` |
  | `src/Biotrackr.Food.Svc/Biotrackr.Food.Svc/Workers/FoodWorker.cs` | line 51 | `Program.cs:109` |
  | `src/Biotrackr.Sleep.Svc/Biotrackr.Sleep.Svc/Worker/SleepWorker.cs` | line 41 | `Program.cs:107` |
  | `src/Biotrackr.Vitals.Svc/Biotrackr.Vitals.Svc/Workers/VitalsWorker.cs` | line 94 | `Program.cs:106` |
  | `src/Biotrackr.Reporting.Svc/Biotrackr.Reporting.Svc/Workers/ReportingWorker.cs` | line 33 | `Program.cs:134` |
  | `src/Biotrackr.Auth.Svc/Biotrackr.Auth.Svc/AuthWorker.cs` | line 33 | `Program.cs:44` |
  | `src/Biotrackr.Auth.Svc/Biotrackr.Auth.Svc/WithingsAuthWorker.cs` | line 33 | `Program.cs:44` |

* **Why it matters:** the unit tests that check for `1` pass today, so they do not catch this. A test has to check the exit code of the process, or whatever sets it.

### Letting the error escape does not fix it

* **Status:** Confirmed
* **Proof:** in the same test program, a worker that lets the error escape exited with 0 in five runs out of five, with and without calling `StopApplication()`. A worker that sets `Environment.ExitCode = 1` exited with 1 in five out of five.
* **Why it matters:** removing the `catch` looks like the simplest fix, and it would change nothing.

### Errors do reach the worker

* **Status:** Confirmed
* **Proof:** every `catch (Exception)` in Activity.Svc, Food.Svc, Sleep.Svc, Vitals.Svc and Auth.Svc, outside the workers themselves, ends in `throw`. Withings errors that arrive with HTTP 200 are turned into exceptions (`WithingsRefreshTokenService.cs:89`, `WithingsService.cs:101`). In Reporting.Svc, a failed report, a timeout and a failed email all throw (`ReportingApiService.cs:112` and `118`, `EmailService.cs:76`).
* **Why it matters:** the worker, or the code that starts it, is the only place that needs to change.

### Azure decides success from the exit code

* **Status:** Likely
* **Proof:** Microsoft's [jobs page](https://learn.microsoft.com/en-us/azure/container-apps/jobs) has "successful and failed" executions and retries "a failed replica", but does not define failure. An independent [lab test](https://yeongseon.dev/azure-paas-troubleshooting-labs/container-apps/job-execution-failures/overview/) saw Succeeded for exit code 0 and Failed for any other. Missing: a run in this subscription.
* **Why it matters:** the first failed run after deployment should be checked in the execution history.

### The report jobs would start to retry

* **Status:** Confirmed for the setting, Likely for the effects
* **Proof:** the weekly, monthly and yearly jobs set `replicaRetryLimit: 1` (`infra/apps/reporting-service-weekly/main.bicep:79`, and line 63 of the monthly and yearly files). The other jobs use the default of 0 (`infra/modules/host/container-app-jobs.bicep:35`). A failed run has always exited with 0, so an error that the worker caught has never been retried.
* **Why it matters:** a retry runs everything again from the start (`SummaryService.cs:32-60`):
  * It generates a new report, which uses AI credits. Nothing checks whether one exists for those dates.
  * If the first run timed out, its report may still be in progress. Every report job empties `/tmp/reports` when it starts, so the two can delete each other's files (`src/Biotrackr.Reporting.Api/AGENTS.md:7`).
  * If the email was accepted but the check on it failed (`EmailClientWrapper.cs:20`), the owner gets it twice.
  * A run that timed out has little time left to retry. The report limit is 25 minutes by default, the job's limit is 30, and Microsoft's page says the job's limit covers all the retries.

### The login jobs do not retry, and should not start to

* **Status:** Confirmed
* **Proof:** neither auth job sets `replicaRetryLimit`, so both use 0. Each refresh returns a new refresh token (`src/Biotrackr.Auth.Svc/AGENTS.md:6`).
* **Why it matters:** if saving the new token fails, trying again with the old one may not work. The fix must not add a retry here.

### Nothing tells the owner that a job failed

* **Status:** Confirmed
* **Proof:** the only alerts are for too many tool calls and for HTTP 401 and 403 responses (`infra/modules/monitoring/agent-alerts.bicep:47` and `83`).
* **Why it matters:** after the fix, a failed run shows as failed in the execution history, but the owner still has to look.

### An alert on failed runs is possible

* **Status:** Likely
* **Proof:** Azure Monitor has a [Job Executions metric](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/supported-metrics/microsoft-app-jobs-metrics) for `Microsoft.App/jobs`, sampled every minute, with `state` as a dimension. An email group already exists, but it belongs to the Chat API's Bicep (`infra/modules/monitoring/agent-alerts.bicep:31`, called from `infra/apps/chat-api/main.bicep:472`). Missing: the exact name of the failed state, and a test in this subscription. Azure also writes a log entry when a run fails, with the reason `BackoffLimitExceeded` or `DeadlineExceeded`, according to its [support engineers](https://azureossd.github.io/2023/10/30/Troubleshooting-failed-job-executions-on-Container-App-Jobs/).
* **Why it matters:** the alert needs no new code in the jobs, but the plan has to settle where it lives and which email group it uses.
### A report with missing data still counts as a success

* **Status:** Confirmed
* **Proof:** when a health data tool fails twice, `HealthDataService.cs:42-61` returns an empty result and the email is still sent.
* **Why it matters:** no error is raised, so correcting the exit code does not change this. It is separate from this bug, unless the owner wants it included.

### Startup failures already show as failed

* **Status:** Confirmed for .NET, not run for each job
* **Proof:** in the test program, an error thrown while the host was being built gave a non-zero exit code. In each job, bad settings or a missing Key Vault address would fail at that point, before the worker starts.
* **Why it matters:** only failures inside the worker are hidden.

## What the work would touch

| Service or file | Why |
|---|---|
| `src/Biotrackr.Auth.Svc/` | Two workers. Remove the line in `AGENTS.md`. Deploys two jobs. |
| `src/Biotrackr.Vitals.Svc/` | One worker. Remove the line in `AGENTS.md`. |
| `src/Biotrackr.Reporting.Svc/` | One worker. Remove the line in `AGENTS.md`. Deploys three jobs. |
| `src/Biotrackr.Activity.Svc/`, `src/Biotrackr.Food.Svc/`, `src/Biotrackr.Sleep.Svc/` | One worker each |
| `infra/apps/reporting-service-weekly/`, `-monthly/`, `-yearly/` | Only if the retry is turned off. A change under `infra/` is a hard limit. |

Changing all six services starts nine deployment workflows, and each one waits for the owner's approval.

## Where the documents are wrong

None found. The `AGENTS.md` files for Auth.Svc, Vitals.Svc and Reporting.Svc describe the bug correctly, and that line has to go when it is fixed. Activity.Svc, Food.Svc and Sleep.Svc have the same bug and no `AGENTS.md`.

## Options

### How to set the exit code

1. **Set `Environment.ExitCode = 1` where the worker catches the error.** One line per worker. The value belongs to the whole process, so a unit test has to put it back. A trial showed that a value left behind does not make `dotnet test` fail.
2. **Have the worker record its result, and return it from `Program.cs`.** Nothing global to reset, but it needs a new class in each of the six services, and `Program.cs` is not covered by unit tests.

Recommended: option 1, because it is the smaller change and it was shown to work.

### What to do about the report retry

1. **Turn it off,** by setting `replicaRetryLimit` to 0 in the three Bicep files. A failure shows as failed, and the owner runs the job again by hand.
2. **Leave it at 1.** A short outage may fix itself, at the cost of a second report and, rarely, a second email.

Recommended: option 1. The retry has never run for a caught error, so turning it off keeps what happens today.

### Which services to include

1. **All six.** The change is the same in each, and they stay alike.
2. **Auth, Vitals and Reporting only.** Three services and six deployments, instead of six and nine. The Fitbit jobs keep the bug until they are replaced.

The owner chose option 2 on 2026-12-26, because the Fitbit jobs will be retired soon. The Fitbit login is left out too.

## Still unknown

* **Whether any past run failed without being noticed.** The owner can search the logs for `Exception thrown`.
* **Which of these jobs are switched on in Azure.** The owner can check in the portal. A job that is off cannot show the fix working.
* **The live value of the report time limit.** App Configuration can override the 25 minutes in `Settings.cs`. The owner can look for `Biotrackr:ReportTimeoutMinutes`.
