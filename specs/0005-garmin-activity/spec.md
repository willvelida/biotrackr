# Spec: activity data from Garmin

## Goal

Activity days from the Garmin arrive in Biotrackr by themselves. Old Fitbit days and new Garmin days have the same fields, and each says which device it came from.

## Who it is for

The owner, looking at activity on the dashboard, in chat and in reports after changing from a Fitbit to a Garmin.

## Why

Fitbit's API was turned off on 2026-11-02, so no activity has been saved since. The owner has worn a Garmin since 2026-11-23, and Biotrackr can sign in to it ([spec 0004](../0004-garmin-sign-in/spec.md)), but nothing fetches from it. The facts are in [research.md](research.md).

## What a saved day looks like

`id`, `date` and `documentType` stay as they are. Three fields are added, and the API returns them with these names:

* **`provider`**: `Garmin` or `Fitbit`
* **`dailySummary`**, with Garmin's names and units: `totalSteps`, `dailyStepGoal`, `totalDistanceMeters`, `wellnessDistanceMeters`, `totalKilocalories`, `activeKilocalories`, `bmrKilocalories`, `floorsAscended`, `floorsAscendedInMeters`, `floorsDescended`, `userFloorsAscendedGoal`, `sedentarySeconds`, `activeSeconds`, `highlyActiveSeconds`, `sleepingSeconds`, `moderateIntensityMinutes`, `vigorousIntensityMinutes`, `intensityMinutesGoal`, `minHeartRate`, `maxHeartRate`, `restingHeartRate`
* **`workouts`**, a list with Garmin's names and units: `activityId`, `activityName`, `description`, `activityType` (`typeId`, `typeKey`, `parentTypeId`), `startTimeLocal`, `startTimeGMT`, `duration`, `elapsedDuration`, `movingDuration`, `distance`, `calories`, `bmrCalories`, `averageHR`, `maxHR`, `steps`, `elevationGain`, `moderateIntensityMinutes`, `vigorousIntensityMinutes`, and `hrTimeInZone_1` to `hrTimeInZone_5`. These are new to Biotrackr as well:
  * Training: `trainingEffectLabel`, `aerobicTrainingEffectMessage`, `anaerobicTrainingEffectMessage`, `vO2MaxValue`
  * Speed and climb: `averageSpeed`, `maxSpeed`, `elevationLoss`, `lapCount`
  * Effect on the body: `differenceBodyBattery`
  * Strength: `totalSets`, `activeSets`, `totalReps`
  * Running: `averageRunningCadenceInStepsPerMinute`, `maxRunningCadenceInStepsPerMinute`, `avgStrideLength`, `avgGroundContactTime`, `avgVerticalOscillation`, `avgVerticalRatio`
  * Power: `avgPower`, `maxPower`, `normPower`, and `powerTimeInZone_1` to `powerTimeInZone_5`

A value that the device did not give is null, never 0.

The old `activity` field stays in the saved Fitbit days. The API returns it for every day until the services that read it have moved.

## Acceptance checks

Every test uses made-up data.

