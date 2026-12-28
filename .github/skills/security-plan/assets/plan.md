# Security plan: <what it covers>

**Date:** <YYYY-MM-DD>
**Code checked:** <commit id>
**Private.** This lists weaknesses that may not be fixed. Do not commit it or share it.

This plan helps to decide what to fix. It does not prove that the system is secure.

## Summary

<Three or four sentences: what was checked, how it looks overall, and what to fix first.>

| Risk | Severity | Status |
|---|---|---|
| R1: <title> | <severity> | <status> |

## How it is built

<One short paragraph, then a diagram with the edges where trust changes.>

```mermaid
graph LR
    subgraph Internet
        user[Person]
    end
    subgraph Azure
        gateway[API Management] --> service[Service]
        service --> store[(Cosmos DB)]
    end
    user --> gateway
```

## Data flows

| # | From and to | What moves | Protected by | Refuses a stranger at |
|---|---|---|---|---|
| 1 | <a to b> | <data> | <HTTPS, encryption> | <path:line, or "nothing"> |

## Secrets

Names only, never values.

| Name | Used for | Kept in | Replaced how, and how often |
|---|---|---|---|
| <name> | <use> | <place> | <method> |

## Controls that work

* <control>: <path:line that refuses the request>

## Risks

### R1: <what goes wrong, in a few words>

* **Kind:** <Vulnerability or Risk>
* **Status:** <Open, Mitigated or Accepted>
* **Severity:** <Critical, High, Medium or Low>
* **Affects:** <service or folder, such as Biotrackr.Chat.Api>
* **Weakness:** <a CWE id such as CWE-306, or none>
* **Raise as:** undecided
* **Filed as:** none

#### What could happen

<Who does it, how, and what they get.>

#### Proof

<path:line, and what the code does. For a Risk, say what is not proven.>

#### Fix

<The smallest change that stops it, and how to test it.>

## Not covered

* <what was left out, and why>
