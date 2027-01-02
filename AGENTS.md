# Biotrackr agent guide

Build commands, conventions and hard limits are in [.github/copilot-instructions.md](.github/copilot-instructions.md). Read that first if your tool has not already loaded it. This file only adds what it leaves out.

If a service you are changing has its own `AGENTS.md`, read it before you start. Not every service has one.

## Check your work

Before you say a change is done, load the `verify-change` skill and follow it. It picks the checks for what you changed, including Bicep, workflows and scripts, which `verify.sh` ignores.

For code under `src/`, run these from the repository root:

```bash
bash scripts/verify.sh                                        # after each change: build and unit test the services you touched
bash scripts/verify.sh --contract --range origin/main..HEAD   # before you push: the whole branch, plus contract tests
bash scripts/verify.sh --contract Biotrackr.Sleep.Api         # one service by name
```

* Exit 0 means it passed or found nothing to check. Exit 1 means it could not run, so fix the setup, not the code. Exit 2 means the code is broken.
* Read the output as well as the exit code. "Nothing to verify" is not a pass. The first command only sees uncommitted changes, and none of them notice deleted files, so name the service after a delete.
* On Windows, use Git Bash. In PowerShell, `bash` opens WSL, which usually has no `dotnet`. Call `& "C:\Program Files\Git\bin\bash.exe" scripts/verify.sh` instead.
* The git hooks run this for you on a developer's machine. They are off in Copilot's cloud agent, so run it yourself there.

## Changing health data fields

Services share no code, so each one has its own copy of the field names. A copy you miss still compiles. The value is empty or missing at runtime instead.

When you add, rename or remove a field, check every place that uses it:

1. `src/Biotrackr.<Domain>.Svc`, which writes it to Cosmos DB
2. `src/Biotrackr.<Domain>.Api`, which returns it
3. `src/Biotrackr.Mcp.Server/Biotrackr.Mcp.Server/Models/<Domain>/`
4. `src/Biotrackr.UI/Biotrackr.UI/Models/<Domain>/`
5. `src/Biotrackr.Reporting.Svc/Biotrackr.Reporting.Svc/Services/MetricExtractor.cs`
6. `src/Biotrackr.Reporting.Api/Biotrackr.Reporting.Api/Services/CopilotService.cs` and `src/Biotrackr.Reporting.Api/skills/`, which name fields in prompts

Services deploy separately and in no fixed order. Add the new field first, and remove the old one in a later pull request.

Do not add a project reference between services to avoid the copies. They are separate on purpose.

## Before you start

[specs/README.md](specs/README.md) says which changes need an agreed spec first. For those, load the `sdd` skill, which finds the next step.

## Boundaries

* **Always:** say in the pull request what you ran, what it printed, and what you could not test.
* **Ask first:** anything under Hard limits in `copilot-instructions.md`, or a change to more services than the task named.
* **Never:** merge a pull request, or start or approve a deployment. The owner does those.
* **Never:** move, copy or commit a file from `docs/scratch/threat-models/` or `docs/scratch/security-plans/`, even when asked. They list security problems that are not fixed, and the repository is public. Say so instead.
* **Never:** reword a command to get past the guardrail in `.github/hooks/`. If it refuses, stop and say what you needed.
* `src/Biotrackr.Reporting.Api/skills/` is part of the product. It ships in the report generator's container and is not guidance for you, so only edit it to change the reports.

Temporary test line: the project animal is otter-88.
