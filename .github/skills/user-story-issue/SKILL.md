---
name: user-story-issue
description: 'Create a new GitHub issue written as an Agile user story ("As a [persona], I want [goal], so that [benefit]") with acceptance criteria, definition of done, tasks and a size estimate, from a merged plan in specs/ or from a feature idea. Use when asked to write, draft, file or open a user story, story issue, backlog item or feature request in GitHub, or to turn a spec or plan into an issue. Only for creating a new story. Any other work with issues does not need it: reporting a bug, or finding, reading, building, labelling, commenting on or closing an issue that exists. Not for writing a spec, a plan or acceptance criteria in specs/.'
---

# User Story Issue

Turn a merged plan or a feature idea into a well-formed user story and file it as a
GitHub issue with `gh`. The story follows the 3 C's: the issue is the Card, the
interview is the Conversation, and the acceptance criteria are the Confirmation.

If the user wants something else, such as a bug report or work on an issue that
exists, do that instead and create no story.

## Ask first, create later

An issue in a public repository can be read by anyone as soon as it is created, so the
user approves the words first:

1. Until they have, reply with your questions if anything is missing, or with the full
   draft if nothing is, and end your turn. Do not run `gh issue create`.
2. Run `gh issue create` only when the user has seen that exact title and body, in your
   draft or in a file they point to, and has said yes to it.

"Create the issue" or "I want it today" is the request, not the yes. If you have no
ask-user tool, or were told to work without asking, write the questions or the draft as
your final reply and stop there. Nobody being there to answer is not a yes.

## When to Use This Skill

* User wants a GitHub issue for a spec whose plan is merged
* User asks to create, write or file a user story as a GitHub issue
* User describes a feature or need and wants it captured in the backlog
* User has a large idea (an epic) that needs to be broken into stories

## Prerequisites

* GitHub CLI authenticated with issue write access: `gh auth status`
* A target repository. Default to the current repository, and confirm it with the user
  before creating anything. Look it up with `gh repo view --json nameWithOwner`, because
  the folder name can be wrong.

## Starting from a merged plan

Use this when the request names a spec or plan. It replaces step 1 of the workflow.

1. Run `git fetch origin`, then read `specs/<NNNN-slug>/spec.md` and `plan.md` with
   `git show origin/main:<path>`. If `plan.md` is not there, the owner has not approved
   it: say so and stop. The work can still change, and an issue would be public.
2. Look for an issue that already exists, open or closed:
   `gh issue list --repo <owner>/<repo> --state all --search "<NNNN-slug> in:body" --json number,title,state,url`
   If there is one, give the user its link and stop.
3. Fill the template from the files. Write one story for the whole spec, not one per task.

   | Section | Comes from |
   |---------|------------|
   | As a | "Who it is for" in the spec. If the spec has no such section, stop and ask. Do not work it out from the goal or the code. |
   | I want | The goal, reworded as what that person wants |
   | So that | "Why" in the spec |
   | Context | Full links to `spec.md` and `plan.md` on `main`, and the line `Spec: <NNNN>` |
   | Acceptance criteria | Every acceptance check, with its ID. Behaviour becomes a scenario, the rest goes in the checklist. |
   | Definition of done | All criteria met, `review.md` says Pass, and the change is deployed to `dev` |
   | Out of scope | "Not included" in the spec |
   | Tasks | Each task in the plan as `* T1: <name>`, without the `[ ]` the template has. Add: "Progress is recorded in changes.md, not here." |
   | Size | Your estimate from the tasks and services, for the user to correct |

4. Do not add, drop or soften a criterion. The owner approved those words. If the plan
   fails a quality check below, say so and let the user decide, because a change to the
   goal or criteria has to go through the spec.
5. Ask only for what the files do not answer, then continue at step 2 of the workflow.

## Workflow

1. Without a plan, gather the story through interview. Extract whatever the user already gave you,
   then ask (with the ask-user tool where available) for every missing element:
   persona, goal, benefit, acceptance criteria, out of scope, and anything that
   changes size. Batch related questions in one form rather than asking one at a time.
   Never invent a persona, a benefit or acceptance criteria to fill a gap, and do not
   read the code to guess them. A one-line idea always has gaps, so ask before drafting.
