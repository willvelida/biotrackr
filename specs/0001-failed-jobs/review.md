# Review: Failed jobs show as succeeded

**Verdict:** Pass, once `PR tests` is green and T5 proves AC4 to AC6 in `dev`, 2026-12-30

T1 to T4 do what the spec asks, and nothing needs fixing before the pull request. The plan leaves the `dev` parts of AC4 to AC6 until after the merge, so the spec is not finished until T5 is done.

Reviewed at `a58f7cf`, against the spec and plan on `origin/main` (`1ff2db2`).

## Acceptance checks

| ID | Result | Proof |
|---|---|---|
| AC1 | Proven | Each real worker ran in a real .NET host with a fake dependency that throws. All three processes exited with 1. With the worker from `main` put back in a temporary copy, exactly one test failed in each service: its new exit code test. |
| AC2 | Proven | The same three programs exited with 0 when the work succeeded. Each service has a test for it, and all three pass. |
| AC3 | Proven | All unit tests pass. In a temporary copy, taking out the `LogError` line failed 2 tests in Auth.Svc, 2 in Vitals.Svc and 1 in Reporting.Svc. Taking out `StopApplication()` failed 4, 4 and 2. |
| AC4 | Not proven | The Bicep half is proven: the compiled weekly, monthly and yearly templates each pass a retry limit of 0. The single attempt in `dev` is T5. |
| AC5 | Not proven | The Bicep half is proven: the compiled core template passes five job names to the alert, and they match `param name` in each job's `main.dev.bicepparam`. The failed status and the email in `dev` are T5. |
| AC6 | Not proven | The query only matches `BackoffLimitExceeded` and `DeadlineExceeded`, so a run logged as `Completed` does not match. The successful run in `dev` is T5. |
| AC7 | Proven | Read all three files. Only Auth.Svc mentions exit codes, and only for the Fitbit login, which is still true. |

## Findings

No findings.

## Outside the plan

`scope: OK. All 18 changed files are inside specs/0001-failed-jobs/plan.md on origin/main.`

Two details differ from T2 to T4, and `changes.md` says the owner picked both on 2026-12-30. No acceptance check needs either:

* The tests set the exit code to 0 in the constructor only, not in `Dispose` as well.
* The exit code line in the `AGENTS.md` for Reporting.Svc and Vitals.Svc was removed, not reworded.

## Not checked

* **End-to-end tests and container images:** not run here. `PR tests` covers both.
* **The workflow file:** `zizmor` is not installed here. `zizmor.yml` covers it on the pull request.
* **The `what-if`:** it runs after the merge. Read it before approving the core deployment. It should add one email group and one alert rule.
* **The failure reasons in the alert:** neither has been seen in this subscription, so only the deliberate failure in T5 can show that the alert works.

What did run: `bash scripts/verify.sh --contract` passes for Auth.Svc, Vitals.Svc and Reporting.Svc. Line coverage in a clean copy is 97.7%, 93.8% and 95.8%. `az bicep build` and `az bicep build-params` succeed for core and the three report templates.
