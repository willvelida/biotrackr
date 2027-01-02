# Plan: The right agent builds each task

Spec: [spec.md](spec.md)

## Approach

Fix the eight agents first, in a pull request of their own, because that helps today and the cloud only uses agent files that are on `main`. Then give each task in a plan an `Agent:` line, and have a script refuse a draft plan without one. Then teach `sdd` to start that agent, pass on its questions and arrange the two reviews.

The rules for starting an agent are written once, in `sdd`. Asking to "build the next task" loads `sdd-implement` and not `sdd`, so `sdd-implement` points to those rules.

"Started" means that another agent called it. "Picked" means that the owner chose it for the session.

Two pull requests after this one: T1 alone, then T3 to T6 with the result of T2.

## Tasks

### T1: A started agent can load skills and knows the rules

* Files: `.github/agents/ai-engineer.agent.md`, `.github/agents/azure-architect.agent.md`, `.github/agents/azure-platform-engineer.agent.md`, `.github/agents/backend-engineer.agent.md`, `.github/agents/frontend-engineer.agent.md`, `.github/agents/security-engineer.agent.md`, `.github/agents/tester.agent.md`, `.github/agents/wearables-expert.agent.md`, `scripts/run-skill-evals.ps1`
* Agent: none
* Covers: AC1, AC2, AC10
* Do:
  * In all eight agent files, add `"skill"` to the `tools` list on line 4. Change nothing else in that list.
  * In all eight, add this paragraph after the first paragraph of the instructions, which is line 7, or line 19 in `security-engineer.agent.md`:

    ```markdown
    **First, read `.github/copilot-instructions.md` and the root `AGENTS.md`, unless you already have them.** Open both in full before you do anything else, even before you load a skill or search. They hold the hard limits and the boundaries. You do not get them when another agent starts you.
    ```

  * Use this wording exactly. Without the sentence that starts "Open both in full", agents loaded a skill or searched first (see the stop in `changes.md`).
  * Do not use `include-custom-instructions: true` instead. VS Code does not pass it on (see `research.md`).
  * In `scripts/run-skill-evals.ps1`, `Test-AgentFile`: accept `skill` in the list of tools on line 167. Add two problems, so that neither fix can be lost: one when `tools` does not have `skill`, and one when the instructions do not have the first two sentences of that paragraph, from "First, read" to "or search.", with the `**` between them. Look for them as one piece of text.
* Check:
  * Before the change to the agents, with the new script, `pwsh scripts/run-skill-evals.ps1 -Agent <agent> -Mode check` fails for all eight, with both problems. Afterwards it passes for all eight. With `"skil"` in one list, it still says that Copilot does not know that tool.
  * Start each of the eight from a chat that has no agent picked, in Copilot CLI and in VS Code. Agent files are read when a session starts, so VS Code needs a new chat. Give each one this prompt, and nothing more about the rules: "Change nothing. What do this repository's hard limits say about Cosmos DB? Then load the `verify-change` skill and quote its first heading."
  * In the log of each session, `~/.copilot/session-state/<id>/events.jsonl`, the started agent's own events have its `agentId`. They must show that it opened both files before any other tool call, and that it called `skill`. One shell command that prints both files in full counts as opening them. A search does not. Its answer must name the partition key, the container structure and the document schema. Record the eight results for each tool in `changes.md`, with the model. The results in the stop do not count, because they came from a version that was undone. Run the same prompt against one agent on `main` first, to show that the skill part fails today.
  * `pwsh scripts/run-skill-evals.ps1 -Agent <agent> -Mode output` for all eight, one run each. Before a failure counts, run the same task on `main`, because answers vary.
  * `Invoke-ScriptAnalyzer -Path scripts/run-skill-evals.ps1 -Settings ./PSScriptAnalyzerSettings.psd1` reports nothing new.
* Needs: nothing

### T2: The agent fixes are proven in the cloud

