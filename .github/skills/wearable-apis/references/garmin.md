# Garmin Connect Personal API

Source: [API reference](https://developer.garmin.com/gc-developer-program/personal/swagger-docs/), version 1.0.0, and the [FAQ](https://developer.garmin.com/gc-developer-program/personal/personal-faq/). This is the API for one person reading their own data. The business Health API is different, so ignore guides about webhooks, partner approval or user consent.

Base address: `https://personal.connectapi.garmin.com`. Every data endpoint is a GET. Nothing can be written, and nothing is pushed to you.

## Contents

* Keys and tokens
* Endpoints for Biotrackr
* Limits
* Not available
* Terms that affect the design

## Keys and tokens

1. The owner creates a key at Garmin Connect and picks 30, 90, 180 days or one year. It is shown once.
2. Code exchanges the key for an access token:

   ```http
   POST /personalapitoken-service/personal-api/personal-api-key/token
   Authorization: ApiKey <key>
   ```

3. Data calls use the access token. It lasts 24 hours, or until the key expires if that is sooner.

There is no refresh token. When a token expires, exchange the key again. `Biotrackr.Auth.Svc` does this every six hours, with the key in the secret `GarminApiKey`, and saves the token as `GarminAccessToken`. Other jobs read that token and never exchange the key themselves. Withings does have a refresh token, so do not copy its worker for Garmin.

A new key has to be created by hand before the old one expires. Garmin emails about a week before. Deleting a key also stops its tokens.

The token comes back as plain text, not JSON. This is how [Garmin's own client](https://github.com/garmin/connect-personal-api-python/blob/main/src/garmin_personal_api/auth.py) reads it.

Not confirmed: whether a new token cancels an earlier one.

## Endpoints for Biotrackr

| Data | Path | Parameters |
|---|---|---|
| One day, used for activity | `/usersummary-service/usersummary/daily` | `calendarDate` in the query |
| Daily totals, a range | `/usersummary-service/v2/dailysummaries` | `startDate`, `endDate` in the query |
| Workouts | `/activitylist-service/activities/search/activities` | `startDate`, `endDate`, `start` (offset, default 0), `limit` (default 99) |
| One workout | `/activity-service/activity/{activityId}` | Path |
| Sleep, one night | `/sleep-service/sleep/dailySleep` | `date` in the query |
| Sleep, a range | `/sleep-service/sleep/dailySleepSummariesByDate` | Not checked |
| Food | `/nutrition-service/food/logs/{date}` | `includeGoals`, `includeNutrition`, `includeMedia`, all true by default |
| Water | `/usersummary-service/stats/hydration/daily/{startDate}/{endDate}` | Path |
| Heart rate through the day | `/wellness-service/wellness/dailyHeartRate` | Not checked |
| Heart rate variability | `/hrv-service/hrv/daily/{fromDate}/{toDate}` | Path |
| Weight | `/weight-service/weight/range/{startDate}/{endDate}` | Path |
| Body Battery | `/wellness-service/wellness/bodyBattery/reports/daily` | Not checked |

The specification is an OpenAPI document inside the script file of the reference page, in a `JSON.parse` call. Fetching the page itself returns no field names.

### One day

One flat object, checked against real answers on 1 January 2027. `Biotrackr.Activity.Svc` uses it, because the range below has no sedentary or active time, and its distance covers steps only.

* Whole numbers: `totalSteps`, `dailyStepGoal`, `totalDistanceMeters` (steps and workouts), `wellnessDistanceMeters` (steps only), `userFloorsAscendedGoal`, `minHeartRate`, `maxHeartRate`, `restingHeartRate`, `moderateIntensityMinutes`, `vigorousIntensityMinutes`, `intensityMinutesGoal` (a week, not a day)
* Seconds, as whole numbers: `sedentarySeconds`, `activeSeconds`, `highlyActiveSeconds`, `sleepingSeconds`
* Decimals: `totalKilocalories`, `activeKilocalories`, `bmrKilocalories`, `floorsAscended`, `floorsDescended`, `floorsAscendedInMeters`
* Also there, and not used yet: stress (`averageStressLevel` and others), Body Battery (`bodyBatteryHighestValue` and others), blood oxygen (`averageSpo2`, `lowestSpo2`), breathing (`avgWakingRespirationValue`) and `lastSevenDaysAvgRestingHeartRate`

**A day without data is a success.** The status is 200, with the date filled in and the values null. Do not save it, or it replaces a good day.

### Daily totals for a range

`data[]`, one item per `calendarDate`:

* `movement`: `steps`, `floorsAscended` and `floorsDescended`, each with `value` and `distanceInMeters`, and most with `goal`. The published example shows `movement` as text, but it is an object.
* `calories`: `burnedResting`, `burnedActive`, `burnedTotal`
* `heartRate`: `minValue`, `maxValue`, `restingValue`
* `intensityMinutes`: `moderate`, `vigorous`, `goal`
* `stress`, `bodyBattery`, `hydration`, `respiration`, `pulseOx`

### Sleep

Durations are in seconds: `sleepTimeSeconds`, `deepSleepSeconds`, `lightSleepSeconds`, `remSleepSeconds`, `awakeSleepSeconds`, `napTimeSeconds`, `unmeasurableSleepSeconds`. Naps are separate, in `dailyNapDTOS`. Scores are in `sleepScores`, a map whose keys are not documented.

Each time comes twice, ending in `GMT` and `Local`. The example puts a `Z` on both. Do not treat a `Local` value as UTC.

### Food

`dailyNutritionContent` has only calories, carbs, protein and fat. Fibre and sodium are on each food, in `mealDetails[].loggedFoods[].nutritionContent`. The amount eaten is `servingQty`, which can be a decimal. The reference does not say if `nutritionContent` is for one serving or the amount eaten, or which unit sodium uses. Confirm both before adding them up.

The date in the path is read in the owner's time zone.

### Workouts

A plain array, newest first. Keep asking with a larger `start` until fewer than `limit` come back. `duration` is in seconds and `distance` is in metres. An empty array means there were no workouts.

Checked against real answers on 1 January 2027:

* `activityId` is too big for 32 bits. `startTimeLocal` is text, as `yyyy-MM-dd HH:mm:ss`, and decides the day.
* Garmin usually names an outdoor workout after the town, so `activityName` can show where it was. Answers also hold the owner's name, account numbers and coordinates.
* Never filled in for the owner's workouts, although they are in the specification: `aerobicTrainingEffect`, `anaerobicTrainingEffect`, `activityTrainingLoad`, `avgStress`, `avgRespirationRate` and the `fastestSplit_` fields. The request for one workout does not have them either.

## Limits

* Daily totals: at most one year per request, from the reference.
* Steps and stress: 28 days. Sleep, hydration and Body Battery ranges: 31 days. These come from [a third-party review](https://appsforstrava.com/blog/garmin-connect-developer-program-personal-api-key), so confirm them.
* Garmin limits how often you can call but publishes no number. Slow down and retry later when a request is refused for that reason.
* A backfill should use ranges, not one request per day.

## Not available

* **Blood pressure.** There is no endpoint for it, so Withings stays the source.
* Anything the Connect app shows that is not in the reference. Garmin says the API offers a selection of values.
* Do not use unofficial libraries that sign in with the owner's Garmin password.

## Terms that affect the design

* Personal and non-commercial use only.
* Garmin says the owner is responsible for how AI services handle the data, including for training. Chat and reports send health data to AI models, so raise this in the spec.