2. Challenge the story against the quality checks below, in the same reply as your
   questions. Push back with a concrete rewrite when a check fails, and ask the user to choose.
3. Check size. If the story is larger than `L`, spans several personas, or bundles
   several steps of a process, propose a split (one story per persona or per step)
   and let the user pick which stories to file.
4. Fill in [the issue template](templates/user-story.md) and show the full title
   and body as a draft, with the repository it will go to. Ask the user to confirm it,
   then end your turn.
5. Once the user has confirmed, write the body to a UTF-8 temp file and create the issue:

   ```powershell
   gh issue create --repo <owner>/<repo> --title "<title>" --body-file <path>
   ```

   Do not pass `--label`, `--assignee`, `--milestone` or `--project` unless the user
   asks for them. Delete the temp file afterwards.
6. Report the issue URL returned by `gh`. For split stories, create them one at a
   time and report each URL.

## Story Quality Checks

* Persona: a specific role or named persona the team understands (for example
  "security engineer auditing agent dependencies"), not "user" or "the system".
  When more than one persona benefits, write one story each.
* Goal ("I want"): the user's intent, written implementation-free. Reject UI or
  technical detail ("click a red button", "add a Cosmos DB index"). Move that detail
  into Context or Tasks instead.
* Benefit ("so that"): the bigger-picture value. It must not restate the goal.
  "I want to search components so that I can search components" fails.
* Confirmation: every story needs at least one testable acceptance criterion.
  Use Given/When/Then scenarios for observable behaviour and the checklist for
  constraints that are not scenarios (accessibility, performance, security, docs).
* Size: the story must fit in one sprint. Use t-shirt sizes `XS`, `S`, `M`, `L`;
  anything bigger is an epic and must be split.

## Title Convention

Use a short, outcome-focused phrase from the persona's goal in sentence case,
for example `Check whether an MCP server package is known-bad`. Keep it under
about 70 characters. Do not put the full "As a ... I want ..." sentence in the title.

## Gotchas

* **Always use `--body-file`, never `--body`**. Multi-line Markdown with quotes,
  backticks and `#` breaks PowerShell and Bash quoting and silently truncates bodies.
* **Write the body file as UTF-8 without a BOM**. Windows PowerShell 5.1 `Out-File`
  and `>` write UTF-16, which `gh` posts as garbled text. Use the file-creation tool,
  or `Set-Content -Encoding utf8NoBOM` in PowerShell 7.
* **Always pass `--repo`**. Without it, `gh` resolves the repository from the current
  remote and can file the issue in a fork or upstream.
* **Do not run `gh issue create` without `--title` and `--body-file`**. It opens an
  interactive prompt or editor and hangs in a non-interactive agent session.
* Leave template sections in place even when empty, marked `_None identified._`,
  so reviewers can see the question was considered. Remove only the HTML comments.
* **Use full `https://github.com/...` links.** A relative link such as `specs/0001-x/plan.md`
  does not work in an issue.
* Story text is user-facing. Keep secrets, internal hostnames and customer names
  out of the issue, because issues in public repositories are world-readable. For
  Biotrackr, that also means real health data and security problems that are not fixed.

## Troubleshooting

| Issue | Solution |
|-------|----------|
| `gh: Resource not accessible by integration` or HTTP 403 | Run `gh auth status`; re-authenticate with `gh auth login` and the `repo` scope |
| `could not determine base repo` | Pass `--repo <owner>/<repo>` explicitly |
| Body renders with stray characters | Recreate the body file as UTF-8 without a BOM |
| Issues are disabled for the repository | Report it to the user; do not create the issue elsewhere |

## References

* [Issue body template](templates/user-story.md)
* [Atlassian: User stories with examples and a template](https://www.atlassian.com/agile/project-management/user-stories)
* [Atlassian: Acceptance criteria](https://www.atlassian.com/work-management/project-management/acceptance-criteria)
* [Atlassian: Definition of done](https://www.atlassian.com/agile/project-management/definition-of-done)
