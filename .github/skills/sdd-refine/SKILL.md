---
name: sdd-refine
description: Look over finished Biotrackr work and list what could be removed, merged or made simpler, with proof that each removal is safe. It reports first, then removes only what the user picks. Use when the user asks to refine, simplify, trim, slim down or clean up work that is already built, asks what a finished spec or change could do without, asks whether something is over-engineered, or picks from the suggestions it made. Not for checking work against its spec, finding bugs, or an ordinary edit.
---

# Refine

Find what finished work could do without. `sdd-review` asks whether the work meets its spec. This asks whether the same result needs all of this code.

**Report first.** If they are picking from a list you already gave them, go to step 5. Otherwise change no files, even if the user says to delete whatever you find. They have not seen the list yet, so they cannot have agreed to it.

## 1. Settle what to look at

* **A spec number:** list its folder with `git ls-files --cached --others --exclude-standard specs/`, because a file search can miss folders. Read `spec.md`, `plan.md` and `changes.md`.
* **The change itself:** use `git diff origin/main...HEAD` plus uncommitted edits. If it is already merged, find its commits with `git log origin/main -- specs/<NNNN-slug>/` and the pull requests with `Spec: <NNNN>` in the description.
* **A file or folder the user named:** look at that.

Look at what this work added or changed. Older code nearby is only in scope if this work made it unnecessary, or if the user named it. If some tasks are not finished, or tests still fail, say so first and only look at the part that is done.

## 2. Look for what can go

Start from what the spec needs, and work back to the code. For each thing that was added, ask what would break if it were gone.

* An interface with one implementation and no test that replaces it, a wrapper that only passes a call on, or a setting nobody changes
* The same value or rule written in two places
* Code for a case that cannot happen, or left from an earlier try
* A package that does what .NET or this repository already does
* Two tests that would fail for the same reason
* A comment or document that repeats the code

A suggestion has to leave less to read or look after. Do not suggest new layers, renames, formatting or a different style.

## 3. Prove that it can go

Search the whole repository for each candidate with `git grep`, not only its own service. Other searches can skip hidden folders, and `.github/` and `.githooks/` run many of the scripts. Something can look unused and still be needed:

* **JSON fields.** Services copy names instead of sharing code, so the UI, Chat.Api or MCP Server may read a property that its own service never uses.
* **Names used as text:** settings from App Configuration, Bicep, Razor, and MCP tools, which are found by reflection.
* **Anything the spec asked for.** Check it against every acceptance check.

If you cannot prove it, leave it out or list it under "Not sure", with what would settle it.

**Never suggest removing or loosening** input checks, limits, sign-in or permission checks, secret handling, disclaimers or anything else under Security constraints or Hard limits in `.github/copilot-instructions.md`. If the user asks about one, say what it protects, and that changing it needs a spec and their decision. If you find that a control does not work, tell them in the chat and put it in no file, because the repository is public.

## 4. Report

List the biggest saving first, five at most:

```text
What <the work> could do without:

1. <what to remove or merge>, <path:line>
   Why it can go: <the proof, such as "one implementation, two callers, no test replaces it">
   Saves: <files, lines or a package>

Keep: <anything that looks removable but is not, and why, or leave this line out>
Not sure: <each one, and what would settle it, or leave this line out>

Which of these do you want? I have not changed anything.
```

If you suggest anything, the last line of the reply is always that question, even for one suggestion, and even if the user told you to go ahead. Without it, they cannot tell that you are waiting for them.

If nothing is worth removing, say "Nothing worth removing" and what you checked, then stop without the question. That is a good result. Do not fill the list with small things to look useful.

## 5. When the user has picked

Do only what they picked. Their choice covers the removal, as long as the goal and every acceptance check stay the same.

* **It has a spec, is not merged, and the change stays inside the files the plan lists:** make it here and follow `verify-change`. Add an entry to `changes.md` called "Refine: <what>", with what was removed and what the checks said. Do not change the plan or the spec. End by saying: "This needs a review in a fresh session before you merge it."
* **It has no spec, or is already merged, and is small enough to skip one** under "When you need a spec" in `specs/README.md`: an ordinary change, with `verify-change`.
* **Anything larger, or that reaches a hard limit:** a new spec.
* **Not now:** offer to open an issue.
