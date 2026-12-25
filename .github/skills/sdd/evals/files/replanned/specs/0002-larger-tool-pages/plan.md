# Plan: Larger pages from the sleep tool

Spec: [spec.md](spec.md)

## Approach

The Sleep API already allows 100. The limit of 50 is in the MCP Server, in `BuildPaginatedEndpoint`, which all four domains share. Let a tool pass its own limit, and use that for the sleep range tool only.

## Tasks

### T1: The sleep range tool allows 100 records in a page

* Files: `src/Biotrackr.Mcp.Server/`
* Covers: AC1, AC2
* Do: in `Tools/BaseTool.cs`, give `BuildPaginatedEndpoint` an optional largest page size, 50 by default. Pass 100 from `GetSleepByDateRange` in `Tools/SleepTools.cs`. Add tests for 100 and 101, and one that shows another domain still stops at 50.
* Check: `bash scripts/verify.sh --contract Biotrackr.Mcp.Server` passes
* Needs: nothing

## Order and deployment

One service, one deployment. The tool's name and parameters stay the same.

## Hard limits

None. The MCP tool schema does not change.

## If it goes wrong

Revert the pull request and deploy again.

## Critique

A fresh subagent, 2026-12-23

| Finding | How bad | What was done |
|---|---|---|
| The limit is shared by all four domains | High | The new limit is passed by the sleep range tool only |

## Changes to this plan

* 2026-12-23, answers the T1 stop of 2026-12-22: the limit is in the MCP Server, not Sleep.Api, so T1 changes that service instead.
