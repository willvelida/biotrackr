# Decision Record: Research and Critique in the Spec-Driven Workflow

- **Status**: Accepted
- **Deciders**: Will Velida
- **Date**: 25 December 2026
- **Related Docs**: Supersedes [Spec-Driven Workflow with Committed Specs](2026-12-23-spec-driven-workflow.md). Folder guide: [specs/README.md](../../specs/README.md)

## Context

The record from 23 December 2026 set out five steps: spec, plan, implement, review, and retro. It has not been used yet, because the skills that run it did not exist.

Two gaps showed up while preparing those skills:

- Nothing said where the facts in a spec come from. While the `AGENTS.md` files were being written, several drafts turned out to be wrong when checked against the code. A spec built on the same kind of guess would send the whole piece of work the wrong way.
- Nobody checked the plan except the owner. An agent that wrote a plan is a poor judge of it.

The RPI workflow in Microsoft's HVE Core plugin (Research, Plan, Implement, Review, Follow-up) covers both. It has a research phase, and a critique of the plan by a reader who did not write it. It cannot be used here as it is, because it keeps its files in `.copilot-tracking/`, which is ignored by Git, so Copilot's cloud agent cannot read them.

This record replaces the earlier one. Parts that have not changed are repeated, so only this one needs to be read.

## Decision

### 1. Work follows six phases

| Phase     | Writes        | Answers                                                       |
|-----------|---------------|---------------------------------------------------------------|
| Research  | `research.md` | What is true today, and how do we know?                       |
| Spec      | `spec.md`     | What must be true when this is done, and why?                 |
| Plan      | `plan.md`     | Which tasks, in what order, and how is each one checked?      |
| Implement | `changes.md`  | What changed, what did the check say, and what is left to do? |
| Review    | `review.md`   | Does the change meet the spec?                                |
| Follow-up | `FRICTION.md` | What slowed us down, and what is left for an issue?           |

Research is skipped when the facts are already known and can be cited in the spec.

### 2. The owner approves twice

The owner agrees the spec before the plan is written, then merges the pull request that holds the research, spec, and plan. Nothing is built until the plan is on `main`. There is no automatic mode that passes either point.

### 3. A fresh reader critiques the plan

Before the owner sees the plan, an agent that did not write it checks it against the spec and the code. It runs once. Its findings, and what was done about each, go in `plan.md`. The critique does not approve anything.

### 4. The review also starts fresh

The review compares the change with the spec in a new session. A fault in the code goes back to Implement. A fault in the plan goes back to the owner.

### 5. A plan that turns out wrong goes back to the owner

An agent can settle small details as it builds, and records them in `changes.md`. If the goal, the acceptance checks, or the services affected would change, or the work reaches something under Hard limits in `.github/copilot-instructions.md` that the plan does not cover, it stops. The owner approves the new plan by merging it.

### 6. One skill per phase, with one to coordinate

`sdd` works out where the work is up to and which phase comes next. `sdd-research`, `sdd-spec`, `sdd-plan`, `sdd-implement`, and `sdd-review` each do one phase. The files in the folder, and what is on `main`, show the current phase. There is no separate state file to fall out of date.

Three more are used only when the owner asks: `sdd-challenge` questions an idea before work starts, `sdd-refine` looks for what can be removed afterwards, and `sdd-walkthrough` explains finished work.

### 7. Unchanged from the earlier record

- Each piece of work has a committed folder, `specs/<NNNN-slug>/`. `docs/` stays free of per-feature plans.
- A change skips all of this when it affects one service or only documentation, touches nothing under Hard limits, and can be explained in one sentence. Dependabot updates never need a spec.
- Friction is written in `specs/FRICTION.md`, not scored.
- Every pull request for a spec includes a line such as `Spec: 0001`. After about 10 specs, the owner looks back and picks two or three measures, or none.
- This repository is public. Specs must not contain real health data, secrets, or details of security problems that are not fixed yet.

## Consequences

### Positive

- A spec rests on facts that someone can check, with the file or command that proves each one.
- Obvious holes in a plan are found before the owner spends time on it.
- Any agent, local or in the cloud, can pick up the work from the committed files.

### Negative

- Larger work now has five files, where it had four.
- The critique uses more AI credits, and can raise points that do not matter.
- Six core skills have to be kept in step with each other. Each one has tests, but those also use AI credits, so CI does not run them.

## Alternatives Considered

### Keep the five steps

Rejected. Research would still happen, but unrecorded, so nobody could check it.

### Use the HVE Core skills directly

Rejected. They write to an ignored folder and allow an automatic mode, and the plugin follows a branch with no release gate. They are also far longer than this repository needs. The phases are a good model, so the workflow borrows them in its own words.

### Put the research inside the spec

Rejected. The spec should be short enough for the owner to read and agree in one sitting. Evidence belongs next to it, not in it.

### One skill for the whole workflow

Rejected. Each phase would load the instructions for all the others, and none could be tested on its own.

### Keep a state file, as RPI does

Rejected. It repeats what the folder and `main` already show, and an agent could mark its own work as approved.

## Follow-up Actions

- Add the six core skills, then the three optional ones, each with tests. Owner: Will Velida.
- Try the workflow on two small changes, then review the rule for small changes. Owner: Will Velida.
- After about 10 specs, check whether the critique finds anything the owner would have missed. Drop it if not. Owner: Will Velida.

## Notes

The 23 December record is left unedited, because decision records in this repository are append-only.
