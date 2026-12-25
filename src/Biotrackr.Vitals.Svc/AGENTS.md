# Biotrackr.Vitals.Svc

A scheduled job that copies weight and blood pressure from Withings to Cosmos DB.

* To add a measurement, put its Withings type number in both `meastypes` in `WithingsService.cs` and the adapter. Check the number in the Withings docs, because a wrong one gives an empty value and no error.
* Withings sends a whole number and a power of ten: the value is `value * 10^unit`. Use the adapter helpers, not `Value` on its own.
* Withings reports errors with HTTP 200 and a non-zero `status` in the body. Check `Status` as well as the HTTP code.
* Each save replaces the whole document for that day. It does not merge, so anything missing from the current fetch is lost.
* Days are grouped by the owner's local date, using the time zone Withings returns, but the fetch window is in UTC. Test date changes with a time zone far from UTC.
* `UserHeight` and `LookbackDays` are set in `infra/apps/vitals-service/main.bicep`, so changing the defaults in `Settings.cs` does nothing in Azure.
* A failed run still exits with code 0, so Azure shows the job as succeeded. The `1` that `ExecuteAsync` returns is ignored. Look for `Exception thrown` in the logs.
