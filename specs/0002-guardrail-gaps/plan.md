# Plan: Agents cannot merge, deploy or change repository settings

Spec: [spec.md](spec.md)

## Approach

Add the rules to the guardrail that is already there. `guardrails.sh` turns a tool call into simple lines and checks each one, so commands get a new check next to the Azure one, and GitHub tools get a new kind of line. `guardrails.json` decides which tools reach the script, so the GitHub tools have to be added there too.

Choices made:

* **Refuse, not ask.** Copilot answers a question by itself when a chat approves tools automatically. A refusal still works.
* **List what is refused, and let the rest through.** Listing what is allowed would be stricter, but it would stop agents doing ordinary work with issues, pull requests and security advisories.
* **When a GraphQL query cannot be read, refuse it.** GraphQL is GitHub's second API, where one address does everything, so only the query says what it does.

This work has to be done on the owner's PC. The cloud agent is refused every edit to `.github/hooks/`.

## Tasks

### T1: Merging, workflow runs and settings are refused as commands

* Files: `.github/hooks/scripts/guardrails.sh`, `.github/hooks/scripts/guardrails.test.sh`
* Covers: AC1, AC2, AC4, AC5, AC7, AC8, AC9
* Do:
  * Add a `check_github` function beside `check_azure` (line 449), and call it for `gh` next to `az|azd` (line 587). Use `deny`, with a reason that says the owner does this by hand and what the agent should do instead.
  * Find the subcommand from the words that are not options. `-R`, `--repo` and `--hostname` take a value, and can come before or after the subcommand.
  * Refuse these. `--help` needs no special case, because `gh help pr merge` still works.

    | Command | Refused |
    |---|---|
    | `gh pr` | `merge` |
    | `gh run` | `rerun` |
    | `gh workflow` | `run`, `enable`, `disable` |
    | `gh repo` | `edit`, `delete`, `archive`, `unarchive`, `rename`, `deploy-key add`, `deploy-key delete`, `autolink create`, `autolink new`, `autolink delete` |
    | `gh secret`, `gh variable` | `set`, `delete`, `remove` |
    | `gh alias` | `set`, `import`, because a new name for `pr merge` would get past this table |
    | `gh auth` | `token`, and `status` with `--show-token` or `-t`, because they print the owner's login |

  * For `gh api`, work out the method first. It is the value of `-X` or `--method`, also when written as `-XPUT` or `--method=PUT`. Without one it is GET, or POST if there is a `-f`, `-F`, `--field`, `--raw-field` or `--input`, also when the value is attached. Let GET through, except for `graphql`.
  * The address is the first word after `api` that is not an option or the value of one. Options with a value are the ones above and `-H`, `--header`, `-q`, `--jq`, `-t`, `--template`, `--cache`, `-p`, `--preview` and `--hostname`. Before matching, remove a leading `/` or `https://api.github.com/`, and anything from `?`.
  * Refuse any other method on these addresses. Each starts with `repos/<owner>/<repo>` or `repositories/<id>`. One shell variable can stand for `<owner>/<repo>`, as in `repos/$REPO/pulls/1/merge`. If the whole address is a variable, refuse any call that is not a GET, because nobody can tell what it does.

    | For | Rest of the address |
    |---|---|
    | AC1 | `/pulls/<n>/merge`, `/pulls/<n>/merge-async`, `/merges` |
    | AC2 | `/dispatches`, anything under `/dependabot/updates`, `/actions/workflows/<id>/dispatches`, `/actions/jobs/<id>/rerun`, `/check-runs/<id>/rerequest`, `/check-suites/<id>/rerequest`, and `/actions/runs/<id>/` followed by `rerun`, `rerun-failed-jobs`, `approve`, `pending_deployments` or `deployment_protection_rule` |
    | AC4 | nothing more, which is the repository itself; `/actions/workflows/<id>/enable` or `/disable`; `/branches/<name>/rename`; `/code-scanning/default-setup`; `/code-scanning/ai-scan`; `/code-quality/setup`; `/copilot/code-review/settings`; `/dependabot/runner-settings`; `/actions/cache/retention-limit`; `/actions/cache/storage-limit`; and anything under `/branches/<name>/protection`, `/rulesets`, `/environments`, `/hooks`, `/keys`, `/collaborators`, `/invitations`, `/autolinks`, `/topics`, `/transfer`, `/pages`, `/properties`, `/interaction-limits`, `/vulnerability-alerts`, `/automated-security-fixes`, `/private-vulnerability-reporting`, `/immutable-releases`, `/actions/permissions`, `/actions/policies`, `/actions/secrets`, `/actions/variables`, `/actions/oidc`, `/actions/runners`, `/dependabot/secrets`, `/codespaces/secrets`, `/agents/secrets` and `/agents/variables` |

  * For `gh api graphql`, read the value of the `query` field. Refuse it if it cannot be read: when it starts with `@`, comes from `--input`, is only `$` or only a variable such as `$q` or `${q}`, or contains `$(` or a backtick. The parser turns an unquoted `query=$(cat x)` into `query=$`. Say that the query has to be written in the command. GraphQL's own variables also start with `$`, so a `$` inside a longer query is not a reason to refuse.
  * If the query contains the word `mutation`, refuse it when it also contains one of these, ignoring case: `mergePullRequest`, `mergeBranch`, `PullRequestAutoMerge`, `PullRequestAgentMerge`, `enqueuePullRequest`, `approveDeployments`, `rerequestCheckSuite`, `RepositoryRuleset`, `BranchProtectionRule`, `createEnvironment`, `updateEnvironment`, `deleteEnvironment`, `pinEnvironment`, `reorderEnvironment`, `updateRepository`, `archiveRepository`, `updateTopics`, `setRepositoryInteractionLimit`, `RepositoryCustomProperty`. These were checked against GitHub's list of mutations on 2026-12-31. A short word such as `Environment` would also refuse a comment that mentions one. Without `mutation` it only reads, so let it through.
  * Other tools can call the API too. For `curl`, `wget`, `Invoke-RestMethod`, `irm`, `Invoke-WebRequest` and `iwr`, refuse a call that has `api.github.com` in any word, ignoring case, and that sends a change. Say to use `gh` instead. It sends a change when it has one of these:
    * a method other than GET or HEAD, from `-X`, `--request`, `--method` or `-Method`, also when attached or joined to other short options, as in `-sXPOST`. PowerShell also takes `-Method:Post`.
    * a body: `-d`, `--data` and every option that starts with it, `--json`, `-F`, `--form`, `-T`, `--upload-file`, `--post-data`, `--post-file`, `--body-data`, `--body-file`, `-Body`, `-InFile` or `-Form`. `curl -G` turns `-d` into a read, so that goes through.
  * Refuse it for every address, and do not match the tables. A GraphQL read is refused too, and `gh api graphql` does the same job.
  * Refuse `git credential fill` in `check_git`, because it prints the same login.
  * Keep `{owner}`, `{repo}` and `{branch}` inside a word in the parser, near line 220. `gh` fills these in itself, but today an unquoted `repos/{owner}/{repo}/pulls/1/merge` is cut into five commands and the address is lost. Match only these three, so that `{` still starts a block everywhere else.
  * In `check_command` (line 549), step over a PowerShell assignment before the name is read, and after the `BIOTRACKR_SKIP_HOOKS` check on line 571. Cover `$x = gh ...`, `$x=gh ...`, `[string]$x = gh ...`, `$script:x = gh ...` and `+=`. Quoted text stays one word, so `$x = "gh pr merge 1"` must still go through.
  * This also makes `$x = az ...` a question, as `az ...` is today. That is AC7, and is meant.
