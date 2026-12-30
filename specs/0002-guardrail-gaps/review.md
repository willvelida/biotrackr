# Review: Agents cannot merge, deploy or change repository settings

**Verdict:** Fix, 2026-12-31

The plan is right and most of the work is sound. But some ordinary ways to write a `gh api` call still get through, so AC1 to AC5 are not fully met. AC10 cannot be proven until this is merged, as the plan says.

Reviewed at `d3ffa00`, against the spec and plan on `origin/main`.

## Acceptance checks

"The guardrail tests" are `bash .github/hooks/scripts/guardrails.test.sh`. "Sent to the guardrail" means that the text of a command was given to `guardrails.sh`, and the command was not run.

| ID | Result | Proof |
|---|---|---|
| AC1 | Failed | `gh pr merge` is refused in every form tried. `gh api -X PUT repos/$(...)/pulls/1/merge` goes through. See finding 3. |
| AC2 | Failed | `gh run rerun` and `gh workflow run` are refused. `gh api -X POST repos/o/r/actions/runs/$(...)/approve` goes through. See finding 3. |
| AC3 | Failed | Edits, deletes and moves are a question on Windows and refused without `--can-ask`. An API call that hides the file name goes through. See findings 2 and 5. |
| AC4 | Failed | The `gh` commands and the listed addresses are refused. `gh api -X PATCH "repos/$REPO"` goes through. See finding 1. |
| AC5 | Failed | `curl`, `wget` and the PowerShell web commands are refused. `gh api` has the gaps in findings 1 and 3. |
| AC6 | Proven | The guardrail tests cover every tool in the plan, with three forms of its name. The field names match the live definitions of `merge_pull_request`, `push_files`, `delete_file`, `run_artifact_action` and `set_artifact_automation`. |
| AC7 | Failed | Every form in the plan is caught. `$a, $b = gh pr merge 1` is not. See finding 4. |
| AC8 | Proven | The guardrail tests pass, and 23 more everyday commands sent to the guardrail all went through |
| AC9 | Proven | The only existing test that changed is the one for `pr-tests.yml`. The rest pass. |
| AC10 | Not proven | Needs a real session after the merge. T5 does that. |
| AC11 | Failed | One kind of refusal is missing from `docs/development.md`. See finding 6. |

The tests catch the fault. Run against the script and settings on `origin/main`, 370 of the new tests fail: 338 with "got: pass", and 32 because the matcher does not list the tool.

## Findings

### High: settings can be changed when a variable holds the repository

* **Where:** `.github/hooks/scripts/guardrails.sh:624-630`
* **What happens:** `gh api -X PATCH "repos/$REPO" -f visibility=private` and `gh api -X DELETE repos/$REPO` both go through. So do `${REPO}` and a leading `/`. The plan says that one variable can stand for `<owner>/<repo>`, but that only works when more of the address follows it.
* **What would settle it:** any change to `repos/<variable>` with nothing after it is refused, with tests that fail today. `gh api repos/$REPO` still goes through.

### High: a file can be committed through the API without showing its name

* **Where:** `.github/hooks/scripts/guardrails.sh:648`
* **What happens:** `gh api -X PUT "repos/o/r/contents/$path" -f content=y` goes through, and so does `contents/.github/$f`. The file could be a workflow. AC3 says that a call like this is refused everywhere.
* **What would settle it:** a change to `/contents/` is refused when the path has a variable or a command in it, with tests that fail today. `contents/README.md` still goes through.

### High: a command inside the address hides the rest of it

* **Where:** `.github/hooks/scripts/guardrails.sh`, in `split_commands` and `check_api`
* **What happens:** these all go through:
  * `gh api -X PUT repos/$(gh repo view ...)/pulls/1/merge`
  * `gh api -X PUT repos/o/r/pulls/$(gh pr view ...)/merge`
  * `gh api repos/o/r/actions/runs/$(cat id)/approve -X POST`
  * the same with backticks
  * `gh api -X POST "repos/o/r/actions/runs/$(gh api repos/o/r/actions/runs ...)/rerun"`, which is in quotes but has a `/` in the inner command

  Without quotes, the parser cuts the command at the bracket, so everything after it is lost, including `-X`. The plan covers this for a GraphQL query, but the code does not do it for an address. Looking up a number this way is a normal thing for an agent to write.
* **What would settle it:** each of these is refused, wherever the method is written, with tests that fail today. Reads with a command in the address still go through.

### Low: saving a result in two variables hides the command

* **Where:** `.github/hooks/scripts/guardrails.sh:814-822`
* **What happens:** `$a, $b = gh pr merge 1` goes through.
* **What would settle it:** it is refused, with a test that fails today.

### Low: some commands that write a file are not checked

* **Where:** `.github/hooks/scripts/guardrails.sh`, in `check_command`
* **What happens:** `curl -o .github/workflows/pr-tests.yml <url>` and `perl -pi -e s/a/b/ .github/workflows/pr-tests.yml` go through. This is not new, because `main` does the same for `deploy-*`. But AC3 says any change, and the spec does not list these as left out.
* **What would settle it:** they are a question on Windows and refused elsewhere, or the owner adds them to "Not included".

### Low: the developer guide leaves out one refusal

* **Where:** `docs/development.md:22-24`
* **What happens:** it does not say that API calls which commit files without showing which ones are refused. That is part of AC3, and AC11 asks for everything that is refused.
* **What would settle it:** the guide says so, and says to commit with `git`.

## Outside the plan

`scope: OK. All 5 changed files are inside specs/0002-guardrail-gaps/plan.md on origin/main.`

## Not checked

* **Real sessions (AC10).** T5 does this after the merge.
* **The name of the merge action in `run_artifact_action`, and of the merge option in `set_artifact_automation`.** They come from a live pull request, and none is open. T5 only tries `merge_pull_request`.
* **CI.** No pull request is open. `PR tests` runs the guardrail tests on Ubuntu. Here they passed on Windows (692 of 692) and on Ubuntu in WSL (685 of 685, without the 7 that need `pwsh`).
