# Plan: Garmin sign-in

Spec: [spec.md](spec.md)

## Approach

Auth.Svc gets a Garmin worker beside the Withings one. Every six hours it reads the owner's key from Key Vault, exchanges it with Garmin, checks that the answer is a token, and saves it. Then the Fitbit deployment is swapped for a Garmin one, and the Fitbit code is removed.

Choices made:

* **One pull request, with four tasks.** Fitbit's login can only fail, so there is nothing to gain from running both. Each merge that touches Auth.Svc also deploys the Withings login, so one pull request deploys it once.
* **Every six hours, as now.** A token lasts 24 hours, so three runs in a row can fail before the other jobs have no token. The run at 00:00 UTC is an hour before the first daily job, at 01:00 UTC.
* **The token is checked before it is saved.** Garmin answers with plain text, so a web page or an error message could otherwise be saved over a good token.
* **The provider is checked in one method that `Program.cs` and the tests both use.** Today the test fixtures copy the registration by hand, so they cannot catch a mistake in `Program.cs`.

Checked on 2027-01-01:

* The unit, contract and end-to-end tests of Auth.Svc pass on `main` at `e207bbb`.
* In a throwaway .NET 10 program with `Microsoft.Extensions.Hosting` 10.0.3, a missing or misspelled `provider` exited with 1, using the steps in T1. A test could start the program through `Assembly.EntryPoint` and read `Environment.ExitCode`.
* Core deployments work again. The last one succeeded on 2026-12-30, after #603.
* The identity that the jobs use can already write secrets (`infra/modules/security/key-vault.bicep:32` and `:63`).

## Tasks

### T1: Auth.Svc can sign in to Garmin, and a wrong provider fails

* Files: `src/Biotrackr.Auth.Svc/`
* Covers: AC1, AC2, AC3, AC6, AC7, AC8
* Do:
  * **Service.** Add `IGarminTokenService` and `GarminTokenService`, with `RequestToken()` and `SaveToken()`.
    * Read the key from the secret `GarminApiKey`, and remove spaces and line breaks around it.
    * Send `POST https://personal.connectapi.garmin.com/personalapitoken-service/personal-api/personal-api-key/token` with the header `Authorization: ApiKey <key>`, `Accept: */*` and no body.
    * The answer is the token as plain text, not JSON. Remove the spaces around it.
    * Accept it only if it has exactly three parts separated by dots, and none is empty. All three must be valid base64url, and the first two must hold JSON objects. The second must have a number called `exp` that is a time in the future. Do not check the signature. .NET 10 can decode base64url without a new package (`System.Buffers.Text.Base64Url`).
    * Save it as `GarminAccessToken`. Write no other secret.
    * An error message may contain the status code, but never the key, the token or the body of the answer. `WithingsRefreshTokenService.cs:92` puts the body in its error, so do not copy that part.
  * **Worker.** Add `GarminAuthWorker`, following `WithingsAuthWorker.cs`, including `Environment.ExitCode = 1` when it catches an error. Log when the new token runs out.
  * **Provider.** Add an extension method that registers the login for a provider: `garmin`, `withings`, and `fitbit` until T3. Ignore case. For anything else, or nothing, throw an `InvalidOperationException` that names the setting and the allowed values. Use `AddStandardResilienceHandler()` for Garmin, as for the others.
  * **`Program.cs`.** Call that method first inside `ConfigureServices`, before the Key Vault address is read. Catch its exception around `Build()`, write the message to the error output, set `Environment.ExitCode = 1` and return. **Do not make the program return a number.** A returned 0 replaces the exit code that a worker has set, so every failed run would look like a success again.
  * **Tests that share the exit code.** `Environment.ExitCode` belongs to the whole test process, and `WithingsAuthWorkerShould.cs` already checks it. xUnit runs test classes at the same time, so Garmin tests could make the Withings ones fail now and then. Add a new file to the unit test project with `[assembly: CollectionBehavior(DisableTestParallelization = true)]`. Every new test that reads or changes the exit code sets it to 0 at the start, and again in a `finally`. The start matters, because `WithingsAuthWorkerShould.cs` can leave it at 1.
  * **Unit tests.** Use made-up tokens that are built in the test. Cover:
    * a good token is saved, and the full list of secrets written is only `GarminAccessToken` (AC1, AC2)
    * 401, 403 and 500, an empty answer, a web page, JSON, a token with an empty first or last part, one whose first part is not JSON, one with no `exp`, and one that has run out. Each throws, and nothing is saved (AC3)
    * the worker sets the exit code to 1 when the request fails and when the save fails, and leaves it at 0 after a good run (AC3)
    * the provider method throws for a missing and for a misspelled provider, and registers no hosted service (AC7)
    * the real program, started through `typeof(GarminAuthWorker).Assembly.EntryPoint` with no provider and with `--provider=garmni`, sets the exit code to 1 (AC7)
  * **Integration tests.** Add `GarminIntegrationTestFixture`, its collection and `E2E/GarminAuthWorkerTests.cs`, following the Withings ones. Use the new extension method in the fixture. Add contract tests that `garmin` registers only the Garmin worker, `withings` only the Withings worker, and that both clients have the resilience handler.
  * **Logs (AC6).** In the end-to-end tests, record every log entry at `Trace` level, with its exception. Check that neither the key nor the token appears after a good run, after a refused key whose answer contains the key, and after an answer that is not a token.
  * Do not change any existing Withings file.