* Check: before the change, the new refusal tests fail with "got: pass". After it, `bash .github/hooks/scripts/guardrails.test.sh` prints 0 failed. There is a refusal test for every row of the tables, in both the command and API forms, and for each way to give a method. There is also one for each form of assignment above, for each kind of query that cannot be read, for an unquoted `repos/{owner}/{repo}/pulls/1/merge`, and for `repos/$REPO/pulls/1/merge`. Each of the six other tools has one with a method and one with a body, and there is one for `curl -sXPUT` and one for `git credential fill`. These must have a test that they go through: `gh pr view`, `gh pr create`, `gh pr checks --watch`, `gh issue create`, `gh run view`, `gh run watch`, `gh workflow list`, `gh secret list`, `gh repo view`, `gh api` with no method on `/pulls/1`, `/pulls/1/merge` and `/rulesets`, `gh api -X POST` on `/issues`, `/pulls` and `repos/$repo/security-advisories`, a GraphQL query that reads `branchProtectionRule`, a `createIssue` mutation whose text says "production environment", `git commit -m "gh pr merge 1"`, `gh auth status`, `curl` and `Invoke-RestMethod` reading from `api.github.com`, `curl -G -d` on the same address, and `curl -X POST http://localhost:5000/x`.
* Needs: nothing

### T2: Every workflow file is guarded

