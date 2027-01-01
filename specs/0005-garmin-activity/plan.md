# Plan: activity data from Garmin

Spec: [spec.md](spec.md)

## Approach

The API changes first. It returns the new fields, and fills in the old ones for Garmin days, so nothing that reads it has to change. Then the job fetches from Garmin and can convert saved Fitbit days. Converting history and filling in the missed days are single runs, started by hand.

Choices made:

* **Two pull requests.** The first is T1, the API. The second is T2 to T5, the job. The API has to be live before the first Garmin day is saved, and the two deploy separately.
* **The original `activity` block stays in saved Fitbit days.** The new fields go beside it, so one document shows both, and nothing has to be restored to go back.
* **A Garmin day has a fixed ID, `garmin-<date>`.** Saving it again replaces it, with no lookup first.
* **Whole documents are replaced, not patched.** The test database may not support partial updates.
* **The conversion is a mode of the job.** One run is started with an extra setting, as in T5 of [spec 0004](../0004-garmin-sign-in/plan.md). It is removed with the old fields, in a later spec.

Checked on 2027-01-01: the build, unit tests and contract tests of both services pass on `main` at `290a593`.

## Tasks

### T1: The API returns Garmin's fields, and the old ones for every day

* Files: `src/Biotrackr.Activity.Api/`
* Covers: AC4, AC5, AC6
* Do:
  * **Models.** Add `DailySummary`, `Workout` and `WorkoutType` in `Models/GarminEntities/`, with exactly the fields in the spec. Every field can be null. Use `long?` for `activityId`, `steps`, `typeId` and `parentTypeId` in a workout, `int?` for the whole numbers in `dailySummary`, and `double?` for calories, floors, distances in a workout, durations, heart rates in a workout and `hrTimeInZone_1` to `_5`. `moderateIntensityMinutes` and `vigorousIntensityMinutes` are `int?` in both. So are `lapCount`, `differenceBodyBattery`, `totalSets`, `activeSets` and `totalReps`. The three training texts are text, and the other new workout fields are `double?`.
  * Name the properties so that the camel case setting gives Garmin's name: `StartTimeGMT`, `AverageHR`, `MaxHR`, `HrTimeInZone_1`, `VO2MaxValue`. Both serialisers are in use here, Newtonsoft for the database and `System.Text.Json` for the answer, so tests have to check the names in the real JSON.
  * Add `Provider`, `DailySummary` and `Workouts` to `ActivityDocument`. All three are null for a day that has not been converted.
  * **Old fields for Garmin days.** Add a class that fills in `Activity` when it is null and `DailySummary` is not. Call it in all three handlers in `ActivityHandlers.cs`. Never change `Activity` when it is already there. Treat a missing value as 0, and round decimals to the nearest whole number where the old field is whole:

    | Old field | From |
    |---|---|
    | `summary.steps`, `floors`, `caloriesOut`, `caloriesBMR`, `restingHeartRate` | `totalSteps`, `floorsAscended`, `totalKilocalories`, `bmrKilocalories`, `restingHeartRate` |
    | `summary.activityCalories` | `activeKilocalories`. Lower than Fitbit's figure would be, because it leaves out resting calories |
    | `summary.elevation` | `floorsAscendedInMeters` |
    | `summary.distances` | One entry, `total`, with `totalDistanceMeters` divided by 1,000 |
    | `summary.sedentaryMinutes`, `lightlyActiveMinutes` | `sedentarySeconds`, `activeSeconds`, divided by 60 |
    | `summary.fairlyActiveMinutes`, `veryActiveMinutes` | `moderateIntensityMinutes`, `vigorousIntensityMinutes` |
    | `summary.heartRateZones` | An empty list, not null |
    | `goals.steps`, `goals.floors` | `dailyStepGoal`, `userFloorsAscendedGoal` |
    | The other numbers in `summary` and `goals` | 0. The pages hide a goal of 0 |
    | Workout `logId`, `name`, `description` | `activityId`, `activityName`, `description`. Empty text, not null |
    | Workout `activityId`, `activityParentId`, `activityParentName` | `activityType.typeId`, `.parentTypeId`, `.typeKey`. Garmin's own `activityId` is too big for this field |
    | Workout `duration`, `distance` | Times 1,000, divided by 1,000. An empty distance stays null |
    | Workout `calories`, `steps` | Rounded, copied |
    | Workout `startDate`, `startTime`, `hasStartTime` | `startTimeLocal` split into `yyyy-MM-dd` and `HH:mm`, and true |
    | Workout `lastModified` | `startTimeGMT`, or the default date if there is none |

  * **Order.** In `GetAllActivitySummaries` (`CosmosRepository.cs:108`), sort by `c.date DESC`. Leave the range route as it is.
  * **Tests.** Unit tests for the filling in, including a day with every value null, a workout with no distance, and a workout ID above 32 bits. End-to-end tests save a Garmin day, a converted Fitbit day and an unconverted one, and read them through all three routes. Check the names as text in the JSON, and that each old number is present and can be read as its old type (AC5). Save an old date last, and check that it does not come first (AC6).
