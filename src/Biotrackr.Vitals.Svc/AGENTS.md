# Biotrackr.Vitals.Svc

A scheduled job that copies weight and blood pressure from Withings to Cosmos DB. For how Withings itself behaves, ask the `wearables-expert` agent.

* To add a measurement, put its Withings type number in both `meastypes` in `WithingsService.cs` and the adapter. Check the number in the Withings docs, because a wrong one gives an empty value and no error.
* Read measurements with the adapter helpers. `Value` on its own is not the real number.
* The helpers return 0, not null, when weight, fat ratio, blood pressure or pulse is missing. A pulse of 0 means no reading.
* Check `Status` after every call. `EnsureSuccessStatusCode()` does not catch Withings errors.
* Each save replaces the whole document for that day. It does not merge, so anything missing from the current fetch is lost.
* Days are grouped by the owner's local date, using the time zone Withings returns, but the job fetches from midnight UTC `LookbackDays` ago to midnight UTC today. Far from UTC, one local day is read in two runs, and the second save can replace the first. Test date changes with a time zone far from UTC.
* A reading that reaches Withings after those dates have passed is never fetched. Asking Withings by `lastupdate` would find it.
* Finding a late reading is not enough to save it safely, and the split day has the same problem. Fetch every reading for that local day before saving, or merge instead of replacing.
* `UserHeight` and `LookbackDays` are set in `infra/apps/vitals-service/main.bicep`, so changing the defaults in `Settings.cs` does nothing in Azure.
* A failed run exits with 1 only because the worker catches the error and sets `Environment.ExitCode`. Do not remove the `catch`: if the error escapes, the job exits with 0 and Azure shows it as succeeded.