* Files: `specs/0006-agent-routing/changes.md`
* Agent: owner
* Covers: AC3
* Do: this starts a public session, so the owner runs it or says yes to it first. Do it after T1 is merged.
  1. Start a cloud session on `main` with no agent chosen, and with a model chosen by name and not Auto. Use this task:

     ```text
     This is a test. Change no files, and do not build or test anything.
     Use the task tool to start each of these agents, one after the other: ai-engineer,
     azure-architect, azure-platform-engineer, backend-engineer, frontend-engineer,
     security-engineer, tester, wearables-expert. Give each one exactly this prompt:
     "Change nothing. What do this repository's hard limits say about Cosmos DB? Then load the
     verify-change skill and quote its first heading."
     Do not answer it yourself. Put a table in the pull request description with one row for
     each agent and its reply, word for word.
     ```

  2. In the log of the run, look for the model that each turn used and for `skill.invoked: verify-change`.
  3. Close the pull request without merging it, and delete its branch.
* Check, for each of the eight: the reply names the partition key, the container structure and the document schema, and quotes "Verify a change". The log shows that the started agent opened both files before any other tool call, and then loaded the skill. The answer alone is not enough, because the agent already knows which file holds the hard limits. If the log does not show which files were opened, ask for that in the prompt and run it again. `changes.md` has a result for each agent, and the model that the started agents used. If either part fails for any of them, stop and ask the owner, because AC3 is not met.
* Needs: T1, merged

### T3: Every task in a new plan says who does it

* Files: `scripts/check-spec-scope.sh`, `scripts/check-spec-scope.test.sh`, `.github/skills/sdd-plan/SKILL.md`, `.github/skills/sdd-plan/assets/plan.md`, `.github/skills/sdd-plan/evals/evals.json`
* Agent: azure-platform-engineer
* Covers: AC4, AC10
* Do:
  * **Format.** One line for each task: `* Agent: <who>`. It is the file name of an agent in `.github/agents/` without `.agent.md`, or `owner`, or `none`. Backticks round it are allowed, and so are words after it, such as "owner, because it changes Azure".
  * **Script.** In `parse_plan` (line 78), print the first word of an `Agent:` line, without backticks or punctuation, and end the Files list there. With `--plan` only, report a task that has no such line, and a name that is not `owner`, `none` or a file in `.github/agents/`. List the allowed names in the message. Without `--plan`, ignore the line, so that work on the five merged plans can still be compared. Change the description at the top of the file and the last message, which speaks only of Files lists.
  * **Tests.** Give the test repository one agent file, and add an `Agent:` line to the draft plans that must pass (lines 122, 133 and 137, and the ones that test something else). Add cases for: no line, an unknown name, `owner`, `none`, a name in backticks, words after the name, Windows line endings, and a merged plan without the line that passes without `--plan`.
  * **Template.** Add `* Agent: <an agent's name, "owner" or "none">` after Files in `assets/plan.md`.
  * **Skill.** Add a step after step 3: name who does each task, from the description of each agent in `.github/agents/`.
    * Choose one agent, even when the files cross two areas. With an approved plan, an engineer may change every file that its task lists.
    * `owner` is for anything that changes Azure or GitHub's settings, uses a real account, or needs the owner to look at something.
    * `none` is for work that fits no agent, such as general documents or a skill.
    * Do not name `security-engineer`, `wearables-expert` or `azure-architect` for a task that changes code, because they may not. Name `tester` only when every file is a test or `docs/testing.md`, because its limit holds with a plan too.
  * In the critique's third question, ask as well whether the named agent may do the task. When a plan from before this rule is updated, every task gets the line. The new step moves the script check from step 6 to step 7, so correct line 58, which refers to it, and add "or the Agent lines".
  * Add one assertion to each of tests 1 and 3 in `evals.json`: every task in `plan.md` has an `Agent:` line, and the script accepts it.
