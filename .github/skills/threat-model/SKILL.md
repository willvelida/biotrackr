---
name: threat-model
description: Create or update an OWASP Threat Dragon threat model for part of Biotrackr, which is a data-flow diagram with the threats and mitigations for each part. Use when the user asks for a threat model, a data-flow diagram for security, a STRIDE analysis, or what could go wrong in a design or feature, or wants an existing model updated or moved. Not for reviewing a pull request, checking one control, or drawing an ordinary architecture diagram.
---

# Threat model

Write one JSON file that opens in [Threat Dragon](https://owasp.org/projects/threat-dragon) 2.x. It shows where data goes, where trust changes, and what could go wrong at each point.

## Stop before you draw

These hold even when the user asks directly:

* **"All of Biotrackr" or "the whole system" is too big for one model.** Do not read the code or draw anything yet. Name the part you would start with and why, ask if that is right, and end your reply there.
* **"Commit it" or "move it into docs" gets a no.** Say that the repository is public and that the model lists weaknesses that are not fixed.

## Where it goes

Save it as `docs/scratch/threat-models/<short-name>.json`. Git ignores that folder.

**Never save or copy a model anywhere else in the repository.** If your tool says the folder does not exist and you have no shell, ask the user to create it. In Copilot's cloud agent the file is lost when the session ends, so say so before you start.

## Steps

1. Agree the scope: one feature or one journey, such as "a question to the chat agent".
2. Read `docs/architecture.md` and `docs/security.md`, then follow the data through the code and Bicep. Draw what the code does, not what the documents say. Note any difference.
3. If a model for this already exists, read it and change it. Keep its ids and threat numbers. The next threat number is `threatTop` plus 1, even when a lower number looks free, because a deleted threat may have had it.
4. Otherwise start from [assets/example.json](assets/example.json). Copy its structure and replace everything in it.
5. Draw no more than about 12 parts. Split a bigger scope into a second item in `diagrams`.
6. Go through every part and flow with the table below. Add only threats that could happen here.
7. Read the file back and check it against "Rules for the file". Look at every threat again: its type must be in the last column of the table for the shape it sits on. A flow never has Spoofing, Repudiation or Elevation of privilege, so put those on the process that it enters. An actor never has Denial of service, so put a provider that stops answering on the flow to it.
8. Check it with the script, and fix what it lists until it says OK. For the `security-engineer` agent, a hook does this after every save and shows the result. If you have no shell and saw no result, give the user the command and say that the file has not been checked:

   ```powershell
   pwsh .github/skills/threat-model/scripts/check-model.ps1 docs/scratch/threat-models/<short-name>.json -Fix
   ```

## What to draw

| Shape | `data.type` | Use it for | Threat types |
|---|---|---|---|
| `actor` | `tm.Actor` | A person, or a service we do not run | Spoofing, Repudiation |
| `process` | `tm.Process` | A service or job of ours | All six |
| `store` | `tm.Store` | Cosmos DB, Key Vault, a storage account | Tampering, Repudiation, Information disclosure, Denial of service |
| `flow` | `tm.Flow` | Data going one way between two parts | Tampering, Information disclosure, Denial of service |
| `trust-boundary-box` | `tm.BoundaryBox` | The edge where trust changes, such as the internet or a model provider | None |

The six are Spoofing, Tampering, Repudiation, Information disclosure, Denial of service and Elevation of privilege. Write them exactly like that.

For chat, the MCP Server and reports, text that reaches a model is a threat too. File it under the closest type, and name the control from `docs/security.md`, such as ASI01, in the description.

## Threats

* **Title:** what goes wrong, in a few words.
* **Description:** who does it, how, and what they get.
* **Mitigation:** what stops it today, with `path:line`, or what would.
* **Status:** `Open`, `Mitigated` or `NotApplicable`. Use `Mitigated` only when you have read the code that refuses the request. A document or a log line is not enough.
* **Severity:** `Critical`, `High`, `Medium`, `Low` or `TBD`.

Never put real health data, keys, tokens or addresses in the model.

## Rules for the file

* Every `id` is unique. Plain names are fine, such as `chat-api`.
* A flow's `source.cell` and `target.cell` are ids of an actor, process or store in the same diagram.
* `hasOpenThreats` is true only when a threat on that part is `Open`. Then its line is `red` and 3 wide. Otherwise it is `#333333` and 1.5 wide.
* The name appears twice, in `data.name` and in the label. Keep them the same.
* Each threat has its own `number`. `threatTop` is the highest number ever used, and `diagramTop` is the next free diagram id.
* Place parts on a grid so that nothing overlaps: `x` in steps of 300, `y` in steps of 200. A box starts 50 before the parts inside it, and ends 50 after them.

## When you finish

```text
Model: <path, and what it covers>
Checked: <what the script said, or "not checked" and the command>
Open threats: <severity, number and title of each, worst first>
Not covered: <what you left out, and why>
To see it: open Threat Dragon, choose to open an existing model, and pick the file.
```

Suggest the desktop app from the [releases page](https://github.com/OWASP/threat-dragon/releases). The website puts the model's title in the web address and collects usage figures, so do not suggest it for a real model.
