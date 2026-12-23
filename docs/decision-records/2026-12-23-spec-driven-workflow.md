# Decision Record: Spec-Driven Workflow with Committed Specs

- **Status**: Accepted
- **Deciders**: Will Velida
- **Date**: 23 December 2026
- **Related Docs**: Supersedes [SDD Workflow Success Measurement Framework](2026-05-13-sdd-workflow-success-measurement-framework.md). Folder guide: [specs/README.md](../../specs/README.md)

## Context

The previous Spec-Driven Development (SDD) workflow had 12 phases, its own agents and skills, and a measurement layer that scored each cycle. That tooling was removed in #545 so a simpler setup could replace it. The decision record from 13 May 2026 still describes it, which misleads anyone, or any agent, that reads it.

The old workflow also kept its specs and plans in `.copilot-tracking/`, which is gitignored. GitHub Copilot's cloud agent only sees committed files, so it could not read the plan it was meant to follow.

Agents now do more of the work in this repository. The owner needs to agree what will be built before it is built, without a process so heavy that it gets skipped.

## Decision

### 1. Work follows five steps

Spec, plan, implement, review, and retro. The spec says what must be true when the work is done, and why. The plan says how, in numbered tasks that each have a check command.

### 2. Specs are committed in `specs/`

Each piece of work gets a folder, `specs/<NNNN-slug>/`, holding `spec.md`, `plan.md`, `changes.md`, and `review.md`. `docs/` stays free of per-feature plans, and `.copilot-tracking/` stays ignored for local scratch files.

### 3. Merging the spec and plan is the approval

The spec and plan go in one pull request. The owner agrees the spec before the plan is written, then merges the pull request to approve both. Nothing is built until they are on `main`, which is also where the cloud agent starts from.

### 4. Small changes skip the spec

A change can go straight to a pull request when all of these are true:

- It affects one service, or only documentation.
- It touches nothing listed under Hard limits in `.github/copilot-instructions.md`.
- One sentence in the pull request is enough to explain it.

Dependabot updates never need a spec.

### 5. Friction is written down, not scored

Anything that slows the work goes in `specs/FRICTION.md`. The owner chooses which entries to turn into a check, an instruction, or a documentation fix. This replaces the QITE scores, the self-reported ratings, and the evolution log from the previous record.

### 6. Measurement comes later, from data GitHub already keeps

Every pull request for a spec includes a line such as `Spec: 0001`. GitHub already records when pull requests open and merge, whether their checks pass, and how many commits they need. It does not record which spec they belong to, and that is hard to work out afterwards.

After about 10 specs, the owner looks back and picks two or three measures that would change a decision. Likely ones are:

- How many specs met all their checks at the first review.
- How many pull requests passed their tests the first time.
- How long it took from approving a spec to merging the work.

### 7. Specs hold nothing sensitive

This repository is public. Specs must not contain real health data, secrets, or details of security problems that are not fixed yet.

## Consequences

### Positive

- Any agent, local or in the cloud, can read the agreed plan.
- The approval is a merge, so Git history shows what was approved and when.
- There is far less process to maintain than 12 phases and 14 measurement columns.

### Negative

- Work that needs a spec takes at least two pull requests: one for the spec and plan, and one for the change.
- There are no numbers to compare until the first review, after about 10 specs. Until then, the friction log is the only sign of whether the workflow is improving.
- Security work needs a separate, private place for its details until the fix is live.

## Alternatives Considered

### Keep the 12-phase workflow

Rejected. Its tooling has been removed, and it took more effort to maintain than one person can justify.

### Enable the HVE Core plugin in this repository

Rejected for now. It writes its plans to an ignored folder, which the cloud agent cannot read, and it follows a branch with no release gate. Its phases are a good model, so the workflow borrows from them.

### Keep specs in `docs/`

Rejected. `docs/README.md` keeps per-feature plans out of `docs/` so that it stays a short index of lasting facts.

### Measure every cycle from the start

Rejected. There is nothing to compare yet, the first few specs will not be typical, and ratings filled in by hand soon become a box to tick.

### Mark approval with a status line in the file

Rejected. An agent could change the line itself, and nothing would show that the owner had agreed.

## Follow-up Actions

- Add an `sdd` skill that runs one step at a time and stops for approval. Owner: Will Velida.
- Try the workflow on two small changes, then review the rule for small changes. Owner: Will Velida.
- After about 10 specs, choose the measures or decide that none are needed. Owner: Will Velida.

## Notes

The workflow applies once the `sdd` skill is in place. Until then, setting up the agents, skills, and checks continues without specs.

The May record is left unedited, because decision records in this repository are append-only.
