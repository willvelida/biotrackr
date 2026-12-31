# Spec: Vitals readings that disappear

## Goal

Once a weight or blood pressure reading is saved in Biotrackr, a later run of the Vitals job never removes it.

## Who it is for

The owner, looking back at a day's weight and blood pressure on the dashboard.

## Why

One local day can be read in two runs, and the second run replaces what the first one saved:

* The job runs once a day at 01:05 UTC ([main.bicep:63](../../infra/apps/vitals-service/main.bicep)) and fetches from midnight UTC yesterday to midnight UTC today ([VitalsWorker.cs:32](../../src/Biotrackr.Vitals.Svc/Biotrackr.Vitals.Svc/Workers/VitalsWorker.cs)).
* It groups the readings by the owner's local date, then builds a new document for each date from that fetch alone (`VitalsWorker.cs:78`).
* If the date is already saved, only the document's ID is kept. The rest is replaced ([VitalsService.cs:26](../../src/Biotrackr.Vitals.Svc/Biotrackr.Vitals.Svc/Services/VitalsService.cs)).

For example, 11 hours ahead of UTC, a weigh-in at 07:00 is saved by one run. A blood pressure reading at 20:00 the same day is fetched by the next run, which saves the day again without the weight.

This comes from reading the code. Nobody has reproduced it yet, so the test for AC1 must fail before the fix. The job is paused, so no more readings are being lost for now.

## Acceptance checks

Each test uses made-up readings. "Saved" means in Cosmos DB.

| ID | What must be true | How it is proven |
|---|---|---|
| AC1 | A day has a saved weight. A later run that finds only a blood pressure reading for that day leaves both saved. The same holds the other way round. | An end-to-end test for each order, which fails without the change |
| AC2 | A day has a saved morning blood pressure reading. A later run that finds only an evening one leaves both saved. | An end-to-end test, which fails without the change |
| AC3 | Fetching a reading that is already saved does not add it a second time | A test that runs the same fetch twice and expects one copy |
| AC4 | The day's weight is still the latest weigh-in of that day, even when an earlier one is fetched afterwards | A test for each order of two weigh-ins |
| AC5 | If the saved day cannot be read, nothing is written for it and the run ends with exit code 1 | A test that makes the read fail |
| AC6 | Field names and the one-document-per-day shape do not change, and a day with only one kind of reading still has null for the other | Existing Vitals.Svc tests pass, and no file changes in Vitals.Api, Mcp.Server or UI |
| AC7 | The Vitals.Svc `AGENTS.md` no longer says that a save loses readings | Read the file |

## Ideas for the plan

Nothing here is decided.

* Combine the new readings with the saved day before writing it. Each reading already stores the Withings group ID as `logId`, which could identify repeats.
* Or fetch every reading for a local day before saving it. This needs the owner's time zone before the fetch, and a day that is still in progress must be saved again later.

## Not included

* Readings that reach Withings after their day has been fetched. They are never saved at all, which is a different fault.
* Getting back readings that are already lost, or filling the days missed while the job was paused
* Removing a reading from Biotrackr after it is deleted in Withings
* Restarting the job. The owner does that after this is deployed.
* The Activity, Food and Sleep jobs

## Services affected

* `src/Biotrackr.Vitals.Svc/`: the job, its tests and its `AGENTS.md`
* `.github/skills/wearable-apis/`: guidance for Copilot that repeats the old warning. It is not deployed.

## Hard limits reached

None. The document's fields, partition key and container stay the same, and `infra/` is not touched. Filling in missed days would reach one, which is why it is not included.

## Risks

* **A fault in the fix could damage saved days**, because the job would now depend on what is already stored. AC3 to AC5 limit this, and Withings still holds the original readings.
* **Older days may not match the current model.** Weights were moved from an earlier format, so a field that the job does not know could be dropped when a day is saved again. The plan should check this.
* **A wrong reading stays.** Today a second save can happen to clear one. After this, nothing in Biotrackr does.

## Open questions

None. The owner answered these on 2026-12-31:

* This is for the owner, looking back at a day on the dashboard.
* Readings that a device sends to Withings late get their own spec. That changes how the job asks for data, while this one changes how a day is saved.
* Getting back lost readings and filling the paused days is a separate step after this is deployed. It needs a longer `LookbackDays`, which is set in `infra/`.
* Biotrackr keeps a reading that is deleted in Withings.
