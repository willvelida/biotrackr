# Biotrackr.Auth.Svc

One project, deployed twice. The `provider` environment variable picks the worker, and only one runs per deployment. For how the providers' tokens behave, ask the `wearables-expert` agent.

* `garmin` and `withings` each start their own worker. A missing or misspelled `provider` starts nothing, and the job exits with 1.
* Never call a real token endpoint from a test or by hand. Each Withings refresh returns a new refresh token, and if it is not saved to Key Vault, the owner may have to sign in again.
* Check `Status` after every Withings call. `EnsureSuccessStatusCode()` does not catch their errors.
* The Withings job runs every two hours, because its access token lasts three. Other services only read that token, and never refresh it.
* Garmin has no refresh token. The job exchanges the owner's key, `GarminApiKey`, for a new token every six hours. The owner replaces the key by hand before it expires.
* The Garmin login tries six times over about two minutes before it fails. Keep every try inside `TotalRequestTimeout`, or the log shows our timeout and hides Garmin's status.
* Do not make `Program.cs` return a number. It would replace the exit code of 1 that a worker sets when it fails, and Azure would show the run as succeeded.
* The integration test project is missing from the solution (#533), so `dotnet test` here skips it. `bash scripts/verify.sh --contract Biotrackr.Auth.Svc` does run its contract tests.