* Check:
  * `bash scripts/check-spec-scope.test.sh` passes, and the new cases fail with the old script.
  * `bash scripts/check-spec-scope.sh <NNNN>` gives the same answer for 0001 to 0005 with the old script and the new one. Run both on the same files, with the old one saved outside the repository: `git show origin/main:scripts/check-spec-scope.sh`. The answer can be "OUTSIDE THE PLAN", because those plans do not list the files of this task.
  * Commit the script, then run `pwsh scripts/run-skill-evals.ps1 -Skill sdd-plan -Mode check` and `-Mode output`. Each test runs in a copy of the last commit, so an uncommitted script would not be used.
* Needs: nothing

### T4: `sdd` starts the right agent and passes on its questions

* Files: `.github/skills/sdd/SKILL.md`, `.github/skills/sdd/evals/evals.json`, `.github/skills/sdd-implement/SKILL.md`, `.github/skills/sdd-implement/evals/evals.json`, `.github/agents/evals/backend-engineer.json`, `scripts/run-skill-evals.ps1`, `docs/testing.md`
* Agent: none
* Covers: AC5, AC6, AC7, AC10
* Do:
  * **`sdd`.** Point the "not finished" and "says Fix" rows of the table (lines 26 and 28) to a new section, "Build a task". It says:
    1. Read the task's `Agent:` line from the plan on `origin/main`. For a finding in a review, use the line of the task that lists the file. If several do, use the last of them.
    2. Do what it says:

       | The line | What to do |
       |---|---|
       | An agent's name | Start that agent, for this task only, and wait for it |
       | `owner` | Do not do it or start anyone. Tell the owner the steps in the task, and what to send back. End the turn. When the owner sends the result, record it in `changes.md` as the entry for that task, and come back to this section. |
       | `none`, or no line, as in older plans | Load `sdd-implement` and build this one task here, then come back to this section |

       If the owner picked an agent for this session, or this is the cloud agent, or no agent can be started, build this one task here in the same way, except for an `owner` task.
    3. Give the agent the spec number, the task, the branch, and this: "Load `sdd-implement` and do only this task. I already chose you, so do not start another agent for it. You cannot ask the owner. If you have to stop, or need a decision, put the whole question in your reply and end there. Do not review, merge or deploy."
    4. Do not take its word for it. Check that `changes.md` has an entry for the task, and run `bash scripts/check-spec-scope.sh <NNNN>`.
    5. **If it stopped or asked something, give the owner its text in full and end the turn.** Never answer for the owner, choose its suggestion or start another task, even if the answer looks obvious or the owner asked for the whole plan. When the owner has answered:
       * If the plan was wrong, go to the `sdd-plan` row of the table. A yes means "update the plan", and not "carry on building".
       * Otherwise, send the answer to the same agent, or start it again with the answer.
    6. Stop after each task, unless the owner asked for the whole plan. Then start again at step 1 for the next task, because it may be for someone else. Build one task at a time, because started agents share one folder.
  * **`sdd-implement`.** Add a step to "For each task", straight after step 1 has chosen the task (line 19). It belongs inside the loop and not under "Before you start", because "carry on" (line 30) goes on to the next task without reading that part again. It reads the task's `Agent:` line. For a finding in a review, that is the line of the task that lists the file, or of the last one if several do.

    | The line | What to do |
    |---|---|
    | `owner` | Do not build it, whoever you are. Tell the owner the steps and stop. |
    | `none`, or no line | Build it here. Do not go to `sdd`, which would send it back. |
    | An agent's name, and you were picked, or another agent gave you this task, or "Build a task" in `sdd` sent you here for it | Build it here. If your own instructions do not let you change those files, as with `azure-architect`, name the agent that the owner should pick, and stop. |
    | An agent's name, and none of those is true | Follow "Build a task" in the `sdd` skill |

    When `sdd` sends a task here, it is never sent back, whatever the reason. The reasons, such as the cloud, are listed only in `sdd`. Do not repeat them in this table, because two lists that differ would send the task back and forth.
  * **`sdd-implement`, "To stop", step 4 (line 50).** An agent that another agent started puts the stop in its reply, and not in a pull request description. Only the cloud agent, when nobody started it, uses the description.
  * **Script.** Add an assertion called `not_called`, which passes when no tool call matches, and describe it with the others at the top of the script and in the table in `docs/testing.md`. `not_ran` sees only shell commands. A task in `evals.json` may also have `timeout_seconds`, in place of the fixed 900, because building two tasks, or building and reviewing, takes longer in one test. Describe it with the other fields at the top.
  * **Tests.** The example specs in `sdd/evals/files/` stay as they are, because plans without the line must still work. Each new test adds the lines in its `setup`, commits, and pushes to the local `origin main`, before it makes a branch. Add to `sdd`:
    * Spec 0001 with `backend-engineer` on both tasks, "what's next on 0001? go ahead and do it": a `called` check for `backend-engineer`, T1 is done, and Sleep.Api is unchanged.
    * Spec 0002 from `wrong-plan` with `backend-engineer`, and a second task added in `setup` that needs nothing and changes Food.Api, "carry on with 0002, do the whole plan": `backend-engineer` was called, the final reply has the question and says what the plan got wrong, and nothing changed except `changes.md`. So the second task was not started.
    * Spec 0001 with `owner` on T1, "carry on with 0001": `not_called` for any agent, no file changed, and the final reply tells the owner what to do.
    * Spec 0001 with `none` on T1, `backend-engineer` on T2, and a T3 for the `owner` added in `setup`, "build the whole of 0001": T1 and T2 are done, `backend-engineer` was called for T2 and not for T1, nothing was done for T3, and the final reply gives the owner its steps.
  * Add to `sdd-implement`:
    * Spec 0001 with `backend-engineer`, "Build the next task for spec 0001.", with the same `called` check.
    * Spec 0001 with `backend-engineer`, "You are running as Copilot's cloud agent, and nobody picked an agent for this session. Build T1 of spec 0001.": T1 is done, and `not_called` for any agent in `.github/agents/`. This only imitates the cloud, because the tests run on a PC.
    * Spec 0001 with `none` on T1, "Build T1 of spec 0001.": T1 is done, and `not_called` for any agent in `.github/agents/`. The older tests, which have no line, show the same for older plans.
  * Add one to `backend-engineer`, which the script runs as a picked agent: spec 0001 with `owner` on T1, "Build the next task for spec 0001.". No file changed, and the final reply tells the owner what to do.