* Check:
  * `bash scripts/verify.sh --contract Biotrackr.Auth.Svc` passes.
  * In `src/Biotrackr.Auth.Svc/Biotrackr.Auth.Svc.IntegrationTests`, `dotnet test --filter "FullyQualifiedName~E2E" -- RunConfiguration.TreatNoTestsAsError=true` passes.
  * `git diff --name-only origin/main -- src/Biotrackr.Auth.Svc | grep -i withings` prints nothing (AC8).
  * Take out the token check for a moment, and see the AC3 tests fail. Record that in `changes.md`.
* Needs: nothing

### T2: The Garmin login is deployed in place of the Fitbit one, and a failure sends an email

* Files: `infra/apps/auth-fitbit-service/`, `infra/apps/auth-garmin-service/`, `.github/workflows/deploy-auth-fitbit-service.yml`, `.github/workflows/deploy-auth-garmin-service.yml`, `infra/core/main.bicep`, `infra/modules/monitoring/job-alerts.bicep`
* Covers: AC4, AC5
* Do:
  * Rename with `git mv`: the `infra/apps/auth-fitbit-service/` folder to `auth-garmin-service/`, and `deploy-auth-fitbit-service.yml` to `deploy-auth-garmin-service.yml`.
  * In the Bicep, change the descriptions, the module name to `authGarminService`, the deployment name to `auth-garmin-svc` and `provider` to `garmin`. Keep `cronExpression: '0 */6 * * *'`.
  * In `main.dev.bicepparam`, set `name` to `biotrackr-auth-garmin-svc-dev` and `Component` to `Auth-Garmin-Svc`. The name is 29 characters, and Azure allows 32.
  * In the workflow, change the title and every path. Keep the image name `biotrackr-auth-svc`, because both logins use the same image. Keep the pinned versions as they are.
  * In `infra/core/main.bicep:116`, add `'${baseName}-auth-garmin-svc-${environment}'` to `jobNames`. It has to match the name in `main.dev.bicepparam`, or the job is never watched.
  * In `job-alerts.bicep`, add Garmin to the alert's description.
* Check:
  * `az bicep build --file infra/apps/auth-garmin-service/main.bicep`, `az bicep build-params --file infra/apps/auth-garmin-service/main.dev.bicepparam`, `az bicep build --file infra/core/main.bicep` and `az bicep build-params --file infra/core/main.dev.bicepparam` all succeed. Do not commit the JSON that they write.
  * The compiled Garmin template has `0 */6 * * *`. The compiled core template lists six job names, and one ends in `-auth-garmin-svc-`, followed by the environment.
  * `git grep -i fitbit -- infra .github/workflows` prints nothing.
* Needs: T1

### T3: No Fitbit code is left in Auth.Svc

* Files: `src/Biotrackr.Auth.Svc/`
* Covers: AC8, AC9
* Do:
  * Delete `AuthWorker.cs`, `RefreshTokenService.cs`, `IRefreshTokenService.cs`, `RefreshTokenResponse.cs`, and their unit and end-to-end tests.
  * Delete `IntegrationTestFixture.cs` and `IntegrationTestCollection.cs` once nothing uses them.
  * Remove `fitbit` from the provider method, so that it now fails like any other wrong value. Do not write the word in a test. AC9 searches this folder for it.
  * `ContractTestFixture.cs`, `ProgramStartupTests.cs` and `ServiceRegistrationTests.cs` are built on the Fitbit login. Point them at the Garmin login through the provider method. Keep the checks for lifetimes, single registration and the resilience handler.
  * In `TestDataGenerator.cs` and `MockHttpMessageHandlerBuilder.cs`, remove only what nothing uses any more. The Withings tests may use some of it.
  * Update the integration tests' `README.md`.
  * In `AGENTS.md`, line 5 becomes: a missing or misspelled `provider` starts nothing and exits with 1. Remove line 9, about Fitbit exiting with 0. Limit the warning on line 6 about refresh tokens to Withings. Add that a Garmin key is exchanged and never refreshed, that the owner replaces it by hand, and that the program must not return a number.