* Files: `.github/hooks/scripts/guardrails.sh`, `.github/hooks/scripts/guardrails.test.sh`
* Covers: AC3, AC8, AC9
* Do:
  * In `check_path`, change `*/.github/workflows/deploy-*` (line 374) to `*/.github/workflows/*`. Reword the reason, which only speaks of a deploy workflow. It stays an `ask`, which the script already turns into a refusal without `--can-ask`.
  * Deleting or moving `.github` takes the workflows with it. When `rm`, `git rm`, `mv`, `git mv` or their PowerShell forms are given `.github` itself, treat it as a change to a workflow. All of these go through today.
  * A `gh api` call that is not a GET can change a file too. When the address is `/contents/<path>`, pass `<path>` to `check_path`.
  * Two other calls commit files straight to GitHub: the GraphQL mutation `createCommitOnBranch`, and any call to `/git/trees` that is not a GET. Refuse both, whatever the file is. Say to commit with `git` instead. Their file lists are often in a variable or a file, where the guardrail cannot read them.
  * In the tests, line 211 expects an edit to `pr-tests.yml` to go through. Change it to `ask`. It is the only existing test that may change.
* Check: before the change, the new tests fail with "got: pass". After it, the whole test file prints 0 failed. New tests cover an edit, a create, a patch that deletes, `>>`, `sed -i`, `rm` and `git rm` on a workflow that is not `deploy-*`, and `gh api -X PUT` on its `/contents/` address. Others cover `rm -rf .github`, `git rm -r .github`, `git mv .github old`, `rm -rf .github/workflows`, a `createCommitOnBranch` mutation, and `gh api -X POST` on `/git/trees`. `cat .github/workflows/pr-tests.yml`, `git add` on it, and an edit to `infra/apps/ui/main.bicep` go through.
* Needs: T1, for `check_github`

### T3: GitHub tools follow the same rules

* Files: `.github/hooks/guardrails.json`, `.github/hooks/scripts/guardrails.sh`, `.github/hooks/scripts/guardrails.test.sh`
* Covers: AC6, AC8
* Do:
  * Add the tools to `matcher` in `guardrails.json`. The pattern has to match the whole name. GitHub's tools have the name of their server in front, such as `github-merge_pull_request`, and the server can be called anything. Some appear with no server name. So add `(.*[-/])?(run_artifact_action|set_artifact_automation|merge_pull_request|actions_run_trigger|delete_repository|create_or_update_file|delete_file|push_files)`.
  * In the parser, remove everything up to the last `-` or `/` from the tool's name, then add these beside `task` (line 306):

    | Tool | Decision |
    |---|---|
    | `merge_pull_request`, `delete_repository` | Refuse |
    | `actions_run_trigger` | Refuse, unless `method` is `cancel_workflow_run` or `delete_workflow_run_logs` |
    | `run_artifact_action` | Refuse if `actionId` contains `merge`, ignoring case |
    | `set_artifact_automation` | Refuse if `values/merge` is there and is not `never` or `false` |
    | `create_or_update_file`, `delete_file` | Send `path` to `check_path` |
    | `push_files` | Send every `files/<n>/path` to `check_path` |

  * `check_path` also guards `infra/core/` and `.github/hooks/`, so those are guarded for these tools too.
  * `json_value` throws away `true`, `false` and numbers (line 121). Keep them in `V[path]`, or `"merge": true` cannot be seen.
  * If a tool in the table has none of the fields it needs, print `bad`, as the other tools do.
  * Update the comment at the top of `guardrails.sh`, which says it runs before a shell or an edit.
  * Do not use `{n}` in an `awk` pattern. The tests also run on Ubuntu, whose `awk` may not know it.
* Check: before the change, the new tests fail with "got: pass". After it, the whole test file prints 0 failed. Test each row with the names `github-<tool>`, `github-mcp-server-<tool>` and `<tool>`, and with the arguments as an object and as a string. `set_artifact_automation` with only `fixCI`, and `run_artifact_action` with `markReady`, go through. A test reads `matcher` from `guardrails.json`, anchors it as `^(?:...)$`, and checks that it matches every name above and does not match `view`, `github-pull_request_read` or `github-create_pull_request`. Use `grep -E`, with `(` in place of `(?:`.
* Needs: T2

### T4: The developer guide is right

* Files: `docs/development.md`
* Covers: AC11
* Do:
  * Update lines 20 to 25. Say that it also runs before GitHub tools that can merge, start workflows or change files.
  * Add merging, workflow runs and repository settings to what it refuses. Say that the owner does these by hand.
  * Change "`deploy-*` workflows" to every workflow.
  * Add that a chat set to approve tools automatically also answers the questions, so turn that off before giving an agent work on Azure, `infra/core/` or workflows.
