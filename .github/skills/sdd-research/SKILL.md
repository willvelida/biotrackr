---
name: sdd-research
description: Find out what is true today before a piece of Biotrackr work is specified, and write it to specs/<NNNN-slug>/research.md with proof for each fact. Use when the user asks to research, investigate, scope or look into a change they are considering, wants to know what it would affect or which options they have, or when a spec needs facts nobody has checked. Do not use it for a quick question that needs no record, to debug a failure, or to write the spec or plan.
---

# Research

If the user only wants a quick answer, or is chasing a failure, help with that and write no file.

Write `specs/<NNNN-slug>/research.md` from [assets/research.md](assets/research.md). The spec will rest on it, so a wrong fact here sends the whole piece of work the wrong way.

## Steps

1. Write down the questions the spec will need answered. Three to six is usual.
2. Answer each one from the code, Bicep and Git history. Read the root `AGENTS.md` and the ones for the services involved.
3. Give the proof with each fact: a `path:line`, or a command and what it printed. Open the line and check it says what you claim.
4. Try to prove yourself wrong. Search for another place that sets the same value, a caller you missed, or a test that expects something else.
5. List every service and file the work would touch.
6. If there is a real choice, give two or three options and recommend one.
7. Check the file against "Keep out" in `specs/README.md`, then stop. Do not write the spec, plan or code.

## Facts, and things that look like facts

* **Code beats documents.** `docs/`, `README.md`, comments and even `copilot-instructions.md` can be out of date. When they disagree with the code, report both and say which is right.
* **A default in code may not be the live value.** App Configuration and Bicep can override `Settings.cs`. The repository cannot tell you what is running in Azure, or what is in App Configuration or Key Vault. Mark those **Unknown** and say how the owner can find out.
* Limits often come in chains. When one value waits for another, such as a timeout inside a timeout, find them all.
* Services copy field names instead of sharing code, so a search for one spelling misses some. The root `AGENTS.md` lists the places.
* Do not call Fitbit, Withings, Azure or a deployed service to find something out.

Label each finding **Confirmed** (you saw the proof), **Likely** (say what is missing) or **Unknown** (say how to find out). An honest Unknown is more useful than a guess.

If you find a security problem, leave it out of the file, because the repository is public. Tell the owner in the chat.
