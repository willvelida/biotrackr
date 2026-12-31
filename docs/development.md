---
title: Development
description: Setting up a machine to build and test Biotrackr, the Cosmos DB emulator, and the failure modes worth knowing in advance
ms.date: 2026-12-24
ms.topic: how-to
---

This sets up a machine to build and test every service. There is currently no scripted way to run the whole stack with sample data. The dev container that did this is being rebuilt on Podman in [#544](https://github.com/willvelida/biotrackr/issues/544).

## Manual setup

Prerequisites: the .NET 10.0 SDK matching `global.json`, Docker Desktop, Azure CLI, and PowerShell 7 or later.

Turn on the repository's git hooks once per clone:

```bash
git config core.hooksPath .githooks
```

Copilot has its own guardrail in `.github/hooks/`, which needs no setup. It runs before Copilot CLI or the cloud agent uses a shell, edits a file, or uses a GitHub tool that can merge, start a workflow or change files:

* It refuses attempts to skip the git hooks, force push, load secrets with `pull-dev-secrets.sh`, or delete the repository, `src`, your home folder or a drive.
* It refuses to merge a pull request or set one to merge by itself, to start, restart or approve a workflow run, to change the repository's settings on GitHub, and to print your GitHub login. You do these by hand, even if you told the agent to.
* It refuses calls to GitHub's API that commit files without showing which ones, because one could be a workflow. The agent should commit with `git` instead.
* It refuses a `gh` command that could change something when it cannot tell what, such as `gh pr $action 1`. The agent should write the command out in full.
* It asks you before Azure changes, and before edits to any workflow, `infra/core/` or the guardrail itself. It can only ask on Windows. The cloud agent ignores "ask", so there, and on macOS and Linux, these are refused.

**A chat that approves tools automatically also answers those questions for you.** Turn that off before you give an agent work on Azure, `infra/core/` or workflows. What it refuses stays refused.

It reads the text of a command, so it can be worked around. CI and the `dev` approval are the real protection. After changing it, run `bash .github/hooks/scripts/guardrails.test.sh`. A change to `guardrails.json` takes effect in the next chat.

Then start the emulator:

```powershell
./cosmos-emulator.ps1 start
./cosmos-emulator.ps1 status
./cosmos-emulator.ps1 cert
```

The `cert` step is not optional if you intend to run E2E tests. Without a trusted emulator certificate the tests fail on TLS handshake, and the error names the certificate chain rather than the missing trust step. Docker Compose is an alternative for the emulator alone:

```bash
docker compose -f docker-compose.cosmos.yml up -d
```

Full emulator detail, including connection strings and the well-known key, is in [cosmos-emulator-setup.md](cosmos-emulator-setup.md).

If you have Azure access, you can load the Chat API and MCP Server keys from Key Vault into a Bash shell. Run `az login` first:

```bash
source scripts/pull-dev-secrets.sh
```

## Configuration

Every service reads its settings from Azure App Configuration, resolved with a user-assigned managed identity. Two environment variables drive that:

* `azureappconfigendpoint`
* `managedidentityclientid`

Both must be set even locally. A service missing either starts cleanly and then fails on the first configuration read, which surfaces downstream as a null reference in code that looks unrelated to configuration.

## Building and testing

There is no root solution. Every command starts from a service directory:

```bash
cd src/Biotrackr.Activity.Api
dotnet restore
dotnet build --no-restore
dotnet test --no-build
```

Once packages are stable, skip restore with `dotnet build --no-restore -v:q`, and skip dependency rebuilds with `--no-dependencies` when iterating inside one project. Test tiers and coverage are covered in [testing.md](testing.md).

Container images build per service from the service directory:

```bash
cd src/Biotrackr.Activity.Api
docker build -t biotrackr-activity-api:local .
```

## Known failure modes

The emulator health check timing out on first start usually means the container is still initialising rather than broken. The first run can take two to three minutes.

Port conflicts on 8081 are common when a previous emulator container is still running. Stop it before starting a new one rather than changing the port, because the test settings assume the defaults.

APIs failing to connect to Cosmos DB after the emulator is confirmed healthy is almost always the certificate trust step, not the connection string.

More troubleshooting is in [cosmos-emulator-setup.md](cosmos-emulator-setup.md).

## Related documents

* [testing.md](testing.md) for tiers, filters, and coverage
* [architecture.md](architecture.md) for how services and routing fit together
* [infrastructure.md](infrastructure.md) for deploying rather than running
