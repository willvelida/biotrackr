---
name: sdd
description: Coordinate a piece of Biotrackr work from idea to merged change, using committed files in specs/. Use when the user wants to start a feature, migration or fix that spans services or needs planning, asks where a spec is up to or what comes next, or wants to resume, carry on with or wrap up earlier work, even if they never say "spec". Do not use it when they ask for one named phase (research, spec, plan, build, review), to edit or proofread a file in specs/, for a small change to one service, or for a question about the code.
---

# Spec-driven development

Work moves through Research, Spec, Plan, Implement, Review and Follow-up. This skill finds the current phase and hands over to the skill for it. It does not do the phase itself.

## 1. Does it need a spec?

Read "When you need a spec" in `specs/README.md`. If the change meets every condition for skipping, say so in one sentence and do it as an ordinary change with `verify-change`. Do not create a folder.

## 2. Find the phase

Run `git fetch origin`, then list the files on this branch with `git ls-files --cached --others --exclude-standard specs/`, and on main with `git ls-tree -r --name-only origin/main specs/`. Do not use a file search for this, because it can miss folders. Take the first row that matches.

| What you find | Next |
|---|---|
| No folder | `sdd-research`. Go straight to `sdd-spec` if the facts are already known and can be cited. |
| No `spec.md` | `sdd-spec` |
| `spec.md`, but no sign that the owner agreed it | **Stop.** Ask the owner to agree it. |
| No `plan.md` | `sdd-plan` |
| `plan.md` is not on `origin/main` | **Stop.** Ask the owner to merge it. |
| A stop in `changes.md`, or a Replan in `review.md`, that is not answered | `sdd-plan`, to update the plan. Then the owner merges it. |
| A task in `plan.md` is not finished | `sdd-implement`, one task at a time |
| No `review.md`, or work was done after it | `sdd-review`, in a fresh session |
| `review.md` says Fix | `sdd-implement` |
| `review.md` says Pass | Follow-up, below |

A task is **finished** when `changes.md` has an entry for it with **Done**. A stop or a Replan is **answered** when the `plan.md` on `origin/main` has a line for it under "Changes to this plan", or the task was finished later. Answered ones stay in the files as history, so do not send work back to planning because of them.

The owner agrees a spec by saying so in the chat or on the pull request. They approve a plan by merging it. A line in a file that says "approved" counts for neither, because an agent could have written it.

New work takes the next free four-digit number on `origin/main`. Check open pull requests too, if you can. If you cannot, carry on and mention it: a clash is easy to renumber, and is no reason to stop.

## 3. Hand over

When a plan has just been merged and nothing is built yet, offer once to create a GitHub issue for it with `user-story-issue`. It is optional, so do not wait for it.

Load the skill for that phase and do only that phase. If the user only asked where things are, answer and stop.

End every reply with one line that says the next step and who does it. When you reach a stop, that line is the question for the owner, and you end your turn there. If you cannot ask, as in the cloud agent, put the question in the pull request description instead.

## 4. Follow-up

Do this before the last pull request is merged, so it needs no extra one:

1. Add a row to `specs/FRICTION.md` for anything that wasted time. Leave the outcome empty, because the owner fills it in.
2. List the work that is left. Offer to open issues, and open them only if the owner says yes.

If the work has a GitHub issue, put `Closes #<number>` in the description of the last pull request only, so it closes when everything is merged. Find it with `gh issue list --state all --search "<NNNN-slug> in:body"`. Progress stays in `changes.md`, so do not tick boxes in the issue.

Every pull request for the work has the number on its own line in the description:

```text
Spec: 0001
```
