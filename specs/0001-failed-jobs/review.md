# Review: Failed jobs show as succeeded

**Verdict:** Pass, 2026-12-30

The work does what the spec asks. T1 to T4 were reviewed in a fresh session before #600 was merged. The same session then ran T5 in `dev` and added its results for AC4 to AC6, as the plan asks. The owner confirmed the emails.

T1 to T4 were reviewed at `a58f7cf`, against the spec and plan on `origin/main` (`1ff2db2`).

## Acceptance checks

| ID | Result | Proof |
|---|---|---|
| AC1 | Proven | Each real worker ran in a real .NET host with a fake dependency that throws. All three processes exited with 1. With the worker from `main` put back in a temporary copy, exactly one test failed in each service: its new exit code test. |
| AC2 | Proven | The same three programs exited with 0 when the work succeeded. Each service has a test for it, and all three pass. |
| AC3 | Proven | All unit tests pass. In a temporary copy, taking out the `LogError` line failed 2 tests in Auth.Svc, 2 in Vitals.Svc and 1 in Reporting.Svc. Taking out `StopApplication()` failed 4, 4 and 2. |
| AC4 | Proven | The compiled weekly, monthly and yearly templates each pass a retry limit of 0. In T5, a weekly run that failed on purpose in `dev` had one attempt. |
| AC5 | Proven | The compiled core template passes five job names to the alert, and they match `param name` in each job's `main.dev.bicepparam`. In T5, the run showed as Failed, and one email naming `biotrackr-rpt-svc-weekly-dev` arrived about a minute after the failure. |
| AC6 | Proven | In T5, the 02:00 UTC Withings login succeeded in `dev` with the alert on. The alert did not fire and no email came. |
| AC7 | Proven | Read all three files. Only Auth.Svc mentions exit codes, and only for the Fitbit login, which is still true. |

## Findings

No findings.

## Outside the plan

`scope: OK. All 18 changed files are inside specs/0001-failed-jobs/plan.md on origin/main.`

Two details differ from T2 to T4, and `changes.md` says the owner picked both on 2026-12-30. No acceptance check needs either:

* The tests set the exit code to 0 in the constructor only, not in `Dispose` as well.
* The exit code line in the `AGENTS.md` for Reporting.Svc and Vitals.Svc was removed, not reworded.

## Not checked

* **A run that takes too long:** T5 proved the alert for `BackoffLimitExceeded`. `DeadlineExceeded` has still not been seen in this subscription.
* **A failure of the other four jobs:** only the weekly report was made to fail. The others use the same alert and the same exit code change.

The checks on #600 covered what could not run locally: the end-to-end tests, the container images and `zizmor` all passed.

The core deployment is marked as failed. Azure rejected two older settings, in the budget and Foundry modules, which this work did not change. The alert deployed. #601 covers the two settings.

What did run: `bash scripts/verify.sh --contract` passes for Auth.Svc, Vitals.Svc and Reporting.Svc. Line coverage in a clean copy is 97.7%, 93.8% and 95.8%. `az bicep build` and `az bicep build-params` succeed for core and the three report templates.
