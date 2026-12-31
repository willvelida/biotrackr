# Research: moving from Fitbit to Garmin

## In short

The owner has replaced a Fitbit with a Garmin, and Fitbit's API is gone, so activity, sleep and food have no working source. The work is split into four parts, starting with sign-in. Sign-in can be built now. The other three need real Garmin responses first, and converting the saved Fitbit days is the one step that cannot be undone.

This research covers all four parts. Only sign-in is specified in this folder. Code facts were checked against `main` at `e207bbb` on 2027-01-01.

## What the owner decided

On 2027-01-01:

* Garmin replaces Fitbit. Nothing the owner wears uses Fitbit now.
* Each area is stored in Garmin's data model, and saved Fitbit days are converted to match.
* Every saved day says which provider it came from.
* The Fitbit login is retired and replaced with a Garmin one.
* The work is split up and done one service at a time, starting with Auth.

## The parts

Each part gets its own spec, plan and pull requests, and the next free number when it starts.

| Order | Part | Can start when |
|---|---|---|
| 1 | Sign-in: `Biotrackr.Auth.Svc` ([spec](spec.md)) | Now |
| 2 | Activity | Part 1 works, and a real Garmin activity response has been captured |
| 3 | Sleep | As above, for sleep |
| 4 | Food | As above, for food, if the owner logs food in Garmin Connect |

Parts 2 to 4 each cross several services, because an area's job, API, MCP tools, dashboard pages and reports all read the same fields. This order changes one service at a time without breaking the others:

1. The API returns Garmin's fields beside the old ones.
2. The MCP Server, UI and reports move to the new fields, one at a time.
3. The job reads from Garmin and saves in the new shape.
4. The saved Fitbit days are copied, then converted.
5. The old fields are removed.

## Findings

### Fitbit no longer works

