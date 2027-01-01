---
description: Acceptance review of the Garmin sign-in implementation at ffd0ec3 against origin/main at cd473a0.
ms.date: 2027-01-01
---

# Review: Garmin sign-in

**Verdict:** Pass, 2027-01-01

Both earlier findings are resolved. T1 to T4 meet the [plan](plan.md), and `PR tests` passed on [#613](https://github.com/willvelida/biotrackr/pull/613) at `ffd0ec3`. The results of [T5](plan.md#t5-the-real-login-its-token-and-the-email-are-proven-in-dev) are in [changes.md](changes.md).

## Acceptance checks

| ID   | Result     | Proof                                                                                                     |
|------|------------|-----------------------------------------------------------------------------------------------------------|
| AC1  | Proven     | The request test checked the POST, URL, trimmed key, headers and empty body. The worker saved the fake JWT. |
| AC2  | Proven     | Both the service and worker tests listed every secret written. Only `GarminAccessToken` appeared.           |
| AC3  | Proven     | A 302, both 401 cases and a malformed 200 left the saved token alone. The worker exited with 1 each time.   |
| AC4  | Proven     | The compiled job uses `0 */6 * * *`. The first real run logged an expiry 24 hours after the token was saved. |
| AC5  | Proven     | The alert fired once for a run made to fail in `dev`, and the owner received the email.                     |
| AC6  | Proven     | Trace logs, including exceptions, contained no fake key or token on success, refusal or malformed response. |
| AC7  | Proven     | Missing and misspelled providers registered no worker. Both child processes named the setting and exited 1. |
| AC8  | Proven     | No Withings file changed. The existing tests passed and provider registration selected only its worker.     |
| AC9  | Proven     | `git grep -i fitbit -- src/Biotrackr.Auth.Svc infra .github/workflows` found no matches.                   |
| AC10 | Proven     | The first real run succeeded and saved a new version. Garmin answered one read-only request with 200.       |

## Findings

No open findings.

* The contract test checked that the registered Garmin transport does not follow redirects. The worker rejected a 302 even when its body contained a usable token.
* The worker logged 401 without trying to read an interrupted response body. The test checked the read flag, the error log, the exit code and every secret write.
* A separate unit test simulated a stalled 200 response. It verified that the service requested a 30-second timeout and raised its own timeout error, rather than hitting the test's five-second limit.

## Outside the plan

`bash scripts/check-spec-scope.sh 0004` reported `scope: OK. All 52 changed files are inside specs/0004-garmin-sign-in/plan.md on origin/main.`

## Checks run

* `bash scripts/verify.sh --contract Biotrackr.Auth.Svc` printed `verify: OK (Biotrackr.Auth.Svc)`.
* The unit coverage run passed 56 tests and covered 191 of 205 lines (93.17%, above 70%). The integration runs passed 14 contract and 10 end-to-end tests.
* `az bicep build` and `az bicep build-params` succeeded for the Garmin job and core. The job name matched the alert entry.
* The T4 documentation search found no old login references. The wearable API skill check passed.
* The Auth.Svc image check and `zizmor` passed on #613. `zizmor` was not installed locally.

## Not checked

* A scheduled run of either login on the new image. Both succeeded when started by hand.
