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
