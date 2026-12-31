# Biotrackr.Vitals.Svc

A scheduled job that copies weight and blood pressure from Withings to Cosmos DB. For how Withings itself behaves, ask the `wearables-expert` agent.

* To add a measurement, put its Withings type number in both `meastypes` in `WithingsService.cs` and the adapter. Check the number in the Withings docs, because a wrong one gives an empty value and no error.
* Read measurements with the adapter helpers. `Value` on its own is not the real number.
* The helpers return 0, not null, when weight, fat ratio, blood pressure or pulse is missing. A pulse of 0 means no reading.
* Check `Status` after every call. `EnsureSuccessStatusCode()` does not catch Withings errors.
* A save adds to the day and never removes a reading. A blood pressure reading with the same `logId` replaces the saved copy, and the day's weight is the weigh-in with the latest `time`. A reading deleted in Withings stays in Biotrackr.
* Days are grouped by the owner's local date, using the time zone Withings returns, but the job fetches from midnight UTC `LookbackDays` ago to midnight UTC today. Far from UTC, one local day is read in two runs, so a fetch may hold only part of a day. Test date changes with a time zone far from UTC.
* A reading that reaches Withings after those dates have passed is never fetched. Asking Withings by `lastupdate` would find it.
* Fetching any part of a day again is safe, because of how a save works. Fields that `VitalsDocument` does not have are dropped, so check older documents before saving them again.
* `UserHeight` and `LookbackDays` are set in `infra/apps/vitals-service/main.bicep`, so changing the defaults in `Settings.cs` does nothing in Azure.
