# Biotrackr.Auth.Svc

One project, deployed twice. The `provider` environment variable picks the worker, and only one runs per deployment.

* Only `withings` starts the Withings worker. A missing or misspelled `provider` starts the Fitbit one, with no warning.
* Never call a real token endpoint from a test or by hand. Each refresh returns a new refresh token, and if it is not saved to Key Vault, the owner may have to sign in to the provider again.
* Withings reports errors with HTTP 200 and a non-zero `status` in the body, so `EnsureSuccessStatusCode()` does not catch them. Check `Status` too.
* A failed run still exits with code 0, so Azure shows the job as succeeded. The `1` that `ExecuteAsync` returns is ignored. Look for `Exception thrown` in the logs.
* The integration test project is missing from the solution (#533), so `dotnet test` here skips it. `bash scripts/verify.sh --contract Biotrackr.Auth.Svc` does run its contract tests.
