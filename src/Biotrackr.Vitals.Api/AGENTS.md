# Biotrackr.Vitals.Api

## Data

* `weight` and `bloodPressureReadings` can each be null, because a day may have only one of them. Test both cases.
* `WeightKg` is called `weight` in JSON, so the number is at `weight.weight`. Do not rename it to match the C# name.
* The count queries return 0 when they fail. `totalCount: 0` next to real items means the count failed, not that there is no data.
