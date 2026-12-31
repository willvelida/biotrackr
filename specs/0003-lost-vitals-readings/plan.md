# Plan: Vitals readings that disappear

Spec: [spec.md](spec.md)

## Approach

When the job saves a day, it first adds the readings that are already saved for that day to the ones it just fetched. The job already reads the saved day to reuse its ID, so this adds no database calls.

Choices made:

* **Combine on save, instead of fetching each local day in full.** Fetching a full day needs the owner's time zone before the first request, and Withings only gives it in the reply. Combining also makes it safe to fetch any part of any day again, which the later step to fill missed days needs.
* **A blood pressure reading is the same one if its `logId` matches.** That is the Withings group ID. The fetched copy wins, so a correction still arrives.
* **The weight with the later `time` wins, and the fetched one wins a tie.** Both belong to the same local date, and a weight stores no full timestamp.
* **Blood pressure readings are saved oldest first.** Today they are in whatever order Withings sent. A combined list needs an order, and the day page shows the list as it is stored, without sorting (`Vitals.razor:108`).

Checked on 2026-12-31: a made-up day read and written with Newtonsoft.Json and camel-case names, which is how the job's Cosmos DB client is set up, came back the same. That includes `timestamp` with its offset, and `logId`.

## Tasks

### T1: Saving a day keeps the readings that are already saved for it

* Files: `src/Biotrackr.Vitals.Svc/`
* Covers: AC1, AC2, AC3, AC4, AC5, AC6, AC7
* Do, in this order, because the new tests must be seen to fail:
  1. **Write the tests, and do not commit yet.** The git hooks run the unit tests, so they refuse a commit while one fails.
     * Add `Biotrackr.Vitals.Svc.IntegrationTests/E2E/VitalsWorkerTests.cs`, in the `Integration Tests` collection. Each test runs a real `VitalsWorker` twice with the fixture's `IVitalsService`, a mocked `IWithingsService` and a mocked `IHostApplicationLifetime`. Mock `IWithingsService` because the fixture registers no `SecretClient`, which the real one needs. Wait on `worker.ExecuteTask`, not a delay. Moq is already a package there.
     * Use the time zone `Australia/Sydney`, fixed dates, and a different date for each test, because the tests share one container. Then read the day back from Cosmos DB, and expect one document with these:

       | Test | First run | Second run | Expect |
       |---|---|---|---|
       | AC1 | a weight at 07:00 | blood pressure at 20:00 | both |
       | AC1 | blood pressure at 07:00 | a weight at 20:00 | both |
       | AC2 | blood pressure at 07:00 | blood pressure at 20:00 | both, oldest first, with the first `timestamp` unchanged |
       | AC3 | a weight and a blood pressure reading | the same fetch | one of each |

     * In both AC1 tests, also read the day after the first run, and expect null for the kind of reading that is not there yet. This covers AC6, because the existing null tests use a mocked service and never reach the save.
     * In `VitalsServiceShould.cs`, add unit tests for the AC1 and AC2 cases, for AC4 with the two weigh-ins in each order, and for a fetched reading that replaces a saved one with the same `logId`.
     * For AC5, add a check to `UpsertVitalsDocument_ShouldThrowExceptionWhenFails` that the repository's `UpsertVitalsDocument` is never called. In `VitalsWorkerShould.cs`, add a test that `Environment.ExitCode` is 1 when `IVitalsService.UpsertVitalsDocument` throws. Only a failed fetch is tested today (line 616). Both pass before the change too, because this behaviour must stay.
     * In `CosmosRepositoryShould.cs`, add a test that `GetVitalsDocumentByDate` still finds the day when the first page of results is empty.
     * Run them all against today's code, and record in `changes.md` which ones failed. Expect the AC1 and AC2 tests to fail in both places, and these unit tests: AC4 when the earlier weigh-in is fetched second, and the empty first page.
     * The end-to-end tests need the Cosmos DB emulator. Podman can run it, on ARM as well:

       ```powershell
       podman run --detach --name biotrackr-cosmos --publish 127.0.0.1:8081:8081 --publish 127.0.0.1:8080:8080 mcr.microsoft.com/cosmosdb/linux/azure-cosmos-emulator:vnext-latest --protocol https --enable-explorer false --enable-telemetry false
       # wait until http://localhost:8080/ready answers with 200, then, in the IntegrationTests folder:
       dotnet test --filter "FullyQualifiedName~E2E" -- RunConfiguration.TreatNoTestsAsError=true
       podman rm -f biotrackr-cosmos
       ```

       The four existing tests passed this way on 2026-12-31. `pr-tests.yml` uses the older `latest` image, so its result is the one that counts. Where no emulator can run, such as in the cloud agent, push the end-to-end tests on their own in a draft pull request, and let `PR Tests` show the failure.
  2. **Make the fix.**
     * In `Services/VitalsService.cs`, where an existing document is found (line 24), combine its readings into `vitalsDocument` before it is saved, using the rules under Approach. Keep every saved blood pressure reading whose `logId` is not in the fetch. If neither side has any, leave the list null, not empty. If only one side has a weight, keep that one.
     * Sort the blood pressure list for a new day as well, so that there is one rule. Compare `Timestamp` as a `DateTimeOffset`, not as text, because the offset changes when daylight saving does.
     * In `Repositories/CosmosRepository.cs:36`, change `if (iterator.HasMoreResults)` to a loop that stops at the first document. Cosmos DB can return an empty page with more to come. The job would then think the day is new, and save a second document for it.
     * Leave `VitalsWorker.cs`, the models and the fetch dates alone.
     * In `AGENTS.md`, replace lines 9, 10 and 12. Say that a save adds to the day and never removes a reading, how repeats and the day's weight are decided, that one local day is still read in two runs, and that a reading deleted in Withings stays. Keep the advice to test date changes far from UTC. Leave line 11, which is about late readings and is still true.
