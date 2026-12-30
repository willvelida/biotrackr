# Changes: Failed jobs show as succeeded

Plan: [plan.md](plan.md)

## T1: A failed run of any of the five jobs sends an email that names it

* **The plan was right that:** the five names match `param name` in each job's `main.dev.bicepparam`, the three workflow templates already accept `inject-alert-email`, and nothing alerts on a failed job. Before the change, the compiled core template had no `BackoffLimitExceeded` and no `jobNames`.
* **Done:** the core template now creates an email group, `ag-biotrackr-job-alerts-dev`, and a rule, `alert-failed-jobs-dev`. The rule checks the logs every 5 minutes and sends one email for each failed run. The workflow passes the owner's address from the existing secret.
* **Checks:**
  * `az bicep build` and `az bicep build-params` for `infra/core/` both succeed.
  * The compiled `jobNames` has five expressions: `auth-withings`, `vitals` and the three `rpt-svc` jobs. None is a Fitbit job. The query is built from `jobNames`.
  * The compiled query, with the names filled in, ran against the `dev` workspace on 2026-12-30. This only reads. It gave no rows for the last 30 days, which is right because no run has been logged as failed. With `Completed` in place of the two failure reasons, it gave 12 rows for the last day, one for each Withings login run. The columns, the names and the split by run all work.
* **Not checked:**
  * `zizmor` is not installed here, so the workflow file was not linted. The pull request does that.
  * The `what-if` runs after the merge. T5 proves that the email arrives.
* **Different from the plan:** the plan did not give a severity. It is 1 (Error).
* **For the next task:** nothing

## T2: A failed report run exits with 1, and Azure does not run it again

* **The plan was right that:** the worker returned 1 and nothing read it. The new failure test failed before the change: "Expected Environment.ExitCode to be 1 ... but found 0". The three templates had a retry limit of 1.
* **Done:** a failed report run exits with 1. Azure no longer runs a failed report again.
* **Checks:**
  * `bash scripts/verify.sh --contract Biotrackr.Reporting.Svc` passes: 83 unit tests and 6 contract tests. Coverage is 95.8%.
  * `az bicep build` and `az bicep build-params` succeed for all three templates, and each shows a retry limit of 0.
  * A small program outside the repository ran the real worker in a real host, with a fake report service. The process exited with 1 after an error and 0 after a success.
* **Not checked:** the container image, which the pull request builds and scans. T5 proves the single attempt in Azure.
* **Different from the plan:** nothing
* **For the next task:** the new tests wait for `ExecuteTask` and not for a fixed delay, so they cannot fail on a slow machine.

## T3: A failed vitals run exits with 1

* **The plan was right that:** the worker returned 1 and nothing read it. The new failure test failed before the change, for the same reason as in T2.
* **Done:** a failed vitals run exits with 1.
* **Checks:**
  * `bash scripts/verify.sh --contract Biotrackr.Vitals.Svc` passes: 66 unit tests and 6 contract tests. Coverage in a clean copy of the branch is 93.8%.
  * The same program as in T2 gave 1 after an error and 0 after a success.
* **Not checked:** the end-to-end tests, which need the Cosmos emulator, and the container image. The pull request runs both.
* **Different from the plan:** nothing
* **For the next task:** coverage measured in an old working folder can be far too low. A leftover `Biotrackr.Weight.Svc.UnitTests` file in the build output gave 34%. Measure in a clean copy.

## T4: A failed Withings login exits with 1

* **The plan was right that:** the worker returned 1 and nothing read it. The new failure test failed before the change, for the same reason as in T2.
* **Done:** a failed Withings login exits with 1. The Fitbit login is unchanged and still exits with 0. No retry was added.
* **Checks:**
  * `bash scripts/verify.sh --contract Biotrackr.Auth.Svc` passes: 40 unit tests and 7 contract tests. Coverage is 97.7%.
  * The same program as in T2 gave 1 after an error and 0 after a success. No real token endpoint was called.
* **Not checked:** the end-to-end tests and the container image. The pull request runs both.
* **Different from the plan:** nothing
* **For the next task:** T5 starts only after the first pull request is merged and deployed.

## Refine: tests and advice that repeated each other

The owner picked these on 2026-12-30.

* **Removed:**
  * `ExecuteAsync_ShouldNotThrow_WhenSummaryServiceFails` in `ReportingWorkerShould.cs`. It still passed with the worker's `catch` taken out, so it proved nothing. The new exit code test failed.
  * `Dispose` in the three worker test classes. The constructor already sets the exit code to 0 before each test, and no other test reads it.
  * The line about exit codes in the `AGENTS.md` for Reporting.Svc and Vitals.Svc, and the part about the Withings worker in Auth.Svc. A comment beside the code says the same. AC7 is still met.
* **Different from the plan:** T2 to T4 asked for the reset in `Dispose` and for the `AGENTS.md` lines to be corrected. No acceptance check needs either.
* **Kept:** the `summarize` line in the alert query. It may not be needed, but only a real failed run can show that, so look at it in T5.
* **Checks:**
  * `bash scripts/verify.sh --contract` passes for the three services. There are now 82 unit tests for Reporting.Svc, 66 for Vitals.Svc and 40 for Auth.Svc.
  * Coverage in a clean copy did not change: 95.8%, 93.8% and 97.7%.
  * With `Environment.ExitCode = 1` taken out of each worker in a temporary copy, exactly one test failed in each service: its exit code test.

## T5: The email and the failed status are proven in `dev`

All times are UTC, on 2026-12-30.

* **The plan was right that:** the weekly report job was switched off, and an unknown `summarycadence` stops the run before it reads any data. Before this task, no job had logged a failure in 30 days and the alert had never fired.
* **Done:** one weekly report run failed on purpose, and the owner got one email about it. A Withings login then succeeded, and no email came.

  | Time | What happened |
  |---|---|
  | 01:12:32 | The run `biotrackr-rpt-svc-weekly-dev-ns4yfjl` started |
  | 01:13:07 | The worker logged `Unknown cadence: not-a-cadence` and shut down |
  | 01:13:18 | Azure logged `BackoffLimitExceeded` |
  | 01:13:22 | The run was first seen as Failed |
  | 01:14:08 | The alert fired |
  | 01:14 | One email arrived, naming `biotrackr-rpt-svc-weekly-dev` |
  | 02:00:00 | The scheduled Withings login started, on the new code |
  | 02:00:41 | The login finished as Succeeded |
  | 02:17 | The alert was on and had not fired again. The owner had no email. |

* **Checks:**
  * **One attempt:** the logs show one replica for the run, which exited with 1.
  * **No report:** the logs stop at the unknown cadence, before any health data is read.
  * **Nothing left behind:** the job still has `summarycadence` set to `weekly`, it is switched off again, and the saved template is deleted.
* **Not checked:** a failure of the other four jobs. They use the same alert and the same exit code change.
* **Different from the plan:**
  * Azure refused to start the job while it was switched off. With the owner's approval, it was switched on for about a minute and then off again.
  * The core deployment that created the alert is marked as failed, because of two older settings in the budget and Foundry modules. The alert itself deployed. #601 covers the two settings.
* **The `summarize` line in the alert query:** Azure logged one failure entry for the run, so this does not show whether the line is needed. It stays.
* **For the next task:** nothing
