# Plan: Default page size

Spec: [spec.md](spec.md)

## Approach

Each API has its own copy of the default, in `PaginationRequest` and in two handlers. Change one API at a time.

## Tasks

### T1: Food.Api returns 25 records by default

* Files: `src/Biotrackr.Food.Api/`
* Covers: AC1, AC3
* Do: change the default from 20 to 25 in `Models/PaginationRequest.cs` and in both list handlers in `EndpointHandlers/FoodHandlers.cs`. Update the tests that expect 20.
* Check: `bash scripts/verify.sh --contract Biotrackr.Food.Api` passes
* Needs: nothing

### T2: Sleep.Api returns 25 records by default

* Files: `src/Biotrackr.Sleep.Api/`
* Covers: AC2, AC3
* Do: the same in `Models/PaginationRequest.cs` and `EndpointHandlers/SleepHandlers.cs`
* Check: `bash scripts/verify.sh --contract Biotrackr.Sleep.Api` passes
* Needs: nothing

## Order and deployment

Either API can go live first. They do not depend on each other.

## Hard limits

None

## If it goes wrong

Revert the pull request and deploy again.

## Critique

A fresh subagent, 2026-12-20

| Finding | How bad | What was done |
|---|---|---|
| No problems found | | |

## Changes to this plan

None