* Check:
  * Before the fix, the only end-to-end tests that fail are the ones for AC1 and AC2. The AC3 test passes, because today's code replaces the day.
  * After the fix, every end-to-end test passes, here and in the `E2E (Biotrackr.Vitals.Svc)` job of `PR Tests`. So does `bash scripts/verify.sh --contract Biotrackr.Vitals.Svc`.
  * `git diff --stat origin/main` lists nothing in Vitals.Api, Mcp.Server or UI.
* Needs: nothing

### T2: The `wearable-apis` skill no longer says that a save replaces the day

* Files: `.github/skills/wearable-apis/SKILL.md`, `.github/skills/wearable-apis/evals/evals.json`
* Covers: AC7, for the one other place that repeats the old warning
* Do:
  * In `SKILL.md:36`, keep the first sentence about `lastupdate`. Replace the warning with what is true now: a Vitals save adds to the day, so fetching part of a day is safe.
  * In `evals.json`, task 4, change the end of `expected_output` (line 55) and the assertion on line 61 to match.
* Check: `pwsh scripts/run-skill-evals.ps1 -Skill wearable-apis -Mode check` passes. A search for `replaces` in both files finds nothing about saving a day.
* Needs: T1, in the same pull request

## Order and deployment

One pull request holds both tasks. Merging it starts one deployment, `Deploy Vitals Service`, which waits for the owner. T2 deploys nothing.

Nothing else has to change at the same time, because the stored fields and the API stay the same.

The job is paused. The owner found on 2026-12-23 that deploying Vitals.Svc while it is paused does not start it again ([run 51260420555](https://github.com/willvelida/biotrackr/actions/runs/51260420555)). The Bicep still sets a schedule, so **after the deployment, the owner checks in the portal that the job is still paused.**

**Deploy this before resuming the job.** After it is resumed, look at a day that has both a morning and an evening reading, once two runs have passed.

Filling the days missed while the job was paused is not part of this. Resuming the job does not fill them, because it looks back one day.

## Hard limits

None. No stored field, partition key, container or API route changes, and nothing in `infra/` or `.github/workflows/`.

## If it goes wrong

* **A day looks wrong:** pause the job, revert the pull request, and approve the deployment. Reverting brings the old fault back, so check in the portal that the job is still paused afterwards, and keep it that way until there is a new fix.
* **A day was damaged:** Withings still has the readings. Fetching that day again adds back what is missing, but does not remove anything wrong. That needs a change by hand in Cosmos DB, which only the owner makes.

What this leaves as it is:

* **Two runs at the same moment** could still overwrite each other, because each reads the day and then writes it. The job is scheduled once a day and runs one copy, so this needs someone to start it by hand during the 01:05 UTC run.
* **The hour that repeats when daylight saving ends.** A weight is stored without its offset, so two weigh-ins in that hour cannot be put in order once one is saved. A normal run fetches both together and compares their full timestamps, so this only matters when that day is fetched again later. Fixing it means adding a stored field, which is a hard limit.
* **Fields that the job does not know** are dropped when a day is saved again, as they are today. The job looks back one day, so this only matters when older days are filled. The spec for that step must check the older weights first.

## Critique

A fresh subagent, 2026-12-31

| Finding | How bad | What was done |
|---|---|---|
| The Bicep sets a schedule, so a deployment or a rollback could resume the paused job | High | Partly right. The owner has seen a deployment leave this job paused, but the plan gave no proof. It now does, and the owner checks after each deployment. |
| Comparing weights by local time picks the wrong one in the hour that repeats when daylight saving ends | Medium | Right, but a normal run is not affected. Recorded under "If it goes wrong", because fixing it needs a new stored field. |
| No test proves that a missing kind of reading is still saved as null | Medium | Fixed. Both AC1 tests now check it after the first run. |
| T1 writes to `changes.md`, which is not in its Files list | Low | Not a problem. `check-spec-scope.sh:182` always allows that file. |

Changed after the critique, on 2026-12-31: the emulator turned out to work in Podman, so T1 now shows the failing tests locally instead of in a draft pull request. The fix itself did not change.

## Changes to this plan

None
