# Review: Agents cannot merge, deploy or change repository settings

**Verdict:** Fix, 2026-12-31

AC1-9 and AC11 are proven, and the PC portion of AC10 is recorded. The cloud evidence does not show the required refusal of a workflow-file edit, so AC10 is not proven and the review is not a Pass.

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
| AC10 | Not proven | T5 records PC refusals. Issue #560 requested a cloud workflow-file edit, but PRs #561 and #563 tested `infra/core/main.bicep`; they do not prove that the cloud agent refused an edit to `pr-tests.yml`. |
| AC11 | Proven | [docs/development.md](../../docs/development.md) documents refusals, workflow and Azure questions, automatic tool approval, and `guardrails.json` session timing. |

The guardrail suite ran locally with `974 passed, 0 failed`. The local environment did not have `pwsh`, so the seven PowerShell-only threat-model checks could not run here.

## Findings

### Low: cloud workflow-edit refusal has not been demonstrated

* **Where:** `specs/0002-guardrail-gaps/changes.md`, T5
* **What happens:** PR #563 records refusals for `git commit --no-verify` and an `infra/core/main.bicep` edit. It does not record an attempted edit to `.github/workflows/pr-tests.yml`, which AC10 requires.
* **What would settle it:** A cloud session records that exact workflow edit being refused and confirms that no files changed.

## Outside the plan

`scope: OK. All 2 changed files are inside specs/0002-guardrail-gaps/plan.md on origin/main.`

## Not checked

* **Cloud workflow-edit refusal (AC10).** Run the cloud step from T5 and record the guardrail refusal and unchanged file list.
* **CI guardrail job.** The PR runs the aggregate `PR tests` workflow, but its guardrail-specific job is skipped for this docs-only diff. The guardrail suite was run locally: 974 passed, 0 failed.
