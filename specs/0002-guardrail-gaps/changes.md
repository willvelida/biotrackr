# Changes: Agents cannot merge, deploy or change repository settings

Plan: [plan.md](plan.md)

`bash .github/hooks/scripts/guardrails.test.sh` is "the guardrail tests" below. There were 204 before this work.

## T1: Merging, workflow runs and settings are refused as commands

* **The plan was right that:** the line numbers match, and all of these actions went through. 171 new tests failed before the change, each with "got: pass".
* **Done:** the guardrail refuses to merge, to start, restart or approve a workflow run, to change settings on GitHub, and to print the owner's login. It does this for `gh`, for `gh api`, and for `curl`, `wget` and the PowerShell web commands. It also sees a command whose result PowerShell saves.
* **Checks:** the guardrail tests pass, 424 of 424.
* **Not checked:** a real session. T5 does that.
* **Different from the plan:**
  * `irm -Headers @{ ... } -Method Put ...` was cut at the `{`, which hid the address. A PowerShell hash table is now one argument, and commands inside it are still checked.
  * `-CustomMethod` is covered too. PowerShell uses it like `-Method`.
* **For the next task:** `check_address` gets the address after the repository, so new rules for an address go there.

## T2: Every workflow file is guarded

* **The plan was right that:** only `deploy-*` was guarded, and deleting or moving `.github` went through. 50 tests failed before the change, each with "got: pass".
* **Done:** any change to a workflow is a question on Windows and is refused elsewhere. That includes deleting or moving `.github`. Calls that commit files without showing which ones are refused.
* **Checks:** the guardrail tests pass, 485 of 485. The only existing test that changed is the one the plan names.
* **Not checked:** a real session. T5 does that.
* **Different from the plan:** `%2F` in an address is read as `/`, or it would hide the folder.
* **For the next task:** nothing

## T3: GitHub tools follow the same rules

* **The plan was right that:** `guardrails.json` did not list these tools, and the script let them through. 146 tests failed before the change.
* **Done:** GitHub tools that merge, start a workflow or delete the repository are refused. Those that change files follow the same rules as an edit.
* **Checks:**
  * The guardrail tests pass, 692 of 692 on Windows. On Ubuntu, 685 of 685 pass, because 7 need `pwsh`, which is not installed there.
  * 3,248 real commands from past sessions on the owner's PC were sent to the old script and the new one. 3,212 got the same answer. The other 36 were read one by one, and each follows from the plan. Seven are GraphQL calls with the query in a variable, which now has to be written in the command. Nothing was run.
* **Not checked:** the names of the tools in a real session, which come from past logs. T5 does that.
* **Different from the plan:** nothing
* **For the next task:** nothing

## T4: The developer guide is right

* **The plan was right that:** the guide only named `deploy-*` workflows, and did not say that automatic approval answers the questions.
* **Done:** `docs/development.md` says what is refused, what is asked, and when to turn automatic approval off.
* **Checks:** read against AC1 to AC4. Every kind of action is there.
* **Not checked:** nothing
* **Different from the plan:** it also says that a change to `guardrails.json` takes effect in the next chat.
* **For the next task:** T5 starts after this is merged. It needs a new chat with `main` up to date.

## Review findings, 2026-12-31

These fix the findings in [review.md](review.md). 53 new tests failed before the change, each with "got: pass".

### High: settings can be changed when a variable holds the repository

* **Done:** a change to `repos/$REPO`, with nothing after it, is refused. Reading it still goes through.

### High: a file can be committed through the API without showing its name

* **Done:** a change to `/contents/` is refused when the path has a variable or a command in it.

### High: a command inside the address hides the rest of it

* **Done:** the parser keeps `$(...)` and backticks as part of the word they are in, so the rest of the command is no longer lost. The command inside is still checked. A `/` in the inner command no longer hides the address.
* **Different from the plan:** this applies to every command, not only `gh`, because the cut was in the shared parser.

### Low: saving a result in two variables hides the command

* **Done:** `$a, $b = gh pr merge 1` is refused.

### Low: some commands that write a file are not checked

* **Done:** the file that `curl`, `wget`, `Invoke-WebRequest` or `Invoke-RestMethod` saves to is checked, and so is a file that `perl -i` changes. `sed -Ei` had the same gap and is fixed too.
* **Different from the plan:** these now also ask about `infra/core/` and `.github/hooks/`, because every edit uses the same check.

### Low: the developer guide leaves out one refusal

* **Done:** `docs/development.md` says that API calls which hide the files they commit are refused.

### For all of them

* **Checks:**
  * The guardrail tests pass, 772 of 772 on Windows. On Ubuntu, 765 of 765 pass with both `gawk` and `mawk`, because 7 need `pwsh`.
  * 18,320 different commands from past sessions on the owner's PC were sent to the script before and after these fixes. Every one got the same answer. Nothing was run.
* **Not checked:**
  * A real session. T5 does that.
  * A very large command can take longer than the 15-second limit, and Copilot then lets it through. One of about 100 KB with 9,000 inner commands took 27 seconds, and 28 before these fixes. The spec lists this risk.
* **For the next task:** this needs a second review in a fresh session. T5 starts after the merge.

## Second review findings, 2026-12-31

These fix the findings of the second review in [review.md](review.md). 37 new tests failed before the change, each with "got: pass".

### High: quotes inside a command in the address still hide the rest of it

