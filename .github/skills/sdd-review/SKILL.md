---
name: sdd-review
description: Check finished Biotrackr code against its spec in specs/<NNNN-slug>/ and write review.md with a verdict of Pass, Fix or Replan. Use when the user asks to review, accept or sign off built work that has a spec, asks whether it meets the spec or is ready to merge, or when every task in a plan is done. Run it in a session that did not write the code. Only for judging code that is already built. Not for judging or writing a spec or plan, deciding what the acceptance checks should be, saying what an earlier review found, an ordinary build check, work that has no spec, or fixing what it finds.
---

# Review

Decide whether the work does what the owner agreed. Write `specs/<NNNN-slug>/review.md` from [assets/review.md](assets/review.md), and change nothing else.

This is for work that has been built. To check a plan before it is built, load `sdd-plan` instead. If the user only asked what an earlier review said, read it to them.

## Fresh eyes

If this conversation did not write the code, you are the fresh eyes: do the review yourself, without a subagent. If it did, do not review it here. Start one subagent with only the spec number and this skill's name, or ask the user to open a new session.

## Steps

1. Run `git fetch origin`. Read the spec and plan from `origin/main`, with `git show origin/main:specs/<NNNN-slug>/spec.md`, not from the branch.
2. Run `bash scripts/check-spec-scope.sh <NNNN>`. On Windows, use Git Bash. Every file it reports is a finding.
3. Read the whole diff: `git diff origin/main...HEAD`, plus uncommitted changes.
4. Prove each acceptance check yourself. Run its test or command. `changes.md` says what the builder believes, so use it to find things, not as proof.
5. Check that the tests would catch the fault. A test that passes without the change proves nothing.
6. Look for what the spec asked to keep: other callers, behaviour that should not change, and documents that are now wrong.
7. Load `verify-change` for the checks that match the diff. Only report.
8. Write the review and give the verdict.

## Verdict

* **Pass:** every acceptance check is proven, and nothing is outside the plan.
* **Fix:** the plan is right and the code is not. Goes back to `sdd-implement`.
* **Replan:** the plan or the spec is wrong, or the work needs something the owner has not approved. Goes back to the owner.

The verdict is about the whole spec. List every acceptance check, even when the user asked about one task. If some tasks are not built yet, mark their checks **Not built**, give the verdict **Fix**, and say that the built part is sound if it is.

An acceptance check you could not run is **Not proven**, never a pass. If CI will prove it, say which check, and the verdict can be "Pass, once <check> is green".

Do not fix anything, even one line. A reviewer who edits the code is reviewing their own work.

Report only what you can show. Leave out style and ideas for later, unless they break a rule in the repository. "No findings" is a good result.
