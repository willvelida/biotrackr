---
title: Friction Log
description: Running list of what slowed work down, used to choose the next check, instruction, or documentation fix
ms.date: 2026-12-26
---

Add a row whenever something wastes time, such as a confusing error, a wrong document, or a problem that a check should have caught. Keep it to one line, and follow the [keep out](README.md#keep-out) rules.

The owner reviews the list, picks what to fix, and fills in the outcome.

| Date | Where | What slowed us down | What would have prevented it | Outcome |
|------|-------|---------------------|------------------------------|---------|
| 2026-12-26 | `specs/README.md` | A three-line fix to two workflows needed a full spec, because `.github/workflows/` is a hard limit. The owner made an exception. | A lighter route for small workflow changes that the owner has already agreed | |
| 2026-12-30 | `deploy-core-infra.yml` | The core deployment for spec 0001 failed on two settings that the work did not touch (#601). Core had not deployed since May, and validation and the `what-if` both passed, so nobody knew. | A regular core deployment when nothing has changed, so that new Azure rules show up early | |
| 2027-01-01 | `.github/skills/sdd-research/` | The first Garmin research missed the closed Google Health pull requests (#540 to #542) and issue #235, which had already settled some of the same questions. They turned up by chance, from branch names. | A research step that searches closed pull requests and issues for the same services | |
| 2027-01-01 | Garmin's API reference | The page builds itself with a script, so fetching it returned no field names after many tries. The research fell back on our own notes, and parts 2 to 4 still need the real fields. | Opening the page in a browser once, and saving the field names in the `wearable-apis` skill | |
| 2027-01-01 | Copilot session | The agent said it could not run Git or write files, when it could. The first research and spec came back as chat text, and had to be asked for again. | Trying a tool before saying that it is missing | |
| 2027-01-01 | Working folder | Two Copilot sessions shared one folder, so an unfinished spec 0005 from one appeared on the other's branch. | A worktree for each session, set up before the first file is written | |
| 2027-01-01 | `check-spec-scope.sh` | AC10 of spec 0004 had no task. The script passed the plan and the critique missed it, so it was only found while fixing review comments. | A `--plan` check that every acceptance check in the spec appears in a "Covers" line | |
| 2027-01-01 | `.githooks/pre-commit` | The secret scan refused a container image tag, because a full commit hash after a name with "auth" in it looks like a key. The plan had to be reworded. | A rule that lets through an image tag that is a commit hash | |
| 2027-01-01 | `check-ai-bom-safety.ps1` | A registry address in a plan passed every local check, then failed on the pull request. It took another commit and another wait for the checks. | Running the script in the pre-commit hook when a Markdown file changes, and naming the rule under "Keep out" | |
| 2027-01-01 | Plan for spec 0005 | The conversion was planned as code inside the activity job, because nobody had checked if the owner could write to the database. They could, and a temporary program was simpler. It took another pull request to change the plan (#622). | Checking who has access while comparing the options in the research | |
| 2027-01-01 | `GarminService.cs` | The new job could hang on a stalled answer and gave up too early in an outage. Both had just been fixed in the Garmin login (#613 and #621), but that knowledge was only in Auth.Svc. | A rule for every service that calls another API, in the C# instructions, about retries and a time limit for the body | |
| 2027-01-01 | Pull request #619 | The review in a fresh session finished after the merge. Its two findings needed another pull request (#620) and another deployment. | Merging only when `review.md` covers the last commit, or a check that says so | |
| 2027-01-01 | `coverage.runsettings` | The activity job was below the 70% limit, although all of its own code was covered. It was the only scheduled job that still counted `Program.cs`, and #534 had been open about it without naming the cause. | One shared coverage file for all services, or a check that they match | |
| 2027-01-01 | End-to-end tests | This machine has no Cosmos DB emulator, so every change to these tests was first proven on a pull request, with several minutes of waiting each time. | An emulator that can be started locally with one command | |
| 2027-01-01 | `dotnet test` in Copilot sessions | Test runs finished but the command never returned, and five minutes were lost each time. The compiler stays running in the background and keeps the output open. | Setting `UseSharedCompilation=false` in agent sessions, and saying so in the root `AGENTS.md` | |
| 2027-01-01 | `changes.md` of spec 0005 | A detail of the owner's real activity got into the record, and was only caught in review after it was pushed. The repository is public. | A line in the `sdd-implement` template: counts and dates only, never what was measured or done on a real day | |