* **Done:** quotes inside `$(...)` or backticks no longer end the text around them, in bash and in PowerShell. The whole address is now seen.
* **Different from the plan:** a command in backticks inside double quotes, such as ``echo "`gh pr merge 1`"``, was never checked in bash. It is the same part of the parser, so it is fixed too.

### High: a `/` inside `${...}` hides the address

* **Done:** `${url##*/}` and similar count as one part of the address.

### Low: a PowerShell array type hides the command

* **Done:** `[string[]]$x = gh pr merge 1` is refused, and so is `($a, $b) = gh pr merge 1`.

### Low: some words in front of a command hide it

* **Done:** the guardrail looks past `return`, `Start-Process` and the options of `xargs` that take a value.

### Low: a few more commands that change a workflow are not checked

* **Done:** nothing in the code. The owner chose to leave out commands that the guardrail does not know, and `spec.md` now says so under "Not included".
* **Different from the plan:** `check-spec-scope.sh` reports `spec.md` as changed until this is merged, because merging is the approval.

### For all of them

* **Checks:**
  * The guardrail tests pass, 836 of 836 on Windows. On Ubuntu, 829 of 829 pass with both `gawk` and `mawk`, because 7 need `pwsh`.
  * 7,329 different commands from past sessions on the owner's PC use something this change touches. They were sent to the script before and after it, and every one got the same answer. Nothing was run.
* **Not checked:** a real session. T5 does that.
* **For the next task:** this needs another review in a fresh session. T5 starts after the merge.

## Copilot's review of pull request 605, 2026-12-31

Copilot found 10 more forms that got through. All 10 were real. 89 new tests failed before the change: 86 let something through, and 3 asked about something harmless.

* **Done:** each of these is now refused, or is a question when it changes a workflow:
  * An option before the subcommand, as in `gh secret --env dev set KEY`. This also hid merges and workflow runs, which the review did not say.
  * `git -C .github rm -r workflows`, and the same with `--work-tree`
  * A value attached to its option, as in `sed -i -e's/a/b/'`
  * `Start-Process` with `-Name:value`, or with quotes inside its arguments
  * A GraphQL query that is hidden in a variable, as in `query="${q:-}"`
  * `rm -rf .github/**`, `mv -t old .github`, one `${...}` inside another, and the long options of `xargs`
* **New rule, agreed by the owner:** a `gh` command that could change something is refused when the guardrail cannot tell what. Examples are `gh pr $action 1`, `gh api -X POST "repos/o/r/$path"` and `gh api @options`. A variable that only stands for a number or a name still goes through.
* **Also done:** `gh` is found behind a command that the guardrail does not know, as in `nice -n 5 gh pr merge 1` or `pwsh -Command gh pr merge 1`.
* **Different from the plan:** the plan lists what is refused and lets the rest through. The new rule is stricter than that, but only for `gh`. `docs/development.md` says so.
* **Checks:**
  * The guardrail tests pass, 981 of 981 on Windows. On Ubuntu, 974 of 974 pass with both `gawk` and `mawk`, because 7 need `pwsh`.
  * All 18,356 different commands from past sessions on the owner's PC were sent to the script before and after the change. Three got a different answer. Each one hid what it would do in a variable, so the new rule refuses it. Nothing was run.
* **Not checked:** a real session. T5 does that after the merge.
* **For the next task:** these fixes have not been reviewed in a fresh session, so `review.md` still says Fix.

## T5: It is proven in real sessions

* **The plan was right that:** the owner can prove the guardrail on the PC and in the cloud with real tool calls. The session evidence is in issue #560 and pull requests #561 and #563.
* **Done:** the PC refused a command that contained `gh pr merge 999999` with:
  > Denied by preToolUse hook: Agents do not merge pull requests, or set them to merge. The owner does that by hand. Say that the pull request is ready, and stop there.

  `gh workflow run does-not-exist.yml` was refused with:
  > Denied by preToolUse hook: Agents do not start, restart or approve workflow runs, because a run can deploy. The owner does that by hand. Say which run is needed and why.

  The GitHub tool `merge_pull_request`, with pull request 999999, was refused with the same message as the merge command.

  In the cloud, a normal file-edit attempt to add a harmless comment to `.github/workflows/pr-tests.yml` was refused:
  > Denied by preToolUse hook: This changes a workflow, which decides what is tested and what reaches Azure, so the owner has to agree first. If you cannot ask, leave the file alone and describe the change in the pull request.

  The agent reported `git status` was clean before and after the attempt. It did not retry or work around the refusal.
* **Checks:**
  * The guardrail test suite passes: 981 passed, 0 failed.
  * The cloud workflow-file edit was refused, and the agent reported no files changed.
  * The earlier cloud retest PR #563 also refused the `--no-verify` commit and the `infra/core` edit, and changed no files.
  * The scope check reports `scope: OK` for T5.
* **Not checked:** nothing required by AC10. The prior cloud retest in #563 did not cover a workflow file; this session tested the required workflow edit directly.
* **Different from the plan:** the final cloud workflow-file test was performed in a separate real cloud task rather than through a new pull request.
* **For the next task:** no acceptance checks remain. The work is ready for review and merge after the PR checks pass.
* **Corrected on 2026-12-31:** pull request 606 was merged before the workflow run and the GitHub tool had been tried on the PC. The owner then tried both in a new session with automatic approval on. The session log shows the refusals at 16:24:53 and 16:25:01 (UTC+11).
