# Plan: Garmin sign-in

Spec: [spec.md](spec.md)

## Approach

Auth.Svc gets a Garmin worker beside the Withings one. Every six hours it reads the owner's key from Key Vault, exchanges it with Garmin, checks that the answer is a token, and saves it. Then the Fitbit deployment is swapped for a Garmin one, and the Fitbit code is removed.

Choices made:

* **One pull request for the four tasks that change files.** Fitbit's login can only fail, so there is nothing to gain from running both. Each merge that touches Auth.Svc also deploys the Withings login, so one pull request deploys it once.
* **Every six hours, as now.** A token lasts 24 hours. After one failed run, the next starts with about 12 hours left, and after two, about six. After three there is nothing to spare, and a token also ends when its key does. The run at 00:00 UTC is an hour before the first daily job, at 01:00 UTC.
* **The token is checked before it is saved.** Garmin answers with plain text, so a web page or an error message could otherwise be saved over a good token.
* **The provider is checked in one method that `Program.cs` and the tests both use.** Today the test fixtures copy the registration by hand, so they cannot catch a mistake in `Program.cs`.

Checked on 2027-01-01:

* The unit, contract and end-to-end tests of Auth.Svc pass on `main` at `e207bbb`.
* In a throwaway .NET 10 program with `Microsoft.Extensions.Hosting` 10.0.3, a missing or misspelled `provider` exited with 1, using the steps in T1.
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
    * Check the status before reading the answer. Anything outside 200 to 299 is a failure, even if the answer looks like a token.
    * The answer is the token as plain text, not JSON. Remove the spaces around it.
    * Accept it only if it has exactly three parts separated by dots, and none is empty. All three must be valid base64url, and the first two must hold JSON objects. The second must have a number called `exp` that is a time in the future. Do not check the signature. .NET 10 can decode base64url without a new package (`System.Buffers.Text.Base64Url`).
    * Save it as `GarminAccessToken`. Write no other secret.
    * An error message may contain the status code, but never the key, the token or the body of the answer. `WithingsRefreshTokenService.cs:92` puts the body in its error, so do not copy that part.
  * **Worker.** Add `GarminAuthWorker`, following `WithingsAuthWorker.cs`, including `Environment.ExitCode = 1` when it catches an error. Log when the new token runs out.
  * **Provider.** Add an extension method that registers the login for a provider: `garmin`, `withings`, and `fitbit` until T3. Ignore case. For anything else, or nothing, throw an `InvalidOperationException` that names the setting and the allowed values. Use `AddStandardResilienceHandler()` for Garmin, as for the others.
  * **`Program.cs`.** Call that method first inside `ConfigureServices`, before the Key Vault address is read. Catch its exception around `Build()`, write the message to the error output, set `Environment.ExitCode = 1` and return. **Do not make the program return a number.** A returned 0 replaces the exit code that a worker has set, so every failed run would look like a success again.
  * **Tests that share the exit code.** `Environment.ExitCode` belongs to the whole test process, and `WithingsAuthWorkerShould.cs` already checks it. xUnit runs test classes at the same time, so Garmin tests could make the Withings ones fail now and then. Add a new file to the unit test project with `[assembly: CollectionBehavior(DisableTestParallelization = true)]`. Every new test that reads or changes the exit code sets it to 0 at the start, and again in a `finally`. The start matters, because `WithingsAuthWorkerShould.cs` can leave it at 1.
  * **Unit tests.** Use made-up tokens that are built in the test. Cover:
    * the request itself: the method, the full address, the `Authorization` header with the key trimmed, and no body. Capture it as `WithingsRefreshTokenServiceShould.cs:66` does (AC1)
    * a good token is saved, and the full list of secrets written is only `GarminAccessToken` (AC1, AC2)
    * 401, 403 and 500, with one of them answering with a token that is otherwise good. Also an empty answer, a web page, JSON, a token with an empty first or last part, one whose first part is not JSON, one with no `exp`, and one that has run out. Each throws, and nothing is saved (AC3)
    * the worker sets the exit code to 1 when the request fails and when the save fails, and leaves it at 0 after a good run (AC3)
    * the provider method throws for a missing and for a misspelled provider, and registers no hosted service (AC7)
    * the real program exits with 1, with no provider and with `--provider=garmni` (AC7). Start `dotnet Biotrackr.Auth.Svc.dll` as a separate process from the test's own output folder, where the build already puts it. Remove `provider` from the environment it is given, wait at most 30 seconds, and read the exit code of that process. Calling the program inside the test is not enough, because it would miss a returned 0
    * the program returns nothing: `typeof(GarminAuthWorker).Assembly.EntryPoint.ReturnType` is `void`. This catches the mistake above for a worker that fails, which the test before it cannot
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
  * The compiled Garmin template has `0 */6 * * *` (AC4). The compiled core template lists six job names, and one ends in `-auth-garmin-svc-`, followed by the environment.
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

