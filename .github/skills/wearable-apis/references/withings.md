# Withings API

Source: [API reference](https://developer.withings.com/api-reference/) and its [OpenAPI file](https://developer.withings.com/openapi.yaml). See [available health data](https://developer.withings.com/developer-guide/v3/data-api/all-available-health-data/) for what each device can measure, and [service changes](https://developer.withings.com/developer-guide/v3/maintain-your-integration/track-changes-on-our-services/) for when the API changes.

## Contents

* Reading measurements
* Measurement types
* Turning a response into values
* Tokens
* Errors

## Reading measurements

`POST https://wbsapi.withings.net/measure`, form encoded, with `Authorization: Bearer <token>`:

| Parameter | Use |
|---|---|
| `action` | `getmeas` |
| `meastypes` | Type numbers, separated by commas |
| `category` | `1` for real measurements, `2` for the owner's goals. Always send `1`, or goals can look like readings. |
| `startdate`, `enddate` | Unix seconds, by when the measurement was taken |
| `lastupdate` | Unix seconds, by when the record was created or changed. Use it instead of the two dates, not with them. |
| `offset` | When the response has `more: 1`, ask again with the `offset` it gave |

A scale can sync hours or days after a weigh-in. A request by date misses that reading once its window has passed. `lastupdate` finds it.

Biotrackr asks by date. `src/Biotrackr.Vitals.Svc/AGENTS.md` says which dates, and which readings that can lose.

## Measurement types

| Type | Measurement | Unit | Used today |
|---|---|---|---|
| 1 | Weight | kg | Yes |
| 5 | Fat-free mass | kg | Yes |
| 6 | Fat ratio | % | Yes |
| 8 | Fat mass | kg | Yes |
| 9 | Diastolic blood pressure | mmHg | Yes |
| 10 | Systolic blood pressure | mmHg | Yes |
| 11 | Heart pulse, from blood pressure monitors and scales | bpm | Yes |
| 76 | Muscle mass | kg | Yes |
| 77 | Body water | kg | Yes |
| 88 | Bone mass | kg | Yes |
| 170 | Visceral fat | None | Yes |
| 54 | Blood oxygen | % | No |
| 71 | Body temperature | °C | No |
| 73 | Skin temperature | °C | No |
| 91 | Pulse wave velocity | m/s | No |
| 155 | Vascular age | Years | No |

9 is diastolic and 10 is systolic. They are easy to swap, because people say systolic first.

A type appears only if the device measures it. A basic scale sends weight and nothing else, so body composition must be allowed to be null. Some measurements are switched off in some countries.

## Turning a response into values

* The real value is `value * 10^unit`. A `value` of 7500 and a `unit` of -2 is 75.00 kg.
* One measure group is one event, such as one blood pressure reading. Keep its parts together. Do not match a systolic value from one group with a diastolic value from another.
* A day can have several blood pressure readings. They are normally taken in sets, so do not keep only the last one without asking.
* `attrib` says how a reading was assigned to a person. Its values were not confirmed for this file. Look them up before filtering on it.

## Tokens

* An access token lasts 3 hours, and a refresh token lasts one year.
* Each refresh returns a new refresh token. The old one stops after 8 hours, or as soon as the new access token is used. Save the new one before using the access token, or the owner has to sign in again.

Source: [access and refresh tokens](https://developer.withings.com/developer-guide/v3/integration-guide/public-health-data-api/get-access/access-and-refresh-tokens-no-recover/).

## Errors

Withings answers with HTTP 200 even when a call fails. Read `status` in the body:

| Status | Meaning |
|---|---|
| 0 | It worked |
| 100 to 102, 200, 401 | The token is wrong or has expired |
| 214, 277 | Not allowed |
| 601 | Too many requests |
