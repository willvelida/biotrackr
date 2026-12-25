---
name: sdd-implement
description: Build the next task of a Biotrackr plan in specs/<NNNN-slug>/, check it, and record it in changes.md. Use when the user asks to build, implement, continue or finish work that has a spec number or a plan, or a task such as T2, or to fix what a review in specs/ found. Use it even if the plan looks simple, because it checks that the plan is approved and stops when the plan is wrong. Only when the request is about a spec, a plan or one of its tasks. Do not load it for an ordinary code change or to fix a failing test. Not for writing or updating a plan, or for answering a question about one.
---

# Implement

Do one task from `specs/<NNNN-slug>/plan.md`, prove it, record it, then stop or take the next. If the user only asked a question about a plan or its progress, answer it from the files and change nothing.

## Before you start

Run `git fetch origin`, then `bash scripts/check-spec-scope.sh <NNNN>`. On Windows, use Git Bash.

* **"NOT APPROVED"** means the plan is not on `main`. Stop, and tell the owner to merge it first, even if they asked you to build it. Merging is the approval.
* Work from the plan on `origin/main`, on a branch that is not `main`.

## For each task

1. Take the first task that is not finished, unless the user named one. A task is finished when `changes.md` has an entry for it with **Done**. A **Stopped** entry is not finished: try that task again once the plan on `origin/main` answers the stop under "Changes to this plan", and stay stopped until then. Check that the tasks it needs are finished. If `review.md` says Fix, each of its findings is a task: fix it inside the files the plan already lists, and record it under the name of the finding.
2. **Prove the plan right before you change anything.** Open the code it names, and compare each thing the plan says about today with what is there. Then show that the result this task adds is missing today, with a test or command that fails.
   * If a claim is false, or the change is **already there**, the plan is wrong. Go to "When the plan is wrong". "Already done" is not a result: something else is causing the problem, and the plan missed it.
   * If that test passes before you change anything, the same applies.
   * Checks that keep something as it is, such as "still works", should pass before and after. They are not a reason to stop. For a task with no behaviour to test, such as a document, comparing the claims is enough.
3. For a change in behaviour, keep that failing test and make it pass. Test it where the spec says the result appears, not only where the plan says to edit.
4. Make the change. Touch only the files the task lists.
5. Run the task's check, then load `verify-change` and follow it.
6. Run `bash scripts/check-spec-scope.sh <NNNN>` again. If something is outside the plan, undo it, or stop if the work needs it. Never edit the plan to make this pass.
7. Add an entry to `changes.md` from [assets/changes.md](assets/changes.md).

If the user asked for one task or "the next task", stop there. If they asked for the whole plan, carry on.

When every task is done, or the findings of a review are fixed, end by saying: "This needs a review in a fresh session before you merge it." Do not review your own work.

## When the plan is wrong

**Small detail:** a method has another name, or a line has moved, but the change is still needed and still in a file the task lists. Settle it, note it in `changes.md` and carry on.

**Stop** if any of these is true:

* Something the plan says about today is false, and the task depends on it. That includes a change that is already there.
* The task as written would not meet its acceptance checks, or one of them would have to change.
* It needs a file, service or folder that no task lists.
* It reaches something under Hard limits in `.github/copilot-instructions.md` that the plan does not name.

To stop:

1. Undo the edits for this task, so the branch holds only finished work.
2. Find the real cause. Start where the spec says the result appears, and follow the value back through every service it passes, reading the code of each. Look in services the plan does not mention.
3. Add a **Stopped** entry with today's date to `changes.md`. Leave it there when the task is finished later, and add the finished entry below it: what the plan says, what you found with the proof, the real cause, and what you suggest.
4. Tell the owner in this form, and end your turn. Keep the question at the end, because nothing can move until they answer it. If you cannot ask, put the same text at the top of the pull request description.

```text
I stopped, because the plan for <NNNN> is wrong. The goal is not met yet.
The plan says: <claim>
In fact: <what is there, with path:line>
The real cause: <path:line, or "I could not find it">
To reach the goal: <the change needed>. No task covers it, so it needs your approval.
Shall I update the plan for you to merge?
```

Never tell the owner that the plan is "already satisfied" or that no change is needed. Somebody saw a problem, and it is still there. It is only true if every acceptance check already passes where the spec says to look, and then the spec needs their decision too.

Do not make the extra change "while you wait", even if it is one line. And do not finish the task to the letter when the goal will not be met: adding a test for behaviour that already existed is not building anything.
