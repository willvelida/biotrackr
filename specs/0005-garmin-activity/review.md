---
description: Acceptance review of the Garmin activity API and remaining work for spec 0005.
---

# Review: activity data from Garmin

**Verdict:** Fix, 2027-01-01

[PR #619](https://github.com/willvelida/biotrackr/pull/619) at `5c0f7e0` implements T1. The API returns the new fields and sorts days correctly, but a large Garmin workout type ID can turn into a different ID for legacy readers. T2 to T6 are still outstanding, as expected for the first PR.

## Acceptance checks

| ID   | Result    | Proof                                                                                             |
|------|-----------|---------------------------------------------------------------------------------------------------|
| AC1  | Not built | T2: the saved Garmin fixture tests reads, not what the job saves or excludes.                       |
| AC2  | Not built | T2: no Garmin job to run twice against the same day.                                               |
| AC3  | Not built | T2/T4: `ActivityWorker.cs:33` reads yesterday only. No seven-day window or no-data guard yet.       |
| AC4  | Proven    | Six E2E cases compare all three new JSON fields on all three routes for Garmin and converted Fitbit. |
| AC5  | Failed    | Both fixtures passed the reader check below. A 64-bit workout type ID wrapped in the old fields.     |
| AC6  | Proven    | The E2E test saved the older day last and got both dates in descending order.                       |
| AC7  | Not built | T3: no conversion or repeat-run comparison yet.                                                    |
| AC8  | Not built | T3/T6: no single-day run or owner comparison recorded.                                             |
| AC9  | Not built | T3/T6: no conversion totals, duplicate counts or provider check yet.                                |
| AC10 | Not built | T2/T4: no Garmin failure handling. The six jobs in `infra/core/main.bicep:116` exclude Activity.    |
| AC11 | Not built | T6: no backfill or dashboard confirmation in `dev` yet.                                            |
| AC12 | Not built | T2: no successful and failed Garmin job log tests yet.                                              |
| AC13 | Not built | `git grep -i "api.fitbit.com" -- src/Biotrackr.Activity.Svc` found one request and two test uses.  |

`bash scripts/verify.sh --contract Biotrackr.Activity.Api` printed `verify: OK`. The local unit run passed 90 tests with 75.82% line coverage, above 70%. [PR tests](https://github.com/willvelida/biotrackr/actions/runs/53095403889) passed 90 unit, 18 contract and 23 end-to-end tests with none skipped. The image job passed too.

For AC5, an in-memory `dotnet fsi` check called all three handlers with a fake repository. The UI read single days and pages, MCP read both paged responses, and `MetricExtractor` read the MCP output. Steps matched both synthetic fixtures, as did the MCP workout counts. The handler tests also compared the entire old `activity` block for each fixture.

## Findings

### Medium: different workout types can become the same legacy ID

* Where: [ActivityDocumentExtensions.cs](../../src/Biotrackr.Activity.Api/Biotrackr.Activity.Api/Extensions/ActivityDocumentExtensions.cs), lines 64 and 65.
* What happens: the API accepts 64-bit `typeId` and `parentTypeId` but casts them to 32-bit integers without checking the range. In a synthetic test, `typeId` values `1` and `4294967297` both produced `activityId: 1`. `2147483648` became `-2147483648`. The large ID in the existing fixture tests `logId`, not this conversion. This is a boundary case, not evidence that Garmin has issued these type IDs.
* What would settle it: keep the full IDs in `workouts` and ensure an out-of-range ID cannot masquerade as another type in `activity`. Cover both type IDs at and beyond the 32-bit limit while keeping the existing readers working.

### Low: the end-to-end checks cover only part of the legacy response

* Where: [SavedDaysTests.cs](../../src/Biotrackr.Activity.Api/Biotrackr.Activity.Api.IntegrationTests/E2E/SavedDaysTests.cs), lines 64 to 103.
* What happens: the Garmin test checks four numbers and one time. It does not check every old number as its original type. The unconverted fixture comparison runs only by date, and indexing a missing JSON property also returns null. The handler tests cover more fields but do not exercise the HTTP serializer.
* What would settle it: check all legacy numeric fields on the wire, including zero values and nullable distance. On all three routes, verify that an unconverted day keeps its old values and contains all three new keys with null values, as [T1](plan.md#t1-the-api-returns-garmins-fields-and-the-old-ones-for-every-day) requires.

## Outside the plan

`bash scripts/check-spec-scope.sh 0005` reported `scope: OK. All 16 changed files are inside specs/0005-garmin-activity/plan.md on origin/main.`

[Changes](changes.md) records two differences from T1: the owner requested package updates, and a missing local start time gives `hasStartTime: false` rather than claiming a time exists. The null-input test confirms that behaviour.

## Not checked

The Cosmos emulator was unavailable locally, so the end-to-end evidence comes from the matching CI run. I did not verify live Application Insights delivery or run anything in Azure. The owner checks the deployment and conversion in T6. The API must be live before the job saves Garmin days.
