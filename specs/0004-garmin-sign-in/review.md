---
description: Acceptance review of the Garmin sign-in implementation at 839f200 against origin/main at cd473a0.
ms.date: 2027-01-01
---

# Review: Garmin sign-in

**Verdict:** Fix, 2027-01-01

All 76 local tests passed, but two additional checks showed that the Garmin client does not always check the original HTTP status before reading the answer, as [T1](plan.md#t1-authsvc-can-sign-in-to-garmin-and-a-wrong-provider-fails) requires. The owner still needs to run T5 after deployment.

## Acceptance checks

| ID   | Result     | Proof                                                                                                     |
|------|------------|-----------------------------------------------------------------------------------------------------------|
| AC1  | Proven     | The request test checked the POST, URL, trimmed key, headers and empty body. The worker saved the fake JWT. |
| AC2  | Proven     | Both the service and worker tests listed every secret written. Only `GarminAccessToken` appeared.           |
| AC3  | Failed     | Refusals and malformed answers passed the existing tests. The redirect and interrupted-body checks failed.  |
| AC4  | Not proven | The compiled job uses `0 */6 * * *`. T5 must confirm about 24 hours of validity in the first real run.      |
| AC5  | Not proven | The six compiled alert names include `biotrackr-auth-garmin-svc-dev` with dev parameters. Email is untested. |
| AC6  | Proven     | Trace logs, including exceptions, contained no fake key or token on success, refusal or malformed response. |
| AC7  | Proven     | Missing and misspelled providers registered no worker. Both child processes named the setting and exited 1. |
| AC8  | Proven     | No Withings file changed. The existing tests passed and provider registration selected only its worker.     |
| AC9  | Proven     | `git grep -i fitbit -- src/Biotrackr.Auth.Svc infra .github/workflows` found no matches.                   |
| AC10 | Not proven | T5 needs a successful dev run, a new secret version and HTTP 200 from the owner's read-only request.         |

## Findings

### Medium: A redirect can turn a non-success status into success

* **Where:** `src/Biotrackr.Auth.Svc/Biotrackr.Auth.Svc/Extensions/ServiceCollectionExtensions.cs:19`
* **What happens:** The registered Garmin client has `AllowAutoRedirect=True`. In a .NET 10 in-memory check, its handler consumed a 302 followed by a 200 and returned only the 200. The service would accept a valid-looking token from the second response instead of rejecting the 302. The end-to-end fixture replaces the primary handler, so its tests miss this behaviour.
* **What would settle it:** A redirect from the token endpoint fails the run with exit 1 and no secret write, even if the next response would contain a usable token. Verify this with the registered Garmin transport, without changing the Withings client.

### Medium: Reading a failed response can hide the refusal status

* **Where:** `src/Biotrackr.Auth.Svc/Biotrackr.Auth.Svc/Services/GarminTokenService.cs:44`
* **What happens:** `SendAsync(request)` buffers the body before the status check on line 45. With a fake 401 whose body stopped partway through, the real service tried to read it and threw `Error while copying content to a stream.` The exception had no HTTP status. The saved token stays intact, but the owner loses the reason for the failure.
* **What would settle it:** A test with an unreadable 401 body reports 401 without reading the body, leaves the saved token alone and exits with 1.

## Outside the plan

`bash scripts/check-spec-scope.sh 0004` reported `scope: OK. All 51 changed files are inside specs/0004-garmin-sign-in/plan.md on origin/main.`

## Checks run

* `bash scripts/verify.sh --contract Biotrackr.Auth.Svc` printed `verify: OK (Biotrackr.Auth.Svc)`.
* The unit coverage run passed 55 tests and covered 182 of 195 lines (93.33%, above 70%). The integration run passed 13 contract and 8 end-to-end tests.
* `az bicep build` and `az bicep build-params` succeeded for the Garmin job and core. The job name matched the alert entry.
* The T4 documentation search found no old login references. The wearable API skill check and AI-BOM safety check passed.

## Not checked

* T5 belongs to the owner after deployment. Record the expiry, new secret version, read-only status and one failure email naming the job. Confirm the failed run did not create another secret version. Do not record credentials or response bodies.
* `zizmor` was not installed. The pull request workflows cover it and the container build and scan. The Bicep preview runs after merge, before deployment.
