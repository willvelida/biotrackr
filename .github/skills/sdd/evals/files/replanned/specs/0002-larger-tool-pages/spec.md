# Spec: Larger pages from the sleep tool

## Goal

The chat agent can read 100 nights of sleep with one call to `get_sleep_by_date_range`.

## Why

A three-month question takes two tool calls today, and each session is limited in how many it can make.

## Acceptance checks

| ID | What must be true | How it is proven |
|---|---|---|
| AC1 | `get_sleep_by_date_range` with `pageSize` 100 returns up to 100 records | A unit test that checks the page size sent to the Sleep API |
| AC2 | A page size above 100 is still reduced to 100 | A unit test |

## Not included

The other three domains.

## Services affected

`src/Biotrackr.Mcp.Server/`

## Hard limits reached

None

## Risks

Larger replies use more tokens.

## Open questions

None