* Check:
  * `bash scripts/verify.sh --contract Biotrackr.Activity.Api` passes, and unit test coverage is at least 70%.
  * The end-to-end tests pass in `PR tests`.
  * In a throwaway program outside the repository, take the JSON of a made-up Garmin day from the new API. Read it with the activity models of `Biotrackr.UI` and `Biotrackr.Mcp.Server`. Then pass what the MCP models write to `MetricExtractor`. No error, and the steps are right. Record the result in `changes.md` (AC5).
* Needs: nothing

### T2: The job saves activity days from Garmin

* Files: `src/Biotrackr.Activity.Svc/`
* Covers: AC1, AC2, AC3, AC10, AC12, AC13
* Do:
  * **Models.** The same as in T1, copied. Services share no code. `ActivityDocument` gets `Provider`, `DailySummary` and `Workouts`. Do not write `activity` for a Garmin day: mark it so that null is left out.
  * **`GarminService`,** in place of `FitbitService`. The base address is `https://personal.connectapi.garmin.com`.
    * Read the token from the secret `GarminAccessToken`, and remove spaces around it. On a 401, read the secret again and retry that request once, because the login may have replaced the token.
    * Workouts: `GET /activitylist-service/activities/search/activities?startDate=<first>&endDate=<last>&start=<offset>&limit=99`. Ask again with a larger `start` until fewer than 99 come back. Group them by the date at the start of `startTimeLocal`.
    * One day: `GET /usersummary-service/usersummary/daily?calendarDate=<date>`. Fail the day if `calendarDate` in the answer is not the date that was asked for.
    * Read both with `JsonSerializerOptions.Web`. Only the fields in the models are kept, which leaves out the fields for the owner's name, account numbers and places (AC1). Save `activityName` and `description` as they are. They can include a place, and the owner accepted that.
    * Do not follow redirects, and use `AddStandardResilienceHandler()`, as `ServiceCollectionExtensions.cs` in Auth.Svc does for Garmin. That also retries when Garmin answers 429. Send one request at a time.
    * An error may contain the path and the status, but never the token or the answer.
  * **Settings.** Bind a new section, `Garmin`, with `FirstDay` and `LookbackDays`. **Do not add `LookbackDays` to `Settings`.** That section is shared, and Vitals sets it to 1. If `FirstDay` is missing or not a date, or `LookbackDays` is below 1, the run fails.
  * **Worker.** Work out yesterday from `GetLocalNow()`, as now. Read the workouts for the whole range first. If that fails, save nothing and fail the run, because a day saved without its workouts would look complete. Then read and save each day from the oldest, starting no earlier than `FirstDay`.
    * If steps and total calories are both null and there are no workouts, log that the day has no data and save nothing (AC3).
    * If a day fails, log its date and carry on. At the end, set `Environment.ExitCode = 1` if any failed (AC10). Follow `VitalsWorker.cs:94`, and return `Task`, not `Task<int>`.
    * Log how many days were saved, had no data and failed. Log no health value (AC12).
  * **Save** with `UpsertItemAsync`, the ID `garmin-<date>` and `Provider` set to `Garmin`.
  * **Remove** `FitbitService`, `IFitbitService` and their tests. Keep `Models/FitbitEntities/`, which T3 needs.
  * **`AGENTS.md`.** Add one for this service with the traps: the shared `LookbackDays`, a day without data that looks like a success, `GarminAccessToken` being read and never exchanged here, and the API that has to fill in old fields before this job saves a new shape.
  * **Tests.** `Environment.ExitCode` belongs to the whole test process, so add `AssemblyInfo.cs` as `Biotrackr.Auth.Svc.UnitTests` has. Use a made-up full response that fills in `ownerFullName`, `ownerId`, `locationName` and the coordinates, and check that none of those fields is saved. Put a made-up place in `activityName` and `description`, and check that both are saved unchanged. End-to-end, run the job twice for the same day with a changed number of steps, and check that one document is left, with the second value (AC2). Also cover paging past 99 workouts, a workout near midnight, a 401 that works on the second try, a day with no data that is already saved, a failed day between two good ones, a failed workout request, and `FirstDay` cutting the range short. Record every log entry at `Trace`, and check that neither the token nor a value from the response is in it, including the workout's name and description. Use numbers that could not appear by chance.
