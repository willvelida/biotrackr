---
name: sdd-spec
description: Write or revise the spec for a piece of Biotrackr work, specs/<NNNN-slug>/spec.md, which says what must be true when it is done and why, then stop for the owner to agree it. Use when the user asks for a spec, requirements, acceptance criteria or a definition of done, wants to turn an idea or research into something agreed, or answers a question left open in a spec. Do not use it to plan tasks, to write code, or to document how something already works.
---

# Spec

Write `specs/<NNNN-slug>/spec.md` from [assets/spec.md](assets/spec.md). The owner should be able to read it in two minutes and say yes or no, so keep it to about one page.

## Steps

1. Read `research.md` if there is one. If the spec depends on a fact nobody has checked, load `sdd-research` first, or list it as an open question.
2. Write the goal as a result someone can see. If the user asked for a solution, such as "add a cache", ask what problem it solves, and write that as the goal.
3. Write the acceptance checks. Each one needs a way to prove it: a test, a command or something to look at. If you cannot say how it would fail, rewrite it.
4. Fill in the rest of the template. Compare the work with every line under Hard limits in `.github/copilot-instructions.md`, and name each one it reaches.
5. Check the file against "Keep out" in `specs/README.md`. Replace real health data with made-up values.
6. **Stop.** Show the owner the goal, the acceptance checks and the open questions, and ask if they agree. Do not write the plan or any code.

## What goes wrong

* **How, instead of what.** Class names, methods and steps belong in the plan. An interface that others depend on, such as a route or a field name, does belong here.
* **Checks that cannot fail**, such as "works correctly" or "is fast". Say what is returned, or how many seconds.
* **Guessing for the owner.** If two readings of the request lead to different work, write it as an open question with your suggestion.
* **Leaving out what stays the same.** If callers rely on current behaviour, make keeping it an acceptance check.

Never write that the spec is agreed or approved. The owner says that, not the file.
