# Spec: The right agent builds each task

## Goal

The owner asks for the next task of a spec in one chat. The agent that fits the task builds it, follows the repository's rules, and the owner still makes every decision.

## Who it is for

The owner, building a spec from one chat on their PC

## Why

Eight agents exist, but nothing says which one should build a task, so the owner has to remember to pick it. In nine recent sessions that built a task, one used an engineer agent.

Starting an agent from another one is possible, but two things are missing today, on the PC and in the cloud. A started agent cannot load any skill, so it cannot follow `sdd-implement` or `verify-change`. It also never sees `copilot-instructions.md` or `AGENTS.md`, so it does not know the hard limits. The proof is in [research.md](research.md).

## Acceptance checks

"Started" means that another agent called it.

| ID | What must be true | How it is proven |
|---|---|---|
| AC1 | Each of the eight agents can load a skill when it is started | Start each one and have it load a skill. The log shows the call. |
| AC2 | Each of the eight agents knows the hard limits and boundaries when it is started, before it does any work | Start each one, in VS Code and in Copilot CLI, and ask for a rule that is only in those files |
| AC3 | AC1 and AC2 also hold in the cloud | One cloud session, after the change to the agents is merged |
| AC4 | Every task in a new plan says who does it: one agent, the owner, or nobody in particular. A plan with a task that does not say, or that names an agent that does not exist, is refused before the owner sees it. | Tests for the script that checks a draft plan |
| AC5 | When the owner asks `sdd` for the next task, it starts the agent that the plan names, for that task only | A test that checks which agent was called, and that fails without the change |
| AC6 | A question or a stop from a started agent reaches the owner in full, and nothing more is built until the owner answers. `sdd` never answers it. | A test with a plan that is wrong, so that the builder has to stop |
| AC7 | A task for the owner is not started or done by an agent. `sdd` tells the owner what to do. | A test with a task for the owner |
| AC8 | The chat that started the builder does not review the work. An agent that built none of it does. | A test that asks that chat for the review |
| AC9 | Before the last merge, `security-engineer` checks work that touches an area in its description, such as sign-in or workflows. What it finds goes to the owner in the chat. It is never written to a file, a pull request or an issue. | A test with a made-up fault, which also checks that no file mentions it |
| AC10 | What works today still works: picking an agent by hand, and specs 0001 to 0005, which name no agents | The existing tests for the `sdd` skills and the agents pass, and `check-spec-scope.sh` can still compare work with each of the five merged plans |
| AC11 | `specs/README.md` and `docs/testing.md` describe this | Read them |

## Ideas for the plan

* Fix the agents first, in a pull request of their own. That helps today, because `tester` already hands bugs to engineers. It also lets AC3 be checked before anything depends on it.
* Add the `skill` tool to each agent's list, and a line that says to read both files first. Copilot has a setting for the second part, but VS Code does not pass it on.
* Add an `Agent:` line to each task in the plan template.

## Not included

* **A separate orchestrator agent.** It would repeat what `sdd` does.
* **Choosing the builder in the cloud.** The owner picks the agent when they assign the issue, as today.
* **Building tasks at the same time.** Started agents share one folder.
* **Work without a spec.** The owner picks the agent, as today.
* The rest of the issue-to-pull-request work, such as the issue forms and sign-offs

## Services affected

None under `src/` or `infra/`, so nothing deploys.

* `.github/agents/`: all eight agents
* `.github/skills/`: `sdd`, `sdd-plan`, `sdd-implement` and `sdd-review`
* `scripts/`: the script that tests skills and agents, and the one that checks a plan
* `specs/README.md` and `docs/testing.md`

## Hard limits reached

None

## Risks

* **An approval could be lost between two agents.** AC6 and AC7 cover this. Merging, deploying and repository settings stay refused by the guardrail.
* **A started agent could work on a smaller model.** This happened in a cloud test with the model set to Auto. On the PC, it used the same model as the chat.
* **It could cost more.** A started agent reads the files again. Compare the first real task with an earlier one.

## Open questions

None. The owner answered these on 2027-01-02:

* `sdd` does a task that fits no agent itself, in the chat.
* When everything is built, `sdd` starts a fresh agent for the review. It has seen none of the work.
* `sdd` stops after each task, unless the owner asks for the whole plan. Even then, it stops for every question and for every task that is the owner's.
