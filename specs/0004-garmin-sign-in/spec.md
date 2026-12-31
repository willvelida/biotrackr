# Spec: Garmin sign-in

## Goal

Biotrackr always holds a working Garmin token for its other jobs to use, and nothing signs in to Fitbit any more.

This is part 1 of 4 in the move from Fitbit to Garmin. Activity, sleep and food follow, each with its own spec. The parts are listed in [research.md](research.md).

## Who it is for

The owner, who needs data from a new Garmin to reach Biotrackr without signing in every day.

## Why

* The owner now wears a Garmin, and Fitbit's API was turned off on 2 November 2026. The Fitbit login can only fail.
* No other part can fetch anything until Biotrackr can sign in to Garmin.
* A failed Fitbit login shows as a success in Azure. An expired Garmin key must not go unnoticed the same way.

## Acceptance checks

Every test uses made-up keys and tokens, and none contacts Garmin.

| ID | What must be true | How it is proven |
|---|---|---|
| AC1 | The Garmin login exchanges the owner's key for a token and saves it in Key Vault as `GarminAccessToken` | A test with a fake Garmin that returns a plain-text token |
| AC2 | The token is never saved as `AccessToken`, which the old jobs still send to Fitbit | A test that lists every secret written |
| AC3 | If Garmin refuses the key, or answers with something that is not a token, the saved token is left alone and the job exits with 1 | A test for each case |
| AC4 | One failed run does not leave the other jobs without a token. The login runs every six hours, so the next run starts with about 12 of the token's 24 hours left | The schedule in the compiled Bicep, and the expiry time in the log of the first real run |
| AC5 | The owner gets an email when the Garmin login fails | The job's name in the compiled alert list, then one run in `dev` that is made to fail without contacting Garmin or changing the saved token |
| AC6 | The key and token never appear in the logs, including when a run fails | A test that reads the log output |
| AC7 | A missing or misspelled `provider` starts no login and exits with 1 | A test for each case |
| AC8 | The Withings login behaves as before | Its existing tests pass unchanged |
| AC9 | No Fitbit login is left in `src/Biotrackr.Auth.Svc/`, `infra/` or `.github/workflows/` | A search for `fitbit`, ignoring case, finds nothing there |
| AC10 | It works with the real Garmin | After deployment, one run succeeds, `GarminAccessToken` has a new version, and Garmin answers one read-only request with status 200 when it is sent that token. Only the status is recorded |

## Ideas for the plan

Nothing here is decided.

* Keep the current six-hour schedule. Two runs in a row can fail before the token gets close to running out.
* Follow the Withings worker, which already exits with 1 when it fails.
* Two pull requests: add the Garmin login first, then remove the Fitbit one.

## What the owner does by hand

1. Create a 180-day key in Garmin Connect and save it in Key Vault as `GarminApiKey`, before the first run.
2. After deployment, delete the old Fitbit login job in Azure. Deploying does not remove it.
3. Delete the secrets `RefreshToken`, `FitbitCredentials` and `AccessToken` once the first Garmin run has worked.
4. Create a new key before the old one expires, save it as `GarminApiKey`, and start the login by hand to check that it works. Garmin sends an email about a week before. A token never outlasts its key, so do not wait for the last day.

## Not included

* Fetching or saving any Garmin data
* Changing the activity, sleep and food jobs. They still call Fitbit, and still fail, until their own part.
* Converting saved Fitbit days, or adding the provider to them
* Creating or renewing the key automatically. Garmin does not offer it.

## Services affected

* `src/Biotrackr.Auth.Svc/`: the login, its tests and its `AGENTS.md`
* `infra/apps/`: a Garmin login in place of the Fitbit one
* `infra/core/`: the alert list
* `.github/workflows/`: the deployment for the login
* `README.md`, `docs/` and `.github/skills/wearable-apis/`: where they describe sign-in

## Hard limits reached

* **Key Vault references:** two new secret names, and three old ones retired
* **`infra/` and `.github/workflows/`:** both change

No stored data, API route or MCP tool changes.

## Risks

* **The Withings login shares this code and is deployed again.** AC8 limits this. If it breaks, weight and blood pressure stop.
* **The token's format comes from Garmin's own client, not from a real call.** AC3 stops a bad answer replacing a good token, and AC10 checks the real thing.
* **Garmin may allow only one key at a time.** Replacing it could leave a gap until the next login run. Starting the job by hand closes the gap.
* **A new token might cancel the one before it.** A job that is part-way through could then fail. The part 2 spec should cover trying again.

## Open questions

None. The owner answered these on 2027-01-01:

* The key lasts 180 days.
* Issue #235, the Google Health plan, is closed with a link to this spec once it is merged.
