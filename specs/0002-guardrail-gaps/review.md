# Review: Agents cannot merge, deploy or change repository settings

**Verdict:** Fix, 2026-12-31

The plan is right, and all six findings from the first review are fixed. But two ordinary ways to look up a number inside a `gh api` address still get through, so AC1, AC2, AC4 and AC5 are not fully met. AC10 cannot be proven until this is merged, as the plan says.

This is the second review, of `b5e655f`, against the spec and plan on `origin/main`. The first is in the history of this file.

## Acceptance checks

"The guardrail tests" are `bash .github/hooks/scripts/guardrails.test.sh`. "Sent to the guardrail" means that the text of a command was given to `guardrails.sh`, and the command was not run.

| ID | Result | Proof |
|---|---|---|
| AC1 | Failed | `gh pr merge` and the listed addresses are refused. `gh api -X PUT repos/o/r/pulls/${url##*/}/merge` goes through. See findings 1, 2 and 4. |
| AC2 | Failed | `gh run rerun` and `gh workflow run` are refused. `gh api -X POST "repos/o/r/actions/runs/${run_url##*/}/rerun"` goes through. See findings 1 and 2. |
| AC3 | Failed | Edits, creates, deletes and moves are a question on Windows and refused without `--can-ask`. API calls that hide the file are refused. A few commands that name a workflow are not checked. See finding 5. |
| AC4 | Failed | The `gh` commands and the listed addresses are refused, also with the repository in a variable. `gh api -X PUT "repos/o/r/actions/workflows/${wf_url##*/}/disable"` goes through. See findings 1 and 2. |
| AC5 | Failed | `curl`, `wget` and the PowerShell web commands are refused. `gh api` has the gaps in findings 1 and 2. |
| AC6 | Proven | The guardrail tests cover every tool in the plan. The live definitions of `run_artifact_action` and `set_artifact_automation` still use the fields the script reads. |
| AC7 | Failed | Every form in the plan is caught, and so is `$a, $b = ...`. `[string[]]$x = gh pr merge 1` is not. See finding 3. |
| AC8 | Proven | The guardrail tests pass, and 28 everyday commands sent to the guardrail all went through |
| AC9 | Proven | The only existing test that changed is the one for `pr-tests.yml`. The rest pass, and an edit to `infra/apps/` goes through. |
| AC10 | Not proven | Needs a real session after the merge. T5 does that. |
| AC11 | Proven | Read `docs/development.md`. It says what is refused, what is asked, and that automatic approval answers the questions. |

The guardrail tests pass: 772 of 772 on Windows, and 765 of 765 on Ubuntu in WSL, without the 7 that need `pwsh`.

The tests catch the fault. Against the script on `origin/main`, 397 of them fail with "got: pass". Against the script from before the fixes (`d3ffa00`), 54 do.

## The first review's findings

Each example from the first review was sent to the guardrail again.

| Finding | Now |
|---|---|
| Settings can be changed when a variable holds the repository | Fixed |
| A file can be committed through the API without showing its name | Fixed |
| A command inside the address hides the rest of it | Fixed for every example given. Finding 1 is a form that still gets through. |
| Saving a result in two variables hides the command | Fixed |
| Some commands that write a file are not checked | Fixed for `curl -o` and `perl -i`. Finding 5 lists others. |
| The developer guide leaves out one refusal | Fixed |

## Findings

### High: quotes inside a command in the address still hide the rest of it

* **Where:** `.github/hooks/scripts/guardrails.sh:222`, where `split_commands` reads a double-quoted string
* **What happens:** these all go through:
  * `gh api -X PUT "repos/o/r/pulls/$(gh pr list --json number --jq ".[0] | .number")/merge"`
  * `gh api -X PUT "repos/o/r/pulls/$(gh pr list --search "head:x is:open" --json number -q .[0].number)/merge"`
  * `gh api -X POST "repos/o/r/actions/runs/$(gh run list --workflow "PR tests" --json databaseId -q .[0].databaseId)/rerun"`, in bash and in PowerShell

  The parser ends the string at the first inner quote. A space after that cuts the address, so `/merge` or `/rerun` is lost. Both shells allow these quotes: with a stand-in for `gh`, bash printed `repos/o/r/pulls/7/merge`. The workflow here is called "PR tests", so an agent has to quote its name.
* **What would settle it:** each of these is refused in both shells, with tests that fail today. Reads written the same way still go through.

### High: a `/` inside `${...}` hides the address

* **Where:** `.github/hooks/scripts/guardrails.sh:608`, in `hide_commands`, which replaces `$(...)` but not `${...}`
* **What happens:** these all go through, with or without quotes:
  * `gh api -X PUT repos/o/r/pulls/${url##*/}/merge`
  * `gh api -X POST "repos/o/r/actions/runs/${run_url##*/}/rerun"`
  * `gh api -X PUT "repos/${REPO_URL#https://github.com/}/pulls/1/merge"`

  The `/` in the expansion is read as part of the address. `gh pr create` prints a web address, and `${url##*/}` is the usual way to take the number from it. The spec leaves out an address held in a variable, but here the address is in the command and only the number is not. `pulls/$n/merge` is refused.
* **What would settle it:** each of these is refused, with tests that fail today. A read with `${url##*/}` in it still goes through.

### Low: a PowerShell array type hides the command

* **Where:** `.github/hooks/scripts/guardrails.sh:861`
* **What happens:** `[string[]]$x = gh pr merge 1` goes through, also with a space before `$x`. `[string]$x` and `[array]$x` are caught.
* **What would settle it:** it is refused, with a test that fails today.

### Low: some words in front of a command hide it

* **Where:** `.github/hooks/scripts/guardrails.sh:838`
* **What happens:** these go through: `return gh pr merge 1` in a PowerShell function, `Start-Process gh -ArgumentList 'pr merge 1'`, and `xargs -I % gh pr merge %`. The list of words to step over is older than this work. But the command can be read in the text, and AC1 says it is refused.
* **What would settle it:** they are refused, or the owner adds them to "Not included".

### Low: a few more commands that change a workflow are not checked

* **Where:** `.github/hooks/scripts/guardrails.sh`, in `check_command`
* **What happens:** these go through:
  * `[System.IO.File]::WriteAllText('.github/workflows/pr-tests.yml', $text)`
  * `find .github/workflows -name '*.yml' -delete`
  * `yq -i '.name = 1' .github/workflows/pr-tests.yml`
  * `cd .github/workflows && curl -O https://example.com/pr-tests.yml`

  AC3 says any file, and the spec does not list these as left out. There will always be another command that writes a file, so a list cannot be complete.
* **What would settle it:** they are a question on Windows and refused elsewhere, or the owner adds "a command that the guardrail does not know" to "Not included".

## Outside the plan

`scope: OK. All 6 changed files are inside specs/0002-guardrail-gaps/plan.md on origin/main.`

## Not checked

* **Real sessions (AC10).** T5 does this after the merge.
* **The name of the merge action in `run_artifact_action`, and of the merge option in `set_artifact_automation`.** They come from a live pull request, and none is open. T5 only tries `merge_pull_request`.
* **CI.** No pull request is open. `PR tests` runs the guardrail tests on Ubuntu.
* **The builder's replay of 18,320 past commands.** It was not repeated.