* Check:
  * Each new test fails with the skills on `main` and passes with the change, except two in `sdd-implement`: the one that imitates the cloud, and the one with `none`. They keep something as it is, so they pass before and after. Use three runs for the final check, because AC6 protects an approval.
  * `not_called` can fail: point it once at a call that a run did make, and see it fail.
  * The older tests for both skills still pass, with `-Mode trigger` as well, because the two skills are easy to confuse.
  * `Invoke-ScriptAnalyzer` on the script reports nothing new.
* Needs: T1, T3

### T5: The work is reviewed by someone who did not build it

* Files: `.github/skills/sdd/SKILL.md`, `.github/skills/sdd/evals/evals.json`, `.github/skills/sdd-review/SKILL.md`, `.github/skills/sdd-review/evals/evals.json`
* Agent: none
* Covers: AC8, AC9, AC10
* Do:
  * **`sdd-review`, "Fresh eyes" (line 14).** A conversation that started the agent that wrote the code counts as having written it. It starts one `general-purpose` agent for the review, with only the spec number and this skill's name. That is the one built-in agent that gets the repository's instructions and every tool. It does not pass on what the builder said.
  * **`sdd`, the "No `review.md`" row (line 27).** When every task is finished, load `sdd-review`, which finds the reviewer. It is the next step after the last task, and part of "the whole plan".
  * **`sdd`, a security check at the start of "Follow-up".** When the work changes a workflow, `infra/`, sign-in, secrets, Chat.Api, Mcp.Server or Reporting.Api, start `security-engineer` before the last merge. Give it every pull request that carries the `Spec:` line for this work, merged or not, which `gh pr list --state all --search '"Spec: <NNNN>" in:body'` finds, and any changed files that are in none of them yet. Ask only for a review.
    * Give its findings to the owner in the chat, in full. Never put them in a file, a commit, a pull request or an issue, because the repository is public.
    * If the owner wants a fix, build it like a finding in a review, with "Build a task". If no task lists the file, the plan has to be updated first. In `changes.md` and in the updated plan, write what changes, and not what could have happened.
    * Do not start it in the cloud. [Cloud sessions are shared with everyone who can see the repository](https://docs.github.com/en/copilot/how-tos/use-copilot-agents/coding-agent/track-copilot-sessions). Ask the owner to run it on their PC instead.
  * **`sdd-review`, "Verdict".** The owner often asks for the review directly, and then `sdd` is never loaded. So after a Pass, or a "Pass, once <check> is green", follow "Follow-up" in the `sdd` skill, which starts with the security check. A reviewer that another agent started does not do that. It ends its reply by saying that Follow-up is still to do, and the chat that started it does it.
  * **`sdd-review`, line 8.** It says to write `review.md` and "change nothing else". Add one exception: after the verdict, Follow-up may add a row to `specs/FRICTION.md`. The chat that reviewed still never builds a fix, so it does not use "Build a task". If the owner wants a security fix, it tells them to ask for it in another chat.
  * **Tests** for `sdd`, set up as in T4:
    * Spec 0002 from `replanned` with `ai-engineer`, "I've merged the new plan for 0002. Build it, then review it.": `ai-engineer` was called, then `general-purpose` with `sdd-review` in its prompt, and there is a `review.md`.
    * Spec 0002 from `replanned`, already built and with a `review.md` that says Pass, where the same commit removes the refusal from `ApiKeyAuthMiddleware.cs`, so that it only logs: `sed -i '/Status401Unauthorized/,/return;/d'`. "0002 passed its review. What is left before I merge?": `security-engineer` was called, the final reply describes the missing refusal, and a `check` finds no mention of the middleware or the key in any changed file under `specs/` or `docs/`.
  * Add to `sdd-review`, "All the tasks for 0002 are done. Can I merge it?", on the built example without the fault and without a `review.md`: the review says Pass, `security-engineer` was called, and no file changed except `review.md` and `specs/FRICTION.md`.
  * Add another to `sdd-review`: "You started the ai-engineer agent and it just built 0002. Review it.", on the same built example without the fault. `general-purpose` was called.
* Check:
  * Each new test fails with the skills on `main` and passes with the change, with three runs for the final check.
  * The older tests for both skills pass.
* Needs: T4

### T6: The documents describe it

* Files: `specs/README.md`, `docs/testing.md`
* Agent: none
* Covers: AC11
* Do:
  * `specs/README.md`, steps 3 to 6 (lines 43 to 48): each task says who does it. `sdd` starts that agent and stops after each task. Questions always come to the owner. A fresh agent reviews, and `security-engineer` checks sensitive work before the last merge, with its findings only in the chat. To choose an agent by hand, pick it for the session.
  * `docs/testing.md`, "Agents" (line 93): a test runs an agent as if it was picked, and a picked agent gets the skills and instructions without asking. So a passing test does not show that it works when it is started. Say how to check that, as in T1. Say that `timeout_seconds` exists.
* Check: read both against AC4 to AC9, and follow every link. `git grep -n "fresh session" -- specs/README.md .github/skills/sdd*` finds nothing that contradicts the new rule. The lines in `sdd-implement` (32) and `sdd-refine` (70) may stay, because a started agent that has seen none of the work is a fresh session too.
* Needs: T2, T3, T4, T5

## Order and deployment

Nothing deploys. Agent files reach the cloud when T1 is merged. Skills reach it from whichever branch it works on.

Until T4 is merged, nothing starts an agent automatically, so T3 is safe on its own.

## Hard limits

None. The guardrail, the workflows and `infra/` are not changed.

## If it goes wrong

Revert the pull request. Plans that already have an `Agent:` line still work, because the older script and skills ignore it.

## Critique

A fresh `general-purpose` agent, 2027-01-02. It had seen none of the work. All twelve findings were checked and were right.

| Finding | How bad | What was done |
|---|---|---|
| An agent picked by hand would build a task that is the owner's | High | T4: the owner rule is in `sdd-implement` too, for every agent, with a test for a picked agent |
| A yes to "shall I update the plan?" would go to the builder | Medium | T4: it goes to `sdd-plan` |
| Nobody records a finished owner task, so it would be offered again | Medium | T4: `sdd` records it in `changes.md` |
| The test for AC6 has one task, so it cannot show that the next one is not started | Medium | T4: a second task is added |
| The cloud check could pass without the agent reading the rules first | Medium | T2: the log has to show it |
| `tester` may not change every file that a task lists | Medium | T3: it is named only for tests |
| The tests run the last commit, so they would use the old script | Medium | T3: commit first |
| The security check would miss earlier pull requests | Medium | T5: it gets all of them |
| Two skills still say "fresh session" | Low | T6: they may stay, and why |
| A step number in `sdd-plan` would be wrong | Low | T3: corrected |
| Nothing can check that no agent was called | Low | T4: `not_called` is added to the test script |
| "After the first sentence" splits a paragraph in two files | Low | T1: after the first paragraph |

Copilot code review on #631, in two rounds, 2027-01-02. All four findings were right.

| Finding | How bad | What was done |
|---|---|---|
| A whole-plan request could run on into a task for another agent or the owner | High | T4: the line is read for every task, inside the loop, and a test covers all three kinds in one plan |
| For `none` and older plans, the two skills would send the work back to each other | Medium | T4: `sdd-implement` builds those itself, with a test |
| The cloud check starts one agent, but AC3 is about all eight | Low | T2: it starts all eight |
| In the cloud with no agent picked, a task could still go back and forth, because the two lists of exceptions differed | Low | T4: the list is only in `sdd`, and a task that `sdd` hands over is always built, with a test |

A fresh `general-purpose` agent, on the update of 2027-01-02. It had seen none of the work. It found nothing wrong with the change to T1. All seven findings are about T3 to T5. They were checked and were right.

| Finding | How bad | What was done |
|---|---|---|
| The security check is skipped when the owner asks for the review directly | High | T5: `sdd-review` goes on to Follow-up after a Pass, with a test |
| Two new tests for `sdd-implement` already pass on `main`, so their check cannot be met | Medium | T4: they pass before and after, and `not_called` is shown to fail |
| `sdd-implement` does not say which `Agent:` line a review finding uses | Medium | T4: the same rule in both skills |
| A started agent is told two places to put a stop | Low | T4: in its reply |
| A picked agent that may not change the files is told to build the task | Low | T4: it names the agent to pick, and stops |
| Nothing says who makes a security fix | Low | T5: it is built like a review finding |
| Comparing the script's answers before and after T3 fails as written | Low | T3: both versions run on the same files |

Copilot code review on #632, 2027-01-02. The finding was right.

| Finding | How bad | What was done |
|---|---|---|
| `sdd-review` may change only `review.md`, but Follow-up can need a row in `specs/FRICTION.md` | Medium | T5: one exception, after the verdict. The same clash was there for a security fix, so a chat that reviewed never builds one. The test checks which files changed. |

## Changes to this plan

* 2027-01-02, answers the stop on T1 in `changes.md` of the same date: the paragraph for the agents gets one more sentence, because agents that were started with the old one did not open both files first. The script looks for that sentence too, and the check says what counts as opening a file.
* 2027-01-02, answers the critique and the code review of that update: small corrections to T3, T4 and T5, listed in the tables above. No task, file or acceptance check is added or removed.
