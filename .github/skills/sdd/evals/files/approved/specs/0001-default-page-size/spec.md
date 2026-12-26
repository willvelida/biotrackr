# Spec: Default page size

## Goal

A caller of the Food or Sleep list endpoints who does not send a page size gets 25 records instead of 20.

## Who it is for

The owner, running scripts that read food and sleep records straight from the APIs

## Why

Scripts that call these endpoints directly, without a page size, need 25 records and make a second request for the last five. The dashboard and the MCP Server always send a page size, so they are not affected.

## Acceptance checks

| ID | What must be true | How it is proven |
|---|---|---|
| AC1 | Food.Api asks for a page of 25 records when no page size is sent, on `/` and `/range/{startDate}/{endDate}` | Unit tests on both handlers |
| AC2 | Sleep.Api does the same | Unit tests on both handlers |
| AC3 | A page size that the caller sends is still used, up to 100 | Existing unit tests still pass |

## Not included

Activity.Api and Vitals.Api. The largest page size stays 100.

## Services affected

`src/Biotrackr.Food.Api/`, `src/Biotrackr.Sleep.Api/`

## Hard limits reached

None

## Risks

A caller that relies on 20 gets five more records. No known caller does.

## Open questions

None
