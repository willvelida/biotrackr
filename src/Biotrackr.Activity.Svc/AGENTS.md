# Biotrackr.Activity.Svc

A scheduled job that copies activity days and workouts from Garmin to Cosmos DB. For how Garmin itself behaves, load the `wearable-apis` skill.

* The job reads the token in the secret `GarminAccessToken`. Only `Biotrackr.Auth.Svc` exchanges the key, so do not do it here.
* **`LookbackDays` is in the section `Garmin`, not `Biotrackr`.** Every service reads the shared `Biotrackr` section, and Vitals sets a `LookbackDays` of 1 there.
* A day without data comes back from Garmin as status 200 with nulls. The job skips it, because saving it could replace a good day.
* Every workout needs a valid `startTimeLocal` in the requested range. If one cannot be placed, the job fails before saving any day so it cannot overwrite a complete workout list.
* A Garmin day has the ID `garmin-<date>`, so saving it again replaces it. Saved Fitbit days have other IDs.
* A Garmin day is saved without the old `activity` field. `Biotrackr.Activity.Api` fills it in for the dashboard, chat and reports, so deploy a change to the saved shape there first.
* The JSON names come from the C# property names in `Models/GarminEntities/`, and Activity.Api has its own copy. `TestData/garmin-day.json` is the same file in both test projects. Change both.
* Garmin's answers hold the owner's name, account numbers and coordinates. Only the fields in the models are kept. Never log an answer.
* Each request tries six times over about two minutes, like the login in Auth.Svc, and then has 30 seconds for the body. Keep both lists of retry settings the same. A whole run of retries has to fit inside `replicaTimeout` in `infra/apps/activity-service/main.bicep`.
* Set `Environment.ExitCode` when a run fails. An error that escapes the worker, or a program that returns 0, makes the run look like a success, and no email is sent.
