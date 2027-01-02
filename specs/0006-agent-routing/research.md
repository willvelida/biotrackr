# Research: choosing and starting agents

## In short

The `sdd` skills already plan, order and check the work, but nothing says which agent builds a task. The `sdd` skill can start an agent and get its answer back, and that agent can call `wearables-expert`. Two things have to be fixed first. An agent that another agent starts cannot load any skill, so today it could not follow `sdd-implement` or `verify-change`. It also never sees `copilot-instructions.md` or the root `AGENTS.md`, so it does not know the hard limits. Both are true on the PC and in the cloud.

The owner chose option 1 below on 2027-01-02, and wants every agent to be able to load skills.

Checked on 2027-01-02 at `a654dcb`. "Started" below means that another agent called it. "Picked" means that the owner chose it for the session.

## Findings

### Nothing names an agent for a task

* **Status:** Confirmed
* **Proof:** `.github/skills/sdd/SKILL.md:26` sends an unfinished task to `sdd-implement`, with no agent. The task format in `.github/skills/sdd-plan/assets/plan.md:11-17` has Files, Covers, Do, Check and Needs. Searching the `sdd` skills, `specs/README.md`, `AGENTS.md` and `copilot-instructions.md` for the names of the eight agents finds nothing.
* **Why it matters:** the owner has to remember to pick the right agent. In the local session logs since 2026-12-29, nine sessions used `sdd-implement`, and one of them had `backend-engineer` picked.

### A started agent cannot load a skill, because its file does not list the `skill` tool