| ID | What must be true | How it is proven |
|---|---|---|
| AC1 | A Garmin day is saved with the three fields above. No other Garmin field is saved, so the fields for the owner's name, account numbers, coordinates and place name are left out. `activityName` and `description` are saved as they are. | A test that sends a full made-up response and compares the saved document |
| AC2 | Reading a day again replaces it. There is one document for each Garmin day. | An end-to-end test that runs the job twice, with a changed value |
| AC3 | Each run reads the seven days up to yesterday, but none before 2026-11-23. A day that Garmin has no data for is not saved, and does not replace a saved one. | Tests for each |
| AC4 | All three routes return the three new fields for Garmin days and converted Fitbit days. | An end-to-end test for each route, which checks the exact names in the JSON |
| AC5 | The services that read the old fields need no change. For a Fitbit day, `activity` has the same values as before. For a Garmin day it is filled in, with every old number present, and whole where it was whole. | A test for each. Then the models of the UI and MCP Server, and the report code, read a made-up Garmin day from the new API without an error |
| AC6 | The list route returns the newest date first, whatever order the days were saved in. | An end-to-end test that saves an old date last |
| AC7 | Converting a saved Fitbit day adds the new fields as the tables in the research say, and leaves everything else in the document as it was. Converting it again changes nothing. | The program that converts them compares the whole document before and after each write. Its own test converts a made-up day, and compares it with the one that the API was tested with |
| AC8 | One chosen day can be converted alone. The owner has compared it with the original before the rest are converted. | One run in `dev`, and the owner's answer in `changes.md` |
| AC9 | After converting the rest, no saved day is without a provider. The program says how many it converted, skipped and failed, and whether any date is repeated or overlaps with Garmin. | What the program prints, recorded in `changes.md` |
| AC10 | If Garmin or the database fails, the run ends with exit code 1, and the owner gets an email. One day that fails does not stop the others. | Tests, and the job's name in the compiled alert list |
| AC11 | In `dev`, every day from 2026-11-23 to yesterday that Garmin has data for is saved, and the dashboard shows it. | The log of the first run, and the owner looks at the Activity page |
| AC12 | No log has the token or a health value in it. | A test that records every log entry of a good run and a failed one |
| AC13 | No Fitbit request is left in the Activity job. | `git grep -i "api.fitbit.com" -- src/Biotrackr.Activity.Svc` prints nothing |

## Ideas for the plan

Nothing here is decided.

* Deploy the API before the job. Otherwise the first Garmin day has no old fields, and the Activity page fails.
* Start the first run that fills in the missed days by hand with a different setting, as spec 0004 did.

## Not included

* Moving the MCP Server, UI and reports to the new fields. That is a spec of its own. Removing the old fields and the original Fitbit data comes after it. Until then:
  * Chat and the dashboard do not show which device a day came from.
  * Activity reports still say "Powered by Fitbit data".
  * Garmin days show no heart rate zones, and no goal for calories or active minutes, because Garmin has no match for them.
* The days from 2026-11-02 to 2026-11-22. Neither device has them.
* Stress, Body Battery, blood oxygen, breathing and the seven-day resting heart rate for a whole day. They come in the same Garmin response, but the owner wants them in Vitals, later.
* Hydration, which belongs with food
* Training effect scores, training load, fastest splits, and stress and breathing during a workout. Garmin does not send them for the owner's workouts.
* Each exercise in a strength workout. Only the totals are saved.
* Sleep and food, which are parts 3 and 4
* Repairing repeated dates in the old data, if there are any

## Services affected

* `src/Biotrackr.Activity.Api/`: new fields, old fields for Garmin days, sort order
* `src/Biotrackr.Activity.Svc/`: fetches from Garmin, no longer calls Fitbit
* Saved activity days in Cosmos DB: converted once, by a temporary program that is not deployed
* `infra/apps/activity-service/`, `infra/core/` and `infra/modules/monitoring/`: settings and the alert
* `README.md`, `docs/` and `.github/skills/wearable-apis/`: the source of activity, and what was learned about Garmin

## Hard limits reached

* **Stored document schema.** Three fields are added. The partition key and container stay the same.
* **`infra/`.** Settings for the job, and one more name on the alert list.
* **Key Vault references.** The job reads `GarminAccessToken` instead of `AccessToken`. No secret is added.

No route, MCP tool or prompt changes.

## Risks

* **The conversion writes to every saved activity day, and Fitbit cannot supply them again.** Nothing is removed, one day is checked first, and a write fails if the document changed in between.
* **The same name can hold two measurements.** Active time is the clearest case. `provider` shows which device it came from, but the dashboard does not show that yet.
* **A workout's name or description can say where it was.** Garmin usually names outdoor workouts after the town, and the description is free text. Both also reach chat, reports and the AI models through the old fields. The owner accepted this on 2027-01-01.
* **Garmin could refuse many requests at once.** The job waits and tries again, and a day that still fails is read again the next day.
* **Going back is harder after the first Garmin day is saved.** The old API would return those days without `activity`, and the Activity page would fail. The plan has to say what to do.

## Open questions

None. The owner answered these on 2027-01-01, and the answers are in [research.md](research.md#what-the-owner-decided).
