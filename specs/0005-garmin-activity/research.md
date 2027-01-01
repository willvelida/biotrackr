# Research: activity data from Garmin

## In short

Garmin's published fields match what it really sends, so the Activity models can be built now. Most of what Fitbit saved fits Garmin's shape, and more of it than we thought: Garmin does report sedentary and active time. Every other service can keep working unchanged if the API goes on returning the old fields, and nothing has to be deleted to convert history.

This is part 2 of the move that [spec 0004](../0004-garmin-sign-in/research.md) split into four. Code facts were checked against `main` at `290a593` on 2027-01-01.

## What the owner decided

On 2027-01-01:

* Saved days use Garmin's fields. Fitbit's values are put into them where there is a match.
* Every saved day says which provider it came from.
* One saved day is converted first and compared with the original, before the rest.
* Only the Activity job and the Activity API change. The API keeps the old fields working for the services that read them.
* The first full day with the Garmin was 2026-11-23.
* Fitbit's active minutes are converted to the closest Garmin field, although the two measure differently.
* Chat and reports may send Garmin data to the AI models.
* Workouts also keep Garmin's fields that Fitbit never gave Biotrackr, where the watch fills them in. Daily stress, Body Battery, blood oxygen and breathing go to Vitals later, and hydration to Food.
* A workout's name and description are saved as Garmin sends them, although they can include a place or a name.

## Findings

### Garmin's specification can be read, and the real answers match it

