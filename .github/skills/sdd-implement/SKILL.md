---
name: sdd-implement
description: Build the next task of an approved Biotrackr plan, check it, and record it in specs/<NNNN-slug>/changes.md. Use when the user asks to build, implement, start, continue or finish a spec, a plan or a task such as T2, or to fix what a review of one found. Use it even if the plan looks simple, because it checks that the plan is approved and stops when the plan is wrong. Do not use it for a change that has no spec, or to write or update the plan.
---

# Implement

Do one task from `specs/<NNNN-slug>/plan.md`, prove it, record it, then stop or take the next.

## Before you start

Run `git fetch origin`, then `bash scripts/check-spec-scope.sh <NNNN>`. On Windows, use Git Bash.

* **"NOT APPROVED"** means the owner has not merged the plan. Stop and say so, even if the user asked you to build it. Merging is the approval.
* Work from the plan on `origin/main`, on a branch that is not `main`.

## For each task

1. Take the first task with no entry in `changes.md`, unless the user named one. Check that the tasks it needs are done.
2. **Check the plan's facts before you change anything.** Open the lines it names. If they do not say what the plan claims, go to "When the plan is wrong".
3. For a change in behaviour, write the test first and watch it fail.
4. Make the change. Touch only the files the task lists.
5. Run the task's check, then load `verify-change` and follow it.
6. Run `bash scripts/check-spec-scope.sh <NNNN>` again. If something is outside the plan, undo it, or stop if the work needs it. Never edit the plan to make this pass.
7. Add an entry to `changes.md` from [assets/changes.md](assets/changes.md).

If the user asked for one task or "the next task", stop there. If they asked for the whole plan, carry on.

When every task is done, say that the review comes next and needs a fresh session. Do not review your own work.

## When the plan is wrong

**Small detail:** a method has another name, or a line has moved. Settle it, note it in `changes.md` and carry on.

**Stop** if any of these is true:

* The goal or an acceptance check would have to change, or the task as written would not meet it.
* It needs a file, service or folder that no task lists.
* It reaches something under Hard limits in `.github/copilot-instructions.md` that the plan does not name.

To stop:

1. Undo the edits for this task, so the branch holds only finished work.
2. Add a **Stopped** entry to `changes.md`: what the plan says, what you found with the proof, and what you suggest.
3. Tell the owner, and end your turn. If you cannot ask, say it at the top of the pull request description.

Do not make the extra change "while you wait", even if it is one line. A task that follows the plan but does not reach the goal is not done either.
