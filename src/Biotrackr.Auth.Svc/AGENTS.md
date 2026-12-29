# Biotrackr.Auth.Svc

One project, deployed twice. The `provider` environment variable picks the worker, and only one runs per deployment. For how the providers' tokens behave, ask the `wearables-expert` agent.

* Only `withings` starts the Withings worker. A missing or misspelled `provider` starts the Fitbit one, with no warning.
* Never call a real token endpoint from a test or by hand. Each refresh returns a new refresh token, and if it is not saved to Key Vault, the owner may have to sign in to the provider again.
* Check `Status` after every Withings call. `EnsureSuccessStatusCode()` does not catch their errors.
* The Withings job runs every two hours, because its access token lasts three. Other services only read that token, and never refresh it.
* A failed Fitbit login still exits with 0, so Azure shows it as succeeded. Look for `Exception thrown` in its logs. The Withings worker sets `Environment.ExitCode` to 1 where it catches the error. Letting the error escape would exit with 0.
* The integration test project is missing from the solution (#533), so `dotnet test` here skips it. `bash scripts/verify.sh --contract Biotrackr.Auth.Svc` does run its contract tests.
