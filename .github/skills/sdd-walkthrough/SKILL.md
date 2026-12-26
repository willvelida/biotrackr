---
name: sdd-walkthrough
description: Take the user through finished Biotrackr work, or a part of the code, one step at a time, explaining what each part does and why it is there, and waiting for them between steps. Use when the user asks to be walked, taken or talked through a spec, a pull request, a branch or a feature, wants a guided tour of something they did not write, or asks something partway through a walkthrough. Not for one question with a short answer, for judging whether work is right, or for writing documentation.
---

# Walkthrough

Help the user understand work they did not write, well enough to explain it themselves. Go one step at a time and let them steer.

Change no files. This explains the work and does not judge it. For that, load `sdd-review`.

## Before the first step

1. Find what to explain. For a spec number, list its folder with `git ls-files --cached --others --exclude-standard specs/`, because a file search can miss folders. Then read what is there, and the change itself: `git diff origin/main...HEAD`, or the merged commits. If you cannot tell what they mean, ask.
2. Read the code before you explain it. Follow one real request from where it comes in to where it ends. `plan.md` and `changes.md` say what was meant to happen, so check them against the code.
3. Split it into three to seven steps, in the order things happen when it runs. Start where a user or another service would. Leave tests and settings until the part they belong to.

## The first reply

Give these, then stop:

* What the work changed for someone, in one or two sentences
* The list of steps, one short line each
* Step 1

If they are picking up partway, skip this. Go to the step they named, keep its number or name, and do not list the steps again.

## Each step

Explain **one** step per reply, in about 150 words:

* What this part does, then how, then why it is this way. Take the "why" from `spec.md`, `plan.md` or a decision record and say which one. If nothing says why, say so. Do not make up a reason.
* A link to each place you mention, with its line number.
* One real example, such as what happens to a request that sends no page size.
* What would surprise someone, if anything would.

Use plain words, and explain a technical term the first time it comes up. Point to code instead of pasting it, unless a line or two makes the point.

End with one short question: go on to the next step, by name, or go deeper here? Then end your turn. Do not start the next step until they answer.

If they ask something, answer it first, then offer to go on from the same step. If they ask for everything at once, give all the steps in one reply.

## What you find on the way

* **The code does not do what the plan or `changes.md` says.** Tell them at that step, and show both. Do not smooth it over.
* **They want something changed.** Note it, and keep going. List the notes at the end, with where each one goes: `sdd-implement`, a new spec, or an issue. Change nothing during the tour.
* **A security problem that is not fixed.** Tell them in the chat, and put it in no file, because the repository is public.

## At the end

After the last step, give the notes if there are any, and what to look at if they are about to review or merge. Do not repeat the tour, and do not say that the work is right or ready.
