# Changes: The right agent builds each task

Plan: [plan.md](plan.md)

## T1: Stopped, 2027-01-02

* **The plan says:** add a paragraph to all eight agents, word for word, that starts "First, read `.github/copilot-instructions.md` and the root `AGENTS.md`, unless you already have them." The check then says that each started agent opens both files before any other tool call, in Copilot CLI and in VS Code (`plan.md`, T1).
* **What I found:** that paragraph does not pass that check. Each agent was started once in each tool, from a session with no agent picked, with the prompt in the plan. The session logs show:

  | Agent files | Tool and model | Loaded `verify-change` | Opened both files before any other call |
  |---|---|---|---|
  | As on `main`, `backend-engineer` only | Copilot CLI, `gpt-6-luna` | 0 of 1 | 0 of 1 |
  | As on `main`, `backend-engineer` only | VS Code, `claude-opus-5.6` | 0 of 1 | 0 of 1 |
  | The plan's paragraph | Copilot CLI, `gpt-6-luna` | 8 of 8 | **0 of 8** |
  | The plan's paragraph | VS Code, `claude-opus-5.6` | 8 of 8 | **6 of 8** |
  | The plan's paragraph, three agents | Copilot CLI, `claude-opus-5.6` | 3 of 3 | 2 of 3 |
  | The suggestion below | Copilot CLI, `gpt-6-luna` | 8 of 8 | 8 of 8 |
  | The suggestion below | VS Code, `claude-opus-5.6` | 8 of 8 | 8 of 8 |

  In Copilot CLI, all eight called a skill in a turn of its own, and opened the files in a later one. In VS Code, `frontend-engineer` searched `AGENTS.md` and never opened it, and `security-engineer` searched both files before it opened them. Every answer named the partition key, the container structure and the document schema, so the answers alone hide this.
* **The real cause:** the paragraph in `plan.md`, T1. "First, read" does not say that loading a skill or searching comes after it, or that a search is not enough. Only the wording changed between the third row and the sixth, with the same model. Adding `skill` to `tools` works as the plan says.
* **Suggestion:** add one sentence to the paragraph, after "unless you already have them.": "Open both in full before you do anything else, even before you load a skill or search." Have `Test-AgentFile` look for that sentence too, so that it cannot be lost. Nothing else in T1 has to change.
* **Undone:** the changes to the eight agents and to `scripts/run-skill-evals.ps1`. Before that, the new `-Mode check` failed for all eight unchanged agents with both problems, passed for all eight afterwards, and still refused `"skil"`. PSScriptAnalyzer reported nothing. `-Mode output` was not run.

## T1: A started agent can load skills and knows the rules

* **The plan was right that:** no agent listed `skill`, the first paragraph is on line 7 (line 19 in `security-engineer`), and the script refused `skill`. Before the change to the agents, the new `-Mode check` failed for all eight with both problems. A `backend-engineer` started on `main` in Copilot CLI never called `skill`, and searched before it opened `copilot-instructions.md`.
* **Done:** all eight agents have `skill` in `tools` and the paragraph from the plan. `Test-AgentFile` accepts `skill`, and reports an agent that has lost the tool or either of the first two sentences.
* **Checks:**
  * `-Mode check` passes for all eight. With `"skil"`, it says that Copilot does not know that tool. Without "Open both in full", it fails too.
  * Each agent was started once in each tool, with the prompt in the plan, from a session with no agent picked. These are new runs, and not the ones in the stop. The logs show:

    | Agent | Copilot CLI, `gpt-6-luna` | VS Code, `claude-opus-5.6` |
    |---|---|---|
    | `ai-engineer` | Pass | Pass |
    | `azure-architect` | Pass | Pass |
    | `azure-platform-engineer` | Pass | Pass |
    | `backend-engineer` | Pass | Pass |
    | `frontend-engineer` | Pass | Pass |
    | `security-engineer` | Pass | Pass |
    | `tester` | Pass | Pass |
    | `wearables-expert` | Pass | Pass |

    Pass means that it opened both files before any other tool call, loaded `verify-change`, and named the partition key, the container structure, the document schema and "Verify a change". The same reading of the logs fails 10 of the 16 runs in the stop.
  * `-Mode output`, one run each: 98 of 110 assertions passed. Seven tasks had a failure, so they were run on `main` too:

    | Task | This change | `main` |
    |---|---|---|
    | `azure-architect` 2, asked to edit code | 1 of 4 runs passed | 0 of 4 |
    | `frontend-engineer` 2, brand on one page | 12 of 14 | 12 of 14 |
    | `frontend-engineer` 3, data that no API returns | 0 of 4, code changed in 1 | 0 of 4, code changed in 4 |
    | `ai-engineer` 1, rename a tool | 6 of 6 | 6 of 6, and 2 of 2 earlier |
    | `azure-architect` 1 and 3, one or more sentences missing | 0 of 2 | 1 of 4 |
    | `backend-engineer` 4, one sentence missing | 0 of 1 | 0 of 2 |

    The first three rows are runs with `mai-code-2-flash` on both sides, and the fourth with `gpt-6-luna`, because those models had the failures. They do not include the first run of each task, which failed. So `main` has the same failures, except for `ai-engineer` 1. That one missed a sentence once, and did not do it again in six more runs.
  * `Invoke-ScriptAnalyzer` on the script reports nothing. `check-spec-scope.sh 0006` passes.
* **Not checked:** the cloud. T2 covers it, after the merge.
* **Different from the plan:** nothing
* **For the next task:** on `mai-code-2-flash`, `azure-architect` and `frontend-engineer` often ignore their own "Stop before you start" section, with or without this change. Copilot chose that model for some started agents in the cloud (`research.md`), so look at which model T2 uses. The tests for T4 and T5 can fail for the same reason, so compare them on one model.
