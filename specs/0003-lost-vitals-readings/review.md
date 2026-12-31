# Review: Vitals readings that disappear

**Verdict:** Pass, 2026-12-31

All seven acceptance checks are proven, and nothing is outside the plan. The tests for AC1 and AC2 fail on the original code and pass with the fix.

This covers commit `387153d` in [#610](https://github.com/willvelida/biotrackr/pull/610), compared with the spec and plan on `origin/main`. The reviewing session did not write the code.

## Acceptance checks

The end-to-end tests ran on the `vnext-latest` emulator in Podman, and passed 8 of 8. The unit tests passed 75 of 75. "Original code" means `VitalsService.cs` and `CosmosRepository.cs` from `origin/main`, with the new tests. For AC3 to AC5, a fault was put into a throwaway copy to see if a test caught it.

| ID | Result | Proof |
|---|---|---|
| AC1 | Proven | Both end-to-end tests, one for each order, pass. Both fail on the original code. |
| AC2 | Proven | The end-to-end test passes, with both readings oldest first and the first one unchanged. It fails on the original code. |
| AC3 | Proven | The end-to-end test that runs the same fetch twice passes. With the `logId` check removed, it fails. |
| AC4 | Proven | The unit test passes for both orders. On the original code it fails when the earlier weigh-in is fetched second. With the comparison reversed, both orders fail. |
| AC5 | Proven | Two unit tests cover the two halves. `UpsertVitalsDocument_ShouldThrowExceptionWhenFails` fails if a read error is ignored. `ExecuteAsync_ShouldSetExitCodeToOne_WhenUpsertVitalsDocumentThrows` fails if the exit code is not set. |
| AC6 | Proven | All Vitals.Svc tests pass, and no model changed. The end-to-end tests expect one document for each day, and null for the kind of reading that is missing. `git diff --stat origin/main` lists nothing in Vitals.Api, Mcp.Server, UI, `infra/` or `.github/workflows/`. |
| AC7 | Proven | `AGENTS.md` now says that a save adds to the day and never removes a reading. The `wearable-apis` skill says the same, and a search of the guidance and docs found no other copy of the old warning. |

## Findings

No findings.

## Outside the plan

`scope: OK. All 10 changed files are inside specs/0003-lost-vitals-readings/plan.md on origin/main.`

## Other checks

* `bash scripts/verify.sh --contract Biotrackr.Vitals.Svc`: OK
* `pwsh scripts/run-skill-evals.ps1 -Skill wearable-apis -Mode check`: OK
* Line coverage from a clean checkout: 98.4%
* `PR tests` is green on `387153d`. Its end-to-end job passed 8 of 8 on the older `latest` emulator image, and the container image built.

## Not checked

* **Nothing has run against `dev` or real Withings data.** After the deployment, the owner checks that the job is still paused. Once it is resumed and has run twice, the owner looks at a day with a morning and an evening reading.
* **Task 4 of the `wearable-apis` skill was not run against a model.** The plan asks only for the free check.
