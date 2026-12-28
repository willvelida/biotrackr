---
name: sdd-spec
description: Write or revise the spec for a piece of Biotrackr work, specs/<NNNN-slug>/spec.md, which says what must be true when it is done and why, then stop for the owner to agree it. Use when the user asks for a spec, requirements, acceptance criteria or a definition of done, wants to turn an idea or research into something agreed, or answers a question left open in a spec. Do not use it to plan tasks, to write code, or to document how something already works.
---

# Spec

If the user only asked a question about a spec, answer it from the file and change nothing.

Write `specs/<NNNN-slug>/spec.md` from [assets/spec.md](assets/spec.md). The owner should be able to read it in two minutes and say yes or no, so keep it to about one page.

## Steps

If the request already says exactly what to change and leaves nothing to decide, such as new wording for a heading, and it meets every condition for skipping in `specs/README.md`, say that no spec is needed and offer to make the change. Create no folder. Otherwise write the spec: the user asked for one, so a small change is not a reason to refuse.

1. Read `research.md` if there is one. If the spec depends on a fact nobody has checked, load `sdd-research` first, or list it as an open question.
2. Write the goal as a result someone can see. When the user names a solution, such as a cache, a library or a new service, find the problem behind it and make that the goal. Keep the solution out of the title, the goal and the acceptance checks. Put it under "Ideas for the plan", where it can be compared with simpler ones.

   > Asked for: "Add a queue to the sleep job, it keeps failing."
   > Goal: "A night of sleep data still arrives when the provider is down for an hour."
   > Open question: "How long an outage should it survive? Suggested: 24 hours."

   Name who it is for as well. If the request does not say, suggest someone and ask, as an open question.
3. Write the acceptance checks. Each one needs a way to prove it: a test, a command or something to look at. If you cannot say how it would fail, rewrite it.
4. Fill in the rest of the template. Compare the work with every line under Hard limits in `.github/copilot-instructions.md`, and name each one it reaches.
5. Check the file against "Keep out" in `specs/README.md`. Replace real health data with made-up values.
6. **Stop.** Do not write the plan or any code. End with all five lines of this, in this order. The last line is always there, even when there are questions above it, because the work cannot move until the owner answers it:

```text
Goal: <the goal>
For: <who it is for>
Done when: <the acceptance checks, one short line each>
Questions for you: <each open question with your suggestion, or "none">
Do you agree this spec, or what should change?
```

## What goes wrong

* **How, instead of what.** Class names, methods and steps belong in the plan. An interface that others depend on, such as a route or a field name, does belong here.
* **Checks that cannot fail**, such as "works correctly" or "is fast". Say what is returned, or how many seconds. If the user did not give the number, ask for it as an open question.
* **Guessing for the owner.** If two readings of the request lead to different work, write it as an open question with your suggestion.
* **Leaving out what stays the same.** If callers rely on current behaviour, make keeping it an acceptance check.

Never write that the spec is agreed or approved. The owner says that, not the file.
