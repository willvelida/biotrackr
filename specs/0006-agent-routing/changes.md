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
