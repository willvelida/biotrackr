# Review: activity data from Garmin

**Verdict:** Pass, 2027-01-01

Every acceptance check is met, in the code on `main` (`abade9e`) and in `dev`. The dropped workout that the last review found is fixed. One finding is left, about documents outside the plan, and it does not hold this up.

This replaces the review of `ee8b066`, which said Fix.

## Acceptance checks

| ID | Result | Proof |
|---|---|---|
| AC1 | Proven | The test that compares the whole saved day passes. In `dev`, the 39 Garmin days have exactly the fields in the spec, and no others. |
| AC2 | Proven | `Job_Should_Replace_The_Day_When_It_Runs_Again` passed in `PR tests` on #623, 3 of 3. In `dev`, each Garmin day has the ID `garmin-<date>` and no date is repeated. |
| AC3 | Proven | Tests for the seven days, the first day and a day without data pass. Each fails when its rule is taken out. |
| AC4 | Proven | The end-to-end tests passed in `PR tests` on #620, 25 of 25, and the API has not changed since. They compare the JSON of all three routes for both providers. |
| AC5 | Proven | I ran the real code of the UI, the chat tool and `MetricExtractor` on the answers of all three routes. Steps and workouts were right for a Garmin day and a Fitbit day. Without the old fields, the same program failed, as it should. |
| AC6 | Proven | The end-to-end test that saves an old date last passed on #620. |
| AC7 | Proven, partly from the record | I checked the saved result again with the rules in the research: all 3,541 Fitbit days match in every daily field, and no workout differs. That the rest of each document is untouched, and that a second run changes nothing, comes from `changes.md`. See "Not checked". |
| AC8 | Proven | `changes.md` has the run for one day, and the owner's answer, "Convert the rest". |
| AC9 | Proven | `changes.md` has the counts. The database agrees: 3,541 Fitbit days and 39 Garmin days, 3,580 different dates, and none without a provider. |
| AC10 | Proven | Tests for a Garmin failure and a database failure exit with 1 and save the other days. The alert rule in `dev` names the job. |
| AC11 | Proven | The log of the run says 39 saved, 0 without data, 0 failed. The database has every day from 2026-11-23 to 2026-12-31. The owner's answer about the dashboard is in `changes.md`. |
| AC12 | Proven | The test that records every log entry passes, and fails when Garmin's answer is added to an error. The log of the real run has only addresses without their query, statuses, times and the three totals. |
| AC13 | Proven | `git grep -i "api.fitbit.com" -- src/Biotrackr.Activity.Svc` prints nothing. |

The database was asked only for counts, dates, field names and write times.

## The finding from the last review

Fixed in `f2f0be9`. A workout without a usable local time, or outside the days that were asked for, now stops the run with exit code 1 before anything is saved. With the old worker put back, the four new test cases fail. The test for a workout near midnight still passes.

## Other checks

* `bash scripts/verify.sh --contract Biotrackr.Activity.Svc Biotrackr.Activity.Api` printed `verify: OK`. The job has 45 unit and 11 contract tests, with 99.5% line coverage. The API has 93 unit tests, with 75.9%.
* In a copy outside the repository, I broke the code in nine ways, one of them the old worker. At least one test failed each time.
* Both Bicep templates and their parameter files compile. The job in `dev` runs the image of `abade9e`, with a limit of 1,800 seconds, a first day of 2026-11-23 and seven days to read.
* The `wearable-apis` skill check and `check-ai-bom-safety.ps1` pass. Neither service has a package with a known vulnerability.

## Findings

### Low: three documents do not say that Garmin is a source of data

* **Where:** `AI-TRANSPARENCY.md:38`, `:90` and `:193`, `.github/copilot-instructions.md:6`, and `SECURITY.md:79`
* **What happens:** they name only Fitbit and Withings. Since this work was deployed, Garmin data is saved and reaches the AI models through chat and reports. `AI-TRANSPARENCY.md` matters most, because it tells readers where that data comes from.
* **What would settle it:** each one names Garmin. No task in the plan lists these files, so the owner decides when. `changes.md` already mentions the first one.

## Outside the plan

`bash scripts/check-spec-scope.sh 0005` printed `scope: OK. All 2 changed files are inside specs/0005-garmin-activity/plan.md on origin/main.`

That covers only this branch, because the code is already merged. I compared the merged files with the plan by hand. The only ones outside it are in `src/Biotrackr.Auth.Svc/`, and they came from #621, which is a separate fix.

## Not checked

* **The original Fitbit values, before and after.** The program and its fingerprints were deleted, as the plan says, so this cannot be repeated. `changes.md` says that all 3,541 originals were intact at 09:28 UTC. No Fitbit day has been written since 09:25.
* **The first scheduled run,** at 01:00 UTC on 2027-01-02. A failure sends an email.
* **An email for this job.** Spec 0004 proved that the alert sends one. Here, only the job's name in the rule was checked.
* **The end-to-end tests on this machine,** which has no Cosmos DB emulator. The results above are from `PR tests`.
