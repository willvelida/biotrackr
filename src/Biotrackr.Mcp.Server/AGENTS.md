# Biotrackr.Mcp.Server

## Adding or renaming a tool

Other services use the tool names as plain text, so nothing fails to compile. Update these too:

* `src/Biotrackr.Chat.Api/Biotrackr.Chat.Api/Configuration/ToolPolicyOptions.cs`, the list of allowed names
* `src/Biotrackr.Chat.Api/Biotrackr.Chat.Api/Tools/CachingMcpToolWrapper.cs`, which builds the cache key from parts of the name. A name without `by_date`, `by_date_range` or `records` is cached by name alone, so different arguments get the same answer.
* `src/Biotrackr.Reporting.Svc/Biotrackr.Reporting.Svc/Services/HealthDataService.cs`, which calls the four `_by_date_range` tools

The Chat API must be restarted after the deployment to see the change.

## What callers rely on

* Tools never throw. They return `{"error": "..."}` as normal text, and callers look for `error`, `items` and `hasNextPage`.
* `[Description]` on a tool method has no effect, because `Program.cs` replaces it. Descriptions on parameters do reach the model.
* Page size is capped at 50, although the parameter descriptions say 100. Read `hasNextPage` instead of assuming one page is everything.
* Fields marked `[JsonIgnore]` are left out on purpose to save tokens. Do not remove the attribute to fix a missing field without asking.
* `/api/healthz` returns 200 even when the APIs behind it are down. Read `status` in the body.