* **Status:** Confirmed
* **Proof:** the [reference page](https://developer.garmin.com/gc-developer-program/personal/swagger-docs/) builds itself from an OpenAPI 3.0.1 document inside its script file, with 28 paths and 112 schemas. With the owner's permission, both endpoints below were called for real days, and only the names and types of the fields were printed. Every field that came back is in the specification.
* **Why it matters:** the models do not have to be guessed. Part 1 said that a response had to be captured first. This replaces that for Activity.

### Two requests give everything Activity needs

* **Status:** Confirmed
* **Proof:** from the specification and the same check.

| Data | Request | Answer |
|---|---|---|
| One day | `GET /usersummary-service/usersummary/daily?calendarDate=` | `UserDailySummaryDto`, one flat object |
| Workouts in a range | `GET /activitylist-service/activities/search/activities?startDate=&endDate=&start=&limit=` | A list of `SummarizedActivityDTO`. Dates are inclusive and use the workout's local start time |

* **Why it matters:** there is a newer daily endpoint, `v2/dailysummaries`, that takes a range. It has no sedentary or active time, and its distance covers steps only, so it would lose what the dashboard shows. The cost of the older one is a request for each day.

### Garmin sends more about a workout, but not everything it lists

* **Status:** Confirmed for the owner's workouts from 2026-11-23 to 2026-12-31
* **Proof:** the same kind of check, which printed only names and types:
  * **Filled in for some or all workouts:** the training effect texts, VO2 max, speed, elevation loss, laps, the change in Body Battery, sets and repetitions, running cadence and form, and power with its first five zones
  * **Never filled in:** the training effect scores, training load, stress and breathing during a workout, fastest splits, `avgGradeAdjustedSpeed`, `avgGroundContactBalance`, and power zones 6 and 7. `/activity-service/activity/{activityId}` did not have them either, for 12 workouts with up to three of each kind
* **Why it matters:** only the first group is worth saving. If Garmin starts to send the others, they can be added, and the workouts read again.

### A day without data looks like a success

* **Status:** Confirmed
* **Proof:** a day before the owner had the watch returned status 200, with the date, the source, two flags, and null in every other field that was checked. A day without workouts returned an empty list.
* **Why it matters:** the job has to notice this. Otherwise it saves an empty day, or replaces a good one.

### Some fields share a name but not a meaning or a size

* **Status:** Confirmed
* **Proof:**

| Name | Fitbit, as saved | Garmin |
|---|---|---|
| `activityId` | The kind of workout, a 32-bit number | One workout, too big for 32 bits |
| `duration` | Milliseconds, whole | Seconds, decimal |
| `distance` | Kilometres | Metres |
| `calories` | Whole | Decimal |

  The UI and MCP Server both have `activityId` as a 32-bit number (`ActivityLog.cs:8` and `:12`).
* **Why it matters:** Garmin's workouts cannot go in the old `activity.activities` list. One of them would make the whole page fail to load. They need a place of their own.

### Other services read the old fields, and cannot cope without them

* **Status:** Confirmed by reading the code
* **Proof:**
  * The MCP Server and UI copy `activity.summary`, `activity.goals` and `activity.activities` into numbers that cannot be null. A null makes the whole answer fail (`BaseTool.cs`, `BiotrackrApiService.cs:126`).
  * If `activity` itself is null, the Activity page fails on `item.Activity.Summary` (`Activity.razor:192`).
  * `MetricExtractor.cs:57` to `:67` reads whole numbers only.
  * The report prompts name the old fields (`CopilotService.cs:121` to `:125`, and `skills/health-data-analysis/SKILL.md`).
* **Why it matters:** the API has to fill in the old fields for Garmin days, as whole numbers, before the job saves the first one. A goal of 0 is safe, because the pages hide it (`SummaryCard.razor:37`, `Home.razor:403`).

### Converting history would scramble "latest"

* **Status:** Confirmed
* **Proof:** the list route sorts by when a document was last written, not by its date (`ORDER BY c._ts DESC`, `CosmosRepository.cs:108` in Activity.Api). The chat tool `get_activity_records` uses that route (`ActivityTools.cs:53`). No test checks the order.
* **Why it matters:** writing to every saved day resets that time. Chat would then see days from years ago as the newest. The route has to sort by date first.

### A setting called `LookbackDays` would be overridden

* **Status:** Confirmed
* **Proof:** the Vitals deployment writes `Biotrackr:LookbackDays` with the value `1` to the App Configuration store that all services share (`infra/apps/vitals-service/main.bicep:99`). Activity.Svc loads every setting from that store, after its environment variables (`Program.cs:27` to `:39`).
* **Why it matters:** the Activity job needs its own name for this, or it would read one day and nobody would know why.

### The job reads one day, once, and hides failures

* **Status:** Confirmed
* **Proof:** it reads yesterday only (`ActivityWorker.cs:33`). Each save makes a new ID, so reading a day twice saves it twice (`ActivityService.cs:25`, `CosmosRepository.cs:43`). When it fails it returns 1 from a method whose result nobody reads, so Azure shows success (`ActivityWorker.cs:46`). It is not on the alert list (`infra/core/main.bicep:116`).
* **Why it matters:** a watch can sync days late, and an expired key has to be noticed.

### Saved Fitbit days should not overlap with Garmin days

* **Status:** Likely. Nobody has looked at the saved dates.
* **Proof:** Fitbit's API was turned off on 2026-11-02, a failed fetch saves nothing (`FitbitService.cs:34`), and the first Garmin day is 2026-11-23.
* **Why it matters:** no rule is needed for which device wins. The days between are missing, and no source has them. The conversion should report any overlap or repeated date that it finds.

### Saved dates may be repeated

* **Status:** Unknown
* **Proof:** the job was changed in April 2026 to load days from 2017 onwards, in more than one attempt (`58426ae`, `fb7df33`), and it saves a repeated day twice.
* **Why it matters:** the conversion has to treat each document on its own, and count repeats instead of assuming there are none.

### The test database may not support partial updates

* **Status:** Likely
* **Proof:** the pull request tests use the Linux emulator (`pr-tests.yml:188`), and [others report](https://github.com/Azure/azure-cosmos-db-emulator-docker/issues/134) that it lacks them. Nothing in this repository uses them.
* **Why it matters:** the conversion should replace the whole document, and check that nobody changed it in between.

## How the fields match

Names in the middle column are Garmin's. "Empty" means null, never 0.

### The day

| Fitbit, as saved | Garmin | Converting a Fitbit day |
|---|---|---|
| `steps` | `totalSteps` | Copy |
| `goals.steps` | `dailyStepGoal` | Copy. 0 becomes empty |
| `distances[]`, entry `total` | `totalDistanceMeters` | Times 1,000, rounded |
| `caloriesOut` | `totalKilocalories` | Copy |
| `caloriesBMR` | `bmrKilocalories` | Copy. 0 becomes empty |
| None | `activeKilocalories` | `caloriesOut` minus `caloriesBMR`. Empty if either is 0, or the result is below 0 |
| `floors` | `floorsAscended` | Copy |
| `elevation` | `floorsAscendedInMeters` | Copy |
| `goals.floors` | `userFloorsAscendedGoal` | Copy. 0 becomes empty |
| `restingHeartRate` | `restingHeartRate` | Copy. 0 becomes empty |
| `sedentaryMinutes` | `sedentarySeconds` | Times 60. **Approximate** |
| `lightlyActiveMinutes` | `activeSeconds` | Times 60. **Approximate** |
| `fairlyActiveMinutes` + `veryActiveMinutes` | `highlyActiveSeconds` | Times 60. **Approximate** |
| `fairlyActiveMinutes` | `moderateIntensityMinutes` | Copy. **Approximate** |
| `veryActiveMinutes` | `vigorousIntensityMinutes` | Copy. **Approximate** |
| None | `wellnessDistanceMeters`, `floorsDescended`, `sleepingSeconds`, `minHeartRate`, `maxHeartRate`, `intensityMinutesGoal` | Empty |

`activityCalories` is not copied into `activeKilocalories`, because Fitbit includes resting calories in it. `goals.activeMinutes` is a daily goal and Garmin's is weekly, so they are not the same.

**No place in Garmin's shape:** `heartRateZones`, `activityCalories`, `marginalCalories`, `activeScore`, the other entries in `distances[]`, the other goals, and how Fitbit estimated calories.

### Workouts

| Fitbit, as saved | Garmin | Converting a Fitbit workout |
|---|---|---|
| `logId` | `activityId` | Copy |
| `name` | `activityName` | Copy |
| `description` | `description` | Copy |
| `startDate` and `startTime` | `startTimeLocal` | Joined as `yyyy-MM-dd HH:mm:ss` |
| `duration` | `duration` | Divide by 1,000 |
| `distance` | `distance` | Times 1,000. Stays empty if it was |
| `calories`, `steps` | `calories`, `steps` | Copy |
| `activityId`, `activityParentId`, `activityParentName` | `activityType` | Empty. The two lists of workout kinds do not match |

Garmin's other workout fields are empty.

## What the work would touch

| Service or file | Why |
|---|---|
| `src/Biotrackr.Activity.Api/` | New fields, old fields for Garmin days, sort order |
| `src/Biotrackr.Activity.Svc/` | Fetch from Garmin, one document a day, exit code, convert history, remove Fitbit |
| `infra/apps/activity-service/` | The first day, and how many days to read again |
| `infra/core/main.bicep`, `infra/modules/monitoring/job-alerts.bicep` | An email when the job fails |
| `README.md`, `docs/architecture.md`, `docs/product.md` | Say that activity comes from Garmin |
| `.github/skills/wearable-apis/` | Correct the Garmin notes |
| Saved activity documents | New fields added once |

No route changes, so API Management stays as it is. Nobody else writes activity documents.

## Where the documents are wrong

* [0004 research](../0004-garmin-sign-in/research.md), `garmin.md` and `fitbit-to-garmin.md` say that Garmin has no confirmed sedentary or light activity time. It does, in `usersummary/daily`.
* `garmin.md` says to confirm whether `movement` is an object. It is.
* `SKILL.md` in `wearable-apis` says to build models from a captured response, not from the published example. For these two endpoints, the schemas in the specification are right.
* `README.md`, `docs/architecture.md` and `docs/product.md` name Fitbit as the source of activity.

## Options

**How saved days are converted**

1. **Add Garmin's fields beside the original, and keep the original. Recommended.** The two can be compared in one document, the change can be undone, and heart rate zones stay available. Each document is larger, and the original goes in a later step.
2. **Replace the original.** One shape only, but it needs a separate backup, and heart rate zones disappear from the dashboard.
3. **Convert when reading, and change nothing in the database.** This is what #540 did for Google before it was closed. The owner wants the saved days themselves to change.

**Where the conversion runs**

1. **A mode of the Activity job, started by hand. Recommended.** The job already has permission to write, its tests already use the database, and spec 0004 proved that one run can be started with a different setting. The code is removed later.
2. **A script run by the owner.** Nothing is deployed, but the owner's account needs access to the data, and it would be the first script here that writes health data.

## Still unknown

* **How many requests Garmin allows.** No number is published. About 40 days have to be fetched once, then seven a day.
* **How many saved days there are, and whether dates repeat.** The conversion reports both.
* **Whether a watch that is not worn still gives calories for the day.** The rule for an empty day uses steps, calories and workouts together.
