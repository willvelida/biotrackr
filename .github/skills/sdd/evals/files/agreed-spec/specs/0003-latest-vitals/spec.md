# Spec: Latest vitals

## Goal

A caller can get the most recent day of vitals without knowing its date.

## Why

There is no weigh-in on some days, so asking for yesterday often returns nothing. See [research.md](research.md).

## Acceptance checks

| ID | What must be true | How it is proven |
|---|---|---|
| AC1 | `GET /latest` on Vitals.Api returns the document with the newest `date` | Unit test on the handler and repository, and an E2E test |
| AC2 | It returns 404 when there are no documents | Unit test |
| AC3 | `GET /{date}` still works as it does today | Existing tests still pass |
| AC4 | `GET /vitals/latest` works through API Management | The route is in the Bicep, and the template compiles |

## Not included

Using the new route in the dashboard or the MCP Server.

## Services affected

`src/Biotrackr.Vitals.Api/`, `infra/apps/vitals-api/`

## Hard limits reached

* A route change needs a matching API Management update
* It touches `infra/`

## Risks

`/latest` could be taken for a date by the existing `/{date}` route.

## Open questions

None