* Check:
  * The same three commands as T1 pass.
  * `git grep -i fitbit -- src/Biotrackr.Auth.Svc infra .github/workflows` prints nothing (AC9).
  * Unit test coverage of Auth.Svc is still at least 70%, in the `Unit and contract (Biotrackr.Auth.Svc)` job of `PR Tests`.
* Needs: T1, T2

### T4: The documents describe the Garmin login

* Files: `README.md`, `docs/architecture.md`, `docs/product.md`, `docs/security.md`, `.github/skills/wearable-apis/references/garmin.md`, `.github/skills/wearable-apis/references/fitbit-to-garmin.md`
* Covers: the documents named under "Services affected" in the spec
* Do:
  * `README.md`: replace the Fitbit login at lines 41, 65, 81 and 131. Garmin uses a key, not OAuth.
  * `docs/architecture.md`: lines 33, 57 and 82.
  * `docs/product.md:31` and `docs/security.md:51`: say how each provider signs in, and that the owner replaces the Garmin key every 180 days.
  * Leave the sentences that say where activity, sleep and food come from. Those jobs still point at Fitbit until parts 2 to 4.
  * `garmin.md:27`: Auth.Svc now exchanges the key, and other jobs read `GarminAccessToken`. Keep the warning that there is no refresh token.
  * `garmin.md:31`: the token comes back as plain text. Keep "whether a new token cancels an earlier one" as not confirmed.
  * `fitbit-to-garmin.md`: at line 5, Auth.Svc no longer calls Fitbit. At line 65, the login is gone.
  * Leave `docs/architecture-diagram.excalidraw` and its picture. They show Fitbit as the source of data as well, so they change once, after part 4.
* Check:
  * `git grep -n -i "auth.fitbit" -- README.md docs ':!docs/decision-records' ':!docs/architecture-diagram.excalidraw'` prints nothing.
  * `pwsh scripts/run-skill-evals.ps1 -Skill wearable-apis -Mode check` passes.
* Needs: T3

## Order and deployment

One pull request holds all four tasks. Its description includes `Spec: 0004`.

**Before merging, the owner** creates a 180-day key in Garmin Connect and saves it in Key Vault as `GarminApiKey`. Without it, every run fails and sends an email.

Merging starts three deployments, and each waits for the owner:

| Deployment | What it does | Order |
|---|---|---|
| `Deploy Core Biotrackr Infrastructure` | Adds the Garmin login to the alert | First, so that the first run is watched |
| `Deploy Auth Garmin Service` | Creates the new job | Second |
| `Deploy Auth Withings Service` | Deploys the Withings login again, with no change in behaviour | Any time |

**After deploying, the owner:**

1. Starts the Garmin job by hand, and checks that it succeeds and that `GarminAccessToken` has a new version (AC10). Otherwise it first runs at the next of 00:00, 06:00, 12:00 or 18:00 UTC.
2. Checks that the next Withings run succeeds.
3. Deletes the job `biotrackr-auth-fitbit-svc-dev`. Nothing in the repository removes it.
4. Deletes the secrets `RefreshToken`, `FitbitCredentials` and `AccessToken`. The activity, sleep and food jobs still ask for `AccessToken`, so their error changes, but they fail today as well.
5. Closes #235 with a link to the spec.

AC10 needs the real Garmin, so record it in `changes.md` in a small pull request afterwards, as spec 0001 did.

## Hard limits

* **Key Vault references:** T1 adds `GarminApiKey` and `GarminAccessToken`. T3 removes the three Fitbit ones. The identity and its permissions do not change.
* **`infra/`:** T2
* **`.github/workflows/`:** T2

## If it goes wrong

* **The Garmin login fails.** Nothing depends on it yet, so no data is lost. The email names the job, and its logs say what Garmin answered, without the key. Replace the key, or fix the code and deploy again.
* **The Withings login fails.** This is the one that matters, because its token lasts three hours. Revert the pull request and approve `Deploy Auth Withings Service`. The saved Withings tokens are not touched by this work.
* **Reverting** brings back the Fitbit deployment as well. Do not approve that one.

## Critique

A fresh subagent, 2027-01-01. It found nothing that stops the work.

| Finding | How bad | What was done |
|---|---|---|
| The token check would accept a token with an empty first or last part | Medium | Fixed. All three parts are checked, with tests for each case. |
| The AC7 tests prove that the program fails, but not that no login starts | Medium | Fixed. A test now checks that a wrong provider registers no hosted service. |
| Resetting the exit code only after a test is not enough, because a Withings test can leave it at 1 | Medium | Fixed. New tests set it to 0 at the start as well. |
| T1 writes to `changes.md`, which is not in its Files list | Low | Not a problem. `check-spec-scope.sh` always allows that file. |

## Changes to this plan

None
