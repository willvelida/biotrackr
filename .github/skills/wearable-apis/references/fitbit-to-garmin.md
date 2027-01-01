# From Fitbit to Garmin

## Fitbit has been retired

Google [turned off](https://developers.google.com/health/about) the Fitbit Web API and its sign-in endpoints on 2 November 2026. Requests to them now fail with HTTP 410. `Sleep.Svc` and `Food.Svc` still call `api.fitbit.com`. Do not add features to that code. The replacement for people keeping a Fitbit is the Google Health API, which is not planned here.

Data already in Cosmos DB is unaffected. Garmin cannot supply days before the owner wore a Garmin device.

## Comparing the fields

"Same" means the same idea, not the same number. Two devices worn together will still disagree.

### Activity

Garmin's names are from `usersummary/daily`. This is how the saved Fitbit days were converted on 1 January 2027, and [the research for spec 0005](../../../../specs/0005-garmin-activity/research.md#how-the-fields-match) has every rule.

| Stored from Fitbit | Garmin, one day | Match |
|---|---|---|
| `steps` | `totalSteps` | Same |
| `distances[]`, entry `total` | `totalDistanceMeters` | Times 1,000 |
| `floors` | `floorsAscended`, a decimal | Same |
| `caloriesOut` | `totalKilocalories` | Same |
| `caloriesBMR` | `bmrKilocalories` | Similar |
| `activityCalories` | `activeKilocalories` | **Different.** Fitbit's figure includes resting calories burned while active. Use `caloriesOut` minus `caloriesBMR` instead. |
| `restingHeartRate` | `restingHeartRate` | Similar, with a different method |
| `fairlyActiveMinutes` | `moderateIntensityMinutes` | **Different.** Garmin has its own rules for what counts. |
| `veryActiveMinutes` | `vigorousIntensityMinutes` | **Different**, as above |
| `sedentaryMinutes`, `lightlyActiveMinutes` | `sedentarySeconds`, `activeSeconds` | **Different** rules. Times 60. `highlyActiveSeconds` is closest to fairly and very active together. |
| `heartRateZones[]` | None for a day. Workouts have `hrTimeInZone_1` to `_5`, in seconds. | No daily match |
| `activeScore`, `marginalCalories` | None | None |

Workouts: Fitbit `duration` is in milliseconds and Garmin's is in seconds. Garmin's `activityId` identifies one workout, but Fitbit's `activityId` is the kind of workout. The Fitbit field that matches is `logId`.

### Sleep

| Stored from Fitbit | Garmin | Match |
|---|---|---|
| `minutesAsleep` | `sleepTimeSeconds` | Divide by 60. Confirm it leaves out time awake. |
| `stages.deep`, `light`, `rem` | `deepSleepSeconds`, `lightSleepSeconds`, `remSleepSeconds` | Divide by 60 |
| `stages.wake`, `minutesAwake` | `awakeSleepSeconds` | Divide by 60 |
| `startTime`, `endTime` | `sleepStartTimestampLocal`, `sleepEndTimestampLocal` | Same |
| `timeInBed` | None | Work it out from start and end |
| `efficiency` | None | **Do not fill it with a Garmin sleep score.** They measure different things. |
| `minutesToFallAsleep`, `minutesAfterWakeup` | None | None |
| `levels.data[]`, the timeline of stages | Not in the documented response | None confirmed |
| `isMainSleep` and extra sleep records | `dailyNapDTOS[]` | Naps are a separate list |

### Food

| Stored from Fitbit | Garmin | Match |
|---|---|---|
| Daily `calories`, `carbs`, `fat`, `protein` | `dailyNutritionContent` | Same |
| Daily `fiber`, `sodium` | On each food only | Needs adding up. See `garmin.md` first. |
| `water` | The hydration endpoint, in millilitres | Separate request |
| `amount`, a whole number | `servingQty`, a decimal | The type has to change, or 1.6 servings becomes 1 or fails |
| `foodId`, a number | `foodId`, text | The type has to change |
| `logId`, a number | `logId`, text | The type has to change |
| `mealTypeId` | `meal.mealId`, `defaultMealName` | Different numbers. Match by name. |

## Questions the spec has to answer

Activity has answered these in spec 0005: it stores Garmin's names and units, names the provider of each day, leaves missing values null, and keeps the original Fitbit block beside the new fields until the readers have moved. The two devices did not overlap. Whether trends compare days across the change is still open. Sleep and food have to answer them too.

1. **Document shape.** Stored documents hold Fitbit's own response, and the APIs, MCP Server, UI and reports read those names. Either translate Garmin into the current shape, or define one that belongs to no provider. Translating is less work, but leaves fields that Garmin cannot fill.
2. **Source.** Record which device each day came from. Vitals documents already have `Provider`, and activity documents too, but sleep and food do not. Without it, a trend across the change looks like a change in the owner's body.
3. **Trends.** Decide whether charts and reports compare days across the change for the fields marked Different.
4. **Overlap.** Choose the exact change-over day, and which device wins if both have it.
5. **Missing fields.** Show nothing, not zero, for fields Garmin does not have. `efficiency` is used in the UI and the MCP Server.
6. **Cleaning up.** The Fitbit login is gone from `Auth.Svc`. Each job's own Fitbit code goes when that job moves to Garmin.
