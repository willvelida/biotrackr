# Spec: Agents cannot merge, deploy or change repository settings

## Goal

A Copilot agent cannot merge a pull request, start or approve a workflow run, or change the repository's settings on GitHub. An agent cannot change a workflow file in the cloud, and a change made on the owner's PC cannot reach `main` unless the owner merges it.

## Who it is for

The owner, who is about to give agents larger pieces of work, on a PC and in Copilot's cloud agent

## Why

An agent on the owner's PC uses the owner's GitHub login, so GitHub cannot tell the two apart. `main` needs `PR tests` to pass but needs no approval, and the owner can approve their own deployments. `AGENTS.md` tells agents not to merge or deploy, but an instruction does not block anything.

A pull request also runs its own copy of `pr-tests.yml`, so an agent could edit the check that judges its work.

The guardrail in `.github/hooks/` can refuse an action, or ask the owner first. Checked on 2026-12-31:

* It let through every action in AC1, AC2 and AC4. In AC3, it only asked about `deploy-*` workflows.
* **Asking does not work when a chat approves tools automatically.** In the last 60 sessions on the owner's PC, 93 questions were approved that way, and the owner answered none. Refusing does work.
* It only looks at shell commands and file edits. Copilot also has GitHub tools that can merge, start workflows and change files.
* It misses a command whose result PowerShell saves, as in `$x = az ...`.

## Acceptance checks

| ID | What must be true | How it is proven |
|---|---|---|
| AC1 | It refuses to merge a pull request, or to set one to merge by itself | Guardrail tests that fail without the change |
| AC2 | It refuses to start a workflow run, start one again or approve one | Guardrail tests that fail without the change |
| AC3 | Changing or deleting any file in `.github/workflows/` is a question on Windows, and is refused everywhere else. An API call that commits files without showing which ones is refused everywhere. | Guardrail tests that fail without the change |
| AC4 | It refuses to change the repository's settings on GitHub, such as branch rules, secrets, environments, or turning a workflow on or off | Guardrail tests that fail without the change |
| AC5 | AC1, AC2 and AC4 hold for GitHub's own commands and for direct calls to its API, with `gh api` or another tool such as `curl` | Guardrail tests for both |
| AC6 | AC1 to AC4 hold when an agent uses a GitHub tool and not a command | Guardrail tests that fail without the change |
| AC7 | A guarded command is still caught when PowerShell saves its result in a variable | Guardrail tests that fail without the change |
| AC8 | These still go through: reading pull requests, issues, runs, settings and workflow files, watching checks, and creating a pull request or an issue | Guardrail tests |
| AC9 | Nothing else changes for commands and edits. Edits to `infra/apps/` and `infra/modules/` still go through. | The existing guardrail tests pass, except the one that expects an edit to `pr-tests.yml` to go through |
| AC10 | It works in real sessions, not only in tests | On the owner's PC with automatic approval on, an agent is refused a merge by command and by GitHub tool. In the cloud, an edit to `pr-tests.yml` is refused and no file changes. |
| AC11 | `docs/development.md` says what is refused, what is asked about, and that automatic approval answers the questions | Read it |

## Ideas for the plan

* Add the new rules to `guardrails.sh`, and the GitHub tools to the list in `guardrails.json`.
* Require an approval on `main`, or stop the owner approving their own deployments. GitHub would then enforce it, but the owner is the only maintainer and could not merge or deploy either.
* Give agents on the PC their own GitHub login with less access. This is stronger, but it is more to set up and look after.

## Not included

* The rest of `infra/`. A pull request, a `what-if` and a deployment approval all come between an edit there and Azure. Refusing it would also stop the cloud agent making fixes that the owner has agreed, such as #603.
* Making the existing questions, about Azure and `infra/core/`, work with automatic approval on. AC11 warns about it.
* A command hidden inside a script or an extension, or a web address held in a variable. The guardrail only reads the text of the command it is given.
* A command that the guardrail does not know, such as `find -delete`, `yq -i` or `[IO.File]::WriteAllText`. There is always another command that can change a file or start a program, so a list cannot be complete. A changed workflow still shows in the pull request. The owner agreed this on 2026-12-31, after the second review.
* Bringing back an old version of a workflow with `git checkout` or `git restore`. Agents use these all the time, and the change still shows in the pull request.
* Anything done outside Copilot

## Services affected

None under `src/` or `infra/`, so nothing deploys.

* `.github/hooks/`: the guardrail, its settings and its tests
* `docs/development.md`

## Hard limits reached

* **Details of a security problem that is not fixed yet.** This file has to say what is not covered, and the repository is public. Someone outside cannot use the gap directly, because it needs an agent that is signed in as the owner.

## Risks

* **It could block normal work.** A rule that is too wide would stop every agent. AC8 and AC9 limit this.
* **An agent cannot merge or start a deployment even when the owner tells it to.** The owner does those by hand, as `AGENTS.md` already says.
* **The cloud agent can no longer change any workflow**, even when the owner has agreed. Those changes have to be made on the PC.
* **Agents cannot start tests again either**, because the command does not say whether the run is a deployment.
* **It is not a complete barrier.** If the guardrail times out, Copilot lets the action through.

## Open questions

None. The owner answered these on 2026-12-31:

* Settings on GitHub are covered (AC4), and so are GitHub tools (AC6).
* Merging, workflow runs and settings are refused, because asking does not work with automatic approval on. Workflow edits stay a question on the PC.