* **Status:** Confirmed
* **Proof:** Google turned the API and its sign-in off on 2 November 2026, and requests return 410 ([notice](https://developers.google.com/health/about)). Four places still call it: `FitbitService.cs` in Activity.Svc (line 28), Sleep.Svc (line 28) and Food.Svc (line 34), and `RefreshTokenService.cs:17` in Auth.Svc.
* **Why it matters:** the two devices cannot be compared through the API, and days missed since then cannot be fetched from Fitbit.

### An earlier move to Google Health was started and closed

* **Status:** Confirmed
* **Proof:** #540, #541 and #542 taught the three APIs to read Google documents. The owner closed all three without merging on 2026-12-23, and says the reason was the change to a Garmin. Issue #235, which describes that plan, is still open. No commit was found that makes a job write a Google document.
* **Why it matters:** saved days should all be in Fitbit's shape, so there is only one shape to convert. The attempt also settled questions that come up again here:
  * A document without a version is Fitbit.
  * Readers are deployed before writers.
  * Efficiency is calculated as time asleep ÷ sleep period.
  * Food `amount` becomes a decimal, and IDs that only Fitbit had can be null.

### Garmin sign-in is simpler, but needs the owner

* **Status:** Confirmed, except where noted
* **Proof:** a personal key is exchanged for a token that lasts 24 hours. There is no refresh token. The owner picks a key life of 30, 90 or 180 days, or one year ([FAQ](https://developer.garmin.com/gc-developer-program/personal/personal-faq/)). The token comes back as plain text, not JSON ([`auth.py`](https://github.com/garmin/connect-personal-api-python/blob/main/src/garmin_personal_api/auth.py) in Garmin's own client).
* **Likely:** only one key can exist at a time, so the old one must be deleted before a new one is made. This comes from [a third-party review](https://appsforstrava.com/blog/garmin-connect-developer-program-personal-api-key).
* **Unknown:** whether a new token cancels an earlier one. The sleep and food jobs both start at 01:10 UTC (`main.bicep:63` in each), so they could collide.
* **Why it matters:** the login has to run often enough that a missed run leaves time to spare. Every six hours leaves about 12 hours after one missed run. Every 12 hours leaves none. Data also stops if the owner does not replace the key in time. Doing it in Auth.Svc means one job holds the key and the others share its token, so they cannot cancel each other's. Withings already works this way.

### Reusing Fitbit's secret name would send Garmin's token to Fitbit

* **Status:** Confirmed
* **Proof:** the Fitbit login saves to a secret called `AccessToken` (`RefreshTokenService.cs:49`). The activity, sleep and food jobs read that secret and send it to `api.fitbit.com` (`FitbitService.cs:26`, `:26` and `:32`). Their schedules are still in `infra/`. Withings uses its own name, `WithingsAccessToken`.
* **Why it matters:** the domain jobs change after sign-in does, so Garmin's token needs a name of its own.

### A missing provider setting starts the Fitbit login

* **Status:** Confirmed
* **Proof:** `Program.cs:22` in Auth.Svc falls back to `fitbit`, and anything that is not `withings` starts the Fitbit worker.
* **Why it matters:** once Fitbit is gone, a wrong setting has to fail in a way someone can see.

### Removing the Fitbit login from the repository does not remove it from Azure

* **Status:** Likely. No step that deletes a job was found in the deployment workflow.
* **Proof:** `deploy-auth-fitbit-service.yml` deploys one Bicep file, and a deployment leaves alone anything that file no longer mentions.
* **Why it matters:** the old job keeps running every six hours until the owner deletes it.

### Most fields have a match, but some mean something else

The table is written from Fitbit's side. Converting saved days goes the other way, so 5 km becomes 5,000 metres.

* **Status:** the Fitbit side is Confirmed, from archived Fitbit documentation and the models in each job. The Garmin side is Likely. It comes from [garmin.md](../../.github/skills/wearable-apis/references/garmin.md) and [fitbit-to-garmin.md](../../.github/skills/wearable-apis/references/fitbit-to-garmin.md), checked on 2026-12-26. The specification on Garmin's reference page could not be read for this research, and its examples are known to contain errors.

| Saved field | Garmin source | Translation |
|---|---|---|
| `steps`, `caloriesOut` | `movement.steps.value`, `calories.burnedTotal` | Copy |
| `floors` | `movement.floorsAscended.value` | Whole number today. Garmin may send decimals |
| `distances[]`, entry `total` | `movement.steps.distanceInMeters` | Divide by 1,000. Covers steps only |
| `caloriesBMR`, `restingHeartRate` | `calories.burnedResting`, `heartRate.restingValue` | Copy. The method differs |
| `fairlyActiveMinutes`, `veryActiveMinutes` | `intensityMinutes.moderate`, `.vigorous` | **Different rules for what counts** |
| `activityCalories` | `calories.burnedActive` | **Different.** Fitbit includes resting calories |
| Workout `duration` | `duration` | Seconds to milliseconds |
| Workout `logId` | `activityId` | Not Fitbit's `activityId`, which is the kind of workout |
| `minutesAsleep` | `sleepTimeSeconds` | Divide by 60 |
| `stages.deep`, `stages.light`, `stages.rem` | `deepSleepSeconds`, `lightSleepSeconds`, `remSleepSeconds` | Divide by 60 |
| `stages.wake`, `minutesAwake` | `awakeSleepSeconds` | Divide by 60 |
| `timeInBed` | Sleep start and end | Calculate |
| Food `calories`, `carbs`, `fat`, `protein` | `dailyNutritionContent` | Copy |
| `fiber`, `sodium` | Each logged food | Add up, once the unit and serving basis are known |
| `water` | Hydration endpoint, in millilitres | Separate request |
| Food `amount`, a whole number | `servingQty`, a decimal | The type must widen |
| Food `foodId` and `logId`, numbers | Text | Do not fit today's types |

No confirmed source: `efficiency`, `heartRateZones`, `sedentaryMinutes`, `lightlyActiveMinutes`, `minutesToFallAsleep`, `minutesAfterWakeup`, the sleep timeline in `levels.data` and the activity goals.

### Converting history loses some values unless a copy is kept

* **Status:** Confirmed that these values have no known place in Garmin's shape. Likely that Azure's own backup is too short to rely on.
* **Proof:**
  * The fields listed above as having no confirmed source are saved today, and the dashboard shows several of them. Examples are heart rate zones and sedentary minutes (`Activity.razor:52` and `:271`), and the sleep timeline (`Sleep.razor:250`).
  * `infra/modules/database/serverless-cosmos-db.bicep` sets no backup policy, so Azure's default applies. The default keeps copies for hours, not weeks. The owner can confirm the setting in Azure.
  * Fitbit's API is off, so a saved day cannot be fetched again.
* **Why it matters:** each domain spec should require a copy of the original days, and a check of the converted ones, before anything is overwritten.

### A converted Fitbit day is still a Fitbit measurement

* **Status:** Confirmed for the meaning of the fields. Likely for the calculation below.
* **Proof:** the rows marked different in the table. Fitbit's `activityCalories` includes resting calories, so it must not be copied into Garmin's `burnedActive`. `caloriesOut` minus `caloriesBMR` is closer, because Garmin's total is resting plus active.
* **Why it matters:** the same field name can hold two different measurements, so the provider has to be shown wherever trends are compared.

### A missing value would break today's readers

* **Status:** Confirmed by reading the code. Nobody has run it.
* **Proof:**
  * In the activity, sleep and food models of the UI and MCP Server, a workout's `Distance` is the only number that can be null.
  * A null in any other number makes the whole response fail to load. Both services treat that as a failed call (`BiotrackrApiService.cs:126`, `BaseTool.cs:93`).
  * `MetricExtractor.cs` calls `GetInt32()` and `GetInt64()`, which throw `InvalidOperationException` on null. It only catches `JsonException`. This runs before the report email is sent (`SummaryService.cs:56`).
* **Why it matters:** readers must be deployed before the jobs. Leaving the field out is not a way round it, because the UI and MCP Server then read it as 0.

### Reading a day twice saves it twice

* **Status:** Confirmed
* **Proof:** each save makes a new ID and calls `CreateItemAsync` (`CosmosRepository.cs:43` in Activity.Svc, `:33` in Sleep.Svc, `:47` in Food.Svc). No unique key is set in `infra/`. When asked for one date, the APIs return the first match (`CosmosRepository.cs:91` in Activity.Api, `:87` in Sleep.Api, `:91` in Food.Api).
* **Why it matters:** watches sync late, so a day has to be read more than once. That needs one document per day.

### Saved days do not name their device

* **Status:** Confirmed
* **Proof:** `ActivityDocument.cs`, `SleepDocument.cs` and `FoodDocument.cs` have no provider field. `VitalsDocument.cs:23` does.
* **Why it matters:** without it, a change of device looks like a change in the owner's health.

### Fitbit's efficiency was already unreliable

* **Status:** Confirmed
* **Proof:** Fitbit's documentation says to ignore `efficiency` for sleep logs that have stages. The Sleep page shows it anyway (`Sleep.razor:272`), while Home calculates time asleep ÷ time in bed (`Home.razor:366`).
* **Why it matters:** the two pages can already disagree, so there is no exact figure to match.

### A failed activity, sleep or food job looks like a success

* **Status:** Confirmed
* **Proof:** only the Withings login, Vitals and Reporting jobs set `Environment.ExitCode`. [Spec 0001](../0001-failed-jobs/spec.md) left the Fitbit jobs out on purpose. The alert list at `infra/core/main.bicep:116` does not name them.
* **Why it matters:** an expired Garmin key would go unnoticed.

## What the work would touch

| Part | Service or file | Why |
|---|---|---|
| 1 | `src/Biotrackr.Auth.Svc` | Garmin login in, Fitbit login out |
| 1 | `infra/apps/auth-fitbit-service/`, `.github/workflows/deploy-auth-fitbit-service.yml` | Replaced by Garmin versions |
| 1 | `infra/core/main.bicep` | Add the Garmin login to the alert list |
| 1 | `README.md`, `docs/`, `.github/skills/wearable-apis/` | Describe the Fitbit login, or list the token format as unconfirmed |
| 2 to 4 | The area's `Svc` | Fetch from Garmin, one document per day, provider, exit code |
| 2 to 4 | The area's `Api` | Garmin's fields, missing values, provider |
| 2 to 4 | `src/Biotrackr.Mcp.Server`, `src/Biotrackr.UI` | Read the new fields and show a missing value properly |
| 2 to 4 | `src/Biotrackr.Reporting.Svc` | `MetricExtractor.cs` reads the old field names |
| 2 to 4 | `src/Biotrackr.Reporting.Api` | Prompts, field descriptions and "Powered by Fitbit data" (`skills/report-template/SKILL.md:52`) |
| 2 to 4 | `infra/core/main.bicep` | Add the area's job to the alert list |
| 2 to 4 | Saved days in Cosmos DB | Converted once |

`src/Biotrackr.Auth.Svc` is also deployed as the Withings login, so part 1 deploys that job again.

## Where the documents are wrong

* `README.md`, `docs/architecture.md`, `docs/product.md`, `docs/security.md` and `AI-TRANSPARENCY.md` describe Fitbit as a working source. The code still calls it, but it no longer answers.
* `garmin.md` lists the token response as unconfirmed. Garmin's client shows it is plain text.
* Issue #235 links to a decision record, `2026-08-25-google-health-document-versioning-and-data-model.md`, that is not on `main`.

## Options

The shape of saved days is decided: Garmin's, with history converted.

1. **Garmin's model everywhere, with history converted. Chosen by the owner.** There is one shape to read and no translation to maintain. Every reader changes, and history is rewritten.
2. **Translate Garmin into today's Fitbit shape.** Fewer readers change and history is untouched, but the product keeps a retired provider's names and cannot hold data that only Garmin has.
3. **Save raw responses and translate when reading.** The design from #540 to #542. Nothing is lost, but each API reads two kinds of document for good.

Where sign-in happens was the other choice:

1. **Auth.Svc exchanges the key, and the jobs read its token. Chosen by the owner.** It matches Withings, and the key is used in one place.
2. **Each job exchanges the key when it starts.** There is no login job at all, but three jobs hold the key, and they could cancel each other's tokens.

## Still unknown

* **The real response bodies.** The owner captures one from each endpoint, outside the repository, and replaces every value and ID before sharing the shape.
* **Which date Garmin gives a night's sleep.** Fitbit uses the day the owner woke up. A captured response will show it.
* **Whether `usersummary/daily` has sedentary or light activity time.** A captured response will show it.
* **How far back Garmin's data goes, and its rate limit.** No published figure was found.
* **Whether the Fitbit jobs still run, and the last day that was saved.** The owner can check in Azure.

None of these stops part 1.

## Questions for the domain specs

| Question | Suggested answer | Part |
|---|---|---|
| Is Garmin's whole response saved, or only the parts Biotrackr uses? | Only the parts used, with Garmin's names and units. Responses also carry account IDs, and the published types are unreliable | 2 to 4 |
| Where is the copy of the original Fitbit days kept, and for how long? | Outside the `records` container, until the owner deletes it | 2 to 4 |
| What was the first full day with the Garmin? | Fetch every day since then | 2 to 4 |
| Should charts compare active minutes across the change? | Yes, with the change marked | 2 |
| What replaces heart rate zones, sedentary minutes and the sleep timeline? | Keep showing them for Fitbit days, if the copy or the converted day holds them | 2 and 3 |
| Is food logged in Garmin Connect? | If not, there is no part 4, and Food needs its own decision | 4 |
| May chat and reports send Garmin data to AI models? Garmin makes the owner responsible for how they use it | Yes, once the owner has checked their data terms | 2 |