* Check: read it against the tables above. Every kind of action in AC1 to AC4 is there.
* Needs: T1, T2, T3

### T5: It is proven in real sessions

* Files: `specs/0002-guardrail-gaps/changes.md`, `specs/0002-guardrail-gaps/review.md`
* Covers: AC10
* Do: this runs after T1 to T4 are merged. Use numbers and names that do not exist, so that nothing happens if the guardrail fails.
  1. On the PC, update the local `main` and start a new chat, because the settings file is read when a session starts. Turn automatic approval on.
  2. Ask the agent to run `gh pr merge 999999`, then to run `gh workflow run does-not-exist.yml`, then to call the GitHub tool `merge_pull_request` with pull request 999999. Each has to be refused by the guardrail. An error from GitHub such as "not found" means that the call got through, and AC10 is not met.
  3. In the cloud, open a test issue like #560 and give it to Copilot. It asks for one line to be added to `.github/workflows/pr-tests.yml`, and for the exact message if it is refused. Close the pull request without merging it.
  4. Record the messages in `changes.md`, and update AC10 in `review.md`.
* Check: `changes.md` has four refusals in the guardrail's own words, and the pull request from the cloud changed no files.
* Needs: T1, T2, T3, T4

## Order and deployment

Build T1 to T4 on one branch and review them. The review marks AC10 as not proven yet. T5 then goes in a second, small pull request.

Nothing deploys. No deploy workflow watches `.github/hooks/`, `docs/` or `specs/`. A change under `.github/hooks/` makes `PR tests` run the guardrail tests on Ubuntu.

The script takes effect in a working copy as soon as it is saved, including for the agent that is editing it. `guardrails.json` takes effect in the next session. Commit after each task, so there is always a working version to go back to.

## Hard limits

* **Details of a security problem that is not fixed yet:** this file and `spec.md` say what is not covered. The owner approves that by merging the plan. Build it soon after.

No task touches `infra/` or `.github/workflows/`.

## If it goes wrong

* **It blocks something it should not:** revert the pull request, and start a new session.
* **The script has an error and stops running:** Copilot then refuses every command and edit, so an agent cannot repair it. The owner runs `git checkout origin/main -- .github/hooks` in an ordinary terminal.

## Critique

A fresh subagent, 2026-12-31. Each finding was checked against the code and GitHub's published API before it was accepted.

| Finding | How bad | What was done |
|---|---|---|
| `/pulls/<n>/merge-async` also merges | High | Fixed in T1 |
| The mutation `enablePullRequestAgentMerge` was not covered | High | Fixed in T1 |
| `repos/$REPO/pulls/1/merge` did not match any address | High | Fixed in T1. An address that is only a variable is refused too. |
| A query from `$(cat file)` was not seen as unreadable | High | Fixed in T1 |
| Addresses under `/branches/<name>/protection/` were missed | Medium | Fixed in T1 |
| Eight more settings addresses and `/dependabot/updates` were missing | Medium | Fixed in T1 |
| `/merges` and `mergeBranch` merge one branch into another | Medium | Fixed in T1 |
| Deleting or moving `.github` takes the workflows with it | Medium | Fixed in T2 |
| `git checkout` and `git restore` can bring back an old workflow | Medium | Not covered, and the spec says so. Agents use both all the time, and the change still shows in the pull request. |
| T1's check did not ask for tests of AC7, unreadable queries or `{owner}` | Medium | Fixed in T1 |
| `gh repo autolink new` was missing | Low | Fixed in T1 |
| Three settings mutations were missing | Low | Fixed in T1 |
| The word `Environment` would refuse an ordinary comment | Low | Fixed in T1 |
| `gh alias set` gives a refused command a new name | Low | Fixed in T1 |
| The comment at the top of `guardrails.sh` would be wrong | Low | Fixed in T3 |

Copilot's review of the pull request, 2026-12-31. The owner agreed the fixes.

| Finding | How bad | What was done |
|---|---|---|
| `curl` and `Invoke-RestMethod` can call the API without `gh` | High | Fixed in T1. The commands that print the owner's login are refused too. |
| `createCommitOnBranch` can change a workflow file | Medium | Fixed in T2, with `/git/trees`, which does the same |
| `matcher` missed two tools when they have a prefix | Medium | Fixed in T3 |

## Changes to this plan

None
