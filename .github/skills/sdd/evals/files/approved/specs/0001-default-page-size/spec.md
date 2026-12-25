# Spec: Default page size

## Goal

A caller of the Food or Sleep list endpoints who does not send a page size gets 25 records instead of 20.

## Why

The dashboard's weekly view needs 25 records for its longest range, and makes a second request for the last five.

## Acceptance checks

| ID | What must be true | How it is proven |
|---|---|---|
| AC1 | Food.Api returns `pageSize` 25 when none is sent, on `/` and `/range/{startDate}/{endDate}` | Unit tests on both handlers |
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
