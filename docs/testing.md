---
title: Testing
description: Test tier structure, fixture hierarchy, coverage policy, and the correct coverage command for Biotrackr services
ms.date: 2026-12-28
ms.topic: concept
---

Every Biotrackr service is verified at up to three tiers, selected by test-name filter rather than by project. Edit-time conventions such as naming and the AAA pattern live in `.github/instructions/testing-conventions.instructions.md`, which loads automatically when you edit a test file.

## Three tiers

| Tier     | Location                       | Filter                        | Database        | Coverage collected |
|----------|--------------------------------|-------------------------------|-----------------|--------------------|
| Unit     | `*.UnitTests/`                 | none, the default             | Mocked          | Yes, 70% gate      |
| Contract | `*.IntegrationTests/Contract/` | `FullyQualifiedName~Contract` | None            | No                 |
| E2E      | `*.IntegrationTests/E2E/`      | `FullyQualifiedName~E2E`      | Cosmos emulator | No                 |

Contract and E2E tests share one project. The filter is what separates them, which means running `dotnet test` in the integration test project with no filter runs both and fails without an emulator. Always pass a filter there.

```bash
cd src/Biotrackr.Activity.Api

dotnet test --no-build
dotnet test --no-build --filter "FullyQualifiedName~Contract"
dotnet test --no-build --filter "FullyQualifiedName~E2E"
```

Nine of the fourteen services carry all three tiers. `Biotrackr.Chat.Api`, `Biotrackr.Mcp.Server`, `Biotrackr.Reporting.Api`, `Biotrackr.Reporting.Svc`, and `Biotrackr.UI` have unit and contract tests but no E2E. `Biotrackr.Chat.Api` adds a fourth category for agent evaluation, which CI does not run.

On a pull request, `pr-tests.yml` runs every tier each changed service has, using the Cosmos emulator for E2E. Nothing tests the deployed service in `dev`.

## Coverage

The gate is 70% line coverage, enforced in CI and failing the build below it. 80% is the healthy target. Coverage is collected from unit tests only; contract and E2E tests are excluded deliberately, so adding integration tests will not lift a failing number.

Run coverage from the service directory:

```bash
cd src/Biotrackr.Activity.Api
dotnet test --no-build --collect:"XPlat Code Coverage" --settings coverage.runsettings --results-directory ./TestResults

reportgenerator -reports:"./TestResults/**/coverage.cobertura.xml" -targetdir:"./CoverageReport" -reporttypes:TextSummary
cat ./CoverageReport/Summary.txt
```

`reportgenerator` is a one-time global install:

```bash
dotnet tool install -g dotnet-reportgenerator-globaltool
```

### The settings path depends on where you are standing

There are fourteen `coverage.runsettings` files, one per service directory at `src/<Service>/coverage.runsettings`. There is no `src/coverage.runsettings`.

* From the service directory, the path is `coverage.runsettings`.
* From a test project directory, the path is `../coverage.runsettings`. This is what the CI workflows use, because their working directory is the test project.

`--settings ../coverage.runsettings` run from the service directory points at a file that does not exist. The run still succeeds and still emits a coverage file, but with default settings, so the generated-code exclusions in the real settings file are ignored and the reported number is wrong.

Each settings file excludes source-generated OpenAPI code. `[ExcludeFromCodeCoverage]` covers other generated types.

## Fixtures

Integration tests share fixtures through xUnit collections rather than per-class setup:

* `IntegrationTestFixture` implements `IAsyncLifetime` and owns the `WebApplicationFactory`. It clears the container and seeds data in `InitializeAsync`, and removes test documents in `DisposeAsync`.
* `ContractTestFixture` derives from it and overrides `InitializeDatabase` to `false`, which is what lets contract tests run with no emulator.

Contract test classes carry `[Collection(nameof(ContractTestCollection))]`; E2E classes carry `[Collection(nameof(IntegrationTestCollection))]`. Omitting the attribute gives each class its own fixture instance, which starts a second `WebApplicationFactory` and races the first over container state.

Contract tests cover three things: the app starts and serves health and OpenAPI, DI registrations resolve, and service lifetimes are correct. They are the cheapest way to catch a broken `Program.cs`.

E2E tests force `ConnectionMode.Gateway`. Direct mode fails against the emulator over TCP and TLS, and the resulting error does not mention connection mode.

## Copilot skills and agents

Skills in `.github/skills/` are tested by running Copilot CLI, because their output is a model's behaviour. Each skill has two test sets in its `evals/` folder:

* `trigger-queries.json`: questions that should load the skill, and similar ones that should not.
* `evals.json`: tasks, each with assertions about what the agent did and said. A task can start from example files, such as the specs in `.github/skills/sdd/evals/files/`.

```bash
pwsh scripts/run-skill-evals.ps1 -Skill verify-change -Mode check
pwsh scripts/run-skill-evals.ps1 -Skill verify-change -Mode trigger -Runs 3
pwsh scripts/run-skill-evals.ps1 -Skill verify-change -Mode output -Runs 3
```

`check` is free and tests the files themselves. The other two use AI credits. `output` does every task with and without the skill, so it shows whether the skill helps. CI does not run any of them.

Answers vary, so use one run while you are changing a skill, and three for the final check. Read the transcripts too: a skill can pass its assertions and still do something the user did not ask for. When you change a description, look only at failures in the `train` set, and keep the `validation` set as a fair test.

### Agents

Agents in `.github/agents/` are tested the same way, with `-Agent` in place of `-Skill`. The tasks for each one are in `.github/agents/evals/<agent>.json`, and each task runs once with the agent and once with none. There is no `trigger` mode, because you pick the agent yourself.

```bash
pwsh scripts/run-skill-evals.ps1 -Agent backend-engineer -Mode check
pwsh scripts/run-skill-evals.ps1 -Agent backend-engineer -Mode output
```

### Assertions

An assertion is either a sentence, which a model grades, or a check that code makes. Use code where you can, because a model sometimes gets it wrong. A check has `text` and one of these:

| Field | Passes when |
|---|---|
| `ran`, `not_ran` | A shell command matched the pattern, or none did |
| `called` | A tool call matched the pattern, such as a call to another agent |
| `only_changed` | Every changed file matches the pattern. `^$` means that nothing may change |
| `check` | A Bash command, run in the copy afterwards, exits 0 |

Try a new check on an answer that should pass and one that should fail before you trust it. Do not check for exact wording when another way of saying it is also right.

Each run works in a copy of the repository without your numbered specs, so a test can bring its own `0001`. The files in `.github/skills/`, `.github/agents/` and `.github/hooks/` are taken as they are now, even when they are not committed.

## Before you push

Run the affected service's unit tests and check coverage locally. CI rejects pull requests below 70%, and a coverage regression discovered in CI costs a full pipeline run to confirm.

## Related documents

* `.github/instructions/testing-conventions.instructions.md` for naming, AAA structure, and assertion style
* [development.md](development.md) for starting the Cosmos emulator that E2E tests need
* `docs/decision-records/2025-10-28-contract-test-architecture.md` and `2025-10-28-integration-test-project-structure.md` for why the tiers are shaped this way
* `docs/decision-records/2025-10-29-coverlet-extension-method-coverage-anomaly.md` for a known coverage reporting quirk
