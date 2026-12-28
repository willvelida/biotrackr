---
name: sdd-plan
description: Turn an agreed Biotrackr spec into specs/<NNNN-slug>/plan.md, with numbered tasks, the files each may change and a check for each, have a fresh agent critique it, then stop for the owner to merge it. Use when the user asks for a plan, tasks or an order of work for a spec, says a spec is agreed, or when a plan turned out to be wrong and needs updating. Only for writing or changing a plan in specs/. Not for writing the spec itself, building, a change that needs no spec, or answering a question about what a plan says.
---

# Plan

If the user only asked a question about a plan, answer it from the files and change nothing.

Write `specs/<NNNN-slug>/plan.md` from [assets/plan.md](assets/plan.md). Another agent will follow it with none of this conversation, so everything it needs has to be in the file.

## Before you start

Read "Open questions" in the spec first. If anything is listed there, **stop**: ask the owner each question and do not create `plan.md`. A suggested answer in the spec is not an answer, and neither is a request to write the plan. The answer can change which services are involved, so a plan built on a guess is wasted. End with this, and not with the block under Steps, because there is nothing to merge:

```text
No plan yet. I need an answer first:
<each open question, as a question, with the choices and the answer that the spec suggests>
```

With no open questions, a request to plan the spec counts as agreeing it.

## Steps

1. Read the spec, the research and the code the work touches. Read the `AGENTS.md` of each service.
2. Split the work into tasks that each leave the repository working. Prefer one service per task.
3. Give every task a **Files** list: each file or folder it may change, in backticks, with folders ending in `/`. The approved list is what the work is checked against later, so be exact. Include tests, documents and Bicep. A whole service folder is fine when the task is about that service. A folder like `src/` is not.
4. Give every task a check that can fail, and the acceptance checks it covers. Every acceptance check needs at least one task.
5. Put the tasks in a safe order. Services deploy separately and in no fixed order, so add a new field or route before anything uses it, and remove an old one in a later pull request.
6. Run `bash scripts/check-spec-scope.sh <NNNN> --plan` and fix what it reports. On Windows, use Git Bash.
7. Get the critique, below.
8. **Stop.** Do not build anything. End with this, for an updated plan too:

```text
The plan: <what it does, in one or two sentences>
The critique found: <the findings and what you did, or "nothing", or "not done" and why>
Changed since you last approved it: <what changed in plan.md or spec.md, or "this is new">
Nothing is built until you merge this. Merging it approves the spec and the plan.
```

## The critique

Once the plan is complete, start one subagent that has not seen this conversation. Give it only this, with the paths filled in:

```text
Critique specs/<NNNN-slug>/plan.md. Read it, spec.md and research.md in the same folder,
and the code they name. Change nothing. Report only problems you can prove, each with the
file and line, how bad it is (High, Medium or Low) and the smallest fix.
1. Does every acceptance check have a task that would prove it?
2. Is every claim about the code true? Open the files.
3. Could each task be done as written, in this order, changing only the files it lists?
4. What would break in production, and is every hard limit in
   .github/copilot-instructions.md that this reaches named?
```

Do not tell it what you are worried about, or it will only confirm that.

Check each finding yourself, fix the ones that are right, and record all of them in the Critique table with what you did. Do this once. Run step 6 again if the Files lists changed.

If you cannot start a subagent, write "Not done" in the Critique section and tell the owner. Do not critique your own plan and present it as a fresh look.

## Updating a plan that was wrong

Read the stop in `changes.md`. Change only what it affects, keep the numbers of finished tasks, and add a line under Changes to this plan that names the stop or review it answers and its date. That line is how the next agent knows it can carry on. If the goal or an acceptance check has to change, the spec comes first: use `sdd-spec`. You may correct a fact in `spec.md`, such as the services affected, but say so in your reply, because the owner approved the old wording. Put the update in a pull request of its own from `main`, without the unfinished code, so the owner can approve it alone.
