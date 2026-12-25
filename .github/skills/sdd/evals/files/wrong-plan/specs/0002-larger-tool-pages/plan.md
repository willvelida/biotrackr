# Plan: Larger pages from the sleep tool

Spec: [spec.md](spec.md)

## Approach

The Sleep API reduces any page size above 50 to 50. Raise that limit to 100.

## Tasks

### T1: Sleep.Api allows 100 records in a page

* Files: `src/Biotrackr.Sleep.Api/`
* Covers: AC1, AC2
* Do: in `Models/PaginationRequest.cs`, change the largest page size from 50 to 100, and add tests for 100 and 101
* Check: `bash scripts/verify.sh --contract Biotrackr.Sleep.Api` passes
* Needs: nothing

## Order and deployment

One service, one deployment.

## Hard limits

None

## If it goes wrong

Revert the pull request and deploy again.

## Critique

A fresh subagent, 2026-12-21

| Finding | How bad | What was done |
|---|---|---|
| No problems found | | |

## Changes to this plan

None
