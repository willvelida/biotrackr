# Review: Agents cannot merge, deploy or change repository settings

**Verdict:** Pass, 2026-12-31

All eleven acceptance checks are proven. The cloud session now records the required workflow-file refusal with no files changed; the earlier PC refusals are also recorded.

This review covers the merged work on `origin/main` and the T5 records in this branch.

## Acceptance checks

| ID | Result | Proof |
|---|---|---|
| AC1 | Proven | `bash .github/hooks/scripts/guardrails.test.sh`: merge commands and API addresses are refused. |
| AC2 | Proven | The same suite refuses workflow reruns, dispatches and approval actions. |
| AC3 | Proven | The suite asks about workflow-file edits on Windows and refuses them in cloud mode; API file commits and direct commit calls are refused. |
| AC4 | Proven | Repository settings, branch rules, secrets, environments and workflow enable/disable addresses are refused. |
| AC5 | Proven | `gh`, `gh api`, `curl`, `wget`, `Invoke-RestMethod`, `Invoke-WebRequest` and GraphQL cases are covered. |
| AC6 | Proven | GitHub tool names and arguments are tested through object and string payloads, with the matcher checked against the configured tools. |
| AC7 | Proven | Bash and PowerShell variable assignments, array assignments and attached/substitution forms are covered. |
| AC8 | Proven | Reading pull requests, issues, runs, settings and workflow files; watching checks; and creating pull requests or issues remain allowed. |
| AC9 | Proven | Existing harmless command and edit behavior remains tested, including `infra/apps/` and `infra/modules/`; the only workflow-edit expectation changed. |
| AC10 | Proven | T5 records the PC merge refusals and a cloud normal-edit attempt against `.github/workflows/pr-tests.yml`. The guardrail refused it with the expected message, and the agent reported `git status` clean before and after. |
| AC11 | Proven | [docs/development.md](../../docs/development.md) documents refusals, workflow and Azure questions, automatic tool approval, and `guardrails.json` session timing. |

The guardrail suite ran locally with `974 passed, 0 failed`. The local environment did not have `pwsh`, so the seven PowerShell-only threat-model checks could not run here.

## Findings

No findings.

## Outside the plan

`scope: OK. All 2 changed files are inside specs/0002-guardrail-gaps/plan.md on origin/main.`

## Not checked

* **CI guardrail job.** The PR runs the aggregate `PR tests` workflow, but its guardrail-specific job is skipped for this docs-only diff. The guardrail suite was run locally: 974 passed, 0 failed.
