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