### T5: The real login, its token and the email are proven in `dev`

* Files: `specs/0004-garmin-sign-in/changes.md`
* Covers: AC4, AC5, AC10
* Do: this needs Azure, so **the owner runs it** after deploying. An agent only writes the result down. Never record a key, a token, or anything Garmin sends back.
  1. Start the Garmin login by hand. Check that the run succeeds, that `GarminAccessToken` has a new version, and that the log gives an expiry time about 24 hours away (AC4). If it is much sooner, the key is about to run out.
  2. Send one read-only request with the saved token, and keep only the status. 200 means that Garmin accepts it (AC10). This does not show the token or the answer:

     ```powershell
     $token = az keyvault secret show --vault-name kv-biotrackr-dev --name GarminAccessToken --query value --output tsv
     (Invoke-WebRequest -Uri 'https://personal.connectapi.garmin.com/userprofile-service/userprofile/settings' -Headers @{ Authorization = "Bearer $token" } -SkipHttpErrorCheck).StatusCode
     Remove-Variable token
     ```

  3. Make one run fail on purpose (AC5). Save the Garmin job's template to a file outside the repository, because it holds a connection string: `az containerapp job show --query properties.template --output yaml`. Change `provider` to `not-a-provider`, and start the job once with `az containerapp job start --yaml`. This does not change the job itself. The run stops before it reads Key Vault or contacts Garmin. Delete the file afterwards.
  4. Check that Azure shows that run as failed, that one email arrives and names `biotrackr-auth-garmin-svc-dev`, and that `GarminAccessToken` has no newer version than the one from step 1.
* Check: `changes.md` has the time and result of each step, and the status from step 2.
* Needs: T1 to T4, merged and deployed

## Order and deployment

One pull request holds T1 to T4. T5 follows in a small one of its own. Both descriptions include `Spec: 0004`.

**Before merging, the owner:**

1. Creates a 180-day key in Garmin Connect and saves it in Key Vault as `GarminApiKey`. Without it, every run fails and sends an email.
2. Checks which image the Withings login runs, in case it has to go back. On 2027-01-01 it was `biotrackr-auth-svc`, tagged with the full hash of commit `86e5444`. That is the merge of #600, the last successful deployment. If this command shows another one, because Auth.Svc was deployed again since, use that one in the rollback instead:

   ```powershell
   az containerapp job show --name biotrackr-auth-withings-svc-dev --resource-group <resource group> --query "properties.template.containers[0].image" --output tsv
   ```

Merging starts three deployments, and each waits for the owner:

| Deployment | What it does | Order |
|---|---|---|
| `Deploy Core Biotrackr Infrastructure` | Adds the Garmin login to the alert | First, so that the first run is watched |
| `Deploy Auth Garmin Service` | Creates the new job | Second |
| `Deploy Auth Withings Service` | Deploys the Withings login again, with no change in behaviour | Last, just after a scheduled Withings run has succeeded. That leaves the most time to go back |

**After deploying, the owner:**

