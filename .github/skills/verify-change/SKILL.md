---
name: verify-change
description: Choose and run the checks that prove a Biotrackr change works, then report what passed and what was not checked. Use when code, tests, Bicep, workflows or scripts in this repository have just been changed and someone needs to know the change works. That means before you call your own edit done, before a commit, push or pull request, and when the user asks if something still builds, is ready to push, meets the coverage limit or has broken anything, even if they do not mention tests. Do not use it to explain how the checks or scripts work, or to look up past CI runs, deployments or settings.
---

# Verify a change

`scripts/verify.sh` only covers code under `src/`. It says "nothing to verify" and exits 0 for everything else, so a clean exit can mean that nothing ran. Choose the checks from what changed.

## Whose change is it?

* **The user made it and asked you to check it.** Only report. Do not edit, restore or undo anything, even when the fix is obvious, because they may have meant it. Suggest the fix and let them choose.
* **You made it.** Fix what fails and run the check again until it passes.

## Steps

1. List every change, including deleted files: `git status --short`, plus `git diff --name-only origin/main...HEAD` for commits already made.
2. Run every row of the table that matches. Read a service's `AGENTS.md` first if it has one, because some tests need a different command.
3. If a check fails on your own change, fix the code, not the check. Do not delete or loosen a test, lower a limit or skip the git hooks to get a pass.
4. If a check cannot run, leave the code alone and report it as not checked.
5. Report as shown below.

| Changed | Run from the repository root |
|---|---|
| `src/<Service>/` | `bash scripts/verify.sh --contract <Service>`. Always name the service, because the script misses deleted files. |
| New or changed behaviour in `src/<Service>/` | Coverage as well, see below. The limit is 70%. |
| `Directory.Build.props` or `global.json` | `verify.sh` skips these. Name two or three services of different kinds. The pull request tests all 14. |
| `infra/core/` or `infra/apps/<app>/` | `az bicep build --file <folder>/main.bicep --stdout`, then `az bicep build-params --file <folder>/main.dev.bicepparam --stdout` if that file exists. Neither needs an Azure login. |
| `infra/modules/` | The same for every template that uses the module. Find them with `git grep -l <module file name> -- infra`. A module can compile while its callers do not. |
| `.github/hooks/` | `bash .github/hooks/scripts/guardrails.test.sh` |
| `scripts/*.sh` or `.githooks/` | `bash -n <file>` for syntax, its `.test.sh` file if it has one, then run it once on a case that should pass and once on one that should fail. For `pull-dev-secrets.sh`, check the syntax only, because it loads real secrets. |
| `scripts/*.ps1` | `Invoke-ScriptAnalyzer -Path <file> -Settings ./PSScriptAnalyzerSettings.psd1` |
| `.github/skills/<skill>/` | `pwsh scripts/run-skill-evals.ps1 -Skill <skill> -Mode check` |
| `.github/agents/<agent>.agent.md` or `.github/agents/evals/<agent>.json` | `pwsh scripts/run-skill-evals.ps1 -Agent <agent> -Mode check` |
| `.github/workflows/` | `zizmor <file>` if it is installed. If not, say the file was not checked. |
| Only Markdown | Nothing to build or test. Check that new links and commands work. |

On Windows, run `bash` commands with Git Bash: `& "C:\Program Files\Git\bin\bash.exe" scripts/verify.sh ...`. In PowerShell, plain `bash` opens WSL, which usually has no `dotnet`.

### Coverage

From `src/<Service>`:

```bash
dotnet test <Service>.UnitTests --collect:"XPlat Code Coverage" --settings coverage.runsettings --results-directory ./TestResults
```

Read `line-rate` on the first `<coverage>` element of the newest `coverage.cobertura.xml`. Delete `TestResults` afterwards.

## Report

```text
Passed: <each check and its result, such as "Sleep.Api: build, unit and contract tests">
Failed: <the full path of every file that fails, and why. "Nothing" if all passed>
Not checked: <what did not run, and what will cover it>
```

E2E tests need the Cosmos emulator, so they are usually not run here. The pull request runs them, along with the container image build and scan. Azure only sees a Bicep change in the preview after a merge.

Do not write "all tests pass" when a tier did not run.
