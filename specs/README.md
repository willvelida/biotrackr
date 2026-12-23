---
title: Specs
description: How work is specified, approved, and recorded in this folder, and what must stay out of it
ms.date: 2026-12-23
---

Each piece of work that needs a plan gets a folder here. The files are committed so that every agent, including Copilot's cloud agent, can read what was agreed.

The reasons are in [the decision record](../docs/decision-records/2026-12-23-spec-driven-workflow.md).

> [!NOTE]
> This workflow starts once the `sdd` skill exists in `.github/skills/`. Until then, setting up the agents, skills, and checks does not need specs.

## When you need a spec

Skip it and open a pull request when all of these are true:

* The change affects one service, or only documentation.
* It touches nothing listed under Hard limits in [copilot-instructions.md](../.github/copilot-instructions.md).
* One sentence in the pull request is enough to explain it.

Dependabot updates never need a spec. Everything else does.

## Folder layout

Use the next free four-digit number and a short name, such as `specs/0001-verify-deletes/`.

| File         | Answers                                                       | Written when                    |
|--------------|---------------------------------------------------------------|---------------------------------|
| `spec.md`    | What must be true when this is done, and why?                 | First                           |
| `plan.md`    | Which tasks, in what order, and how is each one checked?      | After the owner agrees the spec |
| `changes.md` | What changed, what did the check say, and what is left to do? | After each task                 |
| `review.md`  | Does the change meet the spec?                                | Before the final merge          |

## Steps and approvals

1. Write `spec.md`. **Stop until the owner agrees it.**
2. Write `plan.md` in the same pull request. **The owner merges it, which approves both.**
3. Build one task at a time on a new branch, and update `changes.md` after each.
4. Review the change against the spec in a fresh session, and write `review.md`.
5. Open the pull request. **The owner merges it, then approves the deployment to `dev`.**
6. Add anything that slowed you down to [FRICTION.md](FRICTION.md).

Do not build anything whose spec and plan are not on `main`.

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
