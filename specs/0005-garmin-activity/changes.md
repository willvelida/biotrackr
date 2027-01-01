# Changes: activity data from Garmin

Plan: [plan.md](plan.md)

Issue: [#616](https://github.com/willvelida/biotrackr/issues/616)

## T1: The API returns Garmin's fields, and the old ones for every day

* **The plan was right that:** the API dropped any field it did not know, returned `activity: null` for a Garmin day, and sorted the list by when a day was saved. 13 new tests failed before the change. The tests that a Fitbit day stays the same passed before and after, as they should.
* **Done:**
  * All three routes return `provider`, `dailySummary` and `workouts`, with Garmin's names. They are null for a day that has not been converted, and so is any value the device did not give.
  * A Garmin day gets the old `activity` fields filled in, as the plan's table says. A day that already has them is not changed.
  * The list route returns the newest date first.
* **Checks:**
  * `bash scripts/verify.sh --contract Biotrackr.Activity.Api` passes, with 90 unit tests and 18 contract tests. Line coverage of the unit tests is 75.8%.
  * The services that read the old fields were tried in a throwaway program, with their own code and a made-up day (AC5):

    | Reader | Garmin day, new API | Garmin day, without the old fields |
    |---|---|---|
    | Dashboard, one day and a range | Read, with the right steps | `NullReferenceException` |
    | Chat tool | Read, with the right steps and both workouts | No steps and no workouts |
    | Report email | The right steps, active minutes and heart rate | `InvalidOperationException` |

    A Fitbit day gave the same results both ways.
  * The code was broken in six ways to see the tests fail, then put back: sorting by save time, one route not filling in the old fields, one wrong field name, rounding half to even, Garmin's workout ID in the old `activityId`, and replacing a Fitbit day's own values. Each one failed at least one test.
  * `bash scripts/check-spec-scope.sh 0005` passes.
  * The end-to-end tests pass in `PR tests` on #619, 23 of 23, 11 of them new. This machine has no Cosmos DB emulator.
* **Not checked:** that traces, metrics and logs still reach Application Insights with the newer telemetry packages. The owner can see that after the deployment.
* **Different from the plan:**
  * A workout with no start time has `hasStartTime` set to false, not true, because there is no time to show.
  * The owner asked for vulnerable and outdated packages to be tidied up here. The OpenTelemetry packages move to the versions that the Chat API uses, which fixes `GHSA-g94r-2vxg-569j`. `Microsoft.AspNetCore.OpenApi` moves to 10.0.16, so the temporary pin of `Microsoft.OpenApi` is gone. `dotnet list package --vulnerable --include-transitive` finds nothing now.
* **For the next task:** `TestData/garmin-day.json` is a full made-up day in the saved shape. T2 can copy it, so that what the job writes is what this API was tested with. The T1 deployment has to be live before T2's.

## Review of #619: Different workout types can become the same legacy ID

* **The plan was right that:** T1 says Garmin's IDs do not always fit the old fields, but the type IDs were cast without a check. Before the fix, `4294967297` came back as `1`, and `2147483648` as `-2147483648`.
* **Done:** an ID that is too big for the old field becomes 0, which already means unknown. `workouts` keeps the full ID, and `activityParentName` still names the type. Workout steps had the same cast, and got the same check.
* **Checks:** `bash scripts/verify.sh --contract Biotrackr.Activity.Api` passes, with 93 unit tests and 18 contract tests. The new test covers both IDs, at the limit and beyond it. Line coverage of the unit tests is 75.9%.
* **Not checked:** whether Garmin has type IDs this big. Nothing suggests that it does.
* **Different from the plan:** nothing
* **For the next task:** nothing

## Review of #619: The end-to-end checks cover only part of the legacy response

* **The plan was right that:** T1 asks for every old number to be checked through all three routes. The end-to-end tests checked four numbers and one time, and an unconverted day on one route only.
* **Done:** on all three routes, the tests now compare the whole `activity` block of a Garmin day, including its zeros and an empty distance, and read it with the old types. An unconverted day is checked on all three routes too, and the three new fields have to be there with null in them. The unit and end-to-end tests share one file with the expected values.
* **Checks:** they compile here. `PR tests` runs them.
* **Not checked:** nothing else
* **Different from the plan:** nothing
* **For the next task:** nothing

## T2: The job saves activity days from Garmin

* **The plan was right that:** the job read yesterday only, from Fitbit, made a new ID for every save, and returned 1 from a method whose result nobody reads, so a failed run looked like a success. Nothing in the service mentioned Garmin.
* **Done:**
  * Each run reads the last days up to yesterday from Garmin, and none before the first day. T4 sets both numbers.
  * A day is saved once, as `garmin-<date>`, with `provider`, `dailySummary` and `workouts`. Reading it again replaces it. No other field that Garmin sends is saved.
  * A day without data is skipped. If one day fails, the others are still saved, and the run exits with 1. If the workouts cannot be read, nothing is saved.
  * The Fitbit code is gone. `Models/FitbitEntities/` stays for T3.
* **Checks:**
  * `bash scripts/verify.sh --contract Biotrackr.Activity.Svc` passes, with 37 unit tests and 10 contract tests. The unit tests run the real job, with a fake Garmin, Key Vault and database behind it.
  * `git grep -i "api.fitbit.com" -- src/Biotrackr.Activity.Svc` prints nothing (AC13).
  * The saved day is the same file that Activity.Api was tested with in T1. The made-up answers have 107 fields that must not be saved, such as a name, an account number and coordinates (AC1).
  * The code was broken in nine ways, then put back: a new ID for every save, an empty day saved, no exit code, the first day ignored, Garmin's answer in the error message, only the first page of workouts, no second try after a 401, the old `activity` field saved as null, and the day in the answer not checked. Each one failed at least one test.
  * `dotnet list package --vulnerable --include-transitive` finds nothing. `bash scripts/check-spec-scope.sh 0005` passes.
* **Not checked:** the 3 new end-to-end tests compile, but this machine has no Cosmos DB emulator. `PR tests` runs them. T6 runs the job against the real Garmin.
* **Different from the plan:**
  * `Program.cs` no longer counts towards coverage, as the [decision record](../../docs/decision-records/2025-10-28-program-entry-point-coverage-exclusion.md) says and the other five scheduled jobs already do. With it, the figure was 65.7%. Without it, it is 100%. This is what #534 was about.
  * `OpenTelemetry.Extensions.Hosting` moves to 1.15.3, which fixes `GHSA-g94r-2vxg-569j`. The owner asked for this on #619.
  * The old end-to-end tests faked Fitbit and never ran the worker. They are replaced by tests that run the whole job.
* **For the next task:** `JobRun.cs` in the unit tests runs the job with fakes, or with a real database in the end-to-end tests. `converted-fitbit-day.json` in the tests of Activity.Api is a finished example of what T3 has to produce.

## T2, again: The job outlasts a short Garmin outage, and a stalled answer

* **The plan was right that:** T2 asks for the same client setup as the login in Auth.Svc. That changed in #621, after a real run failed with two 504 answers and a limit of 30 seconds. This job still had the old setup.
* **Done:**
  * Each request now tries six times over about two minutes, with the same settings as the login. If Garmin is still down, its status is in the log.
  * An answer that stops arriving after its headers is given up after 30 seconds. Before, the job would have hung until Azure stopped it. That is the fault that #613 fixed in the login.
* **Checks:** `bash scripts/verify.sh --contract Biotrackr.Activity.Svc` passes, with 41 unit tests and 11 contract tests. The five new ones failed before the change, and the stalled answer did hang the job. Line coverage of the unit tests is 99.5%.
* **Not checked:** the real waits. The tests use the real number of tries without the waits between them, and a contract test adds up the real settings.
* **Different from the plan:** nothing
* **For the next task:** T4 has to set `replicaTimeout: 1800` in `infra/apps/activity-service/main.bicep`. Eight requests that all use up their limits take 28 minutes, and the default stops the job after 10. The weekly, monthly and yearly report jobs already use 1800.
