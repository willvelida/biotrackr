---
title: Specs
description: How work is specified, approved, and recorded in this folder, and what must stay out of it
ms.date: 2026-12-26
---

Each piece of work that needs a plan gets a folder here. The files are committed so that every agent, including Copilot's cloud agent, can read what was agreed.

The reasons are in [the decision record](../docs/decision-records/2026-12-25-sdd-research-and-critique.md).

Ask Copilot to start or carry on a piece of work, and the `sdd` skill works out which step is next. Each step has its own skill in `.github/skills/`.

To test an idea before you spend time on it, ask Copilot to challenge you. The `sdd-challenge` skill asks one question at a time and writes no files. It is optional, and approves nothing.

To understand work that is already built, ask Copilot to walk you through it. The `sdd-walkthrough` skill explains one step at a time and changes nothing.

## When you need a spec

Skip it and open a pull request when all of these are true:

* The change affects one service, or only documentation.
* It touches nothing listed under Hard limits in [copilot-instructions.md](../.github/copilot-instructions.md).
* One sentence in the pull request is enough to explain it.

Dependabot updates never need a spec. Everything else does.

## Folder layout

Use the next free four-digit number and a short name, such as `specs/0001-verify-deletes/`.

| File          | Answers                                                       | Written when                    |
|---------------|---------------------------------------------------------------|---------------------------------|
| `research.md` | What is true today, and how do we know?                       | First, unless already known     |
| `spec.md`     | What must be true when this is done, and why?                 | After the research              |
| `plan.md`     | Which tasks, in what order, and how is each one checked?      | After the owner agrees the spec |
| `changes.md`  | What changed, what did the check say, and what is left to do? | After each task                 |
| `review.md`   | Does the change meet the spec?                                | Before the final merge          |

## Steps and approvals

1. Write `research.md`. Give the file or command that proves each fact. Skip this if the facts are already known, and cite them in the spec instead.
2. Write `spec.md`. **Stop until the owner agrees it.**
3. Write `plan.md` in the same pull request. An agent that did not write it checks it once, and the findings go in the same file. **The owner merges the pull request, which approves the spec and the plan.** Each task lists the files it may change.
   If you want the work to show up in GitHub Issues, ask for an issue once the plan is merged. It is one user story that links to the plan.
4. Build one task at a time on a new branch, and update `changes.md` after each.
5. Review the change against the spec in a fresh session, and write `review.md`.
   If the work feels bigger than it needs to be, ask what it could do without. The `sdd-refine` skill lists what can go, and changes nothing until you pick.
6. Open the pull request. **The owner merges it, then approves the deployment to `dev`.**
7. Follow up. Open an issue for work that is left, and add anything that slowed you down to [FRICTION.md](FRICTION.md).

Do not build anything whose spec and plan are not on `main`.

Check that the work stays inside its plan with this script. It uses the plan on `main`, so changing the list on a branch does not help:

```bash
bash scripts/check-spec-scope.sh 0001
```

If the plan turns out to be wrong, settle small details yourself and note them in `changes.md`. Stop and go back to the owner if the goal, the acceptance checks or the services affected would change, or if the work reaches something under Hard limits that the plan does not cover.

Put the spec number in the description of every pull request for it, on its own line:

```text
Spec: 0001
```

This is how the work is measured later, so do not leave it out.

## Keep out

This repository is public. Never put these in a spec:

* Real health data
* Secrets, keys, or connection strings
* Details of a security problem that is not fixed yet
