# Changes: Garmin sign-in

Plan: [plan.md](plan.md)

Issue: [#612](https://github.com/willvelida/biotrackr/issues/612)

## T1: Auth.Svc can sign in to Garmin, and a wrong provider fails

* **The plan was right that:** nothing in Auth.Svc mentioned Garmin, and a wrong provider started the Fitbit login. Before the change, the real program was run with no `provider` and with `garmni`, and a Key Vault address that leads nowhere. Both times it tried the Fitbit login, failed, and exited with 0.
* **Done:**
  * With `provider` set to `garmin`, the job exchanges the key in `GarminApiKey` for a token, checks it, and saves it as `GarminAccessToken`. It writes no other secret, and logs when the token runs out.
  * If Garmin refuses the key, or the answer is not a token that can be used, nothing is saved and the job exits with 1.
  * A missing or misspelled `provider` starts no login. The program says which setting is wrong and exits with 1.
* **Checks:**
  * `bash scripts/verify.sh --contract Biotrackr.Auth.Svc` passes, with 73 unit tests and 13 contract tests.
  * The end-to-end tests pass, 15 of 15. They use a fake Key Vault and a fake Garmin.
  * Line coverage of the unit tests is 93.3%.
  * No file with Withings in its name changed (AC8), and its tests pass. The real program still starts the Withings login.
  * The code was broken in six ways to see the tests fail, then put back:

    | Broken on purpose | Tests that failed |
    |---|---|
    | No token check | All 16 AC3 cases, one more unit test and one end-to-end test |
    | No status check | 3 unit tests and one end-to-end test |
    | Garmin's answer put in the error message | The end-to-end test that reads the logs (AC6) |
    | The program returns 0 | All 3 tests of the program |
    | A wrong provider starts the Fitbit login | 2 tests of the program and 2 of the registration (AC7) |
    | The worker does not set the exit code | 2 unit tests and 2 end-to-end tests |

  * `bash scripts/check-spec-scope.sh 0004` passes.
* **Not checked:** the real Garmin, which T5 covers. The container image build, which `PR Tests` runs.
* **Different from the plan:**
  * The tests of the real program give it a Key Vault address that leads nowhere. Without one, the old program crashed before it started a login, and that also gives an error code, so the tests could have passed for the wrong reason.
  * An empty key fails before anything is sent to Garmin.
  * The login takes the time from `TimeProvider`, as the activity and food jobs do.
* **For the next task:** `AGENTS.md` in Auth.Svc still says that a wrong provider starts the Fitbit login. T3 corrects it.

## T2: The Garmin login is deployed in place of the Fitbit one, and a failure sends an email

* **The plan was right that:** the Fitbit login had its own Bicep folder and workflow, and the alert list in `infra/core/main.bicep` named five jobs. Compiled before the change, none of the five was a Garmin job.
* **Done:**
  * The Bicep folder and the workflow are renamed, and now deploy `biotrackr-auth-garmin-svc-dev` with `provider` set to `garmin`. The schedule, the image name and the pinned versions are the same.
  * The alert watches the Garmin login as well, so a failed run sends an email.
* **Checks:**
  * `az bicep build` and `az bicep build-params` succeed for `infra/apps/auth-garmin-service/` and `infra/core/`.
  * The compiled Garmin template runs at `0 */6 * * *` (AC4).
  * The compiled core template names six jobs (AC5). With the `dev` parameters filled in, each one matches the name in a `main.dev.bicepparam`.
  * `git grep -i fitbit -- infra .github/workflows` prints nothing.
  * The workflow is the same as the Withings one, apart from the name. All the paths in it exist.
  * `bash scripts/check-spec-scope.sh 0004` passes.
* **Not checked:** the workflow with `zizmor`, which is not installed here. The pull request runs it. The `what-if` preview runs after the merge, and T5 proves the schedule and the email in `dev`.
* **Different from the plan:** nothing
* **For the next task:** `fitbit` is still an accepted `provider` in Auth.Svc until T3, but nothing deploys it any more.

## T3: No Fitbit code is left in Auth.Svc

* **The plan was right that:** the Fitbit login was `AuthWorker`, `RefreshTokenService` and their interface and model, and that the contract tests were built on it. Before the change, 12 files in Auth.Svc mentioned Fitbit.
* **Done:**
  * The Fitbit login and its tests are deleted. `fitbit` is now a wrong `provider` like any other: the real program says so and exits with 1.
  * The contract tests use the Garmin login, through the same method as `Program.cs`.
  * `AGENTS.md` and the integration tests' `README.md` describe the two logins that are left.
* **Checks:**
  * `git grep -i fitbit -- src/Biotrackr.Auth.Svc infra .github/workflows` prints nothing (AC9).
  * `bash scripts/verify.sh --contract Biotrackr.Auth.Svc` passes, with 55 unit tests and 13 contract tests. The end-to-end tests pass, 8 of 8. There are fewer than after T1 because the Fitbit ones are gone.
  * No file with Withings in its name changed since `main`, and its tests pass (AC8). The real program still starts the Withings login.
  * Line coverage of the unit tests is 93.3%.
  * `bash scripts/check-spec-scope.sh 0004` passes.
* **Not checked:** the container image build, which `PR Tests` runs
* **Different from the plan:**
  * `MockHttpMessageHandlerBuilder.cs` is deleted, not trimmed. No test used any of it, before or after this change.
  * The AutoFixture package is removed from the integration tests, because only the Fitbit tests used it. The unit tests still do.
* **For the next task:** nothing

## T4: The documents describe the Garmin login

* **The plan was right that:** every passage it named still described the Fitbit login. A search for other descriptions of sign-in in the README, `docs/` and the `wearable-apis` skill found one more, `docs/product.md:33`, which is in a file the task lists.
* **Done:** the README, the architecture, product and security pages, and the Garmin notes for Copilot describe the Garmin and Withings logins. They say that the owner replaces the Garmin key every 180 days, and that no job uses the Garmin token yet. The sentences that name Fitbit as the source of activity, sleep and food are unchanged.
* **Checks:**
  * `git grep -n -i "auth.fitbit" -- README.md docs`, without the decision records and the diagram, prints nothing.
  * `pwsh scripts/run-skill-evals.ps1 -Skill wearable-apis -Mode check` passes.
  * `pwsh scripts/check-ai-bom-safety.ps1` passes.
  * The schedules in the text match the Bicep, and the new link to Garmin's client works.
  * `bash scripts/check-spec-scope.sh 0004` passes.
* **Not checked:** the README's new badge, which shows no status until the Garmin workflow has run on `main`
* **Different from the plan:** the README's coverage and test numbers are updated for both Auth rows, because they are the same project.
* **For the next task:**
  * T5 is for the owner, after the merge and the deployments.
  * Task 1 in `.github/skills/wearable-apis/evals/evals.json` still asks about "the Fitbit refresh worker in Auth.Svc", which is gone. The plan does not list that file, so it is unchanged.
  * `fitbit-to-garmin.md:60` still asks which shape to store. The owner has decided that, and it is in [research.md](research.md). Part 2 can correct it.

## Review: A redirect can turn a non-success status into success

* **The plan was right that:** T1 requires the original status to be 2xx. Before the fix, the new contract test found automatic redirects enabled. An in-memory 302 followed by 200 returned 200.
* **Done:** Only the Garmin client stops at the first redirect. The worker rejects a 302 even with a usable token, writes nothing and exits with 1.
* **Checks:** `bash scripts/verify.sh --contract Biotrackr.Auth.Svc` passed. All 14 contract tests passed. Replaying the two responses through the registered client consumed only the 302. No Withings file changed.
* **Not checked:** No live provider calls. T5 covers the real login.
* **Different from the plan:** Nothing.
* **For the next task:** Nothing.

## Review: Reading a failed response can hide the refusal status

* **The plan was right that:** T1 requires checking the status before reading the body. The new end-to-end test failed because the client tried to read an interrupted 401 body.
* **Done:** The service checks the response headers first and reads the body only on success. The worker reports 401 without reading the interrupted body, writes nothing and exits with 1.
* **Checks:** `dotnet test --no-build --filter "FullyQualifiedName~E2E" -- RunConfiguration.TreatNoTestsAsError=true` passed 10 of 10. The unit coverage run passed 55 of 55 and covered 182 of 196 lines (92.85% reported). `bash scripts/check-spec-scope.sh 0004` passed.
* **Not checked:** The pull request covers the container build and scan. The owner runs T5 after deployment.
* **Different from the plan:** Updated both Auth badges in the README to reflect the new test count and coverage.
* **For the next task:** Review both fixes in a fresh session before merging.

## Review of #613: A stalled answer could hang the login

* **The plan was right that:** AC3 needs a login that cannot finish to exit with 1. Copilot's review found that the fix above, which reads the status first, also ends the HTTP timeouts once the headers arrive. A new test with a 200 and a body that never comes hung before this change.
* **Done:** the body has its own limit of 30 seconds. After that the login says that Garmin accepted the key but its answer did not arrive, saves nothing and exits with 1. Before, it would have hung until Azure stopped the job after 10 minutes.
* **Checks:** `bash scripts/verify.sh --contract Biotrackr.Auth.Svc` passes, with 56 unit tests and 14 contract tests. The end-to-end tests pass, 10 of 10. Line coverage of the unit tests is 93.2%. `bash scripts/check-spec-scope.sh 0004` passes.
* **Not checked:** a stall with the real Garmin. The test uses a made-up body.
* **Different from the plan:** the README's coverage badge for both Auth rows is updated.
* **For the next task:** look at this fix in the same fresh session as the two above.

## T5: The real login, its token and the email are proven in `dev`

* **The plan was right that:** before the first run, `GarminAccessToken` did not exist and the new job had never run.
* **Done:** all three deployments succeeded. The owner asked the agent to run these steps on 2027-01-01. Times are in UTC.

  | Step | Time | Result |
  |---|---|---|
  | The login, started by hand | 02:33:56 to 02:34:37 | Succeeded |
  | New version of `GarminAccessToken` | 02:34:29 | Saved, the first one |
  | Expiry time in the log | 02:34:30 | 2027-01-02 02:34:29, which is 24 hours after the token was saved (AC4) |
  | One read-only request with the saved token | 02:35:08 | Status 200 (AC10) |
  | One run with `provider` set to `not-a-provider` | 02:35:36 | Failed. The log names the setting and both allowed values |
  | The failure alert | 02:39:12 | Fired once, for `biotrackr-auth-garmin-svc-dev` |
  | `GarminAccessToken` after the failed run | after 02:36 | No newer version |
  | The failure email | confirmed by 02:48 | The owner received it (AC5) |
  | The Withings login on the new image, started by the owner | 02:46:57 | Succeeded |
  | The job `biotrackr-auth-fitbit-svc-dev` | 02:49 | Deleted |
  | The secrets `RefreshToken`, `FitbitCredentials` and `AccessToken` | 02:50 | Deleted. They can be recovered until 2027-01-08 |

* **Checks:** the job's own `provider` is still `garmin`. The temporary file with the job's template was deleted.
* **Not checked:** a scheduled run of either login on the new image. The next are Withings at 04:00 and Garmin at 06:00. A failure of either sends an email.
* **Different from the plan:** the owner asked the agent to run the steps and the deletions, and confirmed the deletions first. The token was never shown, and only the status of Garmin's answer was kept.
* **For the next task:** nothing