* Check:
  * `bash scripts/verify.sh --contract Biotrackr.Activity.Svc` passes, and unit test coverage is at least 70%.
  * The end-to-end tests pass in `PR tests`.
  * `git grep -i "api.fitbit.com" -- src/Biotrackr.Activity.Svc` prints nothing (AC13).
* Needs: T1

### T3: The job can convert saved Fitbit days

* Files: `src/Biotrackr.Activity.Svc/`
* Covers: AC7, and the code for AC8 and AC9
* Do:
  * Add a section `Conversion` with one setting, `Date`: a date, or `all`. When it is set, the run converts and does not contact Garmin. Any other value fails the run.
  * List `id`, `date` and `provider` of every document where `documentType` is `Activity`, before writing anything. Skip those with a provider.
  * For each of the others, in the range asked for:
    * Read it with `ReadItemStreamAsync` and parse it as a `JsonNode`. Do not read it into `ActivityDocument`, which would drop fields it does not know and rewrite dates.
    * Work out the new fields from `activity`, as the two tables under "How the fields match" in [research.md](research.md#how-the-fields-match) say. If `activity` or its `summary` is missing, `dailySummary` is null and the day still gets a provider.
    * Add `provider`, `dailySummary` and `workouts`, and change nothing else. Write it back with `ReplaceItemStreamAsync` and `IfMatchEtag`. The stream methods do not throw, so check the status of both calls.
    * If one fails, log its date and carry on.
  * At the end, log the number converted, skipped and failed. Also log how many dates are saved more than once, and how many Fitbit days are on or after `FirstDay`. Set the exit code to 1 if any failed.
  * The run can be started again after a failure or a timeout. Days that are done are skipped.
  * **Tests.** One unit test for each row of both tables, including each "0 becomes empty". End-to-end: a saved day with a field that no model knows, compared as JSON before and after with the three new fields taken out, and without `_etag` and `_ts`, which the database changes on every write. One date leaves the others alone. A second run writes nothing, which the unchanged `_etag` shows. A document that changes in between is reported as failed and is not overwritten.
* Check: the same as T2
* Needs: T2

### T4: The job knows its first day, and a failure sends an email

* Files: `infra/apps/activity-service/main.bicep`, `infra/core/main.bicep`, `infra/modules/monitoring/job-alerts.bicep`
* Covers: AC3, AC10
* Do:
  * In the activity service, add the variables `Garmin__FirstDay` with `2026-11-23` and `Garmin__LookbackDays` with `7`. Keep the schedule, `0 1 * * *`. It is an hour after the Garmin login, and about midday for the owner.
  * In `infra/core/main.bicep:116`, add `'${baseName}-activity-svc-${environment}'` to `jobNames`. It matches the name in `main.dev.bicepparam`.
  * In `job-alerts.bicep:63`, add activity to the description.
* Check: `az bicep build` and `az bicep build-params` succeed for both templates. The compiled core template lists seven job names. Do not commit the JSON that they write.
* Needs: T2, T3

### T5: The documents say where activity comes from

* Files: `README.md`, `docs/architecture.md`, `docs/product.md`, `.github/skills/wearable-apis/`
* Covers: the documents named under "Services affected" in the spec
* Do:
  * `README.md:7` and `:43`, and the coverage and test badges for both Activity rows.
  * `docs/architecture.md:32` and `:81`.
  * `docs/product.md:22` and `:31`. Sleep and food still come from Fitbit there, until parts 3 and 4.
  * `wearable-apis/references/garmin.md`: describe `usersummary/daily` with its fields and types, and how a day without data looks. Say when to use it rather than `v2/dailysummaries`. `movement` is an object. Say where the specification can be read: the script file of the reference page, in a `JSON.parse` call.
  * `wearable-apis/references/fitbit-to-garmin.md`: correct the rows for sedentary and light activity, and mark the questions at the end that are now answered for Activity. `Activity.Svc` no longer calls Fitbit.
  * `wearable-apis/SKILL.md`: activity comes from Garmin. Only sleep and food still read yesterday once.
  * `wearable-apis/evals/evals.json`, task 1: it asks about the Fitbit worker in Auth.Svc, which is gone.
* Check: `pwsh scripts/run-skill-evals.ps1 -Skill wearable-apis -Mode check` and `pwsh scripts/check-ai-bom-safety.ps1` pass.
* Needs: T2

### T6: Converted and new days are proven in `dev`

* Files: `specs/0005-garmin-activity/changes.md`
* Covers: AC8, AC9, AC10, AC11
* Do: this needs Azure, so **the owner runs it**, or asks an agent to. Record counts, times and results, and never a health value.
  1. After T1 is deployed, open the Activity page for a saved Fitbit day. It looks as it did before.
  2. After the job is deployed, run the conversion for one day with a workout: the command below, with `$name = 'Conversion__Date'` and that date as `$value`.
  3. **The owner compares the two** in Data Explorer, where the document shows `activity` beside `dailySummary` and `workouts`. Stop here until the owner says that it is right (AC8).
  4. Run it again with `$value = 'all'`. Check the counts in the log. If any failed, run it once more. Then `SELECT VALUE COUNT(1) FROM c WHERE c.documentType = 'Activity' AND NOT IS_DEFINED(c.provider)` gives 0 (AC9).
  5. Fill in the missed days: `$name = 'Garmin__LookbackDays'` and `$value = '1000'`. `FirstDay` stops it at 2026-11-23, so a large number reads every day since then, whenever this is run. Check the counts in the log (AC11).
  6. The owner looks at the dashboard for a Garmin day, and a week of them, and asks chat for the latest activity.
  7. For AC10, the alert was proven to send an email in spec 0004. Here, check that the name of this job is in the deployed rule.

  ```powershell
  $rg = '<resource group>'; $job = 'biotrackr-activity-svc-dev'
  $file = Join-Path $env:TEMP 'activity-job.yaml'
  try {
    $t = az containerapp job show -n $job -g $rg --query properties.template -o json | ConvertFrom-Json -Depth 50
    $vars = @($t.containers[0].env | Where-Object name -ne $name) + [pscustomobject]@{ name = $name; value = $value }
    $t.containers[0].env = $vars
    # JSON is valid YAML, so the command accepts it.
    $t | ConvertTo-Json -Depth 50 | Set-Content $file
    az containerapp job start -n $job -g $rg --yaml $file --query name -o tsv
  } finally { Remove-Item $file -ErrorAction SilentlyContinue }
  ```

  The file holds a connection string, so it is kept outside the repository and deleted. This starts one run, and does not change the job.
* Check: `changes.md` has the result of each step, and the owner's answer to step 3.
* Needs: T1 to T5, merged and deployed

## Order and deployment

| Order | What | Then |
|---|---|---|
| 1 | Merge the pull request for T1, and approve `Deploy Activity Api` | T6, step 1 |
| 2 | Merge the pull request for T2 to T5 | |
| 3 | Approve `Deploy Core Biotrackr Infrastructure` | The alert watches the job from its first run |
| 4 | Approve `Deploy Activity Service` | T6, from step 2 |

**Do not approve step 4 before step 1 is live.** A Garmin day would be returned without `activity`, and the Activity page would fail.

The scheduled run at 01:00 UTC may come before the conversion. That is safe, because it only saves Garmin days.

T6 follows in a small pull request of its own. Every description includes `Spec: 0005`.

## Hard limits

* **Stored document schema:** T2 and T3
* **Key Vault references:** T2 reads `GarminAccessToken` instead of `AccessToken`. No secret is added, and permissions do not change.
* **`infra/`:** T4

## If it goes wrong

* **The converted day is wrong.** Nothing is lost, because `activity` is still there, and nothing reads the new fields yet. Fix T3, and remove `provider`, `dailySummary` and `workouts` from that document in Data Explorer before trying again.
* **Many converted days are wrong.** The same is true. The fix has to overwrite days that already have the provider `Fitbit`, which needs a change to this plan.
* **The job fails.** Saved days are not affected, and Garmin keeps the data. Fix it, and the next run reads the last seven days. For a longer gap, repeat step 5.
* **The API has to go back.** Before any Garmin day is saved, revert it. After that, go forward with a fix if possible. Otherwise, stop the job first, and delete the documents whose `provider` is `Garmin`. They can be fetched again.

## Critique

A fresh subagent, 2027-01-01. Each finding was checked and was right.

| Finding | How bad | What was done |
|---|---|---|
| No test runs the job twice for one Garmin day, which AC2 asks for | High | Fixed. T2 now names the test |
| The before and after comparison would always fail, because the database changes `_etag` and `_ts` | Medium | Fixed. T3 leaves them out |
| The change of Key Vault secret is a hard limit, and was not listed | Medium | Fixed here and in the spec |
| Reading 60 days back would miss 2026-11-23 if it is run after 2027-01-22 | Medium | Fixed. T6 uses a number that always reaches the first day |

## Changes to this plan

* 2027-01-01, asked for by the owner before T1 started: 26 more workout fields in T1 and T2. The list is in the spec. They are only saved and returned. The old fields, the conversion and the order of work do not change.