* **Status:** Confirmed in VS Code, in Copilot CLI 1.0.130 on Windows, and in the cloud
* **Proof:** in VS Code, a started `backend-engineer` reported that it has no `skill` tool. In Copilot CLI, two throwaway agents were given the same question, which only a skill could answer:

  | Agent | How it ran | Result |
  |---|---|---|
  | `tools: ["read", "search"]` | Started | No skill tool |
  | `tools: ["read", "search", "skill"]` | Started | Loaded the skill |
  | `tools: ["read", "search"]` | Picked | Loaded the skill |

  Line 4 of all eight files in `.github/agents/` has no `skill`.

  In the cloud (#630), a started `backend-engineer` had no `skill` tool. The built-in `general-purpose` agent, which gets every tool, loaded the same skill.
* **Why it matters:** all eight agents are told to load skills, such as `backend-engineer.agent.md:13` and `:21`. Only `wearables-expert.agent.md:11` says what to do if one does not load. This is already a fault today, when `tester` hands a bug to an engineer.

### Adding `skill` to the agent files should also work in the cloud

* **Status:** Likely. The cloud treats the tool list in the same way as the PC, but an agent with the change has not run there.
* **Proof:** [GitHub's reference](https://docs.github.com/en/copilot/reference/custom-agents-configuration) says that the cloud gives an agent only the tools on its list, and the test above shows it. The cloud log shows that it runs the Copilot CLI package. The [page on skills](https://docs.github.com/en/copilot/concepts/customizations/agent-skills) says that the cloud agent supports them, but not whether started agents do.
* **Why it matters:** it needs one check in the cloud after the merge. It cannot be tested before, because of the next finding.

### The cloud takes its agents from `main`

* **Status:** Confirmed
* **Proof:** a branch had three new agent files, and a cloud session was started on it (#629). None of them could be started, and the log listed only the eight on `main`. Instructions and skills did come from the branch (#630).
* **Why it matters:** a change to an agent file has no effect in the cloud until it is merged.

### A started agent does not get the repository's instructions

* **Status:** Confirmed in VS Code, in Copilot CLI and in the cloud
* **Proof:** the [CLI reference](https://docs.github.com/en/copilot/reference/copilot-cli-reference/cli-command-reference#repository-custom-instructions-for-subagents) says so. In VS Code, the log of a started `backend-engineer` has its own instructions, but neither file. In Copilot CLI and in the cloud, a started agent could not repeat a test line that was added to each file. The main session could.
* **Why it matters:** those files hold the hard limits, the boundaries, the build rules and the C# conventions. Seven of the eight agents mention the hard limits, but only `security-engineer.agent.md:35` is told to read them first. The guardrail still applies, but it covers only part of that list.

### The setting that adds the instructions does not work in VS Code

* **Status:** Confirmed for Copilot CLI by a test. Confirmed for VS Code from its documentation only.
* **Proof:** with `include-custom-instructions: true`, a started agent in Copilot CLI repeated both test lines. [VS Code's reference](https://code.visualstudio.com/docs/agents/reference/custom-agent-file-reference#_copilot-specific-configuration) says that it does not pass this field on.
* **Why it matters:** a sentence in each agent file that tells it to read both files first works everywhere. The setting does not.

### In the cloud, started agents can run on a smaller model

* **Status:** Confirmed for a session with the model set to Auto. Unknown for a session where the owner picked a model.
* **Proof:** in #630 the main session ran on `gpt-6.1-terra`, and both started agents on `mai-code-2-flash`. In VS Code, started agents used the same model as the main session. No agent file sets a model.
* **Why it matters:** a builder on a small model could do worse work than the owner expects.

### The agent test script refuses the `skill` tool

* **Status:** Confirmed
* **Proof:** `scripts/run-skill-evals.ps1:167` lists the tools it accepts, and `skill` is not one. It reports any other name as "not a tool Copilot knows".
* **Why it matters:** the script has to change together with the agents, or their `check` mode fails.

### A started agent can call `wearables-expert`

* **Status:** Confirmed in VS Code on Windows
* **Proof:** a started `backend-engineer` was asked about a Garmin field. The session log shows the call to `wearables-expert` under the engineer's own ID, and the answer came back.
* **Why it matters:** `sdd` can start an engineer without asking the device questions itself. `azure-platform-engineer` has no `agent` tool, so it cannot call anyone.

### A started agent cannot ask the owner anything

* **Status:** Confirmed for `backend-engineer`
* **Proof:** it has no tool for asking, and said that it could only put a question in its reply. The reply goes to the agent that started it.
* **Why it matters:** `sdd-implement` stops with a question for the owner (`SKILL.md:50`). If `sdd` answers that question, the owner's approval is lost. Spec 0002 found that automatic approval had already answered 93 questions in 60 sessions, so the rule has to be written down and tested.

### The guardrail also runs for started agents

* **Status:** Confirmed that the hook runs. Likely that it refuses in the same way, because no refusal was tried.
* **Proof:** the session log has `preToolUse` hooks under the started agent's ID.
* **Why it matters:** starting agents should not open a way round spec 0002.

### Most tasks fit one agent, but not all

* **Status:** Confirmed from the 23 tasks in specs 0001 to 0005
* **Proof:** each task's Files list, compared with the area in each agent file:

  | Kind of task | Count | Example |
  |---|---|---|
  | Mainly one agent's area | 13 | 0003 T1, `src/Biotrackr.Vitals.Svc/` |
  | Two areas that must change together | 1 | 0001 T2, a service and its Bicep |
  | No agent's area | 4 | 0005 T5, documents and a skill |
  | The owner, or a check in real use | 5 | 0004 T5, the real login |

* **Why it matters:** the plan needs a way to say "the owner" and "no particular agent". A task with two areas needs one agent and not two, which already works: with an approved plan, "the task's Files list decides what you may change, even outside your area" (`backend-engineer.agent.md:13`).

### `security-engineer` cannot write to a spec

* **Status:** Confirmed
* **Proof:** `security-engineer.agent.md:21` limits it to two folders under `docs/scratch/`, and a hook refuses the rest. When another agent calls it, it gives its report and stops (`:77`).
* **Why it matters:** `sdd` has to act on its report. The repository is public, so a problem that is not fixed yet must go to the owner in the chat, and not into `review.md` or a pull request.

### The review rule does not cover a session that only started the builder

* **Status:** Confirmed
* **Proof:** `sdd-review/SKILL.md:14` says that a conversation that "did not write the code" can review it. A session that started an engineer did not write the code, but it chose the work and read the engineer's report.
* **Why it matters:** read literally, `sdd` could build and review in one session. The spec has to say whether that counts as fresh eyes.

### An `Agent:` line does not break the scope check

* **Status:** Confirmed
* **Proof:** `scripts/check-spec-scope.sh --plan` passed a plan with `* Agent:` after both kinds of Files list.
* **Why it matters:** old plans and the script can stay as they are. The script would not notice a missing or misspelled agent unless a check is added.

### The choice of agent can be tested

* **Status:** Confirmed
* **Proof:** a test can check which agent was called, as `.github/agents/evals/backend-engineer.json:49` does. `sdd` has four tests in `evals/evals.json`, and none of them builds a task.
* **Why it matters:** `sdd` needs new tests for this, because the old ones would pass without it.

## What the work would touch

| Service or file | Why |
|---|---|
| `.github/agents/*.agent.md` | Add the `skill` tool, and say to read the repository's instructions first |
| `scripts/run-skill-evals.ps1` | Accept `skill` as a tool |
| `.github/skills/sdd-plan/` | Name an agent for each task, and have the critique check it |
| `.github/skills/sdd/` | Start the agent, pass on its questions, and call `security-engineer` |
| `.github/skills/sdd-review/SKILL.md` | Say who counts as fresh eyes |
| `scripts/check-spec-scope.sh` and its test | Only if a missing agent should fail the check |
| `specs/README.md`, `docs/testing.md` | Describe it |

No service under `src/` and nothing in `infra/` changes, so nothing deploys. No hard limit is reached.

## Where the documents are wrong

* The agent files say to load skills. That does not work when the agent is started by another one.
* GitHub's reference says that an agent comes from "that repository and branch". A new agent on a branch could not be started.
* `scripts/run-skill-evals.ps1:167` says that `skill` is not a tool Copilot knows. It is.

## Options

1. **`sdd` starts the agent named in the plan (recommended).** The owner stays in one chat, and the approval rules stay in one place. It needs both fixes to the agent files, and a firm rule that `sdd` never answers for the owner.
2. **`sdd` only says which agent to pick, and the owner starts it.** This works today, and the agent can ask the owner directly. It costs the owner a new session for every task, which is the step that gets forgotten now.
3. **A separate orchestrator agent,** as in [GitHub's exercise](https://github.com/skills/agent-orchestration-build-your-ai-dream-team). It would repeat what `sdd` already does, and the one in the exercise has no shell, so it could not check that a plan is approved.

In the cloud, the agent is chosen when the issue is assigned. Option 2 fits there, whichever is chosen for the PC.

Tasks would run one at a time. Started agents share one working folder, and most tasks in the five specs wait for an earlier one.

## Still unknown

* **Whether the `skill` change works in the cloud.** To find out, start one agent from a cloud session after the change is merged.
* **Which model a started agent uses in the cloud when the owner picks one.** The same session can show it.
* **What it costs.** A started agent reads the files again in its own context. Compare the first real task with an earlier one.
