# Changes: Vitals readings that disappear

Plan: [plan.md](plan.md)

Issue: [#609](https://github.com/willvelida/biotrackr/issues/609)

## T1: Saving a day keeps the readings that are already saved for it

* **The plan was right that:** the second run replaces what the first one saved. This was reproduced against today's code before the fix, with the emulator in Podman:
  * End-to-end: 3 of 8 failed, which are the two AC1 tests and the AC2 test. The AC3 test passed.
  * Unit: 7 of 75 failed. They are the AC1 and AC2 cases, AC4 when the earlier weigh-in is fetched second, the empty first page, the corrected reading with the same `logId`, and the sort order.
  * The two AC5 checks passed, as the plan said they would.
* **Done:** saving a day keeps the weight and blood pressure readings already saved for it. A fetched reading with the same `logId` replaces the saved copy, the latest weigh-in is kept, and blood pressure is saved oldest first. An empty first page from Cosmos DB no longer makes a saved day look new.
* **Checks:**
  * End-to-end tests: 8 of 8 pass, on Windows on ARM with the `vnext-latest` emulator in Podman.
  * `bash scripts/verify.sh --contract Biotrackr.Vitals.Svc` passes, with 75 of 75 unit tests.
  * Line coverage of the service's own code is 98.4%.
  * `bash scripts/check-spec-scope.sh 0003` passes. No file changed in Vitals.Api, Mcp.Server or UI.
* **Not checked:** the end-to-end tests on the older `latest` emulator image, and the container image build. `PR Tests` runs both. Nothing has run against `dev`.
* **Different from the plan:**
  * One more unit test covers the sort when the clocks go back, because the plan asks for a comparison by instant and nothing else would prove it.
  * Coverage first read 37% on the owner's PC, and 34% on `main`. Old `Biotrackr.Weight.Svc` build files in the output folder were being counted. They are not in Git, so GitHub does not have them. The 98.4% leaves them out.
* **For the next task:** nothing

## T2: The `wearable-apis` skill no longer says that a save replaces the day

* **The plan was right that:** `SKILL.md:36` and task 4 in `evals.json` (lines 55 and 61) repeated the old warning.
* **Done:** all three now say that a save adds to the day.
* **Checks:** `pwsh scripts/run-skill-evals.ps1 -Skill wearable-apis -Mode check` passes. A search for "replaces" and "whole document" in the skill's folder finds nothing.
* **Not checked:** task 4 was not run against a model, because the plan asks only for the free check.
* **Different from the plan:** nothing
* **For the next task:** nothing