1. Checks that the next Withings run succeeds. It runs every two hours.
2. Does T5.
3. Deletes the job `biotrackr-auth-fitbit-svc-dev`. Nothing in the repository removes it.
4. Deletes the secrets `RefreshToken`, `FitbitCredentials` and `AccessToken`. The activity, sleep and food jobs still ask for `AccessToken`, so their error changes, but they fail today as well.
5. Closes #235 with a link to the spec.

**When the key is replaced,** the owner saves the new one as `GarminApiKey`, starts the login by hand, and checks that the log gives an expiry time about 24 hours away.

## Hard limits

* **Key Vault references:** T1 adds `GarminApiKey` and `GarminAccessToken`. T3 removes the three Fitbit ones. The identity and its permissions do not change.
* **`infra/`:** T2
* **`.github/workflows/`:** T2

## If it goes wrong

* **The Withings login fails.** Deal with this first. Its token lasts three hours and is renewed every two, so about an hour is left after the first failed run. Do not wait for a new build:
  1. Put back the image that was checked before the merge, and start the job once. Avoid the start of an even hour in UTC, when the scheduled run could overlap. Run this inside the repository, because Git fills in the full tag. The registry is the first part of the image that the command before the merge showed:

     ```powershell
     az containerapp job update --name biotrackr-auth-withings-svc-dev --resource-group <resource group> --image "<registry>/biotrackr-auth-svc:$(git rev-parse 86e5444)"
     az containerapp job start --name biotrackr-auth-withings-svc-dev --resource-group <resource group>
     ```

     Old images stay in the registry. Nothing in the repository deletes them.
  2. Check that the run succeeds.
  3. Then revert the pull request, so that the next deployment does not bring the fault back.
* **The Garmin login fails.** Nothing depends on it yet, so no data is lost. The email names the job, and its logs give the status that Garmin answered with. Replace the key, or fix the code and deploy again.
* **The Garmin login has to be removed.** Do it in this order, because reverting takes the job off the alert list but does not stop it:
  1. Delete the job `biotrackr-auth-garmin-svc-dev`, and check that it is gone.
  2. Revert the pull request, and approve the core and Withings deployments.
  3. Do not approve `Deploy Auth Fitbit Service`, which the revert brings back.

  If the Garmin job is kept, keep its name in `jobNames` as well.

## Critique

A fresh subagent, 2027-01-01. It found nothing that stops the work.

| Finding | How bad | What was done |
|---|---|---|
| The token check would accept a token with an empty first or last part | Medium | Fixed. All three parts are checked, with tests for each case. |
| The AC7 tests prove that the program fails, but not that no login starts | Medium | Fixed. A test now checks that a wrong provider registers no hosted service. |
| Resetting the exit code only after a test is not enough, because a Withings test can leave it at 1 | Medium | Fixed. New tests set it to 0 at the start as well. |
| T1 writes to `changes.md`, which is not in its Files list | Low | Not a problem. `check-spec-scope.sh` always allows that file. |

Copilot's review of #611, 2027-01-01. All nine comments were right.

| Finding | How bad | What was done |
|---|---|---|
| A failed answer that looks like a token could be saved | Medium | Fixed. The status is checked first, with a test. |
| No test checks the request that is sent to Garmin | Medium | Fixed. A test checks the method, address, header and body. |
| The exit code test would miss a program that returns 0 | Medium | Fixed. It now runs the program as a separate process, and a second test checks that the program returns nothing. |
| Going back to a working Withings login would wait for a build | Medium | Fixed. The owner writes down the current image first, and can put it back directly. |
| Reverting would leave the Garmin job running with no alert | Medium | Fixed. The job is deleted before the revert. |
| Three failed runs, or a 12-hour schedule, leave no time before the token ends | Medium | Fixed. AC4 now asks for six hours, and the plan no longer says that three can fail. |
| The alert list does not prove that an email arrives | Medium | Fixed. AC5 and T5 now include a run that fails on purpose. |
| A saved token does not prove that Garmin accepts it | Medium | Fixed. AC10 and T5 now include one read-only request. |
| The sleep fields in the research were not Garmin's full names | Low | Fixed |

While fixing these, AC10 was found to have no task. T5 covers it.

## Changes to this plan

None
