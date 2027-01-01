---
description: Acceptance review of the Garmin activity job, API and migration for spec 0005.
---

# Review: activity data from Garmin

**Verdict:** Fix, 2027-01-01

At `ee8b066`, a repeat run can replace a complete day with fewer workouts and
report success. The two earlier API findings are resolved. The job still needs
its Cosmos tests and the owner checks in `dev`.

## Acceptance checks

| ID   | Result     | Proof                                                                           |
|------|------------|---------------------------------------------------------------------------------|
| AC1  | Failed     | The full fixture matched exactly, but one null local time lost a workout below. |
| AC2  | Not proven | The two-run replacement test needs the Cosmos emulator or PR tests for the job. |
| AC3  | Proven     | Unit tests checked seven days, the first-day limit and no write for empty days. |
| AC4  | Proven     | Six API E2E cases compared all three fields on every route for both providers.  |
| AC5  | Proven     | Legacy JSON, ID boundaries and the UI, MCP and report checks passed below.      |
| AC6  | Proven     | API E2E saved the older day last and returned the newer date first.             |
| AC7  | Not proven | T3 records 22 checks and 3,541 verified days. The converter is no longer there. |
| AC8  | Proven     | T3 records the one-day comparison and the owner's reply, "Convert the rest".    |
| AC9  | Proven     | T3 records 3,540 converted, 1 skipped, 0 failed and 0 missing providers.        |
| AC10 | Proven     | Garmin and DB faults gave exit 1, later days saved and the alert lists the job. |
| AC11 | Not proven | T6 has no backfill totals or owner confirmation from the dashboard yet.         |
| AC12 | Proven     | Trace capture checked success and three failures for token and data markers.    |
| AC13 | Proven     | `git grep -i "api.fitbit.com" -- src/Biotrackr.Activity.Svc` found no matches.  |

`bash scripts/verify.sh --contract` printed `verify: OK` for both services.
Activity.Svc passed 41 unit and 11 contract tests, with 99.49% line coverage.
Activity.Api passed 93 unit and 18 contract tests, with 75.89% line coverage.
Both exceed 70%.

The API tree matches `fe7c7a7`. Its [E2E run](https://github.com/willvelida/biotrackr/actions/runs/53098519343/job/164425957515)
passed 25 tests with none skipped. All three routes now check the complete
legacy Garmin response and the null keys on unconverted Fitbit days. Large
workout type IDs no longer wrap. In `dotnet fsi`, I passed each handler's
returned item for both fixtures to the UI model and, in an `items` array,
to MCP. The UI, MCP and `MetricExtractor` agreed on steps in all six cases.
MCP also retained the workout counts.

For AC8 and AC9, [the T3 record](changes.md#t3-every-saved-fitbit-day-has-the-new-fields)
is the evidence the spec asks for. It reports no repeated dates or overlap.
The first day accounts for the one skip. I confirmed the owner's approval in
the original conversation. These are historical results, not a new database scan.

`az bicep build` and `az bicep build-params` succeeded for core and the activity
job. The templates set the first day to `2026-11-23`, the lookback to 7 and
the timeout to 1,800 seconds. The seven alert names include the activity job
and match its `dev` naming pattern. The `wearable-apis` skill check and
`check-ai-bom-safety.ps1` passed.

## Findings

### High: a missing local time silently drops a workout on a repeat save

* Where: [ActivityWorker.cs](../../src/Biotrackr.Activity.Svc/Biotrackr.Activity.Svc/Workers/ActivityWorker.cs), lines 57, 58, 68 and 78, and [CosmosRepository.cs](../../src/Biotrackr.Activity.Svc/Biotrackr.Activity.Svc/Repositories/CosmosRepository.cs), line 43.
* What happens: the worker groups workouts by the text before the first space in `startTimeLocal`. A null value gets a null key, which no date in the loop reads. A valid daily summary still triggers a whole-document upsert. In `dotnet fsi` I ran the real worker through `JobRun` with the two-workout fixture, then changed only the first workout's `startTimeLocal` to null. The first write contained two workouts and the second contained one under the same ID. Both runs exited 0 and logged one saved day and zero failures. This was a synthetic test, not an observed Garmin incident.
* What would settle it: a workout that cannot be placed on a day must not silently disappear. Test a repeat run with one unassignable workout. If the job cannot establish the correct day, it must preserve the existing data and signal failure, as it does for an unreadable workout list. Keep the valid near-midnight case passing.

## Outside the plan

`bash scripts/check-spec-scope.sh 0005` printed `scope: OK. All 57 changed files are inside specs/0005-garmin-activity/plan.md on origin/main.`

The branch includes the T3 record rather than deferring it to the follow-up
PR. The [change log](changes.md) also notes the telemetry package update and
the entry-point coverage exclusion. The stored shape, Key Vault reference and
infrastructure changes are the three owner sign-off items in the [plan](plan.md#hard-limits).
[AI-TRANSPARENCY.md](../../AI-TRANSPARENCY.md) still names only Fitbit and
Withings at lines 38, 90 and 193. It is outside T5's approved files.

## Not checked

* No local Cosmos emulator was listening and no CI run matched `ee8b066`. `PR tests` must run the three Activity.Svc E2E cases, including replacement and preservation of an existing day, and build and scan the image.
* The temporary T3 converter and original fingerprints were deleted as planned. I could not rerun its fixture comparison, repeat conversion or full-document verification for AC7. The API tests exercise the result, not the conversion.
* I did not run an Azure preview, deploy, contact Garmin or write to `dev`. [T6](plan.md#t6-new-days-are-proven-in-dev) still needs the deployed alert name, backfill counts and the owner's Fitbit, Garmin, week and chat checks. AC10 above covers the tests and compiled alert, not live email delivery.
